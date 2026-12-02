"""Contact sheets / zoom strips for checking the generated characters.

  python -I tools/sprites/preview.py all                 -> tools/sprites/preview_all.png (+ per-group pages)
  python -I tools/sprites/preview.py anim <id> <anim> [scale] [out]
  python -I tools/sprites/preview.py heads <id> [anim...] -> head close-ups of every frame
"""
import os
import sys
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc

BG = (128, 128, 128)
FONT_PATH = 'C:/Windows/Fonts/msyh.ttc'
if not os.path.exists(FONT_PATH):
    FONT_PATH = 'C:/Windows/Fonts/simhei.ttf'


def font(size):
    try:
        return ImageFont.truetype(FONT_PATH, size)
    except Exception:
        return ImageFont.load_default()


def load_manifest(cid):
    with open(os.path.join(sc.CHAR_DIR, cid, 'sprite.json'), encoding='utf-8') as f:
        return json.load(f)


def sheet_path(cid, a):
    f = a['file']
    if f.startswith('res://'):
        return sc.res_to_abs(f)
    return os.path.join(sc.CHAR_DIR, cid, f)


def get_frame(cid, anim, idx=0, man=None):
    man = man or load_manifest(cid)
    a = man['animations'][anim]
    fw, fh = man['frame_size']
    img = Image.open(sheet_path(cid, a)).convert('RGBA')
    cols = a['columns']
    x0, y0 = (idx % cols) * fw, (idx // cols) * fh
    return img.crop((x0, y0, x0 + fw, y0 + fh)), man


def window(man):
    """Fixed crop window around the anchor so frames line up."""
    fw, fh = man['frame_size']
    ax, ay = man['anchor']
    if fw >= 288:
        return (ax - 100, 22, ax + 110, ay + 8)
    return (0, 0, fw, fh)


def tile(cid, anim, idx, scale, man=None):
    fr, man = get_frame(cid, anim, idx, man)
    x0, y0, x1, y1 = window(man)
    crop = fr.crop((x0, y0, x1, y1))
    bg = Image.new('RGBA', crop.size, BG + (255,))
    bg.alpha_composite(crop)
    # anchor marker
    d = ImageDraw.Draw(bg)
    ax, ay = man['anchor']
    d.point((ax - x0, ay - y0), fill=(255, 0, 255, 255))
    return bg.resize((crop.size[0] * scale, crop.size[1] * scale), Image.NEAREST)


def char_ids():
    ids = []
    for name in sorted(os.listdir(sc.CHAR_DIR)):
        if os.path.exists(os.path.join(sc.CHAR_DIR, name, 'sprite.json')):
            ids.append(name)
    order = ['jingke', 'qinwuyang', 'qin_king', 'qin_sword', 'qin_spear', 'qin_crossbow', 'qin_captain',
             'bandit_sword', 'bandit_spear', 'bandit_chief', 'prince_dan', 'gao_jianli', 'white_guest_a',
             'white_guest_b', 'white_guest_c', 'xia_wuju', 'meng_jia']
    ids.sort(key=lambda c: (order.index(c) if c in order else 100, c))
    return ids


ANIM_ORDER = ['idle', 'move', 'run', 'light', 'light2', 'heavy', 'dash', 'guard', 'jump', 'skill', 'hurt']


def contact(ids, scale=2, out=None, label_w=150):
    rows = []
    f_lab = font(18)
    f_small = font(12)
    for cid in ids:
        man = load_manifest(cid)
        anims = list(man['animations'].keys())
        anims.sort(key=lambda a: (ANIM_ORDER.index(a) if a in ANIM_ORDER else 50, a))
        tiles = []
        for an in anims:
            t = tile(cid, an, 0, scale, man)
            d = ImageDraw.Draw(t)
            d.text((4, 2), an, fill=(255, 255, 255, 255), font=f_small)
            tiles.append(t)
        h = max(t.size[1] for t in tiles)
        w = label_w + sum(t.size[0] + 4 for t in tiles)
        row = Image.new('RGBA', (w, h + 4), BG + (255,))
        d = ImageDraw.Draw(row)
        d.text((6, 6), cid, fill=(255, 255, 255, 255), font=f_lab)
        d.text((6, 30), str(man.get('display_name', '')), fill=(255, 240, 200, 255), font=f_lab)
        d.text((6, 56), 'hh %s' % man.get('head_height'), fill=(220, 220, 220, 255), font=f_small)
        pp = os.path.join(sc.CHAR_DIR, cid, man.get('portrait', 'portrait.png')) if not str(man.get('portrait', '')).startswith('res://') else sc.res_to_abs(man['portrait'])
        if os.path.exists(pp):
            p = Image.open(pp).convert('RGBA')
            pb = Image.new('RGBA', p.size, (90, 90, 90, 255))
            pb.alpha_composite(p)
            row.paste(pb, (6, 76))
        x = label_w
        for t in tiles:
            row.paste(t, (x, 2))
            x += t.size[0] + 4
        rows.append(row)
    W = max(r.size[0] for r in rows)
    H = sum(r.size[1] for r in rows)
    img = Image.new('RGBA', (W, H), BG + (255,))
    y = 0
    for r in rows:
        img.paste(r, (0, y))
        y += r.size[1]
    if out:
        img.convert('RGB').save(out)
    return img


def anim_strip(cid, anim, scale=3, out=None, frames=None, cols=None):
    man = load_manifest(cid)
    a = man['animations'][anim]
    idxs = frames if frames is not None else list(range(a['frames']))
    tiles = [tile(cid, anim, i, scale, man) for i in idxs]
    tw, th = tiles[0].size
    cols = cols or min(len(tiles), max(1, 2400 // (tw + 2)))
    nrow = (len(tiles) + cols - 1) // cols
    img = Image.new('RGBA', (cols * (tw + 2), nrow * (th + 2)), (60, 60, 60, 255))
    f_small = font(14)
    for j, t in enumerate(tiles):
        d = ImageDraw.Draw(t)
        d.text((4, 2), '%s %d' % (anim, idxs[j]), fill=(255, 255, 255, 255), font=f_small)
        img.paste(t, ((j % cols) * (tw + 2), (j // cols) * (th + 2)))
    if out:
        img.convert('RGB').save(out)
    return img


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'all'
    os.makedirs(sc.WORK_DIR, exist_ok=True)
    if cmd == 'all':
        ids = char_ids()
        contact(ids, 2, os.path.join(sc.TOOLS_DIR, 'preview_all.png'))
        groups = {}
        for cid in ids:
            g = 'npc' if cid.startswith('npc_') else 'chars'
            groups.setdefault(g, []).append(cid)
        for g, lst in groups.items():
            for k in range(0, len(lst), 5):
                contact(lst[k:k + 5], 2, os.path.join(sc.WORK_DIR, 'contact_%s_%d.png' % (g, k // 5)))
        print('ok', len(ids))
    elif cmd == 'anim':
        cid, an = sys.argv[2], sys.argv[3]
        scale = int(sys.argv[4]) if len(sys.argv) > 4 else 3
        out = sys.argv[5] if len(sys.argv) > 5 else os.path.join(sc.WORK_DIR, 'anim_%s_%s.png' % (cid, an))
        anim_strip(cid, an, scale, out)
        print(out)
    elif cmd == 'heads':
        import heads as hdmod
        cid = sys.argv[2]
        man = load_manifest(cid)
        base = man.get('base', 'jingke')
        anims = sys.argv[3:] or list(man['animations'].keys())
        hm = hdmod.track_all(base, [a for a in anims if a != 'run'])
        tiles = []
        f_small = font(12)
        for an in anims:
            if an == 'run' or an not in man['animations']:
                continue
            for i in range(man['animations'][an]['frames']):
                hd = hm.get('%s:%d' % (an, i))
                fr, _ = get_frame(cid, an, i, man)
                if hd is None:
                    continue
                cx, cy = int(hd['x']), int(hd['y'])
                crop = fr.crop((cx - 22, cy - 22, cx + 22, cy + 18))
                bg = Image.new('RGBA', crop.size, BG + (255,))
                bg.alpha_composite(crop)
                t = bg.resize((crop.size[0] * 5, crop.size[1] * 5), Image.NEAREST)
                d = ImageDraw.Draw(t)
                d.text((3, 2), '%s%d a%d f%d' % (an, i, hd['angle'], hd['flip']), fill=(255, 255, 255, 255), font=f_small)
                tiles.append(t)
        cols = 10
        tw, th = tiles[0].size
        img = Image.new('RGBA', (cols * (tw + 2), ((len(tiles) + cols - 1) // cols) * (th + 2)), (50, 50, 50, 255))
        for j, t in enumerate(tiles):
            img.paste(t, ((j % cols) * (tw + 2), (j // cols) * (th + 2)))
        out = os.path.join(sc.WORK_DIR, 'heads_%s.png' % cid)
        img.convert('RGB').save(out)
        print(out, len(tiles))
    elif cmd == 'contact':
        ids = sys.argv[2].split(',')
        out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(sc.WORK_DIR, 'contact_sel.png')
        contact(ids, int(sys.argv[4]) if len(sys.argv) > 4 else 2, out)
        print(out)
