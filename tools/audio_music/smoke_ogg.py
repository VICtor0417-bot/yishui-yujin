import sys, os, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np, soundfile as sf
import synth as S
S.seed(1)
out = os.path.join(HERE, "out")
os.makedirs(out, exist_ok=True)
mx = S.Mix(60.0, loop=True)
tp = S.Tempo(120)
notes = S.jp(" ".join(["3:1/2 6 5 3 2 3 1 2 6, 1 2 3 5 6 5 3"] * 15), tonic='C5')
mx.stem('z', eq=S.EQ_ZHENG, sends={'h': 0.3})
mx.put('z', S.pluck_line(notes, tp, 'zheng'))
mx.stem('d')
for b in range(120):
    mx.add('d', S.drum('dagu', 0.9), b * 0.5)
y, _ = mx.render({'h': S.reverb_ir(2.5)})
y = S.master(y, True)
for q in (0.4, 0.5, 0.6):
    p = os.path.join(out, 'q%.1f.ogg' % q)
    t = time.time()
    S.write_ogg(p, y, quality=q)
    d, sr = sf.read(p)
    print(q, round(os.path.getsize(p) / 1e6, 3), 'MB/min', round(time.time() - t, 2), 's', d.shape,
          'maxdiff', float(np.max(np.abs(d.T - y))))
