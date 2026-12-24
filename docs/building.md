# Building from source

Build and run the app yourself. Back to the [README](../README.md).

## What the app needs

These must be installed for the app to run. If one is missing, the app stops before it opens and lists what is missing and the package to install on your distro:

| Package | Why | If missing |
|---|---|---|
| [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) | Draws the wallpapers | Nothing plays |
| Qt 6.5 or newer (Core, Gui, Network, Qml, Quick, Quick Controls 2, Quick Dialogs 2, Quick Layouts, Svg) | The window | The window does not open |
| `xrandr` | Finds your screens | No wallpaper is set |
| `libayatana-appindicator3` | Tray icon | The app does not start |
| GTK 3 | Tray icon | The app does not start |

These are optional. Without them, one feature stops working:

| Package | Feature |
|---|---|
| `xprop` | Pause the wallpaper when a full-screen app is open |
| `notify-send` (`libnotify`) | Desktop notifications |
| `killall` (`psmisc`) | Clean up stuck wallpaper processes |
| `zenity` or `kdialog` | Pop-up questions |
| `xdg-open` (`xdg-utils`) | Open the config file in your editor |

## Build tools

- [Go](https://go.dev/) 1.25 or newer
- [xmake](https://xmake.io/)
- A C++20 compiler
- Qt 6.5 or newer, with development files
- GTK3 and libayatana-appindicator development files, for the tray icon

On Debian or Ubuntu:

```bash
sudo apt install qt6-base-dev qt6-declarative-dev libgtk-3-dev libayatana-appindicator3-dev pkg-config clang lld
```

On Arch:

```bash
sudo pacman -S --needed go xmake qt6-base qt6-declarative qt6-svg gtk3 libayatana-appindicator pkgconf clang lld
```

Builds use Clang and link with lld. Release builds also use ThinLTO (cache in `build/.lto_cache`); debug builds skip LTO.

On other distros, run `xmake f -y -m release` from [Build](#build). If a build tool is missing, it stops and lists each missing tool with the package to install on your distro.

> [!TIP]
> Using Nix? `nix develop ./packaging/nix` opens a shell with every build tool. With direnv, run `direnv allow` once and it loads by itself.

## Build

```bash
git clone https://github.com/AzPepoze/linux-wallpaperengine-gui
cd linux-wallpaperengine-gui
xmake f -y -m release
xmake build
cd src/backend && go build -o ../../build/backend/linux-wallpaperengine-gui main.go && cd ../..
```

## Run

```bash
./build/backend/linux-wallpaperengine-gui
```

This starts the tray app, which opens the window. Add `--minimized` to start in the tray only.

## Packages

Packaging files live in `packaging/`, one folder per distro:

| Folder | Builds |
|---|---|
| `packaging/deb` | `.deb` with [nfpm](https://nfpm.goreleaser.com/) (`bash packaging/deb/build.sh`) |
| `packaging/rpm` | `.rpm` with [nfpm](https://nfpm.goreleaser.com/) (`bash packaging/rpm/build.sh`) |
| `packaging/arch` | Arch `.pkg.tar.zst` with `makepkg` (builds from this tree) |
| `packaging/appimage` | `.AppImage` |
| `packaging/tarball` | Portable `.tar.gz` |
| `packaging/nix` | Nix development shell |
| `packaging/shared` | Shared by every package: `lib/` (launcher, AppDir builder, nfpm config), `ci/` (scripts the GitHub workflows call) and `assets/` (desktop file, icon, app store info) |

### Arch package from this repo

Builds and installs a package from your working tree, including uncommitted changes:

1. Open a terminal in the repo.
2. Run the build:

```bash
cd packaging/arch
makepkg -si
```

3. `makepkg` asks for your password to install the package. The result is named `linux-wallpaperengine-gui-<version>-<release>-x86_64.pkg.tar.zst`.
4. Install `linux-wallpaperengine` separately (AUR), or the wallpapers will not play.

## Stuck?

| Problem | What to do |
|---|---|
| The app shows "Missing: …" and does not open | Install the packages on each "Install:" line, then start the app again. |
| `xmake f` stops with "Missing: …" | Install the packages it lists, then run `xmake f -y -m release` again. |
| The check is wrong for your system and blocks the app | Start it with `LWPE_GUI_SKIP_DEPS_CHECK=1 linux-wallpaperengine-gui`, and open an issue with the message. |

The list of what is checked, with the package names per distro, is `src/backend/internal/platform/requirements/deps.tsv`. Packages, the app and the build all read this one file.
