#!/usr/bin/env bash
# Starts the real Go backend and Qt window on a private Xvfb display, then drives and captures them.
# Usage: ui-harness.sh <command> [args]. See README.md in this folder.

set -euo pipefail

# ============================
# Config
# ============================

HARNESS_SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$HARNESS_SELF_DIR/../.." && pwd)"
DEFAULT_BACKEND="$REPO_DIR/build/dev/lwpe-gui-backend"
APP_NAME="linux-wallpaperengine-gui-qt"
REAL_HOME="$HOME"
REAL_SOCKET="/tmp/linux-wallpaperengine-gui.sock"
STEAM_LIBRARY="${LWPE_GUI_HARNESS_STEAM_LIBRARY:-$REAL_HOME/.local/share/Steam}"
WE_SOURCE_DIR="$STEAM_LIBRARY/steamapps/common/wallpaper_engine"
WORKSHOP_DIR="$STEAM_LIBRARY/steamapps/workshop/content/431960"
DISPLAY_LOCK="/tmp/lwpe-gui-harness-display.lock"
APP_CLASS_PATTERN="linux-wallpaperengine-gui"
DISPLAY_FIRST=99
DISPLAY_LAST=199
DEFAULT_SIZE="1920x1080"
READY_TIMEOUT=60
SHOT_GAP=0.2
RECORD_LEAD=0.3
RECORD_MAX_FRAMES=40
RECORD_DEFAULT_FPS=60
CONTACT_FONT="Adwaita-Mono"
NONBLANK_MIN_DEVIATION=0.001
STOP_TICKS=25
TICK=0.2
SHIM_NAMES=(killall xdg-open notify-send)

# ============================
# State
# ============================

STATE=""
HOME_DIR=""
BIN_DIR=""
WE_DIR=""
LIBRARY_WORKSHOP_DIR=""
RUNTIME_DIR=""
SOCK=""
START_BACKEND=""
START_APP=""
START_SIZE="$DEFAULT_SIZE"
START_NO_WINDOW=0
START_STEAM=0
START_ENGINE="azpepoze"
START_CONFIG=()
ISO_ENV=()
GEO_W=""
GEO_H=""
GEO_X=""
GEO_Y=""

# ============================
# Helpers
# ============================

say() {
    printf '%s\n' "$*"
}

die() {
    printf 'ui-harness: %s\n' "$*" >&2
    exit 1
}

now() {
    date +%s.%N
}

elapsed() {
    awk -v from="$1" -v to="$(now)" 'BEGIN { printf "%.2f", to - from }'
}

require_tool() {
    command -v "$1" >/dev/null 2>&1 || die "missing tool: $1"
}

require_file() {
    [ -x "$1" ] || die "not an executable: $1 (build it first, see docs/development.md)"
}

parse_geometry() {
    local text="$1"
    [[ "$text" =~ ^([0-9]+)x([0-9]+)\+([0-9]+)\+([0-9]+)$ ]] || die "bad geometry '$text' (want WxH+X+Y)"
    GEO_W="${BASH_REMATCH[1]}"
    GEO_H="${BASH_REMATCH[2]}"
    GEO_X="${BASH_REMATCH[3]}"
    GEO_Y="${BASH_REMATCH[4]}"
}

set_full_screen_geometry() {
    local width height
    read -r width height < <(xdotool getdisplaygeometry)
    GEO_W="$width"
    GEO_H="$height"
    GEO_X=0
    GEO_Y=0
}

is_alive() {
    kill -0 "$1" 2>/dev/null && [ "$(ps -o stat= -p "$1" 2>/dev/null | tr -d ' ')" != Z ]
}

# ============================
# State dir
# ============================

load_state() {
    STATE="${LWPE_GUI_HARNESS_DIR:-}"
    [ -n "$STATE" ] || die "set LWPE_GUI_HARNESS_DIR to the state dir that start printed"
    HOME_DIR="$STATE/home"
    BIN_DIR="$STATE/bin"
    # The backend derives the engine folder from the workshop path, so both need the real Steam layout.
    WE_DIR="$STATE/library/steamapps/common/wallpaper_engine"
    LIBRARY_WORKSHOP_DIR="$STATE/library/steamapps/workshop/content/431960"
    RUNTIME_DIR="$STATE/runtime"
    SOCK="$STATE/tmp/linux-wallpaperengine-gui.sock"
}

require_running() {
    load_state
    [ -f "$STATE/display" ] || die "not running (no $STATE/display)"
    export DISPLAY=":$(cat "$STATE/display")"
}

init_state_dir() {
    if [ -z "${LWPE_GUI_HARNESS_DIR:-}" ]; then
        LWPE_GUI_HARNESS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/lwpe-gui-harness.XXXXXX")"
    fi
    export LWPE_GUI_HARNESS_DIR
    load_state
    say "state dir: $STATE"
}

record_process() { # NAME PID KIND(group|single)
    printf '%s %s %s\n' "$1" "$2" "$3" >> "$STATE/processes"
}

backend_pid() {
    awk '$1 == "backend" { print $2 }' "$STATE/processes" | tail -n 1
}

# ============================
# Layout
# ============================

write_logging_shim() { # NAME: a killall/xdg-open/notify-send that only logs its arguments
    local path="$BIN_DIR/$1"
    cat > "$path" <<'SHIM'
#!/bin/sh
printf '%s %s\n' "$(basename "$0")" "$*" >> "$LWPE_GUI_HARNESS_DIR/shim-calls.log"
exit 0
SHIM
    chmod +x "$path"
}

write_engine_shim() {
    local path="$BIN_DIR/linux-wallpaperengine"
    cat > "$path" <<'SHIM'
#!/bin/sh
printf 'XDG_SESSION_TYPE=%s args=%s\n' "${XDG_SESSION_TYPE:-}" "$*" >> "$LWPE_GUI_HARNESS_DIR/engine.log"
case "${1:-}" in
--pause|--resume) exit 0 ;;
esac
mode="$(cat "$LWPE_GUI_HARNESS_DIR/fake-engine-mode" 2>/dev/null)"
if [ "$mode" = almamu ]; then
    case "${1:-}" in
    --version) exit 0 ;;
    esac
    exec sleep infinity
fi
case "${1:-}" in
--help-json) cat "$LWPE_GUI_HARNESS_DIR/fake-engine-options.json"; exit 0 ;;
--version) echo "linux-wallpaperengine 0.0.0 (azpepoze)"; exit 0 ;;
esac
exec sleep infinity
SHIM
    chmod +x "$path"
}

write_engine_files() { # The fake engine reads its mode and option list from the state dir.
    printf '%s\n' "$START_ENGINE" > "$STATE/fake-engine-mode"
    cp "$HARNESS_SELF_DIR/fake-engine-options.json" "$STATE/fake-engine-options.json"
}

write_shims() {
    local name
    mkdir -p "$BIN_DIR"
    for name in "${SHIM_NAMES[@]}"; do
        write_logging_shim "$name"
    done
    write_engine_shim
    write_engine_files
}

build_engine_dir() {
    [ -f "$WE_SOURCE_DIR/config.json" ] || die "missing $WE_SOURCE_DIR/config.json (set LWPE_GUI_HARNESS_STEAM_LIBRARY to the Steam library that has Wallpaper Engine)"
    mkdir -p "$WE_DIR/projects/myprojects" "$(dirname "$LIBRARY_WORKSHOP_DIR")"
    ln -sfn "$WORKSHOP_DIR" "$LIBRARY_WORKSHOP_DIR"
    cp "$WE_SOURCE_DIR/config.json" "$WE_DIR/config.json"
    ln -sfn "$WE_SOURCE_DIR/assets" "$WE_DIR/assets"
    ln -sfn "$WE_SOURCE_DIR/projects/defaultprojects" "$WE_DIR/projects/defaultprojects"
}

link_real_steam() {
    local rel
    for rel in .steam .local/share/Steam; do
        if [ -e "$REAL_HOME/$rel" ]; then
            mkdir -p "$(dirname "$HOME_DIR/$rel")"
            ln -sfn "$REAL_HOME/$rel" "$HOME_DIR/$rel"
        fi
    done
}

build_home() {
    mkdir -p "$HOME_DIR/.config" "$HOME_DIR/.cache" "$HOME_DIR/.local/share" "$STATE/tmp"
    mkdir -p "$RUNTIME_DIR"
    chmod 700 "$RUNTIME_DIR"
    if [ "$START_STEAM" = 1 ]; then
        link_real_steam
    fi
}

write_bus_config() { # A bus with no service folders cannot start the desktop portal, which would open links in the real session.
    cat > "$STATE/bus.conf" <<BUS
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$STATE/tmp</listen>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
BUS
}

build_layout() {
    build_home
    write_bus_config
    write_shims
    build_engine_dir
}

write_config() {
    local config_dir="$HOME_DIR/.config/linux-wallpaperengine-gui"
    local config pair key value
    mkdir -p "$config_dir"
    config="$(jq -cn --arg we "$WE_DIR" --arg workshop "$LIBRARY_WORKSHOP_DIR" --arg engine "$BIN_DIR/linux-wallpaperengine" \
        '{wallpaperEngineDir: $we, workshopDir: $workshop, customExecutableLocation: $engine}')"
    for pair in "${START_CONFIG[@]}"; do
        key="${pair%%=*}"
        value="${pair#*=}"
        config="$(jq -c --arg key "$key" --argjson value "$value" '.[$key] = $value' <<<"$config")"
    done
    printf '%s\n' "$config" > "$config_dir/config.json"
}

assert_isolated() {
    [ "$SOCK" != "$REAL_SOCKET" ] || die "socket path resolves to the real $REAL_SOCKET"
    [ "$HOME_DIR" != "$REAL_HOME" ] || die "isolated HOME equals the real home"
}

assert_not_running() {
    [ ! -f "$STATE/display" ] || die "already running in $STATE (run stop first)"
}

find_free_display() {
    local number
    for ((number = DISPLAY_FIRST; number <= DISPLAY_LAST; number++)); do
        if [ ! -e "/tmp/.X${number}-lock" ] && [ ! -S "/tmp/.X11-unix/X${number}" ]; then
            echo "$number"
            return 0
        fi
    done
    die "no free display in :$DISPLAY_FIRST..:$DISPLAY_LAST"
}

set_isolated_env() { # DISPLAY_NUMBER
    ISO_ENV=(
        "LWPE_GUI_HARNESS_DIR=$STATE"
        "HOME=$HOME_DIR"
        "XDG_CONFIG_HOME=$HOME_DIR/.config"
        "XDG_CACHE_HOME=$HOME_DIR/.cache"
        "XDG_DATA_HOME=$HOME_DIR/.local/share"
        "XDG_RUNTIME_DIR=$RUNTIME_DIR"
        "TMPDIR=$STATE/tmp"
        "PATH=$BIN_DIR:$PATH"
        "DISPLAY=:$1"
        "XDG_SESSION_TYPE=x11"
        "LWPE_GUI_QT_UI=$START_APP"
    )
}

# ============================
# Processes
# ============================

start_xvfb() { # DISPLAY_NUMBER SIZE
    env "${ISO_ENV[@]}" setsid Xvfb ":$1" -screen 0 "${2}x24" -nolisten tcp > "$STATE/xvfb.log" 2>&1 9>&- &
    record_process xvfb "$!" group
}

wait_xvfb() {
    local deadline=$((SECONDS + 10))
    until xdotool getdisplaygeometry >/dev/null 2>&1; do
        (( SECONDS < deadline )) || die "Xvfb did not come up, see $STATE/xvfb.log"
        sleep "$TICK"
    done
}

start_backend() {
    local -a args=()
    if [ "$START_NO_WINDOW" = 1 ]; then
        args+=(--minimized)
    fi
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS "${ISO_ENV[@]}" \
        setsid dbus-run-session --config-file="$STATE/bus.conf" -- "$START_BACKEND" "${args[@]}" >> "$STATE/backend.log" 2>&1 &
    record_process backend "$!" group
}

is_harness_process() { # PID: the process carries this state dir in its environment
    tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | grep -qxF "LWPE_GUI_HARNESS_DIR=$STATE"
}

wait_gone() { # PID
    local tick
    for ((tick = 0; tick < STOP_TICKS; tick++)); do
        is_alive "$1" || return 0
        sleep "$TICK"
    done
    return 1
}

stop_process() { # NAME PID KIND
    local name="$1" pid="$2" kind="$3"
    is_alive "$pid" || return 0
    if ! is_harness_process "$pid"; then
        say "skipped $name ($pid): not started by this harness"
        return 0
    fi
    if [ "$kind" = group ]; then
        [ "$(ps -o pgid= -p "$pid" | tr -d ' ')" = "$pid" ] || die "$name ($pid) is not its own process group"
        kill -TERM -- "-$pid" 2>/dev/null || true
    else
        kill -TERM "$pid" 2>/dev/null || true
    fi
    if ! wait_gone "$pid"; then
        kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
        wait_gone "$pid" || die "$name ($pid) did not stop"
    fi
    say "stopped $name ($pid)"
}

# ============================
# Readiness
# ============================

window_ids() {
    xdotool search --onlyvisible --class "$APP_CLASS_PATTERN" 2>/dev/null || true
}

is_nonblank() { # PNG
    local deviation
    deviation="$(magick "$1" -format '%[fx:standard_deviation]' info:)"
    awk -v value="$deviation" -v min="$NONBLANK_MIN_DEVIATION" 'BEGIN { exit !(value > min) }'
}

capture_area() { # OUT [WxH+X+Y]
    local out="$1"
    local -a crop=()
    if [ -n "${2:-}" ]; then
        crop=(-crop "$2" +repage)
    fi
    import -silent -window root "${crop[@]}" "$out"
}

paint_ready() {
    capture_area "$STATE/ready-a.png"
    sleep "$SHOT_GAP"
    capture_area "$STATE/ready-b.png"
    is_nonblank "$STATE/ready-a.png" && is_nonblank "$STATE/ready-b.png"
}

socket_answers_ping() {
    [ -S "$SOCK" ] && grep -q '"result":"pong"' <<<"$(rpc_reply ping '{}')"
}

ready_check() {
    if [ "$START_NO_WINDOW" = 1 ]; then
        socket_answers_ping
    else
        [ -n "$(window_ids)" ] && paint_ready
    fi
}

wait_ready() { # STARTED_AT
    local deadline=$((SECONDS + READY_TIMEOUT)) pid
    pid="$(backend_pid)"
    until ready_check; do
        is_alive "$pid" || die "backend exited before ready, see $STATE/backend.log"
        (( SECONDS < deadline )) || die "not ready after $READY_TIMEOUT s"
        sleep "$TICK"
    done
    say "ready in $(elapsed "$1") s"
}

# ============================
# Start and stop
# ============================

parse_start_args() {
    local -a build=()
    START_BACKEND="$DEFAULT_BACKEND"
    START_APP="$(newest_app "$REPO_DIR/build")"
    START_CONFIG=()
    while [ $# -gt 0 ]; do
        case "$1" in
            --build-dir) build=("$2"); shift 2 ;;
            --backend) START_BACKEND="$2"; shift 2 ;;
            --app) START_APP="$2"; shift 2 ;;
            --size) START_SIZE="$2"; shift 2 ;;
            --config) START_CONFIG+=("$2"); shift 2 ;;
            --no-window) START_NO_WINDOW=1; shift ;;
            --steam) START_STEAM=1; shift ;;
            --engine) START_ENGINE="$2"; shift 2 ;;
            *) die "unknown start option: $1" ;;
        esac
    done
    case "$START_ENGINE" in
        azpepoze|almamu) ;;
        *) die "bad --engine '$START_ENGINE' (want azpepoze or almamu)" ;;
    esac
    if [ "${#build[@]}" -gt 0 ]; then
        START_BACKEND="${build[0]}/dev/lwpe-gui-backend"
        START_APP="$(newest_app "${build[0]}")"
    fi
    [[ "$START_SIZE" =~ ^[0-9]+x[0-9]+$ ]] || die "bad --size '$START_SIZE' (want WxH)"
}

require_start_tools() {
    local tool
    for tool in Xvfb xdotool import magick ffmpeg montage socat jq setsid dbus-run-session xprop; do
        require_tool "$tool"
    done
    require_file "$START_BACKEND"
    require_file "$START_APP"
}

cmd_start() {
    local number started
    parse_start_args "$@"
    require_start_tools
    init_state_dir
    assert_not_running
    assert_isolated
    build_layout
    write_config
    started="$(now)"
    exec 9> "$DISPLAY_LOCK"
    flock 9
    number="$(find_free_display)"
    printf '%s\n' "$number" > "$STATE/display"
    export DISPLAY=":$number"
    set_isolated_env "$number"
    start_xvfb "$number" "$START_SIZE"
    wait_xvfb
    exec 9>&-
    say "no window manager started (none installed); focus uses xdotool windowfocus"
    start_backend
    wait_ready "$started"
}

stop_all_recorded() {
    local name pid kind
    [ -f "$STATE/processes" ] || return 0
    while read -r name pid kind; do
        stop_process "$name" "$pid" "$kind"
    done < <(tac "$STATE/processes")
}

cmd_stop() {
    load_state
    stop_all_recorded
    rm -f "$STATE/display" "$STATE/processes"
    say "stopped harness in $STATE"
}

# ============================
# Input
# ============================

# A debug and a release build can both exist; the older one would test old code.
newest_app() {
    ls -t "$1"/linux/x86_64/{debug,release}/"$APP_NAME" 2>/dev/null | head -n 1 || true
}

focus_app() {
    local id
    id="$(window_ids | head -n 1)"
    if [ -n "$id" ]; then
        xdotool windowfocus "$id"
    fi
}

cmd_click() {
    require_running
    xdotool mousemove --sync "${1:?click needs X}" "${2:?click needs Y}" click "${3:-1}"
}

cmd_drag() { # X1 Y1 X2 Y2 [STEPS]: press at the first point, move in steps, release at the second
    require_running
    local x1="${1:?drag needs X1}" y1="${2:?drag needs Y1}" x2="${3:?drag needs X2}" y2="${4:?drag needs Y2}"
    local steps="${5:-20}" i x y
    xdotool mousemove --sync "$x1" "$y1" mousedown 1
    for (( i = 1; i <= steps; i++ )); do
        x=$(( x1 + (x2 - x1) * i / steps ))
        y=$(( y1 + (y2 - y1) * i / steps ))
        xdotool mousemove --sync "$x" "$y"
        sleep "$TICK"
    done
    xdotool mouseup 1
}

cmd_move() {
    require_running
    xdotool mousemove --sync "${1:?move needs X}" "${2:?move needs Y}"
}

cmd_scroll() { # X Y N: positive N scrolls up, negative scrolls down
    require_running
    local x="${1:?scroll needs X}" y="${2:?scroll needs Y}" count="${3:?scroll needs N}"
    local button=4
    if (( count < 0 )); then
        button=5
        count=$(( -count ))
    fi
    xdotool mousemove --sync "$x" "$y" click --repeat "$count" "$button"
}

cmd_type() {
    require_running
    focus_app
    xdotool type --delay 20 "${1:?type needs TEXT}"
}

cmd_key() {
    require_running
    focus_app
    xdotool key "${1:?key needs KEY}"
}

# ============================
# Capture
# ============================

zoom_image() { # OUT N
    magick "$1" -filter point -resize "$(( $2 * 100 ))%" "$1"
}

cmd_shot() {
    require_running
    local out="${1:?shot needs OUT.png}"
    local geometry="" zoom=""
    shift
    while [ $# -gt 0 ]; do
        case "$1" in
            --zoom) zoom="${2:?--zoom needs N}"; shift 2 ;;
            *) geometry="$1"; shift ;;
        esac
    done
    if [ -n "$geometry" ]; then
        parse_geometry "$geometry"
    fi
    capture_area "$out" "$geometry"
    if [ -n "$zoom" ]; then
        zoom_image "$out" "$zoom"
    fi
    say "saved $out"
}

pick_evenly() { # TOTAL MAX: prints the frame indexes to keep
    local total="$1" max="$2" index
    if (( total <= max )); then
        for ((index = 0; index < total; index++)); do echo "$index"; done
        return 0
    fi
    for ((index = 0; index < max; index++)); do
        echo $(( index * (total - 1) / (max - 1) ))
    done
}

write_contact_sheet() { # OUTDIR
    local outdir="$1"
    local -a frames=("$outdir"/frame-*.png) args=()
    local total="${#frames[@]}" index
    (( total > 0 )) || die "no frames recorded in $outdir"
    while read -r index; do
        args+=(-label "$(basename "${frames[$index]}" .png)" "${frames[$index]}")
    done < <(pick_evenly "$total" "$RECORD_MAX_FRAMES")
    montage -font "$CONTACT_FONT" -pointsize 14 "${args[@]}" -tile 8x -geometry 320x180+4+4 "$outdir/contact-sheet.png"
    say "contact sheet $outdir/contact-sheet.png ($total frames recorded)"
}

cmd_record() {
    require_running
    local outdir="${1:?record needs OUTDIR}" seconds="${2:?record needs SECONDS}"
    local fps="$RECORD_DEFAULT_FPS" geometry="" started ffmpeg_pid
    shift 2
    while [ $# -gt 0 ] && [ "$1" != -- ]; do
        case "$1" in
            --fps) fps="$2"; shift 2 ;;
            *) geometry="$1"; shift ;;
        esac
    done
    [ "${1:-}" = -- ] || die "record needs -- before the command to run"
    shift
    if [ -n "$geometry" ]; then
        parse_geometry "$geometry"
    else
        set_full_screen_geometry
    fi
    mkdir -p "$outdir"
    started="$(now)"
    ffmpeg -loglevel error -y -f x11grab -framerate "$fps" -video_size "${GEO_W}x${GEO_H}" \
        -i "$DISPLAY+$GEO_X,$GEO_Y" -t "$seconds" "$outdir/frame-%04d.png" &
    ffmpeg_pid="$!"
    record_process ffmpeg "$ffmpeg_pid" single
    sleep "$RECORD_LEAD"
    main "$@"
    wait "$ffmpeg_pid"
    write_contact_sheet "$outdir"
    say "recorded in $(elapsed "$started") s"
}

# ============================
# Backend access
# ============================

rpc_reply() { # METHOD PARAMS_JSON
    local request
    request="$(jq -cn --arg method "$1" --argjson params "$2" '{id: 1, method: $method, params: $params}')"
    printf '%s\n' "$request" | timeout 10 socat -T 2 - "UNIX-CONNECT:$SOCK" | jq -c 'select(.id == 1)' | sed -n '1p' || true
}

cmd_rpc() {
    load_state
    local method="${1:?rpc needs METHOD}" params="${2:-}" reply
    [ -n "$params" ] || params='{}'
    reply="$(rpc_reply "$method" "$params")"
    [ -n "$reply" ] || die "no reply for $method on $SOCK"
    say "$reply"
}

cmd_logs() {
    load_state
    cat -- "$STATE/backend.log"
}

cmd_engine_log() {
    load_state
    cat -- "$STATE/engine.log" 2>/dev/null || say "(no engine calls yet)"
}

cmd_config() {
    load_state
    cat -- "$HOME_DIR/.config/linux-wallpaperengine-gui/config.json"
}

cmd_windows() {
    require_running
    local id icon
    for id in $(window_ids); do
        say "window $id"
        xprop -id "$id" WM_CLASS
        xprop -id "$id" _GTK_APPLICATION_ID
        icon="$(xprop -id "$id" _NET_WM_ICON | sed -n 's/.*= \([0-9]*\), \([0-9]*\),.*/\1x\2/p')"
        say "_NET_WM_ICON first size: ${icon:-not set}"
    done
}

cmd_close_window() {
    require_running
    local id
    id="$(window_ids | head -n 1)"
    [ -n "$id" ] || die "no visible app window"
    xdotool windowquit "$id"
}

# Runs the isolated backend once with the given arguments (for example --quit) and returns its exit code.
# Works with or without a running harness; it uses the same isolated env as start, so the PATH shims apply.
cmd_run_backend() {
    load_state
    [ -d "$BIN_DIR" ] || die "no harness layout in $STATE (run start first)"
    require_file "$DEFAULT_BACKEND"
    local display=""
    [ -f "$STATE/display" ] && display="$(cat "$STATE/display")"
    set_isolated_env "${display:-$DISPLAY_FIRST}"
    env "${ISO_ENV[@]}" sh -c 'printf "TMPDIR=%s\nkillall=%s\n" "$TMPDIR" "$(command -v killall)"'
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS "${ISO_ENV[@]}" \
        "$DEFAULT_BACKEND" "$@"
}

# ============================
# Entry point
# ============================

usage() {
    die "usage: ui-harness.sh start|stop|click|move|drag|scroll|type|key|shot|record|rpc|run-backend|logs|engine-log|config|windows|close-window (see README.md)"
}

main() {
    local command="${1:-}"
    shift || true
    case "$command" in
        start) cmd_start "$@" ;;
        stop) cmd_stop ;;
        click) cmd_click "$@" ;;
        move) cmd_move "$@" ;;
        drag) cmd_drag "$@" ;;
        scroll) cmd_scroll "$@" ;;
        type) cmd_type "$@" ;;
        key) cmd_key "$@" ;;
        shot) cmd_shot "$@" ;;
        record) cmd_record "$@" ;;
        rpc) cmd_rpc "$@" ;;
        logs) cmd_logs ;;
        engine-log) cmd_engine_log ;;
        config) cmd_config ;;
        windows) cmd_windows ;;
        close-window) cmd_close_window ;;
        run-backend) cmd_run_backend "$@" ;;
        *) usage ;;
    esac
}

main "$@"
