#!/usr/bin/env bash
# ============================
# Config
# ============================
set -euo pipefail

readonly CLK_TCK="$(getconf CLK_TCK)"
readonly SAMPLE_INTERVAL_SECONDS=1
readonly KILL_GRACE_SECONDS=2
readonly KB_PER_MB=1024
readonly BYTES_PER_MB=1048576
readonly QT_LIB_PATTERN='qt6|libQt6'
readonly STAT_UTIME_INDEX=11
readonly STAT_STIME_INDEX=12

# ============================
# Helpers
# ============================

usage() {
    cat >&2 <<'EOF'
usage:
  measure.sh [--header] <label> <seconds> -- <command...>
  measure.sh [--header] [--disk <path>] [--libs <binary>]
EOF
    exit 2
}

print_header() {
    printf '| app | procs | RSS avg MB | RSS peak MB | CPU avg %% |\n'
    printf '|---|---|---|---|---|\n'
}

tree_pids() {
    local root=$1 pid ppid kid
    local -a queue=("$root")
    local -A kids=()
    while read -r pid ppid; do
        kids[$ppid]+=" $pid"
    done < <(ps -e -o pid=,ppid=)
    while (( ${#queue[@]} > 0 )); do
        pid=${queue[0]}
        queue=("${queue[@]:1}")
        if [[ -d /proc/$pid ]]; then
            echo "$pid"
        fi
        for kid in ${kids[$pid]:-}; do
            queue+=("$kid")
        done
    done
}

rss_kb() {
    if (( $# == 0 )); then
        echo 0
        return
    fi
    local list
    list=$(IFS=,; echo "$*")
    { ps -o rss= -p "$list" 2>/dev/null || true; } | awk '{ s += $1 } END { print s + 0 }'
}

proc_ticks() {
    local stat rest
    local -a fields
    if ! read -r stat < "/proc/$1/stat" 2>/dev/null; then
        return 1
    fi
    rest=${stat##*) }
    read -ra fields <<< "$rest"
    echo $(( ${fields[STAT_UTIME_INDEX]} + ${fields[STAT_STIME_INDEX]} ))
}

qt_lib_files() {
    ldd "$1" | awk '$3 ~ /^\// { print $3 }' | { grep -E "$QT_LIB_PATTERN" || true; } \
        | xargs -r realpath | sort -u
}

print_row() {
    local label=$1 procs=$2 rss_sum=$3 secs=$4 rss_peak=$5 ticks=$6 start=$7 end=$8
    awk -v l="$label" -v p="$procs" -v rs="$rss_sum" -v n="$secs" -v pk="$rss_peak" \
        -v t="$ticks" -v c="$CLK_TCK" -v a="$start" -v b="$end" \
        -v mb="$KB_PER_MB" 'BEGIN {
            printf "| %s | %d | %.1f | %.1f | %.1f |\n", l, p, rs / n / mb, pk / mb, t / c / (b - a) * 100
        }'
}

# ============================
# State
# ============================

declare -A PREV_TICKS=()
SAMPLE_PROCS=0
SAMPLE_RSS_KB=0
SAMPLE_TICKS=0

# ============================
# Main logic
# ============================

sample_tree() {
    local root=$1 pid ticks
    local -a pids=()
    mapfile -t pids < <(tree_pids "$root")
    SAMPLE_PROCS=${#pids[@]}
    SAMPLE_RSS_KB=$(rss_kb "${pids[@]}")
    SAMPLE_TICKS=0
    for pid in "${pids[@]}"; do
        if ! ticks=$(proc_ticks "$pid"); then
            continue
        fi
        SAMPLE_TICKS=$(( SAMPLE_TICKS + ticks - ${PREV_TICKS[$pid]:-0} ))
        PREV_TICKS[$pid]=$ticks
    done
}

stop_tree() {
    local root=$1 pid
    local -a pids=()
    mapfile -t pids < <(tree_pids "$root")
    for pid in "${pids[@]}"; do
        kill -TERM "$pid" 2>/dev/null || true
    done
    sleep "$KILL_GRACE_SECONDS"
    for pid in "${pids[@]}"; do
        if kill -0 "$pid" 2>/dev/null; then
            kill -KILL "$pid" 2>/dev/null || true
        fi
    done
    wait "$root" 2>/dev/null || true
}

run_measure() {
    local label=$1 seconds=$2 root i start end
    local -i procs_max=0 rss_sum=0 rss_peak=0 ticks_sum=0
    shift 3
    start=$(date +%s.%N)
    "$@" >&2 &
    root=$!
    sample_tree "$root"
    for (( i = 0; i < seconds; i++ )); do
        sleep "$SAMPLE_INTERVAL_SECONDS"
        sample_tree "$root"
        if (( SAMPLE_PROCS > procs_max )); then
            procs_max=$SAMPLE_PROCS
        fi
        rss_sum+=SAMPLE_RSS_KB
        if (( SAMPLE_RSS_KB > rss_peak )); then
            rss_peak=$SAMPLE_RSS_KB
        fi
        ticks_sum+=SAMPLE_TICKS
    done
    end=$(date +%s.%N)
    stop_tree "$root"
    print_row "$label" "$procs_max" "$rss_sum" "$seconds" "$rss_peak" "$ticks_sum" "$start" "$end"
}

print_disk() {
    local mb
    mb=$(du -sm -- "$1" | cut -f1)
    echo "disk $1: $mb"
}

print_libs() {
    local bytes mb
    bytes=$(qt_lib_files "$1" | xargs -r du -cb -- | tail -n 1 | cut -f1)
    mb=$(awk -v b="${bytes:-0}" -v m="$BYTES_PER_MB" 'BEGIN { printf "%.1f", b / m }')
    echo "qt libs: $mb"
}

# ============================
# Entry point
# ============================

main() {
    local header=0 disk="" libs=""
    local -a rest=()
    while (( $# > 0 )); do
        case "$1" in
            --header) header=1; shift ;;
            --disk) (( $# >= 2 )) || usage; disk=$2; shift 2 ;;
            --libs) (( $# >= 2 )) || usage; libs=$2; shift 2 ;;
            *) break ;;
        esac
    done
    rest=("$@")
    if (( ${#rest[@]} > 0 )); then
        (( ${#rest[@]} >= 4 )) && [[ ${rest[1]} =~ ^[1-9][0-9]*$ && ${rest[2]} == -- ]] || usage
    elif [[ -z $disk && -z $libs ]]; then
        usage
    fi
    if (( header )); then
        print_header
    fi
    if (( ${#rest[@]} > 0 )); then
        run_measure "${rest[@]}"
    fi
    if [[ -n $disk ]]; then
        print_disk "$disk"
    fi
    if [[ -n $libs ]]; then
        print_libs "$libs"
    fi
}

main "$@"
