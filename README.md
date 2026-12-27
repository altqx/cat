# Cat Cursor on Hyprland (Omarchy)

Wayland Hyprland bridge, input shim, window rules, and systemd user service to run **[Cat Cursor](https://www.catcursor.space/)** natively as a system cursor replacement on Hyprland / Omarchy.

> **Requires Cat Cursor**: Download the official Linux AppImage from **https://www.catcursor.space/** before running `./install.sh`.

## Why this exists

Cat Cursor 2.0.0 ships Wayland support only for KDE Plasma 6 and GNOME 45+, and its AppImage bundles an older Ubuntu 22.04 `webkit2gtk-4.1` that leaves transparent canvas trails on NVIDIA + XWayland.

This setup solves every gap on Hyprland:
- **Hyprland DBus bridge** (`bin/cat-cursor`): Implements the minimal `org.kde.KWin` (`/Scripting`) & `org.kde.KGlobalSettings` contract so Cat Cursor runs on Hyprland with 120Hz cursor tracking over Hyprland's UNIX IPC socket.
- **Native Arch `webkit2gtk-4.1`**: Extracts `usr/bin/cat-cursor` from the AppImage so it links against the system `webkit2gtk-4.1` and `gtk3` with crisp transparent rendering and zero frame trails.
- **1:1 multi-monitor alignment**: Aligns the transparent XWayland overlay to the active monitor (including vertically offset displays) so the pointer dot stays exact on the cursor tip.
- **System cursor replacement**: Uses Hyprland's `cursor:invisible` (`hl.config({ cursor = { invisible = true/false } })`) to hide the real pointer everywhere (including Chromium/Electron) and reliably restores it on pause, exit, or crash (`ExecStopPost`).
- **Layer & fullscreen awareness**: Polls `hyprctl layers -j` (`top` and `overlay` layers) and `activewindow` fullscreen state so the cat yields and shows the real pointer over notifications, top bar, launchers, OSDs, and fullscreen apps.
- **Full Wayland reactions**:
  - **Clicks & drag/grab**: Non-consuming Hyprland Lua mouse binds (`hypr/cat-cursor.lua`) stream button state into Cat Cursor's `At` DBus handler.
  - **Scroll wheel & volume meow**: Non-consuming scroll binds + a PipeWire/PulseAudio (`pactl subscribe` + `wpctl`) watcher deliver `["wheel", dx, dy]` and `["vol", loud]` events via `shim/libcat-hypr-input.c`.

## Prerequisites (Arch / Omarchy)

- Hyprland 0.57+ (Omarchy Lua config)
- `webkit2gtk-4.1`, `gtk3`, `python-gobject`, `kconfig` (`kreadconfig6`/`kwriteconfig6`), `xorg-xrandr`, `libpulse` (`pactl`), `wireplumber` (`wpctl`), `gcc`, `pkgconf`

## Install

1. Download the official Linux AppImage (`Cat Cursor_2.0.0_amd64.AppImage`) from **https://www.catcursor.space/**.
2. Run the installer with the path to the AppImage:

```bash
./install.sh "/path/to/Cat Cursor_2.0.0_amd64.AppImage"
```

If you already copied the AppImage to `~/Applications/CatCursor.AppImage`, you can run `./install.sh` with no arguments.

## Usage

- **Open Cat Cursor dashboard / settings**: run `cat-cursor` or launch **Cat Cursor** from your app launcher / tray icon.
- **Stop & restore normal cursor**: `systemctl --user stop cat-cursor.service`
- **Start again**: `systemctl --user start cat-cursor.service`
- **Uninstall**: `./uninstall.sh`

## License

MIT — see [LICENSE](LICENSE).

This repository is an unofficial Hyprland compatibility layer and does not include or redistribute the Cat Cursor application binary itself. Cat Cursor is © its respective authors at **https://www.catcursor.space/**.
