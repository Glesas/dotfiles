# GNOME → labwc migration plan — ThinkPad T480s (Void Linux)

> Audit date: 2026-12-16 · Machine: ThinkPad T480s, i5-8250U, Intel UHD 620,
> 15 GiB RAM, 1920×1080 eDP-1 · OS: Void Linux (runit/elogind, no systemd),
> kernel 6.18.64_1 · Current DE: GNOME 48.7 on Wayland (session type `wayland`).
>
> Goal: keep the *same workflow* (same hotkeys, buttons, workspaces, tray
> functions, fingerprint gestures…) on labwc (Openbox-style stacking
> compositor for Wayland), dropping GNOME Shell/Mutter/gsd/GDM bulk to save
> RAM, disk, and battery — without re-learning a tiling WM.
>
> This file is the plan + config skeletons. Nothing has been installed or
> removed yet. Secrets from `dconf` (GSConnect certificate, IRC account data)
> are intentionally **not** copied here.

---

## 0. TL;DR

- Target stack (all verified present in your Void repos on 2026-12-16):
  `labwc 0.20.3` + `Waybar 0.16.0` + `mako 1.11` + `swayidle/swaylock` +
  `swaybg` + `fuzzel 1.15` (launcher) + `cliphist+wl-clipboard` +
  `grim/slurp` (screenshots) + `brightnessctl/playerctl/wpctl` (Fn keys) +
  `xdg-desktop-portal-wlr 0.8.5` + `wlsunset` (night light) +
  `labwc-menu-generator 0.2` (root menu). PipeWire/WirePlumber, TLP,
  NetworkManager, blueman, pavucontrol, GDM-for-now: keep as-is.
- Expected saving (honest numbers in §1/§12.4): DE idle RSS from ~850 MB
  (gnome-shell + gsd-* + evolution/goa/tracker/ibus stack, summed RSS) down
  to ~80–120 MB for labwc+waybar+mako+idle/lock+bg. Disk: only ~215 MB is
  in `gnome*`-named packages themselves; the real win is dropping the
  exclusive deps (Mutter, evolution-data-server, localsearch/tracker, GOA,
  GNOME apps you don't use) — order of 1–3 GB — **not** the 82 GB Steam
  library that actually fills your disk.
- Battery: labwc itself is a minor win next to (a) no tracker indexing /
  no evolution polling, (b) no Steam/GSR autostart at idle, (c) TLP already
  configured. Don't expect miracles while Zen+Steam idle in background.
- Hard gaps (no labwc equivalent, §11): global app menu, GNOME overview
  search providers + visual workspace picker, any-window PiP thumbnails,
  native touchpad gestures, native hot corners. Workarounds exist for most.

### ⚠️ Three things to fix regardless of this migration

1. **Root FS is 100% full** — `/dev/sda2` 112G, 110G used, ~1G free.
   `~/.local/share/Steam` alone is **82G**. Free space *before* any
   `xbps-install`/`xbps-remove` (package cache needs scratch space).
   GNOME is not your disk problem.
2. **Fingerprint binds are currently broken.** The runit service
   `/etc/sv/fp-fingerkeys/run` executes
   `~/Projects/fp-fingerkeys.py`, which does not exist (the file
   lives in `~/Projects/fp-trackpad-binds/`). Log shows a fail-loop
   (“three failed starts; power-cycling the fingerprint reader”, every few
   seconds). Only `runsv`+`svlogd` are running, no python child. Same stale
   path in `/etc/fp-fingerkeys.json` for the Tailscale toggle script.
   Fix the two paths, then the bindings in §9 work under any DE.
3. **Charge-threshold mismatch + no swap.** `/etc/tlp.conf` says
   `START_CHARGE_THRESH_BAT0=75 / STOP=80` and upower reports 75/80, but
   live sysfs read 95/100 at audit time, make sure to have 95/100   . Re-check with
   `sudo tlp-stat -b` and re-apply (`sudo tlp start`) after migration;
   the Battery-Health extension (your current setter) will be gone.
   Also: there is **0 B swap** on a 15 GiB machine running Zen+Steam —
   separate decision (swapfile/zram), labwc won't fix OOM pressure.

---

## 1. Baseline measurements (2026-12-16, loaded desktop: Zen + Steam open)

| Thing | Measured |
|---|---|
| `gnome-shell` RSS | ~300 MB |
| GNOME stack summed RSS (`gnome-shell`, `mutter-x11-frames`, all `gsd-*`, `evolution-*`, `goa-daemon`, `localsearch-3`, `gnome-keyring`, `xdg-desktop-portal*`, `ibus-*`, `gnome-session-binary`) | **~850 MB** summed RSS (shared pages double-counted, so treat as upper bound) |
| Biggest single `gsd-*`/daemons | localsearch-3 24 MB, gsd-xsettings 32 MB, gsd-power/media-keys/keyboard/color/wacom ~20 MB each, evolution-alarm-notify 37 MB, evolution-source-registry 23 MB |
| `ibus` stack | ~75 MB summed (daemon + extension-gtk3 + x11 + portal + memconf + engine-simple) — only needed for GNOME's xkb handling, see §7.4 |
| RAM overall | 15 GiB total, 14 GiB used, 1.3 GiB available, **0 swap** — pressure is from Zen (many GB across content processes) + Steam (~1 GB steam+webhelper), *not* GNOME |
| Disk | 112G root, 100% used. Steam 82G. `~/.cache` 434M, `~/Projects` 657M |
| GNOME packages | 68 packages matching `gnome` in `xbps-query -l`; direct `installed_size` sum of gnome-named/core pkgs ≈ 215 MB (gnome-shell 14 MB, mutter 8.4 MB, gnome-control-center 23 MB, evolution-data-server 17 MB, gdm 5.3 MB…). Most weight is in *deps* (gtk/glib/gstreamer/webkit) shared with apps you keep |
| Battery | BAT0 01AV478, 63%, 23.8 Wh of 37.75 Wh full (66% of 57 Wh design, 483 cycles), discharging at **10.3 W → ~2.3 h** under Zen+Steam load |
| Power stack already | TLP 1.10.2 (`powersave`+`balance_power` on BAT, `performance` on AC — live governor confirmed `powersave`), thinkfan, throttled, zcfan services present. Brightness at audit: 270/1515 (~18%) |

**Measurement protocol for after the migration** (same conditions, or the
numbers lie): fresh boot, same brightness, Zen/Steam closed, 10 min idle on
battery, record `upower -i …/battery_BAT0` energy-rate + `powertop`
(after `sudo powertop --calibrate`). Compare against an idle GNOME boot —
the loaded numbers above are *not* an idle baseline.

---

## 2. What you actually run today (the workflow to preserve)

### 2.1 Extensions — 23 enabled (20 user + 3 system), per-extension verdict

User dir: `~/.local/share/gnome-shell/extensions/` (~9 MB total).
`Disabled`: SmartAutoMoveNG + 11 stock `gnome-shell-extensions` extras
(apps-menu, drive-menu, places-menu, window-list, workspace-indicator, …).

| # | Extension | Your settings (from dconf) | labwc replacement | Verdict |
|---|---|---|---|---|
| 1 | **Space Bar** (workspaces in top bar, i3-like) | Left position (index 0); active ws = white-on-30%-white pill, radius 4, pad 3×8, weight 500; inactive 50% white, empty dimmer; scroll-wheel on panel (default), wrap per JustPerfection; smart-names off (default), labels are plain numbers | Waybar workspaces module (numbers 1–3) + CSS pill copied from Space Bar appearance; wheel-scroll via labwc mousebind on desktop for `GoToDesktop left/right` | **Replace** |
| 2 | **Custom Hot Corners Extended** | TL → toggle-overview; BL+Ctrl → move-window-to-next-ws; BR → make-thumbnail-win; 3 other entries are Ctrl-flag-only placeholders (no action). `watch-corners=false`, `panel-menu-enable=false` | No native hot corners in labwc. Map TL→fuzzel launcher, BL+Ctrl→`SendToDesktop right follow=no`, BR→PiP workaround (§11). Optional pointer-watcher script (§11.3) | **Replace (partial)** |
| 3 | **Touchpad Gesture Customization** | 4-finger horizontal swipe = workspace switching; 3-finger back/forward per-app shortcuts (Firefox/Zen/Chrome/Edge/Brave=5, image viewers=2/3, Spotify=4, Nautilus=1…); everything else NONE | labwc has **no** native gesture config (upstream issue #1156 open; Void pkg is 0.20.3). Optional `libinput debug-events` + `wtype` daemon (§11.2), or keys only | **Replace (optional daemon)** |
| 4 | **Clipboard Indicator** | history 20, favorite-cache 50 (cache-only-favorites), clear-button shown, **no keyboard toggle bound** (panel click only) | `wl-paste --type text --watch cliphist store` in autostart + fuzzel menu bound to a *new* key (suggest `W-S-v`) | **Replace** |
| 5 | **GSConnect** | Paired Pixel 8 Pro over LAN; phone battery alert at 80%, ring→pause media, share→`~/Downloads`; **indicators hidden**; plugins: sms, clipboard, mpris, findmyphone, telephony, share, mousepad, runcommand… | Keep the extension *directory* as a standalone D-Bus service (`service/daemon.js` is a plain `gjs` script; its `.service` file is already in `~/.local/share/dbus-1/services/`) **or** switch to Void `kdeconnect-26.08.3` (Qt, re-pair required). Test A first (§10) | **Keep-as-service (test)** |
| 6 | **Just Perfection** (shell tweaks) | Activities button **off**, show-apps button **on**, a11y/power icons off, airplane/dark-mode/night-light toggles hidden, animation level 4, dash icon 32, max search results 9, workspace wrap-around **on**, type-to-search on, demands-attention-focus on, panel-in-overview on, preview captions on, switcher delay off | Mostly “no equivalent needed”: there's no Activities button to hide, no overview search. Wrap-around → labwc `GoToDesktop wrap=yes` (default). Demands-attention → labwc focus rules are enough | **Drop** |
| 7 | **OpenBar** (top-bar theming) | Top, height 30, “Mainland”, transparent black bar (α≈0.9/0.8), white fg, **red accent #7d2528** (0.490/0.145/0.157), radius 10, bar hides in fullscreen, font Sans 12, wallpaper-derived colours, GTK+shell themed, hints 100 | Waybar CSS (30 px, transparent, red accent, radius) + labwc theme (dark, red accent) + keep GTK `Graphite-Dark`. Static colours, no auto-palette | **Replace (cosmetic)** |
| 8 | **Mpris Label** | Center of bar, auto-switch to most-recent player, double-click enabled, title-filter list (remix/live/unknown… stripped) | Waybar `mpris` module in center; filtering via `playerctl metadata` custom script if the noise-filter matters | **Replace** |
| 9 | **Quick Settings Audio Panel** + **Audio Devices Renamer** | Merged panel, per-device sliders, profile switcher, always-show input slider. Renamer maps are currently *identity* (no actual renames) | Waybar pulseaudio module (click → **pavucontrol**, already installed; it does per-device sliders + Scarlett/HDMI profiles). Renamer: nothing to port | **Replace** |
| 10 | **Quick Settings Avatar** | Avatar shown, no username/hostname, no bg | Drop (cosmetic). Waybar clock/user is enough; power menu shows actions, not identity | **Drop** |
| 11 | **Status Area Horizontal Spacing** | hpadding 4 | Waybar `spacing: 4` equivalent | **Drop (trivial)** |
| 12 | **AppIndicator/KStatusNotifier Support** | Tray right, compact, opacity 240/255 | Waybar `tray` module (SNI only — legacy XEmbed icons like Steam's may not show, §11.4) | **Replace (mostly)** |
| 13 | **System Monitor** (stock ext) | Defaults (no custom dconf) — CPU/mem(/net/swap) in top bar | Waybar `cpu`/`memory`/`temperature` modules, click → `btop` (in your Utilities folder already) | **Replace** |
| 14 | **Auto Move Windows** (stock ext) | `zen→ws1`, `steam`+`Team Fortress 2→ws2`, `Moonlight→ws3` | labwc `<windowRules>`: `SendToDesktop to="1/2/3" follow="no"` per identifier (§6.4). Verify identifiers on first run | **Replace** |
| 15 | **Window Thumbnails (WTMB)** | `Super+t` create thumbnail/PiP of any window; remove/toggle shortcuts unbound | No any-window PiP in labwc. `Super+t` → PiP workaround: toggle always-on-top + snap corner for browser PiP windows (§11.1) | **Partial / drop** |
| 16 | **PiP on Top** | Firefox PiP stays above (Wayland) | Window rule: PiP-titled windows → always-on-top at map (`ToggleAlwaysOnTop` action in rule — verify it fires once at map in 0.20.3) | **Replace (test)** |
| 17 | **Battery Health Charging** | ThinkPad (device-type 20), mode `ful`, thresholds via extension+polkit | **TLP** owns thresholds (already in `/etc/tlp.conf`); Waybar battery module shows %/time/thresholds. See warning #3 in §0 | **Replace (TLP)** |
| 18 | **Tailscale GNOME** | Indicator on, Taildrop available, funnels/https-certs off | Waybar custom module: `tailscale status --json` → icon + `100.x` IP / account; click = menu (up/down/switch). Daemon itself is a runit service already (`tailscaled`), unaffected | **Replace** |
| 19 | **Notes With History** | Right side, monochrome icon 14px, max-note 150 chars, notes path `~/`, **notes list currently empty** | Drop, or one text file opened by a Waybar click (`gnome-text-editor ~/notes.txt`). Nothing stored to migrate | **Drop** |
| 20 | **Global Menu** | App menus in top bar; hide app-name, bold name, shortcut labels always, fallback menu on; companion `daemon.js` exists in ext dir but **no daemon process was running** at audit | **No equivalent** in labwc (no global-menu protocol). Apps keep their own menus / CSD. `Super+Space`/client menu shows window ops with shortcuts instead | **Drop (known loss)** |
| 21 | **Weeks Start on Monday** | Calendar weeks start Monday | Waybar clock calendar tooltip `first-day-of-week` (check `waybar-clock(5)` after install) or keep `gnome-calendar` standalone | **Replace / keep app** |
| 22 | **User Themes** | Shell theme `Graphite-Dark` | Shell theme gone; keep GTK theme `Graphite-Dark` (gtk-3.0/settings.ini + gtk-4.0 symlinks already point there) + labwc theme | **Replace** |
| 23 | **SmartAutoMoveNG** | **Disabled** already (duplicate of #14, saved Steam/TF2 fullscreen state) | — | **Already dropped** |

Also present but not in the enabled list (stale entries in
`org.gnome.shell enabled-extensions`): `do-not-disturb-while-screen-sharing`,
`thinkpadthermal`, `drafts`, `touchup` — no dirs/processes found; ignore.

### 2.2 Core GNOME settings that define your feel

| Area | Current value | labwc translation (§) |
|---|---|---|
| Workspaces | Fixed **3**, `dynamic-workspaces=false`, only on primary output; names unset | `<desktops number="3">` (§6.1) |
| Titlebar buttons | `button-layout='close:icon,menu'` (close left; app-icon + window-menu right; **no** min/max buttons) | `<titlebar><layout>close:icon,menu</layout>` — labwc uses the same tokens (§6.2) |
| Titlebar mouse | Double-click = toggle-maximize, **middle-click = minimize**, right-click = menu | Same mousebinds in `TitleBar` context (§6.3) |
| Super+drag | mouse-button-modifier `Super` (move; right-button resize off) | `Frame` context: `W-Left` Drag→Move, `W-Right` Drag→Resize |
| Focus | click-to-focus, focus-new-windows `smart`, raise-on-click, auto-maximize on, center new windows, attach modal dialogs | labwc defaults are close; `placement policy=cascade`, focus followMouse=no |
| Tiling | `edge-tiling=true`; `Super+Left/Right` = tile halves (mutter keybindings) | `ToggleSnapToEdge left/right` (§6.5) + drag-to-edge snapping (default inner/outer 10px) |
| Interface | Dark, accent **red**, GTK `Graphite-Dark`, icons `Adwaitaru-red`, cursor `GoogleDot-White` **26px**, font Cantarell 12 (falls back to DejaVu — Cantarell not actually installed), text-scaling **0.8**, animations on, clock 24h + **seconds**, no weekday, battery % shown | `environment` file + Waybar CSS + labwc theme (§5, §8) |
| Wallpaper | `~/Pictures/fp21.png` (light) / `~/.config/background` (dark, same image) — “zoom” | `swaybg -i ~/.config/background` (§5.1) |
| Notifications | Banners on, show in lock screen | mako (§5.3) |
| Sound | Event sounds on, custom theme `__custom`, volume >100% allowed | GTK apps keep event sounds if their theme stays; volume cap raised in wpctl binds (§6.6) |
| Power keys | Power button = **nothing**; idle 300s lock; suspend AC 1500s / BAT 900s; idle-dim to 30%; night-light 22:00–07:00 @2700K manual | swayidle + swaylock + wlsunset + elogind (§9) |
| Privacy | Recent-files 30d, auto-empty trash/temp 5d+, USB-protection on | Housekeeping gone: use `systemd-tmpfiles`-alike / cronie? Void: just note it stops happening (§9.5) |

## 3. Keyboard: every binding you have, translated

Notation: GNOME `<Super>`→labwc `W-`, `<Alt>`→`A-`, `<Control>`→`C-`,
`<Shift>`→`S-`. Labwc matches by physical keycode first, so binds survive
ua/us/ru layout switches — same as GNOME.

### 3.1 Window manager binds (`org.gnome.desktop.wm.keybindings` + mutter)

| GNOME bind | Action | labwc rc.xml |
|---|---|---|
| `Alt+Tab` / `Shift+Alt+Tab` | switch windows (current WS only) | `A-Tab` `NextWindow workspace="current"` / `A-S-Tab` `PreviousWindow …` |
| `Alt+Above_Tab` (`Alt+``) / `Super+Above_Tab` (+Shift rev) | switch **group** (same app) | `A-grave` + `W-grave`: `NextWindow identifier="current"` |
| `Alt+Esc` / `Shift+Alt+Esc` | cycle windows (all WS) | `A-Escape`: `NextWindow workspace="all"` |
| `Ctrl+Alt+Tab` | cycle panels | *(no panels)* → bind to Waybar-element focus? Drop; use `W-Tab`? Keep unbound |
| `Super+d` | show desktop | `W-d` `ToggleShowDesktop` |
| `Alt+F4` | close | `A-F4` `Close` |
| `Alt+F10`, `Super+Up` | (toggle-)maximize | `A-F10` `ToggleMaximize`; `W-Up` `Maximize` |
| `Super+Down`, `Alt+F5` | unmaximize | `W-Down` `UnMaximize`; `A-F5` `UnMaximize` |
| `Super+h` | minimize | `W-h` `Iconify` |
| `Alt+Return` | toggle fullscreen | `A-Return` `ToggleFullscreen` |
| `Alt+F7` / `Alt+F8` | begin move / resize (keyboard) | `A-F7` `Move`, `A-F8` `Resize` (interactive, cursor-driven) |
| `Alt+F2` | run command dialog | `A-F2` Execute `fuzzel` (§3.3) |
| `Super+Page_Up/Down`, `Super+Alt+Left/Right`, `Ctrl+Alt+Left/Right`, `Ctrl+Alt+Up/Down` | switch workspace ←/→/↑/↓ | `W-Page_Up` etc. → `GoToDesktop to="left"/"right"` (Up/Down map to left/right on a 3-WS horizontal strip) |
| `Super+Home` / `Super+End` | first / last workspace | `W-Home` `GoToDesktop to="1"`; `W-End` `GoToDesktop to="last"` |
| `Super+Shift+Page_Up/Down`, `Super+Shift+Alt+Left/Right`, `Ctrl+Shift+Alt+Left/Right` | move window to ws ←/→ | `W-S-Page_Down` → `SendToDesktop to="right" follow="no"` |
| `Ctrl+Shift+Alt+Up/Down` | move window ws ↑/↓ | same, follows nothing |
| `Super+Shift+Home/End` | move window to first/last ws | `W-S-Home/End` `SendToDesktop to="1"/"last" follow="no"` |
| `Super+Shift+Up/Down/Left/Right` | move window to other monitor | `MoveToOutput direction="up"…` (no-op on single display, correct for docked use) |
| `Super+Left/Right` (mutter tiling) | tile half left/right | `ToggleSnapToEdge direction="left"/"right"` |
| `Super+p`, `XF86Display` (mutter) | switch monitor/project | `W-p` Execute `~/.local/bin/display-cycle` (wlr-randr script, §8.3) |
| `Super+Shift+Escape` (mutter) | cancel input capture | Drop (no capture mode) |
| *(empty in GNOME: `switch-applications`, `switch-input-source`, `activate-window-menu`, `raise/lower`, `toggle-above`, `move-to-corner/side-*`)* | — | Leave unbound, same as now. `W-Space`/`A-Space` → client window menu is a useful addition (labwc default) |

Default labwc binds that **collide** with yours and must be overridden:
`W-Return` (default: terminal — you use `Alt+Return` for fullscreen and
`Ctrl+Shift+A` for terminal, so unbind `W-Return`), `W-a` (default:
toggle-maximize — you use `W-Up`/`A-F10`, and `W-a` is your app-grid, §3.2),
`W-d` (default show-desktop — matches yours, fine).

### 3.2 Shell binds (`org.gnome.shell.keybindings`)

| GNOME bind | Action | labwc equivalent |
|---|---|---|
| *(overlay key `Super` alone)* + hot corner TL | overview | `Super_L` onRelease → Execute `fuzzel` **and** `W-a` → `fuzzel` (labwc docs: onRelease Super fires without breaking `W-x` combos) |
| `Super+a` | app grid | `W-a` → `fuzzel` |
| `Super+v`, `Super+m` | message tray (notifications) | `W-v`/`W-m` → Execute `makoctl history` (or toggle mako list) |
| `Super+s` | quick settings | No single panel: `W-s` → Execute `pavucontrol`? Better: make `W-s` open a fuzzel power/audio menu script (§5.5). Decide in testing |
| `Super+n` | focus active notification | `W-n` → `makoctl activate` (closest; mako has no “focus source window”) |
| `Super+1…9` | switch to running app N (dash order) | **No direct equivalent.** Approximate per number with `If/ForEach` run-or-raise (`identifier="zen"` → `GoToDesktop` its ws + raise, else Execute). Only 4 favourites exist, so bind 1–4: Zen, Nautilus, Todo(?), Remmina |
| `Super+Ctrl+1…9` | open new window of dash app N | Same script, `else` branch always Execute the app |
| `Print` | screenshot UI | `Print` → `grim ~/Pictures/Screenshots/…png` (+notify) |
| `Shift+Print` | screenshot area | `S-Print` → `grim -g "$(slurp)" …` |
| `Alt+Print` | screenshot window | `A-Print` → grim of active-window geometry — needs a `wlrctl`-style helper; fallback: `grim -g "$(slurp)"` until tested (§11.5) |
| `Ctrl+Shift+Alt+R` | screen-recording UI | → Execute `gsr-ui` (already your autostart recorder; its replay hotkeys live inside GSR) |

### 3.3 Media keys + custom binds (`settings-daemon.plugins.media-keys`)

Custom (yours): `Super+e` → `nautilus`, `Ctrl+Shift+a` → `ghostty`,
`Super+i` → control-center, `Super+t` → WTMB thumbnail (§11.1).

| Key(s) | GNOME action | labwc command |
|---|---|---|
| `XF86AudioRaise/LowerVolume` (+`Ctrl` variant) | volume ±6% step, >100% allowed | `wpctl set-volume @DEFAULT_AUDIO_SINK@ 6%+` / `6%-` (wpctl needs `-l 1.5` cap configured via `wireplumber`? — test; plain `wpctl` refuses >100% without allowing in its config) |
| `Shift+XF86Audio…Volume` (precise) / `Alt+…` (quiet) | finer / quieter steps | same with `1%+` / `2%+` — exact GNOME % semantics are internal; pick and test |
| `XF86AudioMute` (+`Alt` quiet) | mute | `wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle` |
| `XF86AudioMicMute` | mic mute | `wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle` |
| `XF86AudioPlay/Pause/Next/Prev/Stop` (+Ctrl variants) | MPRIS | `playerctl play-pause` / `next` / `previous` / `stop` |
| `XF86MonBrightnessUp/Down` | screen ± | `brightnessctl set 5%+` / `5%-` |
| `XF86KbdBrightnessUp/Down/OnOff` | keyboard backlight | `brightnessctl -d tpacpi::kbd_backlight set +` … (device verified present) |
| `XF86TouchpadToggle` (+`Ctrl+Super`) | toggle touchpad | **Gap**: no labwc action. Test first (wlroots may ignore); fallback = external script toggling libinput `sendEventsMode` via reconfigure (clunky). See §11.6 |
| `XF86WLAN/RFKill`, `XF86Bluetooth` | radio toggles | `nmcli radio wifi toggle`; `rfkill toggle bluetooth` (BT currently soft-blocked on your machine) |
| `XF86Sleep` | suspend | `loginctl suspend` (elogind) |
| `XF86PowerOff`, `Ctrl+Alt+Delete` (GNOME logout) | power menu / logout | `W-…`/`C-A-Delete` → power-menu script (§5.5) with labwc `Exit` for logout |
| `Super+l`, `XF86ScreenSaver` | lock screen | `swaylock -f` |
| `XF86Explorer` / `XF86Search` / `XF86WWW` / `XF86Mail` / `XF86Calculator` | home / search / browser / mail / calc | `nautilus` / `fuzzel` / `zen` / your mail app if kept / `gnome-calculator` (standalone OK) or drop |
| `XF86Battery` | battery status | notify-send with `upower` summary |
| `Super+F1` help, `Super+o`/`XF86RotationLockToggle` | help / rotate-lock | Drop / no-op (T480s is a clamshell) |
| `Alt+Super+s` screenreader, `Alt+Super+8/=/-` magnifier | a11y | labwc magnifier: `ToggleMagnify`, `ZoomIn`, `ZoomOut` exist — bind them. Orca: keep manual, not autostarted selectively for GNOME anymore |

## 4. Top bar → Waybar reconstruction

Current bar (left→right): invisible Activities · Space Bar workspaces ·
global app menu · Mpris label (center) … · notes · tray icons ·
GSConnect (hidden) · tailscale · clipboard · battery% · system-monitor ·
Mpris/audio quick-settings cluster · clock (24h+seconds, Kryvyi Rih
weather/clock widgets in shell) · avatar/power.

Target Waybar layout (30px OpenBar height, transparent, `spacing≈4`):

```
left:   labwc/workspaces (1 2 3 pills, Space-Bar CSS) · custom/tailscale · custom/mpris-center? (see note)
center: custom/media module (🦊/🎧 + title truncated to 30 chars — artist; no "(paused)" label, dimmed when paused; directly left of the centered clock)
right:  tray · pulseaudio (click=pavucontrol, wheel=volume) · bluetooth · network · cpu · memory · temperature
        battery (format="{capacity}%", tooltip=upower incl. thresholds) · clock {:%H:%M:%S}
        custom/power (click=power menu §5.5, icon=⏻)
```

Notes:
- Waybar's workspace modules: test `wlr/workspaces` first (labwc 0.20
  exposes ext-workspace-manager; Waybar 0.16 may need its labwc module —
  check `waybar -h`/man after install). If no labwc-capable module works,
  fall back to labwc's own workspace OSD (`popupTime`, §6.1) + the §3
  keybinds and drop the Waybar numbers — labwc has no sway IPC, so
  `sway/workspaces`/`swayrbar` are dead ends; don't waste time there.
- Global-menu slot (left of tray): **empty in labwc** (§11). Do not fake it.
- Clock tooltip/calendar: enable Waybar calendar (`"calendar": {"mode":
  "month"}`), weeks starting Monday to mirror the GNOME extension;
  click → `gnome-calendar` if kept (§12), else `fuzzel` clocks menu.
- Weather/clock widgets (Kryvyi Rih in `org.gnome.shell` weather +
  world-clocks): either keep `gnome-clocks`/`gnome-weather` standalone
  (GTK apps, cheap when closed) or a Waybar `custom/weather` wttr.in
  script. Recommendation: standalone apps only, no polling widget (battery).
- Battery module tooltip must show the *thresholds* (reads upower fields
  `charge-start-threshold`/`charge-end-threshold`), because after removing
  the Battery-Health extension nothing else displays them and the §0
  sysfs-vs-upower mismatch (95/100 vs 75/80) must stay visible until fixed.
- CPU/mem/temp: Waybar modules with `interval: 5` (GNOME system-monitor
  extension polled continuously; 5s is plenty and kinder to battery).
  Click memory → `btop`.

## 5. Session components (the non-compositor half of GNOME)

### 5.1 Wallpaper — `swaybg -i ~/.config/background -m fill &`
In labwc `autostart`. Your dark wallpaper file is the same fp21.png;
keep using `~/.config/background` so no file moves are needed.

### 5.2 Launcher — `fuzzel`
Bind `W-a`, `A-F2`, `Super_L`-onRelease, `XF86Search`. Fuzzel is
event-driven (0 MB idle, exits after launch), unlike the always-resident
overview. Extensions it replaces: overview/app-grid, `Super+Ctrl+N`
favourites-launch ballpark, search-providers (Settings/Contacts/Nautilus
sort order — **lost**, §11). Add a `fuzzel` portable `.desktop` for
`power-menu`, `cliphist-menu`, `screenshot-menu` scripts.

### 5.3 Notifications — `mako`
GNOME banners are on and shown on lock screen; per-app children were set
for Tweaks/Settings/GSConnect/Evolution/Zen/Nautilus/console/GOA/calc/
baobab/Polari. mako ignores per-app GNOME settings — re-create the two
that matter: `urgency=critical` styling for GSConnect-low-battery and
Tailscale-switch failures (your fp toggle script uses `notify-send -u
critical`, which mako honours).
```ini
# ~/.config/mako/config
background-color=#1e1e28F2
text-color=#ffffff
border-color=#7d2528
border-size=2
border-radius=10
default-timeout=5000
icons=1
```
History: `makoctl history` (bind `W-v`/`W-m`), `makoctl dismiss`,
`W-n` → `makoctl activate`.

### 5.4 Clipboard — `cliphist` + `wl-clipboard`
Autostart: `wl-paste --type text --watch cliphist store` and the image
variant. Menu script: `cliphist list | fuzzel --dmenu | cliphist decode | wl-copy`.
Bind the *new* key `W-S-v` (Clipboard Indicator had no bind; `W-v` stays
notifications). Caveat: GNOME's clipboard persisted via the shell;
cliphist persists to `~/.cache/cliphist` — same UX, and Wayland-native
objects (Zen text, Ghostty) work; XWayland copies flow through
xwaylandvideobridge-less X11→Wayland clipboard in labwc (test with Steam).

### 5.5 Power / session menu — one script, many binds
`~/.local/bin/power-menu` (fuzzel dmenu list): Lock (`swaylock -f`),
Suspend (`loginctl suspend`), Exit labwc, Reboot, Shutdown,
Settings (`gnome-control-center` if kept), Audio (`pavucontrol`),
Bluetooth (`blueman-manager`). Bound from: Waybar power button, `W-s`
(replacing quick-settings), `Ctrl+Alt+Delete`, `XF86PowerOff`.
This preserves your “power button does nothing, everything via menu”
habit — pair it with elogind `HandlePowerKey=ignore` (§9.2).

### 5.6 Screenshots / recording
`grim` + `slurp` per §3.2; save to `~/Pictures/Screenshots/$(date +%F-%H%M%S).png`,
then `wl-copy < file` + `makoctl` notify (GNOME UI copied to clipboard too).
Recording stays `gsr-ui` (already autostarted; needs `xdg-desktop-portal-wlr`,
§10) — GPU Screen Recorder's own replay hotkeys are independent of the DE.

## 6. labwc configuration skeleton (`~/.config/labwc/`)

Files: `rc.xml` (WM), `menu.xml` (right-click/root menu, generate with
`labwc-menu-generator` then hand-add Games/Office groups §12),
`autostart` (shell script, §10.3), `environment` (vars, §10.2),
`xinitrc` (only for XWayland apps that need it — your existing X11
`.xinitrc` for Bryce/Openbox stays untouched, §12.3).
Reload without restarting: `labwc --reconfigure` (or `SIGHUP`).

### 6.1 Core / workspaces / focus
```xml
<?xml version="1.0"?>
<labwc_config>
  <core><decoration>server</decoration><gap>0</gap></core>
  <focus><followMouse>no</followMouse><raiseOnFocus>no</raiseOnFocus></focus>
  <placement><policy>cascade</policy></placement>
  <desktops number="3"><prefix>Workspace</prefix><popupTime>0</popupTime></desktops>
  <windowSwitcher preview="yes" outlines="yes">
    <osd show="yes" style="classic" output="all" />
  </windowSwitcher>
  <snapping><range inner="10" outer="10" /><cornerRange>50</cornerRange>
    <topMaximize>yes</topMaximize></snapping>
```
Fixed-3 + primary-only workspaces = labwc default semantics (a workspace
covers all outputs; on your single eDP-1 that matches `workspaces-only-on-primary`).

### 6.2 Theme + titlebar (`<theme><titlebar><layout>close:icon,menu</layout>`)
Same button tokens as Mutter's `close:icon,menu`. Colour/Font: dark theme,
title font *Adwaita Sans Bold 11* → `Sans`/`DejaVu Sans` bold 11 (Cantarell
isn't installed; fc-match resolves DejaVu — don't install Cantarell just
for this). Corner radius 8 (labwc max mechanic) approximates OpenBar's 10.
Drop-shadows off (battery, and labwc default is off).

### 6.3 Mouse (`<mouse>`)
```xml
<mouse>
  <doubleClickTime>400</doubleClickTime>   <!-- GNOME mouse double-click=400 -->
  <context name="TitleBar">
    <mousebind button="Left" action="DoubleClick"><action name="ToggleMaximize"/></mousebind>
    <mousebind button="Middle" action="Click"><action name="Iconify"/></mousebind>
    <mousebind button="Right" action="Click"><action name="ShowMenu" menu="client-menu"/></mousebind>
  </context>
  <context name="Frame">
    <mousebind button="W-Left" action="Drag"><action name="Move"/></mousebind>
    <mousebind button="W-Right" action="Drag"><action name="Resize"/></mousebind>
  </context>
  <context name="Desktop">
    <!-- Space-Bar scroll-through-workspaces behaviour -->
    <mousebind direction="Up" action="Scroll"><action name="GoToDesktop" to="left"/></mousebind>
    <mousebind direction="Down" action="Scroll"><action name="GoToDesktop" to="right"/></mousebind>
    <mousebind button="Right" action="Press"><action name="ShowMenu" menu="root-menu"/></mousebind>
  </context>
</mouse>
```
`default` mousebinds: don't include `<default/>` blindly — it re-adds
`W-Left=Move` etc. (fine) but also titlebar defaults you'd then duplicate;
either use `<default/>` + overrides, or write the section out. Test once.

### 6.4 Keyboard (`<keyboard>`) — skeleton of the §3 tables
```xml
<keyboard>
  <repeatRate>30</repeatRate><repeatDelay>500</repeatDelay>
  <keybind key="A-Tab"><action name="NextWindow" workspace="current"/></keybind>
  <keybind key="A-S-Tab"><action name="PreviousWindow" workspace="current"/></keybind>
  <keybind key="A-grave"><action name="NextWindow" workspace="current" identifier="current"/></keybind>
  <keybind key="W-grave"><action name="NextWindow" workspace="current" identifier="current"/></keybind>
  <keybind key="A-Escape"><action name="NextWindow" workspace="all"/></keybind>
  <keybind key="A-F4"><action name="Close"/></keybind>
  <keybind key="A-F10"><action name="ToggleMaximize"/></keybind>
  <keybind key="W-Up"><action name="Maximize"/></keybind>
  <keybind key="W-Down"><action name="UnMaximize"/></keybind>
  <keybind key="A-F5"><action name="UnMaximize"/></keybind>
  <keybind key="W-h"><action name="Iconify"/></keybind>
  <keybind key="A-Return"><action name="ToggleFullscreen"/></keybind>
  <keybind key="A-F7"><action name="Move"/></keybind>
  <keybind key="A-F8"><action name="Resize"/></keybind>
  <keybind key="W-d"><action name="ToggleShowDesktop"/></keybind>
  <keybind key="W-Left"><action name="ToggleSnapToEdge" direction="left"/></keybind>
  <keybind key="W-Right"><action name="ToggleSnapToEdge" direction="right"/></keybind>
  <keybind key="W-Page_Down"><action name="GoToDesktop" to="right"/></keybind>
  <keybind key="W-Page_Up"><action name="GoToDesktop" to="left"/></keybind>
  <keybind key="C-A-Left"><action name="GoToDesktop" to="left"/></keybind>
  <keybind key="C-A-Right"><action name="GoToDesktop" to="right"/></keybind>
  <keybind key="C-A-Up"><action name="GoToDesktop" to="left"/></keybind>
  <keybind key="C-A-Down"><action name="GoToDesktop" to="right"/></keybind>
  <keybind key="W-Home"><action name="GoToDesktop" to="1"/></keybind>
  <keybind key="W-End"><action name="GoToDesktop" to="last"/></keybind>
  <keybind key="W-S-Page_Down"><action name="SendToDesktop" to="right" follow="no"/></keybind>
  <keybind key="W-S-Page_Up"><action name="SendToDesktop" to="left" follow="no"/></keybind>
  <keybind key="W-Return"><action name="None"/></keybind>  <!-- unbind labwc default terminal -->
  <keybind key="W-a"><action name="Execute" command="fuzzel"/></keybind>
  <keybind key="A-F2"><action name="Execute" command="fuzzel"/></keybind>
  <keybind key="Super_L" onRelease="yes"><action name="Execute" command="fuzzel"/></keybind>
  <keybind key="W-e"><action name="Execute" command="nautilus"/></keybind>
  <keybind key="C-S-a"><action name="Execute" command="ghostty"/></keybind>
  <keybind key="W-i"><action name="Execute" command="gnome-control-center"/></keybind>
  <keybind key="W-v"><action name="Execute" command="makoctl history"/></keybind>
  <keybind key="W-m"><action name="Execute" command="makoctl history"/></keybind>
  <keybind key="W-n"><action name="Execute" command="makoctl activate"/></keybind>
  <keybind key="W-s"><action name="Execute" command="power-menu"/></keybind>
  <keybind key="W-l"><action name="Execute" command="swaylock -f"/></keybind>
  <keybind key="C-A-Delete"><action name="Execute" command="power-menu"/></keybind>
  <keybind key="Print"><action name="Execute" command="sh -c 'screenshot full'"/></keybind>
  <keybind key="S-Print"><action name="Execute" command="sh -c 'screenshot area'"/></keybind>
  <keybind key="A-Print"><action name="Execute" command="sh -c 'screenshot window'"/></keybind>
  <keybind key="C-S-A-r"><action name="Execute" command="gsr-ui"/></keybind>
  <!-- media keys: XF86AudioRaiseVolume, XF86AudioLowerVolume, XF86AudioMute,
       XF86AudioMicMute, XF86AudioPlay/Pause/Next/Previous/Stop,
       XF86MonBrightnessUp/Down, XF86KbdBrightnessUp/Down,
       XF86WLAN/XF86RFKill/XF86Bluetooth, XF86Sleep, XF86PowerOff, XF86Battery
       → wpctl/playerctl/brightnessctl/nmcli/loginctl commands per §3.3;
       write them out explicitly (do not rely on labwc built-in audio binds,
       you need the 6% step + >100% behaviour) -->
</keyboard>
```
Modifier spelling reminder: labwc `S-` = Shift — careful with
`C-S-A-r` (Ctrl+Shift+Alt+R) vs GNOME `<Ctrl><Shift><Alt>R`. ✓

### 6.5 Window rules — auto-move + PiP + games
```xml
<windowRules>
  <windowRule identifier="*zen*"><action name="SendToDesktop" to="1" follow="no"/></windowRule>
  <windowRule identifier="*steam*"><action name="SendToDesktop" to="2" follow="no"/></windowRule>
  <windowRule identifier="*tf_linux64*"><action name="SendToDesktop" to="2" follow="no"/></windowRule>
  <windowRule identifier="*moonlight*"><action name="SendToDesktop" to="3" follow="no"/></windowRule>
  <windowRule title="*Picture-in-Picture*"><action name="ToggleAlwaysOnTop"/></windowRule>
  <windowRule identifier="*gsr*"><action name="ToggleAlwaysOnTop"/></windowRule>
</windowRules>
```
Verify actual identifiers on first boot (`labwc` window-switcher OSD shows
app_id; or `WAYLAND_DEBUG=client` on the app). Zen's app_id is *not*
`org.mozilla.firefox` — it's Zen-specific; wildcard `*zen*` covers the
cases seen, tighten after checking. Steam/TF2 are XWayland (WM_CLASS).

### 6.6 Magnifier (your `Alt+Super+8/=/-`)
```xml
<keybind key="A-W-8"><action name="ToggleMagnify"/></keybind>
<keybind key="A-W-equal"><action name="ZoomIn"/></keybind>
<keybind key="A-W-minus"><action name="ZoomOut"/></keybind>
```

## 7. Input: touchpad, TrackPoint, keyboard layouts

### 7.1 Devices (from `libinput list-devices`, kernel/udev — unchanged by DE)
- **Elan Touchpad** (`i2c:04f3:0020`, 98×61mm, gesture-capable)
- **Elan TrackPoint** (same unit; `scroll method *button`, scroll button BTN_MIDDLE)
- Internal keyboard; Video Bus / Power Button / Lid Switch (elogind, §9.2)

### 7.2 labwc libinput translation of your gsettings
```xml
<libinput>
  <device category="touchpad">
    <naturalScroll>yes</naturalScroll>
    <accelProfile>flat</accelProfile>
    <pointerSpeed>0.0</pointerSpeed>
    <tap>yes</tap><tapAndDrag>yes</tapAndDrag><dragLock>no</dragLock>
    <clickMethod>clickfinger</clickMethod>
    <scrollMethod>twofinger</scrollMethod>
    <disableWhileTyping>no</disableWhileTyping>  <!-- GNOME: false -->
    <middleEmulation>no</middleEmulation>
  </device>
  <device category="Elan TrackPoint">
    <accelProfile>flat</accelProfile><pointerSpeed>0.0</pointerSpeed>
    <scrollMethod>onbutton</scrollMethod><scrollButton>274</scrollButton> <!-- BTN_MIDDLE -->
    <naturalScroll>no</naturalScroll>
  </device>
  <device category="non-touch">
    <accelProfile>flat</accelProfile>
    <pointerSpeed>0.33</pointerSpeed>   <!-- GNOME mouse speed 0.3296 -->
    <naturalScroll>yes</naturalScroll>
  </device>
</libinput>
```
⚠️ **Known discrepancy to resolve on first boot:** GNOME gsettings says
touchpad `tap-to-click=true`, but live `libinput list-devices` under GNOME
reports *Tap-to-click: disabled* (and Disable-w-typing *enabled* vs
gsettings `disable-while-typing=false`). Mutter/Elan quirks — don't trust
either blindly; set labwc per the table, then touch-test taps and typing.
TrackPoint virtual-button scrolling (press middle, drag stick) is the
`onbutton` method above; your separate `trackpoint-stick.py` gamepad
relay grabs the device and will *conflict* with normal use — keep it
manual-only (it already is; nothing autostarts it) and re-check its
hardcoded `/dev/input/event10` against the live event number under labwc.

### 7.3 Keyboard repeat
GNOME: delay 500ms, interval 30 (→ repeats/s). labwc (in §6.4):
`<repeatDelay>500</repeatDelay><repeatRate>30</repeatRate>` (default is 600/25 — you *will* notice).

### 7.4 Layouts ua/us/ru — dropping ibus
GNOME stack: sources `[ua, us, ru]`, MRU `[us, ua, ru]`, `xkb-options
['grp:toggle']`, engine = ibus-engine-simple (~75 MB of ibus daemons).
labwc native xkb (no ibus, no panel):
```
# ~/.config/labwc/environment
XKB_DEFAULT_MODEL=pc105
XKB_DEFAULT_LAYOUT=ua,us,ru
XKB_DEFAULT_OPTIONS=grp:toggle
```
`grp:toggle` cycles all three with one key (Right-Alt by xkb default —
verify it matches your muscle memory; GNOME showed all sources in the
panel, so add a Waybar `custom/layout` polling
`gdbus`/labwc doesn't expose layout… simplest: test typing, and if the
toggle key differs, adjust options). labwc supports the Wayland
input-method-v2 protocol, so Zen/Ghostty IME composition should keep
working without ibus — test ua typing in both before removing ibus (§13).

## 8. Audio, network, Bluetooth, display services

### 8.1 Audio (already DE-independent — keep exactly as-is)
PipeWire 1.6.10 + WirePlumber + pipewire-pulse, started by your own
`~/.local/bin/start-audio` via `~/.config/autostart/audio.desktop`
(sleeps 3s, then pipewire → wireplumber → pipewire-pulse if not running).
Move that call into labwc `autostart` (§10.3) — do **not** “fix” it into a
system service as part of this migration; it works and runit user-services
don't exist here. Devices: Built-in Audio (ALC257) analog-stereo in+out
(default sink vol 1.46 ≈ your >100% habit), Scarlett Solo 3rd Gen and
HDMI outputs exist for docking. Waybar pulseaudio click → `pavucontrol`
(profiles/per-device/mic — replaces Quick Settings Audio Panel +
Renamer, whose maps were identity anyway). Media keys → `wpctl` (§3.3);
note `wpctl set-volume` needs the >100% allowance (`-l 1.5` flag or
WirePlumber config) to match GNOME's behaviour.

### 8.2 Network / Bluetooth / Tailscale (runit services — untouched by DE)
- NetworkManager + wpa_supplicant + dhcpcd runit services; wlp61s0 on
  (your home SSID at audit). Bar: Waybar `network` module
  (`nmcli` format) + optional `network-manager-applet` (Void pkg
  `network-manager-applet-1.36.0`, lib already installed) in tray for
  VPN/edit — GNOME's built-in indicator is gone, NM-applet is its SNI peer.
- Bluetooth: `bluetoothd` runit + `blueman-applet` (already your XDG
  autostart; moves to labwc autostart). Was soft-blocked (`rfkill`)
  at audit — Waybar bluetooth module will show that honestly.
  `blueman-manager` replaces GNOME Bluetooth panel binds.
- Tailscale: `tailscaled` runit service; laptop `100.118.103.25`,
  peers incl. mac-mini (exit node), synologyrs. Bar custom module (§4)
  clicking must **not** duplicate your fingerprint account-toggle
  (`fp-tailscale-toggle.py`, 5s cooldown, notify-send) — click = status
  menu (`up`/`down`/`switch`), finger = quick toggle. Known live issue:
  Tailscale health warns resolvconf signature mismatch / MagicDNS
  inactive — unrelated to DE, fix separately if you care.

### 8.3 Display(s)
Single connected output at audit: eDP-1 1920×1080 (DP-1/2, HDMI-A-1/2 all
disconnected); no `monitors.xml` (GNOME defaults). Labwc: leave
`autoEnableOutputs` at `yes` and do nothing for the undocked case; for
docked work add `kanshi` profiles (Void `kanshi-1.9.0`) — eDP-1 internal
only / HDMI+DP external — and bind `Super+p` (`XF86Display`) to a
`display-cycle` script that rotates kanshi profiles with `wlr-randr`
(Void `wlr-randr-0.5.0`) as fallback. Scaling: GNOME text-scaling 0.8 +
`scaling-factor 0` at 100% panel scale; on labwc start with scale 1 and
the same font sizes, then judge — fractional scale (e.g. 1.25) blurs
XWayland (Steam/TF2/Bryce-Wine) and is a separate, deliberate choice.
Your legacy X11 `.xinitrc` 175% Qt scaling (§12.3) does **not** carry over.

## 9. Power, lock, idle, battery — and hardware that must survive

### 9.1 Idle → dim → lock → suspend (`swayidle`, replaces gsd-power/session)
GNOME equivalents: idle-delay 300s, idle-dim to 30%, lock at idle,
suspend BAT 900s / AC 1500s. swayidle line for labwc autostart:
```sh
swayidle -w \
  timeout 150  'brightnessctl -s set 30%'            resume 'brightnessctl -r' \
  timeout 300  'swaylock -f' \
  timeout 900  'sh -c "[ \"$(cat /sys/class/power_supply/AC/online)\" = 0 ] && loginctl suspend"' \
  timeout 1500 'loginctl suspend' \
  before       'swaylock -f'
```
Caveats: `swaylock` needs your PAM password (Void: `pam_unix` via elogind
session — works from tty launch; fingerprint unlock does **not** come
free, see §9.6). AC-online check races with plug/unplug — acceptable.
Audio-inhibit: add `sway-audio-idle-inhibit` (Void pkg exists) if you
watch/listen >15min on battery and don't want suspend mid-stream.

### 9.2 Lid / power button (elogind, not the DE)
GNOME `power-button-action='nothing'` → set in `/etc/elogind/logind.conf`:
`HandlePowerKey=ignore`, and decide `HandleLidSwitch` (GNOME default was
suspend-via-gsd; elogind default is suspend too — verify, don't assume).
Screen-lock-on-suspend is swayidle `before` above. Hybrid-sleep keys:
`XF86Sleep` → `loginctl suspend` (§3.3).

### 9.3 Night light (`wlsunset`, replaces gsd-color)
Manual schedule 22:00→07:00 @2700K (day 6500K):
`wlsunset -t 2700 -T 6500 -S 07:00 -s 22:00 &` in autostart
(check flag spelling in `man wlsunset` after install — Void pkg
`wlsunset-0.4.0`; `gammastep-2.0.11` is the auto-location alternative).
Unlike GNOME it won't follow `automatic-timezone` — you pinned the
schedule manually in GNOME too, so parity is exact.

### 9.4 Battery thresholds (TLP owns them now)
Keep `/etc/tlp.conf` (75/80, governors/EPP already sane) and apply with
`sudo tlp start` + verify `sudo tlp-stat -b` **and** both sysfs files.
The Battery-Health GNOME extension setting (`charging-mode='ful'`,
ThinkPad device-type 20 after the swap) is deleted with the shell —
that is exactly why §0 warning #3 matters: fix the live 95/100-vs-75/80
discrepancy *before* removing the extension, or you'll silently charge
to full. Waybar battery tooltip (§4) is your ongoing witness.

### 9.5 Housekeeping — what silently stops
gsd-housekeeping auto-emptied trash/temp (5 days, your privacy settings),
localsearch/tracker indexed files for overview search, GOA synced
accounts, evolution-alarm rang reminders. Labwc parity = **none of it
runs**. Decide explicitly:
- Trash/temp: add a weekly `tmpwatch`-alike cronie/runct job or forget it.
- Calendar reminders (your monthly apartment-payment event lives in
  Evolution!): keep Evolution standalone (§12) or move the calendar to
  a file + `remind`/`khal` before removing evolution-data-server.
- File search: `fuzzel` + `nautilus` search box (tracker-free, slower) —
  acceptable, and it kills the localsearch-3 indexer (~24 MB + wakeups).

### 9.6 Fingerprint & TrackPoint special hardware (DE-independent, currently broken)
Reader: Synaptics Metallica MIS `06cb:009a`. Software: `python-validity`
(validitysensor) + your `fp-fingerkeys.py` as a **root runit service**
(`/etc/sv/fp-fingerkeys/`, `/var/service/fp-fingerkeys` → loop currently
failing on the stale path, §0). Bindings (`/etc/fp-fingerkeys.json`):
| Finger | Action | Under labwc |
|---|---|---|
| right-index | `playpause` (evdev KEY_PLAYPAUSE via UInput) | Works — playerctl apps (Zen) receive media keys from any seat |
| right-middle | `exec:…/fp-tailscale-toggle.py` (**stale path**, fix to `fp-trackpad-binds/`) | Works (notify-send → mako; socket world-writable) |
| right-thumb | `exec:ghostty` | Works **iff** the root daemon passes `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` from your session env (its SESSION_KEYS capture includes both — verify the env-capture at service start is your labwc session, not a stale GNOME one) |
Unbound actions available: `mute/volumeup/volumedown/next/prev/stop`,
`key:KEY_…`, `lock/unlock` (logind screen-lock convenience — **not** PAM;
anyone with that finger unlocks, keep a password), `none`.
Constraints: exactly one program may own the reader (fp-fingerkeys vs
fprintd vs `fp-trackpad` — you run the first; don't enable fprintd).
`lock` action + swaylock: logind lock → swaylock must be the locker
`loginctl lock-session` activates; test before binding a finger to it.
TrackPoint gamepad relay: `~/Projects/trackpoint-stick.py` (grabs
`/dev/input/event10`, UInput virtual pad/mouse) — DE-independent, manual
start only, re-verify event number + `input` group after migration (§7.2).

## 10. Session plumbing: login, environment, autostart, portals, GSConnect

### 10.1 Login path (Void-specific)
Phase 1 (recommended): **keep GDM** (`/etc/sv/gdm` already enabled) and
select “labwc” at the greeter next to GNOME — zero-risk rollback, and GDM
gives you a working elogind seat + env for free. Phase 3 (§13): replace
with `greetd`+`tuigreet` (Void pkgs `greetd-0.10.3`, `tuigreet-0.11.2`)
or a plain tty1 autologin → `exec dbus-run-session labwc`. Labwc needs a
seat: elogind (already running) suffices on Void; `seatd-0.9.3` is the
alternative only if you ever drop elogind. Launch labwc under
`dbus-run-session` from tty if GDM goes away — several autostart items
(portal, GSConnect service, fp env capture) assume a session bus.

### 10.2 Environment (`~/.config/labwc/environment`, parsed by labwc)
```
GTK_THEME=Graphite-Dark
QT_QPA_PLATFORMTHEME=gtk2
QT_QPA_PLATFORM=wayland
MOZ_ENABLE_WAYLAND=1
ELECTRON_OZONE_PLATFORM_HINT=auto
XDG_CURRENT_DESKTOP=labwc
XCURSOR_THEME=GoogleDot-White
XCURSOR_SIZE=26
XKB_DEFAULT_MODEL=pc105
XKB_DEFAULT_LAYOUT=ua,us,ru
XKB_DEFAULT_OPTIONS=grp:toggle
NSS_USE_P11KIT=1          # so gnome-keyring/p11-kit keeps working if kept
```
Do **not** set `QT_SCALE_FACTOR=1.75` (that's your X11 `.xinitrc`).
`XDG_CURRENT_DESKTOP=labwc` changes portal defaults — set portals explicitly (§10.4).

### 10.3 Autostart (`~/.config/labwc/autostart` — labwc does NOT read XDG autostart)
Your current XDG autostart entries, dispositioned:
```sh
swaybg -i ~/.config/background -m fill &
waybar &
mako &
swayidle -w … &            # §9.1 line
~/.local/bin/start-audio & # §8.1 (was XDG audio.desktop)
blueman-applet &           # was /etc/xdg/autostart/blueman.desktop
/usr/bin/gsr-ui launch-hide-announce &   # was ~/.config/autostart/gpu-screen-recorder.desktop
wl-paste --type text --watch cliphist store &
wlsunset -t 2700 -T 6500 -S 07:00 -s 22:00 &
dex -a -s ~/.config/autostart &   # OPTIONAL: runs leftover XDG entries (steam/remmina*)
```
Notes: `remmina -i` autostart entry is `Hidden=true` (disabled in GNOME
already — don't dex-run it blindly); `steam.desktop` autostart is the
single biggest idle battery/RAM item you own — the migration is the
moment to make Steam manual-launch (see §1). `dex` (Void `dex-0.10.1`)
only if you want the XDG dir honoured wholesale.

### 10.4 Portals (`xdg-desktop-portal` config — Void: `/usr/share/xdg-desktop-portal/labwc-portals.conf` or user override)
GNOME today: `default=gnome;gtk;`, `Secret=gnome-keyring`.
Labwc target:
```ini
[preferred]
default=wlr;gtk;
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
org.freedesktop.impl.portal.FileChooser=gtk
org.freedesktop.impl.portal.Secret=gnome-keyring
```
Installed already: `xdg-desktop-portal-1.22.1`, `…-gtk-1.15.3`.
Install: `xdg-desktop-portal-wlr-0.8.5` (screencast for GSR/Zen sharing).
Keep `gnome-keyring` the package even in phase 3 if any app uses Secret
portal (Steam uses `--password-store=basic`, Zen its own store — you may
drop it in phase 3 test). Flatpak note: `apply-flatpak` OpenBar theming
is gone; flatpak GTK apps follow `GTK_THEME` above.

### 10.5 GSConnect without GNOME Shell (test in phase 1)
Option A (try first): keep `~/.local/share/gnome-shell/extensions/gsconnect@…/`
intact, let D-Bus activation run `service/daemon.js` (shebang `gjs -m`,
needs `gjs`+`gtk3` — both stay if any GNOME app stays). Preferences:
appears as desktop app; pairing cert lives in dconf keys — **export with
`dconf dump` before deleting anything** (§13 phase 0, includes cert;
store the dump privately, not in this repo file).
Option B (fallback): Void `kdeconnect-26.08.3` standalone — Qt/KF6 weight
(~100+ MB with deps), re-pair Pixel 8 Pro, its own indicator (Waybar tray
SNI). Only if A fails its checklist in §14.

## 11. Known gaps & workarounds (read before the migration, not after)

### 11.1 Any-window PiP thumbnails (WTMB `Super+t`, CHC bottom-right)
GNOME lets you mint a live thumbnail of *any* window and pin it on top.
Labwc has no window-mirror protocol. Workarounds, in order:
1. Browser PiP (Zen/Firefox Picture-in-Picture window) + window rule
   `ToggleAlwaysOnTop` (§6.5) — covers the actual video use-case;
   `PiP-on-top` extension's job, done natively.
2. `Super+t` bound to: snap focused window to corner region + toggle
   always-on-top (fake-PiP for Ghostty/Nautilus/etc.) — usable, not identical.
3. Drop it. WTMB's other shortcuts were unbound; only BR-corner + `Super+t` used it.

### 11.2 Touchpad gestures (Touchpad Gesture Customization)
Upstream labwc (inc. Void 0.20.3): **no gesture config in rc.xml**
(issue #1156 open, gesture PRs are drafts). libinput gesture events go to
clients via `pointer-gestures-v1`; labwc forwards them, it doesn't act.
Options:
- (a) Accept key-only workflow (§3) — your 4-finger swipe *is* in
  `W-Page_Up/Down`+`C-A-Left/Right` already.
- (b) Small event-driven daemon: parse `libinput debug-events`
  (needs `input` group) for `GESTURE_SWIPE` 4-finger ↔ workspace,
  3-finger ↔ per-app back/forward keys, inject with `wtype` (Void
  `wtype-0.5`, already installed). ~zero idle cost (blocks on read),
  but it's a script you own — put it in labwc autostart only if (a) fails.
- Touchegg does **not** work here (X11-oriented, GNOME/KDE action targets).

### 11.3 Hot corners (CHC-E: TL overview, BL+Ctrl send-to-next-ws, BR thumbnail)
No wlroots hot-corner protocol for labwc to consume. Equivalents are bound
in §3/§6 (fuzzel, `SendToDesktop`, PiP rule). A pointer-position watcher
(`libinput debug-events` + `wtype`/direct labwc actions via key injection)
can re-create corners, at the cost of a goroutine on every pointer event —
against the battery goal. Recommendation: **skip corners**, keep the keys.
Revisit only if muscle memory genuinely breaks after 2 weeks.

### 11.4 Legacy tray icons (AppIndicator extension)
Waybar tray = StatusNotifierItem only. Steam's XWayland tray icon,
Remmina applet (already Hidden/disabled), and any XEmbed-only applet may
not appear. Steam window itself works; you lose its tray menu. Test in
phase 1; if Steam-in-tray matters, options are a SNI bridge app or
accepting app-window-only access (auto-move rule puts Steam on ws2).

### 11.5 Window screenshot (`Alt+Print`)
`grim` captures outputs/regions, not “the focused window”. Needs geometry:
labwc exposes window geometry only internally. Practical paths:
`wlrctl`-style helper if/when packaged, slurp-region fallback (bind
`A-Print` to the area picker initially), or XWayland `gnome-screenshot -w`
(X11 only — works for Steam/TF2 windows, fails for native Wayland).
Mark as phase-1 test item; do not block migration on it.

### 11.6 Touchpad toggle key (`XF86TouchpadToggle`)
GNOME/mutter toggles the libinput device; labwc has no such action and
wlroots has no standard device-toggle IPC (no swaymsg). Fallbacks:
script flipping `<sendEventsMode>` in rc.xml + `labwc --reconfigure`
(works, ~200ms, ugly), or libinput quirk via udev (kernel-level, reboot-y).
Test whether the Fn key does anything at all under labwc first.

### 11.7 Overview extras with no replacement
GNOME search providers (contacts/files/settings search), visual workspace
picker with window drag-between-workspaces, app-grid folders UI,
notification-centre calendar, lock-screen notifications of the GNOME kind,
per-app “new window” dash actions. Mitigations: fuzzel + `nautilus`
search, labwc-menu groups (§12), `SendToDesktop` keys, swaylock simply
has no notification surface (mako history is one key away after unlock).

## 12. Applications: keep / drop, and the honest disk math

### 12.1 Keep (standalone GTK/KDE apps work fine under labwc)
**Must-work**: Zen (browser, favourite #1), Ghostty (`Ctrl+Shift+A`),
Nautilus (`Super+e`; bookmarks incl. Nextcloud DAV + TF2 custom dir),
Steam + TF2 + Moonlight + PCSX2 + your `~/Projects` games (XWayland/Wine),
Remmina, GSR-UI, pavucontrol, blueman, btop, mpv, helix.
**Keep in phase 1, decide in phase 3**: `gnome-control-center`
(`Super+i` — standalone works, settings-daemon not required for most
panels), `gnome-calendar`/`gnome-clocks`/`gnome-weather` (Kryvyi Rih
widgets), `gnome-calculator`, `gnome-text-editor`, `gnome-tweaks`
(gtk settings editing — still useful), **Evolution** (calendar alarms —
monthly apartment reminder; mail if you use it), `gnome-keyring`
(Secret portal, §10.4), `evince`/`loupe`/`file-roller` (Utilities folder).

### 12.2 Drop candidates (unused GNOME suite weight)
Epiphany (Zen is your browser; duckduckgo search config dies with it),
GNOME Maps/Photos/Music/Totem/Boxes/Characters/Contacts/Dictionary/
Font-Viewer/Help (`gnome-user-docs`, `yelp`, `tecla`), Polari (IRC —
your accounts live in dconf; decide first), Gnote/Bijiben (Notes ext
was empty anyway), Endeavour task-manager (you have btop), `gnome-contacts`
(unless GSConnect contacts sync matters), `localsearch`/`tracker-miners`
(indexer — drop first, §9.5), `gnome-online-accounts` + `goa-daemon`
(dies with Evolution/Polari in phase 3), `gnome-remote-desktop`.
Todo favourite (`Super+Ctrl+3`): verify the desktop file exists before
binding anything to it in phase 1.

App-folder parity (your GNOME grid): **Games** (steam/TF2/moonlight/
PCSX2/atlyss/lugaru*/mewgenics/mina/luxor/re.po/yakuza3/selkie…),
**Office** (LibreOffice suite, Notes, Bryce 4.0-wine), **System**
(gnome settings/tweaks/extensions/disks/baobab/system-monitor/gallery,
ghostty, bryce4, obconf), **Utilities** (40+ incl. blueman, btop, helix,
mpv, screenshot tools, xterm). Rebuild as `menu.xml` sections on top of
`labwc-menu-generator` output — one static file, zero resident cost.

### 12.3 The X11 legacy you already own: Bryce 4 / Wine / Openbox
`~/.xinitrc` launches `openbox-session` (X11) with Xft 168dpi +
`QT_SCALE_FACTOR=1.75`, and `obconf` sits in your System folder;
`~/Projects/BryceDock/openbox/` holds its rc/menu. **Leave all of it
alone**: labwc's XWayland runs those same Wine/X11 apps (Bryce 4,
TF2, Steam) inside the Wayland session; the X11 Openbox session remains
your fallback exactly as today. `obconf` (X11) will not edit labwc —
labwc config is hand-edited XML (`labwc --reconfigure` to apply);
`obconf-qt` (Void) is close-but-not-labwc, don't bother.

### 12.4 ROM/RAM expectations (no marketing numbers)
- **RAM**: remove gnome-shell (~300MB) + gsd-* (~250MB summed) +
  evolution/goa/localsearch/ibus (~200MB summed RSS) ≈ **~700MB summed
  RSS** returned; labwc+waybar+mako+swayidle+swaybg+cliphist ≈ 80–120MB.
  Net ≈ **−600MB RSS-class saving** (shared-page caveat, §1). On a
  machine where Zen+Steam eat 8GB+, that's headroom, not transformation.
- **Disk**: gnome-*named packages ≈ 215MB direct; the deletable closures
  (mutter, gdm, evolution-data-server, localsearch, GOA, unused apps +
  their exclusive deps like webkit/geoclue/cheese) are roughly
  **1–3GB** — real money on a 1GB-free disk, but your **82GB Steam
  library is the actual space problem** (§0.1). GTK/glib/gstreamer stay
  as long as Nautilus/Ghostty-adjacent apps stay.
- **Battery**: DE-idle win is small next to: Steam autostart (~1GB +
  webhelper wakeups), gsr-ui idle, tracker indexing, evolution polling,
  compositor animations. Labwc + killing those = the win. TLP settings
  already do the heavy lifting; keep them untouched.

## 13. Migration phases (each phase independently revertible)

**Phase 0 — backup & fix blockers (no DE change)**
```sh
dconf dump / > ~/labwc-backup-dconf-2026-12-16.txt   # SECRETS INSIDE (GSConnect cert, IRC) — keep private, chmod 600
cp -a ~/.config/gtk-3.0 ~/.config/gtk-4.0 ~/.icons ~/labwc-backup-dconf-2026-12-16.txt /path/to/offline-backup/
# fix §0.2: point /etc/sv/fp-fingerkeys/run + /etc/fp-fingerkeys.json at fp-trackpad-binds/ paths; sv restart fp-fingerkeys
# fix §0.3: sudo tlp start; sudo tlp-stat -b   (thresholds must read 75/80 in BOTH sysfs and upower)
# free disk: move/delete Steam titles until ≥5GB free  (§0.1)
```
**Phase 1 — labwc alongside GNOME (GDM greeter gains “labwc”)**
```sh
sudo xbps-install -S labwc labwc-menu-generator waybar mako swayidle swaylock \
  swaybg wlr-randr kanshi fuzzel cliphist wl-clipboard xdg-desktop-portal-wlr \
  grim slurp wf-recorder brightnessctl playerctl wlsunset network-manager-applet
# write ~/.config/labwc/{rc.xml,menu.xml,autostart,environment} from §4–§10 skeletons
# run the §14 checklist in a labwc greeter session; GNOME untouched
```
**Phase 2 — daily-drive labwc, GNOME as fallback.** Move autostarts per
§10.3 (Steam manual-launch is the battery move). Decide: Evolution keep
vs calendar-export (§9.5), GSConnect A-vs-B (§10.5), gesture daemon (§11.2).

**Phase 3 — remove GNOME (only after ≥1 week clean)**
```sh
sudo xbps-remove -R gnome gnome-core gnome-shell gnome-settings-daemon \
  gnome-session gnome-control-center gnome-initial-setup mutter gdm \
  gnome-shell-extensions localsearch evolution-data-server \
  gnome-online-accounts gnome-remote-desktop   # review the dep list xbps proposes!
sudo xbps-remove -o   # orphans
# then: greetd/tuigreet or tty autologin (§10.1); re-verify fp-fingerkeys + TLP thresholds
```
Rollback at any phase: pick GNOME at GDM (phases 0–2), or reinstall the
meta-packages above (`xbps-install gnome`) — your dconf backup restores
settings; the extension *dirs* in `~/.local/share/gnome-shell/extensions/`
survive package removal untouched.

## 14. Phase-1 test checklist (labwc session, tick in blood)

- [ ] `Super` alone / `W-a` / `A-F2` → fuzzel; type-ahead finds Zen, Ghostty, Nautilus
- [ ] `A-Tab` cycles current-WS only; switcher shows icons+titles; `A-grave` same-app only
- [ ] Workspaces: `W-Page_Down` ×3 wraps; `W-S-Page_Down` moves window, stays put (`follow=no`)
- [ ] Titlebar: close-left, icon+menu-right; dbl-click maximize; middle-click minimize; right-click menu
- [ ] `W-Left/Right` tile halves; drag-to-edge snaps; `A-Return` fullscreen hides Waybar
- [ ] Auto-move: launch Zen→ws1, Steam→ws2, Moonlight→ws3 (verify identifiers, §6.5)
- [ ] Fn keys: volume ±6% and >100%, mute, mic-mute, brightness, kbd-backlight, play/pause in Zen
- [ ] Layouts: toggle key cycles ua→us→ru; type ua in Zen address bar + Ghostty
- [ ] Touchpad: tap-to-click?, two-finger scroll (natural), tap-and-drag; TrackPoint middle-scroll
- [ ] TrackPoint stick script NOT running (expected) — manual test only if needed (§9.6)
- [ ] Idle: swayidle dims ~150s, locks 300s (`swaylock`, password works), suspend paths (BAT 900s wrapper)
- [ ] Lid close suspends; resume → swaylock; `HandlePowerKey=ignore` (button does nothing)
- [ ] Night light: colours shift 22:00, back 07:00 (or force-start wlsunset manually to test)
- [ ] Screenshots: Print / Shift+Print / Alt+Print (§11.5) → files + clipboard + notify
- [ ] Clipboard: copy in Zen → `W-S-v` menu → paste in Ghostty; XWayland copy (Steam chat) too
- [ ] Tray: blueman icon present, bluetooth toggle works; Steam tray icon? (§11.4 — record result)
- [ ] Audio: pavucontrol from Waybar click; Scarlett profile switch; HDMI out when docked
- [ ] Network: nm-applet/Waybar shows SSID; wifi toggle key; Tailscale module + finger-toggle agree
- [ ] GSConnect A: phone→laptop share file, clipboard sync, battery-at-80 notification, SMS list (§10.5)
- [ ] Fingerprint: right-index play/pause in Zen; right-thumb opens Ghostty; right-middle toggles Tailscale account + mako notify
- [ ] GSR: `gsr-ui` records a clip (portal-wlr screencast prompt), replay hotkey inside GSR
- [ ] Steam/TF2 fullscreen on ws2; Moonlight stream on ws3; Bryce4-Wine window via XWayland
- [ ] External monitor (when docked): kanshi profile, `Super+p` cycle, window→output keys
- [ ] Battery: Waybar tooltip thresholds match `tlp-stat -b` **and** sysfs (75/80) — §0.3 closed?
- [ ] Idle 10-min battery drain measured per §1 protocol (compare with GNOME idle boot later)

## 15. Open questions / verify-on-install (don't guess these)

1. Waybar workspace module for labwc-0.20.3/Waybar-0.16 (§4) — test first hour.
2. Exact `app_id`/`WM_CLASS` strings for Zen/Steam/TF2/Moonlight (§6.5 wildcards are provisional).
3. `ToggleAlwaysOnTop` inside a window rule fires once at map in 0.20.3 (§11.1) — else use a `ForEach`/script.
4. `grp:toggle` key identity vs your GNOME muscle memory (§7.4); Waybar layout indicator may need a custom poller (labwc exposes none — `xkbdb`… skip indicator if painful).
5. wpctl >100% allowance mechanism on Void's WirePlumber (§8.1).
6. GSConnect daemon.js under GJS-without-shell (§10.5A) — incl. whether `gnome-shell` dbus names it probes exist lazily.
7. Elan touchpad tap/DWT true state (gsettings vs libinput disagree, §7.2).
8. `wlsunset` flag spelling + `waybar-clock` calendar Monday option (man pages win).
9. Does `org.gnome.Todo.desktop` still exist for favourite #3? (§12.2)
10. swaylock PAM stack on Void + logind `lock-session` integration (§9.1/§9.6).

---

*Sources: live audit of this machine 2026-12-16 (`dconf dump`, `gsettings
list-recursively`, `gnome-extensions list/show`, `libinput list-devices`,
`xbps-query -Rs/-l`, runit `/etc/sv`+`/var/service`, `/etc/tlp.conf`,
upower/sysfs, `ps` RSS) and labwc upstream docs
(https://labwc.github.io/labwc-config.5.html, labwc-actions.5.html —
note: docs track master, Void ships 0.20.3; re-check man pages locally
after install). Package versions cited are Void repo versions at audit.*

---

## 16. Implementation status (2026-12-16, phase 1 in progress)

Done:
- [x] Disk audit: root was 100% (1G free) → user freed space → **3.1G free** at install time.
- [x] `dconf` backup: `~/labwc-backup-dconf-2026-12-16.txt` (600 perms, contains secrets).
- [x] Moonlight de-flatpak'd: native `moonlight-qt-6.2.0` installed (flatpak 6.1.0 retired), after adding the two packages its template forgot: `qt6-wayland` + `qt6-plugin-tls-openssl`. Note: Void pkgname is capitalised — **`Waybar`**, not `waybar`. Same for the install list in §13: capitalise where the repo does.
- [x] fp-fingerkeys service path fixed (user ran the §13 sed commands); python child running from `fp-trackpad-binds/` — verify the three finger bindings under labwc (env capture must be the labwc session).
- [x] Packages installed: labwc 0.20.3, labwc-menu-generator, **Waybar 0.16.0**, mako, swayidle/lock/bg, wlr-randr, kanshi, fuzzel, cliphist, grim/slurp, wf-recorder, brightnessctl, playerctl, wlsunset, xdg-desktop-portal-wlr, network-manager-applet. (wl-clipboard was already in.)
- [x] Openbox: **not installed on the host** (no binary, no xbps package) — nothing to remove. `~/.xinitrc` (which exec'd the missing `openbox-session`) renamed to `~/.xinitrc.openbox.bak`. BryceDock's in-container Openbox is unrelated and untouched.
- [x] Configs written & validated (XML well-formed, Waybar JSON parses, `sh -n` clean, tailscale module script exercised):
  - `~/.config/labwc/rc.xml` — §3/§6 binds, titlebar `close:icon,menu`, 3 named workspaces, libinput (touchpad/TrackPoint flat, onbutton BTN_MIDDLE=274), window rules (zen→1, steam/TF2→2, moonlight→3, PiP always-on-top)
  - `~/.config/labwc/menu.xml` — `labwc-menu-generator` output + Favorites submenu (Zen/Files/Terminal/Steam/Moonlight/Power/Lock/Exit)
  - `~/.config/labwc/environment` — Graphite-Dark, `QT_QPA_PLATFORM=wayland`, GoogleDot-White 26, XKB ua,us,ru + `grp:toggle`
  - `~/.config/labwc/autostart` — swaybg, waybar, mako, swayidle (150s dim/300s lock/900s BAT-suspend/1500s AC-suspend), start-audio, cliphist×2, wlsunset, blueman-applet, nm-applet, gsr-ui. **Steam deliberately not autostarted** (launch manually).
  - `~/.config/waybar/{config.json,style.css}` — `ext/workspaces` (labwc exposes ext-workspace-v1; verified in local man), mpris center, tray/pulseaudio/bluetooth/network/cpu/mem/temp/battery/clock(24h+sec, calendar)/power; Space-Bar/OpenBar styling
  - `~/.config/mako/config`, `~/.config/xdg-desktop-portal/labwc-portals.conf` (wlr;gtk + Secret=gnome-keyring)
  - `~/.local/bin/{screenshot,power-menu,display-cycle,waybar-tailscale}`
- [x] GDM session exists: `/usr/share/wayland-sessions/labwc.desktop` → phase-1 test = log out of GNOME, pick **labwc** at the greeter. GNOME untouched = instant rollback.

Not yet verified (first labwc login):
- Waybar `ext/workspaces` rendering + scroll-cycling; mpris/tray icon coverage (Steam legacy tray, §11.4)
- Window-rule identifiers (`*zen*` etc. are wildcards pending first-boot confirmation)
- `Super_L` onRelease → fuzzel doesn't interfere with `W-…` combos
- Touchpad tap/DWT true state (§7.2 discrepancy), layout toggle key, ua typing in Zen/Ghostty without ibus
- GSConnect via D-Bus activation (`service/daemon.js` still in the extension dir; test phone→laptop share/clipboard before considering `kdeconnect` pkg, §10.5)
- Fingerprint bindings under labwc env (§9.6), TLP thresholds live values (§0.3/`tlp-stat -b`)
- Window screenshot geometry (§11.5 — currently slurp fallback), `XF86TouchpadToggle` (§11.6)

Post-test fixes (first labwc login, 2026-12-16 ~23:19):
- **Workspaces missing**: Waybar loaded Void's shipped `/etc/xdg/waybar/config.jsonc` (sway-oriented example) instead of `~/.config/waybar/config.json` — its filename-first search lets the system `.jsonc` shadow the user `.json`. Fix: config copied to `~/.config/waybar/config.jsonc` **and** autostart now launches `waybar -c … -s …` explicitly. Also added `"all-outputs": true, "ignore-hidden": false` to `ext/workspaces`.
- **Tofu glyphs**: no emoji/symbols font installed. Waybar formats rewritten to plain text (Vol %, BT, WiFi, Temp, Power…); reinstall `noto-fonts-emoji` later only if icons are wanted back.
- **Mouse buttons/border-drag dead**: rc.xml lacked `<mouse><default/>`, which provides Close/Iconify/Maximize button actions and border Move/Resize defaults. Added; applied live via `labwc --reconfigure`.
- **swayidle dead on arrival**: used pre-1.9 `before` syntax. swayidle 1.9 wants `before-sleep` + `lock` events *after* the timeouts. Autostart fixed and instance launched in-session.
- **Gestures**: `~/.config/libinput-gestures.conf` written (3- *and* 4-finger horizontal → workspace via `wtype -M mod4 -k Page_Up/Page_Down`; 3-finger vertical → Alt+Left/Right back/forward, since both can't sensibly share the 3-finger horizontal axis with the original GNOME mapping). autostart runs `libinput-gestures-setup start` conditionally. **Pending user sudo: `xbps-install libinput-gestures`** (user already in `input` group).
- **Resources measured in-session (PSS via smaps_rollup)**: core DE (labwc+waybar+mako+swaybg+wlsunset+2×wl-paste) = **83.8 MB PSS / 220.6 MB summed RSS** (labwc 49.2 PSS, waybar 28.6, mako 4.2, swaybg 1.1). Session extras (blueman 36.7, nm-applet 15.5, wireplumber 14.4, gsr-ui 14.2, pipewire×2 21.0 PSS) = 101.8 MB PSS. Compare GNOME audit: gnome-shell alone ~300 MB RSS, DE stack ~850 MB summed RSS. System RAM used 4.0 GiB during test (Zen open ~670 MB RES + agent) vs 14 GiB in the loaded GNOME audit.

---

## 17. Funky Panda 2021 style + resource roadmap (2026-12-16)

Style source of truth: pywal palette generated from `~/Pictures/fp21.png`
(bg `#101010`, fg `#dedede`, reds `#A74F5A`/`#CD7A86`, pinks `#D998A2`, greys
`#919090`/`#9b9b9b`) fused with the GNOME OpenBar deep red `#7d2528` for
borders. Black + white + red, panda branding minimal:
- **pywal templates** in `~/.config/wal/templates/{labwc-themerc,fuzzel.ini,mako.conf}`
  (fuzzel uses pywal's `{colorN.strip}` for #-less hex). Rendered by
  `wal -i <img> -n -t` into `~/.cache/wal/`. Live configs are **symlinks**
  to the rendered files: fuzzel.ini, mako config, and the theme file
  `~/.local/share/themes/FunkyPanda/labwc/themerc`. Waybar's style.css
  originally `@import`ed wal's `colors-waybar.css` (now inlined; see
arch-clean-install.md §4). Re-running wal on a new wallpaper
  re-skins labwc/fuzzel/mako/waybar in one go.
- Labwc theme `FunkyPanda` (rc.xml `<theme><name>`): active border
  `#7d2528` 3px (was the white builtin), inactive `#2e2e2e`, titlebars
  black/white text, red menu/selection/O SD accents, close-button tinted red.
- Fuzzel: near-black translucent bg, red selection/border, 🐼 prompt.
- Waybar: 🐼 branding module (far left), 🦊 for Zen/Firefox in mpris,
  🎧 headphones for volume/default player, 🔋 battery, 📶/🔌 network,
  🌡 temperature; CPU/MEM/BT/Power stay plain text (minimal panda style).
  `EmojiOne Color` is already installed (fc-match verified 🦊🐼🔋📶) —
  no extra font package needed. Fox/orange variant prepared (inactive):
  `~/.config/waybar/style-fox.css` overrides the reds with oranges;
  activate by pointing waybar `-s` at it in autostart.

Gestures daemon corrected: libinput-gestures 2.80 (Void pkg 2.81) has **no**
`start` subcommand — plain `libinput-gestures` is the daemon (autostart
updated, instance launched live; `-l` verifies: Elan Touchpad event7,
config parsed). wtype modifier for Super is `logo`, not `mod4` (config fixed).

Resource roadmap (user target: DE + necessary tools ≈ 300–500 MB):
- Now: core DE 83.8 MB PSS / 220.6 MB RSS-summed; +session extras 101.8 PSS /
  225.8 RSS → **186 MB PSS / 446 MB RSS total**, already inside the band (RSS view).
- Trim candidates, in order, after a stability week: drop `nm-applet`
  autostart (Waybar network module suffices; −37 RSS/−15.5 PSS), `gsr-ui`
  on-demand instead of autostart (−63/−14), drop `blueman-applet`
  (−63/−37; Waybar bluetooth module + blueman-manager on click remain).
  That lands ≈ **270–300 MB RSS / ~120 MB PSS** for DE+necessary tools
  (PipeWire/WirePlumber kept — they are the audio stack, not DE overhead).
  Measured 2026-12-17 (PSS): core DE 83.5 MB (labwc alone 45.5) + necessary
  tools 60.4 (pipewire×2/wireplumber/dbus) = **143.9 MB PSS**; autostart
  extras still running (blueman-applet 35.3, gsr-ui 15.1, nm-applet 14.5)
  bring the measured total to 208.8 MB PSS / 514.6 MB summed RSS. Dropping
  those three autostarts (all on-demand via fuzzel/binds) lands at the
  ~144 MB PSS figure above. Workspace OSD disabled (`popupTime 0`).

---

## 18. Wishlist round (2026-12-16 late) — implemented vs. deflected

Full details, created files, and the removal runbook live in the separate
file **`labwc-inventory-and-removal.md`** (same directory). Summary:

1. **Screenshot on Print with selection** — done: `Print` = area select
   `Print` opens the unified `screenshot-tool` overlay (frozen frame at
   open, last-area rectangle highlighted and draggable, Image/GIF toggle +
   Capture button inside, `Esc` cancels with exclusive keyboard grab;
   static captures crop the frozen frame, GIF recording starts live);
   direct binds remain as fallbacks. Window-pick mode investigated and
   deferred: wlroots exposes no window-geometry protocol (foreign-toplevel
   gives titles only; AT-SPI tested = no usable frames; xdotool covers
   XWayland only) — real support needs a wayshot-class ext-image-copy
   toplevel-capture client.
   Script auto-uses satty/swappy annotation editor if installed
   (`sudo xbps-install satty`); `Ctrl+Print` toggles GIF recording (`record-gif`).
   Region memory: `area` reuses the last slurp region
   (`~/.cache/screenshot/last-region`) and **shows it as an overlay**
   (`slurp -r` predefined box, red border + dimensions: click to capture,
   Esc to cancel — verified live, 960x540), `Shift+Print` = `area-fresh` (new
   selection, saved), `Alt+Shift+Print` = fresh selection + 2s delay —
   the closest grim/slurp equivalent to GNOME's persistent selection.
2. **Clipboard topbar + previews + pinning (cache only pinned)** — pins rescued:
   GNOME cache had 1 pinned text favorite (imported into cliphist) + 25 cached
   PNGs (exported to `~/clipboard-pins-export-20261216-234559/`). The GNOME
   extension itself can't run under labwc (it's shell JS). Closest yoink:
   **CopyQ** (Void `CopyQ-13.0.0_4`, tray icon for Waybar, image previews,
   itempinned plugin = pinned items survive history pruning) — not installed
   **Update:** CopyQ removed at user request; replaced by a faithful clone
   of the GNOME Clipboard Indicator (`labwc-clipboard-widget`): bare 📋 icon in
   the bar when empty, ~15-char snippet (or 🖼/🎬 glyph) after a copy, click
   or `Super+Shift+V` opens the panel — pinned on top, this-session copies
   below (RAM-only store, cleared at login), private-mode toggle stops
   recording; pins are the only disk-persisted items. Details in
   inventory file §6.
3. **Tailscale quick menu** — done: `tailscale-menu` (copy own/peer IPs,
   set/clear exit node, switch account, up/down), opened from the Waybar
   TS module click or bar Menu → Tailscale... (`Super+s` bind removed).
4. **Centered date+time / calendar / notifications** — done: clock moved to
   bar center (`%d %b %H:%M:%S`; left-click → notification history via
   makoctl+fuzzel, middle-click → `gnome-calendar` with real Evolution
   events; duplicate right-side clock removed; CPU/MEM/Temp moved to the
   left cluster after Tailscale), mako anchored top-center.
5. **Quick-settings volume/mic/per-app panel** — deflected to pavucontrol
   (already bound: Waybar 🎧 click, Menu → Audio settings): per-app
   sliders, mic device slider, >100% by scrolling the slider. Custom panel
   not built.
6. **Quick menu** — done (`quick-menu`); bar Menu button later removed at
   user request (battery % now at far right and its click opens it, BT
   module removed; `Super+s` bind removed): audio/mic mute, keyboard
   backlight cycle, Wi-Fi toggle + network picker, Bluetooth toggle, battery
   info incl. charging limits, GSConnect preferences, Tailscale submenu.
   Charging-limit *editing* stays TLP-in-terminal (needs root; numbers shown
   in the menu). Power/session actions also live **inside** quick-menu now
   (Suspend/Logout/Reboot/Shutdown — no Lock item); the pure power menu remains on
   `Ctrl+Alt+Delete` and `XF86PowerOff` (`power-menu`).



