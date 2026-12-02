"""qin_palace - 咸阳宫  (loop, 24 bars 4/4 at 48 bpm = 120 s, D 宫, 雅乐七声 with 变徵 G# / 变宫 C#)

the throne hall of Qin: cold, ceremonial, vast.  Bronze bells (编钟) proclaim
the PALACE theme, low drums pace the procession, a wordless low choir holds
the 宫.  Nothing here bends - no slides, no vibrato: order.
  1-4    drone, taiko, single bell tolls
  5-8    bells: PALACE theme
  9-12   low choir carries the theme in long notes, processional tanggu
  13-16  bells a fifth higher, zhonghu shadow, tam-tam
  17-20  full: bells in octaves + choir + strings, dagu
  21-24  the hall empties: drone and tolls, back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 48
BARS = 24


def bells(notes, tp, ring=6.0, vel=1.0, octave=0, bright=1.0):
    ev = []
    for n in notes:
        if n.m is None:
            continue
        d = max(ring, (tp.time(n.t + n.d) - tp.time(n.t)) + 3.0)
        ev.append((tp.time(n.t), S.bell(n.m + octave, d, min(1.0, n.v * vel), bright=bright)))
    return ev


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()

    mx.stem('bell', level=-19.5, eq=[('hp', 90, 0.7), ('lp', 9000, 0.6)], sends={'palace': 0.5})
    mx.stem('bell2', level=-24.0, eq=[('hp', 60, 0.7), ('lp', 6000, 0.6)], sends={'palace': 0.5})
    mx.stem('choir', level=-24.0, eq=S.EQ_CHOIR, sends={'palace': 0.6})
    mx.stem('zhonghu', level=-24.0, eq=S.EQ_ZHONGHU, sends={'palace': 0.5})
    mx.stem('strings', level=-25.5, eq=S.EQ_LOWSTR, sends={'palace': 0.4})
    mx.stem('drone', level=-27.0, eq=[('hp', 40, 0.7), ('lp', 1200, 0.6)], sends={'palace': 0.3})
    mx.stem('taiko', level=-20.5, eq=[('hp', 28, 0.7), ('lp', 2500, 0.6)], sends={'palace': 0.4})
    mx.stem('tanggu', level=-27.0, eq=[('hp', 70, 0.7), ('lp', 5000, 0.6)], sends={'palace': 0.5})
    mx.stem('dagu', level=-23.0, eq=[('hp', 35, 0.7), ('lp', 5000, 0.6)], sends={'palace': 0.4})
    mx.stem('gong', level=-25.0, eq=[('hp', 40, 0.7)], sends={'palace': 0.4})
    mx.stem('air', level=-36.0, eq=[('hp', 200, 0.7), ('lp', 3000, 0.6)])

    # ------------------------------------------------ bells
    toll = T.score("mp 1:4 | 0:4 | 5,:4 | 0:4", tonic='D3', bar=1)
    theme1 = T.score("mf " + T.palace(), tonic='D4', bar=5)
    answer = T.score("p 0:2 5,:2 | 0:4 | 0:2 1:2 | 0:4", tonic='D4', bar=9)
    theme2 = T.score("mf " + T.palace(), tonic='A4', bar=13)
    theme3 = T.score("f " + T.palace(), tonic='D4', bar=17)
    out_toll = T.score("mp 1:4 | 0:2 5,:2 | 1:4 | 0:4", tonic='D3', bar=21)
    mx.put('bell', bells(theme1 + answer + theme2 + theme3, tp), pan=0.12)
    mx.put('bell', bells(theme3, tp, octave=12, vel=0.6), pan=0.3)
    mx.put('bell2', bells(toll + out_toll, tp, ring=9.0), pan=-0.2)
    mx.put('bell2', bells(theme3, tp, ring=7.0, octave=-12, vel=0.8), pan=-0.2)

    # ------------------------------------------------ choir / zhonghu / strings
    cprog = [(9, 1, T.ch("A2 D3")), (10, 1, T.ch("A2 E3")), (11, 1, T.ch("D3 A3")), (12, 1, T.ch("D3 A3 D4")),
             (17, 1, T.ch("D3 A3 D4")), (18, 1, T.ch("E3 A3 E4")), (19, 1, T.ch("D3 A3 C#4")),
             (20, 1, T.ch("D3 A3 D4"))]
    T.chords(mx, 'choir', cprog, tp, vel=0.55, overlap=0.5,
             fn=lambda ms, d, v, a, r: S.choir(ms, d, v, attack=1.4, release=1.6, detune=0.1))
    zh = T.score("mp 1:4 | 2:4 | 5,:2 6,:2 | 1:4 | mf 1:2 2:2 | #4:2 2:2 | 1:1 7,:1 5,:2 | 1:4", tonic='D3', bar=13)
    for ph in S.line(zh, tp, 'zhonghu', vib_depth=0.04, slide=0.05, attack=0.3):
        mx.add('zhonghu', ph[1], ph[0], pan=-0.25)
    T.chords(mx, 'strings', [(17, 2, T.ch("D2 A2 D3")), (19, 2, T.ch("D2 A2 D3 A3"))], tp, vel=0.55,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.0, release=2.5, vib=0.02))
    mx.add('drone', T.loop_texture(lambda L: S.pad(T.ch("D2 A2"), L, 0.5, kind='drone', attack=0.01, release=0.01),
                                   dur), 0.0)
    mx.add('air', T.loop_texture(lambda L: S.wind_texture(L, 1.0, center=420, gust=0.05, whistle=0.2), dur), 0.0)

    # ------------------------------------------------ drums: the procession
    for b in range(1, BARS + 1):
        v = 0.75 if (b <= 4 or b >= 21) else (1.0 if 17 <= b <= 20 else 0.88)
        T.place_drum(mx, 'taiko', 'taiko', T.hits("X...............", bar=b, vel=v), tp, rng=rng, jitter=0.002)
        if 9 <= b <= 20:
            T.place_drum(mx, 'tanggu', 'tanggu', T.hits("........x...o...", bar=b, vel=0.7), tp, pan=0.3, rng=rng,
                         jitter=0.002)
        if 13 <= b <= 20:
            T.place_drum(mx, 'taiko', 'taiko', T.hits("........o.......", bar=b, vel=0.8), tp, rng=rng, jitter=0.002)
        if 17 <= b <= 20:
            T.place_drum(mx, 'dagu', 'dagu', T.hits("X.......x.....x.", bar=b, vel=0.9), tp, pan=-0.1, rng=rng,
                         jitter=0.002)
    mx.add('gong', S.gong(62.0, 12.0, 0.8, kind='tamtam'), tp.at(13), pan=0.2)
    mx.add('gong', S.gong(73.4, 12.0, 1.0, kind='temple'), tp.at(17), pan=-0.1)
    mx.add('gong', S.gong(73.4, 10.0, 0.6, kind='temple'), tp.at(21), pan=-0.1)
    mx.add('gong', S.gong(73.4, 10.0, 0.6, kind='temple'), tp.at(5), pan=-0.1)

    out, kept = mx.render({'palace': T.IR('palace')}, keep=())
    return dict(audio=out, loop=True, lufs=-18.0, title="咸阳宫", levels=mx.levels)
