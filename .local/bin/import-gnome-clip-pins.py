#!/usr/bin/env python3
"""Rescue pinned clipboard items from the GNOME Clipboard Indicator cache.

GNOME extension cache: ~/.cache/clipboard-indicator@tudmotu.com/
  - registry.txt: JSON list of cached (favorite) entries
    {favorite, mimetype, contents}
  - image entries are stored as hash-named PNG files in the same dir

Exports everything to ~/clipboard-pins-export-<timestamp>/ and imports
text favorites into cliphist (labwc clipboard history). Prints counts
only — never item contents.
"""
import json
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

CACHE = Path.home() / ".cache/clipboard-indicator@tudmotu.com"
OUT = Path.home() / f"clipboard-pins-export-{datetime.now():%Y%m%d-%H%M%S}"


def main() -> int:
    if not CACHE.exists():
        print(f"no GNOME clipboard cache at {CACHE}")
        return 1
    registry = json.loads((CACHE / "registry.txt").read_text())
    favorites = [e for e in registry if e.get("favorite")]
    texts = [e for e in favorites if e.get("mimetype", "").startswith("text/")]

    (OUT / "images").mkdir(parents=True, exist_ok=True)
    (OUT / "pins.txt").write_text(
        "\n\n".join(e.get("contents", "") for e in texts) + ("\n" if texts else "")
    )

    images = 0
    for f in CACHE.iterdir():
        if f.name == "registry.txt" or not f.is_file():
            continue
        head = f.read_bytes()[:8]
        if head.startswith(b"\x89PNG"):
            ext = ".png"
        elif head[:3] == b"\xff\xd8\xff":
            ext = ".jpg"
        else:
            continue
        shutil.copy2(f, OUT / "images" / f"{f.name}{ext}")
        images += 1

    imported = 0
    for e in texts:
        r = subprocess.run(
            ["cliphist", "store"], input=e.get("contents", "").encode(),
            capture_output=True,
        )
        if r.returncode == 0:
            imported += 1

    print(f"export dir: {OUT}")
    print(f"pinned text favorites: {len(texts)} (imported into cliphist: {imported})")
    print(f"cached images exported: {images}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
