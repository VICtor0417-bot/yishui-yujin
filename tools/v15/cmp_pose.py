import sys, glob, os, json
from PIL import Image
root=sys.argv[1]; pack=sys.argv[2]; out=sys.argv[3]; pairs=sys.argv[4:]
rows=[]
for pr in pairs:
    cn,sid=pr.split('=')
    row=Image.new('RGBA',(192*12,144),(90,110,130,255))
    # current in-game idle frame 0
    info=json.load(open(os.path.join(root,'assets','characters',sid,'sprite.json'),encoding='utf-8'))
    a=info['animations']['idle']; f=a.get('file','idle.png')
    p=os.path.join(root,f[6:]) if f.startswith('res://') else os.path.join(root,'assets','characters',sid,f)
    im=Image.open(p).convert('RGBA'); fs=info.get('frame_size',[288,144])
    cell=im.crop((0,0,fs[0],fs[1])); ax=info.get('anchor',[144,126])[0]
    row.alpha_composite(cell.crop((ax-96,0,ax+96,min(144,fs[1]))),(0,0))
    for k,f in enumerate(sorted(glob.glob(os.path.join(pack,cn,'*.png')))[:11]):
        row.alpha_composite(Image.open(f).convert('RGBA'),(192*(k+1),32))
    rows.append(row)
m=Image.new('RGBA',(192*12,144*len(rows)))
for i,r in enumerate(rows): m.paste(r,(0,i*144))
m.convert('RGB').save(out)
