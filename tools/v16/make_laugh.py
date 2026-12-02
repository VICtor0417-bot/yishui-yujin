"""v1.6: 由「原设忍痛」改出一张「倚柱而笑」——闭眼、带伤，嘴改成张口上扬的笑。
用法: python -I tools/v16/make_laugh.py <工程根>"""
import sys, os, glob, json
from PIL import Image, ImageDraw
ROOT = sys.argv[1]
d0 = os.path.join(ROOT, "assets/dialogue_portraits/荆轲")
src = glob.glob(os.path.join(d0, "*原设忍痛*.png"))[0]
im = Image.open(src).convert("RGBA")
px = im.load()
skin = px[236, 247]; skin2 = px[232, 262]
line = (38, 22, 18, 255); inside = (86, 30, 26, 255); teeth = (232, 214, 186, 255); shade = (176, 118, 88, 255)
d = ImageDraw.Draw(im)
# 抹掉原来咬牙的嘴和下唇影
d.polygon([(224, 251), (252, 251), (251, 262), (246, 270), (228, 270), (223, 262)], fill=skin2)
for y in range(251, 271):
    for x in range(223, 253):
        if px[x, y] == skin2 and (x + y) % 5 == 0: px[x, y] = skin
# 张口笑：两角上扬，下唇成弧
mouth = [(226, 253), (231, 255), (239, 256), (246, 255), (250, 252), (249, 258), (245, 263), (239, 265), (233, 264), (228, 260)]
d.polygon(mouth, fill=inside, outline=line)
d.polygon([(230, 256), (239, 257), (247, 256), (246, 259), (239, 260), (231, 259)], fill=teeth)
d.line([(226, 253), (231, 255), (239, 256), (246, 255), (250, 252)], fill=line, width=1)
d.line([(224, 251), (226, 253)], fill=line)            # 嘴角上提
d.line([(250, 252), (251, 250)], fill=line)
d.line([(221, 249), (223, 254)], fill=shade)           # 笑纹
d.line([(234, 268), (241, 268)], fill=shade)           # 下唇影
out = os.path.join(d0, "2026-11-28_荆轲_倚柱而笑_v16.png")
im.save(out)
jp = os.path.join(ROOT, "assets/dialogue_portraits/portraits.json")
J = json.load(open(jp, encoding="utf-8"))
J["荆轲"]["expressions"]["倚柱而笑"] = "res://assets/dialogue_portraits/荆轲/2026-11-28_荆轲_倚柱而笑_v16.png"
json.dump(J, open(jp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("ok")
