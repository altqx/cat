#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPIMAGE_DEST="$HOME/Applications/CatCursor.AppImage"
LIB_DIR="$HOME/.local/lib/cat-cursor"
BIN_DEST="$HOME/.local/bin/cat-cursor"
DESKTOP_DEST="$HOME/.local/share/applications/cat-cursor.desktop"
SYSTEMD_DEST="$HOME/.config/systemd/user/cat-cursor.service"
HYPR_LUA_DEST="$HOME/.config/hypr/cat-cursor.lua"

APPIMAGE_SRC="${1:-}"
mkdir -p "$HOME/Applications" "$LIB_DIR" "$HOME/.local/bin" \
         "$HOME/.local/share/applications" "$HOME/.config/systemd/user" \
         "$HOME/.config/hypr"

if [[ -n "$APPIMAGE_SRC" ]]; then
  cp "$APPIMAGE_SRC" "$APPIMAGE_DEST"
elif [[ ! -f "$APPIMAGE_DEST" ]]; then
  if command -v gh >/dev/null 2>&1; then
    echo "Downloading CatCursor.AppImage from altqx/cat v2.0.0 release..."
    gh release download v2.0.0 -R altqx/cat -p 'Cat*AppImage' -D "$HOME/Applications"
    downloaded="$(find "$HOME/Applications" -maxdepth 1 -name 'Cat*AppImage' ! -name 'CatCursor.AppImage' | head -n1 || true)"
    if [[ -n "$downloaded" ]]; then
      mv "$downloaded" "$APPIMAGE_DEST"
    fi
  else
    echo "Usage: $0 /path/to/Cat_Cursor_2.0.0_amd64.AppImage" >&2
    exit 1
  fi
fi

chmod +x "$APPIMAGE_DEST"

echo "Extracting native binary and icons from AppImage..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
(
  cd "$TMP_DIR"
  "$APPIMAGE_DEST" --appimage-extract usr/bin/cat-cursor >/dev/null
  "$APPIMAGE_DEST" --appimage-extract usr/share/icons/hicolor >/dev/null
)
cp "$TMP_DIR/squashfs-root/usr/bin/cat-cursor" "$LIB_DIR/cat-cursor"
chmod +x "$LIB_DIR/cat-cursor"

while IFS= read -r -d '' icon; do
  rel="${icon#"$TMP_DIR/squashfs-root/usr/share/icons/hicolor/"}"
  mkdir -p "$HOME/.local/share/icons/hicolor/$(dirname "$rel")"
  cp "$icon" "$HOME/.local/share/icons/hicolor/$rel"
done < <(find "$TMP_DIR/squashfs-root/usr/share/icons/hicolor" -type f -print0)

echo "Compiling Wayland input shim..."
cp "$REPO_DIR/shim/libcat-hypr-input.c" "$LIB_DIR/libcat-hypr-input.c"
# shellcheck disable=SC2046
gcc -O2 -shared -fPIC $(pkg-config --cflags --libs glib-2.0) \
  "$LIB_DIR/libcat-hypr-input.c" -o "$LIB_DIR/libcat-hypr-input.so" -ldl

echo "Installing launcher, desktop file, systemd unit, and Hyprland config..."
install -m 755 "$REPO_DIR/bin/cat-cursor" "$BIN_DEST"
sed "s|@HOME@|$HOME|g" "$REPO_DIR/desktop/cat-cursor.desktop.in" > "$DESKTOP_DEST"
cp "$REPO_DIR/systemd/cat-cursor.service" "$SYSTEMD_DEST"
cp "$REPO_DIR/hypr/cat-cursor.lua" "$HYPR_LUA_DEST"

HYPRLAND_LUA="$HOME/.config/hypr/hyprland.lua"
if [[ -f "$HYPRLAND_LUA" ]] && ! grep -q 'require("hypr.cat-cursor")' "$HYPRLAND_LUA" && ! grep -q 'Cat-cursor' "$HYPRLAND_LUA"; then
  printf '\n-- Cat Cursor overlay rules and non-consuming Wayland input observer.\nrequire("hypr.cat-cursor")\n' >> "$HYPRLAND_LUA"
fi

AUTOSTART_LUA="$HOME/.config/hypr/autostart.lua"
if [[ -f "$AUTOSTART_LUA" ]] && ! grep -q 'cat-cursor.service' "$AUTOSTART_LUA"; then
  printf '\n-- Cat Cursor animated pointer replacement (runs via Hyprland DBus bridge).\no.exec_on_start("sh -lc \x27sleep 1; exec systemctl --user restart cat-cursor.service\x27")\n' >> "$AUTOSTART_LUA"
fi

update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true

if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  hyprctl reload >/dev/null 2>&1 || true
fi

systemctl --user daemon-reload
systemctl --user restart cat-cursor.service

echo "Cat Cursor installed and running."
