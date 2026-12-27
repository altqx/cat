#!/usr/bin/env bash
set -euo pipefail

systemctl --user stop cat-cursor.service 2>/dev/null || true
systemctl --user disable cat-cursor.service 2>/dev/null || true

if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  hyprctl eval 'hl.config({ cursor = { invisible = false } })' >/dev/null 2>&1 || true
fi

rm -f "$HOME/.config/systemd/user/cat-cursor.service"
rm -f "$HOME/.local/bin/cat-cursor"
rm -f "$HOME/.local/share/applications/cat-cursor.desktop"
rm -f "$HOME/.config/autostart/com.catcursor.linux.desktop"
rm -f "$HOME/.config/hypr/cat-cursor.lua"
rm -rf "$HOME/.local/lib/cat-cursor"
rm -f "${XDG_RUNTIME_DIR:-/tmp}/cat-cursor-input.state" "${XDG_RUNTIME_DIR:-/tmp}/cat-cursor-ev.sock"

systemctl --user daemon-reload
echo "Cat Cursor uninstalled and system cursor restored."
echo "Note: remove any require(\"hypr.cat-cursor\") or cat-cursor lines from ~/.config/hypr/hyprland.lua and ~/.config/hypr/autostart.lua if present."
