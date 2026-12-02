import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB"); print(im.size)
im.resize((im.width * 2 // 3, im.height * 2 // 3)).save(sys.argv[2], quality=80)
