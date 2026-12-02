import sys
from PIL import Image
out=sys.argv[1]; files=sys.argv[2:]
ims=[]
for f in files:
    i=Image.open(f).convert('RGBA'); print(f[-40:], i.size)
    k=min(1.0, 500/max(i.size)); k = k if k<1 else min(4, 300//max(i.size) or 1)
    i=i.resize((max(1,int(i.width*k)),max(1,int(i.height*k))), Image.NEAREST); ims.append(i)
m=Image.new('RGBA',(sum(i.width+10 for i in ims),max(i.height for i in ims)),(90,110,130,255))
x=0
for i in ims: m.alpha_composite(i,(x,0)); x+=i.width+10
m.convert('RGB').save(out)
