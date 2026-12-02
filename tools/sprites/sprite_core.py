"""Core helpers for the programmatic character recolors.

Source sheets: res://assets/松岸演武/{jingke,qinwuyang}_*.png (288x144 cells,
feet at cell y=126, binary alpha, shared ~64 colour master palette).

Pipeline per frame:
  1. snap colours to the base's core palette (only needed for jingke_run,
     which is a smeared, non-palettised sheet)
  2. classify every opaque pixel into a region (skin, robe, sash, ...) from a
     colour -> candidate-regions table; ambiguous colours are resolved by a
     neighbourhood vote among confident pixels
  3. weapon line detection (Hough) to separate the blade / staff from the
     cloth colours it shares
  4. remap each region through a designed colour ramp by luminance
Everything is deterministic numpy; no Godot involved.
"""
import os
import json
import math
import numpy as np
from PIL import Image

ROOT = 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject'
SRC_DIR = ROOT + '/assets/松岸演武'
CHAR_DIR = ROOT + '/assets/characters'
PROPS_DIR = ROOT + '/assets/props'
TOOLS_DIR = ROOT + '/tools/sprites'
WORK_DIR = TOOLS_DIR + '/_work'

CELL_W, CELL_H = 288, 144
FEET_Y = 126

# ---------------------------------------------------------------- regions
T, DARK, SKIN, ROBE, SASH, INNER, NAVY, BLADE, GOLD, JERKIN, CAPE, PANTS, STAFF, WRAPS, BOOTS, HAIRC, KEEP = range(17)
REGION_NAMES = ['T', 'DARK', 'SKIN', 'ROBE', 'SASH', 'INNER', 'NAVY', 'BLADE', 'GOLD', 'JERKIN', 'CAPE',
                'PANTS', 'STAFF', 'WRAPS', 'BOOTS', 'HAIRC', 'KEEP']
REGION_DEBUG = {
    T: (0, 0, 0), DARK: (40, 40, 40), SKIN: (255, 170, 120), ROBE: (235, 225, 200), SASH: (220, 30, 30),
    INNER: (0, 160, 170), NAVY: (40, 60, 160), BLADE: (180, 220, 255), GOLD: (255, 210, 0),
    JERKIN: (150, 100, 40), CAPE: (200, 0, 90), PANTS: (60, 60, 200), STAFF: (0, 255, 0),
    WRAPS: (230, 230, 150), BOOTS: (110, 70, 40), HAIRC: (120, 0, 160), KEEP: (255, 255, 255),
}

# colour -> candidate regions (first = default). Built from the per-colour
# usage diagnostics (tools/sprites/_work/diag_*.png).
JK_TABLE = {
    # beige robe ramp (also leg wraps)
    'f5d6b5': [ROBE], 'e8c5a5': [ROBE], 'e9b89b': [ROBE], 'ceb083': [ROBE], 'cda88b': [ROBE],
    'c79871': [ROBE], 'bc8b68': [ROBE], 'a9846b': [ROBE], 'a17b62': [ROBE], '9d7b66': [ROBE],
    '8c6752': [ROBE], '6b4438': [ROBE],
    # skin
    'f8a668': [SKIN], 'f5aa76': [SKIN], 'f19a60': [SKIN], 'de864f': [SKIN], 'bb7045': [SKIN],
    'a77148': [SKIN, ROBE, SASH], '935537': [SKIN, ROBE, SASH],
    # red sash (+ hair ribbon)
    'c63b27': [SASH], 'b24230': [SASH], '97382b': [SASH], '96382e': [SASH], '782b24': [SASH],
    '592523': [SASH], '411a18': [SASH, DARK], '904043': [SASH],
    # teal inner garment / trousers
    '3d5568': [INNER], '334c52': [INNER], '24343b': [INNER], '1b2e34': [INNER], '444e58': [INNER],
    '648272': [INNER],
    # navy scabbard / shoes
    '2e2b3c': [NAVY], '252632': [NAVY], '444152': [NAVY], '423b42': [NAVY, BLADE],
    # blade
    'ddcfd3': [BLADE], 'c3b2ba': [BLADE], 'a28d9a': [BLADE], '928786': [BLADE], '76626d': [BLADE],
    'dadada': [BLADE], '57505a': [BLADE, NAVY], '57454f': [BLADE, NAVY], '503f43': [BLADE, NAVY],
    # gold fittings (also used as skin shading next to the face)
    'f7b96c': [GOLD, SKIN], 'e5aa49': [GOLD, SKIN], 'd9a361': [GOLD, SKIN], 'd19942': [GOLD, SKIN],
    'b2743b': [GOLD, SKIN], 'af682d': [GOLD, SKIN], 'ad6c30': [GOLD, SKIN], '985a24': [GOLD, SKIN],
    '7f4c27': [GOLD, ROBE], '7b552b': [ROBE, GOLD], '603d22': [GOLD, DARK, SASH],
    # outline / hair
    '201619': [DARK], '241b1b': [DARK], '2f1e1c': [DARK], '432a27': [DARK], '573831': [DARK],
    '503733': [DARK], '201f24': [DARK, NAVY],
}

QW_TABLE = {
    '201619': [DARK], '432a27': [DARK], '2f1e1c': [DARK], '241b1b': [DARK], '201f24': [DARK, PANTS],
    # cape + chest strap
    '592523': [CAPE], '782b24': [CAPE], '411a18': [CAPE, DARK], '96382e': [CAPE], '97382b': [CAPE],
    '904043': [CAPE], 'b24230': [CAPE], 'c63b27': [CAPE],
    # jerkin
    '7f4c27': [JERKIN], '985a24': [JERKIN, STAFF], '603d22': [JERKIN], '7b552b': [JERKIN],
    # trousers
    '2e2b3c': [PANTS], '423b42': [PANTS], '252632': [PANTS], '503f43': [PANTS], '57505a': [PANTS],
    '444152': [PANTS], '57454f': [PANTS], '76626d': [PANTS], '24343b': [PANTS], '1b2e34': [PANTS],
    '334c52': [PANTS], '444e58': [PANTS], '648272': [PANTS],
    # skin
    'f19a60': [SKIN], 'de864f': [SKIN], 'bb7045': [SKIN], 'f8a668': [SKIN], 'f5aa76': [SKIN],
    'a77148': [SKIN, STAFF, JERKIN], '935537': [STAFF, SKIN, JERKIN],
    # staff (wood) + belt buckle
    'e5aa49': [STAFF, GOLD], 'd19942': [STAFF, GOLD], 'd9a361': [STAFF, GOLD], 'f7b96c': [STAFF, GOLD],
    'b2743b': [STAFF, GOLD, JERKIN], 'ad6c30': [STAFF, GOLD, JERKIN], 'af682d': [STAFF, GOLD, JERKIN],
    # leg wraps
    '8c6752': [WRAPS], 'a9846b': [WRAPS], 'bc8b68': [WRAPS], 'a17b62': [WRAPS], '9d7b66': [WRAPS],
    'c79871': [WRAPS], 'cda88b': [WRAPS], 'e9b89b': [WRAPS], 'e8c5a5': [WRAPS], 'ceb083': [WRAPS],
    'f5d6b5': [WRAPS], '928786': [WRAPS], 'c3b2ba': [WRAPS], 'a28d9a': [WRAPS], 'ddcfd3': [WRAPS],
    'dadada': [WRAPS],
    # boots / leather
    '6b4438': [BOOTS], '573831': [BOOTS, DARK], '503733': [BOOTS, DARK],
    '3d5568': [PANTS],
}

BASE_TABLES = {'jingke': JK_TABLE, 'qinwuyang': QW_TABLE}
BASE_ANCHOR = {'jingke': [140, 126], 'qinwuyang': [150, 126]}
WEAPON_REGION = {'jingke': BLADE, 'qinwuyang': STAFF}


def hex_to_rgb(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_to_hex(c):
    return '%02x%02x%02x' % (int(c[0]), int(c[1]), int(c[2]))


def lum(rgb):
    rgb = np.asarray(rgb, dtype=np.float32)
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


# ---------------------------------------------------------------- colour space
def srgb_to_lab(rgb):
    """rgb uint8/float array (...,3) -> Lab float array."""
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T
    xyz = xyz / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16.0 / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    a = 500.0 * (f[..., 0] - f[..., 1])
    b = 200.0 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def lab_to_srgb(lab):
    lab = np.asarray(lab, dtype=np.float64)
    fy = (lab[..., 0] + 16.0) / 116.0
    fx = fy + lab[..., 1] / 500.0
    fz = fy - lab[..., 2] / 200.0
    def finv(t):
        return np.where(t ** 3 > 0.008856, t ** 3, (t - 16.0 / 116.0) / 7.787)
    xyz = np.stack([finv(fx), finv(fy), finv(fz)], axis=-1) * np.array([0.95047, 1.0, 1.08883])
    m = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]])
    c = xyz @ m.T
    c = np.clip(c, 0, 1)
    c = np.where(c <= 0.0031308, 12.92 * c, 1.055 * np.power(c, 1 / 2.4) - 0.055)
    return np.clip(np.round(c * 255.0), 0, 255).astype(np.uint8)


# ---------------------------------------------------------------- manifests / sheets
def base_manifest(base):
    with open(CHAR_DIR + '/' + base + '/sprite.json', encoding='utf-8') as f:
        return json.load(f)


def res_to_abs(p):
    if p.startswith('res://'):
        return ROOT + '/' + p[len('res://'):]
    return p


def load_rgba(path):
    return np.array(Image.open(path).convert('RGBA'))


def save_rgba(arr, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(arr.astype(np.uint8), 'RGBA').save(path, optimize=True)


def cell_origin(i, cols):
    return (i % cols) * CELL_W, (i // cols) * CELL_H


_core_palette_cache = {}


def core_palette(base):
    """Palette colours (count>=30) of a base, computed from all sheets except the
    smeared jingke_run sheet."""
    if base in _core_palette_cache:
        return _core_palette_cache[base]
    man = base_manifest(base)
    counts = {}
    for name, a in man['animations'].items():
        if name in ('run', 'move', 'idle_calm', 'idle_carry', 'move_carry'):
            continue
        arr = load_rgba(res_to_abs(a['file']))
        px = arr[arr[..., 3] > 0][:, :3]
        cols, cnt = np.unique(px, axis=0, return_counts=True)
        for c, n in zip(cols, cnt):
            k = rgb_to_hex(c)
            counts[k] = counts.get(k, 0) + int(n)
    pal = [k for k, n in sorted(counts.items(), key=lambda kv: -kv[1]) if n >= 30]
    _core_palette_cache[base] = pal
    return pal


def snap_to_palette(cell, palette_hex):
    """Snap every opaque pixel to the nearest palette colour (Lab distance)."""
    out = cell.copy()
    mask = out[..., 3] > 0
    if not mask.any():
        return out
    pal_rgb = np.array([hex_to_rgb(h) for h in palette_hex], dtype=np.float64)
    pal_lab = srgb_to_lab(pal_rgb)
    px = out[mask][:, :3].astype(np.float64)
    lab = srgb_to_lab(px)
    d = ((lab[:, None, :] - pal_lab[None, :, :]) ** 2).sum(-1)
    idx = d.argmin(1)
    out[mask, :3] = pal_rgb[idx].astype(np.uint8)
    out[..., 3] = np.where(mask, 255, 0)
    return out


# ---------------------------------------------------------------- morphology helpers
def shift(mask, dx, dy, fill=False):
    h, w = mask.shape
    out = np.full_like(mask, fill)
    xs0, xs1 = max(0, -dx), min(w, w - dx)
    ys0, ys1 = max(0, -dy), min(h, h - dy)
    out[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = mask[ys0:ys1, xs0:xs1]
    return out


def dilate(mask, r=1):
    out = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx == 0 and dy == 0:
                continue
            out |= shift(mask, dx, dy)
    return out


def erode(mask, r=1):
    out = mask.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx == 0 and dy == 0:
                continue
            out &= shift(mask, dx, dy, fill=False)
    return out


def opening(mask, r=1):
    return dilate(erode(mask, r), r)


def label_components(mask, connectivity=8):
    """Simple BFS connected-component labelling (masks are small)."""
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    n = 0
    ys, xs = np.nonzero(mask)
    if connectivity == 8:
        nb = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
    else:
        nb = [(0, -1), (-1, 0), (1, 0), (0, 1)]
    for y0, x0 in zip(ys, xs):
        if labels[y0, x0]:
            continue
        n += 1
        stack = [(y0, x0)]
        labels[y0, x0] = n
        while stack:
            y, x = stack.pop()
            for dx, dy in nb:
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not labels[yy, xx]:
                    labels[yy, xx] = n
                    stack.append((yy, xx))
    return labels, n


# ---------------------------------------------------------------- classification
def classify(cell, base):
    """Return (region map int array, hex-index map) for an RGBA cell."""
    table = BASE_TABLES[base]
    h, w = cell.shape[:2]
    alpha = cell[..., 3] > 0
    reg = np.zeros((h, w), dtype=np.int32)
    cand_map = {}
    key = (cell[..., 0].astype(np.int64) << 16) | (cell[..., 1].astype(np.int64) << 8) | cell[..., 2].astype(np.int64)
    uniq = np.unique(key[alpha])
    amb = np.zeros((h, w), dtype=bool)
    amb_cands = {}
    for k in uniq:
        hx = '%06x' % int(k)
        cands = table.get(hx)
        if cands is None:
            # unknown colour: nearest known colour's candidates
            rgb = np.array(hex_to_rgb(hx), dtype=np.float64)
            best, bd = None, 1e18
            for kk in table:
                d = ((srgb_to_lab(np.array(hex_to_rgb(kk), dtype=np.float64)) - srgb_to_lab(rgb)) ** 2).sum()
                if d < bd:
                    bd, best = d, kk
            cands = table[best]
        m = (key == k) & alpha
        reg[m] = cands[0]
        if len(cands) > 1:
            amb |= m
            amb_cands[int(k)] = cands
    # resolve ambiguous pixels by weighted vote of confident neighbours
    if amb.any():
        conf = alpha & ~amb
        ys, xs = np.nonzero(amb)
        newreg = reg.copy()
        for y, x in zip(ys, xs):
            cands = amb_cands[int(key[y, x])]
            score = {c: 0.0 for c in cands}
            for r in (1, 2, 3):
                y0, y1 = max(0, y - r), min(h, y + r + 1)
                x0, x1 = max(0, x - r), min(w, x + r + 1)
                sub = reg[y0:y1, x0:x1][conf[y0:y1, x0:x1]]
                for c in cands:
                    score[c] += float((sub == c).sum()) / r
            best = max(cands, key=lambda c: (score[c], -cands.index(c)))
            if score[best] <= 0:
                best = cands[0]
            newreg[y, x] = best
        reg = newreg
    return reg


def hough_line(points, h, w, theta_step=1.0):
    """points: (N,2) array of (x,y). Returns (theta_rad, rho, votes)."""
    if len(points) < 2:
        return None
    thetas = np.deg2rad(np.arange(0.0, 180.0, theta_step))
    cos_t, sin_t = np.cos(thetas), np.sin(thetas)
    xs = points[:, 0].astype(np.float64)
    ys = points[:, 1].astype(np.float64)
    rhos = np.round(xs[:, None] * cos_t[None, :] + ys[:, None] * sin_t[None, :]).astype(np.int64)
    diag = int(math.hypot(h, w)) + 2
    acc = np.zeros((2 * diag + 1, len(thetas)), dtype=np.int64)
    for j in range(len(thetas)):
        np.add.at(acc[:, j], rhos[:, j] + diag, 1)
    # smooth rho by 3 to tolerate 1-px jaggies
    acc_s = acc.copy()
    acc_s[1:-1] += acc[:-2] + acc[2:]
    idx = np.unravel_index(np.argmax(acc_s), acc_s.shape)
    return thetas[idx[1]], float(idx[0] - diag), int(acc_s[idx])


def line_band(theta, rho, h, w, half_width):
    yy, xx = np.mgrid[0:h, 0:w]
    d = xx * math.cos(theta) + yy * math.sin(theta) - rho
    return np.abs(d) <= half_width, d


STAFF_WARM = {'e5aa49', 'd19942', 'd9a361', 'f7b96c', 'b2743b', 'ad6c30', 'af682d', '935537', '985a24',
              '7f4c27', 'a77148', '603d22', '7b552b'}
STAFF_BRIGHT = {'e5aa49', 'd19942', 'd9a361', 'f7b96c', 'b2743b', 'ad6c30', 'af682d'}


def color_mask(cell, hexset):
    key = (cell[..., 0].astype(np.int64) << 16) | (cell[..., 1].astype(np.int64) << 8) | cell[..., 2].astype(np.int64)
    m = np.zeros(key.shape, dtype=bool)
    for hx in hexset:
        m |= key == int(hx, 16)
    return m & (cell[..., 3] > 0)


def detect_weapon(cell, reg, base, min_votes=14):
    """Find the dominant straight weapon line (blade / staff).
    Returns dict(theta, rho, t0, t1, dir, normal) or None."""
    h, w = reg.shape
    wreg = WEAPON_REGION[base]
    if base == 'qinwuyang':
        alpha = cell[..., 3] > 0
        thin = alpha & ~opening(alpha, 2)
        pts_mask = (color_mask(cell, STAFF_WARM) & thin) | color_mask(cell, STAFF_BRIGHT)
    else:
        pts_mask = reg == wreg
    ys, xs = np.nonzero(pts_mask)
    if len(xs) < min_votes:
        return None
    pts = np.stack([xs, ys], axis=1)
    res = hough_line(pts, h, w)
    if res is None:
        return None
    theta, rho, votes = res
    if votes < min_votes:
        return None
    band, d = line_band(theta, rho, h, w, 1.6)
    inl = pts_mask & band
    iy, ix = np.nonzero(inl)
    direction = np.array([-math.sin(theta), math.cos(theta)])  # along the line
    t = ix * direction[0] + iy * direction[1]
    if len(t) < min_votes:
        return None
    # longest run of inliers with gaps <= 7 px (hands may occlude)
    order = np.sort(t)
    runs = []
    s = order[0]
    prev = order[0]
    cnt = 1
    for v in order[1:]:
        if v - prev > 7:
            runs.append((s, prev, cnt))
            s = v
            cnt = 0
        prev = v
        cnt += 1
    runs.append((s, prev, cnt))
    runs.sort(key=lambda r: -r[2])
    t0, t1, n = runs[0]
    # merge other substantial runs that are close (occlusion gaps)
    gap = 34 if base == 'qinwuyang' else 22
    changed = True
    while changed:
        changed = False
        for r in runs[1:]:
            if r[2] >= 3 and (r[0] < t0 or r[1] > t1) and (abs(r[0] - t1) <= gap or abs(t0 - r[1]) <= gap):
                t0, t1 = min(t0, r[0]), max(t1, r[1])
                changed = True
    if t1 - t0 < (16 if base == 'qinwuyang' else 10):
        return None
    return {'theta': theta, 'rho': rho, 't0': float(t0), 't1': float(t1), 'dir': direction,
            'normal': np.array([math.cos(theta), math.sin(theta)]), 'votes': votes}


def thin_mask(alpha, r=1):
    """Pixels that belong to thin structures (removed by an opening)."""
    return alpha & ~opening(alpha, r)


def refine_weapon(cell, reg, base, wl):
    """Re-label cloth-coloured pixels lying on the weapon line outside the body."""
    if wl is None:
        return reg
    h, w = reg.shape
    alpha = cell[..., 3] > 0
    band, d = line_band(wl['theta'], wl['rho'], h, w, 1.3)
    yy, xx = np.mgrid[0:h, 0:w]
    t = xx * wl['dir'][0] + yy * wl['dir'][1]
    seg = band & (t >= wl['t0'] - 1.5) & (t <= wl['t1'] + 1.5)
    thin = thin_mask(alpha, 1) | thin_mask(alpha, 2)
    wreg = WEAPON_REGION[base]
    out = reg.copy()
    if base == 'jingke':
        cloth = (reg == ROBE) | (reg == GOLD) | (reg == NAVY) | (reg == SKIN)
        # robe-coloured pixels on the blade line that are thin -> blade
        sel = seg & thin & cloth & (reg != SKIN)
        out[sel] = wreg
    else:
        warm = color_mask(cell, STAFF_WARM)
        bright = color_mask(cell, STAFF_BRIGHT)
        thin2 = alpha & ~opening(alpha, 2)
        staff = seg & ((warm & thin2) | bright | (thin2 & (reg == CAPE)))
        out[staff] = wreg
    return out


def fix_offline_staff(cell, reg, base, wl):
    """Staff-labelled pixels that are not on the detected staff line."""
    if base != 'qinwuyang':
        return reg
    h, w = reg.shape
    out = reg.copy()
    on = np.zeros((h, w), dtype=bool)
    if wl is not None:
        band, d = line_band(wl['theta'], wl['rho'], h, w, 1.8)
        yy, xx = np.mgrid[0:h, 0:w]
        t = xx * wl['dir'][0] + yy * wl['dir'][1]
        on = band & (t >= wl['t0'] - 2) & (t <= wl['t1'] + 2)
    stray = (reg == STAFF) & ~on
    if stray.any():
        bright = color_mask(cell, STAFF_BRIGHT)
        near_skin = dilate(reg == SKIN, 2)
        out[stray & near_skin] = SKIN
        out[stray & ~near_skin & bright] = GOLD
        out[stray & ~near_skin & ~bright] = JERKIN
    return out


def keep_specks(reg):
    """Tiny red specks (mouth, blood flecks on the robe) keep their colour."""
    out = reg.copy()
    for cls, cloth in ((SASH, ROBE), (CAPE, JERKIN)):
        m = reg == cls
        if not m.any():
            continue
        lab, n = label_components(m)
        for i in range(1, n + 1):
            comp = lab == i
            if comp.sum() > 3:
                continue
            ring = dilate(comp, 1) & ~comp
            nb = reg[ring]
            if (nb == SKIN).any() or (nb == cloth).sum() >= 0.5 * max(1, len(nb)):
                out[comp] = KEEP
    return out


def classify_frame(cell, base):
    reg = classify(cell, base)
    wl = detect_weapon(cell, reg, base)
    reg = refine_weapon(cell, reg, base, wl)
    reg = fix_offline_staff(cell, reg, base, wl)
    reg = keep_specks(reg)
    return reg, wl


# ---------------------------------------------------------------- remapping
class Ramp:
    """Colour ramp: list of (t, hex) stops; t in [0,1] from dark to light.
    Source luminance range [lo, hi] maps to t; gamma biases."""

    def __init__(self, stops, lo=None, hi=None, gamma=1.0, interp='lab'):
        self.stops = sorted([(float(t), np.array(hex_to_rgb(c), dtype=np.float64)) for t, c in stops], key=lambda s: s[0])
        self.lo, self.hi, self.gamma, self.interp = lo, hi, gamma, interp
        self.lab = [srgb_to_lab(s[1]) for s in self.stops]

    def color_at(self, t):
        t = min(1.0, max(0.0, t)) ** self.gamma
        st = self.stops
        if t <= st[0][0]:
            return st[0][1].astype(np.uint8)
        for i in range(1, len(st)):
            if t <= st[i][0]:
                f = (t - st[i - 1][0]) / max(1e-9, st[i][0] - st[i - 1][0])
                if self.interp == 'lab':
                    lab = self.lab[i - 1] * (1 - f) + self.lab[i] * f
                    return lab_to_srgb(lab)
                return np.round(st[i - 1][1] * (1 - f) + st[i][1] * f).astype(np.uint8)
        return st[-1][1].astype(np.uint8)


def region_lum_range(base, region):
    """Luminance range of the palette colours whose default region is `region`."""
    table = BASE_TABLES[base]
    ls = [float(lum(hex_to_rgb(k))) for k, c in table.items() if c[0] == region]
    if not ls:
        return 0.0, 255.0
    return min(ls), max(ls)


def remap(cell, reg, base, spec):
    """spec: {region: Ramp | callable(rgb)->rgb | None}. Returns new RGBA cell."""
    out = cell.copy()
    alpha = cell[..., 3] > 0
    key = (cell[..., 0].astype(np.int64) << 16) | (cell[..., 1].astype(np.int64) << 8) | cell[..., 2].astype(np.int64)
    for region, ramp in spec.items():
        if ramp is None:
            continue
        m = alpha & (reg == region)
        if not m.any():
            continue
        if callable(ramp) and not isinstance(ramp, Ramp):
            ks = np.unique(key[m])
            for k in ks:
                mm = m & (key == k)
                rgb = ((int(k) >> 16) & 255, (int(k) >> 8) & 255, int(k) & 255)
                out[mm, :3] = ramp(rgb)
            continue
        lo, hi = ramp.lo, ramp.hi
        if lo is None or hi is None:
            l0, l1 = region_lum_range(base, region)
            lo = l0 if lo is None else lo
            hi = l1 if hi is None else hi
        ks = np.unique(key[m])
        for k in ks:
            mm = m & (key == k)
            rgb = ((int(k) >> 16) & 255, (int(k) >> 8) & 255, int(k) & 255)
            t = (float(lum(rgb)) - lo) / max(1e-6, hi - lo)
            out[mm, :3] = ramp.color_at(t)
    return out


def debug_region_image(reg, cell=None):
    h, w = reg.shape
    img = np.zeros((h, w, 3), dtype=np.uint8)
    for r, c in REGION_DEBUG.items():
        img[reg == r] = c
    if cell is not None:
        img[cell[..., 3] == 0] = (90, 90, 90)
    return img
