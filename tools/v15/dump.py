import sys
from PIL import Image
from collections import Counter
im = Image.open(sys.argv[1]).convert('RGBA')
x0,y0,x1,y1 = [int(v) for v in sys.argv[2].split(',')]
for y in range(y0,y1):
    row=[]
    for x in range(x0,x1):
        r,g,b,a = im.getpixel((x,y))
        row.append('........' if a==0 else '%02x%02x%02x%s'%(r,g,b,' ' if a==255 else '*'))
    print(y, ' '.join(row))
