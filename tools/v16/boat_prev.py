import sys, json
from PIL import Image
root, out = sys.argv[1], sys.argv[2]
rope = (float(sys.argv[3]), float(sys.argv[4]))
A = json.load(open(root + "/assets/props/art_anchors.json", encoding="utf-8"))
for k in A:
    if k.startswith("boat"): print(k, A[k]["anchor"])
pieces = [("boat_hull", (0, 0)), ("boat_rope", rope)]
c = Image.new("RGBA", (300, 100), "#4a5a7a")
O = (150, 60)
for pid, pos in pieces:
    im = Image.open(root + "/assets/props/%s.png" % pid).convert("RGBA")
    an = A[pid]["anchor"]
    c.alpha_composite(im, (int(O[0] + pos[0] - an[0]), int(O[1] + pos[1] - an[1])))
c.putpixel(O, (255, 0, 0, 255))
c = c.resize((1200, 400), Image.NEAREST); c.convert("RGB").save(out)

