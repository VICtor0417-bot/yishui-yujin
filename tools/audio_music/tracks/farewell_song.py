"""farewell_song - 击筑悲歌  (one-shot ~88 s)

高渐离击筑，荆轲和而歌：「风萧萧兮易水寒，壮士一去兮不复还。」
Part 1 (bars 1-9, 50 bpm, ~44 s) 变徵之声: the struck zhu with drooping bends,
   the "voice" (erhu, low and close) sings the two lines; the 变徵 F# (C 宫)
   pulls against the 徵 G - plaintive, everyone weeps.
Part 2 (bars 10-21, 66 -> 75 bpm) 羽声慷慨: drums enter, zheng ostinato, the
   same song an octave higher on dizi (pure pentatonic, defiant leap to the
   upper 羽), then the 易水 MAIN MOTIF in full heroic dress, an ascending run
   and a held A chord with gong.
"""
import numpy as np

import synth as S
import theme as T

PRE = 0.3


def build():
    tp = S.Tempo(50, ramps=[(0, 50), (32, 50), (36, 60), (36.01, 66), (60, 70), (76, 75), (80, 72), (88, 60)],
                 offset=PRE)
    end_t = tp.at(22) + 7.0
    mx = S.Mix(end_t, loop=False, tail=10.0)
    rng = S.R()
    zhu_body = S.body_ir(S.ZHU_BODY)
    zheng_body = S.body_ir(S.ZHENG_BODY)
    qin_body = S.body_ir(S.GUQIN_BODY)

    mx.stem('voice', level=-19.0, eq=S.EQ_ERHU, sends={'hall': 0.35, 'long': 0.2})
    mx.stem('dizi', level=-18.5, eq=S.EQ_DIZI, sends={'hall': 0.35, 'long': 0.15})
    mx.stem('zhu', level=-20.5, eq=S.EQ_ZHU, body=zhu_body, sends={'hall': 0.35, 'long': 0.2})
    mx.stem('zhutr', level=-23.0, eq=S.EQ_ZHU, body=zhu_body, sends={'hall': 0.32})
    mx.stem('zheng', level=-25.0, eq=S.EQ_ZHENG, body=zheng_body, sends={'hall': 0.25})
    mx.stem('qin', level=-26.0, eq=S.EQ_GUQIN, body=qin_body, sends={'hall': 0.3})
    mx.stem('strings', level=-25.0, eq=S.EQ_LOWSTR, sends={'hall': 0.35, 'long': 0.2})
    mx.stem('choir', level=-28.0, eq=S.EQ_CHOIR, sends={'long': 0.45})
    mx.stem('drone', level=-30.0, eq=[('hp', 45, 0.7), ('lp', 1400, 0.6)], sends={'long': 0.3})
    mx.stem('dagu', level=-21.0, eq=[('hp', 35, 0.7), ('lp', 6000, 0.6)], sends={'valley': 0.3})
    mx.stem('tanggu', level=-26.0, eq=[('hp', 70, 0.7)], sends={'hall': 0.25})
    mx.stem('perc', level=-29.0, eq=[('hp', 300, 0.7)], sends={'hall': 0.25})
    mx.stem('gong', level=-24.0, eq=[('hp', 45, 0.7)], sends={'long': 0.3})
    mx.stem('cym', level=-31.0, eq=[('hp', 900, 0.7)], sends={'hall': 0.3})

    # ===================================================== PART 1  变徵之声 (C 宫, 羽 A, 变徵 F#)
    # zhu: 高渐离's strikes - intro, answers in the gaps, interlude (bar 4), bridge (bar 9)
    zhu = T.score("mp 6,:2 0:1 3:1 | 0:1 #4:1 0:2 | 0:2 1:1 0:1 | 5:1 3:1/2 2:1/2 3:1 6,:1 | "
                  "0:1 2:1 0:2 | 0:1 #4:1 0:2 | 0:2 1:1 0:1 | 6,:3 0:1 | "
                  "mf 6,:1 3:1 6:1/2 3:1/2 6:1/2 1':1/2", tonic='C4', bar=1)
    zhu[1].x['bend'] = [(0.25, 0.0), (0.9, 1.0), (1.6, 0.6)]          # 3 -> pressed up toward #4
    zhu[2].x['bend'] = [(0.3, 0.0), (1.0, 0.5)]                        # #4 pulled up toward 5
    zhu[4].x['bend'] = [(0.4, 0.0), (1.2, -0.6)]                       # 5 droops
    zhu[9].x['bend'] = [(0.3, 0.0), (1.0, 0.5)]
    # voice (erhu, the singer): 风萧萧兮 易水寒 / 壮士一去兮 不复还
    voice = T.score("0:4 | "
                    "mp 3:1.5v 5:1 #4:1/2~ 3:1~ | 1:1 2:1 [3]6,:2v | 0:4 | "
                    "mf 6,:1 3:1 5:1 #4:1/2~ 5:1/2 | f 6:1.5v 5:1/2~ 3:1 2:1~ | "
                    "mf 1:1 2:1~ 1:1/2 6,:1/2~ 5,:1 | mp 6,:3v 0:1", tonic='C4', bar=1)
    T.ramp(voice, tp.b(8), tp.b(9), 1.0, 0.75)
    for ph in S.line(voice, tp, 'erhu', vib_depth=0.3, slide=0.26):
        mx.add('voice', ph[1], ph[0], pan=0.08)
    # guqin bass + drone (the river)
    qin = T.score("p 6,:4s | 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:2 | 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:2 | 6,:4s | 6,:4s",
                  tonic='C3', bar=1)
    mx.put('qin', S.pluck_line(qin, tp, 'guqin'), pan=-0.35)
    mx.add('drone', S.pad(T.ch("A2 E3"), tp.at(10.5) - PRE, 0.5, kind='drone', attack=3.0, release=3.0), PRE)
    T.chords(mx, 'strings', [(2, 2, T.ch("A2 E3 A3")), (4, 1, T.ch("G2 D3 G3")), (5, 2, T.ch("A2 E3 C4")),
                             (7, 1, T.ch("F2 C3 A3")), (8, 2, T.ch("A2 E3 A3"))], tp,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.2, release=2.0, vib=0.08), vel=0.4)
    # bar 9 bridge: tremolo swell + drum roll into part 2
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(9, 0), tp.b(10, 0), 0.25, 0.15, 0.95, curve=1.6), tp, rng=rng)
    mx.add('cym', S.cymbal(2.5, 0.5, kind='crash')[::-1].copy(), tp.at(10) - 2.5)   # reversed swell

    # ===================================================== PART 2  羽声慷慨 (pure pentatonic)
    # dizi: the song an octave higher (bars 11-14), then the MAIN MOTIF (15-18), ascent + held 羽 (19-21)
    dizi = T.score("f 3:1.5v 5:1/2 3:1 2:1 | 1:1 2:1 [3]6,:2v | "
                   "6,:1 3:1 5:1 6:1 | ff 6:1.5v 5:1/2 3:1 2:1 | "
                   "f 1:1 2:1 [5]6:2v", tonic='C5', bar=11)
    motif_notes = T.score("ff " + T.motif(ornate=True), tonic='C5', bar=15)
    dizi = dizi[:-1] + []   # replace bar 14's held note to lead into the motif via its own bar layout
    dizi = T.score("f 3:1.5v 5:1/2 3:1 2:1 | 1:1 2:1 [3]6,:2v | "
                   "6,:1 3:1 5:1 6:1 | ff 6:1.5v 5:1/2 3:1 2:1", tonic='C5', bar=11)
    dizi += T.score("f 1:1 2:1 [5]6:2v", tonic='C5', bar=14)
    dizi += motif_notes
    dizi += T.score("fff 3:1/2 5:1/2 6:1/2 1':1/2 2':1/2 3':1/2 5':1/2 3':1/2 | 6':4v | -", tonic='C5', bar=19,
                    check=False)
    dizi[-1].d = 6.0
    for ph in S.line(dizi, tp, 'dizi'):
        mx.add('dizi', ph[1], ph[0], pan=0.1)

    # zhu tremolo heterophony an octave below (bars 11-20)
    zhutr = T.score("mf 3:2* 3:1 2:1 | 1:1 2:1 6,:2* | 6,:1 3:1 5:1 6:1 | 6:2* 3:1 2:1 | 1:1 2:1 6:2* | "
                    "3:1 6:1.5* 5:1/2 3:1 | 2:1.5* 3:1/2 1:1 2:1 | 6,:1.5 1:1/2 2:1 3:1/2 5:1/2 | 6:4* | "
                    "3:2 6:2 | 6:4*", tonic='C4', bar=11)
    mx.put('zhutr', S.pluck_line(zhutr, tp, 'zhu', trem_rate=11.0), pan=-0.28)
    # the struck zhu marks the downbeats
    zhu2 = T.score("f 6,:4 | 6,:4 | 6,:2 3:2 | 4,:2 1:2 | 5,:2 2:2 | 6,:4 | 4,:2 1:2 | 5,:2 2:2 | 6,:4 | "
                   "5,:2 6,:2 | ff 6,:4 | 0:4", tonic='C3', bar=10)
    zhu += zhu2
    mx.put('zhu', S.pluck_line(T.humanize(zhu, rng, 0.008, 0.05), tp, 'zhu', ring=1.8), pan=-0.18)

    # zheng ostinato (sixteenths: root fifth octave fifth) bars 10-20
    roots = {10: 'A2', 11: 'A2', 12: 'A2', 13: 'A2', 14: 'G2', 15: 'A2', 16: 'F2', 17: 'G2', 18: 'A2', 19: 'C3',
             20: 'A2'}
    zn = []
    for b, r in roots.items():
        m0 = S.note(r)
        pat = [m0 + 12, m0 + 19, m0 + 24, m0 + 19]
        for i in range(16):
            v = 0.62 if i % 4 == 0 else 0.42
            if b == 10:
                v *= 0.4 + 0.6 * i / 15
            zn.append(S.Note(tp.b(b) + i * 0.25, 0.25, pat[i % 4], v))
    zn = T.humanize(zn, rng, 0.004, 0.08)
    mx.put('zheng', S.pluck_line(zn, tp, 'zheng', ring=0.5), pan=0.3)

    # drums
    T.place_drum(mx, 'dagu', 'dagu', T.hits("X.......x....... X.......x....... X.......x....... X.......x.....x. "
                                             "X.......x....... X.......x....... X.......x....... X.......x...x.x. "
                                             "X...x...X...x... X...x...X.x.x.x.", bar=10, vel=0.9), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.hits("X...............", bar=20, vel=1.1), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.roll(tp.b(20, 2), tp.b(21, 0), 0.125, 0.3, 0.9, curve=1.5), tp, rng=rng)
    T.place_drum(mx, 'dagu', 'dagu', T.hits("X...............", bar=21, vel=1.15), tp, rng=rng)
    T.place_drum(mx, 'tanggu', 'tanggu', T.hits("....o..o....o.o. ....o..o....o.o. ....o..o....o.o. ....o..o..o.o.o. "
                                                 "..x.o..x..x.o.x. ..x.o..x..x.o.x. ..x.o..x..x.o.x. ..x.o..x.xx.oxx. "
                                                 "x.x.x.x.x.x.x.x.", bar=11, vel=0.8), tp, rng=rng, tune_jit=0.02)
    T.place_clap(mx, 'perc', 'ban', T.hits("X.......X....... X.......X....... X.......X....... X.......X....... "
                                            "X...X...X...X... X...X...X...X... X...X...X...X... X...X...X...X...",
                                            bar=11, vel=0.7), tp, rng=rng)
    for b in (10, 15, 19, 21):
        mx.add('gong', S.gong(92.0 if b != 21 else 82.0, 8.0, 1.0 if b in (15, 21) else 0.7, kind='big'),
               tp.at(b), pan=-0.15)
    for b in (15, 19):
        mx.add('cym', S.cymbal(2.5, 0.8, kind='crash'), tp.at(b), pan=0.25)
    mx.add('cym', S.cymbal(4.0, 1.0, kind='crash'), tp.at(21), pan=0.25)

    # harmony: strings + choir ("壮士" chorus), final held chord
    sp = [(10, 1, T.ch("A2 E3 A3")), (11, 2, T.ch("A2 E3 C4")), (13, 1, T.ch("A2 E3 A3")), (14, 1, T.ch("G2 D3 B3")),
          (15, 1, T.ch("A2 E3 C4")), (16, 1, T.ch("F2 C3 A3")), (17, 1, T.ch("G2 D3 B3")), (18, 1, T.ch("A2 E3 C4")),
          (19, 1, T.ch("C3 G3 E4")), (20, 1, T.ch("D3 A3 E4"))]
    T.chords(mx, 'strings', sp, tp, fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=0.6, release=1.2),
             vel=0.55, overlap=0.3)
    mx.add('strings', S.string_pad(T.ch("A2 E3 A3 C4 E4"), 9.0, 0.6, attack=0.25, release=5.5), tp.at(21))
    T.chords(mx, 'choir', [(15, 2, T.ch("A3 E4")), (17, 2, T.ch("G3 D4")), (19, 2, T.ch("C4 E4"))], tp,
             fn=lambda ms, d, v, a, r: S.choir(ms, d, v, attack=1.2, release=1.4), vel=0.55, overlap=0.4)
    mx.add('choir', S.choir(T.ch("A3 E4 A4"), 8.5, 0.6, attack=0.4, release=5.0), tp.at(21))

    out, kept = mx.render({'hall': T.IR('hall'), 'long': T.IR('long'), 'valley': T.IR('valley')},
                          keep=('voice', 'dizi'))
    return dict(audio=out, loop=False, lufs=-17.0, title="击筑悲歌", levels=mx.levels,
                checks=[("voice 风萧萧兮易水寒 (变徵)", kept['voice'], [n for n in voice if n.t < tp.b(4)], tp),
                        ("dizi MAIN MOTIF b15-18", kept['dizi'], motif_notes, tp)])
