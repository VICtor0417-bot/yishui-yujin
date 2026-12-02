"""ending - 易水余烬  (one-shot ~2.6 min, A 羽 (C 宫); 60 -> 66 -> 54 bpm)

credits.  The whole family of themes, once, in order:
  1-4    the struck zhu alone states the 易水 MOTIF (高渐离's instrument), drone
  5-8    xiao takes the motif (heroic ending), guqin underneath
  9-12   the answer phrase from the title theme, half cadence on 角
  13-18  the farewell song - the 'voice' (erhu) with the 变徵 F#: 风萧萧兮易水寒
  19-22  climax a fourth higher (D 羽): dizi + zhu tremolo, drums, gong
  23-26  everyone back in A 羽, the motif with its rising ending, choir
  27-30  embers: drums gone, the xiao starts the motif once more and stops on
         the 徵 - the last rise to 羽 never comes
  31-34  ... a long breath; one low zhu strike on 羽, drooping toward the 变徵.
         Resolved in the bass, unresolved in the voice.
"""
import numpy as np

import synth as S
import theme as T

PRE = 0.4


def build():
    tp = S.Tempo(60, ramps=[(0, 58), (16, 60), (48, 62), (72, 66), (100, 64), (104, 56), (136, 50)], offset=PRE)
    end_t = tp.at(34) + 6.0
    mx = S.Mix(end_t, loop=False, tail=10.0)
    rng = S.R()
    zhu_body = S.body_ir(S.ZHU_BODY)
    qin_body = S.body_ir(S.GUQIN_BODY)

    mx.stem('xiao', level=-19.0, eq=S.EQ_XIAO, sends={'hall': 0.42, 'long': 0.25})
    mx.stem('dizi', level=-19.0, eq=S.EQ_DIZI, sends={'hall': 0.38, 'long': 0.18})
    mx.stem('voice', level=-19.0, eq=S.EQ_ERHU, sends={'hall': 0.35, 'long': 0.2})
    mx.stem('zhu', level=-20.5, eq=S.EQ_ZHU, body=zhu_body, sends={'hall': 0.35, 'long': 0.25})
    mx.stem('zhutr', level=-23.0, eq=S.EQ_ZHU, body=zhu_body, sends={'hall': 0.35})
    mx.stem('qin', level=-23.0, eq=S.EQ_GUQIN, body=qin_body, sends={'hall': 0.3})
    mx.stem('harm', level=-26.0, eq=[('hp', 300, 0.7), ('lp', 9000, 0.6)], sends={'long': 0.55})
    mx.stem('zheng', level=-27.0, eq=S.EQ_ZHENG, body=S.body_ir(S.ZHENG_BODY), sends={'hall': 0.4})
    mx.stem('pad', level=-29.0, eq=[('hp', 70, 0.7), ('lp', 2600, 0.6)], sends={'long': 0.35})
    mx.stem('strings', level=-25.5, eq=S.EQ_LOWSTR, sends={'hall': 0.35})
    mx.stem('choir', level=-27.5, eq=S.EQ_CHOIR, sends={'long': 0.45})
    mx.stem('drone', level=-30.0, eq=[('hp', 45, 0.7), ('lp', 1400, 0.6)], sends={'long': 0.3})
    mx.stem('taiko', level=-23.0, eq=[('hp', 30, 0.7), ('lp', 3000, 0.6)], sends={'valley': 0.35})
    mx.stem('dagu', level=-22.5, eq=[('hp', 40, 0.7), ('lp', 6000, 0.6)], sends={'valley': 0.3})
    mx.stem('gong', level=-25.5, eq=[('hp', 50, 0.7)], sends={'long': 0.3})
    mx.stem('cym', level=-31.0, eq=[('hp', 900, 0.7)], sends={'hall': 0.3})
    mx.stem('wind', level=-35.0, eq=[('hp', 120, 0.7), ('lp', 7000, 0.6)])

    # ------------------------------------------------ 1-4 zhu alone
    zhu = T.score("mp " + T.motif(sad=True), tonic='C4', bar=1)
    zhu[1].x['bend'] = [(0.3, 0.0), (0.9, -0.4), (1.4, 0.0)]
    zhu[-1].x['bend'] = [(1.2, 0.0), (3.0, -0.6)]

    # ------------------------------------------------ 5-12 xiao: motif + answer
    xiao_a = T.score("mf " + T.motif(ornate=True), tonic='C5', bar=5)
    xiao_b = T.score("mf 5:1 6:1/2 1':1/2 2':2v | 6:1/2 5:1/2 3:1 5:2~ | [5]3:1 2:1/2 1:1/2 2:1 1:1 | 3,:3 0:1",
                     tonic='C5', bar=9)
    qin = T.score("mp 6,:2s 3:1 0:1 | 4,:2 1:1/2 2:1/2~ 3:1 | 5,:2 2:1 0:1 | 6,:2s 0:1 3:1/2 2:1/2 | "
                  "5,:2 2:1 0:1 | 1:2s 0:1 5:1 | 2:2 0:1 6:1/2 5:1/2 | 3,:3s 0:1", tonic='C3', bar=5)

    # ------------------------------------------------ 13-18 the song (变徵)
    voice = T.score("mp 3:1.5v 5:1 #4:1/2~ 3:1~ | 1:1 2:1 [3]6,:2v | "
                    "mf 6,:1 3:1 5:1 #4:1/2~ 5:1/2 | f 6:1.5v 5:1/2~ 3:1 2:1~ | "
                    "mf 1:1 2:1~ 1:1/2 6,:1/2~ 5,:1 | 6,:3v 0:1", tonic='C4', bar=13)
    zhu += T.score("mp 6,:2 0:1 3:1 | 0:1 #4:1 0:2 | 6,:2 0:2 | 0:1 #4:1 0:2 | 0:2 1:1 0:1 | 6,:1 3:1 6:1 1':1",
                   tonic='C4', bar=13)
    qin += T.score("p 6,:2s 0:2 | 4,:2 0:2 | 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:2 | 6,:4s", tonic='C3', bar=13)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("X............... ................ X............... o............... "
                                               "X............... o.......o...o.oo", bar=13, vel=0.6), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(18, 2), tp.b(19), 0.25, 0.15, 0.9, curve=1.6), tp, rng=rng)
    mx.add('cym', S.cymbal(2.5, 0.5, kind='crash')[::-1].copy(), tp.at(19) - 2.5)

    # ------------------------------------------------ 19-22 climax a fourth higher, 23-26 home
    dizi_hi = T.score("ff " + T.motif(ornate=True), tonic='F5', bar=19)
    dizi_home = T.score("ff " + T.motif(ornate=True), tonic='C5', bar=23)
    dizi_home[-1].d = 5.0
    ztxt = "3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6:4*"
    zhutr = T.score("mf " + ztxt, tonic='F4', bar=19) + T.score("f " + ztxt, tonic='C4', bar=23)
    xiao_c = T.score("f " + T.motif(), tonic='C5', bar=23)            # xiao doubles the dizi, plain
    zhu += T.score("f 6,:2 3:2 | 4,:2 1:2 | 5,:2 2:2 | 6,:4", tonic='F3', bar=19)
    zhu += T.score("f 6,:2 3:2 | 4,:2 1:2 | 5,:2 2:2 | ff 6,:4", tonic='C3', bar=23)
    T.place_drum(mx, 'taiko', 'taiko', T.hits("X.......x....... X.......x....... X.......x....... X...x...x.x.xxxx "
                                               "X.......x....... X.......x....... X.......x....... X...............",
                                               bar=19, vel=0.85), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.hits("....x.......x.x. ....x.......x.x. ....x.......x.x. ....x........... "
                                             "X...x.......x.x. ....x.......x.x. ....x.......x.x. X...............",
                                             bar=19, vel=0.7), tp, rng=rng)
    for b, f, v in ((19, 98.0, 0.9), (23, 73.4, 1.0), (26, 82.0, 0.8)):
        mx.add('gong', S.gong(f, 8.0, v, kind='big'), tp.at(b), pan=-0.2)
    for b in (19, 23):
        mx.add('cym', S.cymbal(2.5, 0.8, kind='crash'), tp.at(b), pan=0.25)
    for m, pn in ((S.note('A4'), -0.35), (S.note('D5'), 0.35)):
        mx.add('zheng', S.tremolo('zheng', m, tp.at(23) - tp.at(19) - 0.3, 0.5, swell=(0.3, 0.9, 0.55)),
               tp.at(19), pan=pn)
    for m, pn in ((S.note('A4'), -0.35), (S.note('E5'), 0.35)):
        mx.add('zheng', S.tremolo('zheng', m, tp.at(27) - tp.at(23) - 0.3, 0.5, swell=(0.5, 0.9, 0.3)),
               tp.at(23), pan=pn)

    # ------------------------------------------------ 27-34 embers
    xiao_d = T.score("mp 0:4 | [2]3:1 6:1.5v 5:1/2 3:1~ | p 2:1.5v 3:1/2 1:1 2:1 | pp 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | -",
                     tonic='C5', bar=27, check=False)
    xiao_d[-1].d = 3.5                                          # ... held on the 徵; no 羽
    harm = T.score("pp 3:1@ 6:1.5@ 5:1/2@ 0:1 | 0:4 | 0:4 | 0:4 | 0:2 3:1@ 6:1@", tonic='C5', bar=27, check=False)
    qin += T.score("p 6,:4s | 6,:2s 0:2 | 4,:2 0:2 | 5,:4 | 0:4", tonic='C3', bar=27)
    last = T.score("mp 0:2 6,:2", tonic='C3', bar=32)
    last[-1].x['bend'] = [(0.5, 0.0), (2.6, -1.0), (5.0, -0.8)]
    last[-1].d = 6.0
    zhu += last

    # ------------------------------------------------ render the lines
    for ph in S.line(T.humanize(xiao_a + xiao_b + xiao_c + xiao_d, rng, 0.006, 0.04), tp, 'xiao'):
        mx.add('xiao', ph[1], ph[0], pan=0.12)
    for ph in S.line(dizi_hi + dizi_home, tp, 'dizi'):
        mx.add('dizi', ph[1], ph[0], pan=0.1)
    for ph in S.line(voice, tp, 'erhu', vib_depth=0.3, slide=0.26):
        mx.add('voice', ph[1], ph[0], pan=-0.05)
    mx.put('zhu', S.pluck_line(T.humanize(zhu, rng, 0.008, 0.05), tp, 'zhu', ring=2.2), pan=-0.2)
    mx.put('zhutr', S.pluck_line(zhutr, tp, 'zhu', trem_rate=10.5), pan=-0.3)
    mx.put('qin', S.pluck_line(T.humanize(qin, rng, 0.008, 0.06), tp, 'guqin'), pan=-0.3)
    mx.put('harm', S.pluck_line(harm, tp, 'guqin'), pan=0.3)

    # ------------------------------------------------ harmony
    Am, F, G, C, D, E = (T.ch("A2 E3 A3 C4 E4"), T.ch("F2 C3 A3 C4 F4"), T.ch("G2 D3 G3 B3 D4"),
                         T.ch("C3 G3 C4 E4 G4"), T.ch("D3 A3 D4 F4 A4"), T.ch("E2 B2 E3 A3 B3"))
    Dm, Bb, Cq, Ds = (T.ch("D3 A3 D4 F4"), T.ch("G2 D3 G3 C4"), T.ch("C3 G3 C4 E4"), T.ch("D3 A3 D4 E4"))
    prog = [(5, 1, Am), (6, 1, F), (7, 1, G), (8, 1, Am), (9, 1, G), (10, 1, C), (11, 1, D), (12, 1, E),
            (13, 2, Am), (15, 1, Am), (16, 1, F), (17, 1, G), (18, 1, Am),
            (19, 1, Dm), (20, 1, Bb), (21, 1, Cq), (22, 1, Ds),
            (23, 1, Am), (24, 1, F), (25, 1, G), (26, 2, Am),
            (28, 1, Am), (29, 1, F), (30, 2, G)]
    T.chords(mx, 'pad', prog, tp, kind='warm', vel=0.5, attack=1.6, release=1.8)
    sprog = [(9, 4, T.ch("A2 E3")), (13, 6, T.ch("A2 E3 A3")), (19, 4, T.ch("D2 A2 D3")), (23, 4, T.ch("A2 E3 A3 E4"))]
    T.chords(mx, 'strings', sprog, tp, vel=0.5,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.0, release=2.2))
    T.chords(mx, 'choir', [(19, 2, T.ch("D4 A4")), (21, 2, T.ch("C4 G4")), (23, 2, T.ch("A3 E4")),
                           (25, 2, T.ch("G3 D4 E4"))], tp, vel=0.55, overlap=0.4,
             fn=lambda ms, d, v, a, r: S.choir(ms, d, v, attack=1.2, release=1.6))
    mx.add('drone', S.pad(T.ch("A2 E3"), tp.at(6) - PRE + 2.0, 0.5, kind='drone', attack=3.0, release=4.0), PRE)
    d_end = end_t - tp.at(27)
    mx.add('drone', S.pad(T.ch("A2 E3"), d_end, 0.5, kind='drone', attack=4.0, release=7.0), tp.at(27))
    w = S.wind_texture(d_end, 1.0, center=650, gust=0.07, whistle=0.3)
    tw = np.arange(w.shape[1]) / S.SR
    mx.add('wind', w * (S.smoothstep(tw / 6.0) * (1.0 - S.smoothstep((tw - (d_end - 7.0)) / 7.0))), tp.at(27))

    out, kept = mx.render({'hall': T.IR('hall'), 'long': T.IR('long'), 'valley': T.IR('valley')},
                          keep=('xiao', 'dizi', 'voice'))
    return dict(audio=out, loop=False, lufs=-17.5, title="易水余烬", levels=mx.levels,
                checks=[("xiao MOTIF b5-8", kept['xiao'], xiao_a, tp),
                        ("voice 易水寒 (变徵) b13-14", kept['voice'], [n for n in voice if n.t < tp.b(15)], tp),
                        ("dizi MOTIF b19-22 (D羽)", kept['dizi'], dizi_hi, tp),
                        ("dizi MOTIF b23-26 home", kept['dizi'], dizi_home, tp)])
