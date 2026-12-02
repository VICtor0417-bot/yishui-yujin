import sys
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
x0, y0, x1, y1 = [int(v) for v in sys.argv[3].split(',')]
s = int(sys.argv[4])
im = Image.open(src).convert('RGBA').crop((x0, y0, x1, y1))
bg = Image.new('RGBA', im.size, (90, 90, 90, 255))
bg.alpha_composite(im)
bg.resize((im.width * s, im.height * s), Image.NEAREST).save(dst)
