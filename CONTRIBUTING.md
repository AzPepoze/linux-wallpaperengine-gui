# Contributing

Thanks for helping out!

## Report a bug or ask for a feature

[Open an issue](https://github.com/AzPepoze/linux-wallpaperengine-gui/issues). For bugs, add:

- Your distro and desktop (for example, Arch with KDE on Wayland).
- What you did, what you expected, and what happened.
- The log from the app's **Logs** page, if you can.

## Send a change

1. Fork the repo and branch from `dev`.
2. Make your change. See [Development](docs/development.md) for how to build and test.
3. Run `xmake checks`. It must pass.
4. Open a pull request into **`dev`**, not `main`.

> [!IMPORTANT]
> `main` is the stable release branch. All pull requests go to `dev`.

## Package it for your distro

Packaging the app for other distributions is welcome.

## Translate

See [Translations](docs/development.md#translations).
