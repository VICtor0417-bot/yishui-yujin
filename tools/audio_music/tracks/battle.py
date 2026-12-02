"""battle - 遭遇  (loop, 64 bars 4/4 at 132 bpm = 116 s, A 羽 (C 宫), middle section D 羽)

山匪 / 秦兵 encounters: war drums drive, a pipa ostinato runs underneath, the
zhu and dizi trade short, hard phrases.  Urgent, never triumphant.
  1-8    drums; pipa ostinato from bar 5
  9-16   zhu theme (struck, tremolo cadences)
  17-24  dizi: the 易水 motif in diminution + answer, tremolo strings
  25-32  breakdown: drums thin, pipa tremolo, roll
  33-40  zhu theme a fourth higher (D 羽), dizi doubles the cadences
  41-48  dizi: the MOTIF in full over the drums, then on zhu with the falling ending
  49-56  zhu theme, dizi diminished motif on top
  57-64  drums + ostinato, roll back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 132
BARS = 64

THEME = ("6:1/2 6:1/2 1':1/2 6:1/2 5:1/2 6:1/2 3:1 | 6:1/2 6:1/2 1':1/2 2':1/2 3':1 2':1/2 1':1/2 | "
         "6:1/2 5:1/2 3:1/2 5:1/2 6:1/2 1':1/2 6:1/2 5:1/2 | 3:2* 0:2 | "
         "6:1/2 6:1/2 1':1/2 6:1/2 5:1/2 6:1/2 3:1 | 6:1/2 6:1/2 1':1/2 2':1/2 3':1 2':1/2 1':1/2 | "
         "2':1/2 1':1/2 6:1/2 5:1/2 3:1/2 5:1/2 6:1 | 6:3* 0:1")
ROOTS_A = ['A2', 'A2', 'F2', 'G2', 'A2', 'A2', 'G2', 'A2']
ROOTS_D = ['D3', 'D3', 'F2', 'G2', 'D3', 'D3', 'C3', 'D3']


def root(b):
    return S.note((ROOTS_D if 33 <= b <= 40 else ROOTS_A)[(b - 1) % 8])


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('dizi', level=-19.0, eq=S.EQ_DIZI, sends={'hall': 0.3})
    mx.stem('zhu', level=-19.5, eq=S.EQ_ZHU, body=S.body_ir(S.ZHU_BODY), sends={'hall': 0.28})
    mx.stem('pipa', level=-24.0, eq=S.EQ_PIPA, body=S.body_ir(S.PIPA_BODY), sends={'hall': 0.2})
    mx.stem('ruan', level=-23.0, eq=S.EQ_RUAN, body=S.body_ir(S.RUAN_BODY), sends={'hall': 0.15})
    mx.stem('strings', level=-25.0, eq=S.EQ_LOWSTR, sends={'hall': 0.3})
    mx.stem('dagu', level=-19.5, eq=[('hp', 35, 0.7), ('lp', 6000, 0.6)], sends={'valley': 0.22})
    mx.stem('taiko', level=-22.0, eq=[('hp', 30, 0.7), ('lp', 3000, 0.6)], sends={'valley': 0.3})
    mx.stem('tanggu', level=-23.5, eq=[('hp', 70, 0.7)], sends={'hall': 0.22})
    mx.stem('bangu', level=-30.0, eq=[('hp', 300, 0.7)], sends={'hall': 0.15})
    mx.stem('perc', level=-28.0, eq=[('hp', 300, 0.7)], sends={'hall': 0.25})
    mx.stem('gong', level=-26.0, eq=[('hp', 50, 0.7)], sends={'hall': 0.3})
    mx.stem('cym', level=-30.0, eq=[('hp', 900, 0.7)], sends={'hall': 0.3})

    # ------------------------------------------------ drums
    full = list(range(1, 25)) + list(range(33, 65))
    for b in full:
        fill = (b % 8 == 0)
        dg = "X.....x.X...x.xx" if b % 4 == 0 else "X.....x.X...x..."
        tg = "..x.x.o...x.x.oo" if not fill else "..x.x.o.x.x.xxxx"
        v = 0.8 if b <= 4 or b >= 57 else 0.95
        T.place_drum(mx, 'dagu', 'dagu', T.hits(dg, bar=b, vel=v), tp, rng=rng)
        T.place_drum(mx, 'tanggu', 'tanggu', T.hits(tg, bar=b, vel=0.8), tp, pan=0.25, rng=rng, tune_jit=0.015)
        if b > 4:
            T.place_drum(mx, 'bangu', 'bangu', T.hits("x.oox.oox.oox.oo", bar=b, vel=0.7), tp, pan=-0.3, rng=rng)
            T.place_clap(mx, 'perc', 'ban', T.hits("....X.......X...", bar=b, vel=0.7), tp, pan=-0.15, rng=rng)
        if b % 2 == 1:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X...............", bar=b, vel=0.8), tp, rng=rng)
    for b in range(25, 33):                                     # breakdown
        T.place_drum(mx, 'taiko', 'taiko', T.hits("X...............", bar=b, vel=0.7), tp, rng=rng)
        T.place_drum(mx, 'tanggu', 'tanggu', T.hits("..o...o...o...o.", bar=b, vel=0.5 + 0.04 * (b - 25)), tp,
                     pan=0.25, rng=rng)
        T.place_drum(mx, 'bangu', 'rim', T.hits("x...x...x...x...", bar=b, vel=0.6), tp, pan=-0.3, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(31), tp.b(33), 0.25, 0.2, 1.0, curve=1.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(64, 2), tp.b(65), 0.25, 0.4, 0.95, curve=1.3), tp, rng=rng)
    for b in (9, 17, 33, 41, 49):
        mx.add('cym', S.cymbal(2.2, 0.8, kind='crash'), tp.at(b), pan=0.25)
    for b in (33, 41):
        mx.add('gong', S.gong(98.0, 5.0, 0.8, kind='big'), tp.at(b), pan=-0.2)
    mx.add('cym', S.cymbal(2.5, 0.5, kind='crash')[::-1].copy(), tp.at(33) - 2.5)

    # ------------------------------------------------ pipa ostinato / ruan bass
    pn, rn = [], []
    for b in range(1, BARS + 1):
        m0 = root(b)
        if 25 <= b <= 32:
            continue
        rn.append(S.Note(tp.b(b), 1.5, m0, 0.75))
        rn.append(S.Note(tp.b(b) + 1.5, 0.5, m0 + 7, 0.5))
        rn.append(S.Note(tp.b(b) + 2, 1.0, m0, 0.65))
        rn.append(S.Note(tp.b(b) + 3, 1.0, m0 + 7, 0.55))
        if b < 5:
            continue
        pat = [m0 + 12, m0 + 19, m0 + 24, m0 + 19]
        for i in range(16):
            v = 0.62 if i % 4 == 0 else 0.4
            pn.append(S.Note(tp.b(b) + i * 0.25, 0.25, pat[i % 4], v))
    mx.put('pipa', S.pluck_line(T.humanize(pn, rng, 0.003, 0.08), tp, 'pipa', ring=0.35), pan=0.3)
    mx.put('ruan', S.pluck_line(T.humanize(rn, rng, 0.005, 0.06), tp, 'ruan', ring=0.6), pan=-0.1)
    for b, m in ((25, 'A3'), (27, 'A3'), (29, 'C4'), (31, 'E4')):          # breakdown tremolo, rising
        mx.add('pipa', S.tremolo('pipa', S.note(m), tp.at(b + 2) - tp.at(b) - 0.1, 0.55,
                                 swell=(0.4, 0.8 + 0.05 * (b - 25) / 2, 0.6)), tp.at(b), pan=0.3)

    # ------------------------------------------------ zhu theme
    zhu1 = T.score("f " + THEME, tonic='C4', bar=9)
    zhu2 = T.score("f " + THEME, tonic='F4', bar=33)
    zhu3 = T.score("ff " + THEME, tonic='C4', bar=49)
    zhu_m = T.score("f 3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6,:4*",
                    tonic='C4', bar=45)
    zhu_low = []
    for b in list(range(17, 25)) + list(range(41, 45)):
        zhu_low.append(S.Note(tp.b(b), 2.0, root(b) + 12, 0.8))
        zhu_low.append(S.Note(tp.b(b) + 2, 2.0, root(b) + 19, 0.65))
    mx.put('zhu', S.pluck_line(T.humanize(zhu1 + zhu2 + zhu3 + zhu_m + zhu_low, rng, 0.004, 0.05), tp, 'zhu',
                               ring=0.8, trem_rate=12.0), pan=-0.25)

    # ------------------------------------------------ dizi
    dim1 = T.score("f " + T.motif_dim() + " | 1':1 6:1/2 5:1/2 6:1 3:1 | 5:1/2 6:1/2 5:1/2 3:1/2 2:2v | " +
                   T.motif_dim() + " | 1':1/2 2':1/2 3':1 2':1/2 1':1/2 6:1 | 6:3v 0:1", tonic='C5', bar=17)
    cad = T.score("f 0:4 | 0:4 | 0:4 | 3:2v 0:2 | 0:4 | 0:4 | 0:4 | 6:3v 0:1", tonic='F5', bar=33)
    motif = T.score("ff " + T.motif(ornate=True), tonic='C5', bar=41)
    dim2 = T.score("f 0:4 | 0:4 | " + T.motif_dim() + " | 0:4 | 0:4 | " + T.motif_dim(sad=True), tonic='C5', bar=49)
    for ph in S.line(dim1 + cad + motif + dim2, tp, 'dizi', vib_depth=0.12):
        mx.add('dizi', ph[1], ph[0], pan=0.12)

    # ------------------------------------------------ tremolo strings
    sp = []
    for b0 in (17, 41, 49):
        for b in range(b0, b0 + 8, 2):
            r = root(b)
            sp.append((b, 2, [r, r + 7, r + 12]))
    T.chords(mx, 'strings', sp, tp, vel=0.55, overlap=0.2,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=0.25, release=0.5, tremolo=0.7))
    rise = [(29, 2, T.ch("A2 E3 A3")), (31, 2, T.ch("A2 E3 B3 E4"))]
    T.chords(mx, 'strings', rise, tp, vel=0.6, overlap=0.2,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.0, release=0.3, tremolo=0.8))

    out, kept = mx.render({'hall': T.IR('room'), 'valley': T.IR('valley')}, keep=('dizi',))
    return dict(audio=out, loop=True, lufs=-17.0, quality=0.3, ceiling=-1.6, title="遭遇", levels=mx.levels,
                glue=dict(thresh_db=-18.0, ratio=2.0, makeup_db=0.0),
                checks=[("dizi MOTIF b41-44", kept['dizi'], motif, tp)])
