import sys, glob, os
import numpy as np
from PIL import Image
def comps(op):
    seen = np.zeros(op.shape, bool); res = []
    ys, xs = np.nonzero(op & ~seen)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]: continue
        st = [(y0, x0)]; seen[y0, x0] = True; n = 0; mnx = mxx = x0; mny = mxy = y0
        while st:
            y, x = st.pop(); n += 1
            mnx = min(mnx, x); mxx = max(mxx, x); mny = min(mny, y); mxy = max(mxy, y)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < op.shape[0] and 0 <= xx < op.shape[1] and op[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True; st.append((yy, xx))
        res.append((n, mnx, mny, mxx, mxy))
    return res
for p in sorted(glob.glob(sys.argv[1])):
    im = Image.open(p).convert("RGBA"); a = np.asarray(im)
    if a.shape[0] * a.shape[1] > 6e6: 
        print(os.path.basename(p), im.size, "skip big"); continue
    op = a[..., 3] > 0
    box = im.getbbox()
    cs = comps(op)
    small = [tuple(int(v) for v in c) for c in sorted(cs) if c[0] < 1500][-14:]
    print(os.path.basename(p), im.size, box, len(cs), small)

