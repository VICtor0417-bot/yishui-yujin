import sys, os, glob, json
from PIL import Image, ImageChops
ROOT, PACK = sys.argv[1], sys.argv[2]
names = {"土匪头":"bandit_chief","山匪":"bandit_sword","持枪山匪":"bandit_spear","白衣宾客甲":"white_guest_a","白衣宾客乙":"white_guest_b","白衣宾客丙":"white_guest_c","卫尉玄甲":"qin_captain","秦军剑士":"qin_sword","执矛秦卒":"qin_spear","秦弩手":"qin_crossbow","秦军刀兵":"npc_qin_soldier","持盾秦卒":"npc_qin_soldier_b","卫士":"npc_qin_guard","执戈郎中":"npc_qin_guard_b","缟衣送行者":"npc_mourner","披麻送行者":"npc_mourner_b","秦军棍兵":None}
for n, cid in names.items():
    p = glob.glob(os.path.join(PACK, "行走", n, "*", "*精灵图*.png"))[0]
    a = Image.open(p).convert("RGBA")
    cfg = json.load(open(glob.glob(os.path.join(PACK, "行走", n, "*", "*.json"))[0], encoding="utf-8"))
    msg = "%s %s frames=%d cols=%d ms=%s" % (n, a.size, cfg["帧数"], cfg["列数"], cfg["逐帧毫秒"])
    if cid:
        b = Image.open(os.path.join(ROOT, "assets/characters", cid, "v15_move.png")).convert("RGBA")
        same = a.size == b.size and ImageChops.difference(a, b).getbbox() is None
        msg += " | v15 %s identical=%s" % (b.size, same)
        if not same and a.size == b.size:
            msg += " diffbox=%s" % (ImageChops.difference(a, b).getbbox(),)
    print(msg)
