import sys, glob, os
from PIL import Image
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
fs = []
for a in sys.argv[4:]: fs += sorted(glob.glob(a))
ims = [Image.open(f).convert("RGB") for f in fs]
h = ims[0].height * w // ims[0].width
rows = (len(ims) + cols - 1) // cols
c = Image.new("RGB", (cols * w, rows * h))
for i, im in enumerate(ims): c.paste(im.resize((w, h)), ((i % cols) * w, (i // cols) * h))
c.save(out, quality=85); print(len(ims), c.size)
