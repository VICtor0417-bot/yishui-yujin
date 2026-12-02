"""escape - 血染咸阳  (loop, 72 bars 4/4 at 152 bpm = 114 s, D 羽 (F 宫))

fighting out of Xianyang in the rain: alarm drums hammer even eighths, a small
gong clangs the alarm, the erhu runs; the 易水 motif only ever comes back with
its falling ending.
  1-8    rain, alarm drums; pipa ostinato from bar 5
  9-16   erhu running theme
  17-24  zhu answer, tremolo strings
  25-32  erhu theme again, dizi shrieks on top
  33-40  hiding: rain, far drum, the erhu holds the motif, slow, falling
  41-48  discovered: pipa tremolo, roll
  49-56  theme tutti (erhu + dizi)
  57-64  dizi: the MOTIF, falling ending, over full drums
  65-72  drums + ostinato, back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 152
BARS = 72

RUN = ("6:1/2 1':1/2 2':1/2 1':1/2 6:1/2 5:1/2 6:1 | 3:1/2 5:1/2 6:1/2 1':1/2 2':1 3':1 | "
       "2':1/2 3':1/2 2':1/2 1':1/2 6:1/2 1':1/2 6:1/2 5:1/2 | 3:2v 5:1 6:1 | "
       "6:1/2 1':1/2 2':1/2 1':1/2 6:1/2 5:1/2 6:1 | 3':1 2':1/2 1':1/2 2':1 6:1 | "
       "5:1/2 6:1/2 5:1/2 3:1/2 2:1/2 3:1/2 5:1/2 3:1/2 | 6,:3v 0:1")
ROOTS = ['D3', 'D3', 'F2', 'G2', 'D3', 'D3', 'C3', 'D3']


def rain(L, rng):
    m = S.ns(L)
    out = np.zeros((2, m))
    for c in range(2):
        sw = 0.8 + 0.2 * np.tanh(S.smooth_noise(m, 0.15, rng))
        out[c] = (S.band_noise(m, 1800, 9000, rng) + 0.5 * S.band_noise(m, 400, 1800, rng)) * sw
    return out


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('erhu', level=-18.5, eq=S.EQ_ERHU, sends={'hall': 0.3})
    mx.stem('dizi', level=-19.5, eq=S.EQ_DIZI, sends={'hall': 0.3})
    mx.stem('zhu', level=-20.5, eq=S.EQ_ZHU, body=S.body_ir(S.ZHU_BODY), sends={'hall': 0.25})
    mx.stem('pipa', level=-24.0, eq=S.EQ_PIPA, body=S.body_ir(S.PIPA_BODY), sends={'hall': 0.18})
    mx.stem('ruan', level=-23.0, eq=S.EQ_RUAN, body=S.body_ir(S.RUAN_BODY), sends={'hall': 0.15})
    mx.stem('strings', level=-25.0, eq=S.EQ_LOWSTR, sends={'hall': 0.3})
    mx.stem('alarm', level=-21.0, eq=[('hp', 70, 0.7)], sends={'valley': 0.3})
    mx.stem('dagu', level=-19.5, eq=[('hp', 35, 0.7), ('lp', 6000, 0.6)], sends={'valley': 0.22})
    mx.stem('taiko', level=-22.0, eq=[('hp', 28, 0.7), ('lp', 3000, 0.6)], sends={'valley': 0.3})
    mx.stem('rim', level=-30.0, eq=[('hp', 300, 0.7)], sends={'hall': 0.15})
    mx.stem('gong', level=-26.0, eq=[('hp', 200, 0.7)], sends={'valley': 0.35})
    mx.stem('cym', level=-30.0, eq=[('hp', 900, 0.7)], sends={'hall': 0.3})
    mx.stem('rain', level=-31.0, eq=[('hp', 300, 0.7), ('lp', 9000, 0.6)])
    mx.stem('drops', level=-37.0, eq=[('hp', 600, 0.7)], sends={'hall': 0.3})

    def root(b):
        return S.note(ROOTS[(b - 1) % 8])

    # ------------------------------------------------ rain
    mx.add('rain', T.loop_texture(lambda L: rain(L, rng), dur), 0.0)
    mx.put('drops', S.drops(dur - 1.0, rate=5.0, vel=0.5, rng=rng, fmin=1200, fmax=4200))

    # ------------------------------------------------ drums
    for b in range(1, BARS + 1):
        if 33 <= b <= 40:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X...............", bar=b, vel=0.7), tp, rng=rng)
            if b % 2 == 0:
                T.place_drum(mx, 'alarm', 'tanggu', T.hits("........o.o.o...", bar=b, vel=0.45), tp, pan=0.5, rng=rng)
            continue
        if 41 <= b <= 48:
            T.place_drum(mx, 'alarm', 'tanggu', T.hits("x.x.x.x.x.x.x.x.", bar=b, vel=0.5 + 0.05 * (b - 41)), tp,
                         pan=0.2, rng=rng)
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x.......", bar=b, vel=0.8), tp, rng=rng)
            continue
        al = "X.x.X.x.X.x.X.x." if b % 4 else "X.x.X.x.X.xxXxxx"
        T.place_drum(mx, 'alarm', 'tanggu', T.hits(al, bar=b, vel=0.85), tp, pan=0.2, rng=rng, tune_jit=0.012)
        T.place_drum(mx, 'rim', 'rim', T.hits("..x...x...x...x.", bar=b, vel=0.7), tp, pan=-0.3, rng=rng)
        if b > 4:
            T.place_drum(mx, 'dagu', 'dagu', T.hits("X.......x.x....." if b % 2 else "X.....x.x...x...", bar=b,
                                                     vel=0.95), tp, rng=rng)
        if b % 2 == 1:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X...............", bar=b, vel=0.85), tp, rng=rng)
        if b % 4 == 2:
            mx.add('gong', S.gong(392.0, 1.6, 0.8, kind='small'), tp.at(b, 2.0), pan=0.45)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(47), tp.b(49), 0.25, 0.2, 1.05, curve=1.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(72, 2), tp.b(73), 0.25, 0.4, 0.95, curve=1.3), tp, rng=rng)
    for b in (9, 25, 49, 57):
        mx.add('cym', S.cymbal(2.2, 0.8, kind='crash'), tp.at(b), pan=0.25)
    mx.add('cym', S.cymbal(3.0, 0.6, kind='crash')[::-1].copy(), tp.at(49) - 3.0)

    # ------------------------------------------------ pipa ostinato / ruan
    pn, rn = [], []
    for b in range(1, BARS + 1):
        if 33 <= b <= 48:
            continue
        m0 = root(b)
        rn.append(S.Note(tp.b(b), 1.5, m0, 0.75))
        rn.append(S.Note(tp.b(b) + 1.5, 0.5, m0 + 7, 0.5))
        rn.append(S.Note(tp.b(b) + 2, 1.5, m0, 0.65))
        rn.append(S.Note(tp.b(b) + 3.5, 0.5, m0 + 7, 0.5))
        if b < 5:
            continue
        pat = [m0 + 12, m0 + 12, m0 + 19, m0 + 12, m0 + 24, m0 + 12, m0 + 19, m0 + 12]
        for i in range(16):
            pn.append(S.Note(tp.b(b) + i * 0.25, 0.25, pat[i % 8], 0.62 if i % 4 == 0 else 0.4))
    mx.put('pipa', S.pluck_line(T.humanize(pn, rng, 0.003, 0.08), tp, 'pipa', ring=0.3), pan=0.3)
    mx.put('ruan', S.pluck_line(T.humanize(rn, rng, 0.005, 0.06), tp, 'ruan', ring=0.6), pan=-0.1)
    for b, m in ((41, 'D4'), (43, 'F4'), (45, 'G4'), (47, 'A4')):
        mx.add('pipa', S.tremolo('pipa', S.note(m), tp.at(b + 2) - tp.at(b) - 0.1, 0.6, swell=(0.5, 0.9, 0.7)),
               tp.at(b), pan=0.3)

    # ------------------------------------------------ erhu
    run1 = T.score("f " + RUN, tonic='F4', bar=9)
    run2 = T.score("f " + RUN, tonic='F4', bar=25)
    hide = T.score("mp 3:2 6:2v | 6:1 5:1 3:2~ | 2:3v 3:1 | 1:2 2:2~ | 6,:3 1:1 | 2:2 3:1 5:1~ | 6,:4v | 0:4",
                   tonic='F4', bar=33)
    run3 = T.score("ff " + RUN, tonic='F4', bar=49)
    for ph in S.line(T.humanize(run1 + run2 + hide + run3, rng, 0.004, 0.04), tp, 'erhu', vib_depth=0.24):
        mx.add('erhu', ph[1], ph[0], pan=-0.1)

    # ------------------------------------------------ zhu answer (17-24) and low strikes
    zhu = T.score("f 6:1 6:1/2 5:1/2 3:1 5:1 | 6:2* 3:2 | 2:1 2:1/2 3:1/2 5:1 3:1 | 2:2* 6,:2 | "
                  "6:1 6:1/2 1':1/2 2':1 1':1 | 6:2* 5:2 | 3:1/2 5:1/2 6:1/2 5:1/2 3:1 2:1 | 6,:3* 0:1",
                  tonic='F4', bar=17)
    low = []
    for b in list(range(9, 17)) + list(range(25, 33)) + list(range(49, 65)):
        low.append(S.Note(tp.b(b), 2.0, root(b) + 12, 0.8))
        if b % 2 == 0:
            low.append(S.Note(tp.b(b) + 2.5, 1.5, root(b) + 19, 0.6))
    mx.put('zhu', S.pluck_line(T.humanize(zhu + low, rng, 0.004, 0.05), tp, 'zhu', ring=0.8, trem_rate=12.0),
           pan=-0.3)

    # ------------------------------------------------ dizi
    shriek = T.score("f 0:4 | 0:4 | 0:4 | 6:2v 0:2 | 0:4 | 0:4 | 0:4 | 6:3v 0:1", tonic='F5', bar=25)
    dz_run = T.score("f " + RUN, tonic='F4', bar=49)
    motif = T.score("ff " + T.motif(sad=True, ornate=True) + " | " + T.motif_dim(sad=True) + " | 0:4 | 0:4",
                    tonic='F5', bar=57)
    for ph in S.line(shriek + dz_run + motif, tp, 'dizi', vib_depth=0.13):
        mx.add('dizi', ph[1], ph[0], pan=0.18)

    # ------------------------------------------------ strings
    sp = []
    for b0 in (17, 49, 57):
        for b in range(b0, b0 + 8, 2):
            r = root(b)
            sp.append((b, 2, [r, r + 7, r + 12]))
    T.chords(mx, 'strings', sp, tp, vel=0.55, overlap=0.2,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=0.25, release=0.5, tremolo=0.7))
    T.chords(mx, 'strings', [(33, 4, T.ch("D2 A2 D3")), (37, 4, T.ch("G2 D3 A3")), (41, 4, T.ch("D2 A2 E3")),
                             (45, 4, T.ch("D2 A2 E3 A3"))], tp, vel=0.5, overlap=0.4,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.0, release=1.0, tremolo=0.5))

    out, kept = mx.render({'hall': T.IR('room'), 'valley': T.IR('valley')}, keep=('dizi', 'erhu'))
    return dict(audio=out, loop=True, lufs=-17.0, quality=0.3, ceiling=-1.6, title="血染咸阳", levels=mx.levels,
                glue=dict(thresh_db=-18.0, ratio=2.0, makeup_db=0.0),
                checks=[("erhu run b9-16", kept['erhu'], run1, tp),
                        ("dizi MOTIF (falling) b57-60", kept['dizi'], motif[:14], tp)])
