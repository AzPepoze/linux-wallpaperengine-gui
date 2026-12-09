<h1 align="center">
  <img src="showcase/preview-logo.png" alt="Logo" width="128" height="128" style="border-radius: 20px;"/><br>
  ✦ LINUX WALLPAPER ENGINE GUI ✦
</h1>

<p align="center">
  <strong>◈ A graphical user interface for managing wallpapers for [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) ◈</strong>
  <br>
  <strong>◈ Powered by Go (Backend) and Qt 6 (Frontend) ◈</strong>
</p>

<p align="center">
  <a href="https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest">
    <img src="https://img.shields.io/github/v/release/AzPepoze/linux-wallpaperengine-gui?style=for-the-badge&label=%E2%97%88%20RELEASE%20%E2%97%88&labelColor=%23181818&color=%23007bff" alt="Latest Release">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/AzPepoze/linux-wallpaperengine-gui?style=for-the-badge&label=%E2%97%88%20LICENSE%20%E2%97%88&labelColor=%23181818&color=%23007bff" alt="License">
  </a>
  <a href="https://github.com/AzPepoze/linux-wallpaperengine-gui/stargazers">
    <img src="https://img.shields.io/github/stars/AzPepoze/linux-wallpaperengine-gui?style=for-the-badge&label=%E2%97%88%20STARS%20%E2%97%88&labelColor=%23181818&color=%23007bff" alt="Stars">
  </a>
  <a href="https://aur.archlinux.org/packages/linux-wallpaperengine-gui-git">
    <img src="https://img.shields.io/aur/popularity/linux-wallpaperengine-gui-git?style=for-the-badge&label=%E2%97%88%20AUR%20POPULARITY%20%E2%97%88&labelColor=%23181818&color=%23007bff" alt="AUR Popularity">
  </a>
  <a href="https://aur.archlinux.org/packages/linux-wallpaperengine-gui-git">
    <img src="https://img.shields.io/aur/votes/linux-wallpaperengine-gui-git?style=for-the-badge&label=%E2%97%88%20AUR%20VOTES%20%E2%97%88&labelColor=%23181818&color=%23007bff" alt="AUR Votes">
  </a>
</p>

## CONTENTS

- [CONTENTS](#contents)
- [SCREENSHOTS](#screenshots)
- [FEATURES](#features)
- [MEMORY EFFICIENCY](#memory-efficiency)
- [REQUIREMENTS](#requirements)
- [INSTALLATION](#installation)
  - [Arch Linux (AUR)](#arch-linux-aur)
  - [Nix Flakes](#nix-flakes)
  - [Other Distributions](#other-distributions)
- [USAGE](#usage)
  - [Options](#options)
- [BUILD FROM SOURCE](#build-from-source)
- [DEVELOPMENT](#development)
- [MORE](#more)
- [STONKS!](#stonks)

> [!NOTE]
> This GUI is also compatible with my [linux-wallpaperengine](https://github.com/AzPepoze/linux-wallpaperengine).
>
> It's a [C++](https://isocpp.org/) (with [sokol](https://github.com/floooh/sokol)) implementation of Wallpaper Engine for Linux. It's still in early development and missing some features. Maybe you want to check it out!

## SCREENSHOTS

|           Main Window           |
| :-----------------------------: |
| ![Main Window](showcase/main.png) |

|          Main Window (List)          |
| :----------------------------------: |
| ![Main Window](showcase/main-list.png) |

|        Display Settings        |
| :----------------------------: |
| ![Details](showcase/display.png) |

|            WORKSHOP            |
| :-----------------------------: |
| ![Details](showcase/workshop.png) |

|          PLAYLIST          |
| :--------------------------------------: |
| ![Details](showcase/playlist.png) |

|          PLAYLIST - SETTING          |
| :--------------------------------------: |
| ![Details](showcase/playlist-setting.png) |

|          WORKSHOP - DOWNLOADING          |
| :--------------------------------------: |
| ![Details](showcase/workshop-download.jpg) |

|               Settings               |
| :----------------------------------: |
| ![Select Screen](showcase/setting.png) |

## FEATURES

| Feature | Description |
|---------|-------------|
| Wallpaper Management | Browse and select wallpapers from your Steam Workshop content |
| Steam Workshop Integration | Search and download wallpapers directly from Steam Workshop |
| Playlist Support | Create and manage playlists including dynamic "Random All" |
| Wallpaper Properties | Adjust individual wallpaper settings |
| Multi-Monitor Support | Choose which screen to apply wallpapers to |
| Auto-Save & Auto-Run | Remembers and applies last used wallpaper on startup |
| Native Wayland Support | Optional native Wayland mode for fixing scaling issues |
| Customizable Settings | Edit settings or raw JSON config |
| System Tray | Minimize to tray for seamless background operation |

## MEMORY EFFICIENCY

The app runs as two processes, each with one job:

- **Go backend:** tray icon, configuration and wallpaper management. It keeps running in the tray.
- **Qt 6 UI:** started only when you open the window. When you hide it, the UI process exits and frees its memory. The backend keeps your wallpapers running.

## REQUIREMENTS

> [!IMPORTANT]
> Requires (fails without):
>
> - [linux-wallpaperengine (Almamu)](https://github.com/Almamu/linux-wallpaperengine) or [linux-wallpaperengine (AzPepoze)](https://github.com/AzPepoze/linux-wallpaperengine) (still missing some features) — renders the wallpapers
> - Qt 6.5 or newer runtime: Core, Gui, Network, Qml, Quick, Quick Controls 2, Quick Dialogs 2, Quick Layouts
> - `xrandr` — detects connected screens (`get-screens` fails, no wallpaper applied)
> - `libayatana-appindicator3` (`libayatana-appindicator3.so.1`) — system tray support (backend won't start)
>
> Optional (feature degraded if missing):
>
> - `xprop` — fullscreen pause detection
> - `notify-send` (`libnotify`) — desktop notifications
> - `killall` (`psmisc`) — cleanup of stale engine processes
> - `zenity` (GNOME/GTK) or `kdialog` (KDE) — prompting dialogs
> - `xdg-open` (`xdg-utils`) — open config file in editor

## INSTALLATION

### Arch Linux (AUR)

Install using your favorite AUR helper:

```bash
# Using yay
yay -S linux-wallpaperengine-gui-git

# Using paru
paru -S linux-wallpaperengine-gui-git
```

### Nix Flakes

If you use [Nix](https://nixos.org/), this repository provides a flake in `packaging/nix` with a development shell containing the build requirements (`go`, `xmake`, Qt 6, `pkg-config`, `gtk3`, `libayatana-appindicator`), plus `golangci-lint`, so you don't need to install anything manually.

**With Nix installed:**
```bash
nix develop ./packaging/nix
```
This drops you into a shell with all the dependencies. Continue with the build steps below.

**With [direnv](https://direnv.net/) installed:**
```bash
direnv allow
```
This automatically loads the same shell whenever you `cd` into the project directory.

Thanks to [@Maxxavec2x](https://github.com/Maxxavec2x)!

### Other Distributions

Download the latest pre-built packages (deb, rpm) from the [**Releases**](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest) page.

## USAGE

Launch it from your application menu or via terminal:

```bash
linux-wallpaperengine-gui [options]
```

### Options

| Option | Description |
|--------|-------------|
| `--minimized` | Starts the application minimized in the system tray. |
| `--native-wayland` | Makes the Qt UI use native Wayland instead of XWayland to solve fractional scaling issues (only works on Wayland sessions) |

## BUILD FROM SOURCE

**Requirements:**

- [Go](https://go.dev/) 1.25+
- [xmake](https://xmake.io/)
- Qt 6.5 or newer development packages (`qt6-base-dev` and `qt6-declarative-dev` on Debian/Ubuntu)
- Qt SVG image plugin, needed for the Steam icon (`qt6-svg` on Arch; the Debian/Ubuntu package name is unverified)
- A C++20 compiler
- GTK3 and libayatana-appindicator development headers, required to compile the systray integration:
  - Debian/Ubuntu: `sudo apt install libgtk-3-dev libayatana-appindicator3-dev pkg-config`
  - Other distros: install the packages providing `gtk+-3.0` and `ayatana-appindicator3-0.1` via `pkg-config`

1. **Clone & Enter:**
   ```bash
   git clone https://github.com/AzPepoze/linux-wallpaperengine-gui
   cd linux-wallpaperengine-gui
   ```
2. **Build the Qt UI:**
   ```bash
   xmake f -y -m release
   xmake build -j
   ```
   The UI binary is `build/linux/x86_64/release/linux-wallpaperengine-gui-qt`.
3. **Build the Go backend:**
   ```bash
   cd src/backend
   go build -o ../../build/backend/linux-wallpaperengine-gui main.go
   ```
4. **Run:**
   ```bash
   ./build/backend/linux-wallpaperengine-gui
   ```
   The backend starts the Qt UI. Add `--minimized` to start in the tray.

## DEVELOPMENT

Run the checks:

```bash
xmake checks            # backend and Qt
xmake checks --backend  # Go: gofmt, vet, golangci-lint and tests
xmake checks --qt       # Qt: xmake build and tests
xmake lint              # gofmt, vet, golangci-lint, clang-format and qmllint
xmake fmt               # format Go and C++ sources (QML is not formatted)
```

Or run the tests directly:

```bash
QT_QPA_PLATFORM=offscreen xmake test
cd src/backend && go test ./...
```

Translations live in `assets/i18n/locales`. Edit English first, then run `utils/i18n-generate.sh`; `utils/i18n-check.sh` reports missing keys. The version is stored in `VERSION` and updated with `utils/set-version.sh`.

## MORE

| Page | Topic |
|------|-------|
| [Backend API](docs/backend-api.md) | Unix socket protocol between the Go backend and the Qt UI |
| [Steam module](docs/steam.md) | Steam Workshop integration in the Qt UI |

## STONKS!

<div align="center">
  <a href="https://www.star-history.com/#AzPepoze/linux-wallpaperengine-gui&type=date&legend=top-left">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=AzPepoze/linux-wallpaperengine-gui&type=date&theme=dark&legend=top-left" />
      <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=AzPepoze/linux-wallpaperengine-gui&type=date&legend=top-left" />
      <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=AzPepoze/linux-wallpaperengine-gui&type=date&legend=top-left" width="600" />
    </picture>
  </a>
  <br>
  <br>
  <strong>✦ Made with ♥︎ by AzPepoze ✦</strong>
</div>
