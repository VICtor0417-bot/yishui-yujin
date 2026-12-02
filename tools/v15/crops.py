import sys
from PIL import Image
out=sys.argv[1]; parts=sys.argv[2:]
ims=[]
for p in parts:
    f,box=p.split('@'); im=Image.open(f).convert('RGB')
    if box: im=im.crop([int(v) for v in box.split(',')])
    ims.append(im)
m=Image.new('RGB',(sum(i.width+6 for i in ims),max(i.height for i in ims)))
x=0
for i in ims: m.paste(i,(x,0)); x+=i.width+6
m.save(out,quality=90)
