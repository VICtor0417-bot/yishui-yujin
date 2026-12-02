"""Debug: show the tracked head of every jingke frame (crop around the head)."""
import sys
import math
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject/tools/sprites')
import sprite_core as sc
import heads

anims = sys.argv[1:] or None
man = sc.base_manifest('jingke')
pal = sc.core_palette('jingke')
res = heads.track_all('jingke', anims)
tiles = []
for name, a in man['animations'].items():
    if anims and name not in anims:
        continue
    sheet = sc.load_rgba(sc.res_to_abs(a['file']))
    for i in range(a['frames']):
        x0, y0 = sc.cell_origin(i, a['columns'])
        cell = sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W].copy()
        if name == 'run':
            cell = sc.snap_to_palette(cell, pal)
        hd = res['%s:%d' % (name, i)]
        if hd is None:
            print('NO HEAD', name, i)
            hd = {'x': 140, 'y': 56, 'angle': 0, 'flip': 1, 'score': -99, 'facing': 0}
        R = 18
        S = 4
        cx, cy = int(round(hd['x'])), int(round(hd['y']))
        pad = np.zeros((sc.CELL_H + 2 * R, sc.CELL_W + 2 * R, 4), np.uint8)
        pad[R:R + sc.CELL_H, R:R + sc.CELL_W] = cell
        crop = pad[cy:cy + 2 * R, cx:cx + 2 * R]
        bg = np.zeros((2 * R, 2 * R, 3), np.uint8) + 90
        rgb = np.where(crop[..., 3:4] > 0, crop[..., :3], bg)
        im = Image.fromarray(rgb).resize((2 * R * S, 2 * R * S), Image.NEAREST)
        d = ImageDraw.Draw(im)
        p = heads.head_points(hd)
        ox, oy = (R - cx) , (R - cy)
        def P(pt):
            return ((pt[0] + ox + 0.5) * S, (pt[1] + oy + 0.5) * S)
        c = P(p['centre'])
        t = P(p['top'])
        d.ellipse((c[0] - 3, c[1] - 3, c[0] + 3, c[1] + 3), outline=(0, 255, 0))
        d.line([c, t], fill=(255, 0, 255), width=2)
        f = hd['facing']
        d.line([c, (c[0] + f * 16, c[1])], fill=(0, 200, 255), width=2)
        d.text((2, 2), '%s%d a%d s%.0f%s' % (name[:5], i, hd['angle'], hd['score'], '*' if hd.get('override') else ''), fill=(255, 255, 0))
        tiles.append(im)
per_row = 12
tw, th = tiles[0].size
rows = (len(tiles) + per_row - 1) // per_row
sheet_im = Image.new('RGB', (per_row * tw, rows * th), (20, 20, 20))
for k, im in enumerate(tiles):
    sheet_im.paste(im, ((k % per_row) * tw, (k // per_row) * th))
# split into chunks of 4 rows
for j in range(0, rows, 4):
    sheet_im.crop((0, j * th, per_row * tw, min(rows, j + 4) * th)).save('%s/heads_%d.png' % (sc.WORK_DIR, j // 4))
print(len(tiles), 'frames', rows, 'rows')

