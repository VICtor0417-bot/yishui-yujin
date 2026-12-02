"""spar_tense - 切磋  (loop, 32 bars 4/4 at 108 bpm = 71 s, E 羽 (G 宫) - the key of `journey`)

sparring on the sandy shore at dusk: two allies testing each other.  Driven
and alert, never deadly - a hand drum and a woodblock keep a steady pulse,
the zheng runs a galloping ostinato, the dizi throws short phrases that the
zheng answers (a strike, a parry).
  1-4    hand drum + bangzi pulse + ruan; zheng ostinato from bar 3
  5-8    full groove
  9-16   dizi phrase (2 bars) / zheng answer (2 bars), twice
  17-20  circling: drums thin, zheng tremolo rises, rim clicks, hand-drum roll
  21-28  dizi phrase a third higher / zheng answers, full groove
  29-32  groove alone, fill back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 108
BARS = 32

ROOTS = ['E2', 'E2', 'G2', 'A2', 'E2', 'E2', 'D3', 'B2']
# ostinato strings per root (all inside G 宫 pentatonic: G A B D E)
OST = {'E2': T.ch("E4 B4 E5 D5"), 'G2': T.ch("G4 D5 G5 E5"), 'A2': T.ch("A4 E5 A5 G5"),
       'D3': T.ch("D4 A4 D5 B4"), 'B2': T.ch("B3 E4 B4 A4")}
OST_RHY = "x.xxx.x.x.xxx.x."                      # galloping 16ths
OST_IDX = [0, 1, 2, 1, 3, 1, 2, 1, 0, 1, 2, 3]
PENTA = T.ch("E4 G4 A4 B4 D5 E5 G5 A5 B5 D6 E6")

DIZI_A = ("f 6:1/2 6:1/2 1':1/2 2':1/2 3':1 2':1/2 1':1/2 | 6:1/2 5:1/2 6:1/2 1':1/2 6:2v | 0:4 | 0:4 | "
          "3':1/2 3':1/2 2':1/2 1':1/2 2':1 1':1/2 6:1/2 | 5:1/2 6:1/2 1':1/2 2':1/2 6:2v | 0:4 | 0:4")
DIZI_B = ("f 3':1/2 5':1/2 3':1/2 2':1/2 1':1/2 2':1/2 3':1 | 2':1/2 1':1/2 6:1/2 1':1/2 2':2v | 0:4 | 0:4 | "
          "6:1/2 1':1/2 2':1/2 3':1/2 5':1 3':1 | 2':1/2 1':1/2 6:1/2 5:1/2 6:2v | 0:4 | 0:4")


def run(mx, stem, t_end, ms, span, v0, v1, pan, rng):
    """Short zheng run (刮奏) whose LAST note lands on t_end."""
    k = len(ms)
    for i, m in enumerate(ms):
        u = i / max(k - 1, 1)
        t = t_end - span * (1.0 - u) + float(rng.normal(0, 0.003)) * (i < k - 1)
        mx.add(stem, S.zheng(m, 1.4 if i == k - 1 else 0.7, v0 + (v1 - v0) * u, rng=rng), t, pan=pan)


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('dizi', level=-20.0, eq=S.EQ_DIZI, sends={'hall': 0.3, 'valley': 0.2})
    mx.stem('zheng', level=-22.5, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'hall': 0.28})
    mx.stem('zhengfx', level=-21.0, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'hall': 0.32})
    mx.stem('ruan', level=-22.0, eq=S.EQ_RUAN, body=S.body_ir(S.RUAN_BODY), sends={'hall': 0.18})
    mx.stem('hand', level=-22.5, eq=[('hp', 70, 0.7)], sends={'hall': 0.2})
    mx.stem('slap', level=-27.0, eq=[('hp', 200, 0.7)], sends={'hall': 0.22})
    mx.stem('wood', level=-28.5, eq=[('hp', 300, 0.7)], sends={'valley': 0.3})
    mx.stem('tanggu', level=-26.0, eq=[('hp', 70, 0.7)], sends={'hall': 0.25})

    thin = set(range(17, 21))

    # ------------------------------------------------ percussion: the pulse
    for b in range(1, BARS + 1):
        T.place_clap(mx, 'wood', 'bangzi', T.hits("x.o.x.o.x.o.x.o.", bar=b, vel=0.6 if b in thin else 0.75), tp,
                     pan=-0.3, rng=rng)
        if b in thin:
            T.place_drum(mx, 'hand', 'hand', T.hits("x.....o.x.......", bar=b, vel=0.6), tp, pan=0.2, rng=rng)
            T.place_drum(mx, 'slap', 'rim', T.hits("....x.......x.x.", bar=b, vel=0.6), tp, pan=0.35, rng=rng)
            continue
        fill = (b % 4 == 0)
        hp = "x..ox.oox.ooxxxx" if fill else "x..ox.o.x.oox.o."
        T.place_drum(mx, 'hand', 'hand', T.hits(hp, bar=b, vel=0.8), tp, pan=0.2, rng=rng, tune_jit=0.01)
        if b > 2:
            T.place_drum(mx, 'slap', 'slap', T.hits("....x..o....x..." if not fill else "....x..o....x.xx", bar=b, vel=0.7),
                         tp, pan=0.35, rng=rng)
        if b > 4:
            T.place_drum(mx, 'tanggu', 'tanggu', T.hits("X.........x.....", bar=b, vel=0.7), tp, pan=-0.1, rng=rng,
                         tune_jit=0.01)
    T.place_drum(mx, 'hand', 'hand', T.roll(tp.b(20, 2), tp.b(21), 0.25, 0.35, 0.95, curve=1.4), tp, pan=0.2, rng=rng)

    # ------------------------------------------------ ruan bass + zheng ostinato
    rn, zn = [], []
    for b in range(1, BARS + 1):
        rname = ROOTS[(b - 1) % 8]
        r = S.note(rname)
        if b in thin:
            rn.append(S.Note(tp.b(b), 3.0, S.note('E2'), 0.6))
            continue
        for bt, d, iv, v in ((0, 1.0, 0, 0.75), (1.5, 0.5, 7, 0.5), (2, 1.0, 0, 0.65), (3, 0.5, 7, 0.5),
                             (3.5, 0.5, 12, 0.45)):
            rn.append(S.Note(tp.b(b) + bt, d, r + iv, v))
        if b < 3:
            continue
        answer = b in (11, 12, 15, 16, 23, 24, 27, 28)
        k = 0
        for i, c in enumerate(OST_RHY):
            if c != 'x':
                continue
            v = 0.62 if i % 4 == 0 else 0.42
            if answer:
                v *= 1.12
            zn.append(S.Note(tp.b(b) + i * 0.25, 0.25, OST[rname][OST_IDX[k % len(OST_IDX)]], v))
            k += 1
    mx.put('ruan', S.pluck_line(T.humanize(rn, rng, 0.006, 0.06), tp, 'ruan'), pan=-0.15)
    mx.put('zheng', S.pluck_line(T.humanize(zn, rng, 0.004, 0.08), tp, 'zheng', ring=0.5), pan=0.28)

    # ------------------------------------------------ zheng answers (the parry) + circling tremolo
    for b in (11, 15, 23, 27):
        hi = b in (23, 27)
        ms = PENTA[3:9] if hi else PENTA[1:7]
        run(mx, 'zhengfx', tp.at(b), ms, 0.26, 0.45, 0.85, -0.2, rng)                  # up, landing on the bar
        run(mx, 'zhengfx', tp.at(b + 1, 2), ms[::-1], 0.26, 0.6, 0.75, -0.2, rng)      # and back down
    for b, m, pk in ((17, 'E4', 0.7), (18, 'G4', 0.78), (19, 'B4', 0.86), (20, 'D5', 0.95)):
        mx.add('zhengfx', S.tremolo('zheng', S.note(m), tp.at(b + 1) - tp.at(b) - 0.05, 0.55,
                                    swell=(0.45, pk, 0.7), ring=0.6, rng=rng), tp.at(b), pan=-0.2)
    run(mx, 'zhengfx', tp.at(21), PENTA[2:10], 0.3, 0.45, 0.9, -0.2, rng)

    # ------------------------------------------------ dizi
    dizi_a = T.score(DIZI_A, tonic='G4', bar=9)
    dizi_b = T.score(DIZI_B, tonic='G4', bar=21)
    for ph in S.line(dizi_a + dizi_b, tp, 'dizi', vib_depth=0.13):
        mx.add('dizi', ph[1], ph[0], pan=0.12)

    out, kept = mx.render({'hall': T.IR('room'), 'valley': T.IR('valley')}, keep=('dizi',))
    return dict(audio=out, loop=True, lufs=-18.0, quality=0.35, title="切磋", levels=mx.levels,
                glue=dict(thresh_db=-19.0, ratio=1.8, makeup_db=0.0),
                checks=[("dizi phrase A b9-16", kept['dizi'], dizi_a, tp),
                        ("dizi phrase B b21-28", kept['dizi'], dizi_b, tp)])
