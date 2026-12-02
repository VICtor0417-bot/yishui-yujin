"""amb_recipes.py - seamless stereo ambience loops built by circular synthesis.

Every layer is exactly periodic over the loop length N, so the end of the file
flows straight into its start (equivalent to a perfect tail->head crossfade,
with no level dip and no doubled events):
  * noise is shaped in the frequency domain or by a circular STFT,
  * control signals (gusts, flow, activity) are periodic random curves,
  * continuous oscillators are fitted to an integer number of cycles,
  * discrete events (birds, drips, steps, crackles) are placed with wrap-around,
  * reverb is circular convolution, causal IIR stages use a wrapped warm-up.
Each recipe(n, rng) returns a float (n, 2) array at an arbitrary level; the
builder normalises loudness, limits peaks, and encodes OGG Vorbis.
"""
from __future__ import annotations

import math
import zlib
import numpy as np

import dsp
from dsp import SR, TAU, ns, tvec

AMB: dict = {}


def amb(aid: str, dur: float, desc: str = ""):
	def deco(fn):
		AMB[aid] = {"fn": fn, "dur": dur, "desc": desc}
		return fn
	return deco


def loop_len(sec: float) -> int:
	"""Loop length: 4096 * (5-smooth integer) samples, so FFTs are fast and STFT hops divide it."""
	return 4096 * dsp.smooth_fast_len(int(math.ceil(sec * SR / 4096.0)))


# ================================================================ circular helpers

def at(sig: np.ndarray, t, n: int):
	i = np.mod(np.round(np.asarray(t) * SR).astype(np.int64), n)
	return sig[i]


def ctrl(n: int, rng, rate: float, cr: float = 40.0) -> np.ndarray:
	"""Periodic smooth random control (mean 0, std 1) with energy below ~rate Hz."""
	return dsp.lfo_noise(n, rng, rate, ctrl_rate=cr)


def logistic(x):
	return 1.0 / (1.0 + np.exp(-x))


def cfilt(x: np.ndarray, fn, warm: int = SR) -> np.ndarray:
	"""Apply a causal process to a periodic signal (mono or (n,2)) keeping it periodic."""
	n = x.shape[0]
	w = min(n, warm)
	if x.ndim == 2:
		return np.stack([cfilt(x[:, c], fn, warm) for c in range(x.shape[1])], axis=1)
	y = fn(np.concatenate([x[n - w:], x]))
	return y[w:w + n]


def fit_freq(f: float, n: int) -> float:
	T = n / SR
	return max(1, round(f * T)) / T


def periodic_phase(fcurve, n: int, phase0: float = 0.0) -> np.ndarray:
	f = np.array(np.broadcast_to(np.asarray(fcurve, dtype=np.float64), (n,)))
	cyc = float(np.sum(f)) / SR
	k = max(1, round(cyc))
	f *= k / cyc
	return phase0 + TAU * np.cumsum(f) / SR


def stereo_white(n: int, rng, corr: float):
	c = rng.standard_normal(n)
	a = math.sqrt(corr)
	b = math.sqrt(1.0 - corr)
	return a * c + b * rng.standard_normal(n), a * c + b * rng.standard_normal(n)


def spectral_bed(n: int, rng, gain_fn, corr: float = 0.3, nfft: int = 4096, hop: int = 1024) -> np.ndarray:
	"""Stereo noise through a time-varying spectral gain (circular STFT). Unit-ish RMS."""
	l, r = stereo_white(n, rng, corr)
	L = dsp.stft_gain(l, gain_fn, nfft=nfft, hop=hop, circular=True)
	R = dsp.stft_gain(r, gain_fn, nfft=nfft, hop=hop, circular=True)
	y = np.stack([L, R], axis=1)
	return y / max(float(np.std(y)), 1e-12)


def static_bed(n: int, rng, mag_fn, corr: float = 0.3) -> np.ndarray:
	c = dsp.shaped_noise(n, rng, mag_fn)
	a = math.sqrt(corr)
	b = math.sqrt(1.0 - corr)
	return np.stack([a * c + b * dsp.shaped_noise(n, rng, mag_fn), a * c + b * dsp.shaped_noise(n, rng, mag_fn)], axis=1)


def poisson_idx(n: int, rng, rate) -> np.ndarray:
	"""Inhomogeneous Poisson event positions (sample indices) for rate (events/s, scalar or per sample)."""
	r = np.broadcast_to(np.asarray(rate, dtype=np.float64), (n,))
	cum = np.cumsum(r) / SR
	total = float(cum[-1])
	k = int(rng.poisson(max(total, 0.0)))
	if k == 0:
		return np.zeros(0, dtype=np.int64)
	u = np.sort(rng.uniform(0.0, total, k))
	return np.clip(np.searchsorted(cum, u), 0, n - 1).astype(np.int64)


def scatter_kernel(n: int, idx: np.ndarray, amps: np.ndarray, pans: np.ndarray, kernel: np.ndarray) -> np.ndarray:
	"""Sum of kernel copies at idx (wrap-around) with per-event gain and constant-power pan -> (n, 2)."""
	out = np.zeros((n, 2))
	E = len(idx)
	if E == 0:
		return out
	L = len(kernel)
	th = (np.clip(pans, -1.0, 1.0) + 1.0) * (math.pi / 4.0)
	gl = amps * np.cos(th)
	gr = amps * np.sin(th)
	step = max(1, 3_000_000 // max(L, 1))
	ar = np.arange(L)
	for s in range(0, E, step):
		e = min(E, s + step)
		pos = ((idx[s:e, None] + ar[None, :]) % n).ravel()
		out[:, 0] += np.bincount(pos, weights=(gl[s:e, None] * kernel[None, :]).ravel(), minlength=n)
		out[:, 1] += np.bincount(pos, weights=(gr[s:e, None] * kernel[None, :]).ravel(), minlength=n)
	return out


def put(buf: np.ndarray, x: np.ndarray, t: float, pan: float = 0.0, gain: float = 1.0) -> None:
	"""Place a mono event at time t (s) with pan, wrapping around the loop."""
	if x.ndim == 1:
		st = dsp.pan_stereo(x * gain, pan)
	else:
		st = x * gain
	dsp.place_wrap(buf, st, int(round(t * SR)))


def creverb(x: np.ndarray, ir2: np.ndarray, wet: float, dry: float = 1.0) -> np.ndarray:
	out = dry * x
	for c in range(2):
		out[:, c] = out[:, c] + wet * dsp.circ_convolve(x[:, c], ir2[:, c % ir2.shape[1]])
	return out


_IR_CACHE: dict = {}


def ir2(kind: str) -> np.ndarray:
	specs = {
		"outdoor": dict(rt60=1.1, predelay=0.025, er_count=6, er_span=0.15, hf_ratio=0.3, lf_ratio=0.8, er_level=0.7),
		"valley": dict(rt60=2.4, predelay=0.06, er_count=8, er_span=0.3, hf_ratio=0.3, lf_ratio=0.9, er_level=0.8),
		"street": dict(rt60=0.9, predelay=0.012, er_count=12, er_span=0.08, hf_ratio=0.4, lf_ratio=0.9),
		"palace": dict(rt60=3.6, predelay=0.035, er_count=20, er_span=0.12, hf_ratio=0.35, lf_ratio=1.25),
		"room": dict(rt60=0.6, predelay=0.006, er_count=12, er_span=0.03, hf_ratio=0.45),
	}
	if kind not in _IR_CACHE:
		r = np.random.default_rng(zlib.crc32(("amb_ir_" + kind).encode()))
		_IR_CACHE[kind] = dsp.make_ir(rng=r, stereo=True, **specs[kind])
	return _IR_CACHE[kind]


def unit_rms(x: np.ndarray) -> np.ndarray:
	return x / max(float(np.sqrt(np.mean(x ** 2))), 1e-12)


def pan_loop(x: np.ndarray, pan: float, itd_ms: float = 0.3) -> np.ndarray:
	"""Constant-power pan of a periodic mono signal; the inter-aural delay is circular."""
	th = (float(np.clip(pan, -1.0, 1.0)) + 1.0) * math.pi / 4.0
	L = math.cos(th) * x
	R = math.sin(th) * x
	d = int(round(abs(pan) * itd_ms * SR / 1000.0))
	if d > 0:
		if pan > 0:
			L = np.roll(L, d)
		else:
			R = np.roll(R, d)
	return np.stack([L, R], axis=1)


# ---- perceptual (BS.1770 K-weighted) layer levels, so the mix is set in LU, not by RMS

def lufs_i(x: np.ndarray) -> float:
	return dsp.loudness(x)["integrated"]


def lufs_m(x: np.ndarray) -> float:
	"""Max momentary (400 ms) loudness: the level of the loudest moment of a sparse event layer."""
	xx = x if x.ndim == 2 else x[:, None]
	kw = np.stack([dsp._k_weight(xx[:, c]) for c in range(xx.shape[1])], axis=1)
	ms = dsp._block_ms(kw, 0.4, 0.1)
	return float(-0.691 + 10.0 * np.log10(max(float(np.max(ms)), 1e-20)))


def set_i(x: np.ndarray, target: float) -> np.ndarray:
	"""Scale a continuous layer to an integrated loudness (LUFS / LU relative)."""
	return x * 10.0 ** ((target - lufs_i(x)) / 20.0)


def set_m(x: np.ndarray, target: float) -> np.ndarray:
	"""Scale a sparse event layer so its loudest moment sits at target."""
	return x * 10.0 ** ((target - lufs_m(x)) / 20.0)


REF = -30.0  # every recipe mixes its layers relative to this reference loudness


def db(v: float) -> float:
	return float(10.0 ** (v / 20.0))


def pick_times(rng, T: float, count: int, min_gap: float, avoid=None) -> list:
	"""count event start times in [0, T) with a circular minimum gap (best effort)."""
	ts: list = []
	tries = 0
	while len(ts) < count and tries < count * 200:
		tries += 1
		t = float(rng.uniform(0.0, T))
		ok = True
		for u in ts + (avoid or []):
			d = abs(t - u) % T
			if min(d, T - d) < min_gap:
				ok = False
				break
		if ok:
			ts.append(t)
	return sorted(ts)


# ================================================================ event synthesisers

def tone_path(rng, dur: float, fpts, apts, harm2: float = 0.05, harm3: float = 0.0, am=None, jitter: float = 0.0) -> np.ndarray:
	"""Whistled tone: log-frequency path fpts [(frac, Hz)], amplitude path apts [(frac, a)]."""
	n = ns(dur)
	t = tvec(n)
	tf = np.array([p[0] for p in fpts]) * dur
	f = 2.0 ** np.interp(t, tf, np.log2([p[1] for p in fpts]))
	if jitter > 0.0:
		f = f * (1.0 + jitter * dsp.lfo_noise(n, rng, 40.0, ctrl_rate=2000.0))
	ph = dsp.phase_from_freq(f, n, rng.uniform(0, TAU))
	y = np.sin(ph) + harm2 * np.sin(2.0 * ph + 0.3) + harm3 * np.sin(3.0 * ph + 0.7)
	if am is not None:
		y = y * (1.0 - am[1] + am[1] * (0.5 + 0.5 * np.sin(TAU * am[0] * t)))
	e = np.interp(t, np.array([p[0] for p in apts]) * dur, [p[1] for p in apts])
	return y * e


def swallow_phrase(rng) -> np.ndarray:
	"""Barn-swallow twitter: quick up/down/chevron notes, ending in a short buzz."""
	b = np.zeros(ns(3.0))
	t = 0.0
	for _ in range(int(rng.integers(7, 14))):
		typ = rng.choice(["up", "down", "chev", "trill"], p=[0.3, 0.28, 0.32, 0.1])
		if typ == "up":
			d = rng.uniform(0.025, 0.05)
			x = tone_path(rng, d, [(0, rng.uniform(2800, 3800)), (1, rng.uniform(5200, 7000))], [(0, 0), (0.2, 1), (0.8, 0.8), (1, 0)])
		elif typ == "down":
			d = rng.uniform(0.02, 0.045)
			x = tone_path(rng, d, [(0, rng.uniform(6000, 7500)), (1, rng.uniform(3200, 4200))], [(0, 0), (0.15, 1), (0.7, 0.7), (1, 0)])
		elif typ == "chev":
			d = rng.uniform(0.035, 0.065)
			x = tone_path(rng, d, [(0, rng.uniform(3000, 3600)), (0.5, rng.uniform(5500, 6800)), (1, rng.uniform(3300, 4000))], [(0, 0), (0.2, 1), (0.8, 0.9), (1, 0)])
		else:
			d = rng.uniform(0.07, 0.12)
			x = tone_path(rng, d, [(0, 5200), (1, 4800)], [(0, 0), (0.1, 1), (0.9, 0.8), (1, 0)], am=(rng.uniform(55, 75), 0.95))
		mix_at(b, x, t, rng.uniform(0.5, 1.0))
		t += d + rng.uniform(0.018, 0.06)
	if rng.random() < 0.75:
		d = rng.uniform(0.14, 0.26)
		x = tone_path(rng, d, [(0, rng.uniform(4100, 4600)), (1, rng.uniform(3700, 4100))], [(0, 0), (0.1, 1), (0.85, 0.7), (1, 0)],
						am=(rng.uniform(180, 280), 0.9), harm2=0.25)
		mix_at(b, x, t + 0.03, 0.55)
		t += d + 0.03
	return b[:ns(t + 0.05)]


def hwamei_phrase(rng) -> np.ndarray:
	"""Melodious whistled phrase (laughingthrush-like): slides and repeated notes."""
	b = np.zeros(ns(3.5))
	t = 0.0
	base = rng.uniform(1700, 2300)
	for _ in range(int(rng.integers(4, 8))):
		d = rng.uniform(0.09, 0.24)
		f0 = base * 2 ** rng.uniform(-0.2, 0.75)
		f1 = f0 * 2 ** rng.uniform(-0.45, 0.45)
		reps = 2 if rng.random() < 0.35 else 1
		for _r in range(reps):
			x = tone_path(rng, d, [(0, f0), (0.6, (f0 * f1) ** 0.5 * 1.04), (1, f1)], [(0, 0), (0.12, 1), (0.75, 0.85), (1, 0)],
							harm2=0.08, jitter=0.004)
			mix_at(b, x, t, rng.uniform(0.6, 1.0))
			t += d + rng.uniform(0.03, 0.08)
	return b[:ns(t + 0.05)]


def cuckoo_call(rng) -> np.ndarray:
	"""Distant four-note cuckoo (si sheng du juan), repeated twice."""
	b = np.zeros(ns(6.0))
	t = 0.0
	pitches = np.array([1070.0, 1040.0, 990.0, 800.0]) * rng.uniform(0.97, 1.03)
	for rep in range(int(rng.integers(2, 4))):
		for i, f in enumerate(pitches):
			d = 0.17 if i < 3 else 0.24
			x = tone_path(rng, d, [(0, f * 1.02), (0.3, f), (1, f * 0.95)], [(0, 0), (0.15, 1), (0.7, 0.8), (1, 0)], harm2=0.12, harm3=0.03, jitter=0.002)
			mix_at(b, x, t, 1.0 if i != 1 else 0.85)
			t += d + 0.085
		t += rng.uniform(1.2, 1.7)
	return b[:ns(t)]


def reed_warbler(rng) -> np.ndarray:
	"""Chattering reed-warbler song: repeated raspy note pairs."""
	b = np.zeros(ns(4.0))
	t = 0.0
	for _ in range(int(rng.integers(4, 8))):
		f = rng.uniform(2200, 4200)
		reps = int(rng.integers(2, 4))
		d = rng.uniform(0.04, 0.08)
		for _r in range(reps):
			x = tone_path(rng, d, [(0, f * 0.85), (0.4, f * 1.15), (1, f * 0.9)], [(0, 0), (0.2, 1), (0.8, 0.7), (1, 0)],
							am=(rng.uniform(90, 160), 0.7), harm2=0.3, harm3=0.1)
			mix_at(b, x, t, rng.uniform(0.6, 1.0))
			t += d + rng.uniform(0.03, 0.05)
		t += rng.uniform(0.05, 0.14)
	return b[:ns(t + 0.05)]


def hawk_cry(rng) -> np.ndarray:
	"""Distant raptor 'kee-ahh': a hoarse descending scream."""
	d = rng.uniform(0.9, 1.3)
	x = tone_path(rng, d, [(0, 2500), (0.12, 3300), (0.5, 2900), (1, 1900)], [(0, 0), (0.1, 1), (0.6, 0.75), (1, 0)],
					harm2=0.35, harm3=0.15, jitter=0.012)
	x += 0.25 * dsp.band_noise(len(x), rng, 2000, 4500) * np.abs(x)
	return x


def owl_hoot(rng) -> np.ndarray:
	b = np.zeros(ns(2.6))
	f = rng.uniform(370, 420)
	x1 = tone_path(rng, 0.38, [(0, f * 0.96), (0.3, f), (1, f * 0.97)], [(0, 0), (0.3, 1), (0.7, 0.8), (1, 0)], harm2=0.06, jitter=0.002)
	x2 = tone_path(rng, 0.9, [(0, f * 0.97), (0.2, f * 1.01), (1, f * 0.93)], [(0, 0), (0.15, 0.6), (0.3, 1), (0.6, 0.85), (1, 0)], harm2=0.06, jitter=0.003, am=(9.0, 0.35))
	mix_at(b, x1, 0.0, 0.8)
	mix_at(b, x2, 0.62, 1.0)
	return dsp.lowpass(b, 900.0)


def frog_bout(rng) -> np.ndarray:
	"""A few pulsed croaks (distant pond frog)."""
	b = np.zeros(ns(3.0))
	t = 0.0
	f0 = rng.uniform(240, 420)
	for _ in range(int(rng.integers(3, 7))):
		d = rng.uniform(0.12, 0.26)
		n = ns(d)
		tt = tvec(n)
		pr = rng.uniform(45, 75)
		ph = dsp.phase_from_freq(f0 * (1.0 + 0.04 * tt / d), n)
		src = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph) + 0.15 * np.sin(4 * ph)
		pulse = (0.5 - 0.5 * np.cos(TAU * pr * tt)) ** 2
		e = np.interp(tt, [0, 0.15 * d, 0.7 * d, d], [0, 1, 0.8, 0])
		x = src * pulse * e
		x = dsp.peak_eq(x, f0 * 3.0, 1.5, 6.0)
		mix_at(b, x, t, rng.uniform(0.6, 1.0))
		t += d + rng.uniform(0.12, 0.35)
	return b[:ns(t + 0.05)]


def bubble(rng, f0: float, xi: float = 0.3, delta: float = 0.03) -> np.ndarray:
	damp = math.pi * f0 * delta
	d = min(0.2, 6.5 / damp)
	n = ns(d)
	t = tvec(n)
	y = np.sin(dsp.phase_from_freq(f0 * (1.0 + xi * damp * t), n)) * np.exp(-damp * t)
	return y * np.clip(t / 0.0004, 0.0, 1.0)


def bubble_bank(rng, count: int, flo: float, fhi: float, xi=(0.1, 0.6), delta=(0.02, 0.05)) -> list:
	fs = np.exp(np.linspace(math.log(flo), math.log(fhi), count))
	return [bubble(rng, float(f) * rng.uniform(0.97, 1.03), rng.uniform(*xi), rng.uniform(*delta)) for f in fs]


def grain(rng, dur: float, lo: float, hi: float, t60: float, attack: float = 0.0002) -> np.ndarray:
	n = ns(dur)
	x = dsp.band_noise(n, rng, lo, hi) * dsp.env_exp(n, t60, attack=attack)
	return x / max(float(np.max(np.abs(x))), 1e-12)


def lap_event(rng, strength: float = 1.0, dur: float = 1.8) -> np.ndarray:
	"""A small wave lapping on a bank / hull: wash swell + crest splash bubbles + suck-back."""
	n = ns(dur)
	t = tvec(n)
	rise = rng.uniform(0.25, 0.45)
	e = np.where(t < rise, (0.5 - 0.5 * np.cos(math.pi * np.clip(t / rise, 0, 1))) ** 1.5, np.exp(-(t - rise) / rng.uniform(0.25, 0.45)))
	wash = dsp.band_noise(n, rng, 180, 2600, slope=-2.5) * e
	y = 0.6 * wash / max(float(np.max(np.abs(wash))), 1e-9)
	for _ in range(int(rng.integers(10, 28))):
		tb = rise + rng.normal(0.02, 0.09)
		if 0.0 < tb < dur - 0.1:
			bb = bubble(rng, math.exp(rng.uniform(math.log(450), math.log(2400))), rng.uniform(0.2, 0.8))
			mix_at(y, bb, tb, rng.uniform(0.05, 0.22))
	mix_at(y, dsp.thump(0.12, 160, 95, 0.02, 0.06, attack=0.008), rise - 0.01, 0.18)
	back = dsp.band_noise(n, rng, 300, 1800) * np.interp(t, [0, rise + 0.3, rise + 0.6, rise + 1.1, dur], [0, 0, 0.18, 0, 0])
	y = y + back
	return strength * y


def step_event(rng, surface: str = "stone", amp: float = 1.0) -> np.ndarray:
	"""Single footstep (heel + toe) for background use."""
	b = np.zeros(ns(0.25))
	if surface == "stone":
		heel = dsp.thump(0.07, 150, 95, 0.01, 0.035, attack=0.0015) * 0.8
		heel = heel + 0.35 * dsp.pad_to(grain(rng, 0.01, 1500, 6000, 0.004), len(heel))
		toe = dsp.thump(0.05, 170, 110, 0.008, 0.025, attack=0.0015) * 0.45
		toe = toe + 0.25 * dsp.pad_to(grain(rng, 0.008, 1800, 7000, 0.003), len(toe))
	else:
		heel = dsp.thump(0.08, 120, 75, 0.012, 0.045, attack=0.003) * 0.8
		heel = heel + 0.25 * dsp.pad_to(grain(rng, 0.04, 600, 4000, 0.02, attack=0.002), len(heel))
		toe = 0.4 * dsp.pad_to(grain(rng, 0.05, 500, 3500, 0.025, attack=0.003), len(heel))
	mix_at(b, heel, 0.0)
	mix_at(b, toe, rng.uniform(0.03, 0.05))
	return amp * b


def ping(rng, f: float, t60: float, ratio2: float = 2.7) -> np.ndarray:
	n = ns(t60 * 1.3 + 0.01)
	return dsp.modal(n, [(f, 1.0, t60), (f * ratio2, 0.35, t60 * 0.5)], rng, attack=0.0002)


def mix_at(buf, x, t, gain=1.0):
	return dsp.mix_at(buf, x, t, gain)


# ================================================================ wind toolkit

def gust_curve(n: int, rng, slow: float = 0.02, mid: float = 0.07, fast: float = 0.25, bias: float = -0.2,
				sharp: float = 1.8, w=(0.7, 0.6, 0.3)) -> np.ndarray:
	c = w[0] * ctrl(n, rng, slow, 10.0) + w[1] * ctrl(n, rng, mid, 20.0) + w[2] * ctrl(n, rng, fast, 40.0)
	c = c / max(float(np.std(c)), 1e-9)
	return logistic(sharp * (c + bias))


def wind_bed(n: int, rng, g: np.ndarray, fl: float = 60.0, fh=(350.0, 1800.0), amp_db=(-16.0, 0.0), slope_db: float = -3.0,
				whistles=(), corr: float = 0.25, nfft: int = 4096, hop: int = 1024, fh_order: float = 3.0) -> np.ndarray:
	"""Gust-driven wind: the low-pass corner and level follow g(t) in 0..1.
	whistles: [(f_lo, f_hi, sigma_oct, level, power)] narrow resonances whose frequency tracks the gust."""
	lfh0 = math.log2(fh[0])
	lfh1 = math.log2(fh[1])

	def gain(t, f):
		gg = at(g, t, n)
		ff = np.maximum(f, 15.0)
		fhv = 2.0 ** (lfh0 + (lfh1 - lfh0) * gg)
		G = (ff / 500.0) ** (slope_db / 6.0206) / np.sqrt(1.0 + (fl / ff) ** 4) / np.sqrt(1.0 + (ff / fhv) ** (2.0 * fh_order))
		G = G * 10.0 ** ((amp_db[0] + (amp_db[1] - amp_db[0]) * gg) / 20.0)
		for (w0, w1, sg, lev, pw) in whistles:
			fw = w0 * (w1 / w0) ** gg
			z = np.log2(ff / fw) / sg
			G = G + lev * (gg ** pw) * np.exp(-0.5 * z * z) * 10.0 ** (amp_db[1] / 20.0)
		return G
	return spectral_bed(n, rng, gain, corr=corr, nfft=nfft, hop=hop)


def rustle(n: int, rng, rate: np.ndarray, bands, amp_sigma: float = 0.9) -> np.ndarray:
	"""Dense micro-friction clicks (leaves / reeds / grit); rate is a per-sample events/s array.
	bands: [(lo, hi, dur, t60, share)]"""
	out = np.zeros((n, 2))
	for (lo, hi, d, t60, share) in bands:
		k = grain(rng, d, lo, hi, t60)
		idx = poisson_idx(n, rng, rate * share)
		amps = np.minimum(rng.lognormal(0.0, amp_sigma, len(idx)), math.exp(2.2 * amp_sigma)) * rng.choice([-1.0, 1.0], len(idx))
		pans = rng.uniform(-1.0, 1.0, len(idx))
		out += scatter_kernel(n, idx, amps, pans, k)
	return out


# ================================================================ recipes

@amb("amb_river", 56.0, "易水: broad flowing river wash, bank laps, babble, distant swallows / thrush / cuckoo")
def amb_river(n, rng):
	T = n / SR
	flow = ctrl(n, rng, 0.04, 10.0)
	flow2 = ctrl(n, rng, 0.2, 20.0)

	def g_wash(t, f):
		a = at(flow, t, n)
		b2 = at(flow2, t, n)
		ff = np.maximum(f, 15.0)
		fh = 1900.0 * 2.0 ** (0.3 * a)
		G = (ff / 500.0) ** (-0.25) / np.sqrt(1.0 + (130.0 / ff) ** 4) / np.sqrt(1.0 + (ff / fh) ** 3)
		return G * 10.0 ** ((1.6 * a + 1.0 * b2) / 20.0)
	wash = spectral_bed(n, rng, g_wash, corr=0.3)
	rumble = static_bed(n, rng, lambda f: 1.0 / np.maximum(f, 25.0) / np.sqrt(1.0 + (f / 160.0) ** 4) * (f > 18), corr=0.6)
	rumble = unit_rms(rumble)
	# babble: many small bubbles, density follows the flow
	rate = 170.0 * np.exp(0.35 * flow + 0.3 * flow2)
	bank = bubble_bank(rng, 28, 320.0, 2600.0)
	babble = np.zeros((n, 2))
	for k in bank:
		idx = poisson_idx(n, rng, rate / len(bank))
		amps = rng.lognormal(0.0, 0.7, len(idx))
		pans = np.clip(rng.normal(0.0, 0.55, len(idx)), -1, 1)
		babble += scatter_kernel(n, idx, amps, pans, k)
	babble = cfilt(babble, lambda x: dsp.lowpass(x, 5200.0, 0.6))
	babble = unit_rms(babble)
	# laps on the near bank
	laps = np.zeros((n, 2))
	t = 0.0
	while t < T:
		put(laps, lap_event(rng, rng.uniform(0.5, 1.0)), t, rng.uniform(-0.7, 0.7))
		t += rng.uniform(2.6, 6.0)
	laps = unit_rms(laps)
	# birds (distant)
	birds = np.zeros((n, 2))
	for tt in pick_times(rng, T, 5, 9.0):
		put(birds, swallow_phrase(rng), tt, rng.uniform(-0.8, 0.8), rng.uniform(0.5, 0.9))
	for tt in pick_times(rng, T, 2, 18.0):
		put(birds, hwamei_phrase(rng), tt, rng.uniform(-0.9, 0.9), rng.uniform(0.35, 0.55))
	tc = float(rng.uniform(0, T))
	put(birds, dsp.lowpass(cuckoo_call(rng), 2500.0), tc, rng.choice([-0.75, 0.75]), 0.32)
	birds = cfilt(birds, lambda x: dsp.lowpass(x, 7500.0, 0.6))
	birds = creverb(birds, ir2("outdoor"), 0.45, 0.8)
	return (set_i(wash, REF) + set_i(rumble, REF - 10) + set_i(babble, REF - 7) + set_i(laps, REF - 4)
			+ set_m(birds, REF - 10))


@amb("amb_reeds", 59.0, "苇荡: gusty wind through reeds, rustle swells, faint water, distant reed warblers")
def amb_reeds(n, rng):
	T = n / SR
	g = gust_curve(n, rng, 0.02, 0.06, 0.22, bias=-0.1, sharp=1.6)
	wind = wind_bed(n, rng, g, fl=90.0, fh=(500.0, 2400.0), amp_db=(-10.0, 0.0), slope_db=-3.0,
					whistles=[(620.0, 980.0, 0.035, 0.5, 2.0), (1500.0, 2300.0, 0.03, 0.25, 3.0)], corr=0.2)
	rate = 90.0 + 2600.0 * g ** 2.2
	rus = rustle(n, rng, rate, [(1800, 6500, 0.006, 0.0025, 0.45), (900, 3200, 0.01, 0.004, 0.35), (4000, 10000, 0.004, 0.0012, 0.2)], 0.9)
	rus = cfilt(rus, lambda x: dsp.high_shelf(x, 7000.0, -6.0))
	rus = unit_rms(rus)
	water = np.zeros((n, 2))
	t = float(rng.uniform(0, 3))
	while t < T:
		put(water, lap_event(rng, rng.uniform(0.3, 0.7), 1.5), t, rng.uniform(-0.6, 0.6))
		t += rng.uniform(4.0, 9.0)
	water = cfilt(water, lambda x: dsp.lowpass(x, 3000.0))
	water = unit_rms(water)
	birds = np.zeros((n, 2))
	for tt in pick_times(rng, T, 3, 16.0):
		put(birds, reed_warbler(rng), tt, rng.uniform(-0.9, 0.9), rng.uniform(0.6, 1.0))
	birds = cfilt(birds, lambda x: dsp.lowpass(x, 6000.0, 0.6))
	birds = creverb(birds, ir2("outdoor"), 0.5, 0.7)
	return set_i(wind, REF) + set_i(rus, REF - 3) + set_i(water, REF - 12) + set_m(birds, REF - 10)


def cricket_chirp(rng, fc: float, pulses: int, pulse_len: float, period: float) -> np.ndarray:
	d = (pulses - 1) * period + pulse_len + 0.005
	n = ns(d)
	y = np.zeros(n)
	for p in range(pulses):
		m = ns(pulse_len)
		tt = tvec(m)
		f = fc * (1.0 - 0.035 * tt / pulse_len)
		ph = dsp.phase_from_freq(f, m, rng.uniform(0, TAU))
		x = (np.sin(ph) + 0.1 * np.sin(2 * ph)) * np.sin(math.pi * tt / pulse_len) ** 2
		x *= 0.75 + 0.25 * (p == 1 or p == 2) + rng.uniform(-0.08, 0.08)
		mix_at(y, x, p * period)
	return y


@amb("amb_night", 58.0, "月夜: crickets near and far, tree-cricket shimmer, lapping on the hull, distant frogs and an owl")
def amb_night(n, rng):
	T = n / SR
	air = static_bed(n, rng, lambda f: (np.maximum(f, 30.0) / 200.0) ** -0.5 / np.sqrt(1.0 + (f / 1400.0) ** 4) * (f > 25), corr=0.3)
	air = unit_rms(air)
	crick = np.zeros((n, 2))
	# near / mid field crickets with song bouts and pauses
	for i in range(5):
		fc = rng.uniform(4100, 5100)
		pulses = int(rng.integers(3, 6))
		pl = rng.uniform(0.011, 0.017)
		per = pl + rng.uniform(0.012, 0.02)
		rate = rng.uniform(1.6, 3.0)
		pan = rng.uniform(-0.9, 0.9)
		dist = rng.uniform(0.3, 1.0)
		tmpl = [cricket_chirp(rng, fc, pulses, pl, per) for _ in range(4)]
		t = float(rng.uniform(0, T))
		t_end = t + T
		singing = True
		bout_end = t + rng.uniform(6, 20)
		while t < t_end:
			if singing:
				put(crick, tmpl[int(rng.integers(0, 4))], t % T, pan, dist * rng.uniform(0.85, 1.0))
				t += (1.0 / rate) * rng.uniform(0.95, 1.05)
				if t > bout_end:
					singing = False
					t += rng.uniform(1.0, 5.0)
					bout_end = t + rng.uniform(6, 20)
					singing = True
	crick = cfilt(crick, lambda x: dsp.lowpass(x, 9000.0))
	crick = creverb(crick, ir2("outdoor"), 0.3, 0.9)
	# far chorus: many quiet crickets, heavily low-passed
	far = np.zeros((n, 2))
	for i in range(10):
		fc = rng.uniform(3800, 5200)
		tm = cricket_chirp(rng, fc, int(rng.integers(3, 5)), 0.013, 0.03)
		rate = rng.uniform(1.8, 3.2)
		pan = rng.uniform(-1, 1)
		t = float(rng.uniform(0, 1))
		while t < T:
			put(far, tm, t, pan, rng.uniform(0.6, 1.0))
			t += (1.0 / rate) * rng.uniform(0.96, 1.04)
	far = cfilt(far, lambda x: dsp.lowpass(x, 4500.0))
	far = creverb(far, ir2("outdoor"), 0.8, 0.4)
	# tree-cricket trill: continuous soft shimmer, periodic over the loop
	tt = tvec(n)
	trill = np.zeros((n, 2))
	for k in range(2):
		fc = fit_freq(rng.uniform(2700, 3100), n)
		pr = fit_freq(rng.uniform(42, 52), n)
		amp = logistic(2.5 * ctrl(n, rng, 0.03, 10.0) + 0.8)
		x = np.sin(periodic_phase(fc * (1.0 + 0.002 * ctrl(n, rng, 0.5, 20.0)), n, rng.uniform(0, TAU)))
		x *= (0.5 - 0.5 * np.cos(TAU * pr * tt + rng.uniform(0, TAU))) ** 1.5 * amp
		trill += pan_loop(x, rng.uniform(-0.6, 0.6))
	trill = creverb(trill, ir2("outdoor"), 0.5, 0.8)
	# lapping against the boat hull + rare wood knock
	water = np.zeros((n, 2))
	t = 0.0
	while t < T:
		put(water, lap_event(rng, rng.uniform(0.35, 0.8), 1.4), t, rng.uniform(-0.4, 0.4))
		if rng.random() < 0.18:
			knock = dsp.modal(ns(0.3), [(160.0, 1.0, 0.12), (370.0, 0.5, 0.08), (720.0, 0.25, 0.05)], rng, attack=0.003)
			put(water, knock, t + rng.uniform(0.3, 0.5), rng.uniform(-0.3, 0.3), 0.25)
		t += rng.uniform(1.8, 4.2)
	water = unit_rms(water)
	critters = np.zeros((n, 2))
	for tt0 in pick_times(rng, T, 3, 14.0):
		put(critters, frog_bout(rng), tt0, rng.uniform(-0.9, 0.9), rng.uniform(0.6, 1.0))
	put(critters, owl_hoot(rng), float(rng.uniform(0, T)), rng.choice([-0.7, 0.7]), 0.5)
	critters = cfilt(critters, lambda x: dsp.lowpass(x, 3500.0))
	critters = creverb(critters, ir2("valley"), 0.6, 0.6)
	return (set_i(air, REF - 12) + set_i(crick, REF - 3) + set_i(far, REF - 9) + set_i(trill, REF - 11)
			+ set_i(water, REF) + set_m(critters, REF - 6))


@amb("amb_rain", 48.0, "雨庭: steady rain, patter on stone and tiles, eave drips, roof rumble")
def amb_rain(n, rng):
	T = n / SR
	mod = ctrl(n, rng, 0.05, 10.0)

	def g_rain(t, f):
		a = at(mod, t, n)
		ff = np.maximum(f, 15.0)
		G = (ff / 1000.0) ** 0.15 / np.sqrt(1.0 + (420.0 / ff) ** 3) / np.sqrt(1.0 + (ff / 7500.0) ** 4)
		return G * 10.0 ** (0.8 * a / 20.0)
	bed = spectral_bed(n, rng, g_rain, corr=0.15)
	roof = static_bed(n, rng, lambda f: 1.0 / np.sqrt(1.0 + (150.0 / np.maximum(f, 10.0)) ** 4) / np.sqrt(1.0 + (f / 900.0) ** 4), corr=0.4)
	roof = unit_rms(roof)
	rate = 900.0 * np.exp(0.15 * mod)
	pat = rustle(n, rng, rate, [(2500, 9000, 0.004, 0.0012, 0.4), (1200, 4500, 0.006, 0.0025, 0.35), (600, 2200, 0.012, 0.005, 0.25)], 0.8)
	plip_bank = bubble_bank(rng, 16, 900.0, 4200.0, xi=(0.2, 0.9), delta=(0.03, 0.07))
	plips = np.zeros((n, 2))
	for k in plip_bank:
		idx = poisson_idx(n, rng, 9.0)
		plips += scatter_kernel(n, idx, rng.lognormal(0.0, 0.6, len(idx)), rng.uniform(-1, 1, len(idx)), k)
	pat = unit_rms(pat) + 0.5 * unit_rms(plips)
	# eave drips: a few fixed sources with their own pitch and quasi-period
	drips = np.zeros((n, 2))
	for s in range(4):
		f0 = rng.uniform(700, 1900)
		pan = rng.uniform(-0.85, 0.85)
		per = rng.uniform(0.7, 2.2)
		amp = rng.uniform(0.5, 1.0)
		t = float(rng.uniform(0, per))
		while t < T:
			x = bubble(rng, f0 * rng.uniform(0.94, 1.06), rng.uniform(0.3, 0.8), rng.uniform(0.02, 0.04))
			x = np.concatenate([x, np.zeros(ns(0.03))])
			x += 0.25 * dsp.pad_to(grain(rng, 0.025, 800, 6000, 0.01), len(x))
			put(drips, x, t, pan, amp * rng.uniform(0.7, 1.0))
			t += per * rng.uniform(0.75, 1.3)
	drips = creverb(drips, ir2("street"), 0.35, 0.9)
	return set_i(bed, REF) + set_i(roof, REF - 8) + set_i(pat, REF - 2) + set_i(drips, REF - 7)


@amb("amb_palace", 59.0, "秦宫: vast hall room tone, faint wind at the doors, rare distant footsteps and armour")
def amb_palace(n, rng):
	T = n / SR
	modes = [37.0, 49.5, 61.0, 74.0, 97.0]

	def room_mag(f):
		ff = np.maximum(f, 10.0)
		g = 1.0 / ff / np.sqrt(1.0 + (ff / 220.0) ** 4) * (f > 16)
		for m in modes:
			g = g * (1.0 + 2.0 * np.exp(-0.5 * ((ff - m) / 2.5) ** 2))
		g = g + 0.0004 * (ff / 1000.0) ** -0.3 / np.sqrt(1.0 + (ff / 3000.0) ** 4)
		return g
	room = unit_rms(static_bed(n, rng, room_mag, corr=0.5))
	g = gust_curve(n, rng, 0.015, 0.05, 0.15, bias=-0.6, sharp=1.4)
	wind = wind_bed(n, rng, g, fl=120.0, fh=(380.0, 900.0), amp_db=(-12.0, 0.0), slope_db=-4.0,
					whistles=[(780.0, 1050.0, 0.025, 0.6, 3.0)], corr=0.3)
	wind = creverb(wind, ir2("palace"), 0.6, 0.6)
	steps = np.zeros((n, 2))
	for t0 in pick_times(rng, T, 2, 28.0):
		count = int(rng.integers(6, 11))
		per = rng.uniform(0.55, 0.68)
		p0 = rng.uniform(-0.9, -0.3) * rng.choice([-1, 1])
		p1 = -p0 * rng.uniform(0.3, 1.0)
		for i in range(count):
			fr = i / max(1, count - 1)
			a = 0.6 + 0.4 * math.sin(math.pi * fr)
			x = step_event(rng, "stone", a)
			put(steps, x, t0 + i * per + rng.uniform(-0.015, 0.015), p0 + (p1 - p0) * fr)
			if rng.random() < 0.7:
				for _ in range(int(rng.integers(1, 4))):
					put(steps, ping(rng, rng.uniform(2600, 5200), rng.uniform(0.08, 0.2)), t0 + i * per + rng.uniform(0.0, 0.05),
						p0 + (p1 - p0) * fr, 0.06 * a)
	steps = cfilt(steps, lambda x: dsp.lowpass(x, 3200.0))
	steps = creverb(steps, ir2("palace"), 1.0, 0.25)
	return set_i(room, REF - 3) + set_i(wind, REF) + set_m(steps, REF - 2)


@amb("amb_wind", 58.0, "关山: mountain wind with gusts, howling resonances, grit, a distant hawk")
def amb_wind(n, rng):
	T = n / SR
	g = gust_curve(n, rng, 0.018, 0.06, 0.2, bias=-0.15, sharp=1.9)
	body = wind_bed(n, rng, g, fl=45.0, fh=(260.0, 1500.0), amp_db=(-12.0, 0.0), slope_db=-3.5,
					whistles=[(420.0, 760.0, 0.03, 0.55, 2.0), (900.0, 1450.0, 0.025, 0.3, 3.0), (300.0, 380.0, 0.04, 0.3, 1.5)], corr=0.25)
	g2 = np.roll(g, int(0.7 * SR)) ** 1.3
	buffet = wind_bed(n, rng, g2, fl=25.0, fh=(90.0, 240.0), amp_db=(-12.0, 0.0), slope_db=-2.0, corr=0.5)
	grit = rustle(n, rng, 20.0 + 900.0 * g ** 3, [(2500, 9000, 0.004, 0.0015, 0.6), (1200, 4000, 0.006, 0.003, 0.4)], 1.0)
	grit = cfilt(grit, lambda x: dsp.high_shelf(x, 6000.0, -6.0))
	hawk = np.zeros((n, 2))
	for tt in pick_times(rng, T, 2, 25.0):
		put(hawk, hawk_cry(rng), tt, rng.uniform(-0.8, 0.8), rng.uniform(0.7, 1.0))
		if rng.random() < 0.6:
			put(hawk, hawk_cry(rng), tt + rng.uniform(1.6, 2.4), rng.uniform(-0.8, 0.8), rng.uniform(0.5, 0.8))
	hawk = cfilt(hawk, lambda x: dsp.lowpass(x, 4200.0))
	hawk = creverb(hawk, ir2("valley"), 0.9, 0.5)
	return set_i(body, REF) + set_i(buffet, REF - 6) + set_i(grit, REF - 13) + set_m(hawk, REF - 9)


def voice_phrase(rng, dur: float, f0: float) -> np.ndarray:
	"""Wordless distant speech: glottal source through syllable-switching formants."""
	n = ns(dur)
	t = tvec(n)
	vowels = [(730, 1090, 2440), (530, 1840, 2480), (300, 870, 2240), (570, 840, 2410), (270, 2290, 3010), (440, 1020, 2240), (660, 1700, 2400)]
	rate = rng.uniform(4.0, 6.0)
	nsyl = int(dur * rate) + 2
	syl = [vowels[i] for i in rng.integers(0, len(vowels), size=nsyl)]
	k = f0 / 160.0
	scale = 1.0 + 0.12 * (k - 1.0)
	contour = 1.0 + 0.08 * dsp.lfo_noise(n, rng, 2.5, 400.0) - 0.06 * t / max(dur, 1e-3)
	ph = dsp.phase_from_freq(f0 * contour, n)
	src = 2.0 * (ph / TAU - np.floor(ph / TAU + 0.5))
	src = src + 0.25 * rng.standard_normal(n)

	def g(tt, f):
		idx = np.clip((tt * rate).astype(int), 0, nsyl - 1)[:, 0]
		F = np.array(syl, dtype=np.float64)[idx] * scale
		out = np.full((tt.shape[0], f.shape[1]), 0.01)
		for j, (B, A) in enumerate([(80.0, 1.0), (110.0, 0.55), (160.0, 0.25)]):
			out = out + A * np.exp(-0.5 * ((f - F[:, j:j + 1]) / B) ** 2)
		return out
	v = dsp.stft_gain(src, g, 1024, 256)
	syl_env = (0.25 + 0.75 * np.sin(math.pi * np.mod(t * rate, 1.0)) ** 2)
	v = v * syl_env * np.interp(t, [0, 0.08, dur - 0.15, dur], [0, 1, 0.8, 0])
	return v / max(float(np.max(np.abs(v))), 1e-9)


def cart_pass(rng, dur: float = 11.0) -> np.ndarray:
	"""Horse-drawn cart passing: wheel rumble with bumps, axle creaks, hooves, harness jingle -> (n,2)."""
	n = ns(dur)
	t = tvec(n)
	tc = dur * 0.5
	v = rng.uniform(0.9, 1.2)
	dist = 1.0 / np.sqrt(1.0 + ((t - tc) * v / 2.0) ** 2)
	pan = np.clip(np.tanh((t - tc) * v / 3.0) * 0.85, -1, 1)
	rot = rng.uniform(0.9, 1.3)
	bumps = np.zeros(n)
	for tb in np.arange(rng.uniform(0, 0.2), dur, 1.0 / rot):
		dsp.mix_at(bumps, np.exp(-tvec(ns(0.25)) / 0.05), tb + rng.uniform(-0.03, 0.03), rng.uniform(0.4, 1.0))
	for tb in rng.uniform(0, dur, int(dur * 3)):
		dsp.mix_at(bumps, np.exp(-tvec(ns(0.1)) / 0.02), tb, rng.uniform(0.1, 0.5))
	rum = dsp.band_noise(n, rng, 50, 600, slope=-3.0) * (0.35 + bumps)
	mono = 0.7 * rum / max(float(np.max(np.abs(rum))), 1e-9)
	cr = np.zeros(n)
	for tb in np.arange(rng.uniform(0, 0.5), dur, 1.0 / rot):
		if rng.random() < 0.7:
			d = rng.uniform(0.08, 0.16)
			f0 = rng.uniform(620, 900)
			x = tone_path(rng, d, [(0, f0), (0.5, f0 * 1.18), (1, f0 * 0.95)], [(0, 0), (0.2, 1), (0.8, 0.6), (1, 0)], harm2=0.4, harm3=0.2, jitter=0.03)
			dsp.mix_at(cr, x, tb, rng.uniform(0.15, 0.35))
	mono += cr
	hooves = np.zeros(n)
	stride = rng.uniform(1.0, 1.2)
	for tb in np.arange(0.0, dur, stride / 4.0):
		hv = dsp.thump(0.06, 210, 130, 0.008, 0.03, attack=0.001) * 0.6
		hv = hv + 0.4 * dsp.pad_to(grain(rng, 0.012, 1200, 5000, 0.004), len(hv))
		dsp.mix_at(hooves, hv, tb + rng.uniform(-0.02, 0.02), rng.uniform(0.6, 1.0))
		if rng.random() < 0.35:
			dsp.mix_at(hooves, ping(rng, rng.uniform(3000, 5500), 0.12), tb + 0.01, 0.06)
	mono += 0.6 * hooves
	mono *= dist
	L = mono * np.cos((pan + 1) * math.pi / 4)
	R = mono * np.sin((pan + 1) * math.pi / 4)
	y = np.stack([L, R], axis=1)
	fade = np.interp(t, [0, 1.5, dur - 1.5, dur], [0, 1, 1, 0])
	return y * fade[:, None]


@amb("amb_city", 59.0, "市井: distant market murmur, passing carts, a far smithy, a watchman's clapper, footsteps")
def amb_city(n, rng):
	T = n / SR
	pool = []
	for i in range(48):
		f0 = rng.uniform(95, 140) if rng.random() < 0.6 else rng.uniform(170, 260)
		pool.append(voice_phrase(rng, rng.uniform(0.9, 3.0), f0))
	crowd = np.zeros((n, 2))
	t = 0.0
	while t < T:
		x = pool[int(rng.integers(0, len(pool)))]
		put(crowd, x, t, rng.uniform(-0.95, 0.95), rng.uniform(0.35, 1.0))
		t += rng.exponential(0.1)
	crowd = cfilt(crowd, lambda x: dsp.lowpass(x, 2600.0, 0.6))
	crowd = creverb(crowd, ir2("street"), 0.6, 0.7)

	def g_bed(tt, f):
		ff = np.maximum(f, 15.0)
		G = np.full((tt.shape[0], f.shape[1]), 0.0)
		for (F, B, A) in [(550, 220, 1.0), (1150, 300, 0.5), (2400, 400, 0.18)]:
			G = G + A * np.exp(-0.5 * ((ff - F) / B) ** 2)
		return G + 0.04 / np.sqrt(1.0 + (ff / 600.0) ** 2)
	bed = spectral_bed(n, rng, g_bed, corr=0.3, nfft=2048, hop=512)
	bed = bed * (1.0 + 0.2 * ctrl(n, rng, 0.3, 20.0))[:, None]
	carts = np.zeros((n, 2))
	for tt in pick_times(rng, T, 2, 25.0):
		c = cart_pass(rng, rng.uniform(10.0, 13.0))
		if rng.random() < 0.5:
			c = c[:, ::-1]
		dsp.place_wrap(carts, c * rng.uniform(0.7, 1.0), int(tt * SR))
	carts = cfilt(carts, lambda x: dsp.lowpass(x, 5000.0))
	carts = creverb(carts, ir2("street"), 0.35, 0.9)
	far = np.zeros((n, 2))
	for tt in pick_times(rng, T, 2, 20.0):  # smithy bouts
		pan = rng.uniform(-0.9, 0.9)
		fs = rng.uniform(1150, 1500)
		for i in range(int(rng.integers(4, 9))):
			x = dsp.modal(ns(0.7), [(fs, 1.0, 0.5), (fs * 2.42, 0.6, 0.35), (fs * 3.6, 0.3, 0.2), (fs * 0.51, 0.3, 0.15)], rng, attack=0.0002)
			x += 0.5 * dsp.pad_to(dsp.thump(0.05, 300, 200, 0.01, 0.025), len(x))
			put(far, x, tt + i * rng.uniform(0.42, 0.5), pan, rng.uniform(0.6, 1.0))
	for tt in pick_times(rng, T, 2, 25.0):  # bamboo clapper "bang-bang"
		pan = rng.uniform(-0.9, 0.9)
		for i in range(int(rng.integers(2, 4))):
			for j, fw in enumerate((980.0, 1350.0)):
				x = dsp.modal(ns(0.2), [(fw, 1.0, 0.09), (fw * 2.3, 0.4, 0.05)], rng, attack=0.0003)
				put(far, x, tt + i * 0.62 + j * 0.16, pan, 0.8)
	for tt in pick_times(rng, T, 5, 8.0):  # passers-by footsteps
		pan0 = rng.uniform(-1, 1)
		for i in range(int(rng.integers(5, 10))):
			put(far, step_event(rng, "dirt", rng.uniform(0.6, 1.0)), tt + i * rng.uniform(0.5, 0.6), pan0 * (1 - i * 0.12), 0.7)
	far = cfilt(far, lambda x: dsp.lowpass(x, 4000.0))
	far = creverb(far, ir2("street"), 0.7, 0.6)
	return set_i(crowd, REF) + set_i(bed, REF - 9) + set_m(carts, REF + 0.5) + set_m(far, REF - 6)


@amb("amb_fire", 52.0, "余烬: smouldering embers, crackles and pops, sap hiss, settling beams, distant wind")
def amb_fire(n, rng):
	T = n / SR
	flick = ctrl(n, rng, 0.6, 20.0)
	slow = ctrl(n, rng, 0.05, 10.0)

	def g_roar(t, f):
		a = at(flick, t, n)
		b2 = at(slow, t, n)
		ff = np.maximum(f, 15.0)
		G = 1.0 / np.sqrt(1.0 + (55.0 / ff) ** 4) / np.sqrt(1.0 + (ff / (320.0 * 2 ** (0.25 * a))) ** 3)
		return G * 10.0 ** ((2.0 * a + 1.5 * b2) / 20.0)
	roar = spectral_bed(n, rng, g_roar, corr=0.6)
	# crackle activity: bursty
	act = logistic(1.8 * ctrl(n, rng, 0.25, 20.0) + 0.6 * slow)
	rate = 4.0 + 30.0 * act ** 2
	crk = np.zeros((n, 2))
	kern = [grain(rng, 0.004, 1500, 14000, 0.0008, attack=0.00005) for _ in range(6)]
	pops = [dsp.modal(ns(0.03), [(f, 1.0, rng.uniform(0.006, 0.015)), (f * rng.uniform(1.6, 2.4), 0.5, 0.006)], rng, attack=0.0001)
			for f in np.exp(rng.uniform(math.log(1200), math.log(4500), 8))]
	for kk in kern:
		idx = poisson_idx(n, rng, rate / len(kern))
		crk += scatter_kernel(n, idx, np.minimum(rng.pareto(2.2, len(idx)), 5.0) + 0.2, rng.uniform(-0.8, 0.8, len(idx)), kk)
	for kk in pops:
		idx = poisson_idx(n, rng, 0.35 * rate / len(pops))
		crk += scatter_kernel(n, idx, 0.6 * (np.minimum(rng.pareto(2.5, len(idx)), 5.0) + 0.2), rng.uniform(-0.8, 0.8, len(idx)), kk)
	fz = grain(rng, 0.03, 3000, 9000, 0.015, attack=0.002)
	idx = poisson_idx(n, rng, 2.0 + 6.0 * act)
	crk += scatter_kernel(n, idx, 0.25 * rng.lognormal(0, 0.5, len(idx)), rng.uniform(-0.8, 0.8, len(idx)), fz)
	crk = creverb(crk, ir2("outdoor"), 0.25, 0.9)
	ev = np.zeros((n, 2))
	for tt in pick_times(rng, T, 5, 9.0):  # sap hiss
		d = rng.uniform(0.6, 1.8)
		m = ns(d)
		x = dsp.band_noise(m, rng, 2500, 8000) * np.interp(tvec(m), [0, 0.3 * d, 0.7 * d, d], [0, 1, 0.6, 0]) * (1 + 0.5 * dsp.lfo_noise(m, rng, 12.0, 400.0))
		put(ev, x, tt, rng.uniform(-0.6, 0.6), 0.12)
	for tt in pick_times(rng, T, 2, 25.0):  # settling beam
		pan = rng.uniform(-0.5, 0.5)
		put(ev, dsp.thump(0.5, 110, 55, 0.04, 0.3, attack=0.004, drive=1.4), tt, pan, 0.5)
		for _ in range(int(rng.integers(8, 18))):
			put(ev, kern[int(rng.integers(0, 6))], tt + rng.exponential(0.12), pan + rng.uniform(-0.2, 0.2), rng.uniform(0.2, 0.7))
		for _ in range(int(rng.integers(6, 14))):
			put(ev, grain(rng, 0.006, 900, 5000, 0.003), tt + 0.05 + rng.exponential(0.25), pan + rng.uniform(-0.3, 0.3), rng.uniform(0.05, 0.15))
	for tt in rng.uniform(0, T, 14):  # cooling ember tinkles
		put(ev, ping(rng, rng.uniform(2800, 6500), rng.uniform(0.04, 0.1)), float(tt), rng.uniform(-0.7, 0.7), rng.uniform(0.04, 0.09))
	ev = creverb(ev, ir2("outdoor"), 0.3, 0.9)
	g = gust_curve(n, rng, 0.015, 0.05, 0.15, bias=-0.4, sharp=1.5)
	wind = wind_bed(n, rng, g, fl=70.0, fh=(300.0, 1000.0), amp_db=(-14.0, 0.0), slope_db=-4.0,
					whistles=[(500.0, 700.0, 0.03, 0.4, 2.5)], corr=0.25)
	return set_i(roar, REF) + set_i(crk, REF - 1) + set_m(ev, REF + 1) + set_i(wind, REF - 7)
