import sys, glob, os
from PIL import Image
pack=sys.argv[1]
def bb(im): return im.getchannel('A').point(lambda v:255 if v>40 else 0).getbbox()
for cn in sorted(os.listdir(os.path.join(pack,'剧情单帧'))):
    ps=sorted(glob.glob(os.path.join(pack,'剧情单帧',cn,'*.png')))
    b=bb(Image.open(ps[0]).convert('RGBA'))
    fs=glob.glob(os.path.join(pack,'全员倒地',cn,'*','*精灵表*.png'))
    fb=None
    if fs:
        f=Image.open(fs[0]).convert('RGBA').crop((0,0,288,144)); fb=bb(f)
    names=[os.path.basename(p).split('_')[2] for p in ps]
    print(cn.encode('unicode_escape').decode(), 'pose00 bbox',b,'h',b[3]-b[1],'| fall f1',fb,'h',(fb[3]-fb[1]) if fb else None, len(ps))
