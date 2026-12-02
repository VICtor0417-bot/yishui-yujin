import sys
from PIL import Image
p=sys.argv[1]; im=Image.open(p).convert('RGBA'); px=im.load()
for (x0,x1,y0,y1) in [(1005,1062,84,98),(1150,1198,70,101)]:
    for x in range(x0,x1):
        for y in range(y0,y1): px[x,y]=(0,0,0,0)
im.save(p); print('ok')
