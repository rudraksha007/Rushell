# Rushell Files (Maia) Integration Guide

Rushell integrates the [Rushell-files](https://github.com/rudraksha007/Rushell-files.git) fork of [Maia](https://github.com/yappologistic/Maia.git) as a Git submodule at `modules/files`.

## Submodule Initialization

On a fresh clone of Rushell, initialize all submodules including `modules/files`:

```bash
git submodule update --init --recursive
```

To configure the `upstream` remote inside `modules/files` (pointing to the original Maia repository):

```bash
git -C modules/files remote add upstream https://github.com/yappologistic/Maia.git
```

Verify remotes:

```bash
git -C modules/files remote -v
```

- `origin`: `https://github.com/rudraksha007/Rushell-files.git`
- `upstream`: `https://github.com/yappologistic/Maia.git`

## Rust / Cargo Environment Setup

Maia requires **Rust 1.88 or newer** (2024 edition) and a C compiler/linker (`cc`/`gcc`/`clang`).

All Cargo build artifacts are directed to `Rushell/build/` (configured via `.cargo/config.toml` and `CARGO_TARGET_DIR`) so that no build artifacts are written into `modules/files/target/`.

Optional desktop/runtime utilities:
- `update-desktop-database` (refreshes the application launcher cache)
- `gtk-update-icon-cache` (refreshes the hicolor icon cache if `index.theme` is present)

## Build Commands

Using the management script (works from any working directory):

```bash
./scripts/files build
```

Using Cargo directly from the Rushell root (or with `CARGO_TARGET_DIR="$PWD/build"`):

```bash
cargo check --manifest-path modules/files/Cargo.toml
cargo test --manifest-path modules/files/Cargo.toml
cargo build --release --manifest-path modules/files/Cargo.toml
```

The release binary is generated at:

```text
build/release/maia
```

## Installation

Build and install Maia into the current user's XDG directories (no `sudo` required):

```bash
./scripts/files install
```

This builds `build/release/maia` and runs `maia --install`, placing:

- Executable: `~/.local/bin/maia`
- Desktop entry: `~/.local/share/applications/io.github.yappologistic.Maia.desktop`
- Icon: `~/.local/share/icons/hicolor/256x256/apps/io.github.yappologistic.Maia.png`

Make sure `~/.local/bin` is in your `PATH`.

## Updating the Installed Build

To rebuild the currently checked-out `modules/files` revision and atomically replace the installed binary without touching user configuration or data:

```bash
./scripts/files update
```

`update` never fetches or merges upstream Git changes automatically; it only builds and installs the local submodule checkout. If the build fails, the existing installed binary is left untouched.

## Uninstallation

To remove the installed executable, desktop launcher, and icon while preserving user configuration, bookmarks, data (`~/.config/rushell/files/`, `~/.local/share/rushell/files/`, `~/.local/state/rushell/files/`), the `modules/files` submodule, and `build/`:

```bash
./scripts/files uninstall
```

## Configuration & Rushell Settings Integration

Maia stores its configuration, persistent data, session state, and caches under Rushell's XDG directories:

- **Configuration**: `~/.config/rushell/files/config.json`
- **User Data** (bookmarks, recents, space history/readings): `~/.local/share/rushell/files/`
- **Session & Undo State**: `~/.local/state/rushell/files/` (`session.json`, `undo.json`, `crash.log`)
- **Caches**: `~/.cache/rushell/files/`

On startup, Maia automatically migrates any existing legacy `~/.config/maia/`, `~/.local/share/maia/`, and `~/.local/state/maia/` files into the `rushell/files/` directories without overwriting existing target files. Malformed JSON files are preserved as `.json.bak` copies.

Common user-facing settings are also exposed in **Rushell Settings → Files** (`modules/files/FilesSettingsPage.qml`, discovered via `modules/files/manifest.json`), and changes written there are hot-reloaded by Maia.

## Updating the Maia Fork from Upstream

To sync your fork (`origin`) with the original Maia repository (`upstream`):

```bash
cd modules/files
git fetch upstream
git checkout main   # or your target branch
git merge upstream/main
git push origin main
```

## Updating the Rushell Submodule Pointer

After committing or merging changes in `modules/files`, update the pinned submodule commit in the parent Rushell repository:

```bash
cd /path/to/Rushell
git add modules/files
git commit -m "chore(files): update modules/files submodule pointer"
```
