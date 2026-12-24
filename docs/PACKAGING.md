# Rushell Arch Linux Packaging & Setup Guide

This document covers building, installing, configuring, and removing the **Rushell** Arch Linux package.

## Package Layout

Building and installing the package places all first-party Rushell files under system-managed directories without cloning the repository into user directories:

| Path                                | Contents                                                                                                              |
| :---------------------------------- | :-------------------------------------------------------------------------------------------------------------------- |
| `/usr/bin/rushell`                  | Main launcher (`rushell`, `rushell --daemon`, `rushell ipc ...`, `rushell setup-hypr`, `rushell stop`, `rushell screentime`, `rushell supervisor`) |
| `/usr/bin/rushell-supervisor`       | Symlink to the session supervisor (`/usr/share/rushell/main/scripts/rushell-supervisor`)                              |
| `/usr/bin/rushell-hypr-setup`       | Symlink to the opt-in Hyprland setup helper (`/usr/share/rushell/main/scripts/rushell-hypr-setup.sh`)                 |
| `/usr/share/rushell/main/shell.qml` | Quickshell root entry point                                                                                           |
| `/usr/share/rushell/main/modules/`  | Core QML modules, `qmldir` descriptors, and `quickshare` QML service (optional submodules ship in separate packages)  |
| `/usr/share/rushell/main/themes/`   | Theme definitions (`dark.json`, `light.json`)                                                                         |
| `/usr/share/rushell/main/hypr/`     | Default Hyprland Lua configuration templates (`hyprland.lua`, `rushell.lua`)                                          |
| `/usr/share/rushell/main/scripts/`  | Supporting helper scripts (`rushell-supervisor`, `rushell-hypr-setup.sh`)                                             |
| `/usr/share/applications/rushell-settings.desktop` | Desktop entry for Rushell Settings                                                                     |
| `/etc/xdg/autostart/rushell-supervisor.desktop` | XDG autostart entry for the session supervisor                                                            |
| `/usr/share/doc/rushell/`           | Documentation (`README.md`, `PACKAGING.md`, `ARCH_REPO.md`, `FILES.md`)                                               |

## User Configuration & Data Separation

User state, credentials, and databases remain isolated in standard XDG user directories and are never stored inside `/usr/share/rushell/`:

- `~/.config/rushell/` — User settings and service credentials (e.g., `lottery_miner.json`, `osk_recent_emojis.json`, `google_tasks/`)
- `~/.local/share/rushell/` — Persistent local databases (e.g., `screentime.db`)
- `~/.local/state/rushell/` — UI state (e.g., `recent_apps.json`)
- `~/.cache/rushell/` — Cached weather location (`weather_location`)

## Dependencies

### Core Runtime (`depends`)

- `quickshell` (satisfied by `quickshell` or `quickshell-git`)
- `hyprland` (compositor, `hyprctl`, Hyprland IPC events)
- `python` (Screen Time daemon, Google Tasks backend, Miner daemon, audio spectrum analyzer)
- `bash` (launcher and Hyprland setup script)
- `pipewire-pulse`, `wireplumber` (`pactl`, `parec`, `wpctl` for audio and microphone controls)
- `inotify-tools` (`inotifywait` for wallpaper directory and backlight watchers)
- `procps-ng` (`pgrep` / `pkill` for screen recorder state)
- `psmisc` (`fuser` for camera privacy monitor)
- `pciutils` (`lspci` for GPU detection)
- `curl` (weather fetching)
- `ttf-font-nerd` (Nerd Font glyphs, e.g., `ttf-nerd-fonts-symbols` or `ttf-nerd-fonts-symbols-mono`)

### Optional (`optdepends`)

- `awww`: animated wallpaper daemon and transitions
- `gpu-screen-recorder`: Action Center screen recording
- `hyprshot`: Action Center region screenshots
- `python-requests`: Google Tasks & Calendar sync
- `libnotify`: desktop notifications (`notify-send`) for Google Tasks reminders
- `xdg-utils`: browser OAuth flow (`xdg-open`) for Google Tasks
- `networkmanager`: Wi-Fi management panel
- `bluez`: Bluetooth management panel
- `upower`: battery status telemetry
- `polkit`: privilege elevation (`pkexec`) for camera/fan toggles
- `noto-fonts`: recommended UI font fallback

## Building & Installing

### From the Rushell Pacman Repository (Recommended for End Users)

See [docs/ARCH_REPO.md](ARCH_REPO.md) for key import and `/etc/pacman.conf` configuration. Once configured:

```bash
sudo pacman -S rushell
sudo pacman -S rushell-files rushell-miner rushell-watcher rushell-tasks
```

### From AUR

```bash
yay -S rushell
```

### From Local Repository (`makepkg` / `scripts/rushell-repo.sh`)

Build all five packages locally:

```bash
./scripts/rushell-repo.sh build all
./scripts/rushell-repo.sh update-db --repo-dir build/arch-repo/x86_64
```

Or build just the core shell from the repository root:

```bash
makepkg -si
```

The root `PKGBUILD` builds reproducibly from the local tree (`source=()`) and does not perform network cloning during build or installation.

Note that `rushell` excludes `modules/files/`, `modules/quickshare/daemon/`, `modules/miner/`, `modules/screentime/`, and `modules/tasks/` so each module ships cleanly in its own package without file conflicts. `/etc/xdg/autostart/rushell-supervisor.desktop` is tracked in `backup=()` so local edits survive upgrades.

## Automated AUR Publishing (GitHub Actions)

AUR packaging files live in `packaging/aur/` (`PKGBUILD`, `rushell.install`, `.SRCINFO`) and are published automatically by `.github/workflows/publish-aur.yml` whenever a version tag matching `v*` is pushed.

### How the Workflow Works

1. Triggers on `push` to tags matching `v*` (with `concurrency` group `aur-publish` so publications never overlap).
2. Extracts only `packaging/aur/` via `git subtree split --prefix=packaging/aur HEAD`.
3. Strips `v` from the tag to set `pkgver` and resets `pkgrel=1`.
4. Downloads the GitHub tag archive (`archive/refs/tags/v<pkgver>.tar.gz`), computes its SHA-256 checksum, and updates `sha256sums` in `PKGBUILD`.
5. Runs `makepkg --printsrcinfo > .SRCINFO`, `namcap`, and `makepkg -f --nodeps --noconfirm` inside an `archlinux:base-devel` container.
6. Pushes only the extracted `packaging/aur/` files (`PKGBUILD`, `rushell.install`, `.SRCINFO`) to `ssh://aur@aur.archlinux.org/rushell.git` (`master`) without modifying the main GitHub source branch.

### Required GitHub Repository Secrets

Configure these in **GitHub Repository Settings → Secrets and variables → Actions**:

- `AUR_SSH_PRIVATE_KEY` *(required)*: Private SSH key whose public key is registered in your AUR account on `aur.archlinux.org`.
- `AUR_GIT_NAME` *(optional)*: Git commit author name for AUR commits (defaults to the triggering GitHub actor).
- `AUR_GIT_EMAIL` *(optional)*: Git commit author email for AUR commits (defaults to `<actor>@users.noreply.github.com`).

### Releasing a New Version

1. Ensure `packaging/aur/` changes (if any) are committed on `master`.
2. Create and push a version tag:
   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```
3. GitHub Actions builds, validates, updates `.SRCINFO` + `sha256sums`, and publishes to AUR automatically.

## Opt-In Hyprland Configuration

Installing the package **never** modifies `~/.config/hypr/`. After installation, choose one of three opt-in modes:

```bash
# Interactive menu
rushell setup-hypr
```

### 1. Fresh Hyprland Configuration

Installs starter `~/.config/hypr/hyprland.lua` and `~/.config/hypr/rushell.lua` from `/usr/share/rushell/main/hypr/` (`hyprland.lua` loads `require("rushell")` first, followed by essential monitor, environment, input, animation, and window/workspace defaults):

```bash
rushell setup-hypr --fresh
```

If either file already exists, you will be prompted for explicit confirmation, and timestamped backups (`*.bak.YYYYMMDD_HHMMSS`) are preserved before replacing.

### 2. Integrate with Existing Hyprland Configuration

Installs `~/.config/hypr/rushell.lua` and offers to prepend `require("rushell")` at the top of your existing `~/.config/hypr/hyprland.lua` so everything required or configured after it acts as your override:

```bash
rushell setup-hypr --integrate
```

Existing files are never overwritten or modified without explicit consent, and timestamped backups are created before any edit.

### 3. Manual Configuration

Prints paths and snippets without modifying any files:

```bash
rushell setup-hypr --manual
```

## Running Rushell

```bash
# Launch interactively
rushell

# Launch detached in the background (also ensures screentime_daemon.py is running)
rushell --daemon

# Forward IPC commands to the packaged Rushell instance
rushell ipc call launcher toggle
rushell ipc call screentime toggle

# Stop the running Rushell instance
rushell stop
```

## Uninstalling

Remove the package cleanly with `pacman`:

```bash
sudo pacman -R rushell
# Or also remove unneeded dependencies:
sudo pacman -Rs rushell
```

Removing the package deletes only the system files tracked by `pacman` under `/usr/share/rushell/main/`, `/usr/bin/rushell`, `/usr/bin/rushell-supervisor`, `/usr/bin/rushell-hypr-setup`, `/usr/share/applications/rushell-settings.desktop`, `/etc/xdg/autostart/rushell-supervisor.desktop`, and `/usr/share/doc/rushell/`. User configuration and data in `~/.config/rushell/`, `~/.local/share/rushell/`, and `~/.config/hypr/` are preserved.
