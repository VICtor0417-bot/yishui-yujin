"""v1.6: 「对岸疏林」里挂在枯树旁的淡蓝色云絮残块（游戏里因视差浮到屋顶上方，像悬空碎片）按颜色抹掉，
再清一遍因此脱离主体的小碎片。只动 y<100 的树冠带，灌丛不碰。"""
import sys, os, glob
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
p = glob.glob(os.path.join(ROOT, "assets/场景美术/故渡归燕/005_*.png"))[0]
a = np.array(Image.open(p).convert("RGBA")); A = a.astype(int)
if len(sys.argv) > 2:
    for x, y in [(430, 77), (290, 35), (335, 60), (262, 30), (262, 75), (300, 65), (350, 90), (700, 95)]: print((x, y), A[y, x])
    sys.exit()
lum = A[..., :3].mean(2)
m = (A[..., 3] > 0) & (lum > 74) & (A[..., 2] > A[..., 0] + 40)
m[100:] = False
a[m] = 0
op = a[..., 3] > 0; seen = np.zeros(op.shape, bool); n = 0
for y0, x0 in zip(*np.nonzero(op[:100])):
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
Image.fromarray(a).save(p); print("haze px", int(m.sum()), "specks", n)
