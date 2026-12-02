"""Smoke test: render every instrument once, report timing and level."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import synth as S

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)


def rep(name, fn):
    t = time.time()
    try:
        y = fn()
    except Exception as e:  # noqa
        import traceback
        traceback.print_exc()
        print("%-14s FAILED %r" % (name, e))
        return None
    dt = time.time() - t
    if isinstance(y, list):
        tot = sum(len(e[1]) if np.ndim(e[1]) == 1 else e[1].shape[-1] for e in y)
        pk = max(float(np.max(np.abs(e[1]))) for e in y) if y else 0.0
        print("%-14s %6.3fs  events=%d samples=%d peak=%.3f" % (name, dt, len(y), tot, pk))
    else:
        y = np.asarray(y)
        print("%-14s %6.3fs  shape=%s peak=%.3f rms=%.4f nan=%s" % (
            name, dt, y.shape, float(np.max(np.abs(y))), float(np.sqrt(np.mean(y * y))), bool(np.isnan(y).any())))
    return y


S.seed(3)
tp = S.Tempo(66)
rep('ks', lambda: S.ks(220, 3.0))
rep('guqin', lambda: S.guqin(45, 4.0, 0.8))
rep('guqin_bend', lambda: S.guqin(57, 3.0, 0.8, bend=S.curve([(0, 0), (0.5, 2), (1.0, 0)], S.ns(3.0))))
rep('guqin_harm', lambda: S.guqin_harm(81, 4.0))
rep('zheng', lambda: S.zheng(69, 2.0))
rep('zhu', lambda: S.zhu(69, 2.0))
rep('pipa', lambda: S.pipa(69, 1.0))
rep('ruan', lambda: S.ruan(45, 2.0))
rep('trem_zheng', lambda: S.tremolo('zheng', 76, 2.0))
rep('trem_pipa', lambda: S.tremolo('pipa', 76, 2.0))
notes = S.jp("3:1 6:1.5 5:1/2 3:1 | 2:1.5 3:1/2 1:1 2:1~ | 6,:1 1:1/2 2:1/2 3:1 5:1 | 6:3 0:1", tonic='C5')
print(notes)
rep('pluck_line', lambda: S.pluck_line(notes, tp, 'guqin'))
rep('line_xiao', lambda: S.line(notes, tp, 'xiao'))
rep('line_dizi', lambda: S.line(S.shift(notes, semis=12), tp, 'dizi'))
rep('line_erhu', lambda: S.line(notes, tp, 'erhu'))
rep('line_zhonghu', lambda: S.line(S.shift(notes, semis=-12), tp, 'zhonghu'))
rep('string_pad', lambda: S.string_pad([45, 52, 57], 6.0))
rep('string_trem', lambda: S.string_pad([69, 76], 4.0, tremolo=0.8))
rep('choir', lambda: S.choir([57, 64], 5.0))
for k in ('warm', 'air', 'glass', 'drone'):
    rep('pad_' + k, lambda k=k: S.pad([45, 52], 5.0, kind=k))
for k in ('dagu', 'tanggu', 'bangu', 'hand', 'slap', 'heart', 'taiko', 'rim'):
    rep('drum_' + k, lambda k=k: S.drum(k, 0.9))
for k in ('ban', 'bangzi', 'muyu'):
    rep('clap_' + k, lambda k=k: S.clapper(k))
for k in ('big', 'small', 'tamtam', 'temple'):
    rep('gong_' + k, lambda k=k: S.gong(110 if k != 'small' else 520, 5.0, kind=k))
for k in ('crash', 'choke', 'bo'):
    rep('cym_' + k, lambda k=k: S.cymbal(2.0, kind=k))
rep('bell', lambda: S.bell(57, 5.0))
rep('wind', lambda: S.wind_texture(6.0))
rep('water', lambda: S.water_texture(6.0))
rep('drops', lambda: S.drops(6.0))
rep('reverb_ir', lambda: S.reverb_ir(3.5))

# mini mix, loop
t = time.time()
mx = S.Mix(tp.time(16), loop=True)
mx.stem('qin', gain=1.0, eq=S.EQ_GUQIN, body=S.body_ir(S.GUQIN_BODY), sends={'hall': 0.4})
mx.stem('xiao', gain=0.6, eq=S.EQ_XIAO, sends={'hall': 0.5})
mx.put('qin', S.pluck_line(S.shift(notes, semis=-12), tp, 'guqin'))
mx.put('xiao', S.line(notes, tp, 'xiao'), pan=0.2)
out, kept = mx.render({'hall': S.reverb_ir(3.5)}, keep=('xiao',))
y = S.master(out, True)
print('mix+master %.2fs  peak %.3f  lufs %.2f' % (time.time() - t, float(np.max(np.abs(y))), S.lufs(y)))
S.write_ogg(os.path.join(OUT, 'smoke.ogg'), y)
import soundfile as sf
info = sf.info(os.path.join(OUT, 'smoke.ogg'))
print(info.duration, info.samplerate, info.channels, os.path.getsize(os.path.join(OUT, 'smoke.ogg')))
