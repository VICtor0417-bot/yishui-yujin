"""Compose a flat preview of one 易水十四景 scene (for art direction only).

usage: python -I preview_scene.py <project_root> <scene_index> <out_png> [scale]
"""
import json
import sys
from pathlib import Path

from PIL import Image


def main() -> None:
    root = Path(sys.argv[1])
    idx = int(sys.argv[2])
    out = Path(sys.argv[3])
    scale = float(sys.argv[4]) if len(sys.argv) > 4 else 0.4
    catalog = json.loads((root / "assets/易水十四景/scenes.json").read_text(encoding="utf-8"))
    entry = catalog[idx]
    canvas = Image.new("RGBA", (int(entry["width"]), 640), (0, 0, 0, 255))
    for spec in entry["layers"]:
        img = Image.open(root / spec[0]).convert("RGBA")
        canvas.alpha_composite(img, (int(spec[1]), int(spec[2])))
    w, h = canvas.size
    canvas = canvas.resize((int(w * scale), int(h * scale)), Image.LANCZOS)
    canvas.convert("RGB").save(out)
    print("saved", out, canvas.size)


if __name__ == "__main__":
    main()
