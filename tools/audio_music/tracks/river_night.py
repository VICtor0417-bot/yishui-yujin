"""river_night - 月下行舟  (loop, 30 bars 4/4 at 60 bpm = 120 s, E 羽 (G 宫))

a small boat on moonlit water: the guqin ripples in broken chords like
dripping water, harmonics plink like drops, the xiao sings a calm, wide
melody; soft oar strokes every two bars, crickets on the bank.
  1-4    water + guqin arpeggios, harmonics
  5-12   xiao phrase A (8 bars)
  13-16  guqin harmonic melody, arpeggio thins
  17-24  xiao phrase B, gentle climax to high E, low strings
  25-30  arpeggios + harmonics dissolve back into bar 1
"""
import numpy as np

import synth as S
import theme as T

BPM = 60
BARS = 30

PROG = {}
for b, c in [(1, "E3 B3 E4 G4"), (2, "C3 G3 D4 E4"), (3, "D3 A3 D4 G4"), (4, "E3 B3 E4 G4"),
             (5, "E3 B3 E4 G4"), (6, "C3 G3 D4 E4"), (7, "G2 D3 G3 B3"), (8, "D3 A3 D4 E4"),
             (9, "E3 B3 E4 G4"), (10, "A2 E3 A3 B3"), (11, "C3 G3 D4 E4"), (12, "B2 E3 A3 B3"),
             (13, "E3 B3 E4 G4"), (14, "C3 G3 D4 E4"), (15, "D3 A3 D4 G4"), (16, "E3 B3 E4 G4"),
             (17, "C3 G3 D4 E4"), (18, "D3 A3 D4 G4"), (19, "E3 B3 E4 G4"), (20, "G2 D3 G3 B3"),
             (21, "A2 E3 A3 B3"), (22, "C3 G3 D4 E4"), (23, "D3 A3 D4 E4"), (24, "E3 B3 E4 G4"),
             (25, "E3 B3 E4 G4"), (26, "C3 G3 D4 E4"), (27, "D3 A3 D4 G4"), (28, "E3 B3 E4 G4"),
             (29, "C3 G3 D4 E4"), (30, "B2 E3 A3 B3")]:
    PROG[b] = T.ch(c)

ORDERS = [[0, 1, 2, 3, 2, 1, 2, 1], [0, 2, 1, 3, 2, 3, 1, 2], [0, 1, 3, 2, 1, 2, 3, 1]]


def oar(rng, vel=1.0):
    n = S.ns(1.2)
    t = np.arange(n) / S.SR
    env = S.smoothstep(t / 0.35) * np.exp(-np.maximum(t - 0.35, 0) / 0.25)
    body = S.band_noise(n, 180, 1400, rng) * env
    fizz = S.band_noise(n, 1500, 5000, rng) * env * 0.25 * S.smoothstep((t - 0.3) / 0.2)
    drip = np.zeros(n)
    for k in range(3):
        a = S.ns(0.6 + 0.15 * k + rng.uniform(0, 0.08))
        L = S.ns(0.06)
        if a + L < n:
            tt = np.arange(L) / S.SR
            f0 = rng.uniform(900, 1800)
            drip[a:a + L] += np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.6 * tt / tt[-1])) / S.SR) * np.exp(-tt / 0.015) * 0.3
    return (body + fizz + drip) * vel


def crickets(dur, rng):
    n = S.ns(dur)
    out = np.zeros((2, n))
    t = np.arange(n) / S.SR
    for c, (f, rate, pk) in enumerate([(4350.0, 0.6, 0.0), (4720.0, 0.47, 1.7)]):
        chirp = (0.5 + 0.5 * np.sin(2 * np.pi * 28.0 * t)) ** 4         # pulse train inside a chirp
        group = np.clip(np.sin(2 * np.pi * rate * t + pk), 0, None) ** 2   # chirp groups
        wander = 0.5 + 0.5 * np.tanh(1.5 * S.smooth_noise(n, 0.03, rng))
        out[c] = np.sin(2 * np.pi * f * t) * chirp * group * wander
    return out


def build():
    tp = S.Tempo(BPM)
    dur = tp.at(BARS + 1)
    mx = S.Mix(dur, loop=True)
    rng = S.R()
    qin_body = S.body_ir(S.GUQIN_BODY)

    mx.stem('xiao', level=-19.5, eq=S.EQ_XIAO, sends={'river': 0.5, 'long': 0.25})
    mx.stem('arp', level=-23.5, eq=S.EQ_GUQIN, body=qin_body, sends={'river': 0.42})
    mx.stem('harm', level=-26.0, eq=[('hp', 400, 0.7), ('lp', 10000, 0.6)], sends={'long': 0.6})
    mx.stem('qmel', level=-22.5, eq=S.EQ_GUQIN, body=qin_body, sends={'river': 0.4, 'long': 0.15})
    mx.stem('pad', level=-31.0, eq=[('hp', 80, 0.7), ('lp', 2400, 0.6)], sends={'long': 0.4})
    mx.stem('strings', level=-29.0, eq=S.EQ_LOWSTR, sends={'river': 0.4})
    mx.stem('water', level=-33.0, eq=[('hp', 80, 0.7), ('lp', 4500, 0.6)])
    mx.stem('drops', level=-35.0, eq=[('hp', 500, 0.7)], sends={'river': 0.5})
    mx.stem('oar', level=-34.0, eq=[('hp', 120, 0.7), ('lp', 6000, 0.6)], sends={'river': 0.35})
    mx.stem('crick', level=-45.0, eq=[('hp', 3000, 0.7)], sends={'river': 0.3})
    mx.stem('bell', level=-30.0, eq=[('hp', 150, 0.7)], sends={'long': 0.6})

    # ------------------------------------------------ guqin arpeggios (water drops)
    arp = []
    melody_bars = set(range(5, 13)) | set(range(17, 25))
    for b in range(1, BARS + 1):
        ms = PROG[b]
        order = ORDERS[(b * 7) % 3]
        thin = b in melody_bars
        solo = 13 <= b <= 16
        for i, k in enumerate(order):
            if thin and i in (3, 5, 7):
                continue
            if solo and i in (2, 3, 5, 6, 7):
                continue
            v = 0.55 if i == 0 else (0.42 if i % 2 == 0 else 0.36)
            if b >= 27:
                v *= 0.8
            arp.append(S.Note(tp.b(b) + i * 0.5, 0.5, ms[k] + (12 if (k == 3 and i == 4 and b % 4 == 0) else 0), v))
    arp = T.humanize(arp, rng, 0.012, 0.08)
    mx.put('arp', S.pluck_line(arp, tp, 'guqin', ring=1.6), pan=-0.22)

    # harmonic plinks (泛音) like drops on the water
    hpool = T.ch("E5 G5 A5 B5 D6 E6")
    harm = []
    for b in list(range(1, 5)) + list(range(25, 31)) + [9, 11, 19, 23]:
        for _ in range(2 if b in (1, 2, 3, 4, 25, 26, 27, 28, 29, 30) else 1):
            beat = float(rng.choice([1.0, 1.5, 2.5, 3.0, 3.5]))
            harm.append(S.Note(tp.b(b) + beat, 1.0, int(rng.choice(hpool)), float(rng.uniform(0.35, 0.6)), '@'))
    # 13-16 the guqin sings in harmonics
    hm = T.score("mp 6:1@ 1':1@ 2':2@ | 3':1.5@ 2':1/2@ 1':2@ | 6:1@ 5:1@ 3:1@ 5:1@ | 6:3@ 0:1", tonic='G4', bar=13)
    harm += hm
    mx.put('harm', S.pluck_line(harm, tp, 'guqin'), pan=0.35)
    qmel = T.score("p 6,:2s 0:2 | 4,:2 0:2 | 5,:2 0:2 | 6,:2s 3:1/2 5:1/2 6:1~", tonic='G2', bar=13)
    mx.put('qmel', S.pluck_line(qmel, tp, 'guqin'), pan=-0.1)

    # ------------------------------------------------ xiao
    xa = T.score("mp 3:2v 5:1 6:1 | [5]6:2v 5:1 3:1~ | 2:1.5 3:1/2 5:1 3:1 | 2:4v | "
                 "3:1 5:1 6:1 1':1 | [2']1':1.5v 6:1/2 5:1 6:1 | 5:1 3:1 2:1 3:1~ | 6,:4v", tonic='G4', bar=5)
    xb = T.score("mf 6:1 1':1 2':1 3':1 | [5']3':2v 2':1 1':1~ | 6:1 1':1 [3']6':2v | 5':1 3':1 2':1 3':1~ | "
                 "mp 2':1.5 1':1/2 6:1 5:1 | 3:1 5:1 6:2v | 5:1 3:1 2:1 1:1~ | 6,:4v", tonic='G4', bar=17)
    T.ramp(xb, tp.b(21), tp.b(25), 1.0, 0.82)
    for ph in S.line(T.humanize(xa + xb, rng, 0.006, 0.04), tp, 'xiao', vib_depth=0.12):
        mx.add('xiao', ph[1], ph[0], pan=0.15)

    # ------------------------------------------------ pads / strings / bell
    T.chords(mx, 'pad', [(b, 1, [m for m in PROG[b][:3]]) for b in range(1, BARS + 1)], tp, kind='warm', vel=0.4,
             attack=1.5, release=1.5, overlap=0.8)
    T.chords(mx, 'strings', [(17, 4, T.ch("C3 G3 E4")), (21, 4, T.ch("A2 E3 B3"))], tp,
             fn=lambda ms, d, v, a, r: S.string_pad(ms, d, v, attack=2.5, release=2.5, vib=0.07), vel=0.4)
    mx.add('bell', S.bell(S.note('E4'), 9.0, 0.55), tp.at(13), pan=0.5)
    mx.add('bell', S.bell(S.note('B3'), 9.0, 0.45), tp.at(25), pan=0.5)

    # ------------------------------------------------ water, drops, oars, crickets
    mx.add('water', T.loop_texture(lambda L: S.water_texture(L, 1.0), dur), 0.0)
    mx.put('drops', S.drops(dur - 1.0, rate=0.45, vel=0.5, rng=rng, fmin=900, fmax=2600))
    for b in range(1, BARS + 1, 2):
        mx.add('oar', oar(rng, 0.8 + 0.2 * rng.uniform()), tp.at(b, 2.6), pan=-0.45)
    mx.add('crick', T.loop_texture(lambda L: crickets(L, rng), dur), 0.0)

    out, kept = mx.render({'river': T.IR('river'), 'long': T.IR('long')}, keep=('xiao',))
    return dict(audio=out, loop=True, lufs=-18.5, title="月下行舟", levels=mx.levels,
                checks=[("xiao phrase A b5-12", kept['xiao'], xa, tp),
                        ("xiao phrase B b17-24", kept['xiao'], xb, tp)])
