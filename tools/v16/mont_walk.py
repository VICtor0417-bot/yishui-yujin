import sys, os, glob
from PIL import Image
ROOT, PACK, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
rows = [("土匪头","bandit_chief"),("山匪","bandit_sword"),("白衣宾客甲","white_guest_a"),("卫尉玄甲","qin_captain")]
W = Image.new("RGBA", (1152, 144*2*len(rows)), (90, 90, 90, 255))
for i, (n, cid) in enumerate(rows):
    a = Image.open(glob.glob(os.path.join(PACK, "行走", n, "*", "*精灵图*.png"))[0]).convert("RGBA")
    b = Image.open(os.path.join(ROOT, "assets/characters", cid, "v15_move.png")).convert("RGBA")
    W.alpha_composite(a, (0, i*288)); W.alpha_composite(b, (0, i*288+144))
W = W.crop((60, 0, 1152, W.height))
W.save(OUT)
