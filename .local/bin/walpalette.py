"""walpalette — single source of truth for widget colours (pywal).

Loads the palette from the live Waybar colours file, in priority order:
  1. $WAL_PALETTE_FILE                (explicit manual override)
  2. ~/.config/waybar/colors-waybar.css  (symlink -> ~/.cache/wal/... after
     a successful `wal` run; replace it with an edited copy to hand-tune)
  3. ~/.cache/wal/colors-waybar.css   (pywal rendered output)
  4. ~/.cache/wal/colors.css          (pywal's own palette file)
  5. built-in FunkyPanda fallback below (works with no pywal at all)

Every key missing from the loaded file falls back to (5), so a truncated
or hand-edited palette degrades gracefully instead of breaking widgets.

Waybar/mako/fuzzel/labwc/swaylock don't use this module: they read the
same rendered files directly (CSS @import / symlinked configs). Editing
the file at (2) therefore re-themes Waybar + all python widgets at once;
mako/fuzzel/labwc/swaylock follow the templates in ~/.config/wal/templates/.
"""
import os
import re

HOME = os.path.expanduser("~")
XDG_CACHE = os.environ.get("XDG_CACHE_HOME") or os.path.join(HOME, ".cache")
XDG_CONFIG = os.environ.get("XDG_CONFIG_HOME") or os.path.join(HOME, ".config")

# FunkyPanda fallback = wal output for wallpaper/fp21.png (kept in sync
# with .config/waybar/colors-waybar.css). Keys mirror colors-waybar.css.
FALLBACK = {
    "foreground": "#dedede",
    "background": "#101010",
    "cursor": "#dedede",
    "accent": "#7d2528",
    "color0": "#101010",
    "color1": "#a74f5a",
    "color2": "#cd7a86",
    "color3": "#919090",
    "color4": "#ab9497",
    "color5": "#b1b1b1",
    "color6": "#d998a2",
    "color7": "#dedede",
    "color8": "#9b9b9b",
    "color9": "#a74f5a",
    "color10": "#cd7a86",
    "color11": "#919090",
    "color12": "#ab9497",
    "color13": "#b1b1b1",
    "color14": "#d998a2",
    "color15": "#dedede",
}

_DEFINE_RE = re.compile(r"@define-color\s+([A-Za-z0-9_-]+)\s+(#[0-9a-fA-F]{6})\s*;")


def _parse(path):
    try:
        with open(path) as f:
            text = f.read()
    except OSError:
        return {}
    return {m.group(1): m.group(2).lower()
            for m in _DEFINE_RE.finditer(text)}


def load_palette():
    """Return {name: '#rrggbb'} — first palette file found wins per key,
    built-in fallback fills any gaps."""
    candidates = []
    env = os.environ.get("WAL_PALETTE_FILE")
    if env:
        candidates.append(env)
    candidates += [
        os.path.join(XDG_CONFIG, "waybar", "colors-waybar.css"),
        os.path.join(XDG_CACHE, "wal", "colors-waybar.css"),
        os.path.join(XDG_CACHE, "wal", "colors.css"),
    ]
    pal = dict(FALLBACK)
    for path in candidates:
        found = _parse(path)
        if found:
            pal.update(found)
            break
    return pal


PALETTE = load_palette()


def hexv(name, fallback=None):
    return PALETTE.get(name, fallback if fallback is not None
                       else FALLBACK.get(name, "#000000"))


def rgb_tuple(name):
    """(r, g, b) each 0.0-1.0, for Cairo set_source_rgb."""
    h = hexv(name).lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def rgb_triplet(name):
    """'r,g,b' decimal triplet, for CSS rgba() strings."""
    h = hexv(name).lstrip("#")
    return ",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def substitute(css, tokens=("foreground", "background", "accent",
                             "color0", "color1", "color8", "color10")):
    """Replace __wal_<name>__ / __wal_<name>_rgb__ placeholders in a CSS
    string with palette values. Use tokens in CSS instead of F-strings
    (CSS braces would collide with f-string syntax)."""
    for name in tokens:
        css = css.replace("__wal_%s_rgb__" % name, rgb_triplet(name))
        css = css.replace("__wal_%s__" % name, hexv(name))
    return css
