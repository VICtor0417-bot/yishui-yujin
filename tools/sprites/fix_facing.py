"""Mirror the animation cells that were drawn facing LEFT so every frame faces RIGHT.

The source sheets in assets/松岸演武 have two problems:
  * jingke   idle + guard : whole animation faces left (sword points backwards)
  * qinwuyang light 6..9  : the thrust itself goes to the left
Every recoloured sheet in assets/characters/<id>/ inherits them.

The script mirrors those cells around the feet centre (so the body does not
jump) and records what it did in _work/facing_fixed.json, so running it twice
is harmless. Originals are copied to _work/facing_backup/ first.

Run after build_characters.py:   python -I tools/sprites/fix_facing.py
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
WORK = os.path.join(HERE, '_work')
MARK = os.path.join(WORK, 'facing_fixed.json')
BACK = os.path.join(WORK, 'facing_backup')
CW, CH = 288, 144

# base -> {anim: frames or None (= all)}
RULES = {
    'jingke': {'idle': None, 'guard': None, 'guard_unarmed': None},
    'qinwuyang': {'light': [6, 7, 8, 9]},
}


def res(path, cid):
    if path.startswith('res://'):
        return os.path.join(ROOT, path[6:].replace('/', os.sep))
    return os.path.join(ROOT, 'assets', 'characters', cid, path)


def feet_centre(cell):
    a = cell[112:130, :, 3] > 40
    xs = np.where(a.any(axis=0))[0]
    if len(xs) == 0:
        a = cell[:, :, 3] > 40
        xs = np.where(a.any(axis=0))[0]
    if len(xs) == 0:
        return 140.0
    return (xs.min() + xs.max()) / 2.0


def mirror(cell, c):
    out = np.zeros_like(cell)
    flipped = cell[:, ::-1]
    shift = int(round(2 * c - (CW - 1)))
    if shift >= 0:
        out[:, shift:] = flipped[:, :CW - shift] if shift else flipped
    else:
        out[:, :CW + shift] = flipped[:, -shift:]
    return out


def fix_sheet(path, cols, total, frames, done):
    key = os.path.relpath(path, ROOT).replace(os.sep, '/')
    if not os.path.exists(path):
        return
    im = np.array(Image.open(path).convert('RGBA'))
    n = min(total, (im.shape[1] // CW) * (im.shape[0] // CH))
    idx = list(range(n)) if frames is None else [i for i in frames if i < n]
    tag = ','.join(map(str, idx))
    if done.get(key) == tag:
        return
    if key in done:
        print('skip (already fixed with other frames):', key)
        return
    os.makedirs(BACK, exist_ok=True)
    shutil.copy2(path, os.path.join(BACK, key.replace('/', '__')))
    c = None
    for i in idx:
        x0, y0 = (i % cols) * CW, (i // cols) * CH
        cell = im[y0:y0 + CH, x0:x0 + CW].copy()
        if c is None:
            c = feet_centre(cell)
        im[y0:y0 + CH, x0:x0 + CW] = mirror(cell, c)
    Image.fromarray(im).save(path)
    done[key] = tag
    print('mirrored', key, 'frames', tag)


def main():
    done = {}
    if os.path.exists(MARK):
        with open(MARK, encoding='utf-8') as f:
            done = json.load(f)
    cdir = os.path.join(ROOT, 'assets', 'characters')
    for cid in sorted(os.listdir(cdir)):
        mp = os.path.join(cdir, cid, 'sprite.json')
        if not os.path.exists(mp):
            continue
        with open(mp, encoding='utf-8') as f:
            man = json.load(f)
        base = man.get('base') or cid
        rules = RULES.get(base)
        if not rules:
            continue
        for anim, frames in rules.items():
            a = man.get('animations', {}).get(anim)
            if not a:
                continue
            start = int(a.get('start', 0))
            total = start + int(a['frames'])
            fr = None if frames is None else frames
            if fr is None and start:
                fr = list(range(start, total))
            fix_sheet(res(a['file'], cid), int(a['columns']), max(total, 1), fr, done)
    with open(MARK, 'w', encoding='utf-8') as f:
        json.dump(done, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    sys.exit(main())
