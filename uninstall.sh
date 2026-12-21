#!/bin/sh
# uninstall.sh — remove what install.sh deployed for this labwc setup.
#
# Default (safe) behaviour:
#   * stops the labwc session daemons this setup started,
#   * removes only symlinks that point into this repo (or into
#     ~/.cache/wal for the pywal-repointed configs) — real files and
#     foreign symlinks are NEVER deleted, just reported,
#   * removes only empty seed files / clipboard state dirs left empty,
#   * prunes directories install.sh created when they are empty,
#   * leaves this repo checkout itself in place.
#
# Flags:
#   --dry-run          print what would happen, change nothing
#   --yes              skip the confirmation prompt
#   --purge-data       also delete labwc state/history: clipboard
#                      session+pins stores, pip-window/screenshot cache
#                      and ~/.cache/wal (regenerable). Screenshots in
#                      ~/Pictures/Screenshots are user files — never
#                      touched, with or without this flag.
#   --restore-backups  after unlinking, restore the newest
#                      <file>.bak-<timestamp> install.sh made, if any
#   --remove-repo      also delete this repo checkout (must be under
#                      $HOME and named .dotfiles; needs --yes)
#   --system           also remove the root-owned battery-limit helper
#                      (/usr/local/libexec/set-battery-limit, TLP drop-in,
#                      sudoers rule) via sudo; without it, just prints
#                      the equivalent commands
#   --help             this text
#
# Keeping the path list in sync: LINK_PATHS below mirrors install.sh.
set -u

REPO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DRY=0; YES=0; PURGE=0; RESTORE=0; REMOVE_REPO=0; SYSTEM=0
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    --yes) YES=1 ;;
    --purge-data) PURGE=1 ;;
    --restore-backups) RESTORE=1 ;;
    --remove-repo) REMOVE_REPO=1 ;;
    --system) SYSTEM=1 ;;
    --help|-h) sed -n '2,40p' "$0"; exit 0 ;;
    *) echo "uninstall.sh: unknown flag: $a (try --help)" >&2; exit 2 ;;
  esac
done
[ -n "${HOME:-}" ] && [ "$HOME" != "/" ] || { echo "uninstall.sh: \$HOME unset or / — refusing" >&2; exit 1; }
[ "$REMOVE_REPO" = 1 ] && [ "$YES" != 1 ] && \
  { echo "uninstall.sh: --remove-repo requires --yes" >&2; exit 2; }

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

run() {
  if [ "$DRY" = 1 ]; then echo "dry-run: $*"; else echo "run: $*"; "$@" >/dev/null 2>&1 || true; fi
}
note() { echo "note: $*"; }

echo "repo: $REPO  ->  removing links from $HOME"
[ "$DRY" = 1 ] && echo "(dry-run: nothing will be changed)"

if [ "$YES" != 1 ] && [ "$DRY" != 1 ]; then
  printf 'Proceed? [y/N] '
  read -r ans || ans=""
  case "$ans" in y|Y|yes|YES) ;; *) echo "aborted."; exit 1 ;; esac
fi

# --- 1. Stop session daemons this setup started -------------------------------
# Exact binary names for the C daemons, repo-script paths for the python
# daemons/panels (never a broad pkill that could hit unrelated processes).
for c in waybar mako swayidle swaybg wlsunset; do
  run pkill -x "$c"
done
for s in labwc-clipboard-add clipboard-add battery-watch idle-watch hotcorner-pip hotcorner-windows \
         quick-menu pip-window screenshot-tool window-list mouse45; do
  run pkill -f "$HOME/.local/bin/$s"
done
# clipboard recorder children (wl-paste --watch labwc-clipboard-add ...) die with
# kill above via their parent shell line; make sure none linger:
run pkill -f "wl-paste --watch"
echo "stopped labwc session processes (if any)"

# --- 2. Remove deployed symlinks ----------------------------------------------
LINK_PATHS="
.config/labwc/rc.xml
.config/labwc/menu.xml
.config/labwc/environment
.config/labwc/autostart
.config/waybar/config.json
.config/waybar/config.jsonc
.config/waybar/config-overlay.jsonc
.config/waybar/style.css
.config/waybar/style-fox.css
.config/waybar/colors-waybar.css
.config/mako/config
.config/fuzzel/fuzzel.ini
.config/wal/templates/labwc-themerc
.config/wal/templates/fuzzel.ini
.config/wal/templates/mako.conf
.config/wal/templates/colors-waybar.css
.config/wal/templates/swaylock.conf
.config/libinput-gestures.conf
.config/xdg-desktop-portal/labwc-portals.conf
.config/xdg-desktop-portal-wlr/config
.config/gtk-3.0/settings.ini
.config/swaylock/config
.local/share/xdg-desktop-portal/portals/wlr.portal
.config/background
.local/bin/battery-watch
.local/bin/labwc-clipboard-add
.local/bin/labwc-clipboard-topbar
.local/bin/labwc-clipboard-widget
.local/bin/clipboard-add
.local/bin/clipboard-topbar
.local/bin/clipboard-widget
.local/bin/display-cycle
.local/bin/idle-watch
.local/bin/import-gnome-clip-pins.py
.local/bin/launcher
.local/bin/mouse45
.local/bin/hotcorner-pip
.local/bin/hotcorner-windows
.local/bin/window-list
.local/bin/pip-toggle
.local/bin/pip-window
.local/bin/pip-chooser
.local/bin/power-action
.local/bin/power-menu
.local/bin/quick-menu
.local/bin/record-gif
.local/bin/screenshot
.local/bin/screenshot-tool
.local/bin/start-audio
.local/bin/steam-suspend-guard
.local/bin/tailscale-menu
.local/bin/waybar-media
.local/bin/waybar-tailscale
.local/bin/xi
.local/bin/wal-recolor
.local/bin/walpalette.py
.local/share/themes/FunkyPanda/labwc/themerc
"
# Paths are HOME-relative in the list above; XDG overrides are handled for
# the state/cache dirs below. (install.sh links under $HOME too.)
for p in $LINK_PATHS; do
  dst="$HOME/$p"
  [ -L "$dst" ] || continue
  tgt=$(readlink "$dst")
  case "$tgt" in
    "$REPO"/*|"$REPO")
      run rm -f "$dst"; echo "unlinked: $dst" ;;
    */.cache/wal/*)
      # pywal-repointed live config (mako/fuzzel/themerc/waybar colors)
      run rm -f "$dst"; echo "unlinked (wal): $dst" ;;
    *)
      note "kept foreign symlink: $dst -> $tgt" ;;
  esac
  if [ "$RESTORE" = 1 ]; then
    newest=$(ls -d "$dst".bak-* 2>/dev/null | sort | tail -n 1)
    [ -n "$newest" ] && [ ! -e "$dst" ] && { run mv "$newest" "$dst"; echo "restored backup: $dst"; }
  fi
done
# Docs symlink (created by install.sh only when absent)
proj="$HOME/Projects/labwc"
if [ -L "$proj" ] && [ "$(readlink "$proj")" = "$REPO/docs/labwc" ]; then
  run rm -f "$proj"; echo "unlinked: $proj"
fi
# Any other real (non-symlink) files at those paths were pre-existing user
# files install.sh backed up before linking — report, never delete them.
for p in $LINK_PATHS; do
  dst="$HOME/$p"
  [ -e "$dst" ] && [ ! -L "$dst" ] && note "kept real file: $dst"
done

# --- 3. State/data: empty seeds by default, everything with --purge-data -----
if [ "$PURGE" = 1 ]; then
  run rm -rf "$XDG_CACHE_HOME/labwc-clipboard-widget" \
             "$XDG_DATA_HOME/labwc-clipboard-widget" \
             "$XDG_CACHE_HOME/clipboard-widget" \
             "$XDG_DATA_HOME/clipboard-widget" \
             "$XDG_CACHE_HOME/pip-window" \
             "$XDG_CACHE_HOME/screenshot" \
             "$XDG_CACHE_HOME/wal" \
             "$XDG_CACHE_HOME/fuzzel" \
             "$XDG_CACHE_HOME/brightnessctl" \
             "$XDG_STATE_HOME/labwc"
  echo "purged labwc cache/state (clipboard stores, pip/screenshot caches, wal cache; ~/Pictures/Screenshots untouched)"
else
  # Remove exactly the seed files install.sh creates, only while still
  # in their seeded state (empty, or pins.json == "[]").
  for f in "$XDG_CACHE_HOME/labwc-clipboard-widget/session.jsonl" \
           "$XDG_CACHE_HOME/labwc-clipboard-widget/add-error.log" \
           "$XDG_CACHE_HOME/clipboard-widget/session.jsonl" \
           "$XDG_CACHE_HOME/clipboard-widget/add-error.log" \
           "$XDG_CACHE_HOME/pip-window/pip-toggle.log" \
           "$XDG_CACHE_HOME/screenshot/last-region"; do
    if [ -f "$f" ] && [ ! -s "$f" ]; then run rm -f "$f"; echo "removed empty seed: $f"; fi
  done
  for pf in "$XDG_DATA_HOME/labwc-clipboard-widget/pins.json" \
            "$XDG_DATA_HOME/clipboard-widget/pins.json"; do
    if [ -f "$pf" ] && [ "$(cat "$pf" 2>/dev/null)" = "[]" ]; then
      run rm -f "$pf"; echo "removed empty seed: $pf"
    elif [ -e "$pf" ]; then
      note "kept clipboard pins (non-empty): $pf — re-run with --purge-data to delete"
    fi
  done
  for sf in "$XDG_CACHE_HOME/labwc-clipboard-widget/session.jsonl" \
            "$XDG_CACHE_HOME/clipboard-widget/session.jsonl"; do
    [ -s "$sf" ] && note "kept clipboard history (non-empty): $sf — re-run with --purge-data to delete"
  done
fi

# --- 4. Prune directories install.sh created, only if now empty --------------
for d in \
  "$XDG_CONFIG_HOME/labwc" "$XDG_CONFIG_HOME/waybar" "$XDG_CONFIG_HOME/mako" \
  "$XDG_CONFIG_HOME/fuzzel" "$XDG_CONFIG_HOME/wal/templates" \
  "$XDG_CONFIG_HOME/wal" "$XDG_CONFIG_HOME/gtk-3.0" \
  "$XDG_CONFIG_HOME/xdg-desktop-portal-wlr" \
  "$XDG_DATA_HOME/themes/FunkyPanda/labwc" "$XDG_DATA_HOME/themes/FunkyPanda" \
  "$XDG_DATA_HOME/themes" \
  "$XDG_DATA_HOME/xdg-desktop-portal/portals" \
  "$XDG_DATA_HOME/xdg-desktop-portal" \
  "$XDG_CACHE_HOME/labwc-clipboard-widget/images" "$XDG_CACHE_HOME/labwc-clipboard-widget" \
  "$XDG_DATA_HOME/labwc-clipboard-widget/images" "$XDG_DATA_HOME/labwc-clipboard-widget" \
  "$XDG_CACHE_HOME/clipboard-widget/images" "$XDG_CACHE_HOME/clipboard-widget" \
  "$XDG_DATA_HOME/clipboard-widget/images" "$XDG_DATA_HOME/clipboard-widget" \
  "$XDG_CACHE_HOME/pip-window" "$XDG_CACHE_HOME/screenshot" \
  "$XDG_CACHE_HOME/wal" "$XDG_CACHE_HOME/brightnessctl" \
  "$XDG_STATE_HOME/labwc" "$XDG_STATE_HOME" \
  "$HOME/Projects" "$HOME/Pictures/Screenshots" "$HOME/Pictures"
do
  [ -d "$d" ] && [ -z "$(ls -A "$d" 2>/dev/null)" ] && { run rmdir "$d"; echo "removed empty dir: $d"; }
done
# stale config dirs that still hold kept real files are reported, not forced:
for d in "$XDG_CONFIG_HOME/labwc" "$XDG_CONFIG_HOME/waybar" "$XDG_CONFIG_HOME/mako" \
         "$XDG_CONFIG_HOME/fuzzel" "$XDG_CONFIG_HOME/xdg-desktop-portal"; do
  [ -d "$d" ] && note "kept non-empty dir: $d"
done

# --- 5. Root-owned battery helper (optional, --system) ------------------------
SYSFILES="/usr/local/libexec/set-battery-limit /etc/tlp.d/99-charge-limit.conf /etc/sudoers.d/$(id -un)-battery-limit"
if [ "$SYSTEM" = 1 ]; then
  if [ "$DRY" = 1 ]; then echo "dry-run: sudo rm -f $SYSFILES"
  elif command -v sudo >/dev/null 2>&1; then sudo rm -f $SYSFILES && echo "removed battery-limit helper files"
  else note "sudo not found; remove manually: $SYSFILES"; fi
else
  note "battery-limit helper left in place; remove with: sudo rm -f $SYSFILES"
fi

# --- 6. Packages + repo itself -------------------------------------------------
if command -v xbps-remove >/dev/null 2>&1; then
  echo "note: labwc packages still installed; remove with e.g.: sudo xbps-remove labwc labwc-menu-generator waybar mako swayidle swaylock swaybg fuzzel grim slurp wf-recorder brightnessctl playerctl wlsunset xdg-desktop-portal-wlr network-manager-applet libinput-gestures"
elif command -v pacman >/dev/null 2>&1; then
  echo "note: labwc packages still installed; remove with e.g.: sudo pacman -Rns labwc waybar mako swayidle swaylock swaybg fuzzel grim slurp wf-recorder brightnessctl playerctl wlsunset xdg-desktop-portal-wlr qt6-wayland"
fi
note "this repo checkout was left in place: $REPO (re-run with --remove-repo --yes to delete it)"

if [ "$REMOVE_REPO" = 1 ]; then
  case "$REPO" in
    "$HOME"/.dotfiles|"$HOME"/dotfiles)
      run rm -rf "$REPO"; echo "removed repo checkout: $REPO" ;;
    *) echo "uninstall.sh: refusing --remove-repo: $REPO is not \$HOME/.dotfiles" >&2; exit 1 ;;
  esac
fi

echo "Done. Log out/back in (or pick a non-labwc session) to finish; verify with: pgrep -a labwc; ls ~/.config/labwc 2>&1"
