#!/bin/sh
# Hyprland login autostart:
# 1. Bluetooth + session utilities
# 2. Wallpaper (awww, top transition, 1.5s)
# 3. Matugen colors + cursor
# 4. Quickshell

wallpaper="$HOME/Pictures/Wallpapers/.current_wallpaper"
wall_cache="${XDG_CACHE_HOME:-$HOME/.cache}/current_wallpaper"
if [ ! -f "$wallpaper" ] && [ -f "$wall_cache" ]; then
  wallpaper=$(cat "$wall_cache")
fi

# 1. Bluetooth and utilities
if command -v bluetoothctl >/dev/null 2>&1; then
  setsid -f sh -c '
    command -v bluetoothctl >/dev/null 2>&1 || exit 0
    timeout 5 bluetoothctl power on >/dev/null 2>&1 || true
    timeout 5 bluetoothctl devices Trusted 2>/dev/null | while read -r _ mac _; do
      [ -n "$mac" ] || continue
      timeout 5 bluetoothctl connect "$mac" >/dev/null 2>&1 || true
    done
  ' >/dev/null 2>&1
fi

pgrep -f '[g]nome-keyring-daemon' >/dev/null 2>&1 ||
  setsid -f gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1

if [ -x /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 ]; then
  pgrep -f '[p]olkit-gnome-authentication-agent-1' >/dev/null 2>&1 ||
    setsid -f /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 >/dev/null 2>&1
fi

pgrep -f '[w]l-paste --type text --watch cliphist' >/dev/null 2>&1 ||
  setsid -f wl-paste --type text --watch cliphist store >/dev/null 2>&1
pgrep -f '[w]l-paste --type image --watch cliphist' >/dev/null 2>&1 ||
  setsid -f wl-paste --type image --watch cliphist store >/dev/null 2>&1

pgrep -f '[t]rash-empty 30' >/dev/null 2>&1 ||
  setsid -f trash-empty 30 >/dev/null 2>&1
pgrep -x mpris-proxy >/dev/null 2>&1 ||
  setsid -f mpris-proxy >/dev/null 2>&1

# 2. Wallpaper with top transition over 1.5s
if ! awww query >/dev/null 2>&1; then
  pkill -x awww-daemon 2>/dev/null || true
  i=0
  while [ "$i" -lt 20 ] && pgrep -x awww-daemon >/dev/null 2>&1; do
    sleep 0.1
    i=$((i + 1))
  done
  pkill -9 -x awww-daemon 2>/dev/null || true
  rm -f "${XDG_RUNTIME_DIR:-/run/user/1000}/${WAYLAND_DISPLAY:-wayland-1}-awww-daemon.sock"
  setsid -f awww-daemon >/tmp/awwwd.log 2>&1 || true
  i=0
  while [ "$i" -lt 30 ]; do
    awww query >/dev/null 2>&1 && break
    sleep 0.1
    i=$((i + 1))
  done
fi

if [ -f "$wallpaper" ] && command -v awww >/dev/null 2>&1; then
  awww img "$wallpaper" --transition-type top --transition-duration 1.5 >/tmp/awww-img.log 2>&1 || true
fi

# 3. Matugen colors and cursor
if [ -f "$wallpaper" ] && command -v matugen >/dev/null 2>&1; then
  matugen image "$wallpaper" >/tmp/matugen.log 2>&1 || true
fi

cursor_theme="${CURSOR_THEME:-Bibata-Modern-Ice}"
cursor_size="${CURSOR_SIZE:-20}"
command -v hyprctl >/dev/null 2>&1 &&
  hyprctl setcursor "$cursor_theme" "$cursor_size" >/dev/null 2>&1 || true
command -v gsettings >/dev/null 2>&1 && {
  gsettings set org.gnome.desktop.interface cursor-theme "$cursor_theme" >/dev/null 2>&1 || true
  gsettings set org.gnome.desktop.interface cursor-size "$cursor_size" >/dev/null 2>&1 || true
}

# 4. Quickshell — single instance, started only after colors are ready.
if ! pgrep -x qs >/dev/null 2>&1; then
  setsid -f qs -n -d -p /home/sparsha/.config/quickshell >/tmp/qs.log 2>&1
fi
