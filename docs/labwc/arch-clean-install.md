# Clean install on Arch Linux (labwc) — checklist, packages, diagnostics

Target: fresh Arch install, labwc session, any username/home.
The repo was authored on Void Linux; this document is the Arch path.
`install.sh` is distro-neutral (symlinks only, no package manager calls);
everything distro-specific is below.

## 1. Required packages (Arch `extra` unless noted)

```sh
sudo pacman -Syu   # FIRST: a partial upgrade is the usual cause of
                   # "ffmpeg: libxyz.so.6: cannot open shared object"
sudo pacman -S labwc labwc-menu-generator waybar mako swayidle swaylock \
  swaybg wlr-randr fuzzel grim slurp wf-recorder ffmpeg wl-clipboard \
  brightnessctl playerctl wlsunset xdg-desktop-portal-wlr \
  xdg-desktop-portal-gtk pipewire wireplumber pipewire-pulse \
  python python-gobject gtk3 gtk-layer-shell gstreamer gst-plugin-pipewire \
  gst-plugins-base gst-plugins-good wlrctl wl-clip-persist 2>/dev/null || \
sudo pacman -S labwc labwc-menu-generator waybar mako swayidle swaylock \
  swaybg wlr-randr fuzzel grim slurp wf-recorder ffmpeg wl-clipboard \
  brightnessctl playerctl wlsunset xdg-desktop-portal-wlr \
  xdg-desktop-portal-gtk pipewire wireplumber pipewire-pulse \
  python python-gobject gtk3 gtk-layer-shell gstreamer gst-plugin-pipewire \
  gst-plugins-base gst-plugins-good wlrctl
```

Verify the names on your system before installing (repos change):
`pacman -Ss <name>`. Notes on names that do **not** map 1:1 from Void:

| Void name (README) | Arch | Notes |
|---|---|---|
| `Waybar` | `waybar` | case only |
| `network-manager-applet` | `network-manager-applet` | in `extra`, same name |
| `libinput-gestures` | **AUR** `libinput-gestures` (or `-git`) | not in official repos; see §7 |
| `moonlight-qt` | `moonlight-qt` | in `extra` |
| `qt6-wayland`, `qt6-plugin-tls-openssl` | `qt6-wayland`, `qt6-tools`/`qt6-base` | TLS plugin ships with Qt base on Arch |
| `satty` | **AUR** `satty` | optional screenshot annotator; falls back to plain save |
| `xtools` | — (Void-only) | not needed on Arch; nothing in the scripts calls it |
| `pywal` | **AUR** `python-pywal` | optional; without it, fallback configs are used (§4) |
| `kanshi` | `kanshi` | optional, unused by autostart on the author's setup |
| `wlopm` (used in autostart swayidle) | **AUR** `wlopm` | optional; screen-off step only |

Python deps for the GTK scripts (`pip-window`, `labwc-clipboard-widget`,
`mouse45`, `launcher` helpers): `python-gobject`, `gtk3`,
`gtk-layer-shell`, `gstreamer`, `gst-plugin-pipewire` (provides
`pipewiresrc`), `python-evdev` (for `mouse45`). `quick-menu` is
**not** a GTK script any more: it only needs `python-cairo`
(and libwayland-client via ctypes, which ships with any Wayland
setup). `wtype` (`extra`) is
needed by the libinput-gestures workspace bindings.

## 2. Optional / personal (not required, not in autostart path)

`steam` (`extra`, needs `multilib` repo enabled), `blueman`
(bluetooth applet), `network-manager-applet`, `tailscale` (`extra`),
`gpu-screen-recorder` (AUR `gpu-screen-recorder`/`-git`; `gsr-ui` in
autostart is guarded by `command -v`), GNOME apps referenced by the
default menu (e.g. `nautilus`, `gnome-calculator`, `zen` is AUR
`zen-browser-bin`). Missing optionals are skipped silently at login
(`command -v` guards in autostart) — `install.sh` prints a missing-core
list at deploy time. The battery-limit helper
(`install-battery-limit-helper.sh`) is ThinkPad/Void-specific
(tpacpi-battery via runit); skip it on Arch laptops unless you adapt it.

## 3. Deploy

```sh
git clone https://github.com/glesas/dotfiles ~/.dotfiles
~/.dotfiles/install.sh        # symlinks configs, creates XDG dirs, dep check,
                              # regenerates pywal themes if wal exists
usermod -aG input,video,audio "$USER"   # gestures (uinput) + devices; re-login
```

`install.sh` creates: `~/.cache/labwc-clipboard-widget/images`,
`~/.local/share/labwc-clipboard-widget/images`, `~/.cache/pip-window/`,
`~/Pictures/Screenshots`. No file in the repo hard-codes a username:
`rc.xml`/Waybar/menu use bare command names (resolved via the
`$HOME/.local/bin` entry that `environment` puts on `PATH`; labwc
expands `$HOME`/`~` in its `environment` file), shell-run configs
(libinput-gestures) ditto. Exception: portal-wlr's `chooser_cmd` is
NOT a session child (it is D-Bus/runit-activated with a minimal
`PATH` that lacks `~/.local/bin`, so a bare `pip-chooser` makes the
chooser fail and portal Start return `Invalid session`). Its config
therefore uses `chooser_cmd=$HOME/.local/bin/pip-chooser`; portal-wlr
runs that string through `/bin/sh -c`, which expands `$HOME` (no
hard-coded username). Check your copy:

```sh
grep -rn '/home/' ~/.config/labwc ~/.config/waybar ~/.config/libinput-gestures.conf ~/.local/bin
# expect: no matches with another user's name
```

Existing real files are backed up to `<path>.bak-<timestamp>` before
linking — an existing `menu.xml` etc. is never silently destroyed.

## 4. Waybar, Mako, pywal (fallback-first)

- **Waybar autostart**: `~/.config/labwc/autostart` launches
  `waybar -c ~/.config/waybar/config.jsonc -s ~/.config/waybar/style.css`
  (explicit paths; on Void this also defeats `/etc/xdg/waybar/` shadowing).
  If no bar appears, run that command in a terminal — errors print there.
  (`pgrep -a waybar` to confirm.)
- **Colors**: `style.css` carries the palette **inline** (`@define-color`
  with the real wal values) and deliberately has **no `@import`**:
  a failed import makes GTK/Waybar drop the whole stylesheet (black,
  compressed bar — verified the hard way). `install.sh` still links
  `.config/waybar/colors-waybar.css` (fallback palette / wal-generated
  after a `wal` run from the committed template) for users who want to
  re-add `@import url("colors-waybar.css");` as line 1 themselves —
  only with the companion link in place.
- **Mako**: `.config/mako/config` is a committed fallback with readable
  dark colors and `default-timeout=5000` (mako's `0` = never expires).
  After a `wal` run, `install.sh` repoints it at
  `~/.cache/wal/mako.conf`. Reload after edits: `makoctl reload`.
  Test: `notify-send test hi` (≈5 s, then gone).

## 5. Clipboard widget diagnostics

`labwc-clipboard-widget` is an **on-demand panel**, not a daemon — `pgrep
labwc-clipboard-widget` legitimately shows nothing most of the time. The
always-running part is the recorder trio in autostart:

```sh
pgrep -af labwc-clipboard-add        # expect 3 wl-paste --watch processes
ls -l ~/.cache/labwc-clipboard-widget/   # session.jsonl should grow as you copy
tail ~/.cache/labwc-clipboard-widget/add-error.log   # recorder errors, if any
```

Stores: session history `~/.cache/labwc-clipboard-widget/` (5 MB),
pins `~/.local/share/labwc-clipboard-widget/` (50 MB) — both created by
`install.sh`/autostart and lazily by the scripts themselves.

## 6. PiP window & the webcam incident

`pip-window` captures via the ScreenCast portal with **WINDOW sources
only** (`SelectSources types=2`), streamed `pipewiresrc -> appsink`.
It never requests the Camera portal. Two known failure modes made the
webcam light up on Arch:

1. `pipewiresrc path=<id>` is deprecated; when the id lookup fails
   (node-id vs serial differences across PipeWire/GStreamer versions),
   the element could attach to the **default** video source — your
   webcam — holding `/dev/video*` via the PipeWire daemon.
2. A stale/wrong portal backend (e.g. no `wlr` ScreenCast backend
   configured) handing back an unexpected node.

Fixes now in `pip-window`:

- **Before every pipeline build/rebuild** the target node is verified
  with `pw-cli info`: it must still exist, must not be a camera
  (`media.role=Camera` or `v4l2_input*`), and must have the same
  identity as the portal response (`node.name=xdg-desktop-portal-wlr`
  plus that stream's unique `media.name=xdpw-stream-*` — the portal
  node is itself a `Video/Source`, so class alone is NOT a camera
  test). A stale id (e.g. after the captured browser window closes
  and its node disappears) is **never** passed to `pipewiresrc`;
  instead a fresh portal session is opened for the captured title.
  This was the actual "PiP turns into the camera" bug: a watchdog or
  bus-error rebuild reused the dead node id, and `pipewiresrc
  path=<dead id>` silently connected to the default video source.
- **Post-start link guard**: after `PLAYING` the source runs under a
  unique PipeWire client name and `pw-link -l` checks that its peer
  is the expected portal node (not `v4l2_input*`). If the node died
  in the tiny race between verification and connect, the pipeline is
  aborted and the portal session reopened.
- `autoconnect=False` is deliberately NOT used: it does prevent the
  default-source fallback but also prevents legitimate negotiation
  (zero frames). `target-object=` alone does not stop the fallback
  either (verified with gst-launch against a bogus id).

Portal-wlr's `chooser_cmd` must be `$HOME/.local/bin/pip-chooser`,
not bare `pip-chooser` — D-Bus/runit activation gives portal-wlr a
minimal PATH without `~/.local/bin`; the shell expands `$HOME`.
Symptom of getting this wrong: chooser fails, Start returns
`GDBus.Error:...AccessDenied: Invalid session (9)`.

Diagnose/trace if it recurs:

```sh
pw-dump | grep -A3 -B3 Video/Source     # who offers a camera node
PIP_DEBUG=1 pip-toggle                  # logs node id, REFUSING/
                                        # link guard/portal restart to
                                        # ~/.cache/pip-window/pip-toggle.log
pw-link -l | grep -E 'pip-window|xdg-desktop|v4l2_input'
fuser -v /dev/video*                    # who holds the device right now
```

Expected behaviour: the LED stays off; `pw-top` shows python3 attached
to the portal's screencast node only.

## 7. Touchpad gestures

labwc has **no native touchpad-gesture support** — 4-finger swipes do
nothing out of the box, by design/limitation, not misconfiguration.
Gestures here come from the optional external daemon
`libinput-gestures` (AUR on Arch; needs user in `input` group) reading
`~/.config/libinput-gestures.conf`: 4-finger ←/→ = workspace switch
(via `wtype`), 3-finger = `mouse45` back/forward. Autostart launches
it only if installed. Without it, use keyboard/mouse workspace binds.

## 8. Labwc menu

`menu.xml` in the repo is a generic snapshot (no per-user paths;
personal game/Wine/AppImage entries were removed). It lists apps
whether or not they are installed. Regenerate for *your* system:

```sh
cp ~/.config/labwc/menu.xml ~/.config/labwc/menu.xml.bak-before-regen
labwc-menu-generator > ~/.config/labwc/menu.xml   # from installed .desktop files
```

`labwc-menu-generator` does not install apps and overwrites blindly —
hence the backup. Re-add personal entries (AppImages under `$HOME`,
Wine prefixes with `WINEPREFIX=$HOME/.wine`, …) to your local copy
only; keep them out of git.

## 9. record-gif & the ffmpeg-library failure

`record-gif` needs `wf-recorder`, `slurp`, `ffmpeg`,
`wl-copy`/`wl-paste`. GIFs are intentionally **temporary**
(`$TMPDIR/clip-<timestamp>.gif`, URI on clipboard); no archive copy is
made. On conversion failure the MP4 is **kept** (`$XDG_RUNTIME_DIR/record-gif.mp4`,
named in the notification) — earlier versions said "kept" but deleted it.

If ffmpeg fails with `lib*.so.*: cannot open shared object file` on
Arch, that is a partial upgrade, not a dotfiles bug:

```sh
ldd "$(command -v ffmpeg)" | grep 'not found'
sudo pacman -Syu && sudo pacman -S ffmpeg   # then re-try; see also
                                            # ~/.cache/../record-gif-ffmpeg.log
                                            # ($XDG_RUNTIME_DIR/record-gif-ffmpeg.log)
```

## 10. First-login checklist

- [ ] `pacman -Syu` done; §1 packages installed (AUR helpers for marked ones)
- [ ] `install.sh` run; no missing-core warning (or understood)
- [ ] labwc session selected at greeter → bar visible (`pgrep -a waybar`)
- [ ] `notify-send test hi` expires in ~5 s (`makoctl reload` after tweaks)
- [ ] copy something → `pgrep -af labwc-clipboard-add` shows watchers; history grows
- [ ] `PIP_DEBUG=1 pip-toggle` → thumbnail, camera LED stays off, check log
- [ ] Ctrl+Print GIF round-trip; on failure MP4 retained + log path shown
- [ ] gestures (optional): AUR `libinput-gestures` + `input` group + re-login
- [ ] menu regenerated/backed-up per §8 if desired
