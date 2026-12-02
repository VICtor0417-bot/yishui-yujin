"""Upscale the opus NPC sheets (48x44 cells, ~24 px figures) with Scale3x
into res://assets/characters/npc_*/ (144x132 cells, anchor [66,123]).

Run:  python -I tools/sprites/build_npcs.py [id ...]
"""
import os
import sys
import json
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc

OPUS = 'F:/GPT/TAFA-IPA/黑客松游戏demo/opus/01_角色/市民与NPC'

NPCS = {
    'npc_farmer': ('燕地农夫', '农夫'),
    'npc_mourner': ('白衣送行者', '送行者'),
    'npc_boatman': ('撑船艄公', '艄公'),
    'npc_woman': ('妇人', '妇人'),
    'npc_child': ('孩童', '孩童'),
    'npc_elder': ('老者', '老者'),
    'npc_merchant': ('市井商贩', '商贩'),
    'npc_qin_soldier': ('秦军步卒', '秦兵'),
    'npc_qin_guard': ('秦宫郎卫(执戈)', '秦宫郎卫'),
    'npc_qin_official': ('秦廷官吏', '秦廷官吏'),
}

SCALE = 3
SRC_CELL = (48, 44)
PIVOT = (22, 41)
CELL = (SRC_CELL[0] * SCALE, SRC_CELL[1] * SCALE)
ANCHOR = [PIVOT[0] * SCALE, PIVOT[1] * SCALE]


def scale3x(img):
    """AdvMAME3x / Scale3x on an RGBA uint8 array. Transparent pixels are
    normalised so they all compare equal."""
    a = img.copy()
    a[a[..., 3] == 0] = 0
    h, w = a.shape[:2]
    key = (a[..., 0].astype(np.int64) << 24) | (a[..., 1].astype(np.int64) << 16) | \
          (a[..., 2].astype(np.int64) << 8) | a[..., 3].astype(np.int64)
    p = np.pad(key, 1, mode='edge')
    A = p[0:h, 0:w]; B = p[0:h, 1:w + 1]; C = p[0:h, 2:w + 2]
    D = p[1:h + 1, 0:w]; E = p[1:h + 1, 1:w + 1]; F = p[1:h + 1, 2:w + 2]
    G = p[2:h + 2, 0:w]; H = p[2:h + 2, 1:w + 1]; I = p[2:h + 2, 2:w + 2]
    c_db = (D == B) & (D != H) & (B != F)
    c_bf = (B == F) & (B != D) & (F != H)
    c_dh = (D == H) & (D != B) & (H != F)
    c_hf = (H == F) & (D != H) & (B != F)
    E0 = np.where(c_db, D, E)
    E1 = np.where((c_db & (E != C)) | (c_bf & (E != A)), B, E)
    E2 = np.where(c_bf, F, E)
    E3 = np.where((c_db & (E != G)) | (c_dh & (E != A)), D, E)
    E4 = E
    E5 = np.where((c_bf & (E != I)) | (c_hf & (E != C)), F, E)
    E6 = np.where(c_dh, D, E)
    E7 = np.where((c_dh & (E != I)) | (c_hf & (E != G)), H, E)
    E8 = np.where(c_hf, F, E)
    out = np.zeros((h * 3, w * 3), dtype=np.int64)
    blocks = [[E0, E1, E2], [E3, E4, E5], [E6, E7, E8]]
    for j in range(3):
        for i in range(3):
            out[j::3, i::3] = blocks[j][i]
    res = np.zeros((h * 3, w * 3, 4), dtype=np.uint8)
    res[..., 0] = (out >> 24) & 255
    res[..., 1] = (out >> 16) & 255
    res[..., 2] = (out >> 8) & 255
    res[..., 3] = out & 255
    return res


def anim_name(n):
    return 'move' if n in ('walk', 'patrol') else n


def build(cid):
    folder, disp = NPCS[cid]
    src_png = os.path.join(OPUS, folder, folder + '_精灵表.png')
    src_json = os.path.join(OPUS, folder, folder + '_精灵表.json')
    with open(src_json, encoding='utf-8') as f:
        meta = json.load(f)
    sheet = np.array(Image.open(src_png).convert('RGBA'))
    out_dir = os.path.join(sc.CHAR_DIR, cid)
    os.makedirs(out_dir, exist_ok=True)
    anims = {}
    first_cells = {}
    for an in meta['animations']:
        name = anim_name(an['name'])
        frames = []
        for (x, y, w, h) in an['rects']:
            cell = np.zeros((SRC_CELL[1], SRC_CELL[0], 4), np.uint8)
            sub = sheet[y:y + h, x:x + w]
            cell[:sub.shape[0], :sub.shape[1]] = sub
            frames.append(scale3x(cell))
        n = len(frames)
        out = np.zeros((CELL[1], CELL[0] * n, 4), np.uint8)
        for i, fr in enumerate(frames):
            out[:, i * CELL[0]:(i + 1) * CELL[0]] = fr
        sc.save_rgba(out, os.path.join(out_dir, name + '.png'))
        fps = max(1, int(round(1000.0 / float(an.get('frame_ms', 125)))))
        anims[name] = {'file': name + '.png', 'columns': n, 'frames': n, 'fps': fps, 'loop': bool(an.get('loop', True))}
        first_cells[name] = frames[0]
    if 'idle' not in anims:
        # e.g. the boatman only has "pole": provide a calm idle from its frames
        src = next(iter(anims.keys()))
        a = dict(anims[src])
        a['fps'] = max(1, a['fps'] // 2)
        a['loop'] = True
        anims = dict([('idle', a)] + list(anims.items()))
        first_cells['idle'] = first_cells[src]
    order = ['idle', 'move'] + [k for k in anims if k not in ('idle', 'move')]
    anims = {k: anims[k] for k in order if k in anims}
    idle0 = first_cells['idle']
    al = idle0[..., 3] > 0
    ys, xs = np.nonzero(al)
    top = int(ys.min())
    head_height = ANCHOR[1] - top + 1
    # portrait: 32x32 around the head (topmost opaque rows near the body centre), 2x
    band = al[top:top + 12]
    bx = np.nonzero(band.any(0))[0]
    hx = int(round((bx.min() + bx.max()) / 2.0)) if len(bx) else ANCHOR[0]
    x0, y0 = hx - 16, top - 4
    pad = np.zeros((CELL[1] + 64, CELL[0] + 64, 4), np.uint8)
    pad[32:32 + CELL[1], 32:32 + CELL[0]] = idle0
    crop = pad[y0 + 32:y0 + 64, x0 + 32:x0 + 64]
    portrait = np.repeat(np.repeat(crop, 2, 0), 2, 1)
    sc.save_rgba(portrait, os.path.join(out_dir, 'portrait.png'))
    manifest = {
        'id': cid,
        'display_name': disp,
        'frame_size': [CELL[0], CELL[1]],
        'anchor': ANCHOR,
        'scale': 1.55,
        'head_height': head_height,
        'filter': 'nearest',
        'portrait': 'portrait.png',
        'source': 'opus/' + folder + ' (Scale3x)',
        'animations': anims,
    }
    import build_characters as bc
    with open(os.path.join(out_dir, 'sprite.json'), 'w', encoding='utf-8') as f:
        f.write(bc.json_dump(manifest))
    print('built', cid, list(anims.keys()), 'head_height', head_height)


if __name__ == '__main__':
    ids = sys.argv[1:] or list(NPCS.keys())
    for cid in ids:
        build(cid)
