import sys, os, json
import numpy as np
from PIL import Image
def comps(op):
    seen = np.zeros(op.shape, bool); res = []
    ys, xs = np.nonzero(op)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]: continue
        st = [(y0, x0)]; seen[y0, x0] = True; pts = []
        while st:
            y, x = st.pop(); pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < op.shape[0] and 0 <= xx < op.shape[1] and op[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True; st.append((yy, xx))
        res.append(pts)
    return res
ROOT = sys.argv[1]
for cid in sys.argv[2:]:
    jp = os.path.join(ROOT, "assets/characters", cid, "sprite.json")
    info = json.load(open(jp, encoding="utf-8"))
    for n, a in info["animations"].items():
        f = a["file"]; p = os.path.join(ROOT, f[6:]) if f.startswith("res://") else os.path.join(os.path.dirname(jp), f)
        im = np.asarray(Image.open(p).convert("RGBA")).astype(int)
        H, W = im.shape[:2]; out = []
        for fy in range(0, H, 144):
            for fx in range(0, W, 288):
                cell = im[fy:fy+144, fx:fx+288]; op = cell[..., 3] > 0
                if not op.any(): continue
                cs = comps(op)
                if len(cs) <= 1: continue
                big = max(len(c) for c in cs)
                small = [(len(c), c[0][1], c[0][0]) for c in cs if len(c) < big]
                out.append("f%d:%s" % ((fy//144)*(W//288)+fx//288, small))
        if out: print(cid, n, " ".join(out)[:300])

