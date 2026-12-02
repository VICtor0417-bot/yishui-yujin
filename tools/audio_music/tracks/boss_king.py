"""boss_king - 殿上  (loop, 64 bars 4/4 at 138 bpm = 111 s, D 宫 (palace) against B 羽 (易水))

the duel with the king of Qin in the throne hall.  The PALACE theme, struck
out on bells, low strings and war drums, has turned violent; the 易水 motif
(dizi, zhu) fights it - answering, interrupting, finally sounding at the same
time.  Both live on the same seven notes; only the 变徵 G# belongs to Qin.
  1-8    war drums, pipa ostinato with the tritone, bell tolls
  9-16   PALACE theme twice (bells + zhonghu + tremolo strings)
  17-24  the MOTIF answers on dizi / zhu ... and is cut off by the bells (21-24)
  25-32  clash: two bars palace / two bars diminished motif, alternating
  33-40  the king circles the pillar: drums drop to a pulse, erhu sings the motif, falling
  41-48  build: tremolo, roll
  49-56  both themes at once, twice
  57-64  drums + ostinato, bells toll, roll back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 138
BARS = 64


def bells(notes, tp, ring=2.6, vel=1.0, octave=0):
    ev = []
    for n in notes:
        if n.m is None:
            continue
        ev.append((tp.time(n.t), S.bell(n.m + octave, ring + 0.6 * n.d, min(1.0, n.v * vel), t60=2.2, bright=0.8)))
    return ev


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('bell', level=-19.0, eq=[('hp', 100, 0.7), ('lp', 9000, 0.6)], sends={'palace': 0.3})
    mx.stem('zhonghu', level=-21.5, eq=S.EQ_ZHONGHU, sends={'palace': 0.25})
    mx.stem('dizi', level=-18.5, eq=S.EQ_DIZI, sends={'palace': 0.28})
    mx.stem('erhu', level=-19.0, eq=S.EQ_ERHU, sends={'palace': 0.4})
    mx.stem('zhu', level=-20.5, eq=S.EQ_ZHU, body=S.body_ir(S.ZHU_BODY), sends={'palace': 0.25})
    mx.stem('pipa', level=-24.5, eq=S.EQ_PIPA, body=S.body_ir(S.PIPA_BODY), sends={'palace': 0.15})
    mx.stem('strings', level=-24.0, eq=S.EQ_LOWSTR, sends={'palace': 0.3})
    mx.stem('choir', level=-27.0, eq=S.EQ_CHOIR, sends={'palace': 0.4})
    mx.stem('dagu', level=-19.0, eq=[('hp', 35, 0.7), ('lp', 6000, 0.6)], sends={'palace': 0.2})
    mx.stem('taiko', level=-20.5, eq=[('hp', 28, 0.7), ('lp', 3000, 0.6)], sends={'palace': 0.28})
    mx.stem('tanggu', level=-24.0, eq=[('hp', 70, 0.7)], sends={'palace': 0.2})
    mx.stem('perc', level=-28.5, eq=[('hp', 300, 0.7)], sends={'palace': 0.2})
    mx.stem('gong', level=-24.5, eq=[('hp', 45, 0.7)], sends={'palace': 0.3})
    mx.stem('cym', level=-30.0, eq=[('hp', 900, 0.7)], sends={'palace': 0.3})

    palace_bars = set(range(9, 17)) | set(range(21, 25)) | {25, 26, 29, 30} | set(range(49, 57))
    motif_bars = set(range(17, 21)) | {27, 28, 31, 32}

    # ------------------------------------------------ drums
    for b in range(1, BARS + 1):
        if 33 <= b <= 40:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......o.......", bar=b, vel=0.8), tp, rng=rng)
            T.place_drum(mx, 'tanggu', 'rim', T.hits("....x.......x...", bar=b, vel=0.6), tp, pan=0.3, rng=rng)
            continue
        if 41 <= b <= 48:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x.......", bar=b, vel=0.85), tp, rng=rng)
            T.place_drum(mx, 'tanggu', 'tanggu', T.hits("x.x.x.x.x.x.x.x." if b < 45 else "x.xxx.xxx.xxx.xx", bar=b,
                                                         vel=0.55 + 0.05 * (b - 41)), tp, pan=0.25, rng=rng)
            continue
        heavy = b in palace_bars
        dg = "X...x...X...x.x." if heavy else "X.....x.X...x..."
        if b % 8 == 0:
            dg = "X...x...X.x.xxxx"
        T.place_drum(mx, 'dagu', 'dagu', T.hits(dg, bar=b, vel=1.0 if heavy else 0.85), tp, rng=rng)
        T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x......." if heavy else "X...............", bar=b, vel=0.9),
                     tp, rng=rng)
        T.place_drum(mx, 'tanggu', 'tanggu', T.hits("..x.x.o...x.x.oo", bar=b, vel=0.8), tp, pan=0.25, rng=rng,
                     tune_jit=0.015)
        T.place_clap(mx, 'perc', 'ban', T.hits("....X.......X...", bar=b, vel=0.7), tp, pan=-0.15, rng=rng)
        if not heavy:
            T.place_drum(mx, 'perc', 'bangu', T.hits("x.oox.oox.oox.oo", bar=b, vel=0.6), tp, pan=-0.3, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(47), tp.b(49), 0.25, 0.2, 1.05, curve=1.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(64, 2), tp.b(65), 0.25, 0.4, 0.95, curve=1.3), tp, rng=rng)
    for b in (9, 21, 49):
        mx.add('gong', S.gong(73.4, 7.0, 1.0, kind='big'), tp.at(b), pan=-0.15)
        mx.add('cym', S.cymbal(2.5, 0.9, kind='crash'), tp.at(b), pan=0.25)
    for b in (17, 25, 29, 53):
        mx.add('cym', S.cymbal(2.0, 0.6, kind='crash'), tp.at(b), pan=0.25)
    mx.add('gong', S.gong(62.0, 9.0, 0.8, kind='tamtam'), tp.at(33), pan=0.1)
    mx.add('cym', S.cymbal(3.0, 0.6, kind='crash')[::-1].copy(), tp.at(49) - 3.0)

    # ------------------------------------------------ pipa ostinato (D with the tritone / B for the motif)
    pn = []
    for b in range(1, BARS + 1):
        if 33 <= b <= 44:
            continue
        if b in motif_bars:
            m0 = S.note('B2')
            ivs = [12, 19, 24, 19] * 4
        else:
            m0 = S.note('D3')
            ivs = [0, 7, 12, 7, 0, 7, 12, 7, 0, 6, 12, 6, 0, 7, 12, 7]
        for i in range(16):
            pn.append(S.Note(tp.b(b) + i * 0.25, 0.25, m0 + ivs[i] + (12 if b not in motif_bars else 0),
                             0.62 if i % 4 == 0 else 0.4))
    mx.put('pipa', S.pluck_line(T.humanize(pn, rng, 0.003, 0.08), tp, 'pipa', ring=0.35), pan=0.3)
    for b, m in ((41, 'D4'), (43, 'E4'), (45, 'G#4'), (47, 'A4')):
        mx.add('pipa', S.tremolo('pipa', S.note(m), tp.at(b + 2) - tp.at(b) - 0.1, 0.6, swell=(0.5, 0.9, 0.7)),
               tp.at(b), pan=0.3)

    # ------------------------------------------------ PALACE theme: bells + zhonghu + strings
    pal = []
    for b0, dyn in ((9, 'f'), (13, 'f'), (21, 'ff'), (49, 'ff'), (53, 'ff')):
        pal += T.score(dyn + " " + T.palace(), tonic='D4', bar=b0)
    half1 = T.PALACE_BARS[0] + " | " + T.PALACE_BARS[1]
    half2 = T.PALACE_BARS[2] + " | " + T.PALACE_BARS[3]
    pal += T.score("ff " + half1, tonic='D4', bar=25) + T.score("ff " + half2, tonic='D4', bar=29)
    tolls = T.score("mf 1:4 | 0:4 | 5,:4 | 0:4 | 1:4 | 0:4 | #4,:2 5,:2 | 0:4", tonic='D4', bar=1)
    tolls += T.score("mf 1:4 | 0:4 | 0:4 | 0:4 | #4,:4 | 0:4 | 0:4 | 0:4", tonic='D4', bar=33)
    tolls += T.score("mf 1:4 | 0:4 | 5,:4 | 0:4 | 1:4 | 0:4 | #4,:2 5,:2 | 0:4", tonic='D4', bar=57)
    mx.put('bell', bells(pal + tolls, tp), pan=0.15)
    mx.put('bell', bells(pal, tp, octave=-12, vel=0.8), pan=-0.1)
    zh = []
    for n in sorted(pal, key=lambda q: q.t):
        zh.append(n.copy(m=None if n.m is None else n.m - 12, fl='>' if n.d >= 1.0 else ''))
    for ph in S.line(zh, tp, 'zhonghu', vib_depth=0.05, attack=0.04, slide=0.06):
        mx.add('zhonghu', ph[1], ph[0], pan=-0.25)
    sp = [(b, 1, T.ch("D2 A2 D3")) for b in sorted(palace_bars)]
    T.chords(mx, 'strings', sp, tp, vel=0.6, overlap=0.15,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=0.2, release=0.4, tremolo=0.75))
    T.chords(mx, 'strings', [(41, 4, T.ch("D2 A2 E3")), (45, 4, T.ch("D2 A2 G#3 D4"))], tp, vel=0.6, overlap=0.2,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=3.0, release=0.3, tremolo=0.8))
    T.chords(mx, 'choir', [(49, 4, T.ch("D3 A3 D4")), (53, 4, T.ch("D3 A3 D4"))], tp, vel=0.6, overlap=0.3,
             fn=lambda ms, d, v, a, r: S.choir(ms, d, v, attack=0.8, release=1.0))

    # ------------------------------------------------ 易水 motif: dizi + zhu (B 羽 = D 宫)
    m1 = T.score("ff " + T.motif(ornate=True), tonic='D5', bar=17)
    d1 = T.score("ff " + T.motif_dim(), tonic='D5', bar=27)
    d2 = T.score("ff " + T.motif_dim(), tonic='D5', bar=31)
    m2 = T.score("ff " + T.motif(ornate=True), tonic='D5', bar=49)
    m3 = T.score("ff " + T.motif(ornate=True), tonic='D5', bar=53)
    for ph in S.line(m1 + d1 + d2 + m2 + m3, tp, 'dizi', vib_depth=0.13):
        mx.add('dizi', ph[1], ph[0], pan=0.12)
    ztxt = "3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6:4*"
    zhu = T.score("f " + ztxt, tonic='D4', bar=17) + T.score("ff " + ztxt, tonic='D4', bar=49) + \
        T.score("ff " + ztxt, tonic='D4', bar=53)
    zhu += T.score("f " + T.motif_dim(), tonic='D4', bar=27) + T.score("f " + T.motif_dim(), tonic='D4', bar=31)
    low = T.score("f 6,:4 | 6,:4 | 6,:4 | 6,:4", tonic='D3', bar=17)
    mx.put('zhu', S.pluck_line(T.humanize(zhu + low, rng, 0.004, 0.05), tp, 'zhu', ring=0.8, trem_rate=12.0),
           pan=-0.28)
    # 33-40: the erhu alone, the motif with the falling ending, half speed feel over the pulse
    er = T.score("mf " + T.motif(sad=True, ornate=True) + " | 0:4 | mp 3:1 6:1.5v 5:1/2 3:1~ | 2:4v | 0:4",
                 tonic='D4', bar=33)
    for ph in S.line(er, tp, 'erhu', vib_depth=0.3, slide=0.24):
        mx.add('erhu', ph[1], ph[0], pan=0.0)

    out, kept = mx.render({'palace': T.IR('hall')}, keep=('dizi',))
    return dict(audio=out, loop=True, lufs=-17.0, quality=0.3, ceiling=-1.6, title="殿上", levels=mx.levels,
                glue=dict(thresh_db=-18.0, ratio=2.0, makeup_db=0.0),
                checks=[("dizi MOTIF b17-20 (B羽)", kept['dizi'], m1, tp),
                        ("dizi MOTIF b49-52 over PALACE", kept['dizi'], m2, tp)])
