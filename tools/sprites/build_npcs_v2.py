"""Hand-built pixel NPCs (百姓 / 秦兵 / 郎中 / 官吏 / 左右 ...), drawn natively at the
heroes' pixel density in the same three-quarter side view, all facing RIGHT.

Every character is its own drawing (silhouette, costume, prop, palette) built
from a small articulated rig, so no two NPC types share a sheet.

Output (editable art): res://assets/美术素材/人物_NPC/<id>/{idle,walk,portrait}.png
Manifests:             res://assets/characters/<id>/sprite.json
Run:  python build_npcs_v2.py [id ...]      (preview -> tools/sprites/_work/npcs_v2_preview.png)
"""
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject'
OUT = ROOT + '/assets/美术素材/人物_NPC'
RES = 'res://assets/美术素材/人物_NPC/'
W, H = 96, 120
AX, AY = 48, 110          # feet anchor inside a cell
IDLE_N, WALK_N = 6, 8


# ------------------------------------------------------------------ pixels

def hexc(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def tone(c, k, tint=(0, 0, 0)):
    return tuple(int(max(0, min(255, c[i] * k + tint[i]))) for i in range(3))


def ramp(base):
    b = hexc(base) if isinstance(base, str) else base
    return {'line': tone(b, 0.34, (6, 2, 10)), 'dark': tone(b, 0.70, (0, 0, 6)), 'base': b,
            'light': tone(b, 1.16, (8, 6, 0))}


def shift(m, dx, dy):
    out = np.zeros_like(m)
    h, w = m.shape
    ys0, ys1 = max(0, dy), min(h, h + dy)
    xs0, xs1 = max(0, dx), min(w, w + dx)
    out[ys0:ys1, xs0:xs1] = m[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
    return out


class Cel:
    def __init__(self):
        self.px = np.zeros((H, W, 4), np.uint8)

    # --- masks (figure space: x right, y up from the feet as negative numbers)
    def _im(self):
        return Image.new('L', (W, H), 0)

    def poly(self, pts):
        im = self._im()
        ImageDraw.Draw(im).polygon([(AX + x, AY + y) for x, y in pts], fill=255)
        return np.array(im) > 0

    def ell(self, cx, cy, rx, ry):
        im = self._im()
        ImageDraw.Draw(im).ellipse([AX + cx - rx, AY + cy - ry, AX + cx + rx, AY + cy + ry], fill=255)
        return np.array(im) > 0

    def limb(self, p0, p1, w0, w1=None):
        """Tapered thick segment with round ends."""
        w1 = w0 if w1 is None else w1
        im = self._im()
        d = ImageDraw.Draw(im)
        n = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1])) * 2) + 1
        for i in range(n + 1):
            k = i / n
            x = AX + p0[0] + (p1[0] - p0[0]) * k
            y = AY + p0[1] + (p1[1] - p0[1]) * k
            r = (w0 + (w1 - w0) * k) / 2.0
            d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return np.array(im) > 0

    def rect(self, x0, y0, x1, y1):
        return self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])

    # --- painting
    def paint(self, m, base, flat=False, outline=True):
        r = ramp(base)
        inner = m & shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1)
        col = np.zeros((H, W, 3), np.uint8)
        col[m] = r['base']
        if not flat:
            dark = m & (~shift(m, 1, 0) | ~shift(m, 2, 0) | ~shift(m, 0, -1) | ~shift(m, 0, -2))
            light = inner & (~shift(m, -2, 0) | ~shift(m, 0, 2)) & ~dark
            col[dark] = r['dark']
            col[light] = r['light']
        if outline:
            col[m & ~inner] = r['line']
        self.px[m, :3] = col[m]
        self.px[m, 3] = 255

    def dot(self, x, y, c):
        xi, yi = int(round(AX + x)), int(round(AY + y))
        if 0 <= xi < W and 0 <= yi < H:
            self.px[yi, xi] = tuple(c) + (255,)

    def line(self, p0, p1, c, only=None):
        n = int(max(abs(p1[0] - p0[0]), abs(p1[1] - p0[1]))) + 1
        for i in range(n + 1):
            k = i / max(n, 1)
            x, y = p0[0] + (p1[0] - p0[0]) * k, p0[1] + (p1[1] - p0[1]) * k
            xi, yi = int(round(AX + x)), int(round(AY + y))
            if 0 <= xi < W and 0 <= yi < H and (only is None or only[yi, xi]):
                self.px[yi, xi] = tuple(c) + (255,)

    def image(self):
        return Image.fromarray(self.px, 'RGBA')


# ------------------------------------------------------------------ rig

SKIN = '#d9a07c'
SKIN_TAN = '#c48a62'
SKIN_PALE = '#e6b698'
HAIR = '#2a2224'
HAIR_WHITE = '#d8d4cc'


def figure(c, s, kind, f):
    """Draw character spec `s` into cel `c` for frame f of `kind` (idle | walk)."""
    hgt = s.get('h', 78)
    leg = s.get('leg', int(hgt * 0.43))
    head_r = s.get('head', (5.2, 6.0))
    lean = s.get('lean', 0)
    sh = s.get('shoulder', 7)
    hip = s.get('hip', 6)
    if kind == 'walk':
        ph = 2 * math.pi * f / WALK_N
        sw, cw = math.sin(ph), math.cos(ph)
        bob = 1 if abs(sw) > 0.6 else 0
        stride = s.get('stride', 8)
    else:
        sw, cw, stride = 0.0, 0.0, 0
        bob = 1 if f in (2, 3, 4) else 0
    top = -(hgt - head_r[1] * 2 - 1) + bob          # shoulder line
    waist = -leg + bob
    hx, hy = lean + 1.5, -(hgt - head_r[1]) + bob
    cloth = s['cloth']
    cloth2 = s.get('cloth2', cloth)                  # lower garment
    skin = s.get('skin', SKIN)
    long_robe = s.get('robe', True)
    arm_len = s.get('arm', int((hgt - leg) * 0.62))
    sleeve = s.get('sleeve', 5)
    hold = s.get('hold', '')
    back = tone(hexc(cloth), 0.8)

    def arm(near, swing):
        sx = lean + (2 if near else -1)
        sy = top + 3
        ang = swing * 0.55
        hand = (sx + math.sin(ang) * arm_len, sy + math.cos(ang) * arm_len)
        elbow = ((sx + hand[0]) / 2 - 1.5, (sy + hand[1]) / 2)
        return (sx, sy), elbow, hand

    def draw_arm(a, col, cuff=True):
        c.paint(c.limb(a[0], a[1], sleeve + 1, sleeve), col)
        c.paint(c.limb(a[1], a[2], sleeve, sleeve + s.get('cuff', 0)), col)
        if cuff:
            c.paint(c.ell(a[2][0], a[2][1] + 1, 1.8, 1.8), skin)

    # ---- far arm
    far = arm(False, sw if kind == 'walk' else 0.0)
    if hold in ('clasp', 'sleeves', 'tablet', 'tray'):
        far = None
    if far is not None:
        draw_arm(far, back)

    # ---- prop behind the body
    if s.get('prop_back'):
        s['prop_back'](c, s, lean, top, waist, bob)

    # ---- legs / feet
    shoe = s.get('shoe', '#3a2c26')
    if long_robe:
        for sgn, colr in ((-1, tone(hexc(shoe), 0.8)), (1, hexc(shoe))):
            fx = sgn * stride * 0.6 * sw + 1
            lift = 2 * max(0.0, sgn * cw) if kind == 'walk' else 0
            c.paint(c.poly([(fx - 3, -3 - lift), (fx + 4, -3 - lift), (fx + 5, -lift), (fx - 3, -lift)]), colr)
        spread = 1.5 * abs(sw)
        hem = s.get('hem', hip + 4)
        skirt = c.poly([(-hip + lean * 0.5 - 1, waist - 2), (hip + lean * 0.5 + 1, waist - 2),
                        (hem + spread + 1 + sw, -2), (-hem - spread + sw, -2)])
        c.paint(skirt, cloth2)
        folds = ramp(cloth2)['dark']
        for k, fxp in enumerate(s.get('folds', (-3, 2))):
            c.line((fxp * 0.5 + lean * 0.5, waist + 4), (fxp + sw * (1.5 if k else -1.0), -4), folds, only=skirt)
        if s.get('trim'):
            tr = ramp(s['trim'])
            c.line((-hem - spread + sw + 1, -4), (hem + spread + sw, -4), tr['base'], only=skirt)
            c.line((-hem - spread + sw + 1, -5), (hem + spread + sw, -5), tr['dark'], only=skirt)
    else:
        pants = s.get('pants', '#4a4a52')
        wraps = s.get('wraps')
        lw = s.get('leg_w', 5)
        for sgn, k in ((-1, 0.8), (1, 1.0)):
            fx = sgn * stride * sw
            lift = 3.5 * max(0.0, sgn * cw) if kind == 'walk' else 0
            hipp = (sgn * 1.2 + lean * 0.4, waist - 1)
            foot = (fx, -2 - lift)
            knee = ((hipp[0] + foot[0]) / 2 + 2 + lift * 0.4, (hipp[1] + foot[1]) / 2)
            pc = tone(hexc(pants), k)
            c.paint(c.limb(hipp, knee, lw + 1.5, lw), pc)
            c.paint(c.limb(knee, foot, lw, lw - 1), tone(hexc(wraps), k) if wraps else pc)
            c.paint(c.poly([(foot[0] - 2.5, -2.5 - lift), (foot[0] + 4, -2.5 - lift), (foot[0] + 5.5, -lift),
                            (foot[0] - 2.5, -lift)]), tone(hexc(shoe), k))
        if s.get('tunic_len', 0):
            tl = s['tunic_len']
            flap = c.poly([(-hip + lean * 0.5 - 1, waist - 2), (hip + lean * 0.5 + 1, waist - 2),
                           (hip + 2 + sw * 0.8, waist + tl), (-hip - 1 + sw * 0.8, waist + tl)])
            c.paint(flap, cloth2)

    # ---- torso
    belly = s.get('belly', 0)
    torso = c.poly([(lean - sh + 1, top), (lean + sh - 2, top), (lean + sh + belly, (top + waist) / 2 + 2),
                    (hip + lean * 0.5 + 1, waist), (-hip + lean * 0.5 - 1, waist), (lean - sh, top + 5)])
    c.paint(torso, cloth)
    if s.get('collar'):
        col = ramp(s['collar'])
        c.line((lean + 0, top + 1), (lean + 4, top + 9), col['base'], only=torso)
        c.line((lean + 1, top + 1), (lean + 5, top + 9), col['dark'], only=torso)
    if s.get('belt'):
        bl = ramp(s['belt'])
        for dy, key in ((-3, 'light'), (-2, 'base'), (-1, 'dark')):
            c.line((-hip + lean * 0.5 - 1, waist + dy), (hip + lean * 0.5 + 2, waist + dy), bl[key], only=torso)
    if s.get('torso_fx'):
        s['torso_fx'](c, s, torso, lean, top, waist)

    # ---- neck + head
    c.paint(c.rect(hx - 2, hy + head_r[1] - 2, hx + 1.5, top + 1), tone(hexc(skin), 0.86), flat=True, outline=False)
    head = c.ell(hx, hy, head_r[0], head_r[1])
    c.paint(head, skin)
    sk = ramp(skin)
    c.dot(hx + head_r[0] + 0.4, hy + 1, sk['base'])              # nose
    c.dot(hx + head_r[0] + 0.4, hy + 2, sk['line'])
    eye = hexc('#241c20')
    c.dot(hx + 2, hy - 1, eye)
    c.dot(hx + 2, hy, eye)
    c.dot(hx + 4, hy - 1, eye)
    brow = hexc(s.get('brow', HAIR))
    c.dot(hx + 1, hy - 3, brow)
    c.dot(hx + 2, hy - 3, brow)
    c.dot(hx + 4, hy - 3, brow)
    c.dot(hx + 3, hy + 3, tone(hexc(skin), 0.62))               # mouth
    c.dot(hx - 2, hy + 1, sk['dark'])                           # ear
    c.dot(hx - 2, hy, sk['line'])
    if s.get('head_fx'):
        s['head_fx'](c, s, hx, hy, head_r)

    # ---- near arm + held prop
    if hold == 'clasp' or hold == 'sleeves':
        hand = (lean + 6, waist - 7)
        a = ((lean + 2, top + 3), (lean - 1, (top + waist) / 2 + 1), hand)
        c.paint(c.limb(a[0], a[1], sleeve + 2, sleeve + 1), cloth)
        c.paint(c.limb(a[1], a[2], sleeve + 1, sleeve + (4 if hold == 'sleeves' else 1)), cloth)
        if hold == 'clasp':
            c.paint(c.ell(hand[0] + 1, hand[1], 2.2, 2.0), skin)
    elif hold in ('tablet', 'tray'):
        hand = (lean + 7, top + 13)
        a = ((lean + 2, top + 3), (lean + 1, top + 14), hand)
        if hold == 'tablet':
            c.paint(c.poly([(hand[0] + 0, hand[1] - 15), (hand[0] + 3, hand[1] - 15), (hand[0] + 4, hand[1] + 2),
                            (hand[0] + 1, hand[1] + 2)]), s.get('item', '#d8c9a0'))
        else:
            c.paint(c.rect(hand[0] - 1, hand[1] - 3, hand[0] + 11, hand[1]), s.get('item', '#7a2a22'))
        c.paint(c.limb(a[0], a[1], sleeve + 2, sleeve + 1), cloth)
        c.paint(c.limb(a[1], a[2], sleeve + 1, sleeve + 2), cloth)
        c.paint(c.ell(hand[0] + 1.5, hand[1], 2.0, 2.0), skin)
    elif hold:
        hand = {'pole': (lean + 9, top + 14), 'cane': (lean + 10, waist - 4), 'shoulder': (lean + 6, top + 10),
                'twig': (lean + 8, top + 12), 'hip': (lean + 5, waist - 2)}[hold]
        a = ((lean + 2, top + 3), ((lean + 2 + hand[0]) / 2 - 2, (top + 3 + hand[1]) / 2 + 2), hand)
        if s.get('prop_front'):
            s['prop_front'](c, s, hand, bob)
        draw_arm(a, cloth)
    else:
        draw_arm(arm(True, -sw if kind == 'walk' else 0.0), cloth)
    if s.get('over_fx'):
        s['over_fx'](c, s, lean, top, waist, hx, hy, sw)


# ------------------------------------------------------------------ heads

def hair_cap(c, hx, hy, r, col, back=1.0):
    head = c.ell(hx, hy, r[0], r[1])
    cut = c.poly([(hx - 1, hy - r[1] - 3), (hx + r[0] + 3, hy - r[1] - 3), (hx + r[0] + 3, hy - 4),
                  (hx + 1, hy - 3), (hx - 1.5, hy + r[1] * back), (hx - r[0] - 4, hy + r[1] * back),
                  (hx - r[0] - 4, hy - r[1] - 3)])
    grown = c.ell(hx - 0.6, hy - 0.6, r[0] + 0.9, r[1] + 0.8)
    c.paint(grown & cut & ~(head & ~cut), col)


def topknot(col, bun=(-1, 3)):
    def fx(c, s, hx, hy, r):
        hair_cap(c, hx, hy, r, col)
        c.paint(c.ell(hx + bun[0], hy - r[1] - bun[1] + 1.5, 2.6, 2.6), col)
    return fx


def beard(c, hx, hy, r, col, length=6):
    m = c.poly([(hx + 0, hy + 3), (hx + r[0] + 0.5, hy + 3), (hx + r[0], hy + 5), (hx + 3, hy + 5 + length),
                (hx + 1, hy + 5 + length * 0.6)])
    c.paint(m, col)


def head_elder(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR_WHITE)
    c.paint(c.ell(hx - 2, hy - r[1] - 1.5, 2.4, 2.4), HAIR_WHITE)
    c.line((hx - 4, hy - r[1] - 1), (hx, hy - r[1] - 1), hexc('#6a5a44'))
    beard(c, hx, hy, r, HAIR_WHITE, 9)
    c.dot(hx + 3, hy - 3, hexc('#c4c0b8'))


def head_old_woman(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, '#bdb8b0', back=0.6)
    c.paint(c.ell(hx - r[0] - 1, hy + 2, 2.8, 2.6), '#bdb8b0')
    scarf = c.poly([(hx - r[0] - 1, hy - r[1] - 1), (hx + r[0] - 1, hy - r[1] - 1), (hx + r[0] + 1, hy - 3),
                    (hx - r[0] - 2, hy - 2)])
    c.paint(scarf, '#6b4a58')
    c.dot(hx + 3, hy + 2, tone(hexc(SKIN_TAN), 0.7))
    c.dot(hx + 1, hy + 1, tone(hexc(SKIN_TAN), 0.74))


def head_woman(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR, back=1.6)
    c.paint(c.ell(hx - 1.5, hy - r[1] - 2, 3.4, 2.6), HAIR)
    c.paint(c.limb((hx - r[0], hy + 3), (hx - r[0] - 1, hy + 13), 4, 2), HAIR)
    c.line((hx - 5, hy - r[1] - 3), (hx + 3, hy - r[1] - 1), hexc('#c9a45c'))
    c.dot(hx + 3, hy + 3, hexc('#a8483c'))


def head_child(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR, back=0.3)
    c.paint(c.ell(hx - 3, hy - r[1] - 1, 2.2, 2.4), HAIR)
    c.paint(c.ell(hx + 2.5, hy - r[1] - 1, 2.0, 2.2), HAIR)
    c.dot(hx - 3, hy - r[1] + 1, hexc('#b03a2e'))
    c.dot(hx + 2, hy - r[1] + 1, hexc('#b03a2e'))
    c.dot(hx + 3, hy + 2, hexc('#d98a78'))


def hat_cone(col, w=13, hgt=7, band=None):
    def fx(c, s, hx, hy, r):
        hair_cap(c, hx, hy, r, HAIR, back=0.8)
        m = c.poly([(hx - w, hy - r[1] + 3), (hx - 1, hy - r[1] - hgt), (hx + 1, hy - r[1] - hgt),
                    (hx + w, hy - r[1] + 3), (hx + w - 2, hy - r[1] + 4.5), (hx - w + 2, hy - r[1] + 4.5)])
        c.paint(m, col)
        rr = ramp(col)
        for k in (-7, -3, 2, 6):
            c.line((hx, hy - r[1] - hgt + 1), (hx + k, hy - r[1] + 3), rr['dark'], only=m)
        if band:
            c.line((hx - w + 3, hy - r[1] + 3), (hx + w - 3, hy - r[1] + 3), hexc(band), only=m)
    return fx


def head_merchant(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR, back=0.9)
    cap = c.poly([(hx - r[0] - 1, hy - r[1] + 2), (hx - r[0], hy - r[1] - 4), (hx + 2, hy - r[1] - 5),
                  (hx + r[0] + 1, hy - r[1] - 1), (hx + r[0] + 1, hy - r[1] + 2)])
    c.paint(cap, '#5a3c6a')
    c.line((hx - r[0], hy - r[1] + 1), (hx + r[0] + 1, hy - r[1] + 1), hexc('#c9a45c'), only=cap)
    c.dot(hx + 2, hy + 4, hexc(HAIR))
    c.dot(hx + 3, hy + 4, hexc(HAIR))
    c.dot(hx + 4, hy + 3, hexc(HAIR))


def head_mourner_band(c, s, hx, hy, r):
    topknot(HAIR)(c, s, hx, hy, r)
    c.line((hx - r[0] - 1, hy - 4), (hx + r[0], hy - 4), hexc('#f2efe6'))
    c.line((hx - r[0] - 1, hy - 5), (hx + r[0], hy - 5), hexc('#d6d2c6'))
    c.paint(c.limb((hx - r[0] - 1, hy - 4), (hx - r[0] - 4, hy + 8), 2.4, 1.6), '#ece8dc')


def head_mourner_hood(c, s, hx, hy, r):
    hood = c.poly([(hx - r[0] - 3, hy + r[1] + 6), (hx - r[0] - 3, hy - r[1]), (hx - 1, hy - r[1] - 4),
                   (hx + r[0] - 1, hy - r[1] - 2), (hx + r[0] + 0.5, hy - 4), (hx + 1, hy - 4),
                   (hx - 2, hy + r[1] + 6)])
    c.paint(hood, '#e8e4d8')
    c.line((hx - 3, hy - r[1] - 1), (hx - 4, hy + r[1] + 4), hexc('#c4c0b2'), only=hood)


def head_soldier(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR, back=0.9)
    c.paint(c.ell(hx + 1.5, hy - r[1] - 2, 2.4, 3.0), HAIR)        # the off-centre Qin bun
    c.line((hx, hy - r[1] - 1), (hx + 3, hy - r[1] - 1), hexc('#a8362c'))
    c.line((hx - r[0], hy + 3), (hx + 1, hy + r[1]), hexc('#5a4634'))     # chin strap


def head_guard(c, s, hx, hy, r):
    helm = c.poly([(hx - r[0] - 1.5, hy + 3), (hx - r[0] - 1.5, hy - r[1] + 1), (hx - 2, hy - r[1] - 2.5),
                   (hx + 3, hy - r[1] - 2), (hx + r[0] + 1, hy - 4), (hx + 1, hy - 4), (hx - 1.5, hy + 3)])
    c.paint(helm, '#5d5146')
    rr = ramp('#b8914a')
    c.line((hx - r[0] - 1, hy - 4), (hx + r[0] + 1, hy - 4), rr['base'], only=helm)
    c.paint(c.limb((hx, hy - r[1] - 2), (hx - 3, hy - r[1] - 8), 2.6, 1.6), '#a8362c')   # red crest
    c.line((hx - r[0], hy + 3), (hx + 1, hy + r[1]), hexc('#3a2e26'))


def head_official(tall=7, col='#1f1c22'):
    def fx(c, s, hx, hy, r):
        hair_cap(c, hx, hy, r, HAIR, back=0.9)
        cap = c.poly([(hx - r[0], hy - r[1] + 2), (hx - r[0] + 1, hy - r[1] - 2), (hx - 1, hy - r[1] - tall),
                      (hx + 3, hy - r[1] - tall + 1), (hx + r[0], hy - r[1] - 1), (hx + r[0], hy - r[1] + 2)])
        c.paint(cap, col)
        c.line((hx - r[0] - 3, hy - r[1] - 1), (hx + r[0] + 3, hy - r[1] - 2), hexc('#8a6a3a'))   # hairpin
        c.line((hx - r[0] + 1, hy + 2), (hx, hy + r[1] + 1), hexc('#3a3238'))                     # cap string
        if s.get('goatee', True):
            beard(c, hx, hy, r, HAIR, 4)
    return fx


def head_attendant(c, s, hx, hy, r):
    hair_cap(c, hx, hy, r, HAIR, back=0.9)
    cap = c.poly([(hx - r[0] - 0.5, hy - r[1] + 2), (hx - r[0] + 1, hy - r[1] - 3), (hx + 3, hy - r[1] - 3),
                  (hx + r[0] + 0.5, hy - r[1] + 2)])
    c.paint(cap, '#2c3a34')
    c.dot(hx - r[0] - 1, hy - r[1] - 1, hexc('#2c3a34'))
    c.dot(hx - r[0] - 2, hy - r[1], hexc('#2c3a34'))


# ------------------------------------------------------------------ props & costume details

def pole(col, length, tip=None, dx=1, wave=0.0):
    def fx(c, s, hand, bob):
        x = hand[0] + dx
        c.paint(c.limb((x, 0), (x + wave, -length), 2.2, 2.0), col)
        if tip:
            tip(c, x + wave, -length)
    return fx


def tip_spear(c, x, y):
    c.paint(c.poly([(x - 2.5, y), (x, y - 9), (x + 2.5, y)]), '#b9c2cc')
    c.paint(c.limb((x - 1, y + 2), (x - 5, y + 7), 3, 1.5), '#b03a2e')         # tassel


def tip_ge(c, x, y):
    c.paint(c.poly([(x - 1.5, y - 7), (x + 1.5, y - 7), (x + 1.5, y), (x - 1.5, y)]), '#b9a468')
    c.paint(c.poly([(x + 1, y - 5), (x + 11, y - 3), (x + 1, y - 1)]), '#c8b674')   # the dagger-axe blade
    c.paint(c.poly([(x - 1, y - 4), (x - 5, y - 3), (x - 1, y - 2)]), '#b9a468')


def cane(c, s, hand, bob):
    c.paint(c.limb((hand[0] + 1, hand[1] - 3), (hand[0] + 3, 0), 2.4, 2.0), '#6e4a2c')
    c.paint(c.ell(hand[0] + 1, hand[1] - 4, 2.2, 2.0), '#7c5632')


def hoe(c, s, hand, bob):
    c.paint(c.limb((hand[0] + 5, hand[1] + 10), (hand[0] - 20, hand[1] - 22), 2.2, 2.0), '#7a5a36')
    c.paint(c.poly([(hand[0] - 21, hand[1] - 24), (hand[0] - 18, hand[1] - 21), (hand[0] - 25, hand[1] - 13),
                    (hand[0] - 28, hand[1] - 16)]), '#7f8790')


def twig(c, s, hand, bob):
    br = hexc('#5c4a30')
    lf = ramp('#7fa05a')
    c.line((hand[0], hand[1]), (hand[0] + 6, hand[1] - 15), br)
    for k, (dx, dy) in enumerate(((3, -4), (0, -7), (6, -9), (3, -12), (8, -14), (5, -17), (9, -6))):
        c.dot(hand[0] + dx, hand[1] + dy, lf['base'] if k % 2 else lf['light'])
        c.dot(hand[0] + dx + 1, hand[1] + dy + 1, lf['dark'])


def straw_cape(c, s, lean, top, waist, hx, hy, sw):
    col = '#a08a52'
    m = c.poly([(lean - 9, top + 1), (lean + 5, top - 1), (lean + 8, top + 8), (lean + 6, top + 20),
                (lean - 11, top + 22), (lean - 12, top + 8)])
    c.paint(m, col)
    rr = ramp(col)
    for x in range(-11, 8, 2):
        c.line((lean + x, top + 5), (lean + x - 1, top + 21), rr['dark'], only=m)
    for x in range(-11, 7, 3):                       # ragged straw ends
        c.dot(lean + x, top + 22, rr['line'])
        c.dot(lean + x, top + 23, rr['base'])
    c.line((lean - 6, top + 2), (lean + 5, top + 1), rr['light'], only=m)


def pack(c, s, lean, top, waist, bob):
    c.paint(c.poly([(lean - 16, top + 4), (lean - 6, top + 2), (lean - 5, top + 20), (lean - 17, top + 20)]), '#8a6a3c')
    c.paint(c.rect(lean - 17, top + 1, lean - 6, top + 5), '#c9b27a')
    c.line((lean - 15, top + 10), (lean - 7, top + 10), hexc('#5a4426'))
    c.line((lean - 15, top + 15), (lean - 7, top + 15), hexc('#5a4426'))


def lamellar(plate, tie, rows=4, skirt=True):
    def fx(c, s, torso, lean, top, waist):
        pr, tr = ramp(plate), ramp(tie)
        arm_m = torso.copy()
        ys = np.where(arm_m.any(axis=1))[0]
        y0 = AY + int(top) + 3
        y1 = AY + int(waist) - (0 if skirt else 4)
        for y in range(y0, y1):
            row = (y - y0) // 4
            for x in np.where(torso[y])[0]:
                if not (torso[y, x - 1] and torso[y, x + 1] and torso[y - 1, x]):
                    continue
                gx = (x + (2 if row % 2 else 0)) % 4
                gy = (y - y0) % 4
                if gy == 3 or gx == 3:
                    c.px[y, x, :3] = pr['line']
                elif gy == 0:
                    c.px[y, x, :3] = pr['light']
                elif gx == 1 and gy == 1:
                    c.px[y, x, :3] = tr['base']
                else:
                    c.px[y, x, :3] = pr['base']
        c.paint(c.poly([(lean - 9, top - 1), (lean - 2, top - 2), (lean - 1, top + 6), (lean - 10, top + 7)]), plate)
        c.paint(c.poly([(lean + 1, top - 2), (lean + 7, top - 1), (lean + 8, top + 6), (lean + 1, top + 6)]), plate)
        c.line((lean - 1, top), (lean + 1, top + 4), tr['base'])
    return fx


def sash_knot(col):
    def fx(c, s, torso, lean, top, waist):
        c.paint(c.limb((lean + 5, waist - 2), (lean + 7, waist + 9), 2.6, 1.6), col)
        c.paint(c.limb((lean + 4, waist - 2), (lean + 3, waist + 7), 2.2, 1.4), tone(hexc(col), 0.85))
    return fx


def hemp_patches(c, s, torso, lean, top, waist):
    rr = ramp(s['cloth'])
    c.line((lean - 4, top + 12), (lean - 1, top + 12), rr['line'], only=torso)
    c.line((lean - 4, top + 15), (lean - 1, top + 15), rr['line'], only=torso)
    c.line((lean - 4, top + 12), (lean - 4, top + 15), rr['line'], only=torso)
    c.line((lean - 1, top + 12), (lean - 1, top + 15), rr['line'], only=torso)


def sword_hip(c, s, lean, top, waist, hx, hy, sw):
    c.paint(c.limb((lean + 3, waist - 4), (lean - 15, waist + 9), 2.6, 2.0), '#3a2e2a')
    c.paint(c.limb((lean + 3, waist - 4), (lean + 8, waist - 8), 2.4, 2.0), '#b8914a')


def red_cloak(c, s, lean, top, waist, bob):
    c.paint(c.poly([(lean - 8, top), (lean - 1, top - 1), (lean - 4, waist + 20), (lean - 13, waist + 18)]), '#7e2a24')


def shield(c, s, lean, top, waist, bob):
    m = c.poly([(lean - 15, top + 6), (lean - 5, top + 4), (lean - 4, waist + 2), (lean - 10, waist + 8),
                (lean - 16, waist + 2)])
    c.paint(m, '#5a4636')
    c.line((lean - 14, top + 10), (lean - 6, top + 9), hexc('#a8362c'), only=m)
    c.line((lean - 14, waist - 2), (lean - 6, waist - 3), hexc('#a8362c'), only=m)


# ------------------------------------------------------------------ cast

CAST = {
    'npc_elder': dict(name='老者', h=74, lean=3, cloth='#77806c', cloth2='#6a735f', collar='#d8d0b8', belt='#4e4638',
                      skin=SKIN_TAN, brow=HAIR_WHITE, hold='cane', prop_front=cane, head_fx=head_elder, stride=5,
                      folds=(-4, 1, 5), sleeve=6, cuff=1),
    'npc_old_woman': dict(name='老妇', h=69, lean=4, cloth='#7a5560', cloth2='#5f5a66', collar='#cfc4ae', belt='#3e3a44',
                          skin=SKIN_TAN, brow='#a8a49c', hold='clasp', head_fx=head_old_woman, stride=4, hem=11,
                          folds=(-5, -1, 4), sleeve=6),
    'npc_woman': dict(name='妇人', h=75, cloth='#a6583e', cloth2='#d9c9a4', collar='#efe6cf', belt='#5a7a6a',
                      skin=SKIN_PALE, hold='clasp', head_fx=head_woman, stride=5, hem=11, trim='#a6583e',
                      folds=(-6, -2, 3, 7), sleeve=6, shoulder=6, torso_fx=sash_knot('#5a7a6a')),
    'npc_child': dict(name='孩童', h=53, leg=20, head=(5.6, 5.8), cloth='#c87a3a', robe=False, tunic_len=7,
                      cloth2='#c87a3a', pants='#5a6a7c', collar='#f0e2c0', belt='#8a3a2e', skin=SKIN_PALE,
                      hold='twig', prop_front=twig, head_fx=head_child, stride=5, shoulder=5, hip=5, sleeve=4,
                      leg_w=4, arm=13, shoe='#4a3426'),
    'npc_farmer': dict(name='农夫', h=77, cloth='#9a8a62', robe=False, tunic_len=9, cloth2='#8e7e58', pants='#6a6250',
                       wraps='#b8a880', collar='#6e6248', belt='#5a4630', skin=SKIN_TAN, hold='shoulder',
                       prop_front=hoe, head_fx=hat_cone('#c8b06a', 11, 4, '#8a7440'), stride=8,
                       torso_fx=hemp_patches, shoe='#8a7448', sleeve=5),
    'npc_boatman': dict(name='船夫', h=76, lean=1, cloth='#5e6e74', robe=False, tunic_len=6, cloth2='#56666c',
                        pants='#4a5458', wraps=None, belt='#3a3430', skin=SKIN_TAN, hold='pole',
                        prop_front=pole('#8a6a3c', 104, None, 2, -3), head_fx=hat_cone('#b89a58', 14, 8, None),
                        over_fx=straw_cape, stride=7, shoe='#6a5a40', sleeve=5),
    'npc_merchant': dict(name='商贩', h=75, cloth='#3f5f7a', cloth2='#38546c', collar='#e2d4a8', belt='#c9a45c',
                         belly=3, hip=7, hem=11, skin=SKIN, hold='hip', head_fx=head_merchant, prop_back=pack,
                         stride=6, trim='#c9a45c', folds=(-4, 2, 6), sleeve=6,
                         torso_fx=sash_knot('#c9a45c')),
    'npc_mourner': dict(name='送行者', h=77, cloth='#ece8dc', cloth2='#e4dfd0', collar='#bdb8a8', belt='#b0aa98',
                        skin=SKIN, hold='sleeves', head_fx=head_mourner_band, stride=5, folds=(-5, 0, 5), sleeve=6,
                        shoe='#8a8474'),
    'npc_mourner_b': dict(name='送行者', h=74, lean=2, cloth='#e6e2d4', cloth2='#dedaca', collar='#b8b4a4',
                          belt='#8a7a5c', skin=SKIN_TAN, hold='clasp', head_fx=head_mourner_hood, stride=5,
                          folds=(-6, -1, 4), sleeve=6, shoe='#8a8474', hem=11),
    'npc_qin_soldier': dict(name='秦兵', h=79, cloth='#33363e', robe=False, tunic_len=10, cloth2='#2e3138',
                            pants='#3c4048', wraps='#6a6258', belt='#7a2a24', skin=SKIN_TAN, hold='pole',
                            prop_front=pole('#6a4a2e', 106, tip_spear, 2), head_fx=head_soldier, stride=8,
                            torso_fx=lamellar('#6e5c48', '#a8362c'), shoe='#2c2622', sleeve=5, shoulder=8),
    'npc_qin_soldier_b': dict(name='秦兵', h=77, cloth='#3a3438', robe=False, tunic_len=9, cloth2='#342e32',
                              pants='#46404a', wraps='#5e5850', belt='#5a4630', skin=SKIN, hold='hip',
                              prop_back=shield, over_fx=sword_hip, head_fx=head_soldier, stride=8,
                              torso_fx=lamellar('#57524c', '#8a6a3a'), shoe='#2c2622', sleeve=5, shoulder=8),
    'npc_qin_guard': dict(name='郎中', h=81, cloth='#2a2c34', robe=False, tunic_len=12, cloth2='#7e2a24',
                          pants='#30323a', wraps='#3a3c44', belt='#b8914a', skin=SKIN, hold='pole',
                          prop_front=pole('#4a3628', 108, tip_ge, 2), prop_back=red_cloak, head_fx=head_guard,
                          stride=8, torso_fx=lamellar('#8a7448', '#2a2c34'), shoe='#201c1c', sleeve=5, shoulder=8),
    'npc_qin_guard_b': dict(name='郎中', h=80, cloth='#2e2a30', robe=False, tunic_len=11, cloth2='#5e2622',
                            pants='#34303a', wraps='#3e3a44', belt='#8a6a3a', skin=SKIN_TAN, hold='hip',
                            over_fx=sword_hip, head_fx=head_guard, stride=8,
                            torso_fx=lamellar('#74684e', '#5e2622'), shoe='#201c1c', sleeve=5, shoulder=8),
    'npc_qin_official': dict(name='秦吏', h=79, cloth='#26232a', cloth2='#201e24', collar='#8e2a26', belt='#8e2a26',
                             trim='#8e2a26', skin=SKIN, hold='tablet', item='#dcceA4'.lower(),
                             head_fx=head_official(7), stride=5, folds=(-5, 0, 5), sleeve=7, cuff=2, hem=11),
    'npc_qin_official_b': dict(name='秦吏', h=76, lean=2, cloth='#3a2a30', cloth2='#30242a', collar='#c9a45c',
                               belt='#c9a45c', trim='#6a5a3a', skin=SKIN_PALE, hold='sleeves', belly=2,
                               head_fx=head_official(5, '#2a2026'), stride=5, folds=(-4, 1, 6), sleeve=7, hem=12),
    'npc_attendant': dict(name='左右', h=73, lean=4, cloth='#3d5a50', cloth2='#34504a', collar='#d8ceb0',
                          belt='#22302c', skin=SKIN_PALE, hold='tray', item='#7a2a22', head_fx=head_attendant,
                          stride=4, folds=(-4, 1, 5), sleeve=6, goatee=False, hem=10),
}


def render(cid, kind, n):
    spec = CAST[cid]
    frames = []
    for f in range(n):
        c = Cel()
        figure(c, spec, kind, f)
        frames.append(c.image())
    sheet = Image.new('RGBA', (W * n, H), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * W, 0))
    return sheet, frames


def build(cid):
    spec = CAST[cid]
    out = '%s/%s' % (OUT, cid)
    os.makedirs(out, exist_ok=True)
    idle, idle_fr = render(cid, 'idle', IDLE_N)
    walk, _ = render(cid, 'walk', WALK_N)
    idle.save(out + '/idle.png')
    walk.save(out + '/walk.png')
    hgt = spec.get('h', 78)
    hy = AY - hgt + 6
    box = (AX - 13 + spec.get('lean', 0), hy - 15, AX + 17 + spec.get('lean', 0), hy + 15)
    idle_fr[0].crop(box).resize((120, 120), Image.NEAREST).save(out + '/portrait.png')
    man = {
        'id': cid, 'display_name': spec['name'], 'frame_size': [W, H], 'anchor': [AX, AY], 'scale': 1.55,
        'head_height': hgt + 2, 'filter': 'nearest', 'portrait': RES + cid + '/portrait.png',
        'source': 'tools/sprites/build_npcs_v2.py',
        'animations': {
            'idle': {'file': RES + cid + '/idle.png', 'columns': IDLE_N, 'frames': IDLE_N, 'fps': 5, 'loop': True},
            'move': {'file': RES + cid + '/walk.png', 'columns': WALK_N, 'frames': WALK_N, 'fps': 9, 'loop': True},
        },
    }
    cdir = '%s/assets/characters/%s' % (ROOT, cid)
    os.makedirs(cdir, exist_ok=True)
    with open(cdir + '/sprite.json', 'w', encoding='utf-8') as fh:
        json.dump(man, fh, ensure_ascii=False, indent=2)
    return idle_fr[0], Image.open(out + '/walk.png')


def main():
    ids = [a for a in sys.argv[1:] if a in CAST] or list(CAST.keys())
    tiles = []
    for cid in ids:
        first, walk = build(cid)
        tiles.append(first)
        tiles.append(walk.crop((2 * W, 0, 3 * W, H)))
    prev = Image.new('RGBA', (len(tiles) * 62, H), (150, 140, 125, 255))
    for i, t in enumerate(tiles):
        prev.alpha_composite(t.crop((17, 0, 79, H)), (i * 62, 0))
    prev.resize((prev.width * 3, prev.height * 3), Image.NEAREST).save(ROOT + '/tools/sprites/_work/npcs_v2_preview.png')
    print('built', len(ids))


if __name__ == '__main__':
    main()
