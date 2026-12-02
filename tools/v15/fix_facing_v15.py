"""v1.5: 三连击第三击(skill 2..13)与冲刺收势(dash 5..9)原图朝左，镜像成朝右。
只运行一次；记录在 tools/v15/facing_v15.json，重复运行不会翻两次。"""
import sys, os, json, glob
from PIL import Image, ImageChops
ROOT = sys.argv[1]
REC = os.path.join(ROOT, 'tools', 'v15', 'facing_v15.json')
done = json.load(open(REC, encoding='utf-8')) if os.path.exists(REC) else {}
FIX = {'skill': list(range(2, 14)), 'dash': list(range(5, 10))}
BAK = os.path.join(ROOT, 'tools', 'v15', '_facing_backup')
os.makedirs(BAK, exist_ok=True)
open(os.path.join(BAK, '.gdignore'), 'w').close()
base = {a: os.path.join(ROOT, 'assets', '松岸演武', 'jingke_%s.png' % a) for a in FIX}
ref = {a: Image.open(p).convert('RGBA').getchannel('A') for a, p in base.items() if os.path.relpath(p, ROOT) not in done}

def flip(path, frames, ax):
    im = Image.open(path).convert('RGBA')
    rel = os.path.relpath(path, ROOT)
    im.save(os.path.join(BAK, rel.replace(os.sep, '__')))
    cols = im.width // 288
    for i in frames:
        box = ((i % cols) * 288, (i // cols) * 144, (i % cols) * 288 + 288, (i // cols) * 144 + 144)
        cell = im.crop(box).transpose(Image.FLIP_LEFT_RIGHT)
        out = Image.new('RGBA', (288, 144))
        out.paste(cell, (2 * ax - 287, 0))
        im.paste(out, box)
    im.save(path)
    done[rel] = frames
    print('flipped', rel)

for a, frames in FIX.items():
    targets = [(base[a], 140)]
    for p in glob.glob(os.path.join(ROOT, 'assets', 'characters', '*', a + '.png')):
        targets.append((p, None))
    for p, ax in targets:
        rel = os.path.relpath(p, ROOT)
        if rel in done or a not in ref:
            continue
        if ax is None:
            al = Image.open(p).convert('RGBA').getchannel('A')
            if al.size != ref[a].size or ImageChops.difference(al, ref[a]).getbbox() is not None:
                print('skip (own art)', rel); continue
            info = json.load(open(os.path.join(os.path.dirname(p), 'sprite.json'), encoding='utf-8'))
            ax = int(info.get('anchor', [140, 126])[0])
        flip(p, frames, ax)
json.dump(done, open(REC, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
