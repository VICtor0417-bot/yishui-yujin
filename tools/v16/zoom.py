import sys
from PIL import Image, ImageDraw
src, out, x0, y0, x1, y1, sc = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:8])
im = Image.open(src).convert("RGBA").crop((x0, y0, x1, y1))
bg = Image.new("RGBA", im.size, "#808890"); bg.alpha_composite(im)
im = bg.resize((im.width*sc, im.height*sc), Image.NEAREST)
d = ImageDraw.Draw(im)
for x in range(x0 - x0 % 10 + 10, x1, 10):
    d.line([((x-x0)*sc, 0), ((x-x0)*sc, 6)], fill="red"); d.text(((x-x0)*sc+1, 6), str(x), fill="red")
for y in range(y0 - y0 % 10 + 10, y1, 10):
    d.line([(0, (y-y0)*sc), (6, (y-y0)*sc)], fill="red"); d.text((8, (y-y0)*sc-5), str(y), fill="red")
im.convert("RGB").save(out)
