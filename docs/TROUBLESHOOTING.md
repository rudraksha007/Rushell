# Troubleshooting

## Lock Screen Rejects Password or Shows "Authentication unavailable"

[LockScreen.qml](../modules/lockscreen/LockScreen.qml) authenticates via Quickshell's `PamContext` using `config: "system-auth"` (`/etc/pam.d/system-auth`, standard on Arch Linux).

- Verify `/etc/pam.d/system-auth` exists and is readable.
- If your distribution uses a different PAM service file, adjust `config` in `modules/lockscreen/LockScreen.qml`.

## Audio Visualizer Is Flat

[MediaMonitor.qml](../modules/shell/MediaMonitor.qml) streams raw audio from the default PipeWire sink monitor via `parec` into a 16-band Python Goertzel analyzer.

1. Confirm `pipewire-pulse` is installed and running (`which parec`).
2. Check the active default sink:
   ```bash
   pactl get-default-sink
   ```
3. Ensure **Focus Mode** is disabled in the Action Center (Focus Mode hides and stops the visualizer).

## Screen Recording Fails to Start

[shell.qml](../shell.qml) launches `gpu-screen-recorder -w screen -f 60 -a default_output` and writes MP4 files to `~/Videos/Recordings/`.

- Confirm installation: `gpu-screen-recorder --version`
- Confirm `~/Videos/Recordings/` exists and is writable.

## Wallpapers Do Not Change

[Wallpaper.qml](../modules/wallpaper/Wallpaper.qml) runs `awww-daemon` and `awww img`.

- Verify `awww` and `awww-daemon` are installed and can start manually:
  ```bash
  awww-daemon &
  awww img /path/to/image.jpg
  ```
- Confirm images (`.jpg`, `.jpeg`, `.png`, `.webp`, `.gif`) exist in `~/Pictures/Wallpapers/`.

## On-Screen Keyboard Does Not Type

[OnScreenKeyboard.qml](../modules/shell/OnScreenKeyboard.qml) injects keys and emojis with `wtype`.

- Install `wtype` (`sudo pacman -S wtype`) and confirm it is in `PATH`.

## IPC Commands or Hotkeys Do Not Respond

- List running Quickshell instances:
  ```bash
  quickshell list
  ```
- Always invoke IPC through `rushell ipc call ...` so `-p "$SHELL_QML"` targets the right instance.
- Restart cleanly with `rushell --daemon` (packaged) or `./run.sh` (source checkout).

## Camera Toggle Prompts for a Password

[PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml) runs `/usr/local/bin/rushell-cam` via `sudo -n` if present, or falls back to toggling USB `uvcvideo` `authorized` flags via `sudo`/`pkexec`. If you do not configure passwordless `sudo` or a helper script, a polkit prompt is expected.

## Background Daemons Stopped or Failed

Check managed service health via `rushell-supervisor` (or open **Settings → Services**):

```bash
rushell supervisor status
```
