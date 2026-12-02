"""v1.6: 去掉人物贴图上的抠图残留。
1) 荆轲/秦舞阳的表：每帧里脱离主体、不超过 3 像素的孤立杂点删掉。
2) 荆轲负伤四张表（由设定图缩成）：头发/轮廓上的灰白杂点和一条竖向接缝，改成邻近的正常颜色。
用法: python -I tools/v16/clean_residue.py <工程根>   （原图备份到 tools/v16/_backup/）
"""
import sys, os, json, glob, shutil
import numpy as np
from PIL import Image
ROOT = sys.argv[1]
BK = os.path.join(ROOT, "tools/v16/_backup")
os.makedirs(BK, exist_ok=True)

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

def backup(p):
    b = os.path.join(BK, os.path.relpath(p, ROOT).replace(os.sep, "__"))
    if not os.path.exists(b): shutil.copy2(p, b)

def specks(p):
    im = np.array(Image.open(p).convert("RGBA")); n = 0
    H, W = im.shape[:2]
    for fy in range(0, H, 144):
        for fx in range(0, W, 288):
            cell = im[fy:fy+144, fx:fx+288]
            cs = comps(cell[..., 3] > 0)
            if len(cs) <= 1: continue
            for c in cs:
                if len(c) <= 3:
                    for y, x in c: cell[y, x] = 0
                    n += len(c)
    if n:
        backup(p); Image.fromarray(im).save(p)
    return n

def degray(p):
    im = np.array(Image.open(p).convert("RGBA")); a = im.astype(int); n = 0
    H, W = im.shape[:2]
    rgb = a[..., :3]; op = a[..., 3] > 0
    gray = op & ((rgb.max(2) - rgb.min(2)) < 30) & (rgb.mean(2) > 95)
    out = im.copy()
    for y, x in zip(*np.nonzero(gray)):
        if y % 144 >= 96: continue          # 手里的匕首刃是真的灰白，留着
        best = None
        for r in (1, 2, 3):
            cand = []
            for yy in range(max(0, y - r), min(H, y + r + 1)):
                for xx in range(max(0, x - r), min(W, x + r + 1)):
                    if op[yy, xx] and not gray[yy, xx]: cand.append(rgb[yy, xx])
            if cand:
                cand = np.array(cand); lum = cand.mean(1)
                # 贴着透明的是描边：取最暗的；内部取中间色
                pad_edge = (not op[max(0,y-1):y+2, max(0,x-1):x+2].all())
                best = cand[lum.argmin()] if pad_edge else cand[np.argsort(lum)[len(lum)//2]]
                break
        if best is not None:
            out[y, x, :3] = best; n += 1
    if n:
        backup(p); Image.fromarray(out).save(p)
    return n

files = set()
for cid in ("jingke", "jingke_bare", "qinwuyang"):   # 秦王冕旒的珠串本来就是离散像素，不能动
    jp = os.path.join(ROOT, "assets/characters", cid, "sprite.json")
    info = json.load(open(jp, encoding="utf-8"))
    for an in info.get("animations", {}).values():
        f = an.get("file", "")
        files.add(os.path.normpath(os.path.join(ROOT, f[6:]) if f.startswith("res://") else os.path.join(os.path.dirname(jp), f)))
tot = 0
for f in sorted(files):
    if os.path.exists(f):
        k = specks(f)
        if k: print("specks", k, os.path.relpath(f, ROOT)); tot += k
for f in glob.glob(os.path.join(ROOT, "assets/美术素材/主角/jingke_wounded_*.png")):
    print("degray", degray(f), os.path.basename(f))
print("total specks", tot)

