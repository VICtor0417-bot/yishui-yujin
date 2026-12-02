"""Head tracking for the jingke-based sheets.

A class-map template of Jing Ke's head (idle frame 0: dark hair mass + skin
face patch) is matched against every frame over translation, rotation and
horizontal flip (the head is sometimes turned). The result gives, per frame,
the skull centre, the rotation and whether the face looks left or right, so
hats / crowns can be pasted consistently.
"""
import math
import json
import os
import numpy as np
import sprite_core as sc

# template box in jingke_idle frame 0 (cell coords)
TPL_FRAME = ('idle', 0)
TPL_BOX = (135, 48, 151, 65)        # x0, y0, x1, y1 (exclusive)
TPL_ORIGIN = (143.0, 56.0)          # skull centre in that frame (integer -> integer offsets)
# In idle 0 the face looks LEFT (skin on the left of the hair mass).
TPL_FACING = -1

_tpl = None


def _template():
    global _tpl
    if _tpl is not None:
        return _tpl
    man = sc.base_manifest('jingke')
    a = man['animations'][TPL_FRAME[0]]
    sheet = sc.load_rgba(sc.res_to_abs(a['file']))
    x0, y0 = sc.cell_origin(TPL_FRAME[1], a['columns'])
    cell = sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W]
    reg = sc.classify(cell, 'jingke')
    pts = []
    bx0, by0, bx1, by1 = TPL_BOX
    for y in range(by0, by1):
        for x in range(bx0, bx1):
            r = reg[y, x]
            if cell[y, x, 3] == 0:
                continue
            if r == sc.SKIN:
                pts.append((x - TPL_ORIGIN[0], y - TPL_ORIGIN[1], 1))
            elif r == sc.DARK:
                pts.append((x - TPL_ORIGIN[0], y - TPL_ORIGIN[1], 2))
    # negative samples: transparent pixels just around the head top (helps lock the skull top)
    for y in range(by0 - 3, by0 + 4):
        for x in range(bx0, bx1):
            if cell[y, x, 3] == 0:
                pts.append((x - TPL_ORIGIN[0], y - TPL_ORIGIN[1], 0))
    _tpl = np.array(pts, dtype=np.float64)
    return _tpl


def track_head(cell, reg, angles=(-40, -30, -20, -10, 0, 10, 20, 30, 40)):
    """Return dict(x, y, angle_deg, flip, score) of the best template match."""
    tpl = _template()
    h, w = reg.shape
    skin = reg == sc.SKIN
    if not skin.any():
        return None
    # candidate origins near skin pixels
    cand = sc.dilate(skin, 6)
    cys, cxs = np.nonzero(cand)
    cls = np.zeros((h, w), dtype=np.int8)       # 0 transparent, 1 skin, 2 dark, 3 other
    alpha = cell[..., 3] > 0
    cls[alpha] = 3
    cls[skin] = 1
    cls[(reg == sc.DARK) & alpha] = 2
    best = None
    tx, ty, tc = tpl[:, 0], tpl[:, 1], tpl[:, 2].astype(np.int64)
    # score matrix [template class][frame class]
    W = np.array([
        # frame: transp, skin, dark, other
        [0.6, -0.6, -0.8, -0.8],     # template transparent (above head)
        [-2.0, 3.0, -0.5, -1.0],     # template skin
        [-1.2, -0.3, 1.2, -0.4],     # template dark
    ])
    for flip in (1, -1):
        for ang in angles:
            a = math.radians(ang)
            ca, sa = math.cos(a), math.sin(a)
            fx = tx * flip
            rx = fx * ca - ty * sa
            ry = fx * sa + ty * ca
            px = np.floor(cxs[:, None] + rx[None, :] + 0.5).astype(np.int64)
            py = np.floor(cys[:, None] + ry[None, :] + 0.5).astype(np.int64)
            inside = (px >= 0) & (px < w) & (py >= 0) & (py < h)
            fcls = np.zeros(px.shape, dtype=np.int64)
            fcls[inside] = cls[py[inside], px[inside]]
            sc_ = W[tc[None, :], fcls].sum(1) - 0.02 * abs(ang)
            k = int(np.argmax(sc_))
            if best is None or sc_[k] > best['score']:
                best = {'x': float(cxs[k]), 'y': float(cys[k]), 'angle': float(ang), 'flip': flip, 'score': float(sc_[k])}
    if best is not None:
        # facing in this frame: template faces left; flip=-1 mirrors it
        best['facing'] = TPL_FACING * best['flip']
    return best


def head_points(hd):
    """Useful points in cell coords from a head match."""
    a = math.radians(hd['angle'])
    ca, sa = math.cos(a), math.sin(a)

    def tr(dx, dy):
        fx = dx * hd['flip']
        return (hd['x'] + fx * ca - dy * sa, hd['y'] + fx * sa + dy * ca)
    return {'centre': (hd['x'], hd['y']), 'top': tr(0, -6), 'up': (math.sin(a), -math.cos(a))}


OVERRIDES_PATH = sc.TOOLS_DIR + '/head_overrides.json'


def load_overrides():
    if os.path.exists(OVERRIDES_PATH):
        with open(OVERRIDES_PATH, encoding='utf-8') as f:
            return json.load(f)
    return {}


def track_all(base='jingke', anims=None):
    """Track heads for every frame; applies manual overrides
    {"anim:index": {"x":..,"y":..,"angle":..,"flip":..}}."""
    man = sc.base_manifest(base)
    pal = sc.core_palette(base)
    ov = load_overrides()
    out = {}
    for name, a in man['animations'].items():
        if anims and name not in anims:
            continue
        sheet = sc.load_rgba(sc.res_to_abs(a['file']))
        for i in range(a['frames']):
            x0, y0 = sc.cell_origin(i, a['columns'])
            cell = sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W].copy()
            if base == 'jingke' and name == 'run':
                cell = sc.snap_to_palette(cell, pal)
            reg = sc.classify(cell, base)
            hd = track_head(cell, reg)
            key = '%s:%d' % (name, i)
            if key in ov and hd is not None:
                hd.update(ov[key])
                hd['facing'] = TPL_FACING * hd['flip']
                hd['override'] = True
            out[key] = hd
    return out

