"""Pixel-art props for 荆轲：易水余烬 -> res://assets/props/<id>.png

Run:  python -I tools/sprites/props.py [id ...]
Every prop is saved as soon as it is drawn.
"""
import os
import sys
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_core as sc

OUT = sc.PROPS_DIR
FONT_XINGKA = 'C:/Windows/Fonts/STXINGKA.TTF'
FONT_KAI = 'C:/Windows/Fonts/STKAITI.TTF'
FONT_LI = 'C:/Windows/Fonts/STLITI.TTF'


def rgb(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def save(arr, name):
    os.makedirs(OUT, exist_ok=True)
    arr = arr.copy()
    arr[arr[..., 3] == 0] = 0
    Image.fromarray(arr.astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'), optimize=True)
    print('saved', name, arr.shape[1], 'x', arr.shape[0])


def from_ascii(rows, legend):
    w = max(len(r) for r in rows)
    for r in rows:
        assert len(r) == w, ('row width', len(r), w, r)
    out = np.zeros((len(rows), w, 4), np.uint8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in '. ':
                continue
            out[y, x, :3] = rgb(legend[ch])
            out[y, x, 3] = 255
    return out


def outline(arr, color, diagonal=False):
    """1px outline around opaque pixels (in place, grows into transparency)."""
    a = arr[..., 3] > 0
    m = np.zeros_like(a)
    nb = [(0, 1), (0, -1), (1, 0), (-1, 0)]
    if diagonal:
        nb += [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    for dx, dy in nb:
        m |= sc.shift(a, dx, dy)
    m &= ~a
    arr[m, :3] = rgb(color)
    arr[m, 3] = 255
    return arr


BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0 - 0.5


def quantize(val, ramp_hex, x, y, dither=0.0):
    """val in [0,1] -> colour from ramp, optional ordered dither."""
    n = len(ramp_hex)
    v = val * (n - 1) + dither * BAYER4[y % 4, x % 4]
    i = int(min(n - 1, max(0, round(v))))
    return rgb(ramp_hex[i])


# =========================================================== small props
def make_dagger():
    rows = [
        '..........oooo................',
        '.ooo......ollo................',
        'ommlooooooolmoooooooooo.......',
        'omhmocrcrcrlmheeeeeeeeeooooo..',
        'omlmocrcrcrlmlhhhhhllllleeeeeo',
        'odmdocrcrcrdmdmmmmmmmmmooooo..',
        '.odo.oooooodmoooooooooo.......',
        '..........odmo................',
        '..........oooo................',
    ]
    legend = {'o': '2a1a0c', 'm': '9a6a2a', 'd': '6a4418', 'l': 'c8963e', 'h': 'f4d27a',
              'e': 'e8e4d2', 'c': '3a1e14', 'r': '8a2e20'}
    save(from_ascii(rows, legend), 'dagger')


def make_medicine_bag():
    rows = [
        '.....oooo.....',
        '....orrrro....',
        '...oowwwwoo...',
        '....owmwmo....',
        '...oorrrroo...',
        '..owwlllwwmo..',
        '.owlllllwwmmo.',
        '.owlllwwwmmmo.',
        'owwllwwwmmmmdo',
        'owwlwwkwmmmmdo',
        'owwwwkkkmmmddo',
        '.owwwwkmmmddo.',
        '..ommmmmdddo..',
        '...oooooooo...',
    ]
    legend = {'o': '2e1e10', 'l': 'e0b878', 'w': 'b88a48', 'm': '8a6230', 'd': '5e4020', 'r': '9a3a24',
              'k': '6e3a1c'}
    save(from_ascii(rows, legend), 'medicine_bag')


def make_map_box():
    rows = [
        '..oooooooooooooooooooooo..',
        '.okkkkkkkkkkkkkkkkkkkkkko.',
        '.okhhhhkkkkkkkkkkkkkkkkko.',
        'oooooooooooooooooooooooooo',
        'obhbbbbbbbbbbbbbbbbbbbbbbo',
        'obRRRRRRRRRRRRRRRRRRRRRRbo',
        'oooooooooooGGGGooooooooooo',
        'obbbbbbbbbbGggGbbbbbbbbbbo',
        'obRbbbbbbbbbGGbbbbbbbbbRbo',
        'obRbbrrbbbbbbbbbbbbrrbbRbo',
        'obRbrbbrbbbbbbbbbbrbbrbRbo',
        'obRbbbbbbbbbbbbbbbbbbbbRbo',
        'obbRRRRRRRRRRRRRRRRRRRRbbo',
        'oooooooooooooooooooooooooo',
    ]
    legend = {'o': '0c0a0a', 'k': '2c2426', 'h': '4e4244', 'b': '1a1516', 'R': 'a82a1e', 'r': '7e2218',
              'G': 'd2a048', 'g': '8a5a22'}
    save(from_ascii(rows, legend), 'map_box')


def make_head_box():
    rows = [
        '........oo....oo........',
        '.......oCCo..oCCo.......',
        '.......oCcCooCcCo.......',
        '........oCcKKcCo........',
        '.........oKKKKo.........',
        '..ooooooocKKKKcooooooo..',
        '.oLLCCCCCccKKccCCCCCCdo.',
        '.oLCCCCCccCCCCccCCCCCdo.',
        '.oooooooooooooooooooooo.',
        '.oWWWWWWWWWWWWWWWWWWWwo.',
        '.oCLCCcCCCSSSSCCcCCCCdo.',
        '.oCLCcCCCCSssSCCCcCCCdo.',
        '.oCCcCCCCCCSSCCCCCcCCdo.',
        '.oCcCCCCCCCCCCCCCCCcCdo.',
        '.ocCCCCCCCCCCCCCCCCCcdo.',
        '.oWWWWWWWWWWWWWWWWWWWwo.',
        '.oddddddddddddddddddddo.',
        '.oooooooooooooooooooooo.',
    ]
    legend = {'o': '120e0c', 'C': '4e443a', 'c': '342c26', 'L': '6e6254', 'd': '28221c', 'K': '3e342c',
              'S': '8e2a1e', 's': 'b84a32', 'W': '7a5432', 'w': '553820'}
    save(from_ascii(rows, legend), 'head_box')


def make_wine_jar():
    w, h = 16, 18
    arr = np.zeros((h, w, 4), np.uint8)
    L = np.array([-0.62, -0.55, 0.56])
    L = L / np.linalg.norm(L)
    glaze = ['24140c', '3a2214', '52321c', '6e4626', '8c5e34', 'b07e4a']
    cx, cy, rx, ry = 7.5, 11.6, 7.0, 6.1
    for y in range(h):
        for x in range(w):
            nx = (x + 0.5 - cx) / rx
            ny = (y + 0.5 - cy) / ry
            d = nx * nx + ny * ny
            if d <= 1.0:
                nz = math.sqrt(max(0.0, 1 - d))
                lam = max(0.0, nx * L[0] + ny * L[1] + nz * L[2])
                v = 0.12 + 0.88 * lam
                arr[y, x, :3] = quantize(v, glaze, x, y, 0.5)
                arr[y, x, 3] = 255
    # neck + rim
    for y in range(3, 7):
        for x in range(5, 11):
            v = 0.55 if x < 7 else (0.4 if x < 9 else 0.25)
            arr[y, x, :3] = quantize(v, glaze, x, y)
            arr[y, x, 3] = 255
    # specular glints
    for (x, y) in ((3, 8), (4, 8), (3, 9)):
        arr[y, x, :3] = rgb('e0b47a')
    # band of incised lines on the shoulder
    for x in range(2, 14):
        if arr[7, x, 3]:
            arr[7, x, :3] = (arr[7, x, :3].astype(int) * 0.7).astype(np.uint8)
    # red cloth cover tied with cord
    cloth = [
        '....ooooooo.....',
        '...oRRRrrrro....',
        '..oRRrrrrrrro...',
        '..orrrrrrrrdo...',
        '...oKKKKKKo.....',
    ]
    legend = {'o': '2a0c08', 'R': 'd24a32', 'r': 'a82e20', 'd': '7a1e16', 'K': 'd8c28a'}
    for y, r in enumerate(cloth):
        for x, ch in enumerate(r):
            if ch == '.':
                continue
            arr[y, x, :3] = rgb(legend[ch])
            arr[y, x, 3] = 255
    # cloth flaps hanging over the rim
    for (x, y, c) in ((3, 4, 'a82e20'), (2, 4, '2a0c08'), (11, 4, '7a1e16'), (12, 4, '2a0c08'), (3, 5, '2a0c08'),
                      (11, 5, '2a0c08')):
        arr[y, x, :3] = rgb(c)
        arr[y, x, 3] = 255
    outline(arr, '160c06')
    save(arr[:, :], 'wine_jar')


def make_map_scroll_rolled():
    w, h = 32, 10
    arr = np.zeros((h, w, 4), np.uint8)
    silk = ['7e6646', 'a68a62', 'cdb488', 'e6d4a8', 'f6ead0']
    row_v = {2: 3, 3: 4, 4: 3, 5: 2, 6: 1, 7: 0}
    for y in range(2, 8):
        for x in range(4, 28):
            arr[y, x, :3] = rgb(silk[row_v[y]])
            arr[y, x, 3] = 255
    # visible spiral edge of the silk at the right end
    for y in range(2, 8):
        arr[y, 27, :3] = rgb('8e7652')
    for y in (3, 4):
        arr[y, 26, :3] = rgb('cdb488')
    # wooden roller knobs
    knob = ['2a180e', '4a2c18', '6e4428', '946032']
    for x0 in (0, 28):
        for y in range(1, 9):
            for x in range(x0, x0 + 4):
                t = 1.0 - abs(y - 3.5) / 4.5
                arr[y, x, :3] = quantize(max(0, min(1, t)), knob, x, y)
                arr[y, x, 3] = 255
    # red silk tie with tails
    for y in range(2, 8):
        for x in (14, 15, 16):
            arr[y, x, :3] = rgb('b83226' if y in (3, 4) else '8a1e18')
    for (x, y) in ((15, 8), (16, 8), (14, 9), (17, 9)):
        arr[y, x, :3] = rgb('8a1e18')
        arr[y, x, 3] = 255
    outline(arr, '1e120a')
    save(arr, 'map_scroll_rolled')


def make_crossbow():
    w, h = 28, 12
    arr = np.zeros((h, w, 4), np.uint8)

    def put(x, y, c):
        if 0 <= x < w and 0 <= y < h:
            arr[y, x, :3] = rgb(c)
            arr[y, x, 3] = 255
    # stock (wood), rows 5..7, butt flares down at the left
    for x in range(1, 25):
        put(x, 5, 'a87440')
        put(x, 6, '8a5a30')
        put(x, 7, '6a4424')
    for x in range(1, 6):
        put(x, 8, '6a4424')
    for x in range(1, 4):
        put(x, 9, '4e3018')
    # groove highlight
    for x in range(12, 24, 2):
        put(x, 5, 'c8925a')
    # string (drawn) from bow tips to the latch
    def line(x0, y0, x1, y1, c):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            put(int(round(x0 + (x1 - x0) * i / n)), int(round(y0 + (y1 - y0) * i / n)), c)
    line(22, 0, 12, 4, 'e6dcb8')
    line(22, 11, 12, 8, 'e6dcb8')
    # bow (lacquered black with red binding), convex to the front
    for y in range(0, 12):
        t = (y - 5.5) / 5.5
        x = int(round(23 + 2.4 * (1 - t * t)))
        put(x, y, '2a1e1a')
        put(x + 1, y, '5a4438' if y < 6 else '3a2a24')
    put(25, 5, 'a82a1e')
    put(25, 6, 'a82a1e')
    # bronze trigger mechanism (弩机) with sight (望山) and trigger (悬刀)
    for y in range(4, 8):
        for x in range(10, 14):
            put(x, y, 'c8963e' if (x + y) % 3 else '8a5a22')
    put(11, 2, 'e0b45a'); put(11, 3, 'c8963e'); put(12, 3, '8a5a22')
    put(11, 8, 'c8963e'); put(11, 9, 'c8963e'); put(10, 10, '8a5a22')
    # front cap
    put(26, 6, '8a5a22'); put(26, 5, 'c8963e')
    outline(arr, '160e08')
    save(arr, 'crossbow')


def make_willow_branch():
    w, h = 22, 26
    arr = np.zeros((h, w, 4), np.uint8)
    rng = np.random.RandomState(7)

    def put(x, y, c, over=True):
        if 0 <= x < w and 0 <= y < h and (over or arr[y, x, 3] == 0):
            arr[y, x, :3] = rgb(c)
            arr[y, x, 3] = 255
    # main stem: bottom-left to upper-right, gentle curve
    stem = []
    for i in range(40):
        t = i / 39.0
        x = 3 + 14 * t + 1.5 * math.sin(t * 3.0)
        y = 25 - 22 * t
        stem.append((x, y))
    for (x, y) in stem:
        put(int(round(x)), int(round(y)), '5a4a26')
    for (x, y) in stem[::3]:
        put(int(round(x)) + 1, int(round(y)), '7a6634', over=False)
    leaves = ['3e6a2a', '5e8c34', '86b04a', 'b6d070']
    # drooping strands from points along the stem
    for k, t0 in enumerate((0.35, 0.5, 0.62, 0.74, 0.84, 0.93, 1.0)):
        sx, sy = stem[min(39, int(t0 * 39))]
        length = 10 + int(rng.randint(0, 8))
        side = -1 if k % 2 == 0 else 1
        px, py = sx, sy
        for j in range(length):
            # arc out a little then hang straight down
            dx = side * (0.65 if j < 3 else 0.12) + rng.uniform(-0.15, 0.15)
            px += dx
            py += 1.0
            ix, iy = int(round(px)), int(round(py))
            put(ix, iy, '6a7a30' if j < length - 2 else '86b04a')
            if j >= 1 and j % 2 == 1:
                lx = ix + (1 if (j // 2) % 2 == 0 else -1)
                put(lx, iy, leaves[1 + (j + k) % 3], over=False)
            if j % 3 == 2:
                put(ix, iy, leaves[2 + (k % 2)])
    # a few leaves on the stem itself
    for (x, y) in stem[30::3]:
        put(int(round(x)) - 1, int(round(y)) - 1, leaves[3], over=False)
    save(arr, 'willow_branch')


def make_zhu():
    w, h = 72, 18
    arr = np.zeros((h, w, 4), np.uint8)

    def put(x, y, c):
        if 0 <= x < w and 0 <= y < h:
            arr[y, x, :3] = rgb(c)
            arr[y, x, 3] = 255
    wood_top = ['5a3418', '74462a', '8e5a34', 'a87244', 'c48c56']
    # body top surface: rows 4..10, x 2..57 ; neck x 58..66 rows 6..8 ; head x 66..70 rows 3..12
    for x in range(2, 58):
        for y in range(4, 11):
            v = 0.75 - (y - 4) * 0.07
            if x < 6:
                v -= 0.15
            put(x, y, wood_top[int(max(0, min(4, round(v * 4))))])
    # wood grain streaks
    for x in range(4, 56, 5):
        put(x, 5 + (x // 5) % 5, '6a4024')
        put(x + 1, 5 + (x // 5) % 5, '6a4024')
    # front face of the body (darker)
    for x in range(2, 58):
        put(x, 11, '4a2a14')
        put(x, 12, '3a2010')
    # neck
    for x in range(58, 67):
        put(x, 6, 'a87244'); put(x, 7, '8e5a34'); put(x, 8, '74462a'); put(x, 9, '3a2010')
    # head block (string anchor) with lacquer cap
    for x in range(66, 71):
        for y in range(3, 12):
            put(x, y, '2a1a12' if y < 5 else ('5a3418' if x < 68 else '3a2010'))
    put(67, 4, 'a82a1e'); put(68, 4, 'a82a1e')
    # strings: three silk strings from the tail (x=5) converging to the neck
    for (y0, y1) in ((5.0, 6.6), (7.0, 7.2), (9.0, 7.8)):
        for x in range(6, 67):
            t = (x - 6) / 60.0
            y = y0 + (y1 - y0) * t
            put(x, int(round(y)), 'e2d4b0' if x % 9 else 'c8b890')
    # bridges (柱) near the tail
    for (x, y) in ((12, 5), (15, 7), (18, 8), (21, 10)):
        put(x, y, 'e8d8b0'); put(x, y + 1, '3a2010')
    # tail end cap
    for y in range(4, 13):
        put(1, y, '2a1a12')
    # low stand: two lacquered trestles
    for x0 in (8, 48):
        for x in range(x0, x0 + 8):
            put(x, 13, '2a1612')
        for y in range(14, 17):
            put(x0 + 1, y, '3a2018'); put(x0 + 6, y, '3a2018')
        put(x0 + 1, 13, 'a82a1e'); put(x0 + 6, 13, 'a82a1e')
    # bamboo striker resting in front
    for i in range(30):
        x = 22 + i
        y = 16 - int(i * 3 / 29.0 + 0.5)
        c = '8a8440' if i % 7 == 0 else 'cfc47a'
        put(x, y, c)
        put(x, y + 1, '6e6a30')
    outline(arr, '1a0e08')
    save(arr, 'zhu')


# =========================================================== bronze pillar
def make_bronze_pillar():
    w, h = 64, 430
    arr = np.zeros((h, w, 4), np.uint8)
    L = np.array([-0.55, -0.25, 0.8])
    L = L / np.linalg.norm(L)
    bronze = ['0d0b08', '17130e', '221c14', '30271b', '423523', '56462d', '6e5a38', '8c7446']
    patina = ['16201a', '223028', '2e4234', '3e5844']
    gold = ['5a4218', '8a6a2a', 'b8923e', 'e0bc5e']
    rng = np.random.RandomState(3)
    # smooth noise for patina streaks
    nz = rng.rand(h // 8 + 2, w // 8 + 2)
    noise = np.array(Image.fromarray((nz * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255.0

    def setp(x, y, c):
        if 0 <= x < w and 0 <= y < h:
            arr[y, x, :3] = c
            arr[y, x, 3] = 255

    def cyl(x, cx, r):
        u = (x + 0.5 - cx) / r
        u = max(-1.0, min(1.0, u))
        nzz = math.sqrt(max(0.0, 1 - u * u))
        return max(0.0, u * L[0] + nzz * L[2])
    # ---- shaft
    y_top, y_bot = 34, 384
    cx, r = 32.0, 22.0
    for y in range(y_top, y_bot):
        for x in range(10, 54):
            v = 0.08 + 0.78 * cyl(x, cx, r)
            pv = noise[y, x]
            if pv > 0.8 and 0.3 < v < 0.75:
                # sparse verdigris streaks, only in the mid tones
                setp(x, y, quantize(min(1, (v - 0.25) * 1.2), patina, x, y, 0.4))
            else:
                setp(x, y, quantize(v * 0.82, bronze, x, y, 0.55))
    # cloud scrolls (祥云) faintly cast in the background
    for (cyy, cxx, s) in ((124, 18, 1), (204, 45, -1), (292, 19, 1), (344, 44, -1), (164, 43, -1), (252, 18, 1)):
        for a in range(0, 330, 12):
            rr = 1.5 + a / 90.0
            px = int(round(cxx + s * rr * math.cos(math.radians(a))))
            py = int(round(cyy + rr * math.sin(math.radians(a))))
            if 11 <= px < 53:
                setp(px, py, rgb(bronze[5]))
                if 11 <= px + 1 < 53:
                    setp(px + 1, py + 1, rgb(bronze[1]))
    # ---- dragon relief: thick sinuous body climbing the front face
    relief = ['0d0b08', '2a2218', '46392a', '665238', '8c703e', 'b8923e', 'dcb45a', 'f4d886']
    samples = []
    N = 1800
    y_head, y_tail = 84, 374
    for i in range(N):
        t = i / (N - 1.0)
        y = y_tail + (y_head - y_tail) * t
        amp = 13.0 * (0.45 + 0.55 * min(1.0, t * 1.6))
        x = cx + amp * math.sin(t * math.pi * 3.0 + 0.4)
        rad = 1.4 + 4.6 * min(1.0, t * 4.0)
        if t > 0.88:
            rad *= 1.0 - (t - 0.88) * 1.2
        samples.append((x, y, rad, t))
    zbuf = np.full((h, w), -1.0)
    body = {}
    for k, (x, y, rad, t) in enumerate(samples):
        x0, x1 = int(x - rad - 1), int(x + rad + 2)
        y0, y1 = int(y - rad - 1), int(y + rad + 2)
        kk = min(len(samples) - 1, k + 1)
        tx, ty = samples[kk][0] - samples[max(0, k - 1)][0], samples[kk][1] - samples[max(0, k - 1)][1]
        tl = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / tl, tx / tl
        if nx > 0:
            nx, ny = -nx, -ny           # across<0 is always the left (lit) side
        for qy in range(y0, y1):
            for qx in range(x0, x1):
                dx, dy = qx + 0.5 - x, qy + 0.5 - y
                d = math.hypot(dx, dy)
                if d <= rad:
                    depth = t * 0.001 + (1.0 - d / rad) * 0.5
                    if depth > zbuf[qy, qx]:
                        zbuf[qy, qx] = depth
                        across = (dx * nx + dy * ny) / rad
                        body[(qx, qy)] = (across, t, d / rad)
    for (qx, qy), (across, t, dn) in body.items():
        if not (10 <= qx < 54):
            continue
        nzz = math.sqrt(max(0.0, 1 - min(1.0, dn) ** 2))
        lit = max(0.0, across * 0.62 + nzz * 0.78)     # across>0 = toward the light (left)
        arc = t * 330.0
        v = 0.15 + 0.8 * lit
        # scales: offset rows of small arcs along the body
        ph = (arc + abs(across) * 2.2) % 4.0
        if ph < 0.9 and dn < 0.8:
            v -= 0.22
        if dn > 0.84:
            c = rgb(relief[0])
        else:
            c = quantize(max(0.0, min(1.0, v)), relief[1:], qx, qy, 0.35)
        setp(qx, qy, c)
    # dorsal spikes on the outer (right/shadow) side
    for k in range(60, N - 120, 34):
        x, y, rad, t = samples[k]
        x2, y2, _, _ = samples[min(N - 1, k + 6)]
        tx, ty = x2 - x, y2 - y
        tl = math.hypot(tx, ty) or 1.0
        nx, ny = ty / tl, -tx / tl
        if nx < 0:
            nx, ny = -nx, -ny
        for i in range(3):
            setp(int(round(x + nx * (rad + i))), int(round(y + ny * (rad + i) - i)), rgb(relief[5 - i]))
    # claws (three-toed) at three points, alternating sides
    for tc, s in ((0.32, -1), (0.52, 1), (0.74, -1)):
        x, y, rad, t = samples[int(tc * (N - 1))]
        bx = int(round(x + s * rad))
        by = int(round(y))
        leg = [(s * 1, 0), (s * 2, 1), (s * 3, 1), (s * 4, 2)]
        for (dx, dy) in leg:
            setp(bx + dx, by + dy, rgb(relief[5]))
            setp(bx + dx, by + dy + 1, rgb(relief[2]))
        for (dx, dy) in ((s * 5, 1), (s * 5, 3), (s * 6, 2)):
            setp(bx + dx, by + dy, rgb(relief[7]))
    # dragon head at the top end, snout to the left, mane flowing right
    head = [
        '..........oo..oo........',
        '.........oGGooGGo.......',
        '........oGHGooGHGo......',
        '.......ooGGGGGGGGoo.....',
        '....oooGGGGGGGGGGGGoo...',
        '..ooGGGGGGGGGGGGGGGGGo..',
        '.oGGGGGGGGoeeoGGGGGggGo.',
        'oGGHHGGGGGGooGGGGGGGggo.',
        'oWWWWGGGGGGGGGGGGGGGggo.',
        '.oWwWWooGGGGGGGGGGGggo..',
        '..ooRRRRoGGGGGGGGGggo...',
        '..oWRRRoGGGGGGGGgggo....',
        '...oWWoogggggggggoo.....',
        '....oo..ooooooooo.......',
    ]
    hl = {'G': relief[5], 'H': relief[7], 'g': relief[3], 'o': relief[0], 'e': 'e84a2a', 'W': 'ece0c0',
          'w': 'b8ac90', 'R': '8a1e14'}
    hx0, hy0 = int(round(samples[-1][0])) - 12, int(round(samples[-1][1])) - 10
    for j, row in enumerate(head):
        for i, ch in enumerate(row):
            if ch != '.':
                setp(hx0 + i, hy0 + j, rgb(hl[ch]))
    # mane / whiskers streaming back and down
    for i in range(9):
        setp(hx0 + 21 + i // 2, hy0 + 6 + i, rgb(relief[6] if i % 3 else relief[4]))
        setp(hx0 + 22 + i // 2, hy0 + 6 + i, rgb(relief[2]))
    for i in range(6):
        setp(hx0 - 1 - i, hy0 + 9 + i // 2, rgb(relief[6]))
    # ---- rings
    for (ry, rh) in ((34, 5), (376, 6), (110, 2), (300, 2)):
        for y in range(ry, ry + rh):
            for x in range(9, 55):
                v = 0.2 + 0.8 * cyl(x, cx, 23.0)
                c = quantize(v, gold if rh > 2 else bronze[2:], x, y, 0.4)
                if y == ry or y == ry + rh - 1:
                    c = rgb(bronze[1])
                setp(x, y, c)
    # ---- capital: bracket and top slab
    for y in range(0, 34):
        if y < 8:
            xa, xb = 0, 64
        elif y < 26:
            k = (y - 8) / 18.0
            xa = int(round(2 + 6 * k))
            xb = 64 - xa
        else:
            xa, xb = 8, 56
        for x in range(xa, xb):
            v = 0.15 + 0.85 * cyl(x, 32.0, (xb - xa) / 2.0 + 0.5)
            if y < 8:
                v *= 0.9 if y > 1 else 1.1
            c = quantize(min(1.0, v * 0.9), bronze, x, y, 0.6)
            setp(x, y, c)
        if 8 <= y < 26 and (y - 8) % 6 == 0:
            for x in range(xa, xb):
                setp(x, y, rgb(bronze[1]))
    # gold rim on the slab + taotie-like motif dots
    for x in range(0, 64):
        setp(x, 7, rgb(gold[1] if x % 4 else gold[2]))
        setp(x, 0, rgb(bronze[2]))
    for x in range(14, 50, 6):
        for y in (14, 20):
            setp(x, y, rgb(gold[2]))
            setp(x + 1, y, rgb(gold[1]))
    # ---- stone base: drum plinth + square block
    stone = ['3a3a38', '545450', '6e6e68', '8a8a82', 'a6a59c', 'c2c0b6']
    for y in range(382, 410):
        k = (y - 382) / 28.0
        half = 24 + 6 * math.sin(k * math.pi)
        xa, xb = int(round(32 - half)), int(round(32 + half))
        for x in range(xa, xb):
            v = 0.2 + 0.8 * cyl(x, 32.0, half)
            v *= 0.92 + 0.08 * math.cos(k * math.pi)
            setp(x, y, quantize(v, stone, x, y, 0.6))
    # lotus petals carved on the drum
    for i in range(7):
        px = 8 + i * 8
        for j in range(6):
            yy = 392 + j
            for dx in range(-3 + j // 2, 4 - j // 2):
                xx = px + dx
                if 0 <= xx < 64 and arr[yy, xx, 3]:
                    if abs(dx) == 3 - j // 2:
                        setp(xx, yy, rgb(stone[1]))
    for y in range(410, 430):
        for x in range(0, 64):
            v = 0.3 + 0.6 * cyl(x, 32.0, 34.0)
            if y == 410:
                v = 0.95
            setp(x, y, quantize(v, stone, x, y, 0.6))
    for x in range(0, 64):
        setp(x, 429, rgb(stone[0]))
    # cracks / weathering on the block
    for (x, y) in ((12, 414), (13, 415), (13, 416), (14, 417), (48, 420), (49, 421), (49, 422)):
        setp(x, y, rgb(stone[1]))
    # outline the silhouette
    a = arr[..., 3] > 0
    edge = a & ~sc.erode(a, 1)
    arr[edge & (np.arange(h)[:, None] < 382), :3] = rgb('080604')
    arr[edge & (np.arange(h)[:, None] >= 382), :3] = rgb('22221f')
    save(arr, 'bronze_pillar')


# =========================================================== red seal
def make_seal():
    S = 4
    n = 64
    big = n * S
    rng = np.random.RandomState(11)
    m = Image.new('L', (big, big), 0)
    d = ImageDraw.Draw(m)
    # rough square block
    pts = []
    for i in range(40):
        t = i / 40.0
        side = int(t * 4)
        f = (t * 4) - side
        j1 = rng.uniform(-5, 5)
        if side == 0:
            pts.append((14 + f * 228, 12 + j1))
        elif side == 1:
            pts.append((244 + j1, 12 + f * 230))
        elif side == 2:
            pts.append((244 - f * 230, 244 + j1))
        else:
            pts.append((12 + j1, 244 - f * 232))
    d.polygon(pts, fill=255)
    block = np.asarray(m, np.float32) / 255.0
    # glyph
    g = Image.new('L', (big, big), 0)
    dg = ImageDraw.Draw(g)
    font = ImageFont.truetype(FONT_XINGKA, 216)
    bb = dg.textbbox((0, 0), '荆', font=font)
    gw, gh = bb[2] - bb[0], bb[3] - bb[1]
    # fit the glyph into the inner field (~172 px of 256)
    dg.text(((big - gw) / 2 - bb[0], (big - gh) / 2 - bb[1]), '荆', font=font, fill=255)
    g = g.filter(ImageFilter.MaxFilter(7))          # carve the strokes bolder (白文 cut)
    glyph = np.asarray(g, np.float32) / 255.0
    small = lambda a: a.reshape(n, S, n, S).mean((1, 3))
    blk = small(block) > 0.5
    gly = small(glyph) > 0.45
    # wear: chip the edges and speckle the field lightly
    noise = rng.rand(n, n)
    edge = blk & ~sc.erode(blk, 2)
    blk = blk & ~(edge & (noise < 0.16))
    speck = rng.rand(n, n) < 0.012
    out = np.zeros((n, n, 4), np.uint8)
    reds = ['9e1c16', 'b82820', 'c8322a', 'd43c30']
    tex = rng.rand(n // 4 + 2, n // 4 + 2)
    texn = np.array(Image.fromarray((tex * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC), np.float32) / 255.0
    for y in range(n):
        for x in range(n):
            if not blk[y, x]:
                continue
            if gly[y, x]:
                out[y, x] = rgb('f6efe2') + (255,)
            elif speck[y, x] and not edge[y, x]:
                out[y, x] = rgb('e8d6c8') + (255,)
            else:
                out[y, x, :3] = quantize(0.25 + 0.6 * texn[y, x], reds, x, y, 0.3)
                out[y, x, 3] = 255
    # thin worn white inner border
    inner = sc.erode(blk, 3) & ~sc.erode(blk, 4)
    for y, x in zip(*np.nonzero(inner)):
        if noise[y, x] > 0.25:
            out[y, x] = rgb('f0e4d6') + (255,)
    save(out, 'seal_red')


# =========================================================== the silk map of 督亢
class Canvas:
    def __init__(self, w, h, S, base):
        self.w, self.h, self.S = w, h, S
        self.rgb = np.zeros((h * S, w * S, 3), np.float32) + np.array(base, np.float32)

    def mask(self):
        return Image.new('L', (self.w * self.S, self.h * self.S), 0)

    def blend(self, m, color, opacity=1.0):
        if isinstance(m, Image.Image):
            m = np.asarray(m, np.float32) / 255.0
        a = np.clip(m * opacity, 0.0, 1.0)[..., None]
        self.rgb = self.rgb * (1.0 - a) + np.array(color, np.float32) * a

    def down(self):
        S = self.S
        return self.rgb.reshape(self.h, S, self.w, S, 3).mean((1, 3))


def smooth_noise(w, h, cell, seed):
    rng = np.random.RandomState(seed)
    g = rng.rand(h // cell + 3, w // cell + 3)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize(((w // cell + 3) * cell, (h // cell + 3) * cell), Image.BICUBIC)
    return np.asarray(im, np.float32)[:h, :w] / 255.0


def brush(c, pts, width, color, opacity=0.9, dry=0.35, seed=0, taper=True):
    """Variable-width brush stroke along a polyline (canvas coords at 1x)."""
    S = c.S
    m = c.mask()
    d = ImageDraw.Draw(m)
    # resample the polyline
    P = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        L = max(1, int(math.hypot(x1 - x0, y1 - y0) * 3))
        for k in range(L):
            t = k / float(L)
            P.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    P.append(pts[-1])
    n = len(P)
    rng = np.random.RandomState(seed)
    for i, (x, y) in enumerate(P):
        t = i / max(1.0, n - 1.0)
        wv = width
        if taper:
            wv *= min(1.0, 0.35 + t * 4.0) * min(1.0, 0.25 + (1.0 - t) * 3.0)
        wv *= 0.85 + 0.3 * rng.rand()
        r = max(0.6, wv * 0.5) * S
        d.ellipse((x * S - r, y * S - r, x * S + r, y * S + r), fill=255)
    a = np.asarray(m, np.float32) / 255.0
    if dry > 0:
        nz = smooth_noise(c.w * S, c.h * S, 3, seed + 101)
        streak = smooth_noise(c.w * S, c.h * S, 9, seed + 202)
        a = a * np.clip(1.0 - dry * (nz * 1.2 + streak * 0.6 - 0.5), 0.0, 1.0)
    c.blend(a, color, opacity)


def wash(c, poly, color, opacity, blur=3.0, seed=0, grain=0.4):
    S = c.S
    m = c.mask()
    ImageDraw.Draw(m).polygon([(x * S, y * S) for (x, y) in poly], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(blur * S))
    a = np.asarray(m, np.float32) / 255.0
    if grain > 0:
        nz = smooth_noise(c.w * S, c.h * S, 6, seed + 7)
        a = a * (1.0 - grain + grain * 1.6 * nz)
    c.blend(a, color, opacity)


def text(c, s, x, y, size, color, font=FONT_XINGKA, opacity=0.92, vertical=False, seed=0):
    S = c.S
    m = c.mask()
    d = ImageDraw.Draw(m)
    f = ImageFont.truetype(font, int(size * S))
    if vertical:
        yy = y
        for ch in s:
            bb = d.textbbox((0, 0), ch, font=f)
            d.text((x * S - (bb[2] - bb[0]) / 2 - bb[0], yy * S - bb[1]), ch, font=f, fill=255)
            yy += size * 1.02
    else:
        d.text((x * S, y * S), s, font=f, fill=255)
    a = np.asarray(m, np.float32) / 255.0
    nz = smooth_noise(c.w * S, c.h * S, 2, seed + 55)
    a = a * (0.8 + 0.25 * nz)
    c.blend(a, color, opacity)


def mountain_range(c, x0, x1, base_y, peaks, seed, ink=(38, 34, 30), tint=(92, 128, 116)):
    rng = np.random.RandomState(seed)
    xs = np.arange(x0, x1 + 0.01, 0.5)

    def ridge(x):
        v = 0.0
        for (px, ph, pw) in peaks:
            u = (x - px) / pw
            if abs(u) < 1.0:
                v = max(v, ph * (1.0 - abs(u)) ** 1.35)
        return v
    tops = np.array([base_y - ridge(x) - 0.8 * math.sin(x * 0.7 + seed) for x in xs])
    # body wash (ink + mineral tint), stronger near the ridge
    poly = [(x, t) for x, t in zip(xs, tops)] + [(x1, base_y + 2), (x0, base_y + 2)]
    wash(c, poly, tint, 0.38, blur=1.2, seed=seed, grain=0.5)
    wash(c, [(x, t + 1.5) for x, t in zip(xs, tops)] + [(x1, base_y - 2), (x0, base_y - 2)], ink, 0.16,
         blur=2.5, seed=seed + 1)
    # ridge strokes per peak (two sides, dry brush)
    for (px, ph, pw) in peaks:
        left = [(px - pw + k * pw / 6.0, base_y - ridge(px - pw + k * pw / 6.0)) for k in range(7)]
        right = [(px + k * pw / 6.0, base_y - ridge(px + k * pw / 6.0)) for k in range(7)]
        brush(c, left, 1.6, ink, 0.85, dry=0.45, seed=int(px * 7) % 997)
        brush(c, right, 1.3, ink, 0.75, dry=0.55, seed=int(px * 11) % 997)
        # texture strokes (披麻皴) down the slopes
        for k in range(int(ph / 2.5)):
            sx = px + rng.uniform(-pw * 0.7, pw * 0.7)
            sy = base_y - ridge(sx) + rng.uniform(1.0, 3.0)
            if sy > base_y - 1:
                continue
            ln = rng.uniform(3, 7)
            ang = (1 if sx > px else -1) * rng.uniform(0.35, 0.8)
            brush(c, [(sx, sy), (sx + math.sin(ang) * ln * 0.5, sy + ln)], 0.7, ink, 0.45, dry=0.6,
                  seed=int(sx * 13 + k) % 997)
        # moss dots (苔点) on the peaks
        for k in range(3):
            dx = rng.uniform(-pw * 0.3, pw * 0.3)
            brush(c, [(px + dx, base_y - ridge(px + dx) + 0.6), (px + dx + 0.3, base_y - ridge(px + dx) + 0.9)],
                  1.4, ink, 0.9, dry=0.0, taper=False)


def river(c, pts, width, seed):
    # pale blue wash band + two ink banks
    brush(c, pts, width * 2.6, (120, 160, 168), 0.35, dry=0.2, seed=seed, taper=False)
    brush(c, pts, width, (64, 92, 104), 0.55, dry=0.35, seed=seed + 1)
    off = [(x, y + width * 0.9) for (x, y) in pts]
    brush(c, off, 0.6, (40, 40, 40), 0.35, dry=0.6, seed=seed + 2)


def walled_town(c, x, y, wdt, hgt, seed, big=False):
    ink = (30, 28, 26)
    # wall square drawn with a brush (four strokes), gate gap on the south side
    brush(c, [(x, y), (x + wdt, y)], 1.1, ink, 0.9, dry=0.25, seed=seed, taper=False)
    brush(c, [(x + wdt, y), (x + wdt, y + hgt)], 1.1, ink, 0.9, dry=0.25, seed=seed + 1, taper=False)
    brush(c, [(x, y), (x, y + hgt)], 1.1, ink, 0.9, dry=0.25, seed=seed + 2, taper=False)
    g = wdt * 0.5
    brush(c, [(x, y + hgt), (x + g - 1.5, y + hgt)], 1.1, ink, 0.9, dry=0.25, seed=seed + 3, taper=False)
    brush(c, [(x + g + 1.5, y + hgt), (x + wdt, y + hgt)], 1.1, ink, 0.9, dry=0.25, seed=seed + 4, taper=False)
    # crenellations
    k = x + 1.5
    while k < x + wdt - 1:
        brush(c, [(k, y - 1.2), (k, y)], 0.7, ink, 0.8, dry=0.0, taper=False)
        k += 2.5
    # red roof / palace mark inside
    wash(c, [(x + 2, y + 2), (x + wdt - 2, y + 2), (x + wdt - 2, y + hgt - 2), (x + 2, y + hgt - 2)],
         (190, 120, 70), 0.25, blur=0.6, seed=seed)
    brush(c, [(x + wdt * 0.5 - 2, y + hgt * 0.45), (x + wdt * 0.5 + 2, y + hgt * 0.45)], 1.0, (160, 40, 30), 0.85,
          dry=0.0, taper=False)
    if big:
        brush(c, [(x - 2.5, y - 2.5), (x + wdt + 2.5, y - 2.5), (x + wdt + 2.5, y + hgt + 2.5),
                  (x - 2.5, y + hgt + 2.5), (x - 2.5, y - 2.5)], 0.8, ink, 0.6, dry=0.4, seed=seed + 9, taper=False)


def fields(c, x, y, w, h, cols, rows, seed, tint):
    rng = np.random.RandomState(seed)
    ink = (60, 56, 48)
    for i in range(cols):
        for j in range(rows):
            fx = x + i * w / cols
            fy = y + j * h / rows
            tt = tint if (i + j) % 2 == 0 else (tint[0] + 18, tint[1] + 10, tint[2] - 12)
            wash(c, [(fx + 0.6, fy + 0.6), (fx + w / cols - 0.6, fy + 0.6), (fx + w / cols - 0.6, fy + h / rows - 0.6),
                     (fx + 0.6, fy + h / rows - 0.6)], tt, 0.22 + 0.1 * rng.rand(), blur=0.5, seed=seed + i * 7 + j)
    for i in range(cols + 1):
        brush(c, [(x + i * w / cols, y), (x + i * w / cols, y + h)], 0.5, ink, 0.4, dry=0.5, seed=seed + i, taper=False)
    for j in range(rows + 1):
        brush(c, [(x, y + j * h / rows), (x + w, y + j * h / rows)], 0.5, ink, 0.4, dry=0.5, seed=seed + 40 + j,
              taper=False)


def trees(c, cx, cy, n, seed, spread=8.0):
    rng = np.random.RandomState(seed)
    S = c.S
    for k in range(n):
        x = cx + rng.uniform(-spread, spread)
        y = cy + rng.uniform(-spread * 0.4, spread * 0.4)
        brush(c, [(x, y + 3.2), (x, y + 0.8)], 0.6, (46, 38, 30), 0.75, dry=0.0, taper=False)
        m = c.mask()
        d = ImageDraw.Draw(m)
        for j in range(3):
            ox, oy = rng.uniform(-1.0, 1.0), rng.uniform(-1.6, 0.2)
            r = rng.uniform(1.1, 1.6) * S
            d.ellipse(((x + ox) * S - r, (y + oy) * S - r, (x + ox) * S + r, (y + oy) * S + r), fill=255)
        c.blend(m, (52, 70, 52), 0.62)


def road(c, pts, seed):
    # dashed ink line
    P = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        L = int(math.hypot(x1 - x0, y1 - y0))
        for k in range(L):
            t = k / float(max(1, L))
            P.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    for i in range(0, len(P) - 2, 5):
        brush(c, [P[i], P[i + 2]], 0.6, (70, 56, 44), 0.6, dry=0.0, taper=False)


def paint_dagger(c, x0, y0, length, angle_deg, seed=5):
    """A detailed bronze dagger lying on the silk (point toward -x of its axis)."""
    S = c.S
    a = math.radians(angle_deg)
    ux, uy = math.cos(a), math.sin(a)          # from point to pommel
    nx, ny = -uy, ux
    # shadow
    sh = c.mask()
    d = ImageDraw.Draw(sh)
    pts = [(x0 + nx * 4 + 2, y0 + ny * 4 + 3), (x0 + ux * length + nx * 5 + 2, y0 + uy * length + ny * 5 + 3),
           (x0 + ux * length - nx * 5 + 2, y0 + uy * length - ny * 5 + 3)]
    d.polygon([(p[0] * S, p[1] * S) for p in pts], fill=255)
    sh = sh.filter(ImageFilter.GaussianBlur(2.2 * S))
    c.blend(sh, (60, 44, 30), 0.45)

    def poly(points, color, op=1.0):
        m = c.mask()
        ImageDraw.Draw(m).polygon([(px * S, py * S) for (px, py) in points], fill=255)
        c.blend(m, color, op)

    def P(s, t):
        return (x0 + ux * s + nx * t, y0 + uy * s + ny * t)
    blade = 0.62 * length
    bw = 5.0
    # blade outline then body
    poly([P(-1.2, 0), P(blade * 0.18, -bw * 0.75 - 1), P(blade + 1, -bw - 1), P(blade + 1, bw + 1),
          P(blade * 0.18, bw * 0.75 + 1)], (28, 20, 12))
    poly([P(0, 0), P(blade * 0.18, -bw * 0.75), P(blade, -bw), P(blade, 0)], (214, 170, 92))     # lit half
    poly([P(0, 0), P(blade * 0.18, bw * 0.75), P(blade, bw), P(blade, 0)], (140, 96, 44))        # shadow half
    # sharpened edges: pale with a faint blue-green poison sheen
    poly([P(0.5, 0), P(blade * 0.18, -bw * 0.75 + 0.2), P(blade, -bw + 0.2), P(blade, -bw + 1.4),
          P(blade * 0.2, -bw * 0.75 + 1.3)], (196, 214, 206), 0.9)
    poly([P(0.5, 0), P(blade * 0.18, bw * 0.75 - 0.2), P(blade, bw - 0.2), P(blade, bw - 1.2),
          P(blade * 0.2, bw * 0.75 - 1.1)], (110, 140, 132), 0.8)
    # central ridge
    brush(c, [P(2, 0), P(blade - 1, 0)], 1.2, (250, 226, 150), 0.95, dry=0.0, taper=False)
    brush(c, [P(2, 0.9), P(blade - 1, 0.9)], 0.6, (100, 66, 30), 0.7, dry=0.0, taper=False)
    # guard
    g0 = blade
    poly([P(g0 - 1, -bw - 3), P(g0 + 4, -bw - 3), P(g0 + 4, bw + 3), P(g0 - 1, bw + 3)], (28, 20, 12))
    poly([P(g0, -bw - 2), P(g0 + 3, -bw - 2), P(g0 + 3, bw + 2), P(g0, bw + 2)], (190, 140, 64))
    poly([P(g0, 0), P(g0 + 3, 0), P(g0 + 3, bw + 2), P(g0, bw + 2)], (130, 88, 40))
    # grip wrapped with dark cord, red accents
    gl0, gl1 = g0 + 4, length - 7
    poly([P(gl0, -2.8), P(gl1, -2.8), P(gl1, 2.8), P(gl0, 2.8)], (24, 14, 10))
    k = gl0
    i = 0
    while k < gl1 - 1:
        col = (70, 36, 26) if i % 2 == 0 else (130, 40, 30)
        poly([P(k + 0.4, -2.2), P(k + 1.8, -2.2), P(k + 2.6, 2.2), P(k + 1.2, 2.2)], col)
        k += 2.4
        i += 1
    # ring pommel
    cxp, cyp = P(length - 3.5, 0)
    m = c.mask()
    dd = ImageDraw.Draw(m)
    R = 4.6 * S
    dd.ellipse((cxp * S - R, cyp * S - R, cxp * S + R, cyp * S + R), fill=255)
    c.blend(m, (28, 20, 12))
    m = c.mask()
    dd = ImageDraw.Draw(m)
    R = 3.6 * S
    dd.ellipse((cxp * S - R, cyp * S - R, cxp * S + R, cyp * S + R), fill=255)
    R2 = 1.6 * S
    dd.ellipse((cxp * S - R2, cyp * S - R2, cxp * S + R2, cyp * S + R2), fill=0)
    c.blend(m, (200, 150, 70))
    # specular glints
    for s in (blade * 0.35, blade * 0.7):
        gx, gy = P(s, -bw * 0.45)
        brush(c, [(gx - 0.8, gy), (gx + 0.8, gy)], 0.9, (255, 246, 210), 0.9, dry=0.0, taper=False)


def make_map(with_dagger):
    W, H, S = 640, 160, 4
    silk = (232, 216, 178)
    c = Canvas(W, H, S, silk)
    rng = np.random.RandomState(21)
    # --- silk ageing: blotches, darker edges, vertical creases
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32)
    vign = np.clip(1.0 - np.minimum(np.minimum(xx, W * S - xx) / (40 * S), np.minimum(yy, H * S - yy) / (14 * S)), 0, 1)
    c.blend(vign * 0.8, (186, 156, 112), 0.35)
    blot = smooth_noise(W * S, H * S, 60, 5)
    c.blend(np.clip((blot - 0.6) * 2.5, 0, 1), (196, 170, 126), 0.35)
    for k in range(1, 8):
        x = k * 76 + rng.uniform(-6, 6)
        m = c.mask()
        ImageDraw.Draw(m).line([(x * S, 0), (x * S, H * S)], fill=255, width=S)
        m = m.filter(ImageFilter.GaussianBlur(1.5 * S))
        c.blend(m, (200, 178, 136), 0.35)
        m2 = c.mask()
        ImageDraw.Draw(m2).line([((x + 1.2) * S, 0), ((x + 1.2) * S, H * S)], fill=255, width=S // 2)
        c.blend(m2.filter(ImageFilter.GaussianBlur(0.8 * S)), (246, 236, 210), 0.35)

    INK = (34, 30, 28)
    # --- rivers (易水 north, 巨马水 through the middle)
    yishui = [(70, 44), (110, 40), (150, 46), (190, 38), (240, 34), (300, 40), (360, 30), (420, 34), (470, 26), (530, 30)]
    juma = [(60, 112), (100, 104), (140, 112), (190, 100), (240, 104), (300, 96), (350, 106), (410, 98), (470, 110),
            (520, 104), (560, 112)]
    # --- mountains in the west and north-west
    mountain_range(c, 46, 210, 64, [(70, 34, 26), (100, 44, 30), (132, 30, 24), (160, 38, 28), (190, 22, 22)], 1)
    mountain_range(c, 52, 150, 96, [(66, 18, 18), (96, 24, 22), (124, 16, 18)], 2)
    mountain_range(c, 230, 330, 30, [(250, 14, 16), (282, 18, 20), (312, 12, 16)], 3)
    river(c, yishui, 1.6, 11)
    river(c, juma, 1.9, 12)
    # tributaries
    river(c, [(208, 62), (226, 80), (248, 96), (262, 102)], 0.9, 13)
    river(c, [(330, 44), (344, 64), (352, 84), (350, 104)], 0.8, 14)
    # --- the fertile plain of 督亢: fields
    fields(c, 222, 58, 48, 26, 4, 2, 31, (120, 150, 80))
    fields(c, 330, 112, 50, 22, 4, 2, 32, (150, 150, 84))
    fields(c, 244, 114, 52, 22, 4, 2, 33, (124, 154, 86))
    fields(c, 392, 118, 44, 18, 3, 2, 34, (150, 146, 80))
    fields(c, 404, 50, 46, 22, 3, 2, 35, (128, 150, 84))
    fields(c, 300, 52, 40, 16, 3, 1, 36, (138, 156, 90))
    # --- plain wash
    wash(c, [(214, 50), (470, 44), (500, 128), (220, 136)], (168, 150, 92), 0.10, blur=8, seed=41)
    # --- red dashed border around the ceded land of 督亢
    border = [(214, 50), (300, 44), (392, 46), (462, 56), (470, 96), (446, 134), (360, 140), (262, 140), (214, 120),
              (206, 84), (214, 50)]
    P = []
    for i in range(len(border) - 1):
        (x0, y0), (x1, y1) = border[i], border[i + 1]
        Ln = int(math.hypot(x1 - x0, y1 - y0))
        for k in range(Ln):
            t = k / float(max(1, Ln))
            P.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    for i in range(0, len(P) - 4, 7):
        brush(c, [P[i], P[i + 4]], 0.9, (176, 44, 32), 0.7, dry=0.2, taper=False, seed=i)
    # --- trees
    for (tx, ty, n, sd) in ((212, 76, 5, 1), (180, 92, 4, 2), (348, 90, 3, 3), (452, 86, 5, 4), (486, 60, 4, 5),
                            (300, 134, 4, 6), (196, 126, 4, 7), (120, 120, 4, 8)):
        trees(c, tx, ty, n, sd)
    # --- towns and roads
    road(c, [(164, 80), (214, 88), (262, 96), (298, 101)], 1)
    road(c, [(298, 101), (340, 76), (372, 58)], 2)
    road(c, [(304, 101), (360, 98), (418, 86)], 3)
    road(c, [(418, 86), (470, 74), (520, 70)], 4)
    walled_town(c, 146, 72, 18, 14, 61, big=True)    # 武阳 (燕下都)
    walled_town(c, 368, 50, 12, 10, 62)               # 涿
    walled_town(c, 292, 96, 12, 10, 63)               # 方城
    walled_town(c, 414, 78, 11, 9, 64)                # 范阳
    walled_town(c, 96, 32, 9, 8, 65)                  # 易
    for (vx, vy) in ((246, 92), (330, 126), (470, 92), (500, 60), (210, 112)):
        walled_town(c, vx, vy, 6, 5, int(vx))
    # --- marsh / reeds toward the eastern end
    for k in range(18):
        x = 470 + rng.uniform(0, 80)
        y = 118 + rng.uniform(-10, 14)
        brush(c, [(x, y + 2.5), (x + rng.uniform(-1, 1), y - 1.5)], 0.5, (70, 80, 60), 0.6, dry=0.2, taper=True,
              seed=k)
    # --- labels (STXINGKA has no traditional forms: simplified glyphs)
    LABEL = (26, 22, 20)
    WATER = (34, 58, 70)
    text(c, '督亢', 340, 70, 22, LABEL, FONT_XINGKA, 0.92, seed=1)
    text(c, '武阳', 140, 89, 11, LABEL, FONT_XINGKA, seed=2)
    text(c, '涿', 383, 39, 11, LABEL, FONT_XINGKA, seed=3)
    text(c, '方城', 278, 106, 10, LABEL, FONT_XINGKA, seed=4)
    text(c, '范阳', 428, 88, 10, LABEL, FONT_XINGKA, seed=5)
    text(c, '易', 108, 22, 10, LABEL, FONT_XINGKA, seed=6)
    text(c, '易水', 188, 20, 11, WATER, FONT_XINGKA, seed=7)
    text(c, '巨马水', 470, 112, 11, WATER, FONT_XINGKA, seed=8)
    text(c, '燕', 86, 126, 16, LABEL, FONT_XINGKA, seed=9)
    # --- title slip (题签) with a red seal
    wash(c, [(24, 16), (44, 16), (44, 96), (24, 96)], (242, 234, 210), 0.88, blur=0.3, grain=0.1, seed=50)
    brush(c, [(24, 16), (44, 16), (44, 96), (24, 96), (24, 16)], 0.5, (120, 100, 80), 0.6, dry=0.3, taper=False)
    text(c, '督亢地图', 34, 20, 17, (20, 18, 18), FONT_XINGKA, 0.95, vertical=True, seed=10)
    wash(c, [(28, 102), (40, 102), (40, 114), (28, 114)], (184, 40, 30), 0.88, blur=0.2, grain=0.3, seed=51)
    text(c, '燕', 34 - 5.0, 102.4, 10, (246, 226, 210), FONT_KAI, 0.9, seed=11)
    # --- end of the map: the plain fades out
    if with_dagger:
        paint_dagger(c, 492, 92, 104, -11.0)
    rgbf = c.down()
    # --- final pixel image: silk area + mountings
    out = np.zeros((H, W, 4), np.uint8)
    img = np.clip(np.round(rgbf), 0, 255).astype(np.uint8)
    out[..., :3] = img
    out[..., 3] = 255
    # weave texture
    weave = (np.indices((H, W)).sum(0) % 2).astype(np.float32)
    tex = (rng.rand(H, W).astype(np.float32) - 0.5) * 6 + (weave - 0.5) * 3
    out[..., :3] = np.clip(out[..., :3].astype(np.float32) + tex[..., None], 0, 255).astype(np.uint8)
    # brocade borders top/bottom (thin mounting silk)
    for y in list(range(0, 5)) + list(range(H - 5, H)):
        for x in range(W):
            base = (88, 104, 116) if (x // 3 + y) % 4 else (120, 136, 140)
            if y in (4, H - 5):
                base = (52, 60, 66)
            out[y, x, :3] = base
    # left stick (天杆) and right roller (轴) with knobs
    for x in range(0, 8):
        for y in range(0, H):
            v = 1.0 - abs(x - 3) / 4.0
            out[y, x, :3] = (int(40 + 60 * v), int(26 + 40 * v), int(16 + 24 * v))
    for x in range(W - 14, W):
        for y in range(0, H):
            v = 1.0 - abs(x - (W - 9)) / 6.0
            out[y, x, :3] = (int(34 + 70 * v), int(22 + 46 * v), int(14 + 28 * v))
    # jade knob caps on the roller
    for (y0, y1) in ((0, 6), (H - 6, H)):
        for y in range(y0, y1):
            for x in range(W - 15, W):
                v = 1.0 - abs(x - (W - 9)) / 7.0
                out[y, x, :3] = (int(80 + 120 * v), int(120 + 110 * v), int(100 + 96 * v))
    out[:, 8, :3] = (30, 22, 16)
    out[:, W - 15, :3] = (30, 22, 16)
    save(out, 'map_scroll_open' if with_dagger else 'map_scroll_open_nodagger')


ALL = {
    'dagger': make_dagger, 'medicine_bag': make_medicine_bag, 'map_box': make_map_box, 'head_box': make_head_box,
    'wine_jar': make_wine_jar, 'map_scroll_rolled': make_map_scroll_rolled, 'crossbow': make_crossbow,
    'willow_branch': make_willow_branch, 'zhu': make_zhu, 'seal_red': make_seal,
    'bronze_pillar': make_bronze_pillar,
    'map_scroll_open': lambda: make_map(True), 'map_scroll_open_nodagger': lambda: make_map(False),
}

if __name__ == '__main__':
    ids = sys.argv[1:] or list(ALL.keys())
    for k in ids:
        ALL[k]()
