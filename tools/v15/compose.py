import sys, os, re, glob
from PIL import Image
d=sys.argv[1]; out=sys.argv[2]; box=[int(v) for v in sys.argv[3].split(',')]; only=sys.argv[4].split(',') if len(sys.argv)>4 else None
t=open(glob.glob(os.path.join(d,'*.tscn'))[0],encoding='utf-8').read()
canvas=Image.new('RGBA',(2160,720),(60,70,110,255))
for m in re.finditer(r'\[node name="(.+?)_(\d+)" type="Sprite2D"[^\]]*\]\n((?:.+\n)*?)(?=\n|\[)', t):
    name,idx,body=m.group(1),int(m.group(2)),m.group(3)
    pm=re.search(r'position\s*=\s*Vector2\(([-\d.]+),\s*([-\d.]+)\)',body); pos=(int(float(pm.group(1))),int(float(pm.group(2)))) if pm else (0,0)
    f=glob.glob(os.path.join(d,'%03d_*.png'%idx))
    if not f: continue
    if only and str(idx) not in only: continue
    im=Image.open(f[0]).convert('RGBA'); canvas.alpha_composite(im,pos)
c=canvas.crop(box); c=c.resize((c.width*2,c.height*2),Image.NEAREST); c.convert('RGB').save(out)
