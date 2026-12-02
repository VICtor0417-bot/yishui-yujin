"""palace_strike - 图穷匕见  (loop, 48 bars 4/4 at 160 bpm = 72 s, B 羽 / D 宫 with the 变徵 G# - the key of `boss_king`)

the assassination attempt in the throne hall.  No introduction: bar 1 beat 1
is a full-force hit (dagu + taiko + tanggu + gong + crash + a falling zheng
glissando) and the tanggu is already running sixteenths.  Dizi and xiao do
not sing - they stab; the zheng scrapes and shakes (刮奏 / 摇指).
  1-4    THE HIT; tanggu 16ths with accents, zheng ostinato, a dizi stab in bar 3
  5-12   dizi stabs (odd bars) / xiao stabs (even bars), zheng glissandi
  13-20  the 易水 motif in diminution on dizi, xiao answers, tremolo strings
  21-28  held breath: drums drop to a quiet 16th pulse, xiao + zheng tremolo climb, roll
  29-40  everything: heaviest drums, stabs every bar, glissandi, the motif again
  41-48  drums + ostinato, last stabs, roll back into the hit
"""
import numpy as np

import synth as S
import theme as T

BPM = 160
BARS = 48

OST_B = [0, 7, 12, 7, 0, 7, 10, 7, 0, 9, 12, 9, 0, 7, 12, 15]        # on B3 (G# = 变徵 of D)
OST_D = [0, 7, 12, 7, 0, 6, 12, 6, 0, 7, 12, 7, 0, 6, 12, 6]         # on D4 with the tritone
SCALE = T.ch("B3 D4 E4 F#4 A4 B4 D5 E5 F#5 A5 B5 D6 E6 F#6")         # B 羽 pentatonic

# dizi stabs (tonic D5) / xiao stabs (tonic D4); every one is exactly one bar
DZ = {'a': "[5]6:1/2! 0:1/2 [5]6:1/2! 0:1/2 6:1.5f 0:1/2",
      'b': "0:2 3:1/4 5:1/4 6:1/4 1':1/4 6:1f",
      'c': "1':1/2! 6:1/2! #4:1> 0:2",
      'd': "6:1/4! 6:1/4! 6:1/2> 0:1 5:1/4 6:1/4 1':1.5f"}
XO = {'a': "6:1/2> 5:1/2 3:1 #4:2v",
      'b': "3:1> 2:1/2 1:1/2 6,:2v",
      'c': "0:1 6,:1/2> 1:1/2 2:1/2 3:1/2 #4:1v"}


def gliss(mx, stem, t_end, ms, span, v0, v1, pan, rng, last=1.6):
    """Zheng glissando (刮奏); the LAST note lands on t_end."""
    k = len(ms)
    for i, m in enumerate(ms):
        u = i / max(k - 1, 1)
        t = t_end - span * (1.0 - u) + float(rng.normal(0, 0.002)) * (i < k - 1)
        mx.add(stem, S.zheng(m, last if i == k - 1 else 0.6, v0 + (v1 - v0) * u, rng=rng), t, pan=pan)


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('dizi', level=-18.5, eq=S.EQ_DIZI, sends={'palace': 0.28})
    mx.stem('xiao', level=-19.0, eq=S.EQ_XIAO, sends={'palace': 0.4})
    mx.stem('zheng', level=-23.5, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'palace': 0.15})
    mx.stem('zhengfx', level=-19.5, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'palace': 0.3})
    mx.stem('strings', level=-25.0, eq=S.EQ_LOWSTR, sends={'palace': 0.3})
    mx.stem('dagu', level=-19.0, eq=[('hp', 35, 0.7), ('lp', 6000, 0.6)], sends={'palace': 0.2})
    mx.stem('taiko', level=-21.0, eq=[('hp', 28, 0.7), ('lp', 3000, 0.6)], sends={'palace': 0.28})
    mx.stem('tanggu', level=-20.5, eq=[('hp', 70, 0.7)], sends={'palace': 0.18})
    mx.stem('bangu', level=-29.5, eq=[('hp', 300, 0.7)], sends={'palace': 0.12})
    mx.stem('perc', level=-28.5, eq=[('hp', 300, 0.7)], sends={'palace': 0.2})
    mx.stem('gong', level=-24.5, eq=[('hp', 45, 0.7)], sends={'palace': 0.3})
    mx.stem('cym', level=-29.5, eq=[('hp', 900, 0.7)], sends={'palace': 0.3})

    hold = set(range(21, 29))
    heavy = set(range(29, 41))

    # ------------------------------------------------ THE HIT (bar 1, beat 1, sample 0 - no jitter, no fade-in)
    mx.add('dagu', S.drum('dagu', 1.15, rng=rng), 0.0)
    mx.add('taiko', S.drum('taiko', 1.1, rng=rng), 0.0)
    mx.add('tanggu', S.drum('tanggu', 1.1, rng=rng), 0.0, pan=0.25)
    mx.add('gong', S.gong(73.4, 6.0, 1.0, kind='big'), 0.0, pan=-0.15)
    mx.add('cym', S.cymbal(2.5, 1.0, kind='crash'), 0.0, pan=0.25)
    for i, m in enumerate(SCALE[::-1][:11]):                         # zheng scrape falling from the top
        mx.add('zhengfx', S.zheng(m, 0.9 if i < 10 else 2.0, 0.95 - 0.02 * i, rng=rng), 0.004 + i * 0.021, pan=-0.2)

    # ------------------------------------------------ drums
    TG = ["..xxX.xxX.xxXxxx", "XxxxX.xxXxxxX.xx", "X.xxX.xxXxxxXxxx", "XxxxX.xxX.xxXxxx"]
    DG = ["...X..X.X..X..X.", "X..X..X.X..X..X.", "X..X..X.X.X.X...", "X..X..X.X..X..X."]
    for b in range(1, BARS + 1):
        if b in hold:
            v = 0.42 + 0.05 * (b - 21)
            T.place_drum(mx, 'tanggu', 'tanggu', T.hits("x.oox.oox.oox.oo" if b < 25 else "xooxxooxxooxxoox", bar=b, vel=v),
                         tp, pan=0.25, rng=rng, tune_jit=0.012)
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......o.......", bar=b, vel=0.75), tp, rng=rng)
            T.place_drum(mx, 'perc', 'rim', T.hits("....x.......x.x.", bar=b, vel=0.6), tp, pan=-0.3, rng=rng)
            continue
        k = (b - 1) % 4
        tg, dg = TG[k], DG[k]
        if b > 1 and k == 0:
            tg, dg = "X.xxX.xxX.xxXxxx", "X..X..X.X..X..X."
        if b % 8 == 0 or b == 4:
            tg, dg = "XxxxXxxxXxXxXXXX", "X..X..X.X.X.XXXX"
        hv = b in heavy
        T.place_drum(mx, 'tanggu', 'tanggu', T.hits(tg, bar=b, vel=0.95 if hv else 0.85), tp, pan=0.25, rng=rng,
                     tune_jit=0.015)
        T.place_drum(mx, 'dagu', 'dagu', T.hits(dg, bar=b, vel=1.0 if hv else 0.88), tp, rng=rng)
        T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x......." if hv else "X...............", bar=b, vel=0.9)
                     if b > 1 else T.hits("........x.......", bar=b, vel=0.9), tp, rng=rng)
        T.place_drum(mx, 'bangu', 'bangu', T.hits("xooxxooxxooxxoox", bar=b, vel=0.7), tp, pan=-0.3, rng=rng)
        T.place_clap(mx, 'perc', 'ban', T.hits("....X.......X...", bar=b, vel=0.7), tp, pan=-0.15, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(27), tp.b(29), 0.25, 0.2, 1.05, curve=1.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(48, 2), tp.b(49), 0.25, 0.45, 1.0, curve=1.3), tp, rng=rng)
    for b in (13, 29, 37):
        mx.add('gong', S.gong(73.4, 6.0, 0.9, kind='big'), tp.at(b), pan=-0.15)
        mx.add('cym', S.cymbal(2.5, 0.9, kind='crash'), tp.at(b), pan=0.25)
    for b in (5, 9, 17, 33, 41):
        mx.add('cym', S.cymbal(1.8, 0.6, kind='crash'), tp.at(b), pan=0.25)
    mx.add('gong', S.gong(62.0, 8.0, 0.7, kind='tamtam'), tp.at(21), pan=0.1)
    mx.add('cym', S.cymbal(2.4, 0.6, kind='crash')[::-1].copy(), tp.at(29) - 2.4)

    # ------------------------------------------------ zheng ostinato (16ths)
    zn = []
    for b in range(1, BARS + 1):
        if b in hold:
            continue
        on_d = (b % 4 == 3)
        m0 = S.note('D4') if on_d else S.note('B3')
        ivs = OST_D if on_d else OST_B
        for i in range(16):
            if b == 1 and i < 2:
                continue                                              # leave the hit alone
            zn.append(S.Note(tp.b(b) + i * 0.25, 0.25, m0 + ivs[i], 0.66 if i % 4 == 0 else 0.42))
    mx.put('zheng', S.pluck_line(T.humanize(zn, rng, 0.003, 0.08), tp, 'zheng', ring=0.3), pan=0.3)

    # ------------------------------------------------ zheng glissandi / tremolo (杀气)
    up, down = SCALE[2:13], SCALE[::-1][1:12]
    for b in (5, 9, 13, 17, 29, 31, 33, 35, 37, 39, 41, 45):          # rip up into the downbeat
        gliss(mx, 'zhengfx', tp.at(b), up, 0.24, 0.5, 1.0, -0.2, rng)
    for b in (7, 11, 15, 19, 30, 34, 38, 43, 47):                     # scrape down after beat 3
        gliss(mx, 'zhengfx', tp.at(b, 2) + 0.22, down, 0.22, 0.95, 0.6, -0.2, rng, last=1.0)
    for b, m in ((6, 'B4'), (10, 'D5'), (14, 'F#5'), (18, 'G#5'), (32, 'B5'), (36, 'G#5'), (40, 'B5'), (44, 'F#5')):
        mx.add('zhengfx', S.tremolo('zheng', S.note(m), tp.at(b + 1) - tp.at(b, 2) - 0.05, 0.6,
                                    swell=(0.5, 1.0, 0.75), ring=0.5, rng=rng), tp.at(b, 2), pan=-0.2)
    for b, m in ((21, 'B3'), (23, 'D4'), (25, 'F#4'), (27, 'G#4')):   # held breath: climbing 摇指
        mx.add('zhengfx', S.tremolo('zheng', S.note(m), tp.at(b + 2) - tp.at(b) - 0.08, 0.5,
                                    swell=(0.35, 0.6 + 0.1 * (b - 21) / 2, 0.5), ring=0.6, rng=rng), tp.at(b), pan=-0.2)

    # ------------------------------------------------ dizi: stabs + the motif in diminution
    dz = []
    for b, k in ((3, 'c'), (5, 'a'), (7, 'b'), (9, 'd'), (11, 'c'),
                 (29, 'a'), (30, 'c'), (31, 'd'), (32, 'b'), (37, 'a'), (38, 'b'), (39, 'd'), (40, 'c'),
                 (42, 'a'), (44, 'c'), (46, 'd')):
        dz += T.score("ff " + DZ[k], tonic='D5', bar=b)
    motif1 = T.score("ff " + T.motif_dim(), tonic='D5', bar=13)
    motif2 = T.score("ff " + T.motif_dim(sad=True), tonic='D5', bar=17)
    motif3 = T.score("ff " + T.motif_dim(), tonic='D5', bar=33)
    motif4 = T.score("ff " + T.motif_dim(), tonic='D5', bar=35)
    alln = sorted(dz + motif1 + motif2 + motif3 + motif4, key=lambda q: q.t)
    for ph in S.line(alln, tp, 'dizi', vib_depth=0.12):
        mx.add('dizi', ph[1], ph[0], pan=0.15)

    # ------------------------------------------------ xiao: lower, breathier stabs + the held breath
    xo = []
    for b, k in ((6, 'a'), (8, 'b'), (10, 'c'), (12, 'a'), (15, 'b'), (16, 'c'), (19, 'a'), (20, 'b'),
                 (41, 'a'), (43, 'c'), (45, 'b'), (47, 'c')):
        xo += T.score("f " + XO[k], tonic='D4', bar=b)
    xo_hold = T.score("mf 6,:3v 1:1 | 2:2 3:2 | #4:4v | 3:2 0:2 | 6,:2 3:2 | #4:3v 6:1 | 6:4v | #4:2 0:2", tonic='D4',
                      bar=21)
    T.ramp(xo_hold, tp.b(21), tp.b(29), 0.85, 1.2)
    xall = sorted(xo + xo_hold, key=lambda q: q.t)
    for ph in S.line(xall, tp, 'xiao', breath=0.16, hiss=0.05, attack=0.045):
        mx.add('xiao', ph[1], ph[0], pan=-0.12)

    # ------------------------------------------------ tremolo low strings
    sp = [(b, 2, T.ch("B1 F#2 B2")) for b in (13, 15, 17, 19)]
    sp += [(b, 2, T.ch("B1 F#2 B2") if (b - 29) % 4 == 0 else T.ch("D2 A2 D3")) for b in range(29, 41, 2)]
    T.chords(mx, 'strings', sp, tp, vel=0.6, overlap=0.15,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=0.2, release=0.4, tremolo=0.75))
    T.chords(mx, 'strings', [(21, 4, T.ch("B1 F#2 B2")), (25, 4, T.ch("B1 F#2 G#3 D4"))], tp, vel=0.55, overlap=0.2,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.5, release=0.3, tremolo=0.8))

    out, kept = mx.render({'palace': T.IR('hall')}, keep=('dizi', 'xiao'))
    return dict(audio=out, loop=True, lufs=-17.0, quality=0.3, ceiling=-1.6, title="图穷匕见", levels=mx.levels,
                glue=dict(thresh_db=-18.0, ratio=2.0, makeup_db=0.0),
                checks=[("dizi MOTIF dim b13-14 (B羽)", kept['dizi'], motif1, tp),
                        ("dizi MOTIF dim b33-34", kept['dizi'], motif3, tp),
                        ("xiao held breath b21-28", kept['xiao'], xo_hold, tp)])
