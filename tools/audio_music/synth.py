"""
synth.py - procedural instrument, mixing and mastering library for the
"荆轲：易水余烬" soundtrack.  numpy only (no scipy), fully deterministic.

Conventions
-----------
* SR = 44100.  Mono signals are 1-D float64 arrays, stereo signals are (2, n).
* Pitch is a MIDI number (floats allowed); hz(m) converts to Hertz.
* Scores are written in beats (see jp() for the jianpu-like notation) and a
  Tempo maps beats to seconds (constant or ramped tempo).
* Mix collects stems.  Looping tracks are rendered *circularly*: anything that
  rings past the loop end (note tails, reverb) is folded back onto the start,
  so the file loops without a seam.

Instruments
-----------
plucked  : ks() vectorised Karplus-Strong with a gaussian loop filter, exact
           tuning by resampling, bends by variable-rate reading and re-strikes
           (tremolo).  guqin(), guqin_harm() (泛音), zheng(), zhu(), pipa(),
           ruan(), pluck_line(), strum()
melodic  : line()  continuous breath / bow phrases with glides, grace notes,
           vibrato, trills, flutter, breath noise.  kinds: xiao, dizi, erhu,
           zhonghu
ensemble : string_pad() (low bowed pad / tremolo strings), choir(), pad()
percuss. : drum() (dagu, tanggu, bangu, hand, slap, heart, rim), clapper()
           (ban, bangzi, muyu), gong() (big, small, tamtam), cymbal(), bell()
texture  : wind_texture(), water_texture(), drops()
fx       : apply_eq() (RBJ biquads applied in the frequency domain), convolve(),
           body_ir(), reverb_ir(), compress(), limiter(), lufs()
"""
from __future__ import annotations

import math
import re

import numpy as np

SR = 44100
TAU = 2.0 * np.pi

_rng = np.random.default_rng(1)


def seed(s):
    """Reset the global random generator (call at the start of every track)."""
    global _rng
    _rng = np.random.default_rng(s)
    _CACHE.clear()


def R():
    return _rng


def ns(t):
    return int(round(float(t) * SR))


def hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=np.float64) - 69.0) / 12.0)


def dbl(d):
    return 10.0 ** (d / 20.0)


def next_pow2(n):
    return 1 << int(max(1, int(n) - 1)).bit_length()


_NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
_NAMES = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B']


def note(nm):
    """'A3' -> 57, 'C#4' -> 61, numbers pass through."""
    if not isinstance(nm, str):
        return float(nm)
    mm = re.fullmatch(r"([A-G])([#b]?)(-?\d)", nm.strip())
    if not mm:
        raise ValueError("bad note name %r" % nm)
    return 12 * (int(mm.group(3)) + 1) + _NOTE[mm.group(1)] + {'#': 1, 'b': -1, '': 0}[mm.group(2)]


def name(m):
    m = int(round(float(m)))
    return "%s%d" % (_NAMES[m % 12], m // 12 - 1)


# ============================================================== notation

class Note:
    """t: start (beats)  d: duration (beats)  m: midi or None (rest)
    v: velocity 0..1  fl: flag string  gr: grace-note midis  x: extra dict"""
    __slots__ = ('t', 'd', 'm', 'v', 'fl', 'gr', 'x')

    def __init__(self, t, d, m, v=0.8, fl='', gr=None, x=None):
        self.t, self.d, self.m, self.v, self.fl, self.gr, self.x = float(t), float(d), m, v, fl, gr, x or {}

    def copy(self, **kw):
        n = Note(self.t, self.d, self.m, self.v, self.fl, list(self.gr) if self.gr else None, dict(self.x))
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def __repr__(self):
        return "Note(%.2f,%.2f,%s,%.2f,%r)" % (self.t, self.d, name(self.m) if self.m is not None else '-', self.v, self.fl)


_SCALE = {1: 0, 2: 2, 3: 4, 4: 5, 5: 7, 6: 9, 7: 11}
_TOK = re.compile(r"^(\[[^\]]*\])?([#b]?)([0-7])([',]*)(?::([0-9./]+))?([~>!*@vtfwo^xs]*)$")
_DEG = re.compile(r"([#b]?)([1-7])([',]*)")


def _deg_midi(acc, deg, octs, tonic):
    m = tonic + _SCALE[int(deg)] + (1 if acc == '#' else (-1 if acc == 'b' else 0))
    return m + 12 * octs.count("'") - 12 * octs.count(",")


def _dur(s):
    if '/' in s:
        a, b = s.split('/')
        return float(a) / float(b)
    return float(s)


def jp(text, tonic='C4', t=0.0, v=0.8, dur=1.0):
    """Parse jianpu-like text.  Degree 1 = tonic ("宫"), e.g. tonic='C4':
    1=C4 2=D4 3=E4 5=G4 6=A4.  Token: [grace]acc deg octave :dur flags
      octave  ' up / , down        acc  # or b prefix (e.g. #4 = 变徵)
      :dur    beats (1.5, 1/3); the duration persists for following tokens
      0 rest, - extends the previous note by one beat, | is ignored
      flags   ~ slide/legato-in  > accent  ! staccato  * tremolo/撮
              @ harmonic  v vibrato+  t trill  f flutter  ^ scoop up
              w fall from above  o 打音  x 叠音  s open string (散音)
      grace   [5] or [65'] before the token"""
    tm = note(tonic) if isinstance(tonic, str) else tonic
    out = []
    cur = float(t)
    d = float(dur)
    for tok in text.split():
        if tok == '|':
            continue
        if tok == '-':
            if out:
                out[-1].d += 1.0
            cur += 1.0
            continue
        mt = _TOK.match(tok)
        if not mt:
            raise ValueError("bad jianpu token %r in %r" % (tok, text))
        grace, acc, deg, octs, ds, fl = mt.groups()
        if ds:
            d = _dur(ds)
        if deg == '0':
            out.append(Note(cur, d, None, 0.0, fl or ''))
        else:
            m = _deg_midi(acc, deg, octs, tm)
            gr = None
            if grace:
                gr = [_deg_midi(a, dg, o, tm) for a, dg, o in _DEG.findall(grace[1:-1])]
            out.append(Note(cur, d, m, v * (1.18 if '>' in fl else 1.0), fl or '', gr))
        cur += d
    return out


def shift(notes, beats=0.0, semis=0, vel=1.0):
    return [n.copy(t=n.t + beats, m=(n.m + semis if n.m is not None else None), v=n.v * vel,
                   gr=[g + semis for g in n.gr] if n.gr else None) for n in notes]


def end_beat(notes):
    return max(n.t + n.d for n in notes) if notes else 0.0


def pitches(notes):
    return [n.m for n in notes if n.m is not None]


# ============================================================== tempo

class Tempo:
    """bpm constant, or ramps=[(beat, bpm), ...] (linear bpm between points).
    offset: seconds added to every computed time (pre-roll for one-shots)."""

    def __init__(self, bpm, bpb=4, ramps=None, offset=0.0):
        self.bpm = float(bpm)
        self.bpb = bpb
        self.offset = float(offset)
        self.ramps = sorted(ramps) if ramps else None
        if self.ramps:
            pb = np.array([r[0] for r in self.ramps], float)
            pv = np.array([r[1] for r in self.ramps], float)
            step = 1.0 / 64.0
            grid = np.arange(0.0, pb[-1] + 1.0 + step, step)
            mid = grid[:-1] + step / 2.0
            bm = np.interp(mid, pb, pv)
            self._g = grid
            self._t = np.concatenate([[0.0], np.cumsum(60.0 / bm * step)])
            self._b0, self._b1 = float(pv[0]), float(pv[-1])

    def time(self, beat):
        if not self.ramps:
            if np.ndim(beat):
                return np.asarray(beat, float) * 60.0 / self.bpm + self.offset
            return float(beat) * 60.0 / self.bpm + self.offset
        b = np.asarray(beat, float)
        t = np.interp(b, self._g, self._t)
        t = np.where(b < 0, b * 60.0 / self._b0, t)
        t = np.where(b > self._g[-1], self._t[-1] + (b - self._g[-1]) * 60.0 / self._b1, t)
        t = t + self.offset
        return float(t) if np.ndim(beat) == 0 else t

    def b(self, bar, beat=0.0):
        """global beat of (1-based bar, 0-based beat)"""
        return (bar - 1) * self.bpb + beat

    def at(self, bar, beat=0.0):
        return self.time(self.b(bar, beat))

    def spb(self, beat=0.0):
        return self.time(beat + 0.5) - self.time(beat - 0.5)


# ============================================================== basic dsp

def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def _fit(a, n):
    a = np.asarray(a, float)
    if len(a) >= n:
        return a[:n]
    return np.concatenate([a, np.full(n - len(a), a[-1] if len(a) else 0.0)])


def curve(points, n, shape='smooth'):
    """Breakpoint curve [(t_sec, value), ...] sampled for n samples."""
    t = np.arange(n) / SR
    pts = sorted(points, key=lambda p: p[0])
    tp = np.array([p[0] for p in pts], float)
    vp = np.array([p[1] for p in pts], float)
    if len(pts) == 1:
        return np.full(n, vp[0])
    if shape == 'linear':
        return np.interp(t, tp, vp)
    idx = np.clip(np.searchsorted(tp, t, side='right') - 1, 0, len(tp) - 2)
    t0 = tp[idx]
    t1 = tp[idx + 1]
    u = smoothstep((t - t0) / np.maximum(t1 - t0, 1e-9))
    v = vp[idx] + (vp[idx + 1] - vp[idx]) * u
    v = np.where(t <= tp[0], vp[0], v)
    return np.where(t >= tp[-1], vp[-1], v)


def smooth_noise(n, rate_hz, rng=None):
    """Smooth random curve with ~unit std, wandering at about rate_hz."""
    rng = rng or _rng
    k = max(4, int(n / SR * rate_hz) + 4)
    pts = rng.standard_normal(k)
    x = np.linspace(1.0, k - 3.0, n)
    i = np.floor(x).astype(np.int64)
    f = x - i
    p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[np.minimum(i + 2, k - 1)]
    return p1 + 0.5 * f * (p2 - p0 + f * (2 * p0 - 5 * p1 + 4 * p2 - p3 + f * (3 * (p1 - p2) + p3 - p0)))


def moving_avg(x, w, circular=False):
    w = int(w)
    if w <= 1:
        return np.array(x, float)
    x = np.asarray(x, float)
    h = w // 2
    if circular:
        xp = np.concatenate([x[-h - 1:], x, x[:w]])
        off = h + 1
    else:
        xp = np.concatenate([np.full(h + 1, x[0]), x, np.full(w, x[-1])])
        off = h + 1
    cs = np.concatenate([[0.0], np.cumsum(xp)])
    i = np.arange(len(x)) + off - h
    return (cs[i + w] - cs[i]) / w


def fade(sig, t_in=0.0, t_out=0.0):
    n = len(sig)
    a = min(n, ns(t_in))
    b = min(n, ns(t_out))
    if a > 1:
        sig[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    if b > 1:
        sig[n - b:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b))
    return sig


def exp_env(n, t60):
    return np.power(10.0, -3.0 * np.arange(n) / SR / max(t60, 1e-4))


def _interp_cubic(y, pos):
    i = np.floor(pos).astype(np.int64)
    f = pos - i
    y0, y1, y2, y3 = y[i - 1], y[i], y[i + 1], y[i + 2]
    return y1 + 0.5 * f * (y2 - y0 + f * (2.0 * y0 - 5.0 * y1 + 4.0 * y2 - y3 + f * (3.0 * (y1 - y2) + y3 - y0)))


# ------------------------------------------------------------ filters

def biquad(kind, f0, q=0.7071, gain_db=0.0):
    A = 10.0 ** (gain_db / 40.0)
    w0 = TAU * min(max(f0, 1.0), SR * 0.49) / SR
    cw, sw = math.cos(w0), math.sin(w0)
    al = sw / (2.0 * q)
    if kind == 'lp':
        b = ((1 - cw) / 2, 1 - cw, (1 - cw) / 2); a = (1 + al, -2 * cw, 1 - al)
    elif kind == 'hp':
        b = ((1 + cw) / 2, -(1 + cw), (1 + cw) / 2); a = (1 + al, -2 * cw, 1 - al)
    elif kind == 'bp':
        b = (al, 0.0, -al); a = (1 + al, -2 * cw, 1 - al)
    elif kind == 'notch':
        b = (1.0, -2 * cw, 1.0); a = (1 + al, -2 * cw, 1 - al)
    elif kind == 'peak':
        b = (1 + al * A, -2 * cw, 1 - al * A); a = (1 + al / A, -2 * cw, 1 - al / A)
    elif kind in ('ls', 'hs'):
        sa = 2.0 * math.sqrt(A) * al
        if kind == 'ls':
            b = (A * ((A + 1) - (A - 1) * cw + sa), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sa))
            a = ((A + 1) + (A - 1) * cw + sa, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sa)
        else:
            b = (A * ((A + 1) + (A - 1) * cw + sa), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sa))
            a = ((A + 1) - (A - 1) * cw + sa, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - sa)
    else:
        raise ValueError(kind)
    return b, a


def biquad_resp(ba, freqs):
    (b0, b1, b2), (a0, a1, a2) = ba
    z = np.exp(-1j * TAU * freqs / SR)
    return (b0 + b1 * z + b2 * z * z) / (a0 + a1 * z + a2 * z * z)


def eq_resp(spec, freqs):
    """spec: list of tuples
      ('hp'|'lp', f, q)  ('hp2'|'lp2', f) = 4th order  ('peak', f, q, db)
      ('ls'|'hs', f, q, db)  ('bp', f, q)  ('notch', f, q)  ('gain', db)"""
    H = np.ones(len(freqs), complex)
    for it in spec:
        k = it[0]
        if k == 'gain':
            H *= dbl(it[1])
        elif k in ('hp2', 'lp2'):
            for q in (0.5412, 1.3066):
                H *= biquad_resp(biquad(k[:2], it[1], q), freqs)
        elif k in ('hp', 'lp', 'bp', 'notch'):
            H *= biquad_resp(biquad(k, it[1], it[2] if len(it) > 2 else 0.7071), freqs)
        else:
            H *= biquad_resp(biquad(k, it[1], it[2], it[3]), freqs)
    return H


def _fold(y, n):
    out = y[..., :n].copy()
    k = n
    while k < y.shape[-1]:
        m = min(n, y.shape[-1] - k)
        out[..., :m] += y[..., k:k + m]
        k += m
    return out


def apply_eq(x, spec, circular=False, pad=1.0):
    x = np.asarray(x, float)
    n = x.shape[-1]
    nfft = next_pow2(n + ns(pad))
    X = np.fft.rfft(x, nfft, axis=-1)
    X *= eq_resp(spec, np.fft.rfftfreq(nfft, 1.0 / SR))
    y = np.fft.irfft(X, nfft, axis=-1)
    return _fold(y, n) if circular else y[..., :n]


def convolve(x, h, circular=False):
    """FFT convolution along the last axis.  x (n,) or (2,n); h (L,) or (2,L)."""
    x = np.asarray(x, float)
    h = np.asarray(h, float)
    n = x.shape[-1]
    nfft = next_pow2(n + h.shape[-1])
    if x.ndim == 2 and h.ndim == 2:
        y = np.empty((2, nfft))
        for c in range(2):
            y[c] = np.fft.irfft(np.fft.rfft(x[c], nfft) * np.fft.rfft(h[c], nfft), nfft)
    else:
        Hf = np.fft.rfft(h, nfft)
        y = np.fft.irfft(np.fft.rfft(x, nfft, axis=-1) * Hf, nfft, axis=-1)
    return _fold(y, n) if circular else y[..., :n]


def band_mask(freqs, lo, hi, soft=0.25):
    """Smooth band-pass magnitude (log-frequency raised-cosine edges, `soft` octaves)."""
    lf = np.log2(np.maximum(freqs, 1.0))
    m = np.ones(len(freqs))
    if lo > 0:
        m *= smoothstep((lf - (math.log2(lo) - soft)) / (2 * soft))
    if hi < SR / 2:
        m *= 1.0 - smoothstep((lf - (math.log2(hi) - soft)) / (2 * soft))
    return m


def band_noise(n, lo, hi, rng=None, soft=0.25):
    """Unit-RMS band-limited gaussian noise."""
    rng = rng or _rng
    n = int(n)
    if n < 4:
        return np.zeros(max(n, 0))
    nfft = next_pow2(n)
    X = np.fft.rfft(rng.standard_normal(nfft))
    X *= band_mask(np.fft.rfftfreq(nfft, 1.0 / SR), lo, hi, soft)
    y = np.fft.irfft(X, nfft)[:n]
    s = np.sqrt(np.mean(y * y))
    return y / s if s > 0 else y


# ------------------------------------------------------------ dynamics

def sliding_max(a, w):
    """max over [i, i+w) for every i (edge padded)."""
    n = len(a)
    w = int(w)
    if w <= 1:
        return a.copy()
    pad = (-(n + w)) % w
    ap = np.concatenate([a, np.full(w + pad, a[-1])])
    blocks = ap.reshape(-1, w)
    pre = np.maximum.accumulate(blocks, axis=1).ravel()
    suf = np.maximum.accumulate(blocks[:, ::-1], axis=1)[:, ::-1].ravel()
    return np.maximum(suf[:n], pre[w - 1:w - 1 + n])


def limiter(x, ceiling_db=-1.0, attack=0.012, hold=0.05, circular=False):
    """Look-ahead brick-wall limiter (stereo linked). Gain never exceeds the
    requirement at any sample: sliding minimum followed by a box average."""
    c = dbl(ceiling_db)
    pk = np.max(np.abs(x), axis=0)
    req = np.minimum(1.0, c / np.maximum(pk, 1e-12))
    A = max(2, ns(attack))
    H = max(1, ns(hold))
    pad = H + 2 * A + 8
    if circular:
        r = np.concatenate([req[-pad:], req, req[:pad]])
    else:
        r = np.concatenate([np.ones(pad), req, np.ones(pad)])
    wmin = H + 2 * A + 1
    sm = -sliding_max(-r, wmin)            # sm[i] = min r[i .. i+wmin-1]
    a2 = A // 2
    idx = np.arange(len(req)) + pad
    lo = idx - a2 - H - A
    hi = idx + a2 - H - A
    cs = np.concatenate([[0.0], np.cumsum(sm)])
    g = (cs[hi + 1] - cs[lo]) / (hi - lo + 1)
    return np.clip(x * g, -c, c), g


def compress(x, thresh_db=-20.0, ratio=2.0, window=0.06, smooth=0.12, makeup_db=0.0, circular=False):
    """Gentle RMS compressor (stereo linked, zero-latency offline smoothing)."""
    p = np.mean(x * x, axis=0)
    rms = np.sqrt(moving_avg(p, ns(window), circular) + 1e-12)
    lvl = 20.0 * np.log10(rms + 1e-9)
    gr = np.maximum(0.0, lvl - thresh_db) * (1.0 - 1.0 / ratio)
    gr = moving_avg(gr, ns(smooth), circular)
    return x * dbl(makeup_db - gr)


def widen(x, amount):
    m = (x[0] + x[1]) * 0.5
    s = (x[0] - x[1]) * 0.5 * (1.0 + amount)
    return np.stack([m + s, m - s])


def k_weight_resp(freqs):
    hs = biquad('hs', 1681.974450955533, 0.7071752369554196, 3.999843853973347)
    hp = biquad('hp', 38.13547087602444, 0.5003270373238773)
    return biquad_resp(hs, freqs) * biquad_resp(hp, freqs)


def lufs(x):
    """Gated integrated loudness (BS.1770 style) of a (2, n) signal."""
    x = np.atleast_2d(x)
    n = x.shape[-1]
    nfft = next_pow2(n)
    y = np.fft.irfft(np.fft.rfft(x, nfft, axis=-1) * k_weight_resp(np.fft.rfftfreq(nfft, 1.0 / SR)), nfft, axis=-1)[:, :n]
    blk, hop = ns(0.4), ns(0.1)
    if n <= blk:
        return -70.0
    cs = np.concatenate([np.zeros((y.shape[0], 1)), np.cumsum(y * y, axis=1)], axis=1)
    st = np.arange(0, n - blk, hop)
    z = ((cs[:, st + blk] - cs[:, st]) / blk).sum(axis=0)
    lb = -0.691 + 10.0 * np.log10(z + 1e-20)
    keep = lb > -70.0
    if not keep.any():
        return -70.0
    rel = -0.691 + 10.0 * np.log10(z[keep].mean()) - 10.0
    keep &= lb > rel
    return float(-0.691 + 10.0 * np.log10(z[keep].mean()))


# ============================================================== plucked strings

def _excite(N, kind, pos, harm_cut, rng):
    p = int(round(float(np.clip(pos, 0.02, 0.5)) * N))
    p = min(max(p, 1), N - 1)
    i = np.arange(N, dtype=np.float64)
    if kind == 'pluck':
        e = np.where(i < p, i / p, (N - i) / (N - p))
        e = e - e.mean() + rng.standard_normal(N) * 0.10
    elif kind == 'pick':
        e = rng.standard_normal(N)
        e = e - np.roll(e, p)
    else:  # strike (stick / hammer)
        w = max(1.0, N * 0.018)
        d = (i - p + N / 2.0) % N - N / 2.0
        e = np.exp(-0.5 * (d / w) ** 2)
        e = e - np.roll(e, max(1, p // 2)) + rng.standard_normal(N) * 0.05
    E = np.fft.rfft(e)
    k = np.arange(len(E))
    E *= 1.0 / (1.0 + (k / max(harm_cut, 0.6)) ** 2)
    E[0] = 0.0
    e = np.fft.irfft(E, N)
    pk = np.max(np.abs(e))
    return e / pk if pk > 0 else e


def ks(f0, dur, t60=3.0, t60_hi=0.8, kind='pluck', pos=0.13, cut_hz=3000.0, bend=None,
       restrikes=None, restrike_damp=0.45, rng=None):
    """Vectorised Karplus-Strong string.
    t60      decay (s) of the fundamental      t60_hi  decay (s) of 2 kHz partials
    kind     'pluck' (finger), 'pick' (plectrum / nail), 'strike' (stick)
    cut_hz   brightness of the excitation       bend    semitone offsets per sample
    restrikes [(t_sec, amp)] re-excite the same string (tremolo / 摇指 / 轮指)"""
    rng = rng or _rng
    f0 = float(f0)
    n_out = max(4, ns(dur))
    w2k = TAU * 2000.0 / SR
    extra = max(0.0, 6.9078 / max(t60_hi, 1e-3) - 6.9078 / max(t60, 1e-3))
    sig = math.sqrt(max(2.0 * extra / (f0 * w2k * w2k), 1e-6))
    h = max(1, int(math.ceil(3.0 * sig)))
    taps = np.exp(-0.5 * (np.arange(-h, h + 1) / max(sig, 1e-3)) ** 2)
    taps /= taps.sum()
    N = max(8, int(math.floor(SR / f0)) - h)
    f_ks = SR / (N + h)
    base = f0 / f_ks
    if bend is None:
        posr = np.arange(n_out) * base
    else:
        b = _fit(bend, n_out)
        rate = base * np.power(2.0, b / 12.0)
        posr = np.concatenate(([0.0], np.cumsum(rate[:-1])))
    off = 2 * h + 2
    total = int(posr[-1]) + off + 8
    y = np.zeros(total + N)
    harm_cut = cut_hz / f0
    y[off:off + N] = _excite(N, kind, pos, harm_cut, rng)
    g = 10.0 ** (-3.0 / (max(t60, 0.02) * f_ks))
    ev = []
    if restrikes:
        for te, amp in restrikes:
            idx = ns(te)
            if 0 < idx < n_out:
                ev.append((int(posr[idx]) + off, amp))
        ev.sort()
    ei = 0
    s = off + N
    L_total = len(y)
    nt = len(taps)
    while s < L_total:
        e = min(s + N, L_total)
        L = e - s
        b0 = s - N - 2 * h
        blk = taps[0] * y[b0:b0 + L]
        for j in range(1, nt):
            blk += taps[j] * y[b0 + j:b0 + j + L]
        blk *= g
        while ei < len(ev) and ev[ei][0] <= s:
            blk *= restrike_damp
            ex = _excite(N, kind, pos * rng.uniform(0.85, 1.15), harm_cut * rng.uniform(0.8, 1.25), rng)
            blk += ev[ei][1] * ex[:L]
            ei += 1
        y[s:e] = blk
        s = e
    return _interp_cubic(y, posr + off)


def body_ir(modes, length=0.3, direct=1.0):
    """Modal body impulse response: modes [(freq, Q, peak_gain), ...]."""
    n = ns(length)
    t = np.arange(n) / SR
    ir = np.zeros(n)
    ir[0] = direct
    for f, q, a in modes:
        tau = q / (np.pi * f)
        ir += (2.0 * a / (tau * SR)) * np.exp(-t / tau) * np.sin(TAU * f * t)
    return ir


GUQIN_BODY = [(96, 7, 1.3), (162, 9, 1.0), (232, 11, 0.8), (338, 12, 0.6), (515, 14, 0.42),
              (770, 15, 0.3), (1140, 18, 0.18), (1720, 20, 0.1)]
ZHENG_BODY = [(118, 9, 0.8), (226, 11, 0.7), (408, 13, 0.6), (688, 15, 0.5), (1046, 17, 0.38),
              (1790, 20, 0.28), (2880, 24, 0.16)]
ZHU_BODY = [(146, 8, 0.9), (298, 10, 0.85), (474, 12, 0.65), (752, 14, 0.5), (1190, 16, 0.34), (1880, 18, 0.2)]
PIPA_BODY = [(188, 10, 0.7), (396, 12, 0.6), (648, 14, 0.52), (1004, 16, 0.45), (1590, 18, 0.3), (2610, 22, 0.2)]
RUAN_BODY = [(104, 8, 1.0), (208, 10, 0.7), (376, 12, 0.5), (618, 14, 0.35), (1010, 16, 0.2)]

# equalisers for stems
EQ_GUQIN = [('hp', 55, 0.7), ('peak', 2600, 1.0, -2.5), ('lp', 7500, 0.6)]
EQ_ZHENG = [('hp', 80, 0.7), ('peak', 3200, 1.2, 1.5), ('lp', 11000, 0.6)]
EQ_ZHU = [('hp', 90, 0.7), ('peak', 1150, 1.4, 2.0), ('peak', 3000, 1.5, -2.0), ('lp', 8000, 0.6)]
EQ_PIPA = [('hp', 110, 0.7), ('peak', 2200, 1.3, 1.5), ('lp', 10000, 0.6)]
EQ_RUAN = [('hp', 45, 0.7), ('lp', 4000, 0.6)]
EQ_XIAO = [('hp', 220, 0.7), ('peak', 1400, 0.9, 1.0), ('lp', 6500, 0.6)]
EQ_DIZI = [('hp', 300, 0.7), ('peak', 3600, 1.6, 3.5), ('peak', 6200, 2.0, 1.5), ('lp', 12000, 0.6)]
EQ_ERHU = [('hp2', 170), ('peak', 780, 1.4, 7.0), ('peak', 1650, 2.2, 3.5), ('peak', 2750, 2.5, 4.5),
           ('peak', 4300, 3.0, 1.5), ('peak', 1150, 3.0, -3.0), ('lp2', 6500)]
EQ_ZHONGHU = [('hp2', 90), ('peak', 520, 1.3, 6.0), ('peak', 1150, 2.0, 3.0), ('peak', 2200, 2.5, 3.0),
              ('peak', 800, 3.0, -2.5), ('lp2', 4800)]
EQ_CHOIR = [('hp2', 110), ('peak', 720, 3.5, 11.0), ('peak', 1150, 4.0, 8.0), ('peak', 2600, 5.0, 6.0),
            ('peak', 3300, 5.0, 4.0), ('peak', 450, 2.0, -4.0), ('lp2', 5200)]
EQ_LOWSTR = [('hp2', 40), ('peak', 260, 1.2, 3.0), ('peak', 560, 1.8, 2.0), ('peak', 1100, 2.0, 1.0), ('lp2', 2600)]


def _attack_noise(n, lo, hi, amp, decay, rng):
    nz = band_noise(n, lo, hi, rng)
    return nz * np.exp(-np.arange(n) / max(1.0, decay * SR)) * amp


def guqin(m, dur, vel=0.8, bend=None, open_str=False, rng=None, friction=True):
    """Stopped (按音) or open (散音) guqin note; bend = semitone offsets."""
    rng = rng or _rng
    f0 = float(hz(m))
    low = float(np.clip(math.log2(440.0 / f0) / 2.0, 0.0, 1.2))
    t60 = (3.0 + 4.6 * low) * (1.4 if open_str else 1.0)
    t60_hi = (0.5 + 0.35 * vel) * (1.25 if open_str else 1.0)
    cut = 1300 + 2600 * vel ** 1.5
    sig = ks(f0, dur, t60, t60_hi, 'pluck', pos=rng.uniform(0.09, 0.13), cut_hz=cut, bend=bend, rng=rng)
    n = len(sig)
    a = min(n, ns(0.014))
    sig[:a] += _attack_noise(a, 1400, 6500, 0.05 * vel, 0.003, rng)
    if friction and bend is not None:
        b = _fit(bend, n)
        speed = np.abs(np.diff(b, prepend=b[0])) * SR
        env = moving_avg(np.clip(speed / 22.0, 0.0, 1.0), ns(0.012))
        if env.max() > 0.02:
            dec = np.exp(-np.arange(n) / SR / (t60 / 6.9))
            sig += band_noise(n, 800, 4200, rng) * env * dec * 0.06 * vel
    fade(sig, 0.0, min(0.06, dur * 0.3))
    return sig * vel


def guqin_harm(m, dur, vel=0.7, rng=None):
    """Guqin harmonic 泛音: glassy, almost pure, long decay."""
    rng = rng or _rng
    f0 = float(hz(m))
    n = max(4, ns(dur))
    t = np.arange(n) / SR
    base = float(np.clip(4.2 * (660.0 / f0) ** 0.35, 2.2, 7.0))
    out = np.zeros(n)
    for k, a, ts in ((1, 1.0, 1.0), (2, 0.11, 0.42), (3, 0.045, 0.28), (4, 0.018, 0.18)):
        f = f0 * k * (1 + 0.0004 * k * k)
        if f > 15000:
            break
        env = np.exp(-6.9078 * t / (base * ts))
        out += a * env * np.sin(TAU * f * t + rng.uniform(0, TAU))
        if k == 1:
            out += 0.16 * env * np.sin(TAU * (f + rng.uniform(0.4, 1.1)) * t + rng.uniform(0, TAU))
    out *= 1.0 - np.exp(-t / 0.0025)
    a = min(n, ns(0.006))
    out[:a] += _attack_noise(a, 2500, 9000, 0.035, 0.0012, rng)
    fade(out, 0.0, min(0.1, dur * 0.3))
    return out * vel


def zheng(m, dur, vel=0.8, bend=None, rng=None, restrikes=None):
    rng = rng or _rng
    f0 = float(hz(m))
    low = float(np.clip(math.log2(880.0 / f0) / 3.0, 0.0, 1.2))
    t60 = 2.0 + 4.2 * low
    sig = ks(f0, dur, t60, 1.2 + 1.2 * vel, 'pick', pos=rng.uniform(0.07, 0.11),
             cut_hz=2500 + 6000 * vel ** 1.3, bend=bend, restrikes=restrikes, restrike_damp=0.55, rng=rng)
    a = min(len(sig), ns(0.006))
    sig[:a] += _attack_noise(a, 2500, 9000, 0.06 * vel, 0.0015, rng)
    fade(sig, 0.0, min(0.05, dur * 0.3))
    return sig * vel


def zhu(m, dur, vel=0.8, bend=None, rng=None, restrikes=None):
    """筑: zither struck with a bamboo stick - sharp, plaintive."""
    rng = rng or _rng
    f0 = float(hz(m))
    low = float(np.clip(math.log2(880.0 / f0) / 3.0, 0.0, 1.2))
    t60 = 1.8 + 2.6 * low
    sig = ks(f0, dur, t60, 0.55 + 0.4 * vel, 'strike', pos=rng.uniform(0.12, 0.17),
             cut_hz=1800 + 4200 * vel ** 1.2, bend=bend, restrikes=restrikes, restrike_damp=0.5, rng=rng)
    n = len(sig)
    a = min(n, ns(0.03))
    tt = np.arange(a) / SR
    click = (np.sin(TAU * 1850 * tt) * 0.6 + np.sin(TAU * 3120 * tt) * 0.3) * np.exp(-tt / 0.006)
    sig[:a] += (click + _attack_noise(a, 1200, 5000, 0.7, 0.002, rng)) * 0.09 * vel
    fade(sig, 0.0, min(0.05, dur * 0.3))
    return sig * vel


def pipa(m, dur, vel=0.8, bend=None, rng=None, restrikes=None):
    rng = rng or _rng
    f0 = float(hz(m))
    low = float(np.clip(math.log2(880.0 / f0) / 3.0, 0.0, 1.2))
    t60 = 0.9 + 1.4 * low
    sig = ks(f0, dur, t60, 0.45 + 0.35 * vel, 'pick', pos=rng.uniform(0.10, 0.16),
             cut_hz=2600 + 5200 * vel ** 1.2, bend=bend, restrikes=restrikes, restrike_damp=0.5, rng=rng)
    a = min(len(sig), ns(0.005))
    sig[:a] += _attack_noise(a, 2000, 8000, 0.08 * vel, 0.0012, rng)
    fade(sig, 0.0, min(0.04, dur * 0.3))
    return sig * vel


def ruan(m, dur, vel=0.8, bend=None, rng=None):
    rng = rng or _rng
    f0 = float(hz(m))
    sig = ks(f0, dur, 2.6, 0.5, 'pluck', pos=rng.uniform(0.15, 0.2), cut_hz=900 + 1800 * vel,
             bend=bend, rng=rng)
    fade(sig, 0.0, min(0.05, dur * 0.3))
    return sig * vel


_PLUCK = {'guqin': guqin, 'zheng': zheng, 'zhu': zhu, 'pipa': pipa, 'ruan': ruan}
_TREM_RATE = {'zheng': 13.5, 'pipa': 16.0, 'zhu': 10.5, 'guqin': 9.0, 'ruan': 9.0}


def tremolo(inst, m, dur, vel=0.8, rate=None, swell=None, bend=None, ring=0.9, rng=None):
    """Tremolo (摇指 / 轮指): one string re-struck at `rate` Hz for `dur` s.
    swell: optional (start_level, peak_level, end_level) dynamics."""
    rng = rng or _rng
    rate = rate or _TREM_RATE.get(inst, 12.0)
    total = dur + ring
    k = max(1, int(dur * rate))
    times = np.arange(k) / rate + rng.normal(0, 0.006, k)
    times[0] = 0.0
    if swell is None:
        swell = (0.75, 1.0, 0.8)
    u = np.linspace(0, 1, k)
    lv = np.where(u < 0.5, swell[0] + (swell[1] - swell[0]) * smoothstep(u * 2),
                  swell[1] + (swell[2] - swell[1]) * smoothstep(u * 2 - 1))
    pattern = np.where(np.arange(k) % 2 == 0, 1.0, 0.82)
    if inst == 'pipa':
        pattern = np.tile([0.8, 0.72, 0.76, 0.7, 1.0], k // 5 + 1)[:k]
    amps = lv * pattern * rng.uniform(0.9, 1.08, k)
    rs = [(float(times[i]), float(amps[i] / max(amps[0], 1e-3))) for i in range(1, k)]
    fn = _PLUCK[inst]
    return fn(m, total, vel * amps[0], bend=bend, rng=rng, restrikes=rs) if inst != 'guqin' else \
        fn(m, total, vel * amps[0], bend=bend, rng=rng)


def pluck_line(notes, tempo, inst='zheng', vel=1.0, ring=None, rng=None, jitter=0.006, trem_rate=None):
    """Render plucked notes.  Flags: '~' slide from the previous note on the
    same string (no re-pluck), '*' tremolo (guqin: 撮 octave dyad), '@' guqin
    harmonic, 'v' vibrato (吟猱/揉弦), '^' slide up into the note, 'w' fall
    into the note from above, 's' open string.  note.x['bend'] = [(t, semis)]
    adds a custom bend (relative to the note start)."""
    rng = rng or _rng
    fn = _PLUCK[inst]
    ring_default = {'guqin': 2.2, 'zheng': 1.6, 'zhu': 1.2, 'pipa': 0.7, 'ruan': 1.0}[inst]
    ring = ring_default if ring is None else ring
    seq = [n for n in notes if n.m is not None]
    events = []
    i = 0
    while i < len(seq):
        nt = seq[i]
        group = [nt]
        j = i + 1
        while j < len(seq) and '~' in seq[j].fl and '@' not in nt.fl and '*' not in nt.fl:
            group.append(seq[j])
            j += 1
        t0 = tempo.time(nt.t) + float(rng.normal(0, jitter))
        t_end = tempo.time(group[-1].t + group[-1].d)
        hold = max(0.05, t_end - t0)
        if '@' in nt.fl and inst == 'guqin':
            events.append((t0, guqin_harm(nt.m, hold + ring + 1.5, nt.v * vel, rng)))
            i = j
            continue
        if '*' in nt.fl and inst != 'guqin':
            sw = nt.x.get('swell')
            events.append((t0, tremolo(inst, nt.m, hold, nt.v * vel, rate=trem_rate, swell=sw,
                                       ring=ring * 0.8, rng=rng, bend=_note_bend(nt, hold + ring, rng))))
            i = j
            continue
        dur = hold + ring
        n = ns(dur)
        pts = []
        if '^' in nt.fl:
            pts += [(0.0, -2.0), (0.13, 0.0)]
        elif 'w' in nt.fl:
            pts += [(0.0, 1.6), (0.15, 0.0)]
        else:
            pts += [(0.0, 0.0)]
        for g in group[1:]:
            tg = tempo.time(g.t) - t0
            span = tempo.time(g.t) - tempo.time(group[0].t)
            sl = min(0.17, 0.5 * max(span, 0.05))
            prev = pts[-1][1]
            pts.append((max(pts[-1][0] + 0.005, tg - sl * 0.75), prev))
            pts.append((tg + sl * 0.25, float(g.m - nt.m)))
        if 'bend' in nt.x:
            pts = [(0.0, 0.0)] + [(float(a), float(b)) for a, b in nt.x['bend']]
        moving = len(pts) > 1
        bend = curve(pts, n) if moving else np.zeros(n)
        vib = np.zeros(n)
        for g in group:
            if 'v' in g.fl:
                ts = tempo.time(g.t) - t0
                te = tempo.time(g.t + g.d) - t0 + 0.4
                a, b = ns(max(ts, 0)), min(n, ns(te))
                if b > a:
                    seg = vibrato(b - a, rate=4.2 if inst == 'guqin' else 5.5,
                                  depth=0.28 if inst == 'guqin' else 0.22, delay=0.12, ramp=0.25, rng=rng)
                    seg *= 1.0 - smoothstep((np.arange(b - a) - (b - a - ns(0.35))) / max(1, ns(0.35)))
                    vib[a:b] += seg
                    moving = True
        bend = bend + vib
        if inst == 'guqin':
            sig = guqin(nt.m, dur, nt.v * vel, bend=bend if moving else None, open_str='s' in nt.fl, rng=rng)
            if '*' in nt.fl:
                sig = sig + 0.55 * guqin(nt.m - 12, dur, nt.v * vel, open_str=True, rng=rng)
        else:
            sig = fn(nt.m, dur, nt.v * vel, bend=bend if moving else None, rng=rng)
        events.append((t0, sig))
        i = j
    return events


def _note_bend(nt, dur, rng):
    if 'bend' not in nt.x:
        return None
    return curve([(0.0, 0.0)] + [(float(a), float(b)) for a, b in nt.x['bend']], ns(dur))


def strum(inst, ms, t, vel=0.8, spread=0.014, dur=1.2, up=False, rng=None):
    """扫弦: strings plucked in quick succession (low->high, or high->low if up)."""
    rng = rng or _rng
    seq = list(ms)[::-1] if up else list(ms)
    ev = []
    for k, m in enumerate(seq):
        ev.append((t + k * spread + float(rng.normal(0, 0.002)),
                   _PLUCK[inst](m, dur, vel * (0.85 + 0.15 * (k == len(seq) - 1)), rng=rng)))
    return ev


def vibrato(n, rate=5.0, depth=0.2, delay=0.3, ramp=0.4, drift=0.08, rng=None):
    rng = rng or _rng
    t = np.arange(n) / SR
    r = rate * (1.0 + drift * smooth_noise(n, 0.8, rng))
    ph = TAU * np.cumsum(r) / SR + rng.uniform(0, TAU)
    return smoothstep((t - delay) / max(ramp, 1e-3)) * depth * np.sin(ph)


# ============================================================== melodic lines (breath / bow)

_WT = {}


def _table(K, slope, T=4096):
    key = (K, round(slope, 3))
    if key not in _WT:
        j = np.arange(T) / T
        tb = np.zeros(T)
        for k in range(1, K + 1):
            tb += np.sin(TAU * k * j) / k ** slope
        tb /= np.max(np.abs(tb))
        _WT[key] = np.concatenate([tb, tb[:2]])
    return _WT[key]


def wt_osc(phase, table):
    T = len(table) - 2
    x = (phase / TAU) % 1.0 * T
    i = x.astype(np.int64)
    f = x - i
    return table[i] * (1.0 - f) + table[i + 1] * f


LINE = {
    'xiao': dict(src='flute', h=[1.0, 0.11, 0.075, 0.03, 0.014, 0.007], bexp=0.9, breath=0.10,
                 hiss=0.035, hiss_lo=700, hiss_hi=5500, lp_breath=110, vib_rate=4.9, vib_depth=0.13,
                 vib_delay=0.3, glide=0.055, slide=0.22, attack=0.08, release=0.22, scoop=0.22,
                 chiff=0.02, tongue=False, fall=0.35, dip=0.6, jitter=0.025),
    'dizi': dict(src='flute', h=[1.0, 0.45, 0.32, 0.22, 0.17, 0.13, 0.10, 0.075, 0.055, 0.04, 0.03, 0.022],
                 bexp=1.2, breath=0.045, hiss=0.022, hiss_lo=2200, hiss_hi=9500, lp_breath=160,
                 vib_rate=5.8, vib_depth=0.17, vib_delay=0.22, glide=0.03, slide=0.16, attack=0.035,
                 release=0.13, scoop=0.15, chiff=0.05, tongue=True, fall=0.5, dip=0.75, jitter=0.02),
    'erhu': dict(src='bow', bright=1.0, dark=1.7, K=56, noise=0.010, chg_noise=0.035, vib_rate=6.0,
                 vib_depth=0.27, vib_delay=0.12, glide=0.06, slide=0.21, attack=0.09, release=0.28,
                 scoop=0.10, fall=0.3, tongue=True, dip=0.35, chiff=0.0, jitter=0.03),
    'zhonghu': dict(src='bow', bright=1.1, dark=1.9, K=48, noise=0.008, chg_noise=0.03, vib_rate=5.4,
                    vib_depth=0.2, vib_delay=0.15, glide=0.07, slide=0.24, attack=0.12, release=0.35,
                    scoop=0.08, fall=0.2, tongue=True, dip=0.3, chiff=0.0, jitter=0.03),
}


def line(notes, tempo, kind='xiao', vel=1.0, rng=None, tongue=None, gap=0.07, **over):
    """Continuous melodic phrases for winds (xiao, dizi) and bowed strings
    (erhu, zhonghu).  Returns [(t0, signal), ...] - one entry per phrase.
    Phrases break at rests or gaps > `gap` seconds."""
    P = dict(LINE[kind])
    P.update(over)
    rng = rng or _rng
    tongue = P['tongue'] if tongue is None else tongue
    phrases, cur, last_end = [], [], None
    for nt in notes:
        if nt.m is None:
            if cur:
                phrases.append(cur)
            cur, last_end = [], None
            continue
        ts = tempo.time(nt.t)
        if cur and ts - last_end > gap:
            phrases.append(cur)
            cur = []
        cur.append(nt)
        last_end = tempo.time(nt.t + nt.d)
    if cur:
        phrases.append(cur)
    return [_phrase(ph, tempo, P, tongue, vel, rng) for ph in phrases]


def _phrase(ph, tempo, P, tongue, vel, rng):
    segs = []  # [ts, te, m, v, fl, tongued]
    for k, nt in enumerate(ph):
        ts, te = tempo.time(nt.t), tempo.time(nt.t + nt.d)
        tg = (k == 0) or tongue or ('>' in nt.fl) or ('!' in nt.fl)
        if '~' in nt.fl:
            tg = False
        if nt.gr:
            gl = min(0.075 if len(nt.gr) == 1 else 0.05, 0.3 * (te - ts))
            g0 = ts - gl * len(nt.gr)
            if segs and segs[-1][1] > g0:
                segs[-1][1] = max(segs[-1][0] + 0.03, g0)
            for gi, gm in enumerate(nt.gr):
                segs.append([g0 + gi * gl, g0 + (gi + 1) * gl, gm, nt.v * 0.92, 'g', tg and gi == 0])
            tg = False
        segs.append([ts, te, nt.m, nt.v, nt.fl, tg])
    t0 = segs[0][0] - 0.06
    t_last = segs[-1][1]
    t1 = t_last + P['release'] + 0.05
    n = ns(t1 - t0)
    t = np.arange(n) / SR + t0
    pitch = np.full(n, float(segs[0][2]))
    level = np.zeros(n)
    vibd = np.zeros(n)
    hiss_boost = np.zeros(n)
    trem = np.ones(n)
    onsets = []
    idx = [(max(0, ns(s[0] - t0)), min(n, ns(s[1] - t0))) for s in segs]
    for (a, b), s in zip(idx, segs):
        if b <= a:
            continue
        ts, te, m, v, fl, tg = s
        lv = (0.25 + 0.75 * v) * vel
        L = b - a
        u = np.linspace(0, 1, L)
        shape = np.ones(L)
        if te - ts > 0.5 and fl != 'g':
            shape = 0.84 + 0.16 * np.sin(np.pi * u) ** 0.8
        if '>' in fl:
            shape *= 1.0 + 0.35 * np.exp(-(t[a:b] - ts) / 0.12)
        if '!' in fl:
            shape *= 1.0 - 0.94 * smoothstep((t[a:b] - (ts + 0.45 * (te - ts))) / 0.03)
        pitch[a:b] = m
        level[a:b] = lv * shape
        if te - ts > 0.38 and fl != 'g':
            dd = P['vib_depth'] * (1.8 if 'v' in fl else 1.0)
            vibd[a:b] = dd * smoothstep((t[a:b] - ts - P['vib_delay']) / 0.35) * \
                (1.0 - smoothstep((t[a:b] - (te - 0.09)) / 0.08))
        if tg:
            onsets.append((ts, v))
            pitch[a:b] -= P['scoop'] * np.exp(-np.maximum(t[a:b] - ts, 0) / 0.035)
        if 't' in fl:
            pitch[a:b] += 2.0 * (0.5 + 0.5 * np.tanh(4.0 * np.sin(TAU * 8.5 * (t[a:b] - ts) - 1.2)))
        if 'o' in fl:
            pitch[a:b] -= 2.0 * np.exp(-((t[a:b] - ts - 0.03) / 0.015) ** 2)
        if 'x' in fl:
            pitch[a:b] += 2.0 * np.exp(-((t[a:b] - ts - 0.025) / 0.014) ** 2)
        if 'f' in fl:
            trem[a:b] = 1.0 - 0.55 * (0.5 + 0.5 * np.sin(TAU * 23.0 * (t[a:b] - ts)))
            hiss_boost[a:b] = 2.5
    # fill the gaps between segments (staccato gaps keep the previous pitch)
    for k in range(1, len(segs)):
        a_prev_end = idx[k - 1][1]
        a_next = idx[k][0]
        if a_next > a_prev_end:
            pitch[a_prev_end:a_next] = segs[k - 1][2]
            level[a_prev_end:a_next] = level[max(a_prev_end - 1, 0)] * 0.9
    if idx[-1][1] < n:
        pitch[idx[-1][1]:] = segs[-1][2]
    # glides
    for k in range(1, len(segs)):
        tb = segs[k][0]
        fl = segs[k][4]
        if '~' in fl:
            gd, lead = P['slide'], 0.75
        elif fl == 'g' or segs[k - 1][4] == 'g':
            gd, lead = 0.016, 0.5
        else:
            gd, lead = P['glide'], 0.5
        ra, rb = max(0, ns(tb - gd * lead - t0)), min(n, ns(tb + gd * (1 - lead) - t0))
        if rb > ra:
            m0, m1 = segs[k - 1][2], segs[k][2]
            pitch[ra:rb] = m0 + (m1 - m0) * smoothstep(np.linspace(0, 1, rb - ra))
        if segs[k][5]:  # articulation dip
            level *= 1.0 - P['dip'] * np.exp(-((t - tb) / 0.013) ** 2)
    # phrase envelope
    ts0 = segs[0][0]
    level *= smoothstep((t - (ts0 - 0.02)) / P['attack'])
    rel = 1.0 - smoothstep((t - t_last) / P['release'])
    level = np.where(t > t_last, level[max(0, min(n - 1, ns(t_last - t0) - 1))] * rel, level)
    pitch -= P['fall'] * smoothstep((t - t_last) / P['release']) * 0.6
    level = moving_avg(level, ns(0.012))
    level = np.maximum(level, 0.0) * trem
    pitch += P['jitter'] * smooth_noise(n, 3.0, rng)
    vr = P['vib_rate'] * (1.0 + 0.07 * smooth_noise(n, 0.6, rng))
    pitch += vibd * np.sin(TAU * np.cumsum(vr) / SR + rng.uniform(0, TAU))
    f = hz(pitch)
    phase = TAU * np.cumsum(f) / SR + rng.uniform(0, TAU)
    lv = np.clip(level, 0.0, 1.6)
    if P['src'] == 'flute':
        out = np.zeros(n)
        hs = P['h']
        norm = math.sqrt(sum(x * x for x in hs))
        for k, hk in enumerate(hs, start=1):
            ak = hk * lv * np.power(np.clip(lv, 1e-4, None), P['bexp'] * (k - 1) * 0.5)
            ak = ak * np.clip((17500.0 - k * f) / 3000.0, 0.0, 1.0)
            out += ak * np.sin(k * phase + rng.uniform(0, TAU))
        out /= norm
        nb = next_pow2(n)
        fr = np.fft.rfftfreq(nb, 1.0 / SR)
        lpm = 1.0 / (1.0 + (fr / P['lp_breath']) ** 4)
        q = []
        for _ in range(4):
            y = np.fft.irfft(np.fft.rfft(rng.standard_normal(nb)) * lpm, nb)[:n]
            q.append(y / (np.sqrt(np.mean(y * y)) + 1e-12))
        pb = (q[0] * np.cos(phase) + q[1] * np.sin(phase)) * P['breath'] * np.power(lv, 0.8)
        pb += (q[2] * np.cos(2 * phase) + q[3] * np.sin(2 * phase)) * P['breath'] * 0.45 * lv
        burst = np.zeros(n)
        for (ts, v) in onsets:
            burst += np.exp(-np.maximum(t - ts, 0) / 0.05) * (t >= ts - 0.01) * v
        hiss = band_noise(n, P['hiss_lo'], P['hiss_hi'], rng) * P['hiss'] * \
            (np.power(lv, 0.7) * (1.0 + hiss_boost) + 1.2 * burst * lv)
        out = out + pb + hiss
        if P['chiff'] > 0:
            for (ts, v) in onsets:
                a = max(0, ns(ts - t0))
                L = min(n - a, ns(0.03))
                if L > 8:
                    out[a:a + L] += _attack_noise(L, 2500, 7000, P['chiff'] * v * vel, 0.008, rng)
    else:
        fmax = float(np.max(f))
        K = int(max(4, min(P['K'], 13000.0 / fmax)))
        tb, td = _table(K, P['bright']), _table(K, P['dark'])
        bmix = np.power(np.clip(lv / 1.1, 0, 1), 0.7)
        src = wt_osc(phase, tb) * bmix + wt_osc(phase, td) * (1.0 - bmix)
        out = src * lv * 0.8
        bn = band_noise(n, 1800, 9000, rng)
        out += bn * lv * P['noise'] * (1.0 + 0.6 * np.abs(src))
        for (ts, v) in onsets[1:]:
            a = max(0, ns(ts - t0))
            L = min(n - a, ns(0.05))
            if L > 8:
                out[a:a + L] += _attack_noise(L, 1500, 6000, P['chg_noise'] * v * vel, 0.012, rng)
    fade(out, 0.004, 0.02)
    return (t0, out)


# ============================================================== ensembles / pads

def _voice_freq(m, n, detune, vib_rate, vib_depth, rng, drift=0.04):
    d = rng.uniform(-detune, detune)
    p = m + d + drift * smooth_noise(n, 0.25, rng) + \
        vib_depth * np.sin(TAU * np.cumsum(vib_rate * (1 + 0.05 * smooth_noise(n, 0.5, rng))) / SR
                           + rng.uniform(0, TAU))
    return hz(p)


def string_pad(midis, dur, vel=0.7, attack=1.2, release=1.8, voices=3, detune=0.09, vib=0.1,
               slope=1.35, tremolo=0.0, trem_rate=13.0, spread=0.7, rng=None, kmax=40):
    """Bowed ensemble (low strings, tremolo strings).  Returns stereo (2, n).
    tremolo 0..1: amount of measured bow tremolo (independent per voice)."""
    rng = rng or _rng
    n = ns(dur)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    env = smoothstep(t / max(attack, 1e-3)) * (1.0 - smoothstep((t - (dur - release)) / max(release, 1e-3)))
    for m in midis:
        f_nom = float(hz(m))
        K = int(max(3, min(kmax, 9000.0 / f_nom)))
        tab = _table(K, slope)
        for v in range(voices):
            fr = _voice_freq(m, n, detune, rng.uniform(4.6, 6.0), vib * rng.uniform(0.6, 1.2), rng)
            ph = TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU)
            s = wt_osc(ph, tab)
            if tremolo > 0:
                rate = trem_rate * rng.uniform(0.9, 1.1)
                tp = TAU * np.cumsum(rate * (1 + 0.06 * smooth_noise(n, 1.0, rng))) / SR + rng.uniform(0, TAU)
                stroke = np.power(0.5 + 0.5 * np.cos(tp), 1.5)
                s *= 1.0 - tremolo + tremolo * (0.25 + 0.75 * stroke)
            pan = (v / max(voices - 1, 1) * 2 - 1) * spread if voices > 1 else 0.0
            pan += rng.uniform(-0.1, 0.1)
            ang = (np.clip(pan, -1, 1) + 1) * np.pi / 4
            out[0] += s * math.cos(ang)
            out[1] += s * math.sin(ang)
    out *= env * vel / math.sqrt(max(1, voices * len(midis)))
    return out


def choir(midis, dur, vel=0.7, attack=1.5, release=2.0, voices=4, detune=0.14, rng=None):
    """'Ah' choir source (apply EQ_CHOIR formants on the stem). Stereo."""
    rng = rng or _rng
    n = ns(dur)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    env = smoothstep(t / attack) * (1.0 - smoothstep((t - (dur - release)) / release))
    for m in midis:
        K = int(max(4, min(60, 8000.0 / float(hz(m)))))
        tab = _table(K, 1.25)
        for v in range(voices):
            fr = _voice_freq(m, n, detune, rng.uniform(4.8, 5.8), rng.uniform(0.18, 0.3), rng, drift=0.05)
            s = wt_osc(TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU), tab)
            s *= 1.0 + 0.12 * smooth_noise(n, 1.5, rng)
            pan = rng.uniform(-0.75, 0.75)
            ang = (pan + 1) * np.pi / 4
            out[0] += s * math.cos(ang)
            out[1] += s * math.sin(ang)
        br = band_noise(n, 400, 3500, rng) * 0.05
        out += br
    out *= env * vel / math.sqrt(max(1, voices * len(midis)))
    return out


def pad(midis, dur, vel=0.6, kind='warm', attack=2.0, release=2.5, rng=None, spread=0.8):
    """Sustained pads. kinds: 'warm' (dark detuned saws - low-pass the stem),
    'air' (breathy pitched noise + sine), 'glass' (sine shimmer), 'drone' (deep)."""
    rng = rng or _rng
    n = ns(dur)
    t = np.arange(n) / SR
    env = smoothstep(t / max(attack, 1e-3)) * (1.0 - smoothstep((t - (dur - release)) / max(release, 1e-3)))
    out = np.zeros((2, n))
    for m in midis:
        if kind == 'warm':
            tab = _table(int(max(3, min(24, 5000.0 / float(hz(m))))), 1.9)
            for v in range(3):
                fr = _voice_freq(m, n, 0.12, rng.uniform(0.15, 0.35), 0.03, rng)
                s = wt_osc(TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU), tab)
                pan = (v - 1) * spread
                ang = (pan + 1) * np.pi / 4
                out[0] += s * math.cos(ang)
                out[1] += s * math.sin(ang)
        elif kind == 'air':
            for c in range(2):
                fr = _voice_freq(m, n, 0.06, rng.uniform(0.2, 0.4), 0.02, rng)
                ph = TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU)
                nb = next_pow2(n)
                frq = np.fft.rfftfreq(nb, 1.0 / SR)
                lpm = 1.0 / (1.0 + (frq / 45.0) ** 4)
                q1 = np.fft.irfft(np.fft.rfft(rng.standard_normal(nb)) * lpm, nb)[:n]
                q2 = np.fft.irfft(np.fft.rfft(rng.standard_normal(nb)) * lpm, nb)[:n]
                sc = np.sqrt(np.mean(q1 * q1)) + 1e-12
                s = 0.55 * np.sin(ph) + 0.6 * (q1 * np.cos(ph) + q2 * np.sin(ph)) / sc
                s += 0.18 * (q2 * np.cos(2 * ph) - q1 * np.sin(2 * ph)) / sc
                out[c] += s
        elif kind == 'glass':
            for k, a in ((1, 1.0), (2, 0.35), (3, 0.12)):
                for c in range(2):
                    fr = _voice_freq(m, n, 0.05, 0.3, 0.015, rng) * k
                    s = np.sin(TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU))
                    s *= 0.75 + 0.25 * np.sin(TAU * rng.uniform(0.08, 0.2) * t + rng.uniform(0, TAU))
                    out[c] += a * s
        elif kind == 'drone':
            tab = _table(int(max(3, min(16, 2500.0 / float(hz(m))))), 2.0)
            for c in range(2):
                for v in range(2):
                    fr = _voice_freq(m, n, 0.08, 0.2, 0.02, rng)
                    out[c] += wt_osc(TAU * np.cumsum(fr) / SR + rng.uniform(0, TAU), tab) * 0.7
                out[c] += 0.8 * np.sin(TAU * np.cumsum(_voice_freq(m - 12, n, 0.0, 0.1, 0.0, rng)) / SR
                                       + rng.uniform(0, TAU))
    out *= env * vel / math.sqrt(max(1, len(midis)))
    return out


# ============================================================== percussion

_CACHE = {}

DRUMS = {
    #          f_end f_start tau   dur   t60   modes(ratio, amp, t60 scale)                         noise(amp, lo, hi, dec) click sat
    'dagu':   (56, 92, 0.05, 1.8, 1.25, [(1, 1, 1), (1.59, 0.45, 0.55), (2.14, 0.28, 0.4), (2.3, 0.2, 0.32), (2.65, 0.14, 0.25)], (0.22, 120, 1600, 0.025), 0.10, 1.7),
    'tanggu': (142, 215, 0.03, 0.8, 0.42, [(1, 1, 1), (1.59, 0.5, 0.6), (2.14, 0.32, 0.45), (2.65, 0.2, 0.3)], (0.32, 300, 4500, 0.012), 0.18, 1.5),
    'bangu':  (520, 610, 0.01, 0.2, 0.08, [(1, 1, 1), (1.59, 0.5, 0.7), (2.3, 0.3, 0.5)], (0.55, 1500, 9000, 0.004), 0.35, 1.3),
    'hand':   (168, 205, 0.02, 0.5, 0.28, [(1, 1, 1), (1.59, 0.4, 0.6), (2.14, 0.25, 0.4)], (0.18, 400, 3200, 0.008), 0.08, 1.3),
    'slap':   (310, 360, 0.01, 0.3, 0.12, [(1, 1, 1), (1.59, 0.6, 0.6), (2.3, 0.4, 0.4)], (0.6, 1200, 7000, 0.005), 0.25, 1.4),
    'heart':  (47, 60, 0.03, 0.45, 0.2, [(1, 1, 1), (2.0, 0.12, 0.5)], (0.0, 100, 400, 0.01), 0.0, 2.6),
    'taiko':  (42, 70, 0.06, 2.4, 1.7, [(1, 1, 1), (1.5, 0.4, 0.6), (2.0, 0.3, 0.45), (2.4, 0.2, 0.35)], (0.25, 100, 1400, 0.03), 0.08, 1.9),
}


def drum(kind='dagu', vel=1.0, rng=None, tune=1.0):
    """Drum hit.  kinds: dagu (大鼓), tanggu (堂鼓), bangu (板鼓), hand, slap,
    heart, taiko (huge distant war drum), rim (鼓边 wood click)."""
    rng = rng or _rng
    vq = int(round(np.clip(vel, 0.05, 1.3) * 6))
    key = ('drum', kind, vq, round(tune, 3), int(rng.integers(0, 4)))
    if key not in _CACHE:
        _CACHE[key] = _drum_raw(kind, vq / 6.0, tune, np.random.default_rng(abs(hash(key)) % (2 ** 32)))
    return _CACHE[key] * (vel / max(vq / 6.0, 1e-3))


def _drum_raw(kind, vel, tune, rng):
    if kind == 'rim':
        n = ns(0.12)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for f, a, d in ((760, 1.0, 0.03), (1690, 0.6, 0.018), (2930, 0.35, 0.01)):
            s += a * np.sin(TAU * f * tune * t + rng.uniform(0, TAU)) * np.exp(-t / d)
        s += _attack_noise(n, 1500, 7000, 0.7, 0.004, rng)
        return np.tanh(1.4 * s) * vel * 0.7
    fe, fs, tau, dur, t60, modes, nz, click, sat = DRUMS[kind]
    fe, fs = fe * tune, fs * tune
    n = ns(dur)
    t = np.arange(n) / SR
    f = fe + (fs - fe) * np.exp(-t / tau) * (0.7 + 0.3 * vel)
    ph = TAU * np.cumsum(f) / SR
    s = np.zeros(n)
    for r, a, ts in modes:
        s += a * np.sin(r * ph + rng.uniform(0, 0.4)) * np.exp(-6.9078 * t / (t60 * ts))
    if nz[0] > 0:
        L = min(n, ns(nz[3] * 8))
        s[:L] += _attack_noise(L, nz[1], nz[2], nz[0] * (0.5 + 0.7 * vel), nz[3], rng)
    if click > 0:
        L = min(n, ns(0.004))
        s[:L] += _attack_noise(L, 2500, 10000, click * vel, 0.0008, rng)
    s *= 1.0 - np.exp(-t / 0.0008)
    s = np.tanh(sat * s * (0.6 + 0.5 * vel)) / math.tanh(sat)
    fade(s, 0.0, 0.05)
    return s * vel


CLAPPERS = {
    'ban': ([(1150, 1.0, 0.035), (2050, 0.7, 0.025), (3400, 0.5, 0.018), (5200, 0.3, 0.01)], 0.6, 0.004),
    'bangzi': ([(1260, 1.0, 0.085), (3340, 0.25, 0.03)], 0.25, 0.002),
    'muyu': ([(640, 1.0, 0.09), (1720, 0.32, 0.04)], 0.3, 0.003),
}


def clapper(kind='ban', vel=0.8, rng=None):
    rng = rng or _rng
    key = ('clap', kind, int(rng.integers(0, 4)))
    if key not in _CACHE:
        r2 = np.random.default_rng(abs(hash(key)) % (2 ** 32))
        modes, na, nd = CLAPPERS[kind]
        n = ns(0.2)
        t = np.arange(n) / SR
        s = np.zeros(n)
        for f, a, d in modes:
            s += a * np.sin(TAU * f * r2.uniform(0.985, 1.015) * t + r2.uniform(0, TAU)) * np.exp(-t / d)
        s += _attack_noise(n, 1000, 9000, na, nd, r2)
        s *= 1.0 - np.exp(-t / 0.0004)
        _CACHE[key] = np.tanh(1.2 * s) * 0.8
    return _CACHE[key] * vel


def gong(f0=110.0, dur=6.0, vel=1.0, kind='big', rng=None):
    """kinds: 'big' (大锣, falling pitch), 'small' (小锣, rising pitch),
    'tamtam' (dense, slow bloom), 'temple' (deep calm gong)."""
    rng = rng or _rng
    n = ns(dur)
    t = np.arange(n) / SR
    if kind == 'small':
        glide = 2.2 * (1 - np.exp(-t / 0.12))
        npart, T, bloom = 18, dur * 0.5, 0.01
    elif kind == 'big':
        glide = -1.6 * (1 - np.exp(-t / 0.35))
        npart, T, bloom = 36, dur * 0.55, 0.06
    elif kind == 'temple':
        glide = -0.15 * (1 - np.exp(-t / 0.5))
        npart, T, bloom = 24, dur * 0.6, 0.03
    else:
        glide = np.zeros(n)
        npart, T, bloom = 60, dur * 0.6, 0.35
    base = TAU * np.cumsum(f0 * np.power(2.0, glide / 12.0)) / SR
    s = np.zeros(n)
    r2 = np.random.default_rng(int(f0 * 1000) + len(kind) * 7 + int(dur * 10))
    ratios = np.sort(np.concatenate([[1.0], (np.arange(2, npart + 1) ** 0.82) * r2.uniform(0.94, 1.06, npart - 1)]))
    for i, r in enumerate(ratios):
        if f0 * r > 14000:
            break
        a = 1.0 / (1.0 + 0.22 * i) * r2.uniform(0.6, 1.2)
        t60 = T / (1.0 + 0.07 * i)
        rise = 0.002 + bloom * (i / npart) ** 1.5
        env = (1.0 - np.exp(-t / rise)) * np.exp(-6.9078 * t / t60)
        s += a * env * np.sin(r * base + r2.uniform(0, TAU))
        if i < 8:
            s += 0.4 * a * env * np.sin(r * base * 1.0021 + r2.uniform(0, TAU))
    L = min(n, ns(0.08))
    s[:L] += _attack_noise(L, 150, 900, 0.6, 0.02, rng)
    s = s / (np.max(np.abs(s)) + 1e-9)
    fade(s, 0.0, min(0.5, dur * 0.2))
    return s * vel


def cymbal(dur=2.0, vel=1.0, kind='crash', rng=None):
    """Chinese cymbals: 'crash' (镲), 'choke' (short 钹), 'bo' (铙钹 trashy)."""
    rng = rng or _rng
    key = ('cym', kind, round(dur, 2), int(rng.integers(0, 3)))
    if key not in _CACHE:
        r2 = np.random.default_rng(abs(hash(key)) % (2 ** 32))
        if kind == 'choke':
            dur = min(dur, 0.35)
        n = ns(dur)
        t = np.arange(n) / SR
        T = {'crash': dur * 0.7, 'choke': 0.16, 'bo': dur * 0.55}[kind]
        hi = band_noise(n, 3500, 14000, r2) * np.exp(-6.9078 * t / (T * 0.6))
        mid = band_noise(n, 1200, 6000, r2) * np.exp(-6.9078 * t / T) * 0.8
        s = hi * 0.6 + mid
        for i in range(28):
            f = r2.uniform(2800, 11000)
            s += 0.08 * np.sin(TAU * f * t + r2.uniform(0, TAU)) * np.exp(-6.9078 * t / (T * r2.uniform(0.3, 1.0)))
        if kind in ('bo', 'crash'):
            for i in range(7):
                f = r2.uniform(380, 1300)
                s += 0.12 * np.sin(TAU * f * t + r2.uniform(0, TAU)) * np.exp(-6.9078 * t / (T * r2.uniform(0.25, 0.6)))
        s *= 1.0 - np.exp(-t / 0.0006)
        if kind == 'bo':
            s = np.tanh(1.8 * s)
        s /= np.max(np.abs(s)) + 1e-9
        fade(s, 0.0, min(0.2, dur * 0.2))
        _CACHE[key] = s
    return _CACHE[key] * vel


BIANZHONG = [(0.5, 0.22, 1.5), (1.0, 1.0, 1.0), (1.19, 0.45, 0.85), (2.0, 0.22, 0.55), (2.42, 0.32, 0.45),
             (2.98, 0.24, 0.36), (3.62, 0.17, 0.28), (4.33, 0.12, 0.22), (5.16, 0.085, 0.17),
             (6.1, 0.06, 0.13), (7.25, 0.04, 0.1), (8.6, 0.028, 0.07)]
LING = [(1.0, 1.0, 1.0), (2.76, 0.4, 0.4), (5.4, 0.2, 0.2), (8.93, 0.1, 0.1)]


def bell(m, dur=5.0, vel=0.8, t60=None, partials=BIANZHONG, rng=None, bright=1.0):
    """Bronze bell (编钟) with inharmonic partials, doublet beating and a strike."""
    rng = rng or _rng
    f0 = float(hz(m))
    if t60 is None:
        t60 = float(np.clip(5.5 * (220.0 / f0) ** 0.45, 1.5, 9.0))
    n = ns(dur)
    t = np.arange(n) / SR
    s = np.zeros(n)
    for r, a, ts in partials:
        f = f0 * r
        if f > 15000:
            continue
        amp = a * (vel ** (0.5 * max(r - 1.0, 0.0) * bright))
        env = np.exp(-6.9078 * t / (t60 * ts))
        beat = rng.uniform(0.3, 1.6) * math.sqrt(r)
        s += amp * env * (np.sin(TAU * f * t + rng.uniform(0, TAU)) +
                          0.55 * np.sin(TAU * (f + beat) * t + rng.uniform(0, TAU)))
    L = min(n, ns(0.05))
    tt = np.arange(L) / SR
    clang = np.zeros(L)
    for r in (11.3, 13.7, 16.1):
        if f0 * r < 16000:
            clang += np.sin(TAU * f0 * r * tt) * np.exp(-tt / 0.008)
    s[:L] += (clang * 0.12 + _attack_noise(L, 2000, 8000, 0.25, 0.004, rng)) * vel
    s *= 1.0 - np.exp(-t / 0.001)
    fade(s, 0.0, min(0.4, dur * 0.2))
    return s * vel * 0.5


# ============================================================== textures

def wind_texture(dur, intensity=1.0, center=650.0, width=1.2, gust=0.08, whistle=0.25, rng=None, seed_off=0):
    """Wind: noise through a bank of bands whose gains follow a wandering
    centre frequency, with gusts and a faint whistle.  Stereo."""
    rng = rng or _rng
    n = ns(dur)
    centers = [180, 260, 380, 540, 780, 1100, 1600, 2300, 3300]
    out = np.zeros((2, n))
    for c in range(2):
        cen = np.log2(center) + 0.9 * smooth_noise(n, 0.05, rng) + 0.35 * smooth_noise(n, 0.17, rng)
        g = 0.55 + 0.45 * np.tanh(1.3 * smooth_noise(n, gust, rng) + 0.4 * smooth_noise(n, gust * 3, rng))
        for fc in centers:
            w = np.exp(-((np.log2(fc) - cen) / width) ** 2)
            out[c] += band_noise(n, fc / 1.25, fc * 1.25, rng, soft=0.2) * w * 0.4
        if whistle > 0:
            wc = 2 ** (np.log2(1300) + 0.5 * smooth_noise(n, 0.06, rng))
            ph = TAU * np.cumsum(wc) / SR
            nb = next_pow2(n)
            frq = np.fft.rfftfreq(nb, 1.0 / SR)
            lpm = 1.0 / (1.0 + (frq / 25.0) ** 4)
            q1 = np.fft.irfft(np.fft.rfft(rng.standard_normal(nb)) * lpm, nb)[:n]
            q1 /= np.sqrt(np.mean(q1 * q1)) + 1e-12
            out[c] += q1 * np.sin(ph) * whistle * 0.25 * np.clip(smooth_noise(n, 0.07, rng), 0, None)
        out[c] *= g
    return out * intensity


def water_texture(dur, intensity=1.0, rng=None):
    """Gentle water against a hull: low-passed noise with slow lapping."""
    rng = rng or _rng
    n = ns(dur)
    out = np.zeros((2, n))
    t = np.arange(n) / SR
    for c in range(2):
        lap = np.clip(0.5 + 0.5 * np.sin(TAU * 0.31 * t + rng.uniform(0, TAU) + 0.8 * smooth_noise(n, 0.1, rng)), 0, 1) ** 2
        body = band_noise(n, 120, 900, rng) * (0.25 + 0.75 * lap)
        fizz = band_noise(n, 1500, 6000, rng) * 0.12 * (0.3 + lap)
        out[c] = (body + fizz) * 0.5
    return out * intensity


def drops(dur, rate=0.8, vel=0.5, rng=None, fmin=700, fmax=2400):
    """Sparse water drops (bubble 'plinks'). Returns [(t, mono, pan)]."""
    rng = rng or _rng
    ev = []
    t = rng.uniform(0, 1.0 / rate)
    while t < dur:
        f0 = math.exp(rng.uniform(math.log(fmin), math.log(fmax)))
        L = ns(0.09)
        tt = np.arange(L) / SR
        f = f0 * (1.0 + 0.7 * (1.0 - np.exp(-tt / 0.012)))
        s = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-tt / rng.uniform(0.012, 0.03))
        s *= 1.0 - np.exp(-tt / 0.0008)
        ev.append((t, s * vel * rng.uniform(0.4, 1.0), float(rng.uniform(-0.8, 0.8))))
        t += rng.exponential(1.0 / rate)
    return ev


# ============================================================== reverb

def reverb_ir(t60=3.0, predelay=0.02, damp=0.5, early=0.35, seed=7, width=1.0, length=None, hi_cut=11000.0):
    """Stereo reverb impulse response (unit energy per channel):
    frequency-dependent exponential decay, diffuse onset, early taps."""
    r2 = np.random.default_rng(seed)
    L = ns(length if length else min(t60 * 1.25, 9.0)) + ns(predelay)
    t = np.arange(L) / SR
    centers = np.array([90.0, 250, 700, 1800, 4200, 8500, 16000])
    mult = np.array([1.3, 1.15, 1.0, 0.85 - 0.25 * damp, 0.68 - 0.35 * damp, 0.5 - 0.3 * damp, 0.32 - 0.2 * damp])
    lc = np.log2(centers)
    nb = next_pow2(L)
    fr = np.fft.rfftfreq(nb, 1.0 / SR)
    lf = np.log2(np.maximum(fr, 1.0))
    ir = np.zeros((2, L))
    pd = ns(predelay)
    for c in range(2):
        Z = np.fft.rfft(r2.standard_normal(nb))
        acc = np.zeros(L)
        for b in range(len(centers)):
            if b == 0:
                w = np.interp(lf, [lc[0], lc[1]], [1.0, 0.0])
            elif b == len(centers) - 1:
                w = np.interp(lf, [lc[-2], lc[-1]], [0.0, 1.0])
            else:
                w = np.interp(lf, [lc[b - 1], lc[b], lc[b + 1]], [0.0, 1.0, 0.0])
            band = np.fft.irfft(Z * w, nb)[:L]
            acc += band * np.power(10.0, -3.0 * np.maximum(t - predelay, 0) / (t60 * mult[b]))
        acc[:pd] = 0.0
        acc *= smoothstep((t - predelay) / 0.03)
        er = np.zeros(L)
        for k in range(14):
            d = predelay * 0.3 + r2.uniform(0.004, 0.075)
            i = ns(d)
            if i < L:
                er[i] += r2.choice([-1, 1]) * early * math.exp(-d / 0.05) * r2.uniform(0.5, 1.0)
        acc = acc / (np.sqrt(np.sum(acc * acc)) + 1e-12) + er * 0.08
        ir[c] = acc
    ir = apply_eq(ir, [('lp', hi_cut, 0.6), ('hp', 60, 0.7)], pad=0.2)
    if width != 1.0:
        ir = widen(ir, width - 1.0)
    for c in range(2):
        ir[c] /= np.sqrt(np.sum(ir[c] ** 2)) + 1e-12
    fade(ir[0], 0, 0.3)
    fade(ir[1], 0, 0.3)
    return ir


# ============================================================== mix

def active_level(x, win=0.4):
    """dBFS of the 90th percentile of short-term RMS (level while the stem is playing)."""
    x = np.atleast_2d(x)
    w = ns(win)
    n = x.shape[-1] // w
    if n < 1:
        return -120.0
    p = (x[:, :n * w] ** 2).mean(axis=0).reshape(n, w).mean(axis=1)
    p = p[p > 1e-9]
    if len(p) == 0:
        return -120.0
    return float(10.0 * np.log10(np.percentile(p, 90)))

class Mix:
    """Stem mixer.  loop=True renders circularly (seamless loop of length dur)."""

    def __init__(self, dur, loop=True, tail=10.0):
        self.dur = float(dur)
        self.n = ns(dur)
        self.loop = loop
        self.tail = ns(tail)
        self.len = self.n + self.tail
        self.stems = {}
        self.cfg = {}
        self.levels = {}

    def stem(self, name, gain=1.0, eq=None, body=None, sends=None, width=0.0, comp=None, level=None):
        """level: target active level (dBFS, see active_level) measured after
        eq/body processing - overrides gain, so stems balance regardless of
        how loud the raw instrument renders."""
        self.cfg[name] = dict(gain=gain, eq=eq, body=body, sends=sends or {}, width=width, comp=comp, level=level)
        if name not in self.stems:
            self.stems[name] = np.zeros((2, self.len), np.float32)
        return name

    def _write(self, row, s, sig):
        L = sig.shape[-1]
        if self.loop:
            s %= self.n
            pos = 0
            while pos < L:
                k = min(self.len - s, L - pos)
                row[s:s + k] += sig[pos:pos + k]
                pos += k
                s = (s + k) % self.n
        else:
            a = max(0, -s)
            b = min(L, self.len - s)
            if b > a:
                row[s + a:s + b] += sig[a:b]

    def add(self, name, sig, t, pan=0.0, gain=1.0):
        if name not in self.stems:
            self.stem(name)
        buf = self.stems[name]
        s = ns(t)
        sig = np.asarray(sig, float)
        if sig.ndim == 1:
            ang = (float(np.clip(pan, -1, 1)) + 1.0) * np.pi / 4.0
            self._write(buf[0], s, sig * (gain * math.cos(ang)))
            self._write(buf[1], s, sig * (gain * math.sin(ang)))
        else:
            gl = gain * min(1.0, 1.0 - pan)
            gr = gain * min(1.0, 1.0 + pan)
            self._write(buf[0], s, sig[0] * gl)
            self._write(buf[1], s, sig[1] * gr)

    def put(self, name, events, pan=0.0, gain=1.0):
        for ev in events:
            p = ev[2] if len(ev) > 2 and ev[2] is not None else pan
            self.add(name, ev[1], ev[0], p, gain)

    def render(self, reverbs=None, keep=()):
        """Returns (stereo_mix, kept) where kept[name] is the DRY mono sum of
        that stem (before eq / gain) for analysis."""
        reverbs = reverbs or {}
        N = self.n if self.loop else self.len
        out = np.zeros((2, N))
        buses = {}
        kept = {}
        for nm in list(self.stems.keys()):
            buf = self.stems.pop(nm).astype(np.float64)
            cfg = self.cfg.get(nm) or dict(gain=1.0, eq=None, body=None, sends={}, width=0.0, comp=None, level=None)
            if self.loop:
                x = _fold(buf, self.n)
            else:
                x = buf
            del buf
            if nm in keep:
                kept[nm] = x.sum(axis=0)
            if cfg['body'] is not None:
                x = convolve(x, cfg['body'], circular=self.loop)
            if cfg['eq']:
                x = apply_eq(x, cfg['eq'], circular=self.loop)
            if cfg['comp']:
                x = compress(x, circular=self.loop, **cfg['comp'])
            if cfg['width']:
                x = widen(x, cfg['width'])
            if cfg.get('level') is not None:
                lv = active_level(x)
                g = dbl(cfg['level'] - lv) if lv > -110 else 0.0
                x *= g
            else:
                x *= cfg['gain']
            self.levels[nm] = active_level(x)
            out += x
            for bus, amt in cfg['sends'].items():
                if amt <= 0:
                    continue
                if bus not in buses:
                    buses[bus] = np.zeros((2, N))
                buses[bus] += x * amt
            del x
        for bus, x in buses.items():
            out += convolve(x, reverbs[bus], circular=self.loop)
        return out, kept


def master(x, loop, target_lufs=-17.0, ceiling_db=-1.2, hp=28.0, glue=None):
    """High-pass, optional glue compression, loudness normalisation, limiting."""
    x = apply_eq(x, [('hp', hp, 0.6)], circular=loop)
    x = x - x.mean(axis=1, keepdims=True)
    if glue:
        x = compress(x, circular=loop, **glue)
    x = x * dbl(target_lufs - lufs(x))
    y = x
    for _ in range(4):
        y, g = limiter(x, ceiling_db, circular=loop)
        err = target_lufs - lufs(y)
        if abs(err) < 0.15:
            break
        x = x * dbl(err)          # limiter ate some loudness: push the input up and retry
    return y


def write_ogg(path, x, quality=0.5, block=4096):
    """Write (2, n) float audio as OGG Vorbis.  libsndfile's Vorbis writer
    overflows the stack when handed a huge buffer at once, so the data is
    streamed in small blocks.  quality 0..1 (libsndfile compression_level =
    1 - quality)."""
    import soundfile as sf
    data = np.ascontiguousarray(np.clip(x, -1.0, 1.0).T.astype(np.float32))
    with sf.SoundFile(path, 'w', samplerate=SR, channels=data.shape[1], format='OGG', subtype='VORBIS',
                      compression_level=float(np.clip(1.0 - quality, 0.0, 1.0))) as f:
        for i in range(0, data.shape[0], block):
            f.write(data[i:i + block])


def write_wav(path, x):
    import soundfile as sf
    sf.write(path, np.ascontiguousarray(np.clip(x, -1.0, 1.0).T.astype(np.float32)), SR, subtype='PCM_16')
