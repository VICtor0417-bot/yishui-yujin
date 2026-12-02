import sys
from PIL import Image
src, dst, scale = sys.argv[1], sys.argv[2], int(sys.argv[3])
crop = [int(v) for v in sys.argv[4].split(',')] if len(sys.argv) > 4 else None
im = Image.open(src).convert('RGBA')
if crop: im = im.crop(crop)
bg = Image.new('RGBA', im.size, (90, 110, 130, 255))
bg.alpha_composite(im)
bg = bg.resize((im.width*scale, im.height*scale), Image.NEAREST)
bg.convert('RGB').save(dst)
print(im.size)
