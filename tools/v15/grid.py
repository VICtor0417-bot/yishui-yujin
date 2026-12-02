import sys
from PIL import Image
out=sys.argv[1]; fs=sys.argv[2:]
W,H=800,450
cols=2; rows=(len(fs)+1)//2
m=Image.new('RGB',(cols*W,rows*H))
for i,f in enumerate(fs): m.paste(Image.open(f).convert('RGB').resize((W,H),Image.LANCZOS),((i%cols)*W,(i//cols)*H))
m.save(out,quality=90)
