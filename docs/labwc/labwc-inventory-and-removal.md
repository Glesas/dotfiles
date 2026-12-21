# labwc session — inventory & full-removal runbook

> Purpose: everything created/installed for the labwc migration, in one
> place. Hand this file to the assistant and say “remove labwc” and it can
> undo the whole experiment from this list. Companion plan:
> `gnome-to-labwc-t480s.md` (same directory).
>
> State at write time (2026-12-16, late evening): labwc live via GDM session,
> GNOME still installed and untouched as fallback. Nothing below has been
> removed yet except where noted (flatpak Moonlight — see §4).

## 1. Packages installed on 2026-12-16 (64, from `xbps-query -l` install dates)

Top-level packages installed on purpose (by user via sudo, on assistant's instruction):

```
labwc labwc-menu-generator Waybar mako swayidle swaylock swaybg wlr-randr
kanshi fuzzel cliphist grim slurp wf-recorder brightnessctl playerctl
wlsunset xdg-desktop-portal-wlr network-manager-applet libinput-gestures
moonlight-qt qt6-wayland qt6-plugin-tls-openssl
xtools   (installed by user 2026-12-16 late, packaged xi — supersedes the user-local script copy)
Also installed 2026-12-16 late, after the list above was written:
CopyQ (now unused — clipboard replaced it, §6), satty (screenshot editor, active).
Full regenerated list (80 pkgs that day) is in labwc-setup-and-maintenance.md §4.
```

Dependencies pulled automatically the same day (full list from the package DB):

```
SDL2_ttf Waybar aml atkmm-2.28.3_1 basu brightnessctl cairomm cliphist
double-conversion fcft fuzzel glibmm-2.66.8_1 grim gtk-layer-shell gtkmm-3.24.8_1
jsoncpp kanshi labwc labwc-menu-generator libb2 libinput-gestures libliftoff
libmpdclient libresvg0 libscfg libsfdo libsigc++ libutf8proc mako moonlight-qt
network-manager-applet pangomm playerctl qt6-core qt6-dbus qt6-declarative qt6-gui
qt6-network qt6-plugin-tls-openssl qt6-sql qt6-svg qt6-wayland qt6-wayland-client
qt6-widgets slurp swaybg swayidle swaylock tslib vali wf-recorder wlr-randr
wlroots0.20 wlsunset wmctrl xcb-util-cursor xcb-util-errors xcb-util-image
xcb-util-keysyms xcb-util-renderutil xcb-util-wm xdg-desktop-portal-wlr
xdg-utils xset
```

Notes:
- Void package names are case-sensitive where shown: **`Waybar`** (capital W).
- The `qt6-*` stack arrived with `moonlight-qt` (plus `qt6-wayland` +
  `qt6-plugin-tls-openssl`, added to fix Moonlight's TLS/Wayland plugins).
- Already present before (not ours): `wl-clipboard`, `git`, PipeWire stack,
  TLP, NetworkManager, blueman, pavucontrol, gjs, VAAPI drivers.

## 2. Files created

> **2026-12-17 — everything below now lives in `~/.dotfiles`** (git repo,
> staged, ready to push to GitHub): files were *moved* there and the live
> paths above/below are now symlinks into the repo (content-hash verified
> per file). `~/Projects/labwc` is a symlink to `~/.dotfiles/docs/labwc`.
> Excluded by design: clipboard state stores, dconf backup (secrets),
> fingerprint project, pywal cache output. See `~/.dotfiles/README.md`.
> Battery helper also created: `~/Projects/labwc/install-battery-limit-helper.sh`
> (installs root helper `/usr/local/libexec/set-battery-limit` + sudoers
> rule + `/etc/tlp.d/99-charge-limit.conf`; QS charging-limit presets).

Configs:
```
~/.config/labwc/rc.xml            keybindings, mouse, libinput, window rules, theme name
~/.config/labwc/menu.xml          labwc-menu-generator output + Favorites submenu
~/.config/labwc/environment       GTK theme, cursor, XKB ua,us,ru
~/.config/labwc/autostart         session autostart (swaybg/waybar/mako/swayidle/...)
~/.config/waybar/config.json      bar definition
~/.config/waybar/config.jsonc     copy of the above (Waybar prefers .jsonc; /etc/xdg one shadows plain .json)
~/.config/waybar/config-overlay.jsonc  overlay-layer copy for the launcher drawer (layer/exclusive/margin-top differ)
~/.local/bin/launcher             app-drawer wrapper: temporary overlay Waybar + fuzzel (Super binds in rc.xml)
~/.local/bin/mouse45              evdev Mouse4/Mouse5 injector for 3-finger back/forward gestures
~/.local/bin/hotcorner-pip        bottom-right touchpad hot corner -> focused-window PiP toggle (autostarted daemon)
~/.local/bin/hotcorner-windows    top-left cursor hot corner -> window switcher (autostarted daemon)
~/.local/bin/window-list          clickable toplevel list (fuzzel dmenu) -> wlrctl activate
~/.local/bin/pip-toggle           create/remove WTMB-style PiP thumbnails (focused window / --select-window picker / --all-off / --select region)
~/.local/bin/pip-window           dedicated PiP thumbnail (portal WINDOW capture -> GStreamer -> Gtk layer-shell; drag/scroll/hover-preview)
~/.local/bin/pip-chooser          portal-wlr dmenu chooser: returns the focused window (wlrctl state:active) while pip-window asks for it, else fuzzel
~/.config/xdg-desktop-portal-wlr/config   chooser_type=dmenu, chooser_cmd=$HOME/.local/bin/pip-chooser, max_fps=0 (uncapped)
~/.local/share/xdg-desktop-portal/portals/wlr.portal  user copy adding labwc to UseIn (enables ScreenCast portal under labwc)
~/.config/waybar/style.css        Funky Panda style (palette inlined; no @import)
~/.config/waybar/style-fox.css    inactive fox/orange variant
~/.config/mako/config             SYMLINK -> ~/.cache/wal/mako.conf
~/.config/swaylock/config         dark panda lock theme (bg #101010, red ring)
~/.config/xdg-desktop-portal/labwc-portals.conf
~/.config/fuzzel/fuzzel.ini       SYMLINK -> ~/.cache/wal/fuzzel.ini
~/.config/libinput-gestures.conf  3/4-finger swipe -> workspaces, vertical -> back/forward
~/.config/copyq/                  CopyQ config+data (maxitems=20 set via CLI; pin imported + pinned)
~/.config/wal/templates/labwc-themerc
~/.config/wal/templates/fuzzel.ini
~/.config/wal/templates/mako.conf
~/.cache/wal/{labwc-themerc,fuzzel.ini,mako.conf}   rendered by pywal
~/.local/share/themes/FunkyPanda/labwc/themerc     SYMLINK -> ~/.cache/wal/labwc-themerc
```

Scripts (`~/.local/bin/`):
```
screenshot            grim/slurp wrapper (area shows last region via slurp -r; area-fresh/full/window), satty editor auto-open, single-instance flock ($XDG_RUNTIME_DIR/screenshot.lock)
screenshot-tool       unified overlay (GTK layer-shell): frozen frame, last-area rect (drag/resize), Image/GIF toggle + Capture (Print key; supersedes screenshot-menu)
power-menu            fuzzel session/power menu (lock/suspend/exit/reboot/...)
display-cycle         Super+p / XF86Display (wlr-randr preferred mode)
waybar-tailscale      Waybar custom module backend (status JSON)
tailscale-menu        fuzzel Tailscale menu: copy IPs, exit-node set/clear, account switch, up/down
quick-menu            battery-click quick settings panel (raw wayland+cairo; audio/mic/kbd-bl/wifi/bt/battery/GSConnect/tailscale)
import-gnome-clip-pins.py   one-off GNOME clipboard-cache rescue (already run)
record-gif                  Ctrl+Print toggle: wf-recorder region -> animated GIF (ffmpeg palette pass)
waybar-media                custom media module backend: icon + title truncated to 30 chars + artist (no paused label; center, left of clock)
labwc-clipboard-add               wl-paste --watch handler: RAM session store (text/png/gif), private-mode aware
labwc-clipboard-widget            GNOME Clipboard Indicator clone panel (pins + session, toggle via pidfile/flock)
labwc-clipboard-topbar            Waybar custom module backend: bare icon / 15-char snippet / image-gif glyph
xi                          upstream xtools script fetched+inspected, installed user-local (packaged alt: sudo xbps-install xtools)
```
(`~/.local/bin/start-audio` is **pre-existing**, not ours — keep it either way.)

Data / backups:
```
~/labwc-backup-dconf-2026-12-16.txt        full GNOME dconf dump, chmod 600, CONTAINS SECRETS (GSConnect cert)
~/clipboard-pins-export-20261216-234559/   pins.txt (1 text favorite) + images/ (25 cached PNGs)
~/.cache/cliphist/db                       created by cliphist watchers + pin import
~/.cache/fuzzel/                           fuzzel cache (first runs)
~/.cache/screenshot/last-region            last slurp region for Print reuse
~/Projects/labwc/gnome-to-labwc-t480s.md   main plan
~/Projects/labwc/labwc-inventory-and-removal.md   this file
```

## 3. Pre-existing files modified / renamed

```
~/.xinitrc  ->  ~/.xinitrc.openbox.bak     (it exec'd openbox-session, which isn't installed)
~/.config/mako/config                      created by us, then replaced by wal symlink (delete symlink on removal)
~/.config/"Moonlight Game Streaming Project"/Moonlight.conf
                                             native Moonlight config (copied by user from the old flatpak one)
```
Changed by user via sudo during the experiment — **keep regardless of labwc** (they fix pre-existing bugs):
```
/etc/sv/fp-fingerkeys/run      path -> ~/Projects/fp-trackpad-binds/fp-fingerkeys.py
/etc/fp-fingerkeys.json        path -> .../fp-trackpad-binds/fp-tailscale-toggle.py
TLP thresholds verified applying (75/80)
```
No new system (runit) services were enabled. labwc runs as a GDM session
(`labwc.desktop` ships with the package). No cron jobs.

## 4. Already removed during the experiment (not by the labwc install itself)

- Flatpak Moonlight + runtimes + the `flatpak` package: **already gone**
  (native `moonlight-qt` replaced it; `~/.var/app/com.moonlight_stream.Moonlight/`
  flatpak data may still linger — delete it only after confirming the native
  config works, it is the old flatpak config copy).
- To restore flatpak Moonlight instead of native: see the optional block in §5.

## 5. Removal runbook (full labwc purge)

Prefer the scripted version: `./uninstall.sh --yes [--purge-data]
[--restore-backups] [--remove-repo] [--system]` removes the session
daemons, every symlink into the repo (and the pywal-repointed live
configs), empty seed files and install-created dirs, and reports kept
real files / non-empty clipboard stores instead of deleting them.
`--purge-data` additionally deletes clipboard history+pins, pip/
screenshot caches and `~/.cache/wal` (never `~/Pictures/Screenshots`).
The manual runbook below remains for the package/system-level steps
the script only prints (distro package removal, battery helper
unless `--system`).

```sh
# 0. Log out of labwc, back into GNOME first (GDM session chooser).
#    The commands below also work from a tty.

# 1. Remove the labwc stack (CopyQ included — installed by user later):
sudo xbps-remove labwc labwc-menu-generator Waybar mako swayidle swaylock swaybg wlr-randr kanshi fuzzel cliphist grim slurp wf-recorder brightnessctl playerctl wlsunset xdg-desktop-portal-wlr network-manager-applet libinput-gestures CopyQ xtools
sudo xbps-remove -o   # review orphans first; this also drops the qt6 stack ONLY if moonlight-qt goes too (step 4)

# 2. Delete configs/scripts/themes created for labwc:
rm -rf ~/.config/labwc ~/.config/waybar ~/.config/mako ~/.config/copyq ~/.config/fuzzel ~/.config/xdg-desktop-portal-wlr ~/.config/libinput-gestures.conf ~/.config/xdg-desktop-portal/labwc-portals.conf ~/.config/wal/templates/labwc-themerc ~/.config/wal/templates/fuzzel.ini ~/.config/wal/templates/mako.conf ~/.cache/wal/labwc-themerc ~/.cache/wal/fuzzel.ini ~/.cache/wal/mako.conf ~/.cache/pip-window ~/.local/share/themes/FunkyPanda ~/.cache/cliphist ~/.cache/fuzzel ~/.cache/screenshot
rm -f ~/.local/bin/screenshot ~/.local/bin/screenshot-tool ~/.local/bin/record-gif ~/.local/bin/waybar-media ~/.local/bin/power-menu ~/.local/bin/display-cycle ~/.local/bin/waybar-tailscale ~/.local/bin/tailscale-menu ~/.local/bin/quick-menu ~/.local/bin/quick-menu.fuzzel.bak ~/.local/bin/idle-watch ~/.local/bin/launcher ~/.local/bin/mouse45 ~/.local/bin/hotcorner-pip ~/.local/bin/hotcorner-windows ~/.local/bin/window-list ~/.local/bin/pip-toggle ~/.local/bin/pip-window ~/.local/bin/pip-chooser ~/.local/bin/import-gnome-clip-pins.py ~/.local/bin/xi ~/.local/bin/labwc-clipboard-add ~/.local/bin/labwc-clipboard-widget ~/.local/bin/labwc-clipboard-topbar; rm -rf ~/.local/share/labwc-clipboard-widget
# NOTE: live configs are symlinks into ~/.dotfiles — the rm commands above
# remove the links; delete the repo itself too for a full purge:
# rm -rf ~/.dotfiles

# 3. Restore the original xinitrc:
mv ~/.xinitrc.openbox.bak ~/.xinitrc

# 4. OPTIONAL — full revert of Moonlight too (native moonlight-qt is fine to KEEP;
#    it is independent of labwc and better than the flatpak was):
# sudo xbps-remove moonlight-qt && sudo xbps-remove -o
# sudo xbps-install -S flatpak
# flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
# flatpak install -y flathub com.moonlight_stream.Moonlight
# (config: copy ~/.config/"Moonlight Game Streaming Project" back into
#  ~/.var/app/com.moonlight_stream.Moonlight/config/ if needed)

# 5. After GNOME login is verified working, delete the secret-bearing backup:
rm ~/labwc-backup-dconf-2026-12-16.txt

# 6. Last of all (deletes this file too):
# rm -rf ~/Projects/labwc
```

Verify afterwards: GNOME session starts, `df -h /` back to sane, no
labwc/waybar/mako/CopyQ processes, GDM no longer offers a labwc session.

## 6. Wishlist disposition (2026-12-16)

1. **Screenshot on Print with selection** — done: `Print` opens the unified
   `screenshot-tool` overlay (frozen frame, last-area rectangle shown and
   draggable, Image/GIF toggle + Capture button inside); direct binds
   remain: `Shift+Print` = fresh area,
   `Alt+Shift+Print` = fresh + 2s delay, `Alt+Print` = window (slurp
   fallback), `Ctrl+Print` = GIF toggle. Annotation: script auto-uses
   **satty** if installed (`sudo xbps-install satty`) — draw/arrows/text/blur
   editor between capture and save; swappy fallback. GIF: `Ctrl+Print`
   toggles `record-gif` (region → animated GIF, wf-recorder + ffmpeg,
   copied to clipboard as image/gif).
2. **Clipboard topbar + previews + pinning, cache only pinned** — CopyQ
   removed at user request (not a fan); replaced by a faithful clone of the
   GNOME Clipboard Indicator (`labwc-clipboard-widget`, GTK layer-shell panel):
   bare 📋 in the bar when empty, ~15-char snippet after a text copy,
   📋🖼/🎬 glyph for image/GIF; click (or `Super+Shift+V`) opens the panel —
   **pinned section on top, this-session copies below**, image thumbnails,
   📍 pin toggles, 🗑 clear-session, 🕵 private-mode toggle that stops
   recording. Session history lives only in RAM
   (`$XDG_RUNTIME_DIR/labwc-clipboard-widget/`, cleared at login; recorders are
   three `wl-paste --watch` → `labwc-clipboard-add` lines in autostart); pins are
   the only disk-persisted store (`~/.local/share/labwc-clipboard-widget/`,
   seeded with the 1 rescued text favorite). The 25 exported PNGs remain
   files in the export folder (history cache, not all favorites).
   GIF caveat (tested): Nautilus prefers an image stream over a file URI
   when both are offered (proven: three `Pasted image*.png` from
   dual-offer pastes). Final method (braindead): `record-gif` renders the
   GIF to RAM (`/tmp/clip-*.gif`, tmpfs; archive copy in
   Pictures/Screenshots) and puts a *file copy* (uri-list only, via
   wl-copy — no CopyQ dependency) on the clipboard; Nautilus then copies
   the actual .gif file. Panel redesign (user feedback): headerless
   (Private/Clear in footer, no title/close/pinned labels, separator line
   only), click-away/Esc closes, radio indicator shows the live clipboard
   item, widget copies are suppress-marked so they don't re-enter session
   history, image row click copies (🔍 opens full-size preview; clicking
   the preview image also copies). Radio indicators are simple ●/○ glyphs;
   the recorder serializes updates with a file lock + atomic replace and
   dedupes by content (move-to-top, GNOME-style) — unlocked concurrent
   updates previously lost a PNG entry. Stores are now separate by
   design: session cache persists in ~/.cache/labwc-clipboard-widget/ capped
   at 5 MB total (oldest pruned first, pins untouched); pins store in
   ~/.local/share/labwc-clipboard-widget/ capped at 50 MB (oldest-first
   eviction with a notification, newest pin never evicted). Session
   rows have per-item ✖ delete (locked, atomic rewrite).
3. **Tailscale quick menu** — done: `tailscale-menu` (copy own/peer IPs,
   set/clear exit node, switch account, up/down), from the Waybar TS module
   click or bar Menu → Tailscale. (`Super+s` bind removed — it didn't work.)
4. **Centered date+time / calendar / notifications** — done: clock centered
   (`%d %b %H:%M:%S`; **left-click → notification history** (makoctl | fuzzel),
   **middle-click → `gnome-calendar`** with real Evolution events; the stray
   duplicate right-side clock was removed), mako anchored top-center.
   CPU/MEM/Temp monitors moved to the left cluster, after Tailscale.
5. **Quick-settings volume/mic/per-app panel** — nah bruh, click the 🎧 in
   the bar once: pavucontrol already does per-app sliders, the mic slider,
   and >100% by scrolling on the slider. Custom panel not built.
6. **Quick menu** — done (`quick-menu`); its bar Menu button was later
   removed at user request (battery % now occupies the far-right slot and
   the BT module was removed too; battery click opens quick-menu;
   **power actions live inside the same menu**: Suspend / Logout /
   Reboot / Shutdown — no Lock item): audio/mic mute + ◀/▶ mic-volume
   items (adjust 5% and reopen), keyboard backlight cycle (raw off/low/
   high levels), Wi-Fi toggle + network picker, Bluetooth explicit
   on/off label, battery info incl. charging limits,
   GSConnect preferences, Tailscale submenu. Editing the charging limits
   themselves: nah bruh — set-and-forget TLP 75/80 is the point; the menu
   shows the numbers, root edits stay in a terminal.