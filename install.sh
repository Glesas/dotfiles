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
  .config/wal/templates/labwc-themerc \
  .config/wal/templates/fuzzel.ini \
  .config/wal/templates/mako.conf \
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
  .local/bin/quick-menu.fuzzel.bak \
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

# pywal: regenerate theme outputs, then point the live configs straight
# at the cache (the repo copies of these three are symlinks whose targets
# contain the original machine's absolute home path — recreate them here
# so a different username still works).
if command -v wal >/dev/null 2>&1; then
  wal -i "$REPO/wallpaper/fp21.png" -n -t -q || \
    echo "wal failed (install pywal, then run: wal -i $REPO/wallpaper/fp21.png -n -t)"
  mkdir -p "$HOME/.config/mako" "$HOME/.config/fuzzel" \
           "$HOME/.local/share/themes/FunkyPanda/labwc"
  ln -sfn "$HOME/.cache/wal/mako.conf" "$HOME/.config/mako/config"
  ln -sfn "$HOME/.cache/wal/fuzzel.ini" "$HOME/.config/fuzzel/fuzzel.ini"
  ln -sfn "$HOME/.cache/wal/labwc-themerc" \
          "$HOME/.local/share/themes/FunkyPanda/labwc/themerc"
  echo "pywal links recreated under ~/.cache/wal"
else
  echo "NOTE: pywal not found — install it and run:"
  echo "  wal -i $REPO/wallpaper/fp21.png -n -t"
fi

chmod +x "$REPO/.local/bin/"* 2>/dev/null || true

cat <<'NEXT'

Done. Remaining one-time steps:
  sudo sh ~/Projects/labwc/install-battery-limit-helper.sh
      (battery charging-limit toggle in quick settings)
  # then pick the labwc session at your display manager.
NEXT
