import sys, re, os
from PIL import Image
d = sys.argv[1]; out = sys.argv[2]; box = tuple(map(int, sys.argv[3:7]))
t = open([os.path.join(d, f) for f in os.listdir(d) if f.endswith(".tscn")][0], encoding="utf-8").read()
ext = dict(re.findall(r'\[ext_resource type="Texture2D"[^\]]*path="res://[^"]*/([^"/]+)"[^\]]*id="([^"]+)"\]', t))
ext = {v: k for k, v in ext.items()}
canvas = Image.new("RGBA", (2160, 720), "#c04040")
if not ext:
    for m in re.finditer(r"\[ext_resource([^\]]*)\]", t):
        s = m.group(1); ext[re.search(r"id=\x22([^\x22]+)\x22", s).group(1)] = os.path.basename(re.search(r"path=\x22([^\x22]+)\x22", s).group(1))
for m in re.finditer(r'\[node name="([^"]+)" type="Sprite2D"[^\]]*\]\n(.*?)(?=\n\[|\Z)', t, re.S):
    body = m.group(2)
    pos = re.search(r'position\s*=\s*Vector2\(([-\d.]+),\s*([-\d.]+)\)', body); tex = re.search(r'texture\s*=\s*ExtResource\("([^"]+)"\)', body)
    if not tex: continue
    p = (float(pos.group(1)), float(pos.group(2))) if pos else (0, 0)
    cen = not re.search(r"centered\s*=\s*false", body)
    im = Image.open(os.path.join(d, ext[tex.group(1)])).convert("RGBA")
    x, y = (p[0] - im.width / 2, p[1] - im.height / 2) if cen else p
    if re.search(r"visible\s*=\s*false", body): continue
    L = (int(x), int(y), int(x) + im.width, int(y) + im.height)
    if L[0] < box[2] and L[2] > box[0] and L[1] < box[3] and L[3] > box[1]:
        print(m.group(1), ext[tex.group(1)], L)
    canvas.alpha_composite(im, (max(int(x), 0), max(int(y), 0)), (max(-int(x), 0), max(-int(y), 0)))
c = canvas.crop(box); c = c.resize((c.width * 3, c.height * 3), Image.NEAREST); c.convert("RGB").save(out)

