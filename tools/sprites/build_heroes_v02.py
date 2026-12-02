"""Install the optimised v02 walk / run cycles for 荆轲 and 秦舞阳 and derive the
unarmed stances from them.

Output (all editable art lives here): res://assets/美术素材/主角/
  <id>_walk.png  <id>_run.png          v02 cycles (sheathed sword / shouldered staff)
  <id>_idle_calm.png                   standing, weapon put away, breathing
  <id>_idle_carry.png <id>_walk_carry.png   both hands holding a box at the chest
Manifests res://assets/characters/<id>/sprite.json are updated in place.
"""
import json
import os
import shutil
import numpy as np
from PIL import Image

ROOT = 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject'
SRC = ('F:/GPT/TAFA-IPA/黑客松游戏demo/美术资源/人物/人物动作/codex输出的每一帧动作精灵图/'
       '2026-11-24_荆轲与秦舞阳_走跑动作资产_v02/game')
OUT = ROOT + '/assets/美术素材/主角'
RES = 'res://assets/美术素材/主角/'
CW, CH, FEET = 288, 144, 126
HEROES = {
    'jingke': {'box': 'head_box', 'skin': (222, 160, 122), 'skin_d': (150, 96, 72)},
    'qinwuyang': {'box': 'map_box', 'skin': (214, 146, 104), 'skin_d': (140, 86, 60)},
}


def cells(path, count, cols):
    im = Image.open(path).convert('RGBA')
    return [im.crop(((i % cols) * CW, (i // cols) * CH, (i % cols) * CW + CW, (i // cols) * CH + CH))
            for i in range(count)]


def sheet(frames, cols):
    rows = (len(frames) + cols - 1) // cols
    s = Image.new('RGBA', (cols * CW, rows * CH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.paste(f, ((i % cols) * CW, (i // cols) * CH))
    return s


def foot_extent(fr):
    a = np.array(fr)[FEET - 5:FEET + 1, :, 3] > 0
    xs = np.where(a.any(axis=0))[0]
    return (int(xs.min()), int(xs.max())) if len(xs) else (0, 0)


def body_box(fr):
    a = np.array(fr)[:, :, 3] > 0
    ys = np.where(a.any(axis=1))[0]
    xs = np.where(a[int(ys.min()) + 20:int(ys.min()) + 45].any(axis=0))[0]
    return int(xs.min()), int(xs.max()), int(ys.min())


def breathe(fr, waist_y, n=6):
    """Standing frame -> n breathing frames (upper body sinks 1 px mid-cycle)."""
    out = []
    for i in range(n):
        if i in (2, 3, 4):
            a = np.array(fr)
            b = a.copy()
            b[1:waist_y + 1] = a[0:waist_y]
            keep = (b[waist_y, :, 3] == 0) & (a[waist_y, :, 3] > 0)
            b[waist_y][keep] = a[waist_y][keep]
            out.append(Image.fromarray(b))
        else:
            out.append(fr.copy())
    return out


def box_sprite(prop, width):
    im = Image.open(ROOT + '/assets/props/%s.png' % prop).convert('RGBA')
    im = im.crop(im.getbbox())
    h = max(6, round(im.height * width / im.width))
    return im.resize((width, h), Image.LANCZOS).quantize(24, method=Image.FASTOCTREE).convert('RGBA')


def with_box(fr, box, cfg, torso_x, top_y):
    """Paint the box held at the chest with a forearm and hand in front of it."""
    f = fr.copy()
    bx = torso_x - 1
    by = top_y + 31
    f.alpha_composite(box, (bx, by))
    px = f.load()
    sk, sd = cfg['skin'] + (255,), cfg['skin_d'] + (255,)
    # near hand grips the lower front corner, far hand peeks at the far edge
    for dx, dy, c in [(1, box.height - 3, sk), (2, box.height - 3, sk), (3, box.height - 3, sk),
                      (1, box.height - 2, sd), (2, box.height - 2, sd), (3, box.height - 2, sd),
                      (box.width - 2, box.height - 4, sk), (box.width - 2, box.height - 3, sd)]:
        px[bx + dx, by + dy] = c
    return f


def remove_staff(fr):
    """秦舞阳 hands his staff in at the palace: erase the shouldered pole. Above the
    shoulder the pole is separated from the head by a gap, so fit its line there
    and wipe along it wherever it runs outside the body."""
    a = np.array(fr)
    al = a[:, :, 3] > 0
    ys = np.where(al.any(axis=1))[0]
    top = int(ys.min())
    pts = []
    for y in range(top, top + 16):
        xs = np.where(al[y])[0]
        if len(xs) < 2:
            continue
        gaps = np.diff(xs)
        g = int(np.argmax(gaps))
        if gaps[g] >= 3 and len(xs) - g - 1 <= 7:
            pts.append((y, float(np.mean(xs[g + 1:]))))
    if len(pts) < 5:
        return fr
    k, b = np.polyfit(np.array([p[0] for p in pts], float), np.array([p[1] for p in pts], float), 1)
    src = a.copy()
    # the pole's own colours: everything right of the gap above the shoulder
    pole = set()
    for y in range(top, top + 16):
        xs = np.where(al[y])[0]
        if len(xs) < 2:
            continue
        gaps = np.diff(xs)
        g = int(np.argmax(gaps))
        if gaps[g] >= 3 and len(xs) - g - 1 <= 7:
            for xi in xs[g + 1:]:
                pole.add(tuple(int(v) for v in src[y, xi, :3]))
    pole_arr = np.array(sorted(pole), np.int32) if pole else np.zeros((0, 3), np.int32)

    def is_pole(px):
        if not len(pole_arr):
            return False
        d = np.abs(pole_arr - np.array(px[:3], np.int32)).sum(axis=1)
        return bool((d <= 18).any())

    for y in range(max(0, top - 8), FEET + 1):
        cx = k * y + b
        lo, hi = int(round(cx)) - 5, int(round(cx)) + 5
        if lo - 4 < 0 or hi + 4 >= CW:
            continue
        free = y < top + 22                       # above the shoulder: nothing but pole here
        for xi in range(lo, hi + 1):
            if not al[y, xi]:
                continue
            if free and not al[y, lo - 3:lo].all():
                a[y, xi] = (0, 0, 0, 0)
                continue
            if not is_pole(src[y, xi]):
                continue
            if al[y, lo - 4:lo - 1].all() and al[y, hi + 1:hi + 4].any():
                a[y, xi] = src[y, lo - 2]         # pole crossing the body: paint cloth over it
            else:
                a[y, xi] = (0, 0, 0, 0)
    # follow what is left of the pole downwards from the erased part
    gone = al & (a[:, :, 3] == 0)
    stack = [(int(y), int(x)) for y, x in zip(*np.nonzero(gone))]
    while stack:
        y, x = stack.pop()
        for dy in (0, 1, 2):
            for dx in (-2, -1, 0, 1, 2):
                yy, xx = y + dy, x + dx
                if 0 <= yy <= FEET and 3 <= xx < CW - 8 and a[yy, xx, 3] > 0 and is_pole(src[yy, xx]) \
                        and (a[yy, xx + 1:xx + 7, 3] == 0).any() and not (a[yy, xx - 3:xx, 3] > 0).all():
                    a[yy, xx] = (0, 0, 0, 0)
                    stack.append((yy, xx))
    return drop_specks(Image.fromarray(a))

def drop_specks(fr, keep=40):
    """Remove small islands left floating after the pole is wiped."""
    a = np.array(fr)
    al = a[:, :, 3] > 0
    seen = np.zeros(al.shape, bool)
    h, w = al.shape
    for y0, x0 in zip(*np.nonzero(al)):
        if seen[y0, x0]:
            continue
        stack, comp = [(y0, x0)], []
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            comp.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and al[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        stack.append((yy, xx))
        if len(comp) < keep:
            for y, x in comp:
                a[y, x] = (0, 0, 0, 0)
    return Image.fromarray(a)


def main():
    os.makedirs(OUT, exist_ok=True)
    loco = json.load(open(SRC + '/locomotion.json', encoding='utf-8'))
    for hid, cfg in HEROES.items():
        info = loco['actors'][hid]
        man_path = ROOT + '/assets/characters/%s/sprite.json' % hid
        man = json.load(open(man_path, encoding='utf-8'))
        anims = man['animations']
        for kind, cols, ref_speed in (('walk', 6, 150.0), ('run', 5, 320.0)):
            n = len(info[kind]['frames'])
            shutil.copyfile('%s/%s_%s.png' % (SRC, hid, kind), '%s/%s_%s.png' % (OUT, hid, kind))
            frames = cells('%s/%s_%s.png' % (OUT, hid, kind), n, cols)
            ext = [foot_extent(f) for f in frames]
            step = max(b - a for a, b in ext) - 8          # art px per step (minus one foot length)
            cycle_world = 2.0 * step * float(man.get('scale', 1.55))
            # the game plays the loop at fps * speed / ref_speed: no foot sliding when
            # one cycle covers `cycle_world` px
            fps = round(n * ref_speed / cycle_world, 1)
            if kind == 'run':
                # feet leave the ground: keep the source timing at the reference run speed
                fps = round(n * 1000.0 / float(info[kind]['duration_ms']), 1)
            anims['move' if kind == 'walk' else 'run'] = {
                'file': RES + '%s_%s.png' % (hid, kind), 'columns': cols, 'frames': n, 'fps': fps, 'loop': True}
            print(hid, kind, 'frames', n, 'step', step, 'fps', fps)
            if kind == 'walk':
                walk = frames
        widths = [b - a for a, b in [foot_extent(f) for f in walk]]
        stand = walk[int(np.argmin(widths))]
        x0, x1, top = body_box(stand)
        calm = breathe(stand, top + 36)
        sheet(calm, 6).save('%s/%s_idle_calm.png' % (OUT, hid))
        anims['idle_calm'] = {'file': RES + hid + '_idle_calm.png', 'columns': 6, 'frames': 6, 'fps': 5, 'loop': True}
        box = box_sprite(cfg['box'], 17)
        tx = (x0 + x1) // 2 + 2
        strip = remove_staff if hid == 'qinwuyang' else (lambda f: f)
        sheet([with_box(strip(f), box, cfg, tx, top + (1 if i in (2, 3, 4) else 0)) for i, f in enumerate(calm)], 6) \
            .save('%s/%s_idle_carry.png' % (OUT, hid))
        carry_walk = []
        for f in walk:
            f = strip(f)
            bx0, bx1, btop = body_box(f)
            carry_walk.append(with_box(f, box, cfg, (bx0 + bx1) // 2 + 2, btop))
        sheet(carry_walk, 6).save('%s/%s_walk_carry.png' % (OUT, hid))
        # palace: weapons handed in (秦舞阳 loses the staff; 荆轲's sword is already sheathed)
        if hid == 'qinwuyang':
            sheet([strip(f) for f in calm], 6).save('%s/%s_idle_unarmed.png' % (OUT, hid))
            sheet([strip(f) for f in walk], 6).save('%s/%s_walk_unarmed.png' % (OUT, hid))
            anims['idle_unarmed'] = {'file': RES + hid + '_idle_unarmed.png', 'columns': 6, 'frames': 6, 'fps': 5, 'loop': True}
            anims['move_unarmed'] = dict(anims['move'], file=RES + hid + '_walk_unarmed.png')
        else:
            anims['idle_unarmed'] = dict(anims['idle_calm'])
            anims['move_unarmed'] = dict(anims['move'])
        anims['idle_carry'] = {'file': RES + hid + '_idle_carry.png', 'columns': 6, 'frames': 6, 'fps': 5, 'loop': True}
        anims['move_carry'] = dict(anims['move'], file=RES + hid + '_walk_carry.png')
        with open(man_path, 'w', encoding='utf-8') as fh:
            json.dump(man, fh, ensure_ascii=False, indent=2)
    # preview
    prev = []
    for hid in HEROES:
        for name in ('idle_calm', 'idle_carry', 'walk_carry', 'walk'):
            im = Image.open('%s/%s_%s.png' % (OUT, hid, name)).convert('RGBA')
            for i in (0, 3):
                prev.append(im.crop((i * CW + 100, 40, i * CW + 190, 130)))
    s = Image.new('RGBA', (90 * len(prev), 90), (150, 140, 125, 255))
    for i, f in enumerate(prev):
        s.alpha_composite(f, (i * 90, 0))
    s.resize((s.width * 3, 270), Image.NEAREST).save(ROOT + '/tools/sprites/_work/heroes_v02_preview.png')


if __name__ == '__main__':
    main()
