<h1 align="center">
  <img src="showcase/preview-logo.png" alt="Logo" width="128" height="128" style="border-radius: 20px;"/><br>
  ✦ LINUX WALLPAPER ENGINE GUI ✦
</h1>

<p align="center">
  <strong>◈ A graphical user interface for managing wallpapers for linux-wallpaperengine ◈</strong>
  <br>
  <strong>◈ Works with <a href="https://github.com/Almamu/linux-wallpaperengine">Almamu's version</a> or <a href="https://github.com/AzPepoze/linux-wallpaperengine">AzPepoze's version</a> ◈</strong>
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

> [!NOTE]
> Since the day this app shipped with Electron, we all suffered in silence. You hate it. I hate it. So I (with AI) threw it out and reworked everything you see in Qt/QML. Electron will not be missed.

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

## Features

| Feature | Description |
|---------|-------------|
| Wallpaper Management | Browse, search, sort and filter wallpapers from your Steam Workshop content |
| Steam Workshop Integration | Search and download wallpapers directly from Steam Workshop (Steam must be running) |
| Wallpaper Properties | Adjust individual wallpaper settings |
| Multi-Monitor Support | Choose which screen to apply wallpapers to, or clone / span one wallpaper |
| Playlist Support | Create and manage playlists including dynamic "Random All" |
| Engine Settings | FPS, scaling, transitions, audio and fullscreen pause for linux-wallpaperengine |
| Wallpaper Change Hook | Run your own command when the wallpaper changes |
| Auto-Run | Start on login and apply the last used wallpaper |
| Native Wayland Support | Optional native Wayland mode for fixing scaling issues |
| System Tray | Minimize to tray for seamless background operation |
| Languages | English, Russian, Thai, Chinese and Spanish |

| Not supported yet | Note |
|---|---|
| Playlist order other than random | |
| Resolution filter | |
| Pausing playlists during fullscreen apps on Wayland | X11 only |

## Install

You need two things:

1. **Wallpaper Engine** bought on Steam, so your wallpapers are on disk.
2. **linux-wallpaperengine**, the program that draws the wallpapers. Pick one:
   - [My version](https://github.com/AzPepoze/linux-wallpaperengine): newer, still missing some features.
   - [Almamu's version](https://github.com/Almamu/linux-wallpaperengine).

You can use Steam from your distro or Flatpak Steam. If both are running, the app uses the one from your distro. Flatpak Steam is supported, but I have not tested it yet. If you have a problem, please [create an issue](https://github.com/AzPepoze/linux-wallpaperengine-gui/issues/new?template=bug_report.md).

Then install this app:

> [!TIP]
> Prefer your distro's section below if possible.

<details>
<summary><h3>One command (Arch, Debian, Ubuntu, Fedora, openSUSE)</h3></summary>

```bash
curl -fsSL https://raw.githubusercontent.com/AzPepoze/linux-wallpaperengine-gui/main/install/install.sh | bash
```

On Arch with `yay` or `paru`, it asks what to install: the release package, `linux-wallpaperengine-gui-bin` from the AUR, or `linux-wallpaperengine-gui-git` from the AUR.

Otherwise it installs the latest release:

- **Arch, Debian, Ubuntu, Fedora:** the distro package from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest).
- **openSUSE, other distros, or no distro package found:** the portable tar, in `~/.local/opt/linux-wallpaperengine-gui`. You get a menu entry and the `linux-wallpaperengine-gui` command in `~/.local/bin`.

Before it installs, it lists the system packages the app needs that are missing, and asks before it installs them. It asks for your password (`sudo`) only to install packages.

It does not install linux-wallpaperengine. It tells you if it is missing.

</details>

<details>
<summary><h3>Arch Linux (AUR)</h3></summary>

Two packages, pick one:

- `linux-wallpaperengine-gui-bin`: the latest release, ready-built (no build on your machine).
- `linux-wallpaperengine-gui-git`: the newest code, rebuilt from the repo.

```bash
yay -S linux-wallpaperengine-gui-bin
```

Or with `paru`:

```bash
paru -S linux-wallpaperengine-gui-bin
```

For the newest code, use `linux-wallpaperengine-gui-git` in the command instead.

Or build a local package from this repo (see [building](docs/building.md#packages)):

```bash
cd packaging/arch
makepkg -si
```

</details>

<details>
<summary><h3>Debian, Ubuntu</h3></summary>

Download the `.deb` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest).

</details>

<details>
<summary><h3>Fedora</h3></summary>

Download the `.rpm` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest).

</details>

<details>
<summary><h3>NixOS / Nix</h3></summary>

There is no Nix package yet. The flake in `packaging/nix` gives a shell with every build tool, so you can [build it yourself](docs/building.md):

```bash
nix develop ./packaging/nix
```

Thanks to [@Maxxavec2x](https://github.com/Maxxavec2x)!

</details>

<details>
<summary><h3>Other distros</h3></summary>

#### AppImage

1. Download the `.AppImage` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest).
2. Make it runnable and start it:

```bash
chmod +x linux-wallpaperengine-gui*.AppImage
./linux-wallpaperengine-gui*.AppImage
```

#### Portable tar

1. Download the `.tar.gz` from [Releases](https://github.com/AzPepoze/linux-wallpaperengine-gui/releases/latest).
2. Extract it and start it:

```bash
tar -xzf linux-wallpaperengine-gui*.tar.gz
cd linux-wallpaperengine-gui
./AppRun
```

</details>

<details>
<summary><h3>Build from source</h3></summary>

See [Building](docs/building.md).

</details>

> [!TIP]
> Something not working? Most problems come from a missing system package. See [what the app needs](docs/building.md#what-the-app-needs).

## Use

Pick a wallpaper from your library and show it on your desktop. The app keeps it playing from the system tray, the small icons in your panel.

1. **Open the app**

   Open **Linux Wallpaper Engine GUI** from your app menu, or run:

   ```bash
   linux-wallpaperengine-gui
   ```

   Your wallpapers show under **Home**.

2. **Choose a screen** (only with 2 or more screens)

   1. Click **Display**.
   2. Click the screen you want.

   The next wallpaper you apply goes to that screen.

3. **Apply a wallpaper**

   1. Click a wallpaper. Its details open in the sidebar.
   2. Click **Apply Wallpaper**. With 2 or more screens, the button says **Apply to** and the screen name, or **Apply to All Displays**.

   The wallpaper shows on your desktop.

4. **Close the window**

   Your wallpaper keeps playing. The app stays in the tray, and the window uses no memory while it's closed.

5. **Stop everything**

   Right-click the tray icon, then click **Quit**. This closes the app and stops the wallpaper.

### Command usage

```bash
linux-wallpaperengine-gui [options]
```

| Option | Default | Description |
|---|---|---|
| `--minimized` | off | Start in the system tray, with no window |
| `--quit` | off | Quit the running app and stop all linux-wallpaperengine processes |
| `--native-wayland` | off | Use Wayland directly. Try this if the window looks blurry with screen scaling. **Use Native Wayland** in the settings does the same |

## More

| Page | For |
|---|---|
| [Building from source](docs/building.md) | Building and installing the app yourself |
| [Development](docs/development.md) | Working on the code: run, test, translate |
| [Contributing](CONTRIBUTING.md) | Reporting bugs and sending changes |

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
