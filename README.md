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

This app is the control panel. The wallpapers themselves are drawn by [linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine), so which wallpaper types play (scene, video, web) depends on that program.

| Area | Supported |
|---|---|
| Your library | Every wallpaper in your Wallpaper Engine and Workshop folders. Grid or list view, search, sort by name or date, filter by type, rating, source and tags. |
| Applying | Pick a screen and apply. Clone one wallpaper to all screens, or span it across them. Hover a card to preview it. |
| Wallpaper settings | Each wallpaper's own options (colors, sliders, toggles), with reset. |
| Steam Workshop | Browse, search, subscribe and download, with progress. Needs Steam running. |
| Playlists | Make, rename and edit playlists, change the wallpaper every N minutes in random order. "Random All" uses your whole library. |
| Engine options | FPS, scaling, clamping, transitions, disable particles, mouse and parallax, audio (mute, volume, auto-mute), pause when a full-screen app is open, custom arguments. |
| Desktop | Tray icon, start on login, last wallpaper restored at start, run a command when the wallpaper changes. |
| App | Logs page, UI colors that follow the current wallpaper, English, Russian, Thai and Chinese. |

> [!NOTE]
> Not done yet: playlist modes other than random, the resolution filter, and full-screen pause detection on Wayland (it uses `xprop`, so it only works on X11).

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
