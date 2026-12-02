"""Debug: render region maps of every frame of a base to _work/regions_<base>_<anim>.png"""
import sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject/tools/sprites')
import sprite_core as sc

base = sys.argv[1]
only = sys.argv[2:] if len(sys.argv) > 2 else None
man = sc.base_manifest(base)
pal = sc.core_palette(base)
for name, a in man['animations'].items():
    if only and name not in only:
        continue
    sheet = sc.load_rgba(sc.res_to_abs(a['file']))
    cols, n = a['columns'], a['frames']
    cells = []
    for i in range(n):
        x0, y0 = sc.cell_origin(i, cols)
        c = sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W].copy()
        if base == 'jingke' and name == 'run':
            c = sc.snap_to_palette(c, pal)
        cells.append(c)
    al = np.zeros((sc.CELL_H, sc.CELL_W), bool)
    for c in cells:
        al |= c[..., 3] > 0
    ys, xs = np.nonzero(al)
    bx0, bx1, by0, by1 = max(0, xs.min() - 3), min(sc.CELL_W, xs.max() + 4), max(0, ys.min() - 3), min(sc.CELL_H, ys.max() + 4)
    S = 2
    tw, th = (bx1 - bx0) * S * 2 + 6, (by1 - by0) * S + 14
    per_row = max(1, 1800 // tw)
    rows = (n + per_row - 1) // per_row
    img = Image.new('RGB', (per_row * tw, rows * th), (30, 30, 30))
    d = ImageDraw.Draw(img)
    for i, c in enumerate(cells):
        reg, wl = sc.classify_frame(c, base)
        dbg = sc.debug_region_image(reg, c)
        src = c.copy()
        bg = np.zeros_like(src[..., :3]) + 90
        srcrgb = np.where(src[..., 3:4] > 0, src[..., :3], bg)
        pair = np.concatenate([srcrgb[by0:by1, bx0:bx1], dbg[by0:by1, bx0:bx1]], axis=1)
        im = Image.fromarray(pair.astype(np.uint8)).resize((pair.shape[1] * S, pair.shape[0] * S), Image.NEAREST)
        tx, ty = (i % per_row) * tw, (i // per_row) * th
        img.paste(im, (tx, ty + 12))
        txt = '%s %d' % (name, i)
        if wl is not None:
            txt += ' w%d' % wl['votes']
            # draw weapon segment on region half
            p0 = wl['normal'] * wl['rho'] + wl['dir'] * wl['t0']
            p1 = wl['normal'] * wl['rho'] + wl['dir'] * wl['t1']
            ox = tx + (bx1 - bx0) * S
            d.line([(ox + (p0[0] - bx0) * S, ty + 12 + (p0[1] - by0) * S), (ox + (p1[0] - bx0) * S, ty + 12 + (p1[1] - by0) * S)], fill=(255, 0, 255), width=1)
        d.text((tx + 2, ty), txt, fill=(255, 255, 255))
    img.save('%s/regions_%s_%s.png' % (sc.WORK_DIR, base, name))
    print(name, img.size)
