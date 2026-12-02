import sys,glob,os
from PIL import Image
files=sorted(glob.glob(sys.argv[1]+'/*.png'))
ims=[Image.open(f).convert('RGBA') for f in files]
h=260
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims]
m=Image.new('RGBA',(sum(i.width for i in ims),h),(90,110,130,255))
x=0
for i in ims: m.alpha_composite(i,(x,0)); x+=i.width
m.convert('RGB').save(sys.argv[2]); print([os.path.basename(f)[11:-8] for f in files])
