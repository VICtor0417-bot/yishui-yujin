"""lament - 殇  (one-shot ~80 s, 44 bpm, A 羽 (C 宫) with the 变徵 F#)

秦舞阳 falls / the aftermath.  A solo 埙 (clay ocarina: dark, breathy, almost
no overtones) over almost nothing - a low drone, hall air, three guqin notes.
It sings the two lines of the farewell song (变徵之声), then begins the 易水
motif and cannot finish the third bar.
"""
import numpy as np

import synth as S
import theme as T

BPM = 44
PRE = 1.0
XUN = dict(h=[1.0, 0.045, 0.06, 0.012, 0.008], breath=0.17, hiss=0.055, hiss_lo=500, hiss_hi=3800,
           vib_rate=4.4, vib_depth=0.16, vib_delay=0.45, slide=0.3, attack=0.14, release=0.4, scoop=0.3)
EQ_XUN = [('hp', 150, 0.7), ('peak', 520, 1.0, 2.0), ('lp', 3200, 0.6)]


def build():
    tp = S.Tempo(BPM, offset=PRE)
    end_t = tp.at(15)
    mx = S.Mix(end_t + 2.0, loop=False, tail=10.0)
    rng = S.R()

    mx.stem('xun', level=-18.0, eq=EQ_XUN, sends={'palace': 0.55, 'long': 0.25})
    mx.stem('qin', level=-25.0, eq=S.EQ_GUQIN, body=S.body_ir(S.GUQIN_BODY), sends={'palace': 0.45})
    mx.stem('drone', level=-33.0, eq=[('hp', 45, 0.7), ('lp', 900, 0.6)], sends={'long': 0.3})
    mx.stem('air', level=-41.0, eq=[('hp', 200, 0.7), ('lp', 3500, 0.6)])
    mx.stem('bell', level=-31.0, eq=[('hp', 100, 0.7)], sends={'palace': 0.6})

    song = T.score("0:4 | "
                   "mp 3:1.5v 5:1 #4:1/2~ 3:1~ | 1:1 2:1 [3]6,:2v | 0:4 | "
                   "mf 6,:1 3:1 5:1 #4:1/2~ 5:1/2 | 6:1.5v 5:1/2~ 3:1 2:1~ | "
                   "mp 1:1 2:1~ 1:1/2 6,:1/2~ 5,:1 | p 6,:3v 0:1 | 0:4", tonic='C4', bar=1)
    motif = T.score("p 3:1 6:1.5v 5:1/2 3:1~ | 2:1.5v 3:1/2 1:1 2:1 | pp 6,:1.5 1:1/2 2:1 0:1 | 0:4 | ppp 6,:4v",
                    tonic='C4', bar=10)
    for ph in S.line(song + motif, tp, 'xiao', **XUN):
        mx.add('xun', ph[1], ph[0], pan=0.0)

    qin = T.score("p 6,:4s | 0:4 | 0:4 | 6,:4s | 0:4 | 0:4 | 0:4 | 0:4 | 3,:2s 6,:2s | 0:4 | 0:4 | 0:4 | "
                  "pp 0:3 6,:1s", tonic='C3', bar=1)
    qin[0].x['bend'] = [(0.8, 0.0), (2.4, -0.5)]
    mx.put('qin', S.pluck_line(qin, tp, 'guqin', ring=3.0), pan=-0.25)
    d = end_t - 0.5
    mx.add('drone', S.pad(T.ch("A2 E3"), d, 0.5, kind='drone', attack=5.0, release=7.0), 0.3)
    air = S.wind_texture(d, 1.0, center=380, gust=0.05, whistle=0.1)
    ta = np.arange(air.shape[1]) / S.SR
    mx.add('air', air * (S.smoothstep(ta / 4.0) * (1.0 - S.smoothstep((ta - (d - 8.0)) / 8.0))), 0.2)
    mx.add('bell', S.bell(S.note('A3'), 10.0, 0.5), tp.at(9), pan=0.35)

    out, kept = mx.render({'palace': T.IR('palace'), 'long': T.IR('long')}, keep=('xun',))
    return dict(audio=out, loop=False, lufs=-20.0, title="殇", levels=mx.levels,
                checks=[("xun 风萧萧兮易水寒 (变徵)", kept['xun'], [n for n in song if n.t < tp.b(4)], tp),
                        ("xun MOTIF, unfinished", kept['xun'], motif, tp)])
