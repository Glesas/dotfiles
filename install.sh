#!/bin/sh
# install.sh — symlink this dotfiles repo into $HOME (fresh-machine deploy).
# Safe to re-run. Existing real files are backed up to <path>.bak-<ts>.
set -eu

REPO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
echo "dotfiles repo: $REPO  ->  $HOME"

link_one() {
  src="$REPO/$1"
  dst="$HOME/$1"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    bak="$dst.bak-$(date +%Y%m%d%H%M%S)"
    mv "$dst" "$bak"
    echo "backup: $dst -> $bak"
  fi
  ln -sfn "$src" "$dst"
  echo "linked: $dst"
}

for p in \
  .config/labwc/rc.xml \
  .config/labwc/menu.xml \
  .config/labwc/environment \
  .config/labwc/autostart \
  .config/waybar/config.json \
  .config/waybar/config.jsonc \
  .config/waybar/config-overlay.jsonc \
  .config/waybar/style.css \
  .config/waybar/style-fox.css \
  .config/waybar/colors-waybar.css \
  .config/mako/config \
  .config/fuzzel/fuzzel.ini \
  .config/wal/templates/labwc-themerc \
  .config/wal/templates/fuzzel.ini \
  .config/wal/templates/mako.conf \
  .config/wal/templates/colors-waybar.css \
  .config/libinput-gestures.conf \
  .config/xdg-desktop-portal/labwc-portals.conf \
  .config/xdg-desktop-portal-wlr/config \
  .config/gtk-3.0/settings.ini \
  .config/swaylock/config \
  .local/share/xdg-desktop-portal/portals/wlr.portal \
  .config/background \
  .local/bin/clipboard-add \
  .local/bin/clipboard-topbar \
  .local/bin/clipboard-widget \
  .local/bin/display-cycle \
  .local/bin/idle-watch \
  .local/bin/import-gnome-clip-pins.py \
  .local/bin/launcher \
  .local/bin/mouse45 \
  .local/bin/hotcorner-pip \
  .local/bin/hotcorner-windows \
  .local/bin/window-list \
  .local/bin/pip-toggle \
  .local/bin/pip-window \
  .local/bin/pip-chooser \
  .local/bin/power-menu \
  .local/bin/quick-menu \
  .local/bin/record-gif \
  .local/bin/screenshot \
  .local/bin/screenshot-tool \
  .local/bin/start-audio \
  .local/bin/tailscale-menu \
  .local/bin/waybar-media \
  .local/bin/waybar-tailscale \
  .local/bin/xi \
  .local/share/themes/FunkyPanda/labwc/themerc \
; do
  link_one "$p"
done

# Docs directory (~/Projects/labwc -> repo docs/labwc)
mkdir -p "$HOME/Projects"
if [ ! -e "$HOME/Projects/labwc" ]; then
  ln -s "$REPO/docs/labwc" "$HOME/Projects/labwc"
  echo "linked: $HOME/Projects/labwc"
fi

# XDG state dirs the scripts expect (created here so a fresh account
# works without manual mkdir; clipboard-widget/clipboard-add also
# create them lazily, but starting from a known state aids diagnosis).
mkdir -p \
  "${XDG_CACHE_HOME:-$HOME/.cache}/clipboard-widget/images" \
  "${XDG_DATA_HOME:-$HOME/.local/share}/clipboard-widget/images" \
  "${XDG_CACHE_HOME:-$HOME/.cache}/pip-window" \
  "$HOME/Pictures/Screenshots"
echo "created XDG dirs: ~/.cache/clipboard-widget, ~/.local/share/clipboard-widget, ~/Pictures/Screenshots"

# Dependency check (report-only: distro package names differ — see
# docs/labwc/arch-clean-install.md for Arch/Void lists). Missing tools
# degrade quietly at session start; this makes that visible up front.
missing=""
for c in labwc waybar mako fuzzel swaybg swayidle swaylock grim slurp \
         wf-recorder ffmpeg wl-paste wl-copy wlrctl brightnessctl \
         playerctl notify-send python3; do
  command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
done
if [ -n "$missing" ]; then
  echo "NOTE: missing core commands:$missing"
  echo "      (see docs/labwc/arch-clean-install.md §1 for package names)"
else
  echo "dependency check: all core commands found"
fi
python3 -c 'import cairo' >/dev/null 2>&1 || missing="$missing python3-cairo"
missing_opt=""
for c in libinput-gestures wtype wal satty swappy tailscale steam \
         gsr-ui blueman-applet nm-applet wlsunset wlopm pw-cli; do
  command -v "$c" >/dev/null 2>&1 || missing_opt="$missing_opt $c"
done
if [ -n "$missing_opt" ]; then
  echo "NOTE: optional commands not installed:$missing_opt"
  echo "      (features degrade or are skipped; see arch-clean-install.md §2)"
fi
# Catch the classic Arch breakage early: ffmpeg present but its shared
# libraries missing (partial upgrade) — scripts then fail cryptically.
if command -v ffmpeg >/dev/null 2>&1 && command -v ldd >/dev/null 2>&1; then
  if ldd "$(command -v ffmpeg)" 2>/dev/null | grep -q 'not found'; then
    echo "WARNING: ffmpeg has missing shared libraries (partial upgrade?)."
    echo "         Fix with: sudo pacman -Syu   (diagnose: ldd \$(command -v ffmpeg) | grep 'not found')"
  fi
fi

# pywal: regenerate theme outputs, then point the live configs straight
# at the cache. Until/unless that succeeds, the repo copies linked
# above are plain fallback files (mako config, fuzzel ini, labwc
# theme) with no absolute paths, so the session works on any username
# out of the box. (Waybar style.css needs no companion file: its
# palette is inlined — a failed @import there drops the whole sheet.)
if command -v wal >/dev/null 2>&1; then
  # pywal currently ignores XDG_CACHE_HOME and always writes ~/.cache/wal;
  # accept either location in case a version honours the XDG variable.
  wal_cache=""
  if wal -i "$REPO/wallpaper/fp21.png" -n -t -q; then
    for d in "$HOME/.cache/wal" "${XDG_CACHE_HOME:-$HOME/.cache}/wal"; do
      if [ -f "$d/mako.conf" ]; then wal_cache="$d"; break; fi
    done
  fi
  if [ -n "$wal_cache" ]; then
    mkdir -p "$HOME/.config/mako" "$HOME/.config/fuzzel" "$HOME/.config/waybar" \
             "$HOME/.local/share/themes/FunkyPanda/labwc"
    ln -sfn "$wal_cache/mako.conf" "$HOME/.config/mako/config"
    ln -sfn "$wal_cache/fuzzel.ini" "$HOME/.config/fuzzel/fuzzel.ini"
    ln -sfn "$wal_cache/labwc-themerc" \
            "$HOME/.local/share/themes/FunkyPanda/labwc/themerc"
    ln -sfn "$wal_cache/colors-waybar.css" "$HOME/.config/waybar/colors-waybar.css"
    echo "pywal links recreated under $wal_cache"
  else
    echo "NOTE: wal failed or produced no mako.conf — keeping fallback configs."
    echo "      Retry with: wal -i $REPO/wallpaper/fp21.png -n -t"
  fi
else
  echo "NOTE: pywal not found — keeping fallback configs (install pywal, then run:"
  echo "  wal -i $REPO/wallpaper/fp21.png -n -t   # and re-run install.sh)"
fi

chmod +x "$REPO/.local/bin/"* 2>/dev/null || true

cat <<'NEXT'

Done. Remaining one-time steps:
  sudo sh ~/Projects/labwc/install-battery-limit-helper.sh
      (battery charging-limit toggle in quick settings; Void/ThinkPad
       specific — skip/fails harmlessly elsewhere, see Arch doc)
  # then pick the labwc session at your display manager.

Arch Linux: see docs/labwc/arch-clean-install.md in this repo for the
pacman/AUR package list, Void-only package replacements, and the
clean-install checklist.

First-session sanity checks (from a terminal in the labwc session):
  pgrep -a waybar                 # bar started by ~/.config/labwc/autostart
  pgrep -af clipboard-add         # wl-paste --watch recorders running;
                                  # clipboard-widget itself is an on-demand
                                  # panel, NOT a daemon — this is the check
  notify-send test hi             # mako: should show ~5s, then expire
  ! grep -r '/home/<your-username>' ~/.config/labwc ~/.config/waybar
NEXT
