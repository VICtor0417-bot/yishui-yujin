"""dsp.py - numpy-only DSP toolkit used by the SFX / ambience generators.

Everything works on float64 numpy arrays at SR = 44100 Hz. No scipy: IIR
filters are evaluated with a block-vectorised complex one-pole cascade
(exact recursive filtering, fast in numpy), time-varying filtering uses either
a per-sample TPT state-variable filter (short sounds) or an STFT gain
processor (long sounds / noise sweeps).

The folder carries a .gdignore so Godot never scans it.
"""
from __future__ import annotations

import math
import numpy as np

SR = 44100
TAU = 2.0 * math.pi
LN1000 = math.log(1000.0)  # T60 helper: amplitude exp(-LN1000 * t / t60)


# ---------------------------------------------------------------- basics

def ns(sec: float) -> int:
	return max(1, int(round(sec * SR)))


def tvec(n: int) -> np.ndarray:
	return np.arange(n, dtype=np.float64) / SR


def db2a(db):
	return 10.0 ** (np.asarray(db, dtype=np.float64) / 20.0)


def a2db(a):
	return 20.0 * np.log10(np.maximum(np.abs(np.asarray(a, dtype=np.float64)), 1e-12))


def silence(sec: float) -> np.ndarray:
	return np.zeros(ns(sec))


def pad_to(x: np.ndarray, n: int) -> np.ndarray:
	if len(x) >= n:
		return x[:n]
	return np.concatenate([x, np.zeros(n - len(x))])


def mix_at(buf: np.ndarray, x: np.ndarray, start_sec: float, gain: float = 1.0) -> np.ndarray:
	"""Add x into buf starting at start_sec (clipped to buf length). Returns buf."""
	s = int(round(start_sec * SR))
	if s >= len(buf):
		return buf
	if s < 0:
		x = x[-s:]
		s = 0
	e = min(len(buf), s + len(x))
	buf[s:e] += gain * x[: e - s]
	return buf


def smooth_fast_len(n: int) -> int:
	"""Smallest 5-smooth integer >= n (fast FFT size)."""
	best = 1 << (max(1, n) - 1).bit_length()
	p2 = 1
	while p2 < best:
		p3 = p2
		while p3 < best:
			p5 = p3
			while p5 < best:
				if p5 >= n:
					best = p5
					break
				p5 *= 5
			p3 *= 3
		p2 *= 2
	return best


# ---------------------------------------------------------------- noise

def shaped_noise(n: int, rng, mag_fn, normalize: bool = True) -> np.ndarray:
	"""White noise with magnitude response mag_fn(freqs). Periodic over n."""
	X = np.fft.rfft(rng.standard_normal(n))
	f = np.fft.rfftfreq(n, 1.0 / SR)
	X *= mag_fn(f)
	y = np.fft.irfft(X, n)
	if normalize:
		s = float(np.std(y))
		if s > 0:
			y /= s
	return y


def white(n: int, rng) -> np.ndarray:
	return rng.standard_normal(n)


def pink(n: int, rng, fmin: float = 20.0, fmax: float = 0.0) -> np.ndarray:
	def m(f):
		g = 1.0 / np.sqrt(np.maximum(f, fmin))
		if fmax > 0:
			g = g / np.sqrt(1.0 + (f / fmax) ** 4)
		g[0] = 0.0
		return g
	return shaped_noise(n, rng, m)


def brown(n: int, rng, fmin: float = 20.0, fmax: float = 0.0) -> np.ndarray:
	def m(f):
		g = 1.0 / np.maximum(f, fmin)
		if fmax > 0:
			g = g / np.sqrt(1.0 + (f / fmax) ** 4)
		g[0] = 0.0
		return g
	return shaped_noise(n, rng, m)


def band_noise(n: int, rng, lo: float, hi: float, slope: float = 0.0, order: float = 4.0) -> np.ndarray:
	"""Noise with a smooth band-pass (lo..hi) and optional spectral tilt (dB/oct)."""
	def m(f):
		ff = np.maximum(f, 1.0)
		g = 1.0 / np.sqrt(1.0 + (lo / ff) ** order) / np.sqrt(1.0 + (ff / hi) ** order)
		if slope != 0.0:
			g = g * (ff / 1000.0) ** (slope / 6.0206)
		g[0] = 0.0
		return g
	return shaped_noise(n, rng, m)


def lfo_noise(n: int, rng, rate: float, ctrl_rate: float = 200.0) -> np.ndarray:
	"""Smooth random control signal (mean 0, std 1) with energy below ~rate Hz.
	Periodic over n samples (generated in the frequency domain)."""
	m = max(32, int(round(n / SR * ctrl_rate)))
	X = np.fft.rfft(rng.standard_normal(m))
	f = np.fft.rfftfreq(m, 1.0 / ctrl_rate)
	X *= np.exp(-0.5 * (f / max(rate, 1e-4)) ** 2)
	X[0] = 0.0
	c = np.fft.irfft(X, m)
	s = float(np.std(c))
	if s > 0:
		c /= s
	tt = np.arange(n) * (m / n)
	return np.interp(tt, np.arange(m + 1), np.concatenate([c, c[:1]]))


# ---------------------------------------------------------------- envelopes

def env_points(n: int, pts, mode: str = "lin") -> np.ndarray:
	"""Breakpoint envelope. pts = [(t_sec, value), ...]. mode 'lin' or 'db'."""
	t = tvec(n)
	ts = np.array([p[0] for p in pts], dtype=np.float64)
	vs = np.array([p[1] for p in pts], dtype=np.float64)
	v = np.interp(t, ts, vs)
	if mode == "db":
		return db2a(v)
	return v


def env_exp(n: int, t60: float, attack: float = 0.0005, delay: float = 0.0, curve: float = 1.0) -> np.ndarray:
	"""Attack ramp then exponential decay reaching -60 dB after t60 seconds."""
	t = tvec(n) - delay
	tp = np.maximum(t, 0.0)
	e = np.exp(-LN1000 * tp / max(t60, 1e-4))
	if attack > 0.0:
		a = np.clip(t / attack, 0.0, 1.0)
		e = e * (np.sin(0.5 * math.pi * a) ** (2.0 * curve))
	e[t < 0.0] = 0.0
	return e


def env_bell(n: int, peak: float, rise: float, fall: float, rise_pow: float = 2.0, fall_t60: bool = True) -> np.ndarray:
	"""Smooth swell to 1 at `peak` sec (power curve over `rise` sec) then decay
	(exponential with T60 = fall if fall_t60 else raised-cosine over `fall`)."""
	t = tvec(n)
	e = np.zeros(n)
	r0 = peak - rise
	m = (t >= r0) & (t < peak)
	if rise > 0:
		x = (t[m] - r0) / rise
		e[m] = (0.5 - 0.5 * np.cos(math.pi * x)) ** (rise_pow / 2.0)
	d = t >= peak
	if fall_t60:
		e[d] = np.exp(-LN1000 * (t[d] - peak) / max(fall, 1e-4))
	else:
		x = np.clip((t[d] - peak) / max(fall, 1e-4), 0.0, 1.0)
		e[d] = 0.5 + 0.5 * np.cos(math.pi * x)
	return e


def fade(x: np.ndarray, fin_ms: float = 2.0, fout_ms: float = 5.0) -> np.ndarray:
	y = np.array(x, dtype=np.float64, copy=True)
	nfi = min(len(y), int(SR * fin_ms / 1000.0))
	nfo = min(len(y), int(SR * fout_ms / 1000.0))
	if nfi > 1:
		y[:nfi] *= np.sin(0.5 * math.pi * np.arange(nfi) / nfi) ** 2
	if nfo > 1:
		y[-nfo:] *= np.cos(0.5 * math.pi * (np.arange(nfo) + 1) / nfo) ** 2
	return y


# ---------------------------------------------------------------- IIR filters

def _allpole1(x: np.ndarray, p, y0=0.0) -> np.ndarray:
	"""y[n] = x[n] + p*y[n-1] (p real or complex, |p|<1). Block-vectorised exact recursion."""
	n = len(x)
	cplx = isinstance(p, complex) or np.iscomplexobj(x)
	dt = np.complex128 if cplx else np.float64
	xx = np.asarray(x, dtype=dt)
	r = abs(p)
	if r < 1e-14:
		return xx.copy()
	if r >= 1.0:
		raise ValueError("unstable pole")
	lr = -math.log(r)
	B = int(min(8192, max(8, 200.0 / lr)))  # keeps |p|^-B below ~e^200
	k = np.arange(B)
	pk = np.power(p, k).astype(dt)
	pinv = np.power(p, -k.astype(np.float64)).astype(dt)
	y = np.empty(n, dtype=dt)
	state = dt(y0) if not cplx else complex(y0)
	for s in range(0, n, B):
		xb = xx[s:s + B]
		m = len(xb)
		c = np.cumsum(xb * pinv[:m])
		yb = pk[:m] * (c + state * p)
		y[s:s + m] = yb
		state = yb[-1]
	return y


def biquad(x: np.ndarray, b, a) -> np.ndarray:
	"""Direct biquad b=(b0,b1,b2), a=(a0,a1,a2) applied to x (exact IIR)."""
	b0, b1, b2 = (float(v) for v in b)
	a0, a1, a2 = (float(v) for v in a)
	b0 /= a0
	b1 /= a0
	b2 /= a0
	a1 /= a0
	a2 /= a0
	x = np.asarray(x, dtype=np.float64)
	v = b0 * x
	if len(x) > 1:
		v[1:] += b1 * x[:-1]
	if len(x) > 2:
		v[2:] += b2 * x[:-2]
	disc = complex(a1 * a1 - 4.0 * a2)
	r = disc ** 0.5
	p1 = (-a1 + r) / 2.0
	p2 = (-a1 - r) / 2.0
	if abs(p1.imag) < 1e-14 and abs(p2.imag) < 1e-14:
		y = _allpole1(v, float(p1.real))
		return _allpole1(y, float(p2.real))
	y = _allpole1(v.astype(np.complex128), complex(p1))
	y = _allpole1(y, complex(p2))
	return y.real.copy()


def rbj(kind: str, f0: float, q: float = 0.7071, gain_db: float = 0.0):
	f0 = min(max(float(f0), 1.0), SR * 0.49)
	w0 = TAU * f0 / SR
	c = math.cos(w0)
	s = math.sin(w0)
	alpha = s / (2.0 * q)
	A = 10.0 ** (gain_db / 40.0)
	if kind == "lp":
		b = ((1 - c) / 2, 1 - c, (1 - c) / 2)
		a = (1 + alpha, -2 * c, 1 - alpha)
	elif kind == "hp":
		b = ((1 + c) / 2, -(1 + c), (1 + c) / 2)
		a = (1 + alpha, -2 * c, 1 - alpha)
	elif kind == "bp":  # constant 0 dB peak gain
		b = (alpha, 0.0, -alpha)
		a = (1 + alpha, -2 * c, 1 - alpha)
	elif kind == "notch":
		b = (1.0, -2 * c, 1.0)
		a = (1 + alpha, -2 * c, 1 - alpha)
	elif kind == "ap":
		b = (1 - alpha, -2 * c, 1 + alpha)
		a = (1 + alpha, -2 * c, 1 - alpha)
	elif kind == "peak":
		b = (1 + alpha * A, -2 * c, 1 - alpha * A)
		a = (1 + alpha / A, -2 * c, 1 - alpha / A)
	elif kind == "ls":
		sa = 2 * math.sqrt(A) * alpha
		b = (A * ((A + 1) - (A - 1) * c + sa), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - sa))
		a = ((A + 1) + (A - 1) * c + sa, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - sa)
	elif kind == "hs":
		sa = 2 * math.sqrt(A) * alpha
		b = (A * ((A + 1) + (A - 1) * c + sa), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - sa))
		a = ((A + 1) - (A - 1) * c + sa, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - sa)
	else:
		raise ValueError(kind)
	return b, a


def lowpass(x, f0, q=0.7071):
	return biquad(x, *rbj("lp", f0, q))


def highpass(x, f0, q=0.7071):
	return biquad(x, *rbj("hp", f0, q))


def bandpass(x, f0, q=1.0):
	return biquad(x, *rbj("bp", f0, q))


def peak_eq(x, f0, q, gain_db):
	return biquad(x, *rbj("peak", f0, q, gain_db))


def low_shelf(x, f0, gain_db, q=0.7071):
	return biquad(x, *rbj("ls", f0, q, gain_db))


def high_shelf(x, f0, gain_db, q=0.7071):
	return biquad(x, *rbj("hs", f0, q, gain_db))


def notch(x, f0, q=4.0):
	return biquad(x, *rbj("notch", f0, q))


def lp4(x, f0):
	return lowpass(lowpass(x, f0, 0.5412), f0, 1.3066)


def hp4(x, f0):
	return highpass(highpass(x, f0, 0.5412), f0, 1.3066)


def bp4(x, lo, hi):
	return lp4(hp4(x, lo), hi)


def onepole_lp(x, fc):
	p = math.exp(-TAU * fc / SR)
	return (1.0 - p) * _allpole1(np.asarray(x, dtype=np.float64), p)


def onepole_hp(x, fc):
	x = np.asarray(x, dtype=np.float64)
	return x - onepole_lp(x, fc)


def dc_block(x, fc=22.0):
	return highpass(x, fc, 0.6)


def svf_tv(x, fc, q=0.7071, mode="lp") -> np.ndarray:
	"""Time-varying TPT state-variable filter (per-sample loop; for short sounds).
	fc and q may be arrays. mode: lp | bp (0 dB peak) | hp | notch."""
	x = np.asarray(x, dtype=np.float64)
	n = len(x)
	fcv = np.broadcast_to(np.asarray(fc, dtype=np.float64), (n,))
	qv = np.broadcast_to(np.asarray(q, dtype=np.float64), (n,))
	g = np.tan(math.pi * np.clip(fcv, 5.0, SR * 0.45) / SR)
	k = 1.0 / np.maximum(qv, 0.05)
	a1 = 1.0 / (1.0 + g * (g + k))
	a2 = g * a1
	a3 = g * a2
	xl = x.tolist()
	a1l = a1.tolist()
	a2l = a2.tolist()
	a3l = a3.tolist()
	kl = np.broadcast_to(k, (n,)).tolist()
	out = [0.0] * n
	ic1 = 0.0
	ic2 = 0.0
	m = {"lp": 0, "bp": 1, "hp": 2, "notch": 3}[mode]
	for i in range(n):
		v3 = xl[i] - ic2
		v1 = a1l[i] * ic1 + a2l[i] * v3
		v2 = ic2 + a2l[i] * ic1 + a3l[i] * v3
		ic1 = 2.0 * v1 - ic1
		ic2 = 2.0 * v2 - ic2
		if m == 0:
			out[i] = v2
		elif m == 1:
			out[i] = kl[i] * v1
		elif m == 2:
			out[i] = xl[i] - kl[i] * v1 - v2
		else:
			out[i] = xl[i] - kl[i] * v1
	return np.asarray(out)


# ---------------------------------------------------------------- STFT processing

def stft_gain(x: np.ndarray, gain_fn, nfft: int = 1024, hop: int = 256, circular: bool = False,
				chunk: int = 2048) -> np.ndarray:
	"""Apply a time-varying spectral gain. gain_fn(t[:,None], f[None,:]) -> (frames, bins).
	t is the frame-centre time in seconds relative to x[0]. With circular=True the
	signal is treated as periodic (len(x) must be a multiple of hop for an exact loop)."""
	x = np.asarray(x, dtype=np.float64)
	n = len(x)
	R = nfft // hop
	win = np.sqrt(0.5 - 0.5 * np.cos(TAU * np.arange(nfft) / nfft))
	pad_front = nfft
	tail = (-(n + 2 * nfft)) % hop + nfft
	if circular:
		reps = int(math.ceil((pad_front + tail) / max(n, 1))) + 1
		ext = np.tile(x, reps + 2)
		xp = np.concatenate([ext[len(ext) - pad_front:], x, ext[:tail]])
	else:
		xp = np.concatenate([np.zeros(pad_front), x, np.zeros(tail)])
	total = len(xp)
	nfr = (total - nfft) // hop + 1
	out_blocks = np.zeros((nfr + R, hop))
	f = np.fft.rfftfreq(nfft, 1.0 / SR)
	for c0 in range(0, nfr, chunk):
		c1 = min(nfr, c0 + chunk)
		idx = (np.arange(c0, c1) * hop)[:, None] + np.arange(nfft)[None, :]
		frames = xp[idx] * win
		X = np.fft.rfft(frames, axis=1)
		tc = ((np.arange(c0, c1) * hop + nfft / 2.0) - pad_front) / SR
		G = gain_fn(tc[:, None], f[None, :])
		Y = np.fft.irfft(X * G, nfft, axis=1) * win
		for r in range(R):
			out_blocks[c0 + r:c1 + r] += Y[:, r * hop:(r + 1) * hop]
	out = out_blocks.reshape(-1)[:total]
	norm = (win ** 2).reshape(R, hop).sum(axis=0).mean()
	return out[pad_front:pad_front + n] / norm


def sweep_band(n: int, rng, fc_pts, bw_pts, amp_pts=None, src: np.ndarray | None = None,
				nfft: int = 512, hop: int = 128, tilt_db: float = 0.0) -> np.ndarray:
	"""Noise through a moving log-Gaussian band: centre fc(t), width bw(t) (octaves, sigma).
	fc_pts / bw_pts / amp_pts are [(t, v), ...] breakpoints (fc interpolated in log)."""
	if src is None:
		src = rng.standard_normal(n)
	ts = np.array([p[0] for p in fc_pts])
	lf = np.log2(np.array([p[1] for p in fc_pts], dtype=np.float64))
	tb = np.array([p[0] for p in bw_pts])
	vb = np.array([p[1] for p in bw_pts], dtype=np.float64)

	def g(t, f):
		fc = 2.0 ** np.interp(t, ts, lf)
		bw = np.interp(t, tb, vb)
		ff = np.maximum(f, 10.0)
		z = np.log2(ff / fc) / bw
		out = np.exp(-0.5 * z * z)
		if tilt_db != 0.0:
			out = out * (ff / fc) ** (tilt_db / 6.0206)
		return out
	y = stft_gain(src, g, nfft=nfft, hop=hop)
	y /= max(float(np.std(y)), 1e-12)
	if amp_pts is not None:
		y *= env_points(n, amp_pts)
	return y


# ---------------------------------------------------------------- oscillators

def phase_from_freq(freq, n: int, phase0: float = 0.0) -> np.ndarray:
	f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
	return phase0 + TAU * np.cumsum(f) / SR


def sine(freq, n: int, phase0: float = 0.0) -> np.ndarray:
	return np.sin(phase_from_freq(freq, n, phase0))


def pitch_drop(n: int, f_start: float, f_end: float, tau: float) -> np.ndarray:
	"""Exponential glide f_start -> f_end with time constant tau (kick-drum style)."""
	t = tvec(n)
	return f_end + (f_start - f_end) * np.exp(-t / max(tau, 1e-4))


def saw(freq, n: int, phase0: float = 0.0) -> np.ndarray:
	ph = phase_from_freq(freq, n, phase0) / TAU
	return 2.0 * (ph - np.floor(ph + 0.5))


def thump(dur: float, f_start: float, f_end: float, tau: float, t60: float, attack: float = 0.0008,
			drive: float = 0.0) -> np.ndarray:
	n = ns(dur)
	y = sine(pitch_drop(n, f_start, f_end, tau), n) * env_exp(n, t60, attack=attack)
	if drive > 0.0:
		y = np.tanh(drive * y) / math.tanh(drive)
	return y


# ---------------------------------------------------------------- modal synthesis

def modal(n: int, modes, rng=None, attack: float = 0.0, beat: float = 0.0, beat_mix: float = 0.5,
			delay: float = 0.0) -> np.ndarray:
	"""Sum of exponentially decaying sinusoids. modes: iterable of (freq, amp, t60[, phase]).
	beat > 0 adds a detuned twin per mode (+-beat Hz random) for shimmer."""
	out = np.zeros(n)
	d0 = int(round(delay * SR))
	for m in modes:
		f, a, t60 = float(m[0]), float(m[1]), float(m[2])
		if f <= 0.0 or f >= SR * 0.47 or a == 0.0:
			continue
		ph = float(m[3]) if len(m) > 3 else (rng.uniform(0, TAU) if rng is not None else 0.0)
		L = min(n - d0, int(t60 * 1.67 * SR) + 64)  # until ~ -100 dB
		if L <= 0:
			continue
		t = np.arange(L) / SR
		e = np.exp(-LN1000 * t / t60)
		if beat > 0.0 and rng is not None:
			df = rng.uniform(0.35, 1.0) * beat * (1 if rng.random() < 0.5 else -1)
			s = (1.0 - beat_mix) * np.sin(TAU * f * t + ph) + beat_mix * np.sin(TAU * (f + df) * t + ph + rng.uniform(0, TAU))
		else:
			s = np.sin(TAU * f * t + ph)
		out[d0:d0 + L] += a * e * s
	if attack > 0.0:
		out *= np.clip((tvec(n) - delay) / attack, 0.0, 1.0)
	return out


def modal_glide(n: int, modes, glide_pts, rng=None) -> np.ndarray:
	"""Modal bank whose frequencies are all scaled by a common glide factor(t)."""
	t = tvec(n)
	gl = np.interp(t, [p[0] for p in glide_pts], [p[1] for p in glide_pts])
	out = np.zeros(n)
	for m in modes:
		f, a, t60 = float(m[0]), float(m[1]), float(m[2])
		if f * float(np.max(gl)) >= SR * 0.47:
			continue
		ph = rng.uniform(0, TAU) if rng is not None else 0.0
		out += a * np.exp(-LN1000 * t / t60) * np.sin(TAU * f * np.cumsum(gl) / SR + ph)
	return out


def mallet_gain(f: float, hardness_hz: float, order: float = 2.0) -> float:
	return 1.0 / math.sqrt(1.0 + (f / hardness_hz) ** order)


# ---------------------------------------------------------------- Karplus-Strong

def karplus(freq_curve, n: int, excitation: np.ndarray, t60: float = 2.5, bright: float = 0.6,
			t60_hf: float = 0.0) -> np.ndarray:
	"""Karplus-Strong string with a time-varying (fractional) loop length.
	freq_curve: scalar or per-sample array (Hz). excitation is added into the loop.
	bright in (0,1]: loop low-pass mix (1 = brightest). t60: decay of the fundamental."""
	fcv = np.broadcast_to(np.asarray(freq_curve, dtype=np.float64), (n,))
	D = SR / fcv - (1.0 - bright)  # the 2-tap loop low-pass adds (1-bright) samples of delay
	D = np.maximum(D, 2.0)
	maxd = int(np.max(D)) + 4
	size = 1
	while size < maxd + 2:
		size <<= 1
	mask = size - 1
	buf = [0.0] * size
	exc = np.zeros(n)
	exc[:min(n, len(excitation))] = excitation[:n]
	ex = exc.tolist()
	Dl = D.tolist()
	# per-period loss so that the fundamental decays to -60 dB after t60
	g = (10.0 ** (-3.0 / (np.maximum(t60, 0.05) * fcv))).tolist()
	out = [0.0] * n
	prev = 0.0
	b = float(bright)
	w = 0
	for i in range(n):
		d = Dl[i]
		di = int(d)
		fr = d - di
		r0 = buf[(w - di) & mask]
		r1 = buf[(w - di - 1) & mask]
		rd = r0 + (r1 - r0) * fr
		lp = b * rd + (1.0 - b) * prev
		prev = rd
		y = ex[i] + g[i] * lp
		buf[w & mask] = y
		out[i] = y
		w += 1
	return np.asarray(out)


# ---------------------------------------------------------------- reverb

def _log_bands(f: np.ndarray, centers) -> list:
	"""Partition-of-unity raised-cosine masks on a log2 axis (octave spaced centres)."""
	lf = np.log2(np.maximum(f, 1.0))
	lc = np.log2(np.asarray(centers, dtype=np.float64))
	masks = []
	for i, c in enumerate(lc):
		z = lf - c
		m = np.cos(0.5 * math.pi * np.clip(z, -1.0, 1.0)) ** 2
		if i == 0:
			m[lf < c] = 1.0
		if i == len(lc) - 1:
			m[lf > c] = 1.0
		masks.append(m)
	return masks


def make_ir(rt60: float, rng, length: float = 0.0, predelay: float = 0.012, lf_ratio: float = 1.15,
			hf_ratio: float = 0.45, er_count: int = 14, er_span: float = 0.06, er_level: float = 0.55,
			stereo: bool = True, brightness: float = 1.0, build: float = 0.02) -> np.ndarray:
	"""Synthesised room impulse response, frequency dependent decay. Returns (n, 2) or (n,)."""
	if length <= 0.0:
		length = rt60 * 1.15 + predelay + 0.05
	n = ns(length)
	t = tvec(n)
	centers = [63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
	ratios = []
	for c in centers:
		if c <= 500:
			r = lf_ratio
		elif c <= 1000:
			r = 1.0
		else:
			k = math.log2(c / 1000.0) / 4.0
			r = 1.0 + (hf_ratio - 1.0) * min(1.0, k)
		ratios.append(r)
	f = np.fft.rfftfreq(n, 1.0 / SR)
	masks = _log_bands(f, centers)
	tilt = np.ones_like(f)
	if brightness != 1.0:
		tilt = np.clip((np.maximum(f, 100.0) / 2000.0) ** (math.log2(brightness) / 3.0), 0.05, 4.0)
	chans = 2 if stereo else 1
	out = np.zeros((n, chans))
	pd = int(predelay * SR)
	for ch in range(chans):
		X = np.fft.rfft(rng.standard_normal(n)) * tilt
		diffuse = np.zeros(n)
		for m, r in zip(masks, ratios):
			band = np.fft.irfft(X * m, n)
			diffuse += band * np.exp(-LN1000 * t / (rt60 * r))
		onset = np.clip((t - predelay) / max(build, 1e-3), 0.0, 1.0) ** 1.5
		diffuse *= onset
		er = np.zeros(n)
		for k in range(er_count):
			dt_ = predelay + rng.uniform(0.0, er_span) * (k + 1) / er_count
			i = int(dt_ * SR)
			if i < n:
				er[i] += rng.choice([-1.0, 1.0]) * er_level * (1.0 - 0.6 * k / er_count) * rng.uniform(0.5, 1.0)
		er = lowpass(er, 6000.0 * brightness)
		h = diffuse / max(float(np.sqrt(np.sum(diffuse ** 2))), 1e-12) + er * 0.35
		h[:pd] = 0.0
		out[:, ch] = h
	out /= max(float(np.sqrt(np.sum(out ** 2) / chans)), 1e-12)
	return out if stereo else out[:, 0]


def fftconvolve(x: np.ndarray, h: np.ndarray) -> np.ndarray:
	n = len(x) + len(h) - 1
	N = smooth_fast_len(n)
	return np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(h, N), N)[:n]


def circ_convolve(x: np.ndarray, h: np.ndarray) -> np.ndarray:
	n = len(x)
	if len(h) > n:
		hh = np.zeros(n)
		for s in range(0, len(h), n):
			seg = h[s:s + n]
			hh[:len(seg)] += seg
		h = hh
	return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h, n), n)


def reverb(x: np.ndarray, ir: np.ndarray, wet: float, dry: float = 1.0, keep_len: bool = False) -> np.ndarray:
	"""Mono in, mono out convolution reverb (uses first IR channel if stereo)."""
	h = ir[:, 0] if ir.ndim == 2 else ir
	w = fftconvolve(x, h)
	y = np.zeros(len(w))
	y[:len(x)] += dry * x
	y += wet * w
	if keep_len:
		return y[:len(x)]
	return y


# ---------------------------------------------------------------- dynamics / shaping

def sat(x: np.ndarray, drive: float = 1.0) -> np.ndarray:
	if drive <= 0:
		return x
	return np.tanh(drive * x) / math.tanh(drive)


def asym_sat(x: np.ndarray, drive: float = 1.5, bias: float = 0.2) -> np.ndarray:
	y = np.tanh(drive * (x + bias)) - math.tanh(drive * bias)
	return y / max(float(np.max(np.abs(y))), 1e-12) * max(float(np.max(np.abs(x))), 1e-12)


def normalize(x: np.ndarray, peak_db: float = -3.0) -> np.ndarray:
	p = float(np.max(np.abs(x)))
	if p <= 0:
		return x
	return x * (db2a(peak_db) / p)


def limiter(x: np.ndarray, ceiling_db: float = -3.0, release_ms: float = 80.0, lookahead_ms: float = 1.5) -> np.ndarray:
	"""Look-ahead peak limiter (instant attack via look-ahead minimum, exponential release)."""
	from numpy.lib.stride_tricks import sliding_window_view
	ceil = float(db2a(ceiling_db))
	a = np.abs(x)
	need = np.minimum(1.0, ceil / np.maximum(a, 1e-12))
	la = max(2, int(SR * lookahead_ms / 1000.0))
	padded = np.concatenate([need, np.ones(la)])
	gmin = sliding_window_view(padded, la + 1).min(axis=1)[:len(x)]
	# causal box smoothing: the gain ramps over `la` samples and reaches the
	# required value exactly at the peak (no gain steps -> no clicks)
	gpad = np.concatenate([np.full(la - 1, gmin[0]), gmin])
	gs = np.convolve(gpad, np.ones(la) / la, mode="valid")
	rel = math.exp(-1.0 / (SR * release_ms / 1000.0))
	gl = gs.tolist()
	out = [1.0] * len(gl)
	g = 1.0
	for i, v in enumerate(gl):
		g = v if v < g else (v + (g - v) * rel)
		out[i] = g
	return x * np.asarray(out)


def trim_tail(x: np.ndarray, floor_db: float = -72.0, keep_ms: float = 30.0) -> np.ndarray:
	a = np.abs(x)
	thr = float(db2a(floor_db)) * max(float(np.max(a)), 1e-12)
	idx = np.nonzero(a > thr)[0]
	if len(idx) == 0:
		return x
	end = min(len(x), int(idx[-1] + SR * keep_ms / 1000.0))
	return x[:end]


def pan_stereo(mono: np.ndarray, pan, itd_ms: float = 0.35) -> np.ndarray:
	"""Constant-power pan (-1..1) with a small inter-aural delay on the far side."""
	p = float(np.clip(pan, -1.0, 1.0))
	th = (p + 1.0) * math.pi / 4.0
	gl, gr = math.cos(th), math.sin(th)
	d = int(round(abs(p) * itd_ms * SR / 1000.0))
	L = gl * mono
	R = gr * mono
	if d > 0:
		if p > 0:
			L = np.concatenate([np.zeros(d), L])[:len(mono) + d]
			R = np.concatenate([R, np.zeros(d)])
		else:
			R = np.concatenate([np.zeros(d), R])[:len(mono) + d]
			L = np.concatenate([L, np.zeros(d)])
	return np.stack([L, R], axis=1)


def place_wrap(buf: np.ndarray, x: np.ndarray, pos: int) -> None:
	"""Add x (mono or stereo) into buf at pos with wrap-around (for seamless loops)."""
	L = buf.shape[0]
	pos %= L
	n = x.shape[0]
	while n > 0:
		e = min(L, pos + n)
		k = e - pos
		buf[pos:e] += x[:k]
		x = x[k:]
		n -= k
		pos = 0


# ---------------------------------------------------------------- loudness (ITU-R BS.1770)

def _k_weight(x: np.ndarray) -> np.ndarray:
	G = 3.99984385397
	Q = 0.7071752369554193
	fc = 1681.9744509555319
	A = 10 ** (G / 40.0)
	w0 = TAU * fc / SR
	c = math.cos(w0)
	alpha = math.sin(w0) / (2.0 * Q)
	sa = 2 * math.sqrt(A) * alpha
	b = (A * ((A + 1) + (A - 1) * c + sa), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - sa))
	a = ((A + 1) - (A - 1) * c + sa, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - sa)
	y = biquad(x, b, a)
	Q2 = 0.5003270373253953
	fc2 = 38.13547087613982
	w0 = TAU * fc2 / SR
	c = math.cos(w0)
	alpha = math.sin(w0) / (2.0 * Q2)
	b = ((1 + c) / 2, -(1 + c), (1 + c) / 2)
	a = (1 + alpha, -2 * c, 1 - alpha)
	return biquad(y, b, a)


def _block_ms(x2: np.ndarray, win: float, hop: float) -> np.ndarray:
	"""Mean-square per block for a (n, ch) K-weighted signal, summed over channels."""
	n = x2.shape[0]
	W = int(win * SR)
	H = int(hop * SR)
	if n < W:
		return np.array([np.sum(np.mean(x2 ** 2, axis=0))])
	cs = np.concatenate([np.zeros((1, x2.shape[1])), np.cumsum(x2 ** 2, axis=0)])
	starts = np.arange(0, n - W + 1, H)
	ms = (cs[starts + W] - cs[starts]) / W
	return ms.sum(axis=1)


def loudness(x: np.ndarray) -> dict:
	"""Integrated (gated), momentary max and short-term stats, in LUFS."""
	xx = x if x.ndim == 2 else x[:, None]
	kw = np.stack([_k_weight(xx[:, c]) for c in range(xx.shape[1])], axis=1)
	ms = _block_ms(kw, 0.4, 0.1)
	lk = -0.691 + 10 * np.log10(np.maximum(ms, 1e-20))
	gated = ms[lk > -70.0]
	if len(gated) == 0:
		integ = -120.0
	else:
		rel = -0.691 + 10 * np.log10(np.mean(gated)) - 10.0
		g2 = gated[(-0.691 + 10 * np.log10(gated)) > rel]
		integ = -0.691 + 10 * np.log10(np.mean(g2)) if len(g2) else -120.0
	st = _block_ms(kw, 3.0, 1.0) if xx.shape[0] > 3 * SR else ms
	lst = -0.691 + 10 * np.log10(np.maximum(st, 1e-20))
	return {"integrated": float(integ), "momentary_max": float(np.max(lk)),
			"short_min": float(np.min(lst)), "short_max": float(np.max(lst))}


# ---------------------------------------------------------------- analysis helpers

def spectral_centroid(x: np.ndarray) -> float:
	X = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
	f = np.fft.rfftfreq(len(x), 1.0 / SR)
	return float(np.sum(f * X) / max(float(np.sum(X)), 1e-20))


def band_split(x: np.ndarray, edges=(150, 600, 2500, 8000)) -> list:
	X = np.abs(np.fft.rfft(x)) ** 2
	f = np.fft.rfftfreq(len(x), 1.0 / SR)
	tot = max(float(np.sum(X)), 1e-20)
	out = []
	lo = 0.0
	for e in list(edges) + [SR]:
		out.append(float(np.sum(X[(f >= lo) & (f < e)]) / tot))
		lo = e
	return out


def env_profile(x: np.ndarray, frame_ms: float = 10.0) -> np.ndarray:
	W = max(1, int(SR * frame_ms / 1000.0))
	n = len(x) // W
	if n == 0:
		return np.array([float(a2db(np.sqrt(np.mean(x ** 2))))])
	r = np.sqrt(np.mean(x[:n * W].reshape(n, W) ** 2, axis=1))
	return a2db(r)
