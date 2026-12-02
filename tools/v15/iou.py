import sys, os, glob
from PIL import Image, ImageChops, ImageStat
ROOT=sys.argv[1]
B=os.path.join(ROOT,'tools','v15','_facing_backup')
for a in ['skill','dash']:
    ref=Image.open(glob.glob(os.path.join(B,'*jingke_%s.png'%a))[0]).convert('RGBA').getchannel('A').point(lambda v:255 if v else 0)
    for p in glob.glob(os.path.join(ROOT,'assets','characters','*',a+'.png')):
        al=Image.open(p).convert('RGBA').getchannel('A').point(lambda v:255 if v else 0)
        if al.size!=ref.size: print(os.path.relpath(p,ROOT),'size differs',al.size); continue
        inter=ImageStat.Stat(ImageChops.multiply(al,ref)).sum[0]; uni=ImageStat.Stat(ImageChops.lighter(al,ref)).sum[0]
        print(os.path.relpath(p,ROOT).encode('ascii','replace').decode(), round(inter/uni,3))
