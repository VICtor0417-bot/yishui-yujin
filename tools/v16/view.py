import sys
from PIL import Image
# view.py out scale bg file[:x0:x1] ...   stacks sheets vertically (cropped to alpha bbox rows)
out, sc, bg = sys.argv[1], int(sys.argv[2]), sys.argv[3]
ims = []
for a in sys.argv[4:]:
    parts = a.split("|")
    im = Image.open(parts[0]).convert("RGBA")
    if len(parts) > 1:
        x0, y0, x1, y1 = map(int, parts[1].split(","))
        im = im.crop((x0, y0, x1, y1))
    ims.append(im)
W = max(i.width for i in ims); H = sum(i.height for i in ims)
c = Image.new("RGBA", (W, H), bg)
y = 0
for i in ims:
    c.alpha_composite(i, (0, y)); y += i.height
c = c.resize((W*sc, H*sc), Image.NEAREST)
c.convert("RGB").save(out)
print(c.size)
