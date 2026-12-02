import sys
from PIL import Image
# montage: first cell rows of several sheets stacked, cropped to x 60..230 per cell
root=sys.argv[1]; out=sys.argv[2]; names=sys.argv[3:]
rows=[]
for n in names:
    im=Image.open(root+'/'+n).convert('RGBA')
    cols=min(im.width//288, 8)
    row=Image.new('RGBA',(8*170,144),(90,110,130,255))
    total=(im.width//288)*(im.height//144)
    idx=[int(i*(total-1)/7) for i in range(8)] if total>8 else list(range(total))
    for k,i in enumerate(idx):
        cx,cy=i%(im.width//288), i//(im.width//288)
        cell=im.crop((cx*288+50,cy*144,cx*288+220,cy*144+144))
        row.alpha_composite(cell,(k*170,0))
    rows.append(row)
m=Image.new('RGBA',(8*170,144*len(rows)))
for i,r in enumerate(rows): m.paste(r,(0,i*144))
m=m.resize((m.width*3//2,m.height*3//2),Image.NEAREST)
m.convert('RGB').save(out)
