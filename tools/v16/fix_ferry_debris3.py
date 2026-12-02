"""v1.6: 故渡归燕「近山」层的山雾里嵌着几块别处抠剩的东西（一块瓦脊碎块、一个小人影、几个黑点）。
这层有视差，夜景里它们浮在屋顶上方——就是截图里圈出来的「悬空碎片」。按框用左右两侧的雾色横向补平。
用法: python -I tools/v16/fix_ferry_debris3.py <工程根>"""
import sys, os, glob, shutil
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
p = glob.glob(os.path.join(ROOT, "assets/场景美术/故渡归燕/004_*.png"))[0]
bk = os.path.join(ROOT, "tools/v16/_backup/004_ruined_ferry_v15.png")
if not os.path.exists(bk): shutil.copy2(p, bk)
a = np.array(Image.open(bk).convert("RGBA")).astype(float)
rng = np.random.default_rng(7)
for x0, y0, x1, y1 in [(1048, 278, 1094, 310), (426, 230, 448, 268), (712, 220, 730, 238), (742, 230, 760, 236)]:
    for y in range(y0, y1):
        L = a[y, x0 - 4:x0, :3].mean(0); R = a[y, x1:x1 + 4, :3].mean(0)
        for x in range(x0, x1):
            k = (x - x0 + 0.5) / (x1 - x0)
            a[y, x, :3] = L * (1 - k) + R * k + rng.normal(0, 1.2, 3)
    # 上下再糊一下，免得出现横条
    blk = a[y0:y1, x0:x1, :3].copy()
    for _ in range(2):
        blk[1:-1] = (blk[:-2] + blk[1:-1] * 2 + blk[2:]) / 4
    a[y0:y1, x0:x1, :3] = blk
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(p); print("ok")
