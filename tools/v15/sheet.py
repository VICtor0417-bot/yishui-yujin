import sys,glob,os
from PIL import Image, ImageDraw
d=sys.argv[1]; pat=sys.argv[2]; out=sys.argv[3]; cols=int(sys.argv[4]) if len(sys.argv)>4 else 4
fs=sorted(glob.glob(os.path.join(d,pat)))
W,H=480,270
rows=(len(fs)+cols-1)//cols
m=Image.new('RGB',(cols*W,rows*H))
for i,f in enumerate(fs):
    im=Image.open(f).convert('RGB').resize((W,H)); ImageDraw.Draw(im).text((6,4),os.path.basename(f)[:-4],fill=(255,255,0))
    m.paste(im,((i%cols)*W,(i//cols)*H))
m.save(out,quality=88)
