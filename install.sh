#!/bin/sh
# install.sh — symlink this dotfiles repo into $HOME (fresh-machine deploy).
# Safe to re-run. Existing real files are backed up to <path>.bak-<ts>.
set -eu

REPO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
echo "dotfiles repo: $REPO  ->  $HOME"

# XDG bases (:- also covers variables set-but-empty, a common fresh-account
# state). Everything below honours these so a custom XDG layout works too.
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# Migrate pre-rename labwc clipboard state (clipboard-widget/ -> labwc-clipboard-widget/).
# The labwc- prefix keeps our stores/binaries out of the GNOME Clipboard
# Indicator extension's namespace (~/.cache/clipboard-indicator@tudmotu.com/);
# only moved when the new dir does not exist yet, so re-runs are no-ops and
# existing new-name state is never overwritten.
for d in "$XDG_CACHE_HOME" "$XDG_DATA_HOME"; do
  if [ -e "$d/clipboard-widget" ] && [ ! -e "$d/labwc-clipboard-widget" ]; then
    mv "$d/clipboard-widget" "$d/labwc-clipboard-widget"
    echo "migrated: $d/clipboard-widget -> $d/labwc-clipboard-widget"
  fi
done

# Create every directory the session/scripts expect, up front, so a fresh
# account works without waiting for each script's own lazy mkdir (and so
# failures are obvious here instead of buried in a daemon log).
mkdir -p \
  "$HOME/.local/bin" \
  "$XDG_CONFIG_HOME/labwc" \
  "$XDG_CONFIG_HOME/waybar" \
  "$XDG_CONFIG_HOME/mako" \
  "$XDG_CONFIG_HOME/fuzzel" \
  "$XDG_CONFIG_HOME/wal/templates" \
  "$XDG_CONFIG_HOME/gtk-3.0" \
  "$XDG_CONFIG_HOME/xdg-desktop-portal" \
  "$XDG_CONFIG_HOME/xdg-desktop-portal-wlr" \
  "$XDG_CONFIG_HOME/swaylock" \
  "$XDG_DATA_HOME/themes/FunkyPanda/labwc" \
  "$XDG_DATA_HOME/xdg-desktop-portal/portals" \
  "$XDG_DATA_HOME/labwc-clipboard-widget/images" \
  "$XDG_CACHE_HOME/labwc-clipboard-widget/images" \
  "$XDG_CACHE_HOME/pip-window" \
  "$XDG_CACHE_HOME/screenshot" \
  "$XDG_CACHE_HOME/wal" \
  "$XDG_CACHE_HOME/brightnessctl" \
  "$XDG_STATE_HOME/labwc" \
  "$HOME/Pictures/Screenshots" \
  "$HOME/Projects"
# Runtime dir only exists inside a session; create the pip subdir if so.
[ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "$XDG_RUNTIME_DIR" ] && \
  mkdir -p "$XDG_RUNTIME_DIR/pip" || true
echo "created directories under ~/.config, ~/.local/{bin,share,state}, ~/.cache, ~/Pictures/Screenshots, ~/Projects"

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
  .config/wal/templates/swaylock.conf \
  .config/libinput-gestures.conf \
  .config/xdg-desktop-portal/labwc-portals.conf \
  .config/xdg-desktop-portal-wlr/config \
  .config/gtk-3.0/settings.ini \
  .config/swaylock/config \
  .local/share/xdg-desktop-portal/portals/wlr.portal \
  .local/bin/battery-watch \
  .local/bin/labwc-clipboard-add \
  .local/bin/labwc-clipboard-topbar \
  .local/bin/labwc-clipboard-widget \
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
  .local/bin/power-action \
  .local/bin/power-menu \
  .local/bin/quick-menu \
  .local/bin/record-gif \
  .local/bin/screenshot \
  .local/bin/screenshot-tool \
  .local/bin/start-audio \
  .local/bin/steam-suspend-guard \
  .local/bin/tailscale-menu \
  .local/bin/waybar-media \
  .local/bin/waybar-tailscale \
  .local/bin/wal-recolor \
  .local/bin/walpalette.py \
  .local/bin/xi \
  .local/share/themes/FunkyPanda/labwc/themerc \
; do
  link_one "$p"
done

# Docs directory (~/Projects/labwc -> repo docs/labwc)
if [ -L "$HOME/Projects/labwc" ]; then
  if [ "$(readlink "$HOME/Projects/labwc")" != "$REPO/docs/labwc" ]; then
    ln -sfn "$REPO/docs/labwc" "$HOME/Projects/labwc"
    echo "relinked: $HOME/Projects/labwc"
  fi
elif [ ! -e "$HOME/Projects/labwc" ]; then
  ln -s "$REPO/docs/labwc" "$HOME/Projects/labwc"
  echo "linked: $HOME/Projects/labwc"
else
  echo "NOTE: $HOME/Projects/labwc exists and is not a symlink — left alone."
fi

# Seed empty state files the scripts read (touch-if-missing only: never
# truncate existing history/pins/logs). Most scripts also cope with a
# missing file, but starting from a known seeded state makes a fresh
# account behave identically everywhere and simplifies diagnosis.
#   session.jsonl / last-region / logs : empty file == "no entries yet"
#   pins.json                          : seeded "[]" (valid JSON, no pins)
# Deliberately NOT seeded: clipboard "private"/"suppress" flags — their
# mere existence changes recorder behaviour, so they must stay absent.
seed_empty() {
  [ -e "$1" ] || { : > "$1"; echo "seeded empty: $1"; }
}
seed_empty "$XDG_CACHE_HOME/labwc-clipboard-widget/session.jsonl"
seed_empty "$XDG_CACHE_HOME/labwc-clipboard-widget/add-error.log"
seed_empty "$XDG_CACHE_HOME/pip-window/pip-toggle.log"
seed_empty "$XDG_CACHE_HOME/screenshot/last-region"
if [ ! -e "$XDG_DATA_HOME/labwc-clipboard-widget/pins.json" ]; then
  printf '[]\n' > "$XDG_DATA_HOME/labwc-clipboard-widget/pins.json"
  echo "seeded: $XDG_DATA_HOME/labwc-clipboard-widget/pins.json ([])"
fi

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

# pywal: point the live configs at the rendered cache. PRESERVATION
# RULE: if the user already has a wal cache (their wallpaper + colours)
# keep it exactly as-is — never regenerate from the repo wallpaper over
# it; likewise a real (non-symlink) ~/.config/background is the user's
# wallpaper file and is never replaced (it becomes the wal source when
# no cache exists yet). Only a fresh account (nothing present) gets the
# repo FunkyPanda wallpaper + colours. Until/unless wal succeeds, the
# repo copies linked above are plain fallback files (mako config,
# fuzzel ini, labwc theme, swaylock config, waybar colours) with no
# absolute paths, so the session works on any username out of the box.
# Waybar's style.css @imports colors-waybar.css — safe because the
# fallback file above is always linked first; never delete it without
# a replacement in place. Python widgets (quick-menu, screenshot-tool,
# labwc-clipboard-widget, pip-window) read that same colours file via
# .local/bin/walpalette.py.
user_bg=""
if [ -f "$HOME/.config/background" ] && [ ! -L "$HOME/.config/background" ]; then
  user_bg="$HOME/.config/background"
fi
# pywal currently ignores XDG_CACHE_HOME and always writes ~/.cache/wal;
# accept either location in case a version honours the XDG variable.
wal_cache=""
for d in "$HOME/.cache/wal" "$XDG_CACHE_HOME/wal"; do
  if [ -f "$d/mako.conf" ] && [ -f "$d/labwc-themerc" ]; then wal_cache="$d"; break; fi
done
if [ -n "$wal_cache" ]; then
  echo "preserving existing pywal colours under $wal_cache (your wallpaper/colours stay as-is)"
elif command -v wal >/dev/null 2>&1; then
  wal_src="${user_bg:-$REPO/wallpaper/fp21.png}"
  [ -z "$user_bg" ] && link_one .config/background
  if wal -i "$wal_src" -n -t -q; then
    for d in "$HOME/.cache/wal" "$XDG_CACHE_HOME/wal"; do
      if [ -f "$d/mako.conf" ]; then wal_cache="$d"; break; fi
    done
  fi
fi
if [ -n "$wal_cache" ]; then
    mkdir -p "$XDG_CONFIG_HOME/mako" "$XDG_CONFIG_HOME/fuzzel" "$XDG_CONFIG_HOME/waybar" \
             "$XDG_CONFIG_HOME/swaylock" \
             "$XDG_DATA_HOME/themes/FunkyPanda/labwc"
    ln -sfn "$wal_cache/mako.conf" "$XDG_CONFIG_HOME/mako/config"
    ln -sfn "$wal_cache/fuzzel.ini" "$XDG_CONFIG_HOME/fuzzel/fuzzel.ini"
    ln -sfn "$wal_cache/labwc-themerc" \
            "$XDG_DATA_HOME/themes/FunkyPanda/labwc/themerc"
    ln -sfn "$wal_cache/colors-waybar.css" "$XDG_CONFIG_HOME/waybar/colors-waybar.css"
    [ -f "$wal_cache/swaylock.conf" ] && \
      ln -sfn "$wal_cache/swaylock.conf" "$XDG_CONFIG_HOME/swaylock/config"
    # Background follows pywal's source image unless the user has a real
    # wallpaper file of their own at ~/.config/background (kept as-is).
    if [ -z "$user_bg" ] && [ -e "$wal_cache/wallpaper" ]; then
      ln -sfn "$wal_cache/wallpaper" "$HOME/.config/background"
    fi
    echo "pywal links recreated under $wal_cache"
else
  echo "NOTE: no wal cache and wal unavailable/failed — keeping fallback configs."
  echo "      Your existing wallpaper (if any) is untouched; to generate colours:"
  echo "  wal -i ~/.config/background -n -t   # then re-run install.sh"
  [ -z "$user_bg" ] && link_one .config/background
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
  pgrep -af labwc-clipboard-add         # wl-paste --watch recorders running;
                                  # labwc-clipboard-widget itself is an on-demand
                                  # panel, NOT a daemon — this is the check
  notify-send test hi             # mako: should show ~5s, then expire
  ! grep -r '/home/<your-username>' ~/.config/labwc ~/.config/waybar
NEXT
