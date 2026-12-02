import sys, os, json, glob
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
files = set()
for jp in glob.glob(os.path.join(ROOT, "assets/characters/*/sprite.json")):
    info = json.load(open(jp, encoding="utf-8"))
    for a in info.get("animations", {}).values():
        f = a.get("file", "")
        files.add(os.path.join(ROOT, f[6:]) if f.startswith("res://") else os.path.join(os.path.dirname(jp), f))
res = []
for f in sorted(files):
    if not os.path.exists(f): print("MISSING", f); continue
    a = np.asarray(Image.open(f).convert("RGBA")).astype(int)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    m = (al > 0) & (g > r + 5) & (g > b + 5)
    n = int(m.sum())
    if n: res.append((n, int((al > 0).sum()), os.path.relpath(f, ROOT)))
for n, t, f in sorted(res, reverse=True): print(n, t, f)

