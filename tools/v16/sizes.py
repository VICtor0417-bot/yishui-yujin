import sys, glob
from PIL import Image
for p in sorted(glob.glob(sys.argv[1])):
    im = Image.open(p); print(p.split("\\")[-1], im.size, im.mode, im.convert("RGBA").getbbox())
