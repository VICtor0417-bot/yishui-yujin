import sys
from PIL import Image
im=Image.open(sys.argv[1]).convert('RGBA'); a=im.getchannel('A')
print(im.size, 'alpha hist', {k:v for k,v in enumerate(a.histogram()) if v>300})
for y in (20,150,300,500):
    row=[a.getpixel((x,y)) for x in range(0,im.width,16)]; print(y,row)
