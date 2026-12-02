"""Extra stance sheets derived from finished characters. Run after build_characters.py / build_heroes_v02.py.
  qin_king : idle_calm (sword still sheathed - before 「王负剑」), from his walk sheet
  jingke   : idle_wounded / guard_unarmed / hurt_unarmed (after the dagger is thrown), from jingke_bare
"""
import json
import numpy as np
from PIL import Image

ROOT = 'F:/GPT/TAFA-IPA/黑客松游戏demo/2026.11.26_荆轲刺秦_完整版/GodotProject'
CW, CH, FEET = 288, 144, 126


def load(path):
    return json.load(open(path, encoding='utf-8'))


def save(path, man):
    with open(path, 'w', encoding='utf-8') as fh:
        json.dump(man, fh, ensure_ascii=False, indent=2)


def king():
    d = ROOT + '/assets/characters/qin_king/'
    man = load(d + 'sprite.json')
    mv = man['animations']['move']
    im = Image.open(d + 'move.png').convert('RGBA')
    cols = mv['columns']
    frames = [im.crop(((i % cols) * CW, (i // cols) * CH, (i % cols) * CW + CW, (i // cols) * CH + CH)) for i in range(mv['frames'])]
    widths = []
    for f in frames:
        a = np.array(f)[FEET - 5:FEET + 1, :, 3] > 0
        xs = np.where(a.any(axis=0))[0]
        widths.append(int(xs.max() - xs.min()) if len(xs) else 999)
    stand = frames[int(np.argmin(widths))]
    al = np.array(stand)[:, :, 3] > 0
    top = int(np.where(al.any(axis=1))[0].min())
    waist = top + 44
    sheet = Image.new('RGBA', (CW * 6, CH), (0, 0, 0, 0))
    for i in range(6):
        fr = stand
        if i in (2, 3, 4):
            a = np.array(stand)
            b = a.copy()
            b[1:waist + 1] = a[0:waist]
            fr = Image.fromarray(b)
        sheet.paste(fr, (i * CW, 0))
    sheet.save(d + 'idle_calm.png')
    man['animations']['idle_calm'] = {'file': 'idle_calm.png', 'columns': 6, 'frames': 6, 'fps': 5, 'loop': True}
    save(d + 'sprite.json', man)
    print('qin_king idle_calm from walk frame', int(np.argmin(widths)))


def jingke():
    p = ROOT + '/assets/characters/jingke/sprite.json'
    man = load(p)
    res = 'res://assets/characters/jingke_bare/'
    an = man['animations']
    # idle_wounded / move_wounded are owned by build_wounded.py
    an['guard_unarmed'] = dict(an['guard'], file=res + 'guard.png')
    an['hurt_unarmed'] = dict(an['hurt'], file=res + 'hurt.png')
    save(p, man)
    print('jingke: idle_wounded, guard_unarmed, hurt_unarmed')


king()
jingke()
