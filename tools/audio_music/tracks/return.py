"""return - 故渡归燕  (loop, 24 bars 4/4 at 46 bpm = 125 s, D 羽 (F 宫))

the old ferry on the Yi river, years later.  It is `farewell` again - same key,
same bars - but slower, the xiao an octave lower, and notes are missing from
every phrase: the player leaves holes where the tune used to be.  The zhu is
gone (高渐离 is gone); a guqin keeps its place, and faint harmonics supply, a
little late, some of the notes the xiao no longer plays.  Swallows.
  1-4    water, wind, guqin tolls where the zhu used to strike
  5-8    xiao phrase 1, with holes
  9-12   the zhu's tremolo answer, remembered as guqin harmonics
  13-16  xiao phrase 2, with holes
  17-20  xiao: the 易水 contour - it no longer rises at the end
  21-24  guqin, harmonics; back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 46
BARS = 24


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()
    qin_body = S.body_ir(S.GUQIN_BODY)

    mx.stem('xiao', level=-20.0, eq=S.EQ_XIAO, sends={'river': 0.45, 'long': 0.35})
    mx.stem('qin', level=-22.5, eq=S.EQ_GUQIN, body=qin_body, sends={'river': 0.35, 'long': 0.25})
    mx.stem('harm', level=-26.5, eq=[('hp', 300, 0.7), ('lp', 9000, 0.6)], sends={'long': 0.6})
    mx.stem('drone', level=-31.0, eq=[('hp', 50, 0.7), ('lp', 1500, 0.6)], sends={'long': 0.3})
    mx.stem('air', level=-32.0, eq=[('hp', 250, 0.7), ('lp', 6000, 0.6)], sends={'long': 0.45})
    mx.stem('wind', level=-33.0, eq=[('hp', 120, 0.7), ('lp', 7000, 0.6)])
    mx.stem('water', level=-36.0, eq=[('hp', 90, 0.7), ('lp', 5000, 0.6)])
    mx.stem('bell', level=-29.0, eq=[('hp', 120, 0.7)], sends={'long': 0.6})
    mx.stem('birds', level=-37.0, eq=[('hp', 1500, 0.7)], sends={'river': 0.5})

    # ------------------------------------------------ guqin in the zhu's place (same tolls as `farewell`)
    qin = T.score("p 6,:3s 0:1 | 3:2 6,:2s | 5,:3 6,:1 | 6,:4s", tonic='F3', bar=1)
    qin += T.score("p 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:1 1:1 | 6,:2s 0:2", tonic='F3', bar=5)
    qin += T.score("p 6,:2s 0:2 | 5,:2 0:2 | 4,:2 0:2 | 6,:2s 0:2", tonic='F2', bar=9)
    qin += T.score("p 6,:2s 0:2 | 3:2 0:2 | 1:2 0:1 6,:1 | 6,:2s 0:2 | 6,:2s 0:2 | 2:2 0:2 | 6,:2s 0:2 | 6,:2s 0:2",
                   tonic='F3', bar=13)
    qin += T.score("p 6,:4s | 0:2 3:2v | 0:4 | 0:2 pp 5,:1 6,:1~", tonic='F3', bar=21)
    mx.put('qin', S.pluck_line(T.humanize(qin, rng, 0.012, 0.05), tp, 'guqin', ring=2.6), pan=-0.2)

    # ------------------------------------------------ xiao, an octave lower, with holes
    xiao1 = T.score("mp 3:2v 0:1 1:1 | 6,:3v 0:1 | 1:1 2:1 0:1 1:1 | 6,:2v 0:2", tonic='F4', bar=5)
    xiao2 = T.score("mp 3:1 5:1 6:2v | 0:1 6:1/2 5:1/2 3:2 | 2:1 0:1 2:2v | 6,:2 0:2", tonic='F4', bar=13)
    xiao3 = T.score("mp 6,:1 3:1.5 0:1/2 6,:1 | 5,:1.5 6,:1/2 3,:2 | p 6,:1/2 1:1/2 2:1 3:1 0:1 | 6,:4v",
                    tonic='F4', bar=17)
    xiao = xiao1 + xiao2 + xiao3
    for ph in S.line(T.humanize(xiao, rng, 0.008, 0.04), tp, 'xiao', vib_depth=0.17, breath=0.13, attack=0.11):
        mx.add('xiao', ph[1], ph[0], pan=0.12)

    # ------------------------------------------------ harmonics: the missing notes, late and far away
    harm = T.score("pp 0:2.5 2:1.5@ | 0:4 | 0:2.5 3:1.5@ | 0:2 5,:1@ 6,:1@", tonic='F5', bar=5)
    # 9-12: farewell's zhu tremolo answer (6 1' 6 5 | 3 5 3 2 | 1 2 3 5 | 6), thinned
    harm += T.score("p 6:1@ 0:1 5:2@ | 3:1@ 0:1 2:2@ | 1:1@ 0:1 3:1@ 5:1@ | 6:3@ 0:1", tonic='F4', bar=9)
    harm += T.score("pp 0:4 | 0:0.5 5:1.5@ 0:2 | 0:1.5 1:1.5@ 0:1 | 0:2 5,:1@ 6,:1@", tonic='F5', bar=13)
    harm += T.score("pp 0:3 2:1@ | 0:4 | 0:3.5 5:1/2@ | 0:1 6:3@", tonic='F5', bar=17)
    harm += T.score("pp 3:1@ 0:1 2:2@ | 0:4 | 1:2@ 0:2 | 0:4", tonic='F5', bar=21)
    mx.put('harm', S.pluck_line(harm, tp, 'guqin'), pan=0.35)

    # ------------------------------------------------ pads, wind, water, swallows, bell
    mx.add('drone', T.loop_texture(lambda L: S.pad(T.ch("D3 A3"), L, 0.5, kind='drone', attack=0.01, release=0.01),
                                   dur), 0.0)
    T.chords(mx, 'air', [(1, 4, T.ch("D4 A4")), (5, 2, T.ch("D4 A4 F5")), (7, 2, T.ch("C4 G4 D5")),
                         (9, 2, T.ch("D4 A4 D5")), (11, 2, T.ch("G4 C5 D5")),
                         (13, 2, T.ch("F4 C5 A5")), (15, 2, T.ch("G4 D5 A5")),
                         (17, 2, T.ch("D4 A4 F5")), (19, 2, T.ch("C4 G4 D5")), (21, 4, T.ch("D4 A4"))],
             tp, kind='air', vel=0.4, attack=2.8, release=3.0, overlap=1.2)
    t = np.arange(S.ns(dur)) / S.SR
    wenv = 0.75 + 0.25 * np.cos(2 * np.pi * t / dur)
    wind = T.loop_texture(lambda L: S.wind_texture(L, 1.0, center=600, gust=0.06, whistle=0.25), dur)
    mx.add('wind', wind * wenv, 0.0)
    mx.add('water', T.loop_texture(lambda L: S.water_texture(L, 1.0), dur), 0.0)
    mx.put('birds', T.birds(dur, rate=0.2, rng=rng))
    mx.add('bell', S.bell(S.note('D4'), 9.0, 0.6), tp.at(9), pan=0.45)
    mx.add('bell', S.bell(S.note('A3'), 9.0, 0.5), tp.at(21), pan=0.45)

    out, kept = mx.render({'river': T.IR('river'), 'long': T.IR('long')}, keep=('xiao',))
    return dict(audio=out, loop=True, lufs=-18.5, title="故渡归燕", levels=mx.levels,
                checks=[("xiao phrase 1 (holes) b5-8", kept['xiao'], xiao1, tp),
                        ("xiao contour, falling b17-20", kept['xiao'], xiao3, tp)])
