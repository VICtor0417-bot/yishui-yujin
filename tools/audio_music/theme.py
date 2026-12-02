"""
theme.py - shared material for the 荆轲：易水余烬 soundtrack.

* MOTIF        the 4-bar 易水 main theme (jianpu, 宫 = degree 1, final on 羽 = 6)
* score()      bar-checked jianpu writer with dynamics (pp p mp mf f ff) and
               leading '-' ties across bar lines
* hits()       drum-grid patterns ("X.x.o..." per bar)
* chords()     sustained pads from a bar -> voicing table
* IR()         cached reverb impulse responses
* f0 / midi estimation used by the render report to prove the melodies
"""
from __future__ import annotations

import math
import re

import numpy as np

import synth as S
from synth import SR, Note, ns

# ------------------------------------------------------------------ motif
# 易水主题  (宫=C: E A. G E | D. E C D | A, . C D E G | A ---)
#   mi  la. sol mi | re. mi do re | la, do re mi sol | la
MOTIF_BARS = [
    "3:1 6:1.5 5:1/2 3:1",
    "2:1.5 3:1/2 1:1 2:1",
    "6,:1.5 1:1/2 2:1 3:1/2 5:1/2",
    "6:4",            # heroic: rises to the upper 羽
]
MOTIF_SAD_END = "6,:4"   # sorrowful: falls back to the lower 羽
# the plain degrees of the motif (for documentation / verification)
MOTIF_DEGREES = [3, 6, 5, 3, 2, 3, 1, 2, -6, 1, 2, 3, 5, 6]

# the motif in diminution (2 bars) for the fast tracks (battle, boss_king, escape)
MOTIF_DIM = ["3:1/2 6:3/4 5:1/4 3:1/2 2:3/4 3:1/4 1:1/2 2:1/2",
             "6,:3/4 1:1/4 2:1/2 3:1/4 5:1/4 6:2"]
MOTIF_DIM_SAD_END = "6,:3/4 1:1/4 2:1/2 3:1/4 5:1/4 6,:2"

# 秦宫主题 (雅乐七声: 宫 商 角 变徵 徵 羽 变宫).  sol, do re - | #fa. sol re - | do ti, sol, la, | do ---
#   a rising fourth like a proclamation, the cold 变徵, and everything returns to 宫: order.
PALACE_BARS = [
    "5,:1 1:1 2:2",
    "#4:1.5 5:1/2 2:2",
    "1:1 7,:1 5,:1 6,:1",
    "1:4",
]


def palace():
    return " | ".join(PALACE_BARS)


def motif_dim(sad=False):
    return MOTIF_DIM[0] + " | " + (MOTIF_DIM_SAD_END if sad else MOTIF_DIM[1])


def rep(pattern, n):
    """Repeat a one-bar drum pattern n times."""
    return " ".join([pattern] * n)


DYN = {'ppp': 0.28, 'pp': 0.38, 'p': 0.5, 'mp': 0.6, 'mf': 0.72, 'f': 0.85, 'ff': 0.97, 'fff': 1.08}
_TOK = S._TOK


def motif(sad=False, ornate=False):
    """The motif as score text (4 bars, '|' separated)."""
    bars = list(MOTIF_BARS)
    if sad:
        bars[3] = MOTIF_SAD_END
    if ornate:   # xiao/dizi ornamentation: grace notes, vibrato, slides
        bars = ["[2]3:1 6:1.5v 5:1/2 3:1~",
                "2:1.5v 3:1/2 1:1 [1]2:1",
                "6,:1.5 1:1/2 2:1 3:1/2 5:1/2",
                ("6,:4v" if sad else "6:4v")]
    return " | ".join(bars)


def score(text, tonic='C4', bar=1, bpb=4, v=None, check=True, pickup=0.0):
    """Parse bar-separated jianpu.  Each '|' segment is one bar starting at
    (bar-1)*bpb (+pickup offset for the first segment).  Durations and
    dynamics persist.  A segment may start with '-' tokens which extend the
    last note of the previous bar.  Dynamics tokens: ppp pp p mp mf f ff fff,
    or 'v=0.63'.  Raises if a bar does not add up to bpb beats."""
    tm = S.note(tonic) if isinstance(tonic, str) else tonic
    vel = 0.72 if v is None else v
    d = 1.0
    out = []
    segs = text.split('|')
    for k, seg in enumerate(segs):
        start = (bar - 1 + k) * bpb
        cur = start
        if k == 0 and pickup:
            cur = start - pickup
        toks = seg.split()
        if not toks:
            continue
        for tok in toks:
            if tok in DYN:
                vel = DYN[tok]
                continue
            if tok.startswith('v='):
                vel = float(tok[2:])
                continue
            if tok == '-':
                if out:
                    out[-1].d += 1.0
                cur += 1.0
                continue
            mt = _TOK.match(tok)
            if not mt:
                raise ValueError("bad token %r in bar %d: %r" % (tok, bar + k, seg))
            grace, acc, deg, octs, ds, fl = mt.groups()
            if ds:
                d = S._dur(ds)
            if deg == '0':
                out.append(Note(cur, d, None, 0.0, fl or ''))
            else:
                m = S._deg_midi(acc, deg, octs, tm)
                gr = None
                if grace:
                    gr = [S._deg_midi(a, dg, o, tm) for a, dg, o in S._DEG.findall(grace[1:-1])]
                out.append(Note(cur, d, m, vel * (1.15 if '>' in fl else 1.0), fl or '', gr))
            cur += d
        if check and not (k == 0 and pickup) and abs((cur - start) - bpb) > 1e-6:
            raise ValueError("bar %d has %.3f beats (expected %d): %r" % (bar + k, cur - start, bpb, seg))
    return out


def ramp(notes, b0, b1, f0, f1):
    """Scale velocities linearly from factor f0 at beat b0 to f1 at beat b1."""
    for n in notes:
        if b0 <= n.t <= b1:
            u = (n.t - b0) / max(b1 - b0, 1e-9)
            n.v *= f0 + (f1 - f0) * u
    return notes


def humanize(notes, rng, dt=0.012, dv=0.06):
    for n in notes:
        if n.m is None:
            continue
        n.t += float(rng.normal(0, dt)) if n.t > 0.05 else 0.0
        n.v *= float(np.clip(1.0 + rng.normal(0, dv), 0.75, 1.25))
    return notes


def ch(text):
    """'A2 E3 A3' -> [45, 52, 57]"""
    return [S.note(x) for x in text.split()]


# ------------------------------------------------------------------ rhythm

_HIT = {'X': 1.0, 'x': 0.72, 'o': 0.5, 'g': 0.3, '.': 0.0, '-': 0.0}


def hits(pattern, bar=1, bpb=4, vel=1.0):
    """Drum grid: pattern for ONE bar, e.g. 'X...x...X.x.x...' (16 steps for
    4/4 sixteenths).  Several bars may be given separated by spaces/'|'.
    Returns [(beat, velocity)]."""
    out = []
    bars = [p for p in re.split(r"[ |]+", pattern.strip()) if p]
    for k, p in enumerate(bars):
        steps = len(p)
        for i, c in enumerate(p):
            a = _HIT.get(c, 0.0)
            if a > 0:
                out.append(((bar - 1 + k) * bpb + i * bpb / steps, a * vel))
    return out


def place_drum(mx, stem, kind, hl, tempo, pan=0.0, vel=1.0, tune=1.0, rng=None, jitter=0.004, tune_jit=0.0):
    rng = rng or S.R()
    for b, a in hl:
        t = tempo.time(b) + float(rng.normal(0, jitter))
        tn = tune * (1.0 + float(rng.normal(0, tune_jit))) if tune_jit else tune
        mx.add(stem, S.drum(kind, a * vel, rng=rng, tune=tn), max(t, 0.0), pan=pan)


def place_clap(mx, stem, kind, hl, tempo, pan=0.0, vel=1.0, rng=None, jitter=0.003):
    rng = rng or S.R()
    for b, a in hl:
        mx.add(stem, S.clapper(kind, a * vel, rng=rng), max(tempo.time(b) + float(rng.normal(0, jitter)), 0.0), pan=pan)


def roll(b0, b1, rate_beats, v0, v1, curve=1.0):
    """Accelerating-free drum roll between beats b0 and b1 (hits every rate_beats)."""
    out = []
    k = int(round((b1 - b0) / rate_beats))
    for i in range(k):
        u = i / max(k - 1, 1)
        out.append((b0 + i * rate_beats, v0 + (v1 - v0) * (u ** curve)))
    return out


# ------------------------------------------------------------------ pads

def chords(mx, stem, prog, tempo, kind='warm', vel=0.5, attack=1.2, release=1.6, fn=None, overlap=0.6, **kw):
    """prog: [(bar, n_bars, [midis]), ...] (1-based bars).  Each chord is a
    separate sustained voice; consecutive chords crossfade by `overlap` s.
    fn(midis, dur, vel, attack, release) may replace the default pad()."""
    for item in prog:
        b, nb, ms = item[0], item[1], item[2]
        v = item[3] if len(item) > 3 else vel
        t0 = tempo.at(b)
        t1 = tempo.at(b + nb)
        dur = t1 - t0 + overlap + release
        if fn is None:
            sig = S.pad(ms, dur, v, kind=kind, attack=attack, release=release, **kw)
        else:
            sig = fn(ms, dur, v, attack, release)
        mx.add(stem, sig, max(0.0, t0 - overlap * 0.5))


# ------------------------------------------------------------------ reverbs

_IR = {}
IR_PRESETS = {
    'hall':   dict(t60=3.2, predelay=0.028, damp=0.45, early=0.35, seed=11, width=1.15),
    'long':   dict(t60=5.6, predelay=0.045, damp=0.55, early=0.25, seed=12, width=1.3),
    'palace': dict(t60=6.5, predelay=0.06, damp=0.35, early=0.45, seed=13, width=1.35),
    'river':  dict(t60=2.6, predelay=0.02, damp=0.6, early=0.3, seed=14, width=1.2),
    'room':   dict(t60=1.1, predelay=0.012, damp=0.5, early=0.5, seed=15, width=1.0),
    'plate':  dict(t60=2.0, predelay=0.01, damp=0.25, early=0.2, seed=16, width=1.1),
    'valley': dict(t60=4.2, predelay=0.09, damp=0.5, early=0.6, seed=17, width=1.25),
}


def IR(name):
    if name not in _IR:
        _IR[name] = S.reverb_ir(**IR_PRESETS[name])
    return _IR[name]


# ------------------------------------------------------------------ loopable textures

def loop_texture(fn, dur, xf=3.0):
    """Render a stochastic texture fn(length) -> (2, L) slightly longer than
    `dur` and crossfade the overhang into the head (equal power), giving a
    signal of exactly ns(dur) samples that is continuous across the wrap."""
    n = ns(dur)
    k = ns(xf)
    y = fn(dur + xf)
    y = y[..., :n + k].copy()
    head = y[..., :k].copy()
    over = y[..., n:n + k]
    u = np.linspace(0.0, 1.0, k)
    y = y[..., :n]
    y[..., :k] = over * np.cos(u * np.pi / 2) + head * np.sin(u * np.pi / 2)
    return y


def birds(dur, rate=0.15, rng=None, vel=0.35):
    """Sparse distant bird calls (two-note chirps / short trills).  [(t, mono, pan)]"""
    rng = rng or S.R()
    ev = []
    t = rng.uniform(1.0, 4.0)
    while t < dur - 1.0:
        f0 = rng.uniform(2600, 4200)
        nn = int(rng.integers(2, 6))
        L = ns(0.09 * nn + 0.2)
        tt = np.arange(L) / SR
        s = np.zeros(L)
        for j in range(nn):
            a = ns(j * rng.uniform(0.07, 0.11))
            m = ns(rng.uniform(0.035, 0.06))
            if a + m >= L:
                break
            u = np.arange(m) / SR
            ff = f0 * (1.0 + rng.uniform(-0.12, 0.25) * u / u[-1]) * (1 + 0.02 * np.sin(TAU_ * 38 * u))
            s[a:a + m] += np.sin(TAU_ * np.cumsum(ff) / SR) * np.sin(np.pi * np.arange(m) / m) ** 2
        ev.append((t, s * vel * rng.uniform(0.4, 1.0), float(rng.uniform(-0.9, 0.9))))
        t += rng.exponential(1.0 / rate) + 0.5
    return ev


TAU_ = 2.0 * np.pi


# ------------------------------------------------------------------ analysis helpers

def estimate_f0(seg, fmin=60.0, fmax=2200.0):
    """Autocorrelation f0 (Hz) with octave-error guard; None if unvoiced."""
    seg = np.asarray(seg, float)
    if len(seg) < ns(0.04):
        return None
    seg = seg - seg.mean()
    seg = seg * np.hanning(len(seg))
    nfft = S.next_pow2(2 * len(seg))
    X = np.fft.rfft(seg, nfft)
    r = np.fft.irfft(X * np.conj(X), nfft)[:len(seg)]
    if r[0] <= 0:
        return None
    r = r / r[0]
    lo, hi = int(SR / fmax), min(len(r) - 2, int(SR / fmin))
    if hi <= lo + 2:
        return None
    seg_r = r[lo:hi]
    k = int(np.argmax(seg_r)) + lo
    if r[k] < 0.3:
        return None
    # prefer the shortest lag with a comparable peak (avoid sub-octave errors)
    for div in (4, 3, 2):
        kk = int(round(k / div))
        if kk > lo:
            w = max(2, kk // 20)
            a, b = max(lo, kk - w), min(hi, kk + w)
            j = int(np.argmax(r[a:b])) + a
            if r[j] > 0.86 * r[k]:
                k = j
                break
    if 1 <= k < len(r) - 1:
        y0, y1, y2 = r[k - 1], r[k], r[k + 1]
        den = y0 - 2 * y1 + y2
        off = 0.5 * (y0 - y2) / den if abs(den) > 1e-12 else 0.0
    else:
        off = 0.0
    return SR / (k + off)


def note_check(mono, notes, tempo, t_offset=0.0):
    """For each Note, estimate the sounding midi pitch from the dry stem.
    Returns [(expected_name, measured_midi_float, ok)]."""
    res = []
    for n in notes:
        if n.m is None:
            continue
        t0 = tempo.time(n.t) + t_offset
        t1 = tempo.time(n.t + n.d) + t_offset
        a = ns(t0 + min(0.09, 0.3 * (t1 - t0)))
        b = ns(t1 - min(0.06, 0.2 * (t1 - t0)))
        b = min(b, a + ns(0.5))
        if b - a < ns(0.04) or b > len(mono):
            res.append((S.name(n.m), None, False))
            continue
        f = estimate_f0(mono[a:b])
        if f is None:
            res.append((S.name(n.m), None, False))
            continue
        mm = 69.0 + 12.0 * math.log2(f / 440.0)
        res.append((S.name(n.m), mm, abs(mm - n.m) < 0.5))
    return res
