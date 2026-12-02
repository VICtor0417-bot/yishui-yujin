"""v1.5: 荆轲匕首版战斗帧。把持剑帧里的长剑刃截短成匕首，招式与帧数不变。
用法: python -I tools/v15/build_dagger.py <工程根目录>
输出: assets/characters/jingke/dagger/<anim>.png
"""
import sys, os, math
from PIL import Image

ROOT = sys.argv[1]
SRC = os.path.join(ROOT, "assets", "松岸演武")
DST = os.path.join(ROOT, "assets", "characters", "jingke", "dagger")
ANIMS = ["idle", "light", "light2", "heavy", "dash", "guard", "jump", "skill", "hurt"]
FW, FH = 288, 144
KEEP = 10.0  # 匕首刃长（像素）


def steel(p):
    r, g, b, a = p
    if a < 200:
        return False
    mx, mn = max(r, g, b), min(r, g, b)
    return mx >= 78 and mx - mn <= 40 and (r - b) < 22


def components(pts):
    pts = set(pts)
    out = []
    while pts:
        s = pts.pop()
        comp = [s]
        stack = [s]
        while stack:
            x, y = stack.pop()
            for dx in range(-2, 3):
                for dy in range(-2, 3):
                    q = (x + dx, y + dy)
                    if q in pts:
                        pts.remove(q)
                        comp.append(q)
                        stack.append(q)
        out.append(comp)
    return out


def fix_cell(cell):
    px = cell.load()
    seeds = [(x, y) for y in range(FH) for x in range(FW) if steel(px[x, y])]
    removed = 0
    for comp in components(seeds):
        if len(comp) < 8:
            continue
        n = len(comp)
        cx = sum(p[0] for p in comp) / n
        cy = sum(p[1] for p in comp) / n
        sxx = sum((p[0] - cx) ** 2 for p in comp) / n
        syy = sum((p[1] - cy) ** 2 for p in comp) / n
        sxy = sum((p[0] - cx) * (p[1] - cy) for p in comp) / n
        ang = 0.5 * math.atan2(2 * sxy, sxx - syy)
        ux, uy = math.cos(ang), math.sin(ang)
        ts = [(p[0] - cx) * ux + (p[1] - cy) * uy for p in comp]
        ds = [abs(-(p[0] - cx) * uy + (p[1] - cy) * ux) for p in comp]
        tmin, tmax = min(ts), max(ts)
        dmax = max(ds)
        if tmax - tmin < 14 or dmax > 4.6 or (tmax - tmin) < 5.0 * max(dmax, 1.0):
            continue  # 不是细长的剑刃
        # 剑刃像素：贴着拟合线、紧邻钢色的不透明像素
        seedset = set(comp)
        blade = {}
        for y in range(max(0, int(cy - 60)), min(FH, int(cy + 60))):
            for x in range(max(0, int(cx - 60)), min(FW, int(cx + 60))):
                if px[x, y][3] == 0:
                    continue
                t = (x - cx) * ux + (y - cy) * uy
                d = abs(-(x - cx) * uy + (y - cy) * ux)
                if t < tmin - 1.5 or t > tmax + 1.5 or d > dmax + 1.2:
                    continue
                near = any((x + dx, y + dy) in seedset for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                if near:
                    blade[(x, y)] = t

        # 握柄端：线外侧不透明像素多的那一端
        def body(tend, sign):
            c = 0
            for k in range(2, 9):
                bx = cx + ux * (tend + sign * k)
                by = cy + uy * (tend + sign * k)
                for dx in (-2, -1, 0, 1, 2):
                    for dy in (-2, -1, 0, 1, 2):
                        x, y = int(round(bx + dx)), int(round(by + dy))
                        if 0 <= x < FW and 0 <= y < FH and px[x, y][3] > 0 and (x, y) not in blade:
                            c += 1
            return c
        hand_at_min = body(tmin, -1) >= body(tmax, 1)
        for (x, y), t in blade.items():
            dist = (t - tmin) if hand_at_min else (tmax - t)
            if dist > KEEP:
                px[x, y] = (0, 0, 0, 0)
                removed += 1
    # 清掉截短后悬空的碎点
    solid = [(x, y) for y in range(FH) for x in range(FW) if px[x, y][3] > 0]
    if removed:
        for comp in components(solid):
            if len(comp) < 7:
                for (x, y) in comp:
                    px[x, y] = (0, 0, 0, 0)
    return removed


def main():
    os.makedirs(DST, exist_ok=True)
    for a in ANIMS:
        im = Image.open(os.path.join(SRC, "jingke_%s.png" % a)).convert("RGBA")
        total = 0
        for cy in range(im.height // FH):
            for cx in range(im.width // FW):
                box = (cx * FW, cy * FH, (cx + 1) * FW, (cy + 1) * FH)
                cell = im.crop(box)
                if cell.getbbox() is None:
                    continue
                total += fix_cell(cell)
                im.paste(cell, box)
        im.save(os.path.join(DST, a + ".png"))
        print(a, "removed px:", total)


main()
