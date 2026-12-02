"""tension - 图穷  (one-shot ~74 s)

the map unrolls toward the dagger.  A heartbeat that slowly quickens, one held
high tone that a second tone creeps up against, a low drone swelling; the
guqin tries the 易水 motif three times and never gets past its first notes.
At the end of the scroll: one strike - then the hall rings.
"""
import numpy as np

import synth as S
import theme as T

T_HIT = 70.0


def build():
    tp = S.Tempo(60, offset=0.0)                       # 1 beat = 1 s, bars of 4 s
    mx = S.Mix(T_HIT + 6.0, loop=False, tail=10.0)
    rng = S.R()

    mx.stem('heart', level=-21.0, eq=[('hp', 30, 0.7), ('lp', 900, 0.6)], sends={'palace': 0.12})
    mx.stem('high', level=-29.0, eq=[('hp', 600, 0.7), ('lp', 9000, 0.6)], sends={'palace': 0.5})
    mx.stem('trem', level=-25.0, eq=[('hp', 250, 0.7), ('lp', 7000, 0.6)], sends={'palace': 0.4})
    mx.stem('drone', level=-24.0, eq=[('hp', 35, 0.7), ('lp', 1000, 0.6)], sends={'palace': 0.3})
    mx.stem('qin', level=-22.0, eq=S.EQ_GUQIN, body=S.body_ir(S.GUQIN_BODY), sends={'palace': 0.45})
    mx.stem('bell', level=-27.0, eq=[('hp', 100, 0.7)], sends={'palace': 0.6})
    mx.stem('scroll', level=-37.0, eq=[('hp', 500, 0.7), ('lp', 5000, 0.6)], sends={'palace': 0.3})
    mx.stem('taiko', level=-22.0, eq=[('hp', 28, 0.7), ('lp', 2500, 0.6)], sends={'palace': 0.35})
    mx.stem('hit', level=-15.0, eq=[('hp', 35, 0.7)], sends={'palace': 0.55})

    # ------------------------------------------------ heartbeat, quickening (57 -> 118 bpm)
    t = 1.2
    while t < T_HIT - 0.25:
        u = t / T_HIT
        iv = 1.05 - 0.54 * u ** 1.4
        v = 0.55 + 0.45 * u
        mx.add('heart', S.drum('heart', v, rng=rng), t)
        if t + 0.27 * iv < T_HIT - 0.1:
            mx.add('heart', S.drum('heart', v * 0.7, rng=rng, tune=1.12), t + 0.27 * iv)
        t += iv

    # ------------------------------------------------ the held tone and its shadow
    n = S.ns(T_HIT)
    tt = np.arange(n) / S.SR
    cut = 1.0 - S.smoothstep((tt - (T_HIT - 0.06)) / 0.06)
    hi = S.pad([S.note('E6')], T_HIT, 0.5, kind='glass', attack=9.0, release=0.05)
    hi *= (0.45 + 0.55 * (tt / T_HIT) ** 1.5) * cut
    mx.add('high', hi, 0.0)
    d2 = T_HIT - 34.0
    sh = S.pad([S.note('F6')], d2, 0.5, kind='glass', attack=24.0, release=0.05)
    sh *= cut[-sh.shape[1]:]
    mx.add('high', sh * 0.8, 34.0)
    d3 = T_HIT - 18.0
    tr = S.string_pad(T.ch("E5 B5"), d3, 0.6, attack=d3 * 0.9, release=0.08, tremolo=0.85, trem_rate=14.0, vib=0.03)
    k = tr.shape[1]
    tr *= (np.linspace(0.0, 1.0, k) ** 1.6) * cut[-k:]
    mx.add('trem', tr, 18.0)
    d4 = T_HIT - 50.0
    tr2 = S.string_pad(T.ch("F5 Bb5"), d4, 0.6, attack=d4 * 0.9, release=0.08, tremolo=0.9, trem_rate=15.0, vib=0.03)
    k = tr2.shape[1]
    tr2 *= (np.linspace(0.0, 1.0, k) ** 2.0) * cut[-k:]
    mx.add('trem', tr2 * 0.8, 50.0)
    dr = S.pad(T.ch("E2 B2"), T_HIT, 0.5, kind='drone', attack=6.0, release=0.1)
    dr *= (0.4 + 0.6 * (tt / T_HIT) ** 1.2) * cut
    mx.add('drone', dr, 0.0)

    # ------------------------------------------------ guqin: the motif, three attempts (E 羽, G 宫)
    q = T.score("p 0:2 3:2s | 0:4 | "
                "mp 0:1 3:1 6:2 | 0:4 | 0:4 | "
                "mp 3:1 6:1.5 5:1/2 0:1 | 0:4 | 0:4 | "
                "mf 0:1 3:1 6:1.5 5:1/2 | 3:1 2:1.5 0:1.5 | 0:4 | "
                "mf 3:1/2 6:1 5:1/2 3:1 2:1 | 0:4 | "
                "f 3:1/2 6:1/2 3:1/2 6:1/2 3:1/2 6:1/2 3:1", tonic='G2', bar=4, check=True)
    q[-1].d = 0.5
    low = T.score("p 6,:4s | 0:4 | 0:4 | 0:4 | 6,:4s | 0:4 | 0:4 | 6,:4s | 0:4 | 6,:4s | 0:4 | 6,:2s 6,:2s | "
                  "6,:2s 6,:2s | 6,:1s 6,:1s 6,:1s 6,:1s | 6,:1s 6,:1s 6,:1s 6,:1s | 6,:1s 6,:1s 6,:1s 6,:1s | "
                  "mp 6,:1/2s 6,:1/2s 6,:1/2s 6,:1/2s 6,:1/2s 6,:1/2s 6,:1/2s 6,:1/2s", tonic='G2', bar=1)
    low[0].x['bend'] = [(0.6, 0.0), (2.0, -0.5)]
    mx.put('qin', S.pluck_line(T.humanize([x for x in q + low if tp.time(x.t) < T_HIT - 0.4], rng, 0.01, 0.05),
                               tp, 'guqin', ring=1.6), pan=-0.15)
    mx.add('bell', S.bell(S.note('E3'), 10.0, 0.6), 0.3, pan=0.3)
    mx.add('bell', S.bell(S.note('E3'), 10.0, 0.5), 32.0, pan=0.3)

    # ------------------------------------------------ the scroll: dry silk / bamboo friction, creeping
    def scroll(L):
        m = S.ns(L)
        a = S.band_noise(m, 900, 3800, rng) * (0.5 + 0.5 * np.tanh(2.0 * S.smooth_noise(m, 0.6, rng)))
        b = S.band_noise(m, 900, 3800, rng) * (0.5 + 0.5 * np.tanh(2.0 * S.smooth_noise(m, 0.6, rng)))
        return np.stack([a, b])
    sc = scroll(T_HIT)
    sc *= (0.3 + 0.7 * (tt / T_HIT)) * S.smoothstep(tt / 3.0) * cut
    mx.add('scroll', sc, 0.0)

    # ------------------------------------------------ taiko swell and the strike
    T.place_drum(mx, 'taiko', 'taiko', [(16.0, 0.5), (32.0, 0.6), (44.0, 0.7), (52.0, 0.75), (58.0, 0.8)], tp, rng=rng)
    T.place_drum(mx, 'taiko', 'taiko', T.roll(62.0, T_HIT, 0.25, 0.12, 0.95, curve=2.0), tp, rng=rng)
    mx.add('hit', S.drum('dagu', 1.2, rng=rng), T_HIT)
    mx.add('hit', S.drum('taiko', 1.1, rng=rng), T_HIT)
    mx.add('hit', S.clapper('ban', 1.0, rng=rng), T_HIT, pan=0.1)
    mx.add('hit', S.cymbal(0.35, 0.6, kind='choke'), T_HIT, pan=-0.1)
    mx.add('hit', S.bell(S.note('E3'), 8.0, 0.9) * 1.2, T_HIT + 0.02, pan=0.2)

    out, kept = mx.render({'palace': T.IR('palace')}, keep=())
    return dict(audio=out, loop=False, lufs=-19.0, ceiling=-2.0, title="图穷", levels=mx.levels)
