# Building from source

Build and run the app yourself. Back to the [README](../README.md).

## What the app needs

These must be installed for the app to run:

| Package | Why | If missing |
|---|---|---|
| [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) | Draws the wallpapers | Nothing plays |
| Qt 6.5 or newer (Core, Gui, Network, Qml, Quick, Quick Controls 2, Quick Dialogs 2, Quick Layouts, Svg) | The window | The window does not open |
| `xrandr` | Finds your screens | No wallpaper is set |
| `libayatana-appindicator3` | Tray icon | The app does not start |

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
sudo apt install qt6-base-dev qt6-declarative-dev libgtk-3-dev libayatana-appindicator3-dev pkg-config
```

On other distros, install the packages that give `pkg-config` the names `gtk+-3.0` and `ayatana-appindicator3-0.1`.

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
| `packaging/debian-fedora` | `.deb` and `.rpm` with [nfpm](https://nfpm.goreleaser.com/) |
| `packaging/arch` | Arch `.pkg.tar.zst` with `makepkg` (builds from this tree) |
| `packaging/appimage` | `.AppImage` |
| `packaging/portable` | Portable `.zip` |
| `packaging/nix` | Nix development shell |
| `packaging/common` | Files every package shares (app store info) |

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
