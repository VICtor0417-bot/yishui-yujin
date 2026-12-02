"""Render a 1280x720 parallax frame of a 易水十四景 scene (art direction helper).

usage: python -I compose_frame.py <project_root> <scene_index> <cam_x> <out_png>
Each layer is scaled to fill 720 px height and shifted by -cam_x * depth.
"""
import json
import sys
from pathlib import Path

from PIL import Image


def main() -> None:
    root = Path(sys.argv[1])
    idx = int(sys.argv[2])
    cam_x = float(sys.argv[3])
    out = Path(sys.argv[4])
    catalog = json.loads((root / "assets/易水十四景/scenes.json").read_text(encoding="utf-8"))
    entry = catalog[idx]
    k = 720.0 / 640.0
    frame = Image.new("RGBA", (1280, 720), (0, 0, 0, 255))
    for spec in entry["layers"]:
        img = Image.open(root / spec[0]).convert("RGBA")
        img = img.resize((int(img.width * k), int(img.height * k)), Image.LANCZOS)
        x = int(float(spec[1]) * k - cam_x * float(spec[3]))
        y = int(float(spec[2]) * k)
        frame.alpha_composite(img, (x, y)) if x >= 0 else frame.alpha_composite(img.crop((-x, 0, img.width, img.height)), (0, y))
    frame.convert("RGB").save(out)
    print("saved", out)


if __name__ == "__main__":
    main()
