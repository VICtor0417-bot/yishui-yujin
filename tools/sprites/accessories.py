"""Accessory pixel art (hats, crowns, headbands) in template space.

Art is drawn as ASCII rows positioned in the coordinate system of
jingke_idle frame 0 (cell coords): (x_tl, y_tl) is the cell pixel of the
art's top-left character. In that frame the head faces LEFT, skull centre
(template origin) is (143, 56), skull top row is y=52 (x 139..149), the
topknot sits at x 145..149, y 49..51 and the face occupies x 137..143,
y 57..62.
"""
import math
import numpy as np
import sprite_core as sc
import heads


def _rgb(h):
    return sc.hex_to_rgb(h)


# ------------------------------------------------------------------ 冕冠 (Qin king)
# legend: o outline, b black lacquer, h lacquer highlight, g gold, G gold highlight,
#         d dark gold, r red lining, R red bead, j jade bead, c cord
CROWN_KING = {
    'x_tl': 133, 'y_tl': 43,
    'rows': [
        '  ooooooooooooooooooooo ',
        ' ogGgggGggggGggggGgggGgo',
        ' orrrrrrrrrrrrrrrrrrrrro',
        '  c c   ooooooooo   c c ',
        '  j R  obhbbbbbbbo  j R ',
        '  R j  obhbbbbbbbo  R j ',
        '  j R  oggGgggGggo  j R ',
        '  R j  obbbbbbbbbo  R j ',
        '  j R  obbbbbbbbbo  j R ',
        '       obbbbbbbbbo      ',
    ],
    'legend': {
        'o': '0b080c', 'b': '1c1822', 'h': '3a3446', 'g': 'c8962c', 'G': 'f2cf6a', 'd': '7e5a18',
        'r': '7a1f19', 'R': 'b8352a', 'j': 'e6e0c4', 'c': '3a2c22',
    },
    'allow': {sc.T, sc.DARK, sc.SKIN, sc.SASH, sc.KEEP, sc.HAIRC},
}

# ------------------------------------------------------------------ prince Dan: black 冠 with jade pin
CAP_PRINCE = {
    'x_tl': 141, 'y_tl': 45,
    'rows': [
        '    oooo    ',
        '   obbbbo   ',
        '  obhbbbbo  ',
        'jjjjjjjjjjjj',
        '  obhbbbbbo ',
        '  obbbbbbbo ',
        '  oooooooooo',
    ],
    'legend': {'o': '0c0a0e', 'b': '1e1b22', 'h': '3c3744', 'j': 'dcd8c0'},
    'allow': {sc.T, sc.DARK, sc.SASH, sc.KEEP},
}

# ------------------------------------------------------------------ white guest: white 冠 (白衣冠)
CAP_WHITE = {
    'x_tl': 141, 'y_tl': 45,
    'rows': [
        '    oooo    ',
        '   owwwwo   ',
        '  owhwwwwo  ',
        '  owhwwwwwo ',
        '  owsswwwwo ',
        '  osssssssso',
        '  oooooooooo',
    ],
    'legend': {'o': '4a4850', 'w': 'f2f0ec', 'h': 'ffffff', 's': 'c8c6c8'},
    'allow': {sc.T, sc.DARK, sc.SASH, sc.KEEP},
}

# ------------------------------------------------------------------ white head cloth (幅巾) for a guest
HEADCLOTH_WHITE = {
    'x_tl': 137, 'y_tl': 48,
    'rows': [
        '        oooo    ',
        '      oowwwwoo  ',
        '   ooowwwwwwwwo ',
        '  owwwwwwwhwwwwo',
        ' owwhwwwwwwwwwso',
        ' ossssswwwwwssso',
        '  ooooosssssooo ',
        '            osso',
        '            oso ',
        '             o  ',
    ],
    'legend': {'o': '4a4850', 'w': 'eeece8', 'h': 'ffffff', 's': 'c4c2c6'},
    'allow': {sc.T, sc.DARK, sc.SASH, sc.KEEP},
}

# ------------------------------------------------------------------ Meng Jia: black 进贤冠 (slanted back plate)
CAP_OFFICIAL = {
    'x_tl': 138, 'y_tl': 43,
    'rows': [
        ' oo            ',
        ' ohoo          ',
        ' ohbboo        ',
        ' ohbbbboo      ',
        ' ohbbbbbbo     ',
        ' ohbbbbbbbo    ',
        ' ohbbbbbbbbo   ',
        ' ohbbbbbbbbbo  ',
        'ogggggggggggggo',
        'obbbbbbbbbbbbbo',
        ' ooooooooooooo ',
    ],
    'legend': {'o': '0a090c', 'b': '1c1a20', 'h': '403c48', 'g': '5a5560'},
    'allow': {sc.T, sc.DARK, sc.SASH, sc.KEEP},
}

# ------------------------------------------------------------------ bandit: rough red-brown headband with knot tails
HEADBAND_BANDIT = {
    'x_tl': 136, 'y_tl': 53,
    'rows': [
        ' oooooooooooooo     ',
        'ohhhrrhhrrrhhrrro   ',
        'osrrssrrsrrsrrssooo ',
        ' ooooooooooooooorrro',
        '               orsso',
        '              orrso ',
        '              oso   ',
        '               o    ',
    ],
    'legend': {'o': '24140e', 'h': 'a8543a', 'r': '84382a', 's': '5a2218'},
    'allow': {sc.T, sc.DARK, sc.SASH, sc.KEEP, sc.SKIN},
}


def art_array(acc):
    rows = acc['rows']
    hgt = len(rows)
    wid = max(len(r) for r in rows)
    rgb = np.zeros((hgt, wid, 3), dtype=np.uint8)
    msk = np.zeros((hgt, wid), dtype=bool)
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch == ' ':
                continue
            rgb[j, i] = _rgb(acc['legend'][ch])
            msk[j, i] = True
    return rgb, msk


def paint_accessory(cell, reg, hd, acc):
    """Paint `acc` onto the RGBA cell following the head match `hd`.
    Returns the mask of painted pixels."""
    rgb, msk = art_array(acc)
    ah, aw = msk.shape
    ox, oy = heads.TPL_ORIGIN
    a = math.radians(hd['angle'])
    ca, sa = math.cos(a), math.sin(a)
    f = hd['flip']
    cx, cy = hd['x'], hd['y']
    # bounding box of the transformed art
    corners = []
    for (ax, ay) in ((0, 0), (aw, 0), (0, ah), (aw, ah)):
        tx = ax + acc['x_tl'] - ox
        ty = ay + acc['y_tl'] - oy
        fx = tx * f
        corners.append((cx + fx * ca - ty * sa, cy + fx * sa + ty * ca))
    xs = [c[0] for c in corners]
    ys = [c[1] for c in corners]
    h, w = reg.shape
    x0, x1 = max(0, int(math.floor(min(xs))) - 2), min(w, int(math.ceil(max(xs))) + 3)
    y0, y1 = max(0, int(math.floor(min(ys))) - 2), min(h, int(math.ceil(max(ys))) + 3)
    painted = np.zeros((h, w), dtype=bool)
    for qy in range(y0, y1):
        for qx in range(x0, x1):
            vx, vy = qx - cx, qy - cy
            rx = ca * vx + sa * vy
            ry = -sa * vx + ca * vy
            tx = rx * f
            ty = ry
            ax = int(math.floor(tx + ox - acc['x_tl'] + 0.5))
            ay = int(math.floor(ty + oy - acc['y_tl'] + 0.5))
            if 0 <= ax < aw and 0 <= ay < ah and msk[ay, ax]:
                r = reg[qy, qx] if cell[qy, qx, 3] > 0 else sc.T
                if r in acc['allow']:
                    cell[qy, qx, :3] = rgb[ay, ax]
                    cell[qy, qx, 3] = 255
                    painted[qy, qx] = True
    return painted
