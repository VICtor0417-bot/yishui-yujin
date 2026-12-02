"""Preview sheet of all props (scaled, on mid grey)."""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc

BG = (128, 128, 128, 255)
f = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 14)
small = ['dagger', 'medicine_bag', 'map_box', 'head_box', 'wine_jar', 'map_scroll_rolled', 'crossbow',
         'willow_branch', 'zhu', 'seal_red']
tiles = []
for n in small:
    p = os.path.join(sc.PROPS_DIR, n + '.png')
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert('RGBA')
    s = 6 if max(im.size) <= 40 else (4 if max(im.size) <= 80 else 2)
    big = im.resize((im.size[0] * s, im.size[1] * s), Image.NEAREST)
    t = Image.new('RGBA', (max(big.size[0], 120) + 10, big.size[1] + 30), BG)
    t.alpha_composite(big, (5, 25))
    ImageDraw.Draw(t).text((5, 3), '%s %dx%d x%d' % (n, im.size[0], im.size[1], s), fill=(255, 255, 255, 255), font=f)
    tiles.append(t)
rows = []
row, rw = [], 0
for t in tiles:
    if rw + t.size[0] > 1400 and row:
        rows.append(row)
        row, rw = [], 0
    row.append(t)
    rw += t.size[0] + 6
rows.append(row)
W = max(sum(t.size[0] + 6 for t in r) for r in rows)
H = sum(max(t.size[1] for t in r) + 6 for r in rows)
pil = os.path.join(sc.PROPS_DIR, 'bronze_pillar.png')
pim = Image.open(pil).convert('RGBA') if os.path.exists(pil) else None
if pim is not None:
    pim2 = pim.resize((pim.size[0] * 2, pim.size[1] * 2), Image.NEAREST)
    W += pim2.size[0] + 20
    H = max(H, pim2.size[1] + 10)
img = Image.new('RGBA', (W, H), BG)
y = 0
for r in rows:
    x = 0
    for t in r:
        img.alpha_composite(t, (x, y))
        x += t.size[0] + 6
    y += max(t.size[1] for t in r) + 6
if pim is not None:
    img.alpha_composite(pim2, (W - pim2.size[0] - 10, 5))
out = os.path.join(sc.WORK_DIR, 'props_preview.png')
img.convert('RGB').save(out)
print(out)
for n in ('map_scroll_open', 'map_scroll_open_nodagger'):
    p = os.path.join(sc.PROPS_DIR, n + '.png')
    if os.path.exists(p):
        im = Image.open(p).convert('RGBA')
        bg = Image.new('RGBA', im.size, (40, 40, 40, 255))
        bg.alpha_composite(im)
        bg.resize((im.size[0] * 2, im.size[1] * 2), Image.NEAREST).convert('RGB').save(
            os.path.join(sc.WORK_DIR, n + '_x2.png'))
