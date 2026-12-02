"""Wounded Jing Ke: idle + limp sheets built from the 「负伤归渡」 pose of the
character sheet (易水余烬 角色设定 v10, pose 12).

Outputs (assets/美术素材/主角/):
  jingke_wounded_idle.png / jingke_wounded_walk.png              dagger in hand
  jingke_wounded_idle_unarmed.png / jingke_wounded_walk_unarmed.png
and registers idle_wounded / move_wounded (+ _unarmed) in jingke/sprite.json.

Run:  python -I tools/sprites/build_wounded.py
"""
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc  # noqa: E402

SHEET = 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026-11-21_易水余烬_高清场景与双人设定_v10/角色/2026-11-21_荆轲_三视图与八个剧情动作_v10.png'
OUT = sc.ROOT + '/assets/美术素材/主角'
CW, CH = 288, 144
ANCHOR_X, FEET_Y = 140, 126
TARGET_H = 76
OUTLINE = (30, 22, 24, 255)


def cut_pose():
    im = Image.open(SHEET).convert('RGB')
    w, h = im.size
    c = np.array(im.crop((int(w * 0.775), int(h * 0.70), int(w * 0.915), int(h * 0.93)))).astype(np.int32)
    c = c[:905]  # drop the ground rule
    H, W = c.shape[:2]
    bg = c[2, 2]
    near = (np.abs(c - bg).sum(axis=2) < 34)
    seen = np.zeros((H, W), bool)
    q = deque()
    for x in range(W):
        for y in (0, H - 1):
            if near[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    for y in range(H):
        for x in (0, W - 1):
            if near[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < H and 0 <= nx < W and near[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                q.append((ny, nx))
    alpha = (~seen)
    ys, xs = np.where(alpha)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    rgba = np.dstack([c[y0:y1, x0:x1].astype(np.float64), alpha[y0:y1, x0:x1].astype(np.float64) * 255.0])
    return rgba


def downscale(rgba):
    H, W = rgba.shape[:2]
    k = TARGET_H / float(H)
    nw, nh = max(1, int(round(W * k))), TARGET_H
    a = rgba[:, :, 3:4] / 255.0
    pm = Image.fromarray(np.dstack([rgba[:, :, :3] * a, rgba[:, :, 3:4]]).clip(0, 255).astype(np.uint8), 'RGBA')
    sm = np.array(pm.resize((nw, nh), Image.BOX)).astype(np.float64)
    al = sm[:, :, 3] / 255.0
    out = np.zeros((nh, nw, 4), np.uint8)
    ok = al > 0.5
    rgb = np.zeros((nh, nw, 3))
    rgb[ok] = sm[:, :, :3][ok] / al[ok][:, None]
    out[:, :, :3] = rgb.clip(0, 255).astype(np.uint8)
    out[:, :, 3] = np.where(ok, 255, 0)
    return out


def to_cell(spr):
    cell = np.zeros((CH, CW, 4), np.uint8)
    h, w = spr.shape[:2]
    feet = np.where(spr[h - 6:, :, 3].any(axis=0))[0]
    fc = int(round((feet.min() + feet.max()) / 2.0)) if len(feet) else w // 2
    x0 = ANCHOR_X - fc
    y0 = FEET_Y - h
    cell[y0:y0 + h, x0:x0 + w] = spr
    return cell


def outline(cell):
    m = cell[:, :, 3] > 0
    d = sc.dilate(m, 1) & ~m
    out = cell.copy()
    out[d] = OUTLINE
    return out


def bbox(cell):
    ys, xs = np.where(cell[:, :, 3] > 0)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def paste(dst, src_cell, mask, dx, dy):
    ys, xs = np.where(mask)
    ny, nx = ys + dy, xs + dx
    ok = (ny >= 0) & (ny < CH) & (nx >= 0) & (nx < CW)
    dst[ny[ok], nx[ok]] = src_cell[ys[ok], xs[ok]]


def pose(cell, body=(0, 0), back=(0, 0), front=(0, 0), squash=0):
    """Re-assemble the figure: legs below the robe hem move on their own."""
    x0, y0, x1, y1 = bbox(cell)
    h = y1 - y0
    hem = y1 - int(round(h * 0.17))
    mid = ANCHOR_X
    a = cell[:, :, 3] > 0
    yy, xx = np.mgrid[0:CH, 0:CW]
    legs = a & (yy >= hem)
    out = np.zeros_like(cell)
    paste(out, cell, legs & (xx < mid), back[0], back[1])
    paste(out, cell, legs & (xx >= mid), front[0], front[1])
    up = a & (yy < hem)
    if squash:
        waist = y0 + int(h * 0.5)
        paste(out, cell, up & (yy >= waist), body[0], body[1])
        paste(out, cell, up & (yy < waist), body[0], body[1] + squash)
    else:
        paste(out, cell, up, body[0], body[1])
    return out


def add_dagger(cell):
    """A short dagger held point-down in the hanging hand."""
    x0, y0, x1, y1 = bbox(cell)
    h = y1 - y0
    w = x1 - x0
    hx = x0 + int(round(w * 0.86))
    hy = y0 + int(round(h * 0.665))
    out = cell.copy()
    blade = [(214, 220, 224, 255), (170, 180, 190, 255)]
    pts = []
    for i in range(9):
        pts.append((hx + int(round(i * 0.34)), hy + 1 + i))
    for i, (x, y) in enumerate(pts):
        if 0 <= x < CW - 1 and 0 <= y < CH:
            out[y, x] = blade[0]
            if i < 7:
                out[y, x - 1] = blade[1]
    out[hy, hx - 2:hx + 2] = (196, 150, 60, 255)   # guard
    out[hy - 1, hx - 1:hx + 1] = (70, 44, 34, 255)  # grip above the fist
    return out


def sheet(frames, path):
    arr = np.zeros((CH, CW * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        arr[:, i * CW:(i + 1) * CW] = outline(f)
    sc.save_rgba(arr, path)


def main():
    base = sc.snap_to_palette(to_cell(downscale(cut_pose())), sc.core_palette('jingke'))
    for tag, cell in (('_unarmed', base), ('', add_dagger(base))):
        idle = [pose(cell), pose(cell, squash=1), pose(cell, squash=1), pose(cell)]
        walk = [
            pose(cell),
            pose(cell, body=(0, -1), back=(2, -2)),
            pose(cell, body=(1, 1), back=(4, 0)),
            pose(cell, body=(1, 1), back=(4, 0), front=(-2, -1)),
            pose(cell, body=(0, 0), back=(2, 0), front=(-3, 0)),
            pose(cell, body=(0, 0), back=(1, 0), front=(-1, 0)),
        ]
        sheet(idle, OUT + '/jingke_wounded_idle%s.png' % tag)
        sheet(walk, OUT + '/jingke_wounded_walk%s.png' % tag)
    mp = sc.CHAR_DIR + '/jingke/sprite.json'
    with open(mp, encoding='utf-8') as f:
        man = json.load(f)
    an = man['animations']
    for tag in ('', '_unarmed'):
        an['idle_wounded' + tag] = {'file': 'res://assets/美术素材/主角/jingke_wounded_idle%s.png' % tag,
                                    'columns': 4, 'frames': 4, 'fps': 2.5, 'loop': True}
        an['move_wounded' + tag] = {'file': 'res://assets/美术素材/主角/jingke_wounded_walk%s.png' % tag,
                                    'columns': 6, 'frames': 6, 'fps': 7, 'loop': True}
    with open(mp, 'w', encoding='utf-8') as f:
        json.dump(man, f, ensure_ascii=False, indent=2)
    print('wounded sheets written')


if __name__ == '__main__':
    main()
