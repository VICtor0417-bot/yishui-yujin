"""farewell - 易水送别  (loop, 24 bars 4/4 at 52 bpm, D 羽 (F 宫))

dawn on the Yi river: wind, water, a distant bell; the struck zhu tolls with
drooping 变徵 bends; the xiao sings long sighing phrases.
  1-4    wind + zhu strikes (D A D), drone
  5-8    xiao phrase 1 (A G F ... D), zhu low strikes
  9-12   zhu tremolo answer, bell
  13-16  xiao phrase 2, climbs to high D, falls back
  17-20  xiao: the 易水 motif's contour in D 羽, softly
  21-24  xiao fragment dissolves into wind; zhu rings back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 52
BARS = 24


def droop(semis=-0.7, at=1.1, back=None):
    """note.x bend: a slow drooping 变徵 bend (in seconds after the strike)."""
    pts = [(at, semis)]
    if back is not None:
        pts.append((back, 0.0))
    return pts


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()
    zhu_body = S.body_ir(S.ZHU_BODY)
    qin_body = S.body_ir(S.GUQIN_BODY)

    mx.stem('xiao', level=-19.5, eq=S.EQ_XIAO, sends={'river': 0.45, 'long': 0.3})
    mx.stem('zhu', level=-22.0, eq=S.EQ_ZHU, body=zhu_body, sends={'river': 0.35, 'long': 0.3})
    mx.stem('zhutr', level=-23.5, eq=S.EQ_ZHU, body=zhu_body, sends={'river': 0.35, 'long': 0.25})
    mx.stem('qin', level=-26.0, eq=S.EQ_GUQIN, body=qin_body, sends={'river': 0.3})
    mx.stem('drone', level=-30.0, eq=[('hp', 50, 0.7), ('lp', 1500, 0.6)], sends={'long': 0.3})
    mx.stem('air', level=-31.0, eq=[('hp', 250, 0.7), ('lp', 6000, 0.6)], sends={'long': 0.45})
    mx.stem('wind', level=-31.0, eq=[('hp', 120, 0.7), ('lp', 7000, 0.6)])
    mx.stem('water', level=-37.0, eq=[('hp', 90, 0.7), ('lp', 5000, 0.6)])
    mx.stem('bell', level=-27.0, eq=[('hp', 120, 0.7)], sends={'long': 0.6})
    mx.stem('birds', level=-38.0, eq=[('hp', 1500, 0.7)], sends={'river': 0.5})

    # ------------------------------------------------ zhu (struck, low tolls with drooping bends)
    zhu = T.score("p 6,:3 0:1 | 3:2 6,:2 | 5,:3 6,:1 | 6,:4", tonic='F3', bar=1)
    zhu[0].x['bend'] = droop(-0.6, 1.4, 2.6)
    zhu[2].x['bend'] = [(0.15, 0.0), (0.5, 0.6), (1.2, 0.0)]
    zhu[-1].x['bend'] = droop(-0.5, 2.0)
    # 5-8 sparse low strikes under the xiao
    zhu += T.score("p 6,:2 0:2 | 4,:2 0:2 | 5,:2 0:1 1:1 | 6,:2 0:2", tonic='F3', bar=5)
    # 13-20 low strikes, an octave below the melody's goals
    zhu += T.score("p 6,:2 0:2 | 3:2 0:2 | 1:2 0:1 6,:1 | 6,:2 0:2 | 6,:2 0:2 | 2:2 0:2 | 6,:2 0:2 | 6,:2 0:2",
                   tonic='F3', bar=13)
    # 21-24 outro tolls that ring into bar 1
    outro = T.score("p 6,:4 | 0:2 3:2 | 0:4 | 0:2 pp 5,:1 6,:1", tonic='F3', bar=21)
    outro[2].x['bend'] = droop(-0.5, 1.6)
    zhu += outro

    # ------------------------------------------------ 9-12 zhu tremolo answer
    zhutr = T.score("mp 6:1 1':1/2 6:1/2 5:2* | 3:1 5:1/2 3:1/2 2:2* | 1:1 2:1 3:1 5:1 | 6:3* 0:1",
                    tonic='F4', bar=9)
    for n in zhutr:
        if '*' in n.fl:
            n.x['swell'] = (0.5, 1.0, 0.45)

    # ------------------------------------------------ xiao
    xiao1 = T.score("mp [5]3:2v 2:1 1:1~ | 6,:3v 0:1 | 1:1 2:1 3:1 1:1~ | [3]6,:2v 5,:1/2 3,:1/2 6,:1",
                    tonic='F5', bar=5)
    xiao2 = T.score("mf 3:1 5:1 6:2v | 5:1 6:1/2 5:1/2 3:2~ | 2:1 1:1 [3]2:2v | 6,:2 5,:1/2 3,:1/2 6,:1",
                    tonic='F5', bar=13)
    xiao3 = T.score("mp 6,:1 3:1.5 2:1/2 6,:1 | 5,:1.5 6,:1/2 3,:1~ 5,:1 | 6,:1/2 1:1/2 2:1 3:1/2 5:1/2 6:1 | 6:4v",
                    tonic='F5', bar=17)
    T.ramp(xiao3, tp.b(17), tp.b(21), 0.85, 1.0)
    xiao4 = T.score("p 0:2 3:1 2:1~ | 1:2v 6,:2 | 0:4 | 0:4", tonic='F5', bar=21)
    xiao = xiao1 + xiao2 + xiao3 + xiao4
    for ph in S.line(T.humanize(xiao, rng, 0.006, 0.04), tp, 'xiao', vib_depth=0.15):
        mx.add('xiao', ph[1], ph[0], pan=0.15)

    # ------------------------------------------------ guqin: warm low dyads in the long notes
    qin = T.score("p 6,:4s | 0:4 | 0:4 | 0:4 | 0:4 | 0:4 | 0:4 | 0:4 | "
                  "6,:2s 0:2 | 5,:2 0:2 | 4,:2 0:2 | 6,:2s 0:2", tonic='F2', bar=9)
    mx.put('qin', S.pluck_line(qin, tp, 'guqin'), pan=-0.35)

    mx.put('zhu', S.pluck_line(T.humanize(zhu, rng, 0.01, 0.05), tp, 'zhu', ring=2.0), pan=-0.2)
    mx.put('zhutr', S.pluck_line(zhutr, tp, 'zhu', trem_rate=9.5, ring=1.6), pan=-0.25)

    # ------------------------------------------------ pads, wind, water, birds, bell
    mx.add('drone', T.loop_texture(lambda L: S.pad(T.ch("D3 A3"), L, 0.5, kind='drone', attack=0.01, release=0.01),
                                   dur), 0.0)
    T.chords(mx, 'air', [(1, 4, T.ch("D4 A4")), (5, 2, T.ch("D4 A4 F5")), (7, 2, T.ch("C4 G4 D5")),
                         (9, 2, T.ch("D4 A4 D5")), (11, 2, T.ch("G4 C5 D5")),
                         (13, 2, T.ch("F4 C5 A5")), (15, 2, T.ch("G4 D5 A5")),
                         (17, 2, T.ch("D4 A4 F5")), (19, 2, T.ch("C4 G4 D5")), (21, 4, T.ch("D4 A4"))],
             tp, kind='air', vel=0.4, attack=2.6, release=2.8, overlap=1.2)
    t = np.arange(S.ns(dur)) / S.SR
    wenv = 0.75 + 0.25 * np.cos(2 * np.pi * t / dur)        # stronger at the loop point (intro/outro)
    wind = T.loop_texture(lambda L: S.wind_texture(L, 1.0, center=700, gust=0.07, whistle=0.35), dur)
    mx.add('wind', wind * wenv, 0.0)
    mx.add('water', T.loop_texture(lambda L: S.water_texture(L, 1.0), dur), 0.0)
    mx.put('birds', T.birds(dur, rate=0.12, rng=rng))
    mx.add('bell', S.bell(S.note('D4'), 9.0, 0.7), tp.at(9), pan=0.45)
    mx.add('bell', S.bell(S.note('A3'), 9.0, 0.55), tp.at(21), pan=0.45)

    out, kept = mx.render({'river': T.IR('river'), 'long': T.IR('long')}, keep=('xiao',))
    return dict(audio=out, loop=True, lufs=-18.0, title="易水送别", levels=mx.levels,
                checks=[("xiao phrase b5-8", kept['xiao'], xiao1, tp),
                        ("xiao motif-contour b17-20", kept['xiao'], xiao3, tp)])
