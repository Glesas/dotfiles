# Dotfiles — labwc desktop (ThinkPad T480s, Void Linux), made by AI, absolutely vibe coded.
<img width="1920" height="1080" alt="image" src="https://github.com/user-attachments/assets/2ef208d5-75f3-4357-a6b1-980f5cde3701" />
<img width="579" height="820" alt="image" src="https://github.com/user-attachments/assets/0b8dcbdb-ac39-4295-a109-397fe3308270" />
<img width="579" height="820" alt="image" src="https://github.com/user-attachments/assets/38236098-203c-4bed-bf73-96600219ab89" />
<img width="903" height="796" alt="image" src="https://github.com/user-attachments/assets/57e1e0ef-f962-43e6-bc92-33b58f10da68" />

This repo is the source of truth for the labwc environment that replaced
GNOME: compositor/bar configs, theme templates, and every custom
script/widget ("extensions") built for it. On the live machine the real
files live here and the usual paths (`~/.config/...`, `~/.local/bin/...`)
are **symlinks into this repo**, so editing a live config edits the repo.

## Layout (mirrors $HOME)

```
.config/labwc/          rc.xml, menu.xml, environment, autostart
.config/waybar/         config.json/.jsonc (+ overlay variant), style.css, style-fox.css
.config/wal/templates/  pywal templates (labwc theme, fuzzel, mako,
                        waybar colours, swaylock)
.config/mako/config     fallback config (install.sh repoints the HOME
                        link at ~/.cache/wal/mako.conf after `wal`)
.config/fuzzel/fuzzel.ini / .local/share/themes/FunkyPanda/labwc/themerc
                        likewise: committed fallbacks, wal-generated after
.config/waybar/colors-waybar.css  wal palette @imported by style.css
                        (fallback until wal repoints the symlink)
.config/background      wallpaper image used by swaybg
.config/libinput-gestures.conf
.config/xdg-desktop-portal/labwc-portals.conf
.config/gtk-3.0/settings.ini
.local/bin/             all custom desktop scripts (clipboard widget,
                        screenshot/GIF, quick-menu, idle-watch, mouse45,
                        launcher, tailscale menu, ...)
docs/labwc/             handoff docs + battery-helper installer
                        (live path: ~/Projects/labwc -> here)
wallpaper/fp21.png      "Funky Panda" source image for pywal (snapshot;
                        the live original is ~/Pictures/fp21.png)
install.sh              deploy symlinks on a fresh machine (creates all
                        XDG dirs + seed files, backs up clobbered files)
uninstall.sh            remove the deployment (--dry-run/--purge-data/
                        --restore-backups/--remove-repo/--system flags;
                        only ever deletes symlinks into this repo)
```

## Deploy on a fresh machine

```sh
git clone <this repo> ~/.dotfiles
sudo xbps-install -S labwc labwc-menu-generator Waybar mako swayidle \
  swaylock swaybg wlr-randr kanshi fuzzel grim slurp wf-recorder \
  brightnessctl playerctl wlsunset xdg-desktop-portal-wlr \
  network-manager-applet libinput-gestures moonlight-qt \
  qt6-wayland qt6-plugin-tls-openssl satty xtools pywal playerctl
~/.dotfiles/install.sh        # symlinks everything into $HOME, runs wal
# one-time: battery charging-limit toggle in quick settings (needs sudo)
sudo sh ~/Projects/labwc/install-battery-limit-helper.sh
usermod -aG input,video,audio "$USER"   # gestures/uinput; then re-login
```

Then pick the **labwc** session at the GDM greeter. `install.sh` backs up
any pre-existing real files to `<path>.bak-<timestamp>` before linking,
creates every directory the setup needs (`~/.config/...`, `~/.local/bin`,
`~/.local/share/...`, `~/.cache/...`, `~/.local/state/labwc`,
`~/Pictures/Screenshots`, `~/Projects`, `$XDG_RUNTIME_DIR/pip`) and seeds
the empty state files scripts read (`session.jsonl`, logs, `last-region`,
`pins.json` as `[]`) — touch-if-missing only, never truncating existing
data. Safe to re-run.

To undo it all: `./uninstall.sh` (see `./uninstall.sh --help`). By default
it stops the session daemons and removes only symlinks pointing into this
repo (real files, foreign symlinks, clipboard history/pins and your
screenshots are kept and reported); `--purge-data` also deletes labwc
state/history, `--restore-backups` puts back pre-install `.bak-*` files,
`--remove-repo` deletes the checkout itself, `--system` removes the
root-owned battery-limit helper (otherwise it prints the `sudo rm` line).

**Arch Linux:** see
[`docs/labwc/arch-clean-install.md`](docs/labwc/arch-clean-install.md) —
pacman/AUR package list (several Void names differ or are AUR-only),
clean-install checklist, and diagnostics for Waybar/Mako/clipboard/PiP/
gestures. Short version: `sudo pacman -Syu`, install the §1 list there,
then `~/.dotfiles/install.sh` as above.

Portability: no config or script hard-codes a username. Commands use
bare names resolved via `$HOME/.local/bin` on `PATH` (labwc expands
`$HOME` in its `environment` file), and the pywal-generated files
(mako config, waybar colors, fuzzel ini, labwc theme) have committed
fallback versions that `install.sh` swaps for `~/.cache/wal/...` only
after a successful `wal` run — the session works with no pywal at all.
### Themes: pywal rules everything

Yes. One `wal -i <image> -n -t` re-skins the whole setup: labwc theme,
fuzzel, mako and swaylock are symlinked straight at the rendered files
in `~/.cache/wal/` (templates in `.config/wal/templates/`); both Waybar
styles `@import` `colors-waybar.css` (safe: `install.sh` always links
the committed fallback first); and quick-menu, screenshot-tool,
labwc-clipboard-widget and pip-window read that same palette file at startup
via `.local/bin/walpalette.py`. Hate a generated value? Pin your own:
edit a literal in a wal template and re-run wal, replace the
`~/.config/waybar/colors-waybar.css` symlink with an edited copy
(Waybar + python widgets follow it), or set `WAL_PALETTE_FILE` for the
python widgets. Without pywal at all, the committed fallbacks keep the
Funky Panda look. Details: maintenance §11.

The fingerprint daemon is *not* in this repo: recreate that project
separately (the one script that optionally calls it,
`tailscale-menu`, now looks for it under `$FP_TAILSCALE_TOGGLE` /
`~/Projects/fp-trackpad-binds/` and skips the action if absent).

## Deliberately NOT in this repo (secrets / personal state)

- Clipboard stores: `~/.cache/labwc-clipboard-widget/` (session history) and
  `~/.local/share/labwc-clipboard-widget/` (pins) — personal content, machine-local.
- `~/labwc-backup-dconf-*.txt` — full GNOME dconf dump **with secrets**.
- `~/clipboard-pins-export-*/` — exported clipboard contents.
- `~/Projects/fp-trackpad-binds/` + `/etc/fp-fingerkeys.json` — fingerprint
  enrollment/service; biometric-adjacent, root-service paths.
- `~/.cache/wal/*` rendered output (regenerated by wal from templates),
  `~/.cache/screenshot/`, `~/.cache/fuzzel/`, `__pycache__/`, logs.
- Non-labwc personal binaries/scripts in `~/.local/bin` (`lxask`, `mdd`,
  `xdotool`, `bryce3d`, `joelbot-xkb`, pipx tool symlinks, ...).

Check `git status` before pushing — if anything above ever lands in the
tree, remove it (`git rm -r --cached`) before it leaves the machine.

## Day-to-day

- Edit live paths as usual; changes land in this repo through the symlinks.
- `git -C ~/.dotfiles add -A && git -C ~/.dotfiles commit -m "..." && git push`
- Full system/concept documentation: `docs/labwc/labwc-setup-and-maintenance.md`
  (read that first when picking this setup up).
