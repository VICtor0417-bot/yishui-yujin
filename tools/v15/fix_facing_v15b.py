import sys, os, json
from PIL import Image
ROOT=sys.argv[1]
REC=os.path.join(ROOT,'tools','v15','facing_v15.json'); done=json.load(open(REC,encoding='utf-8'))
BAK=os.path.join(ROOT,'tools','v15','_facing_backup')
FIX={'skill':list(range(2,14)),'dash':list(range(5,10))}
for ch in ['bandit_sword','qin_crossbow']:
    for a,frames in FIX.items():
        rel=os.path.join('assets','characters',ch,a+'.png')
        if rel in done: continue
        p=os.path.join(ROOT,rel); im=Image.open(p).convert('RGBA'); im.save(os.path.join(BAK,rel.replace(os.sep,'__')))
        ax=int(json.load(open(os.path.join(os.path.dirname(p),'sprite.json'),encoding='utf-8')).get('anchor',[140,126])[0])
        cols=im.width//288
        for i in frames:
            box=((i%cols)*288,(i//cols)*144,(i%cols)*288+288,(i//cols)*144+144)
            cell=im.crop(box).transpose(Image.FLIP_LEFT_RIGHT); out=Image.new('RGBA',(288,144)); out.paste(cell,(2*ax-287,0)); im.paste(out,box)
        im.save(p); done[rel]=frames; print('flipped',rel,ax)
json.dump(done,open(REC,'w',encoding='utf-8'),ensure_ascii=False,indent=1)
