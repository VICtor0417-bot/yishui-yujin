"""v1.6: 故渡归燕「对岸疏林」层——天上悬着的零碎枝块（和主体不相连、整块在 y<100 的小碎片）全部抹掉。
用法: python -I tools/v16/fix_ferry_debris.py <工程根>"""
import sys, os, glob, shutil
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
p = glob.glob(os.path.join(ROOT, "assets/场景美术/故渡归燕/005_*.png"))[0]
bk = os.path.join(ROOT, "tools/v16/_backup/005_ruined_ferry_v15.png")
os.makedirs(os.path.dirname(bk), exist_ok=True)
if not os.path.exists(bk): shutil.copy2(p, bk)
a = np.array(Image.open(p).convert("RGBA")); op = a[..., 3] > 0
seen = np.zeros(op.shape, bool); n = 0
for y0, x0 in zip(*np.nonzero(op)):
    if seen[y0, x0]: continue
    st = [(y0, x0)]; seen[y0, x0] = True; pts = []
    while st:
        y, x = st.pop(); pts.append((y, x))
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if 0 <= yy < op.shape[0] and 0 <= xx < op.shape[1] and op[yy, xx] and not seen[yy, xx]:
                    seen[yy, xx] = True; st.append((yy, xx))
    if len(pts) < 600 and max(q[0] for q in pts) < 100:
        for y, x in pts: a[y, x] = 0
        n += 1
Image.fromarray(a).save(p); print("removed", n)
