import sys, os
from PIL import Image
d=sys.argv[1]; out=sys.argv[2]
ids=['prologue','ch1','ch2','ch3','ch4','ch5','ch6','ch7','ch8','ending']
m=Image.new('RGB',(320*4,180*len(ids)))
for r,i in enumerate(ids):
    im=Image.open(os.path.join(d,i+'.webp')).convert('RGB')
    for k,f in enumerate((0,24,48,71)):
        m.paste(im.crop(((f%9)*320,(f//9)*180,(f%9)*320+320,(f//9)*180+180)),(k*320,r*180))
m.save(out,quality=88); print(im.size)
