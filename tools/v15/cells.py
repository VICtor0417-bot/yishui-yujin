import sys
from PIL import Image
src,out=sys.argv[1],sys.argv[2]; idx=[int(v) for v in sys.argv[3].split(',')]
im=Image.open(src).convert('RGBA'); cols=im.width//288
m=Image.new('RGBA',(len(idx)*200,144),(90,110,130,255))
for k,i in enumerate(idx):
    c=im.crop(((i%cols)*288+40,(i//cols)*144,(i%cols)*288+240,(i//cols)*144+144)); m.alpha_composite(c,(k*200,0))
    for y in range(144): m.putpixel((k*200+100,y),(255,0,0,255)) if y%4==0 else None
m=m.resize((m.width*2,m.height*2),Image.NEAREST); m.convert('RGB').save(out)
