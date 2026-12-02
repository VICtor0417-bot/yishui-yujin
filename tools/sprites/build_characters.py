"""Build every recoloured character sheet into res://assets/characters/<id>/.

Run:  python -I tools/sprites/build_characters.py [id ...]
"""
import os
import sys
import json
import math
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc
import heads
import accessories as acc

R = sc.Ramp

# ---------------------------------------------------------------- ramp helpers
# jingke robe: stops at the t of the key source colours
# deep(#6b4438)=0, shadow(#8c6752)=.24, mid-shadow(#a9846b)=.44, mid(#cda88b)=.69, main(#e8c5a5)=.89, hi(#f5d6b5)=1
ROBE_T = (0.0, 0.24, 0.44, 0.69, 0.89, 1.0)


def robe(*cols, gamma=1.0):
    assert len(cols) == 6
    return R(list(zip(ROBE_T, cols)), gamma=gamma)


def ramp(*cols, lo=None, hi=None, gamma=1.0):
    n = len(cols)
    return R([(i / (n - 1), c) for i, c in enumerate(cols)], lo=lo, hi=hi, gamma=gamma)


# source luminance ranges (see sprite_core)
SASH_LH = dict(lo=37.0, hi=98.0)
INNER_LH = dict(lo=41.0, hi=80.0)
SKIN_LH = dict(lo=100.0, hi=187.0)
BLADE_LH = dict(lo=60.0, hi=215.0)
NAVY_LH = dict(lo=31.0, hi=68.0)
DARK_LH = dict(lo=25.0, hi=65.0)
GOLD_LH = dict(lo=68.0, hi=195.0)
# qinwuyang
JERKIN_LH = dict(lo=68.0, hi=128.0)
CAPE_LH = dict(lo=37.0, hi=98.0)
PANTS_LH = dict(lo=31.0, hi=84.0)
STAFF_LH = dict(lo=87.0, hi=195.0)
WRAPS_LH = dict(lo=111.0, hi=176.0)
BOOTS_LH = dict(lo=55.0, hi=80.0)

STEEL = ramp('3a404c', '5e6878', '8c98a8', 'bcc8d4', 'e6eef6', **BLADE_LH)
STEEL_BRIGHT = ramp('444a58', '6c7686', '9aa6b6', 'c8d2de', 'f2f8ff', **BLADE_LH)
RUST = ramp('3a2016', '5e3420', '7e5034', '9a6c4c', 'b48c6a', **BLADE_LH)
PALE_SKIN = ramp('8a5c4a', 'b8846c', 'd8a28a', 'ecba9e', 'f8ccb2', **SKIN_LH)
TAN_SKIN = ramp('7a4a30', 'a26a48', 'c8875c', 'de9a6a', 'eaaa7a', **SKIN_LH)

JK_ANIMS_ALL = ['idle', 'move', 'run', 'light', 'light2', 'heavy', 'dash', 'guard', 'jump', 'skill', 'hurt']
QW_ANIMS_ALL = ['idle', 'move', 'light', 'heavy', 'dash', 'guard', 'jump', 'skill', 'hurt']

# ---------------------------------------------------------------- character table
CHARS = {
    'qin_king': {
        'base': 'jingke', 'display_name': '秦王', 'anims': JK_ANIMS_ALL,
        'spec': {
            sc.ROBE: robe('100c14', '17121c', '1f1926', '2a2233', '372d42', '4f4460'),
            sc.SASH: ramp('4a2c0a', '7a5214', 'b07e24', 'dcac44', **SASH_LH),
            sc.INNER: ramp('3a0a0e', '5e1216', '84201e', 'a83026', **INNER_LH),
            sc.NAVY: ramp('140f12', '24181c', '3a262a', **NAVY_LH),
            sc.BLADE: STEEL_BRIGHT,
            sc.SKIN: PALE_SKIN,
            sc.DARK: ramp('07050a', '120d14', '231a22', '2e222c', **DARK_LH),
        },
        'trim': ramp('6e4a12', 'a87a22', 'd8a63a', 'f4d070', lo=78.0, hi=219.0),
        'accessory': acc.CROWN_KING,
        'portrait_crop': 21,
    },
    'qin_sword': {
        'base': 'jingke', 'display_name': '秦军剑士', 'anims': JK_ANIMS_ALL,
        'spec': {
            sc.ROBE: robe('18181c', '222227', '2c2c33', '3a3a42', '4a4a54', '666874'),
            sc.SASH: ramp('2a0808', '4e0e0e', '721816', '942620', **SASH_LH),
            sc.INNER: ramp('15181e', '20262e', '2e3640', '3e4854', **INNER_LH),
            sc.NAVY: ramp('121216', '1e1e24', '2e2e36', **NAVY_LH),
            sc.BLADE: STEEL,
            sc.DARK: ramp('0c0a0c', '161214', '241c1e', '30262a', **DARK_LH),
        },
        'lamellar': True,
    },
    'qin_crossbow': {
        'base': 'jingke', 'display_name': '秦弩手', 'anims': JK_ANIMS_ALL,
        'spec': {
            sc.ROBE: robe('2a281c', '3a3826', '4a4832', '5c5a40', '6e6c50', '8a886a'),
            sc.SASH: ramp('22160e', '3e2a1a', '5e4228', '7a5836', **SASH_LH),
            sc.INNER: ramp('1c1a16', '2a2822', '3a3830', '4c4a40', **INNER_LH),
            sc.NAVY: ramp('141210', '22201c', '343028', **NAVY_LH),
            sc.BLADE: STEEL,
        },
        'vest': ramp('0c0b0e', '16141a', '201e26', '2e2b36', '3c3946', '55515e', lo=78.0, hi=219.0),
        'remove_blade': True,
    },
    'bandit_sword': {
        'base': 'jingke', 'display_name': '山匪', 'anims': JK_ANIMS_ALL,
        'spec': {
            sc.ROBE: robe('2e2216', '3e2e1c', '5a4428', '6e5634', '806440', '9e8058'),
            sc.SASH: ramp('1c1c1e', '2e2e30', '444446', '5a5a5c', **SASH_LH),
            sc.INNER: ramp('1e2014', '2c2e1c', '3c3e26', '4e5032', **INNER_LH),
            sc.NAVY: ramp('1a1610', '2a2418', '3c3424', **NAVY_LH),
            sc.BLADE: RUST,
            sc.SKIN: TAN_SKIN,
        },
        'mottle': ('robe_olive', ramp('2a2a16', '3a3a20', '4e4e2c', '62603a', '726e44', '8a865a', lo=78.0, hi=219.0)),
        'accessory': acc.HEADBAND_BANDIT,
        'ragged': True,
    },
    'prince_dan': {
        'base': 'jingke', 'display_name': '太子丹', 'anims': ['idle', 'move', 'guard'],
        'spec': {
            sc.ROBE: robe('76747e', '9a98a2', 'b8b6be', 'd8d6da', 'f0eeec', 'ffffff'),
            sc.SASH: ramp('9c9aa2', 'c4c2c8', 'e2e0e2', 'fafaf8', **SASH_LH),
            sc.INNER: ramp('6a6e7a', '868a96', 'a4a8b2', 'c2c6ce', **INNER_LH),
            sc.NAVY: ramp('1a1618', '2a2226', '3e3236', **NAVY_LH),
            sc.SKIN: PALE_SKIN,
        },
        'remove_blade': True,
        'accessory': acc.CAP_PRINCE,
    },
    'gao_jianli': {
        'base': 'jingke', 'display_name': '高渐离', 'anims': ['idle', 'move'],
        'spec': {
            sc.ROBE: robe('1a1c28', '242838', '303448', '3e4458', '4e566e', '6a7290'),
            sc.SASH: ramp('2a2a2e', '48484e', '6a6a70', '8a8a90', **SASH_LH),
            sc.INNER: ramp('181c22', '242a32', '343c46', '46505c', **INNER_LH),
        },
        'remove_blade': True,
    },
    'white_guest_a': {
        'base': 'jingke', 'display_name': '白衣宾客', 'anims': ['idle', 'move'],
        'spec': {
            sc.ROBE: robe('707078', '94949c', 'b4b4ba', 'd4d4d8', 'eeeeee', 'fcfcfc'),
            sc.SASH: ramp('4a4a50', '66666c', '86868c', 'a6a6ac', **SASH_LH),
            sc.INNER: ramp('5e6066', '7a7c84', '989aa2', 'b4b6bc', **INNER_LH),
        },
        'remove_blade': True,
        'accessory': acc.CAP_WHITE,
    },
    'white_guest_b': {
        'base': 'jingke', 'display_name': '白衣宾客', 'anims': ['idle', 'move'],
        'spec': {
            sc.ROBE: robe('7a7468', '9e978a', 'bcb5a6', 'd8d2c2', 'eee8da', 'fbf8ee'),
            sc.SASH: ramp('4a5e76', '627a94', '809ab4', 'a4bcd4', **SASH_LH),
            sc.INNER: ramp('5a6676', '74808e', '909cac', 'acb8c6', **INNER_LH),
            sc.SKIN: ramp('8a5a44', 'b48066', 'd49c80', 'e8b498', 'f4c4a8', **SKIN_LH),
        },
        'remove_blade': True,
        'accessory': acc.HEADCLOTH_WHITE,
    },
    'white_guest_c': {
        'base': 'jingke', 'display_name': '白衣宾客', 'anims': ['idle', 'move'],
        'spec': {
            sc.ROBE: robe('6a6c70', '8a8c90', 'a8aaae', 'c6c8ca', 'dfe0e0', 'f2f2f0'),
            sc.SASH: ramp('5e4a36', '7a6248', '9a7e60', 'bca080', **SASH_LH),
            sc.INNER: ramp('6a5e50', '867a6a', 'a29686', 'bcb2a2', **INNER_LH),
            sc.SKIN: TAN_SKIN,
        },
        'remove_blade': True,
    },
    'xia_wuju': {
        'base': 'jingke', 'display_name': '夏无且', 'anims': ['idle', 'move', 'light'],
        'spec': {
            sc.ROBE: robe('4a3218', '5e3e1e', '7a5428', '967034', 'b08640', 'cca460'),
            sc.SASH: ramp('16120e', '261e18', '3a2e24', '4c3e30', **SASH_LH),
            sc.INNER: ramp('241a12', '34261a', '463424', '5a4430', **INNER_LH),
        },
        'remove_blade': True,
    },
    'meng_jia': {
        'base': 'jingke', 'display_name': '蒙嘉', 'anims': ['idle', 'move'],
        'spec': {
            sc.ROBE: robe('142018', '1a2a20', '22382a', '2c4836', '385a44', '4e7a5c'),
            sc.SASH: ramp('0e100e', '1a1e1a', '282e28', '363e36', **SASH_LH),
            sc.INNER: ramp('101412', '1a201c', '262e2a', '323c36', **INNER_LH),
        },
        'remove_blade': True,
        'accessory': acc.CAP_OFFICIAL,
    },
    # 荆轲 after the dagger is thrown: same clothes, nothing in his hand
    'jingke_bare': {
        'base': 'jingke', 'display_name': '荆轲', 'anims': ['idle', 'guard', 'hurt'],
        'spec': {},
        'remove_blade': True,
    },
    # ------------------------------------------------------------ qinwuyang based
    'qin_spear': {
        'base': 'qinwuyang', 'display_name': '秦军戟士', 'anims': QW_ANIMS_ALL,
        'spec': {
            sc.JERKIN: ramp('15120e', '221d16', '30291e', '42382a', '5c4c34', **JERKIN_LH),
            sc.CAPE: ramp('1c0505', '360a0a', '521210', '6c1c16', '86281e', **CAPE_LH),
            sc.PANTS: ramp('101012', '1a1a1e', '26262c', '34343c', **PANTS_LH),
            sc.STAFF: ramp('22160c', '3a2616', '523a22', '6a4e30', '84663e', **STAFF_LH),
            sc.WRAPS: ramp('3a3630', '4e4840', '625a50', '766e62', **WRAPS_LH),
            sc.BOOTS: ramp('16110e', '221a16', '30241e', **BOOTS_LH),
            sc.GOLD: ramp('3a2c18', '6a5228', '967636', 'b89448', **GOLD_LH),
        },
        'tip': 'spear',
    },
    'qin_captain': {
        'base': 'qinwuyang', 'display_name': '卫尉·玄甲', 'anims': QW_ANIMS_ALL,
        'spec': {
            sc.JERKIN: ramp('0c0c10', '15151a', '1e1e25', '2a2a33', '3c3c48', **JERKIN_LH),
            sc.CAPE: ramp('2e040c', '520a16', '7a1220', '9c1c28', 'c42e34', **CAPE_LH),
            sc.PANTS: ramp('0c0c0e', '141418', '1e1e24', '2a2a32', **PANTS_LH),
            sc.STAFF: ramp('120c0a', '1e1612', '2c201a', '3a2c22', '4a382c', **STAFF_LH),
            sc.WRAPS: ramp('1e1e22', '2a2a30', '383840', '484852', **WRAPS_LH),
            sc.BOOTS: ramp('0e0c0c', '181414', '241e1e', **BOOTS_LH),
            sc.GOLD: ramp('6a4a12', 'a07a26', 'd0a840', 'f2d070', **GOLD_LH),
        },
        'trim_qw': ramp('6e4a12', 'a87a22', 'd8a63a', 'f4d070', lo=55.0, hi=130.0),
        'tip': 'halberd_gold',
    },
    'bandit_spear': {
        'base': 'qinwuyang', 'display_name': '山匪·枪', 'anims': QW_ANIMS_ALL,
        'spec': {
            sc.JERKIN: ramp('2a2620', '3a352c', '4e473a', '625a4a', '7a7060', **JERKIN_LH),
            sc.CAPE: ramp('1a222e', '28344a', '384a64', '4c6280', '627a9a', **CAPE_LH),
            sc.PANTS: ramp('1e1a16', '2a2520', '38322a', '484036', **PANTS_LH),
            sc.STAFF: ramp('3e2a18', '5a3e24', '765634', '927048', 'aa8a62', **STAFF_LH),
            sc.WRAPS: ramp('4a3e30', '5e5040', '726452', '887a66', **WRAPS_LH),
            sc.SKIN: TAN_SKIN,
        },
        'tip': 'iron',
        'ragged_qw': True,
    },
    'bandit_chief': {
        'base': 'qinwuyang', 'display_name': '匪首', 'anims': QW_ANIMS_ALL,
        'spec': {
            sc.JERKIN: ramp('1a080c', '2c0e14', '42161e', '5a2028', '742c34', **JERKIN_LH),
            sc.CAPE: ramp('2e1c0a', '4c3012', '6e4a1c', '92682a', 'b68a40', **CAPE_LH),
            sc.PANTS: ramp('0e0c0e', '181418', '242026', '322c34', **PANTS_LH),
            sc.STAFF: ramp('1e140c', '332216', '4a3420', '62462c', '7a5a3a', **STAFF_LH),
            sc.WRAPS: ramp('1e1a1a', '2c2626', '3c3434', '4c4444', **WRAPS_LH),
            sc.BOOTS: ramp('120e0c', '1e1814', '2c221c', **BOOTS_LH),
            sc.SKIN: TAN_SKIN,
        },
        'tip': 'broad',
    },
}


# ---------------------------------------------------------------- frame operations
def remove_blade(cell, reg, wl):
    """Erase the drawn sword blade; fill blade pixels lying over the body."""
    if wl is None:
        return
    h, w = reg.shape
    alpha = cell[..., 3] > 0
    band, d = sc.line_band(wl['theta'], wl['rho'], h, w, 2.1)
    yy, xx = np.mgrid[0:h, 0:w]
    t = xx * wl['dir'][0] + yy * wl['dir'][1]
    seg = band & (t >= wl['t0'] - 2.0) & (t <= wl['t1'] + 2.0)
    thin = sc.thin_mask(alpha, 1) | sc.thin_mask(alpha, 2)
    kill = seg & thin & (reg != sc.SKIN) & (reg != sc.GOLD)
    kill |= (reg == sc.BLADE) & thin
    # blade pixels over the body: inpaint along the blade normal
    inner = (reg == sc.BLADE) & ~kill
    nrm = wl['normal']
    for y, x in zip(*np.nonzero(inner)):
        done = False
        for k in range(1, 6):
            for sgn in (1, -1):
                qx = int(round(x + nrm[0] * k * sgn))
                qy = int(round(y + nrm[1] * k * sgn))
                if 0 <= qx < w and 0 <= qy < h and alpha[qy, qx] and reg[qy, qx] not in (sc.BLADE,) and not kill[qy, qx]:
                    cell[y, x] = cell[qy, qx]
                    reg[y, x] = reg[qy, qx]
                    done = True
                    break
            if done:
                break
        if not done:
            kill[y, x] = True
    cell[kill] = 0
    reg[kill] = sc.T
    # drop tiny disconnected leftovers near the erased blade
    alpha = cell[..., 3] > 0
    lab, n = sc.label_components(alpha)
    near = sc.dilate(kill, 3)
    for i in range(1, n + 1):
        comp = lab == i
        if comp.sum() <= 6 and (comp & near).any():
            cell[comp] = 0
            reg[comp] = sc.T


def trim_mask_jk(cell, reg):
    """Gold trim: robe hem (robe pixel with transparency right below) and the
    robe edge against the inner layer (collar / front opening / cuffs)."""
    alpha = cell[..., 3] > 0
    robe_m = reg == sc.ROBE
    below_t = sc.shift(~alpha, 0, -1, fill=True)          # pixel below transparent
    below2_t = sc.shift(~alpha, 0, -2, fill=True)
    below_dark = sc.shift(reg == sc.DARK, 0, -1)
    hem = robe_m & (below_t | (below_dark & below2_t))
    inner = reg == sc.INNER
    edge = robe_m & (sc.shift(inner, 1, 0) | sc.shift(inner, -1, 0) | sc.shift(inner, 0, 1) | sc.shift(inner, 0, -1))
    return hem | edge


def vest_mask(cell, reg, hd):
    """Torso region of the robe for the crossbowman's black vest."""
    h, w = reg.shape
    robe_m = reg == sc.ROBE
    if hd is None:
        return np.zeros((h, w), bool)
    a = math.radians(hd['angle'])
    neck = np.array([hd['x'] - math.sin(a) * 7.0, hd['y'] + math.cos(a) * 7.0])
    sash = reg == sc.SASH
    ys, xs = np.nonzero(sash & (np.mgrid[0:h, 0:w][0] > neck[1]))
    if len(xs) >= 6:
        # waist = sash pixels closest to the neck (the belt knot), averaged
        dd = (xs - neck[0]) ** 2 + (ys - neck[1]) ** 2
        k = np.argsort(dd)[:8]
        waist = np.array([xs[k].mean(), ys[k].mean()])
    else:
        waist = neck + np.array([0.0, 17.0])
    if np.linalg.norm(waist - neck) > 26:
        waist = neck + (waist - neck) / np.linalg.norm(waist - neck) * 22.0
    yy, xx = np.mgrid[0:h, 0:w]
    p = np.stack([xx, yy], -1).astype(np.float64)
    ab = waist - neck
    tt = np.clip(((p - neck) @ ab) / max(1e-6, ab @ ab), 0, 1)
    proj = neck[None, None, :] + tt[..., None] * ab[None, None, :]
    dist = np.sqrt(((p - proj) ** 2).sum(-1))
    return robe_m & (dist <= 6.5)


def lamellar(cell, reg, hd):
    """Rows of lacquer plates on the torso: darken every 3rd row, lighten rivets."""
    m = vest_mask(cell, reg, hd)
    if not m.any():
        return
    ys, xs = np.nonzero(m)
    for y, x in zip(ys, xs):
        if y % 3 == 0:
            cell[y, x, :3] = (cell[y, x, :3].astype(np.int32) * 0.72).astype(np.uint8)
        elif (y % 3 == 1) and ((x + (y // 3)) % 3 == 0):
            cell[y, x, :3] = np.minimum(255, cell[y, x, :3].astype(np.int32) + 34).astype(np.uint8)


def ragged_hem(cell, reg, seed):
    """Make the robe hem jagged: knock out a few hem pixels deterministically."""
    alpha = cell[..., 3] > 0
    robe_m = (reg == sc.ROBE) | (reg == sc.JERKIN)
    below_t = sc.shift(~alpha, 0, -1, fill=True)
    hem = robe_m & below_t
    ys, xs = np.nonzero(hem)
    for y, x in zip(ys, xs):
        hsh = (x * 73856093) ^ (y * 19349663) ^ seed
        if hsh % 5 == 0:
            cell[y, x] = 0
            reg[y, x] = sc.T
        elif hsh % 5 == 1:
            # darken = worn edge
            cell[y, x, :3] = (cell[y, x, :3].astype(np.int32) * 0.7).astype(np.uint8)


def steel_tip_shape(style):
    """Return (length, profile(s)->half_width, side blade fn or None, palette)."""
    if style == 'spear':
        pal = {'o': '1e2228', 'e': '7c8898', 'c': 'd8e2ec', 'h': 'f4f8fc', 's': '3a3e46'}
        prof = [1.0, 1.4, 1.6, 1.6, 1.5, 1.3, 1.1, 0.9, 0.7, 0.5]
        return pal, prof, None
    if style == 'iron':
        pal = {'o': '161616', 'e': '4a4a4e', 'c': '86868c', 'h': 'a8a8ae', 's': '2a2420'}
        prof = [1.0, 1.3, 1.4, 1.3, 1.1, 0.9, 0.6]
        return pal, prof, None
    if style == 'broad':
        pal = {'o': '161618', 'e': '5a5e66', 'c': 'a2a8b2', 'h': 'd2d8e0', 's': '2a2420'}
        prof = [1.2, 2.0, 2.4, 2.6, 2.6, 2.4, 2.1, 1.7, 1.3, 0.9, 0.5]
        return pal, prof, None
    if style == 'halberd_gold':
        pal = {'o': '2a1a06', 'e': 'a87a22', 'c': 'e0b44a', 'h': 'fbe08a', 's': '4a3410'}
        prof = [1.0, 1.4, 1.6, 1.6, 1.5, 1.3, 1.1, 0.9, 0.7, 0.5]
        return pal, prof, 'ge'
    raise ValueError(style)


def paint_tip(cell, wl, tip_end, style):
    """Paint a weapon head beyond the chosen end of the staff line."""
    if wl is None:
        return
    pal, prof, side = steel_tip_shape(style)
    P = {k: np.array(sc.hex_to_rgb(v), dtype=np.uint8) for k, v in pal.items()}
    base_pt = wl['normal'] * wl['rho'] + wl['dir'] * (wl['t1'] if tip_end > 0 else wl['t0'])
    u = wl['dir'] * (1 if tip_end > 0 else -1)
    nvec = np.array([-u[1], u[0]])
    if nvec[1] < 0:
        nvec = -nvec          # side blade points downward
    h, w = cell.shape[:2]
    L = len(prof)
    socket = 3.0
    x0 = int(min(base_pt[0], base_pt[0] + u[0] * (L + 2))) - 8
    x1 = int(max(base_pt[0], base_pt[0] + u[0] * (L + 2))) + 9
    y0 = int(min(base_pt[1], base_pt[1] + u[1] * (L + 2))) - 8
    y1 = int(max(base_pt[1], base_pt[1] + u[1] * (L + 2))) + 9
    shape = {}
    for qy in range(max(0, y0), min(h, y1)):
        for qx in range(max(0, x0), min(w, x1)):
            v = np.array([qx - base_pt[0], qy - base_pt[1]])
            s = float(v @ u)
            n = float(v @ nvec)
            col = None
            if -socket <= s < 0.5 and abs(n) <= 1.0:
                col = 's' if abs(n) <= 0.55 else 'o'
            elif 0.5 <= s < L + 0.5:
                k = min(L - 1, max(0, int(s)))
                hw = prof[k]
                if abs(n) <= hw + 0.6:
                    if abs(n) <= 0.45:
                        col = 'h' if k < L - 2 else 'c'
                    elif abs(n) <= hw - 0.2:
                        col = 'c'
                    elif abs(n) <= hw + 0.1:
                        col = 'e'
                    else:
                        col = 'o'
            if side == 'ge' and col is None and 0.5 <= s <= 3.6 and 1.0 < n <= 6.8:
                # 戈 blade: hooks slightly back toward the shaft
                hook = 0.0 if n < 4.0 else (n - 4.0) * 0.35
                if 0.5 + hook <= s <= 3.4 + hook:
                    col = 'c' if 1.2 < (s - hook) < 2.8 and n < 6.2 else ('e' if n < 6.2 else 'o')
            if col is not None:
                shape[(qx, qy)] = col
    for (qx, qy), col in shape.items():
        cell[qy, qx, :3] = P[col]
        cell[qy, qx, 3] = 255


def pick_tip_ends(frames_wl, frames_cells):
    """Choose which end of the staff carries the head, per frame, with temporal
    coherence. Returns list of +1 (t1 end) / -1 (t0 end) / 0 (no line)."""
    ends = []
    prev_dir = None
    for wl, cell in zip(frames_wl, frames_cells):
        if wl is None:
            ends.append(0)
            continue
        alpha = cell[..., 3] > 0
        ys, xs = np.nonzero(alpha)
        cm = np.array([xs.mean(), ys.mean()])
        p0 = wl['normal'] * wl['rho'] + wl['dir'] * wl['t0']
        p1 = wl['normal'] * wl['rho'] + wl['dir'] * wl['t1']
        d0 = np.linalg.norm(p0 - cm)
        d1 = np.linalg.norm(p1 - cm)
        far = 1 if d1 >= d0 else -1
        ratio = max(d0, d1) / max(1e-6, min(d0, d1))
        choice = far
        if prev_dir is not None and ratio < 1.6:
            v1 = (p1 - cm) / max(1e-6, d1)
            v0 = (p0 - cm) / max(1e-6, d0)
            choice = 1 if (v1 @ prev_dir) >= (v0 @ prev_dir) else -1
        if prev_dir is None and ratio < 1.25:
            # ambiguous first frame: prefer the end facing right (forward)
            choice = 1 if p1[0] >= p0[0] else -1
        pe = p1 if choice > 0 else p0
        prev_dir = (pe - cm) / max(1e-6, np.linalg.norm(pe - cm))
        ends.append(choice)
    return ends


TIP_OVERRIDES_PATH = os.path.join(sc.TOOLS_DIR, 'tip_overrides.json')


def load_tip_overrides():
    if os.path.exists(TIP_OVERRIDES_PATH):
        with open(TIP_OVERRIDES_PATH, encoding='utf-8') as f:
            return json.load(f)
    return {}


# ---------------------------------------------------------------- per-frame pipeline
def process_frame(cid, cfg, anim, idx, cell, head_info, tip_end=0):
    base = cfg['base']
    reg, wl = sc.classify_frame(cell, base)
    out = cell.copy()
    if anim == 'move' and base == 'jingke':
        # v02 walk: the sword is sheathed, so "blade" pixels are robe highlights
        reg[reg == sc.BLADE] = sc.ROBE
        wl = None
    if cfg.get('remove_blade') and base == 'jingke':
        remove_blade(out, reg, wl)
    spec = dict(cfg['spec'])
    # main recolour
    res = sc.remap(out, reg, base, spec)
    # mottled patchwork for ragged clothes: alternate ramp on some source colours
    if cfg.get('mottle') and base == 'jingke':
        _, alt = cfg['mottle']
        key = (out[..., 0].astype(np.int64) << 16) | (out[..., 1].astype(np.int64) << 8) | out[..., 2].astype(np.int64)
        alt_cols = {int(h, 16) for h in ('a17b62', '9d7b66', 'c79871', 'e9b89b')}
        m = (reg == sc.ROBE) & np.isin(key, list(alt_cols)) & (out[..., 3] > 0)
        if m.any():
            tmp = sc.remap(out, np.where(m, sc.ROBE, sc.T), base, {sc.ROBE: alt})
            res[m] = tmp[m]
    if cfg.get('trim') is not None and base == 'jingke':
        tm = trim_mask_jk(out, reg)
        tmp = sc.remap(out, np.where(tm, sc.ROBE, sc.T), base, {sc.ROBE: cfg['trim']})
        res[tm] = tmp[tm]
    if cfg.get('trim_qw') is not None and base == 'qinwuyang':
        jm = reg == sc.JERKIN
        nb = (reg == sc.PANTS) | (reg == sc.SKIN) | (reg == sc.WRAPS)
        tm = jm & (sc.shift(nb, 0, -1) | sc.shift(nb, 0, 1) | sc.shift(nb, 1, 0) | sc.shift(nb, -1, 0))
        tmp = sc.remap(out, np.where(tm, sc.JERKIN, sc.T), base, {sc.JERKIN: cfg['trim_qw']})
        res[tm] = tmp[tm]
    hd = head_info
    if cfg.get('vest') is not None and base == 'jingke':
        vm = vest_mask(out, reg, hd)
        tmp = sc.remap(out, np.where(vm, sc.ROBE, sc.T), base, {sc.ROBE: cfg['vest']})
        res[vm] = tmp[vm]
        # 1px lighter edge around the vest
        edge = vm & ~sc.erode(vm, 1)
        res[edge, :3] = np.minimum(255, res[edge, :3].astype(np.int32) + 18).astype(np.uint8)
    if cfg.get('lamellar') and base == 'jingke':
        lamellar(res, reg, hd)
    if cfg.get('ragged'):
        ragged_hem(res, reg, 0x5bd1e995)
    if cfg.get('accessory') is not None and hd is not None:
        acc.paint_accessory(res, reg, hd, cfg['accessory'])
    if cfg.get('tip') and base == 'qinwuyang' and wl is not None and tip_end != 0:
        paint_tip(res, wl, tip_end, cfg['tip'])
    res[res[..., 3] == 0] = 0
    return res, reg, wl


def synth_run(move_sheet, move_cfg):
    """8-frame run from the 12-frame walk: every 1.5th frame + forward lean."""
    cols_m = move_cfg['columns']
    out = np.zeros((sc.CELL_H, sc.CELL_W * 8, 4), dtype=np.uint8)
    n_src = move_cfg['frames']
    picks = [int(round(k * n_src / 8.0)) % n_src for k in range(8)]
    for j, i in enumerate(picks):
        x0, y0 = sc.cell_origin(i, cols_m)
        cell = move_sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W]
        lean = np.zeros_like(cell)
        bob = 1 if j % 4 in (1, 2) else 0
        for y in range(sc.CELL_H):
            sh = int(math.floor((sc.FEET_Y - y) * 0.085 + 0.5)) if y < sc.FEET_Y else 0
            yy = y - bob if y < sc.FEET_Y - 3 else y
            if 0 <= yy < sc.CELL_H:
                row = cell[y]
                if sh > 0:
                    lean[yy, sh:] = np.where(row[:-sh, 3:4] > 0, row[:-sh], lean[yy, sh:])
                else:
                    lean[yy] = np.where(row[:, 3:4] > 0, row, lean[yy])
        out[:, j * sc.CELL_W:(j + 1) * sc.CELL_W] = lean
    return out


def make_portrait(cell, hd, crop):
    """64x64 crisp portrait facing right from a finished idle cell."""
    cx = int(round(hd['x']))
    cy = int(round(hd['y'])) + (1 if crop <= 16 else -2)
    half = crop // 2
    x0, y0 = cx - half, cy - half
    pad = np.zeros((sc.CELL_H + 64, sc.CELL_W + 64, 4), np.uint8)
    pad[32:32 + sc.CELL_H, 32:32 + sc.CELL_W] = cell
    sub = pad[y0 + 32:y0 + 32 + crop, x0 + 32:x0 + 32 + crop].copy()
    if hd.get('facing', 1) < 0:
        sub = sub[:, ::-1].copy()
    scale = 64 // crop
    big = np.repeat(np.repeat(sub, scale, 0), scale, 1)
    outp = np.zeros((64, 64, 4), np.uint8)
    oy = (64 - big.shape[0]) // 2
    ox = (64 - big.shape[1]) // 2
    outp[oy:oy + big.shape[0], ox:ox + big.shape[1]] = big
    return outp


def build(cid):
    cfg = CHARS[cid]
    base = cfg['base']
    man = sc.base_manifest(base)
    out_dir = os.path.join(sc.CHAR_DIR, cid)
    os.makedirs(out_dir, exist_ok=True)
    need_heads = cfg.get('accessory') is not None or cfg.get('vest') is not None or cfg.get('lamellar')
    head_map = {}
    if base == 'jingke':
        # heads are needed for portraits too
        head_map = heads.track_all('jingke', [a for a in cfg['anims'] if a != 'run'] + (['idle'] if 'idle' not in cfg['anims'] else []))
    tip_ov = load_tip_overrides()
    anims_out = {}
    finished = {}
    for anim in cfg['anims']:
        if base == 'jingke' and anim == 'run':
            continue
        a = man['animations'][anim]
        sheet = sc.load_rgba(sc.res_to_abs(a['file']))
        outsheet = np.zeros_like(sheet)
        cells = []
        for i in range(a['frames']):
            x0, y0 = sc.cell_origin(i, a['columns'])
            cell_i = sheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W].copy()
            if anim == 'move':   # v02 walk comes from video: snap to the master palette first
                if base == 'jingke':   # the v02 robe is cooler / whiter than the master palette
                    rgb = cell_i[..., :3].astype(np.float32) * np.array([1.03, 0.94, 0.85], np.float32)
                    cell_i[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
                cell_i = sc.snap_to_palette(cell_i, sc.core_palette(base))
            cells.append(cell_i)
        tip_ends = [0] * len(cells)
        if base == 'qinwuyang' and cfg.get('tip'):
            wls = [sc.classify_frame(c, base)[1] for c in cells]
            tip_ends = pick_tip_ends(wls, cells)
            for i in range(len(cells)):
                k = '%s:%d' % (anim, i)
                if k in tip_ov:
                    tip_ends[i] = int(tip_ov[k])
        for i, cell in enumerate(cells):
            hd = head_map.get('%s:%d' % (anim, i)) if base == 'jingke' else None
            res, reg, wl = process_frame(cid, cfg, anim, i, cell, hd, tip_ends[i])
            x0, y0 = sc.cell_origin(i, a['columns'])
            outsheet[y0:y0 + sc.CELL_H, x0:x0 + sc.CELL_W] = res
        fname = anim + '.png'
        sc.save_rgba(outsheet, os.path.join(out_dir, fname))
        finished[anim] = outsheet
        anims_out[anim] = {'file': fname, 'columns': a['columns'], 'frames': a['frames'], 'fps': a['fps'], 'loop': a['loop']}
        if 'start' in a:
            anims_out[anim]['start'] = a['start']
    if base == 'jingke' and 'run' in cfg['anims']:
        ra = man['animations']['run']
        run_sheet = synth_run(finished['move'], man['animations']['move'])
        sc.save_rgba(run_sheet, os.path.join(out_dir, 'run.png'))
        anims_out['run'] = {'file': 'run.png', 'columns': 8, 'frames': 8, 'fps': ra['fps'], 'loop': ra['loop']}
    # order animations like the base manifest
    order = [k for k in man['animations'].keys() if k in anims_out]
    anims_sorted = {k: anims_out[k] for k in order}
    # head height + portrait from idle frame 0
    idle = finished['idle']
    cell0 = idle[0:sc.CELL_H, 0:sc.CELL_W]
    al = cell0[..., 3] > 0
    if base == 'jingke':
        hd0 = head_map['idle:0']
    else:
        hd0 = {'x': 165.0, 'y': 58.0, 'facing': 1}
    cols_near = al[:, max(0, int(hd0['x']) - 14):int(hd0['x']) + 15]
    top = int(np.nonzero(cols_near.any(1))[0].min())
    head_height = sc.FEET_Y - top + 1
    crop = cfg.get('portrait_crop', 16)
    portrait = make_portrait(cell0, hd0, crop)
    sc.save_rgba(portrait, os.path.join(out_dir, 'portrait.png'))
    manifest = {
        'id': cid,
        'display_name': cfg['display_name'],
        'frame_size': [sc.CELL_W, sc.CELL_H],
        'anchor': sc.BASE_ANCHOR[base],
        'scale': 1.55,
        'head_height': head_height,
        'filter': 'nearest',
        'portrait': 'portrait.png',
        'base': base,
        'animations': anims_sorted,
    }
    with open(os.path.join(out_dir, 'sprite.json'), 'w', encoding='utf-8') as f:
        f.write(json_dump(manifest))
    print('built', cid, list(anims_sorted.keys()), 'head_height', head_height)


def json_dump(m):
    """Readable manifest: one line per animation."""
    lines = ['{']
    keys = [k for k in m.keys() if k != 'animations']
    for k in keys:
        lines.append('  %s: %s,' % (json.dumps(k), json.dumps(m[k], ensure_ascii=False)))
    lines.append('  "animations": {')
    an = list(m['animations'].items())
    for j, (k, v) in enumerate(an):
        lines.append('    %s: %s%s' % (json.dumps(k), json.dumps(v, ensure_ascii=False), ',' if j < len(an) - 1 else ''))
    lines.append('  }')
    lines.append('}')
    return '\n'.join(lines) + '\n'


if __name__ == '__main__':
    ids = sys.argv[1:] or list(CHARS.keys())
    for cid in ids:
        build(cid)
