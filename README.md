<h1 align="center">
  <img src="showcase/preview-logo.png" alt="Logo" width="128" height="128" style="border-radius: 20px;"/><br>
  ✦ LINUX WALLPAPER ENGINE GUI ✦
</h1>

<p align="center">
  <strong>◈ An app to pick, tweak and play Wallpaper Engine wallpapers on Linux ◈</strong>
  <br>
  <strong>◈ Uses <a href="https://github.com/Almamu/linux-wallpaperengine">linux-wallpaperengine</a> to draw them ◈</strong>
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

## What it supports

```
 this app (pick, tweak)  ──▶  linux-wallpaperengine (draws it)  ──▶  your desktop
```

Which wallpaper types play (scene, video, web) depends on linux-wallpaperengine.

**Library**
- Grid or list view
- Search, sort, filter (type, rating, tags)
- Hover a card to preview it

**Screens**
- One wallpaper per screen
- Clone to all screens, or span across them

**Wallpaper settings**
- Each wallpaper's own options
- Reset one or all

**Steam Workshop** (needs Steam running)
- Browse and search
- Subscribe and download

**Playlists**
- Change wallpaper every N minutes
- "Random All" for your whole library

**Engine options**
- FPS, scaling, transitions
- Sound: mute, volume
- Pause when a game is full screen

**Desktop**
- Tray icon
- Start on login
- Run a command when the wallpaper changes

**Languages:** English, Russian, Thai, Chinese

> [!NOTE]
> Not done yet:
> - Playlist order other than random
> - Resolution filter
> - On Wayland, playlists keep switching wallpapers while a game is full screen (works on X11)

## Screenshots

| Main window | List view |
|:-:|:-:|
| ![Main window](showcase/main.png) | ![List view](showcase/main-list.png) |
| **Screens** | **Settings** |
| ![Screens](showcase/display.png) | ![Settings](showcase/setting.png) |
| **Workshop** | **Downloading** |
| ![Workshop](showcase/workshop.png) | ![Downloading](showcase/workshop-download.jpg) |
| **Playlist** | **Playlist settings** |
| ![Playlist](showcase/playlist.png) | ![Playlist settings](showcase/playlist-setting.png) |

## Install

You need two things:

1. **Wallpaper Engine** bought on Steam, so your wallpapers are on disk.
2. **linux-wallpaperengine**, the program that draws the wallpapers: [Almamu's version](https://github.com/Almamu/linux-wallpaperengine), or [AzPepoze's version](https://github.com/AzPepoze/linux-wallpaperengine) (newer, still missing some features).

Then install this app:

| Distro | How |
|---|---|
| Arch Linux | `yay -S linux-wallpaperengine-gui-git` (or `paru -S ...`) |
| Debian, Ubuntu | Download the `.deb` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest) |
| Fedora | Download the `.rpm` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest) |
| Other | [Build it yourself](docs/building.md) |

> [!TIP]
> Something not working? Most problems come from a missing system package. See [what the app needs](docs/building.md#what-the-app-needs).

## Use

Open **Linux Wallpaper Engine GUI** from your app menu, or run:

```bash
linux-wallpaperengine-gui
```

| Option | What it does |
|---|---|
| `--minimized` | Start in the system tray, with no window. |
| `--native-wayland` | Use Wayland directly. Try this if the window looks blurry with screen scaling. |

Closing the window keeps your wallpaper playing. The app stays in the tray, and the window uses no memory while it's closed.

## More

| Page | For |
|---|---|
| [Building from source](docs/building.md) | Building and installing the app yourself |
| [Development](docs/development.md) | Working on the code: run, test, translate |
| [Contributing](CONTRIBUTING.md) | Reporting bugs and sending changes |

> [!NOTE]
> This app also works with [AzPepoze's linux-wallpaperengine](https://github.com/AzPepoze/linux-wallpaperengine), a C++ version of Wallpaper Engine for Linux. It is still young, but give it a try!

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
