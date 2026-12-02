"""journey - 西行  (loop, 40 bars 4/4 at 84 bpm = 114 s, G 宫 / 徵调 on D, E 羽 for the motif)

the long road west to Qin: a walking ruan bass, hand drum and wooden fish keep
the pace; the dizi is the open sky (a little hope), the erhu is the tired
feet (a little weariness); in the middle the xiao remembers the 易水 motif.
  1-4    ruan + hand drum + muyu
  5-12   dizi tune A (徵调, ends on D)
  13-20  erhu tune B, lower, drums thin
  21-24  xiao: the 易水 MOTIF in E 羽, zheng arpeggios
  25-28  dizi answer, cadence on 徵
  29-36  dizi tune A again, erhu long notes underneath
  37-40  the walk goes on (back into bar 1)
"""
import numpy as np

import synth as S
import theme as T

BPM = 84
BARS = 40

CH = {'G': T.ch("G2 D3 G3 B3"), 'Em': T.ch("E2 B2 E3 G3"), 'C': T.ch("C3 G3 D4 E4"), 'D': T.ch("D3 A3 D4 E4")}
SEQ = ("G G Em D  G Em C D  G Em C G  Em C G Em  C D Em D  "
       "Em C D Em  G C D G  G Em C D  G Em C G  G G Em D").split()
ORDERS = [[0, 1, 2, 3, 2, 1, 2, 1], [0, 2, 1, 3, 2, 3, 1, 2], [0, 1, 3, 2, 1, 2, 3, 1]]

TUNE_A = ("5:1 6:1/2 1':1/2 2':1.5 1':1/2 | 6:1 5:1/2 3:1/2 5:2v | 3:1 5:1/2 6:1/2 1':1 6:1/2 5:1/2 | 2:3v 0:1 | "
          "5:1 6:1/2 1':1/2 2':1 3':1 | [3']2':1.5 1':1/2 6:1 5:1 | 6:1/2 1':1/2 6:1/2 5:1/2 3:1 2:1/2 3:1/2 | 5:3v 0:1")


def build():
    assert len(SEQ) == BARS
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('dizi', level=-20.0, eq=S.EQ_DIZI, sends={'valley': 0.3, 'hall': 0.3})
    mx.stem('erhu', level=-20.0, eq=S.EQ_ERHU, sends={'hall': 0.4, 'valley': 0.15})
    mx.stem('xiao', level=-19.5, eq=S.EQ_XIAO, sends={'hall': 0.45, 'valley': 0.2})
    mx.stem('ruan', level=-22.5, eq=S.EQ_RUAN, body=S.body_ir(S.RUAN_BODY), sends={'hall': 0.2})
    mx.stem('zheng', level=-26.0, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'hall': 0.35})
    mx.stem('pad', level=-29.5, eq=[('hp', 80, 0.7), ('lp', 2600, 0.6)], sends={'hall': 0.3})
    mx.stem('hand', level=-26.0, eq=[('hp', 70, 0.7)], sends={'hall': 0.22})
    mx.stem('muyu', level=-31.0, eq=[('hp', 300, 0.7)], sends={'valley': 0.35})
    mx.stem('wind', level=-36.0, eq=[('hp', 150, 0.7), ('lp', 6000, 0.6)])

    # ------------------------------------------------ ruan walking bass
    ruan = []
    for b in range(1, BARS + 1):
        r = CH[SEQ[b - 1]][0]
        thin = 13 <= b <= 20
        pat = [(0, 1.0, 0, 0.7), (1, 0.5, 7, 0.45), (1.5, 0.5, 12, 0.5), (2, 1.0, 7, 0.6), (3, 0.5, 12, 0.5),
               (3.5, 0.5, 7, 0.42)]
        if thin:
            pat = [(0, 2.0, 0, 0.62), (2, 1.0, 7, 0.5), (3, 1.0, 12, 0.45)]
        for bt, d, iv, v in pat:
            ruan.append(S.Note(tp.b(b) + bt, d, r + iv, v))
    mx.put('ruan', S.pluck_line(T.humanize(ruan, rng, 0.008, 0.07), tp, 'ruan'), pan=-0.15)

    # ------------------------------------------------ percussion: the walk
    full = [b for b in range(1, BARS + 1) if not 13 <= b <= 20]
    for b in full:
        pat = "x..ox.o.x..ox.oo" if b % 4 == 0 else "x..ox.o.x..ox.o."
        T.place_drum(mx, 'hand', 'hand', T.hits(pat, bar=b, vel=0.75), tp, pan=0.2, rng=rng, tune_jit=0.01)
    for b in range(13, 21):
        T.place_drum(mx, 'hand', 'hand', T.hits("x.....o.x.......", bar=b, vel=0.6), tp, pan=0.2, rng=rng)
    for b in range(1, BARS + 1):
        T.place_clap(mx, 'muyu', 'muyu', T.hits("....x.......x...", bar=b, vel=0.7), tp, pan=-0.3, rng=rng)

    # ------------------------------------------------ melodies
    dizi_a = T.score("mf " + TUNE_A, tonic='G4', bar=5)
    dizi_ans = T.score("mf 5:1 6:1/2 1':1/2 2':2v | 6:1/2 5:1/2 3:1 5:2~ | [5]3:1 2:1/2 1:1/2 2:1 3:1 | 5:3v 0:1",
                       tonic='G4', bar=25)
    dizi_a2 = T.score("mf " + TUNE_A, tonic='G4', bar=29)
    T.ramp(dizi_a2, tp.b(35), tp.b(37), 1.0, 0.8)
    for ph in S.line(T.humanize(dizi_a + dizi_ans + dizi_a2, rng, 0.006, 0.04), tp, 'dizi', vib_depth=0.13):
        mx.add('dizi', ph[1], ph[0], pan=0.18)

    erhu_b = T.score("mp 6,:2v 1:1 2:1~ | 3:1.5 2:1/2 1:1 6,:1 | 5,:1 6,:1 1:1.5 2:1/2 | 6,:3v 0:1 | "
                     "mf 3:1 5:1 6:1.5v 5:1/2 | 3:1 2:1/2 1:1/2 2:2~ | mp 1:1 6,:1 5,:1 6,:1/2 1:1/2 | 2:3v 0:1",
                     tonic='G4', bar=13)
    erhu_long = T.score("p 5,:4 | 6,:4 | 3:4 | 2:3 0:1 | 5,:4 | 2:4 | 3:2 2:2 | 5,:3 0:1", tonic='G4', bar=29)
    for ph in S.line(T.humanize(erhu_b + erhu_long, rng, 0.008, 0.04), tp, 'erhu', vib_depth=0.22):
        mx.add('erhu', ph[1], ph[0], pan=-0.22)

    xiao = T.score("mf " + T.motif(ornate=True), tonic='G4', bar=21)
    for ph in S.line(xiao, tp, 'xiao'):
        mx.add('xiao', ph[1], ph[0], pan=0.05)

    # ------------------------------------------------ zheng arpeggios (21-36)
    zn = []
    for b in range(21, 37):
        ms = CH[SEQ[b - 1]]
        for i, k in enumerate(ORDERS[(b * 5) % 3]):
            v = 0.55 if i == 0 else (0.42 if i % 2 == 0 else 0.35)
            if b >= 35:
                v *= 0.8
            zn.append(S.Note(tp.b(b) + i * 0.5, 0.5, ms[k] + 12, v))
    mx.put('zheng', S.pluck_line(T.humanize(zn, rng, 0.008, 0.08), tp, 'zheng', ring=1.2), pan=0.32)

    # ------------------------------------------------ pad + road wind
    T.chords(mx, 'pad', [(b, 1, [m + 12 for m in CH[SEQ[b - 1]][:3]]) for b in range(1, BARS + 1)], tp, kind='warm',
             vel=0.45, attack=0.9, release=1.2, overlap=0.5)
    mx.add('wind', T.loop_texture(lambda L: S.wind_texture(L, 1.0, center=520, gust=0.09, whistle=0.15), dur), 0.0)

    out, kept = mx.render({'hall': T.IR('hall'), 'valley': T.IR('valley')}, keep=('dizi', 'xiao'))
    return dict(audio=out, loop=True, lufs=-18.0, quality=0.35, title="西行", levels=mx.levels,
                checks=[("dizi tune A b5-12", kept['dizi'], dizi_a, tp),
                        ("xiao MOTIF b21-24 (E羽)", kept['xiao'], xiao, tp)])
