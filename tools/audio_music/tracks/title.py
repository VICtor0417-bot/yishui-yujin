"""title - 主题·易水寒   (loop, 30 bars of 4/4 at 63 bpm, A 羽 / modulates to D 羽)

form
  1-4    guqin prelude: open strings + 泛音 harmonics quoting the head of the motif
  5-8    xiao states the MAIN MOTIF (heroic ending), guqin answers
  9-12   xiao answer phrase climbing to D6, half cadence on 角 (E)
  13-16  guqin solo variation with 吟猱 slides, distant taiko enters
  17-20  motif again - xiao + zhu tremolo heterophony, low strings
  21-24  climax: dizi takes the motif a 4th higher (D 羽), zheng tremolo, dagu, gong
  25-28  sorrowful return (motif with the falling ending), drums drop out
  29-30  harmonics coda that leads back into bar 1
"""
import synth as S
import theme as T
from synth import ns

BPM = 63
BARS = 30


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()
    qin_body = S.body_ir(S.GUQIN_BODY)
    zhu_body = S.body_ir(S.ZHU_BODY)
    zheng_body = S.body_ir(S.ZHENG_BODY)

    mx.stem('xiao', level=-19.0, eq=S.EQ_XIAO, sends={'hall': 0.42, 'long': 0.22})
    mx.stem('dizi', level=-19.5, eq=S.EQ_DIZI, sends={'hall': 0.40, 'long': 0.2})
    mx.stem('qin', level=-22.0, eq=S.EQ_GUQIN, body=qin_body, sends={'hall': 0.3})
    mx.stem('qin2', level=-25.5, eq=S.EQ_GUQIN, body=qin_body, sends={'hall': 0.3})
    mx.stem('harm', level=-25.0, eq=[('hp', 300, 0.7), ('lp', 9000, 0.6)], sends={'long': 0.55, 'hall': 0.2})
    mx.stem('zhu', level=-24.0, eq=S.EQ_ZHU, body=zhu_body, sends={'hall': 0.38})
    mx.stem('zheng', level=-28.0, eq=S.EQ_ZHENG, body=zheng_body, sends={'hall': 0.4, 'long': 0.2})
    mx.stem('pad', level=-29.0, eq=[('hp', 70, 0.7), ('lp', 2600, 0.6)], sends={'long': 0.35})
    mx.stem('air', level=-31.0, eq=[('hp', 200, 0.7), ('lp', 5000, 0.6)], sends={'long': 0.4})
    mx.stem('strings', level=-28.0, eq=S.EQ_LOWSTR, sends={'hall': 0.35})
    mx.stem('taiko', level=-24.0, eq=[('hp', 30, 0.7), ('lp', 3000, 0.6)], sends={'valley': 0.35})
    mx.stem('dagu', level=-25.0, eq=[('hp', 40, 0.7), ('lp', 6000, 0.6)], sends={'valley': 0.3})
    mx.stem('perc', level=-30.0, eq=[('hp', 200, 0.7)], sends={'hall': 0.3})
    mx.stem('gong', level=-27.0, eq=[('hp', 50, 0.7)], sends={'long': 0.3})

    # ---------------------------------------------------------- 1-4 prelude
    harm = T.score("p 3:1 6:1.5@ 5:1/2@ 0:1 | 2:1.5@ 3:1/2@ 1:1@ 0:1 | 6,:1@ 1:1/2@ 2:1/2@ 3:1@ 5:1@ | 6:3@ 0:1",
                   tonic='C5', bar=1)
    for n in harm:
        if n.m is not None and '@' not in n.fl:
            n.fl += '@'
    qin = T.score("p 6,:2s 3:1s 0:1 | mp 2:1.5 1:1/2~ 6,:2s | 5,:2 6,:1 0:1 | 6,:3s 0:1", tonic='C3', bar=1)

    # ---------------------------------------------------------- 5-8 motif (heroic)
    xiao_a = T.score("mf " + T.motif(ornate=True), tonic='C5', bar=5)
    qin += T.score("mp 6,:2s 3:1 0:1 | 4,:2 1:1/2 2:1/2~ 3:1 | 5,:2 2:1 0:1 | 6,:2s 0:1 3:1/2 2:1/2",
                   tonic='C3', bar=5)
    qin2 = T.score("p 3:1 0:3 | 1:1 0:3 | 2:1 0:3 | 3:1 0:3", tonic='C3', bar=5)

    # ---------------------------------------------------------- 9-12 answer phrase
    xiao_b = T.score("mf 5:1 6:1/2 1':1/2 2':2v | 6:1/2 5:1/2 3:1 5:2~ | [5]3:1 2:1/2 1:1/2 2:1 1:1 | 3,:3 0:1",
                     tonic='C5', bar=9)
    qin += T.score("mp 5,:2 2:1 0:1 | 1:2s 0:1 5:1 | 2:2 0:1 6:1/2 5:1/2 | 3,:3s 0:1", tonic='C3', bar=9)
    qin2 += T.score("p 2:1 0:3 | 5:1 0:3 | 6:1 0:3 | 7,:1 0:3", tonic='C3', bar=9)

    # ---------------------------------------------------------- 13-16 guqin solo
    qin += T.score("mf 6,:1 3:1.5v 2:1/2~ 1:1 | 2:1.5 3:1/2 1:1~ 6,:1 | 5,:1/2 6,:1/2 1:1 2:1 3:1/2 5:1/2 | 6:2v 5:2~",
                   tonic='C4', bar=13)
    qin2 += T.score("p 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:2 | 6,:2s 3:2", tonic='C3', bar=13)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("X............... o............... X............... o.......x.x.o.oo",
                                               bar=13, vel=0.55), tp, rng=rng)

    # ---------------------------------------------------------- 17-20 motif + zhu
    xiao_c = T.score("mf " + T.motif(ornate=True), tonic='C5', bar=17)
    zhu = T.score("mp 3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6:4*",
                  tonic='C4', bar=17)
    qin += T.score("mp 6,:2s 3:2 | 4,:2 1:2 | 5,:2 2:2 | 6,:4s", tonic='C3', bar=17)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......o....... X.......o....... X.......o....... X.......o.o.x.xx",
                                               bar=17, vel=0.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'tanggu', T.hits("........x....... ........x.....o. ........x....... ........x.o.o.xo",
                                               bar=17, vel=0.45), tp, rng=rng)

    # ---------------------------------------------------------- 21-24 climax a 4th higher (F 宫 / D 羽)
    dizi = T.score("f " + T.motif(ornate=True), tonic='F5', bar=21)
    zhu += T.score("mf 3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6:4*",
                   tonic='F4', bar=21)
    qin += T.score("mf 6,:2s 3:2 | 4,:2 1:2 | 5,:2 2:2 | 6,:2 0:2", tonic='F2', bar=21)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x....... X.......x....... X.......x....... X...x...x.x.xxxx",
                                               bar=21, vel=0.8), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.hits("....x.......x.x. ....x.......x.x. ....x.......x.x. ....x...........",
                                             bar=21, vel=0.6), tp, rng=rng)
    T.place_clap(mx, 'perc', 'ban', T.hits("X............... ........X....... X............... ................",
                                            bar=21, vel=0.6), tp, rng=rng)
    mx.add('gong', S.gong(98.0, 7.0, 0.9, kind='big'), tp.at(21), pan=-0.2)
    mx.add('gong', S.gong(98.0, 5.0, 0.5, kind='big'), tp.at(25), pan=-0.2)
    for m, pn in ((S.note('A4'), -0.35), (S.note('D5'), 0.35)):
        mx.add('zheng', S.tremolo('zheng', m, tp.at(25) - tp.at(21) - 0.3, 0.5, swell=(0.3, 0.9, 0.55)),
               tp.at(21), pan=pn)

    # ---------------------------------------------------------- 25-28 sorrowful return
    xiao_d = T.score("mp " + T.motif(sad=True, ornate=True), tonic='C5', bar=25)
    T.ramp(xiao_d, tp.b(27), tp.b(29), 1.0, 0.7)
    qin += T.score("mp 6,:2s 0:1 3:1 | 4,:2 1:1/2 2:1/2~ 3:1 | 5,:2 1:1 2:1 | 6,:3s 0:1", tonic='C3', bar=25)
    qin2 += T.score("p 3:1 0:3 | 1:1 0:3 | 2:1 0:3 | 3:1 0:3", tonic='C3', bar=25)

    # ---------------------------------------------------------- 29-30 harmonics coda -> leads into bar 1
    harm += T.score("pp 3:1@ 6:1.5@ 5:1/2@ 3:1@ | 2:2@ p 3:1@ 6,:1@", tonic='C5', bar=29)
    qin += T.score("mp 6,:3s 0:1 | 3:1/2 2:1/2 1:1 mp 6,:1~ 5,:1/2 3,:1/2", tonic='C3', bar=29)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("................ ........o...g.o.", bar=29, vel=0.5), tp, rng=rng)
    mx.add('strings', S.string_pad(T.ch("A2 E3"), tp.at(31) - tp.at(30) + 1.5, 0.5, attack=2.6, release=1.4),
           tp.at(30))

    # ---------------------------------------------------------- render melodic stems
    xiao = xiao_a + xiao_b + xiao_c + xiao_d
    for ph in S.line(T.humanize(xiao, rng, 0.006, 0.04), tp, 'xiao'):
        mx.add('xiao', ph[1], ph[0], pan=0.12)
    for ph in S.line(dizi, tp, 'dizi'):
        mx.add('dizi', ph[1], ph[0], pan=0.1)
    mx.put('qin', S.pluck_line(T.humanize(qin, rng, 0.008, 0.06), tp, 'guqin'), pan=-0.18)
    mx.put('qin2', S.pluck_line(qin2, tp, 'guqin'), pan=-0.3)
    mx.put('harm', S.pluck_line(harm, tp, 'guqin'), pan=0.3)
    mx.put('zhu', S.pluck_line(zhu, tp, 'zhu', trem_rate=10.5), pan=-0.3)

    # ---------------------------------------------------------- pads / strings
    Am, F, G, C, D, E = (T.ch("A2 E3 A3 C4 E4"), T.ch("F2 C3 A3 C4 F4"), T.ch("G2 D3 G3 B3 D4"),
                         T.ch("C3 G3 C4 E4 G4"), T.ch("D3 A3 D4 F4 A4"), T.ch("E2 B2 E3 A3 B3"))
    Dm, Bb, Cq, Ds = (T.ch("D3 A3 D4 F4"), T.ch("G2 D3 G3 C4"), T.ch("C3 G3 C4 E4"), T.ch("D3 A3 D4 E4"))
    prog = [(5, 1, Am), (6, 1, F), (7, 1, G), (8, 1, Am),
            (9, 1, G), (10, 1, C), (11, 1, D), (12, 1, E),
            (13, 2, Am), (15, 1, G), (16, 1, Am),
            (17, 1, Am), (18, 1, F), (19, 1, G), (20, 1, Am),
            (21, 1, Dm), (22, 1, Bb), (23, 1, Cq), (24, 1, Ds),
            (25, 1, Am), (26, 1, F), (27, 1, G), (28, 1, Am),
            (29, 6, T.ch("A2 E3 A3"))]          # spans the loop point (29-30 -> 1-4)
    T.chords(mx, 'pad', prog, tp, kind='warm', vel=0.5, attack=1.6, release=1.8)
    T.chords(mx, 'air', [(13, 4, T.ch("E5 A5")), (25, 10, T.ch("A4 E5"))],
             tp, kind='air', vel=0.4, attack=2.5, release=3.0)
    sprog = [(9, 4, T.ch("A2 E3")), (17, 4, T.ch("A2 E3 A3")), (21, 4, T.ch("D2 A2 D3"))]
    T.chords(mx, 'strings', sprog, tp, fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.0, release=2.0),
             vel=0.5)

    out, kept = mx.render({'hall': T.IR('hall'), 'long': T.IR('long'), 'valley': T.IR('valley')},
                          keep=('xiao', 'dizi'))
    return dict(audio=out, loop=True, lufs=-17.5, title="主题·易水寒", levels=mx.levels,
                checks=[("xiao motif b5-8", kept['xiao'], xiao_a, tp),
                        ("dizi motif b21-24 (D羽)", kept['dizi'], dizi, tp)])
