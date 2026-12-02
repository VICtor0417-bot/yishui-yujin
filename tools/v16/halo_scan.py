import sys, os, json
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
for cid in sys.argv[2:]:
    jp = os.path.join(ROOT, "assets/characters", cid, "sprite.json")
    info = json.load(open(jp, encoding="utf-8"))
    for n, a in info["animations"].items():
        f = a["file"]; p = os.path.join(ROOT, f[6:]) if f.startswith("res://") else os.path.join(os.path.dirname(jp), f)
        im = np.asarray(Image.open(p).convert("RGBA")).astype(int)
        al = im[..., 3]; op = al > 0
        semi = int(((al > 0) & (al < 250)).sum())
        # edge pixels: opaque with a transparent 4-neighbour
        pad = np.pad(op, 1)
        edge = op & ~(pad[:-2,1:-1] & pad[2:,1:-1] & pad[1:-1,:-2] & pad[1:-1,2:])
        lum = im[..., :3].mean(axis=2)
        bright = int((edge & (lum > 150)).sum())
        print("%-12s %-22s semi=%5d edge=%5d brightedge=%5d (%.0f%%)" % (cid, n, semi, int(edge.sum()), bright, 100.0*bright/max(1,int(edge.sum()))))
