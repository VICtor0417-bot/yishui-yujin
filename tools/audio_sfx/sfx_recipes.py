"""sfx_recipes.py - one synthesis recipe per SFX id (mono float output).

Each recipe gets a seeded numpy Generator and returns a mono float array at
any level; build.py removes DC, adds a 1 ms pre-roll, trims the tail, applies
2 ms / 5 ms fades and normalises to the recipe's peak target before writing a
44.1 kHz 16-bit mono WAV.
"""
from __future__ import annotations

import math
import zlib
import numpy as np

import dsp
from dsp import SR, TAU, ns, tvec, mix_at

RECIPES: dict = {}


def recipe(sid: str, peak_db: float = -3.0, desc: str = ""):
	def deco(fn):
		RECIPES[sid] = {"fn": fn, "peak": peak_db, "desc": desc}
		return fn
	return deco


# ================================================================ shared layers

IR_SPECS = {
	"tiny": dict(rt60=0.22, predelay=0.003, er_count=10, er_span=0.018, hf_ratio=0.5),
	"room": dict(rt60=0.55, predelay=0.006, er_count=12, er_span=0.03, hf_ratio=0.45),
	"plate": dict(rt60=1.5, predelay=0.005, er_count=6, er_span=0.015, hf_ratio=0.75, brightness=1.25, build=0.01),
	"hall": dict(rt60=2.3, predelay=0.022, er_count=16, er_span=0.07, hf_ratio=0.4, lf_ratio=1.2),
	"palace": dict(rt60=3.3, predelay=0.03, er_count=18, er_span=0.09, hf_ratio=0.35, lf_ratio=1.25),
	"outdoor": dict(rt60=0.8, predelay=0.018, er_count=5, er_span=0.12, hf_ratio=0.35, lf_ratio=0.85, er_level=0.8),
}
_IRS: dict = {}


def ir(kind: str) -> np.ndarray:
	if kind not in _IRS:
		r = np.random.default_rng(zlib.crc32(("ir_" + kind).encode()))
		_IRS[kind] = dsp.make_ir(rng=r, stereo=False, **IR_SPECS[kind])
	return _IRS[kind]


def verb(x: np.ndarray, kind: str, wet: float, dry: float = 1.0) -> np.ndarray:
	return dsp.reverb(x, ir(kind), wet, dry)


def buf(d: float) -> np.ndarray:
	return np.zeros(ns(d))


def pk(x: np.ndarray, peak: float = 1.0) -> np.ndarray:
	"""Normalise a layer to the given peak (layers are mixed by peak level)."""
	m = float(np.max(np.abs(x))) if len(x) else 0.0
	return x * (peak / m) if m > 0 else x


def glue(x: np.ndarray, drive: float = 1.3) -> np.ndarray:
	"""Normalise then soft-saturate a mix: adds density and tames the crest a little."""
	return dsp.sat(pk(x), drive)


def modal(n, modes, rng=None, **kw) -> np.ndarray:
	"""dsp.modal normalised to peak 1."""
	return pk(dsp.modal(n, modes, rng, **kw))


def burst(rng, dur, lo, hi, t60, attack=0.0004, order=4.0, slope=0.0):
	n = ns(dur)
	return pk(dsp.band_noise(n, rng, lo, hi, slope=slope, order=order) * dsp.env_exp(n, t60, attack=attack))


def click(rng, dur=0.004, lo=1500.0, hi=14000.0, t60=0.0022):
	return burst(rng, dur, lo, hi, t60, attack=0.00012)


def env_smooth(n, pts, ms=6.0):
	e = dsp.env_points(n, pts)
	if ms > 0:
		fc = 1000.0 / (TAU * ms)
		e = dsp.onepole_lp(e, fc)
		e = dsp.onepole_lp(e[::-1], fc)[::-1]
	return np.maximum(e, 0.0)


def whoosh(rng, dur, fpts, bw, apts, tilt=-1.5, smooth_ms=6.0, src=None, nfft=None, hop=None):
	"""Noise through a moving log-Gaussian band with an amplitude path."""
	n = ns(dur)
	bwp = bw if isinstance(bw, list) else [(0.0, bw), (dur, bw)]
	fmin = min(p[1] for p in fpts)
	if nfft is None:
		nfft = 2048 if fmin < 250 else (1024 if fmin < 700 else 512)
	if hop is None:
		hop = nfft // 4
	y = dsp.sweep_band(n, rng, fpts, bwp, src=src, nfft=nfft, hop=hop, tilt_db=tilt)
	return pk(y) * env_smooth(n, apts, smooth_ms)


def whistle(rng, dur, fpts, apts, jitter=0.004, breath=0.5, q=30.0):
	"""Airy whistle: jittered sine plus resonant band noise following fpts."""
	n = ns(dur)
	t = tvec(n)
	ts = [p[0] for p in fpts]
	fs = np.log2([p[1] for p in fpts])
	f = 2.0 ** np.interp(t, ts, fs)
	f = f * (1.0 + jitter * dsp.lfo_noise(n, rng, 12.0, ctrl_rate=600.0))
	tone = np.sin(dsp.phase_from_freq(f, n, rng.uniform(0, TAU)))
	tone *= 1.0 + 0.35 * dsp.lfo_noise(n, rng, 35.0, ctrl_rate=1000.0)
	nb = pk(dsp.svf_tv(rng.standard_normal(n), f, q, "bp"))
	return pk((1.0 - breath) * pk(tone) + breath * nb) * env_smooth(n, apts, 8.0)


def modes_from(base, ratios, amps, t60s, hardness=0.0):
	out = []
	for r, a, t in zip(ratios, amps, t60s):
		f = base * r
		g = dsp.mallet_gain(f, hardness) if hardness > 0 else 1.0
		out.append((f, a * g, t))
	return out


def mode_cluster(rng, n, count, flo, fhi, t60lo, t60hi, tilt=-1.5, beat=0.0, attack=0.0002, delay=0.0):
	freqs = np.exp(rng.uniform(math.log(flo), math.log(fhi), count))
	modes = []
	for f in freqs:
		a = rng.uniform(0.35, 1.0) * (f / flo) ** (tilt / 6.02)
		t60 = math.exp(rng.uniform(math.log(t60lo), math.log(t60hi)))
		modes.append((float(f), float(a), float(t60)))
	return pk(modal(n, modes, rng, attack=attack, beat=beat, delay=delay))


BAR = [1.0, 2.756, 5.404, 8.933, 13.345, 18.64]          # free-free bar
MEMBRANE = [1.0, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 3.600, 4.060]


def bubble(rng, f0, xi=0.15, damp=None, amp=1.0):
	"""Minnaert bubble 'plink': rising chirp with exponential decay (van den Doel)."""
	if damp is None:
		damp = math.pi * f0 * rng.uniform(0.018, 0.045)
	d = min(0.25, 7.0 / damp)
	n = ns(d)
	t = tvec(n)
	f = f0 * (1.0 + xi * damp * t)
	y = np.sin(dsp.phase_from_freq(f, n)) * np.exp(-damp * t)
	y *= np.clip(t / 0.0003, 0.0, 1.0)
	return amp * y


def tick(rng, lo=1500.0, hi=7000.0, dmin=0.0004, dmax=0.0025, q=(0.8, 2.5)):
	d = rng.uniform(dmin, dmax)
	n = ns(d + 0.004)
	x = rng.standard_normal(n) * dsp.env_exp(n, d, attack=0.0001)
	fc = math.exp(rng.uniform(math.log(lo), math.log(hi)))
	return pk(dsp.bandpass(x, fc, rng.uniform(*q)))


def ping(rng, lo, hi, t60lo, t60hi, nmodes=2):
	f = math.exp(rng.uniform(math.log(lo), math.log(hi)))
	modes = [(f, 1.0, rng.uniform(t60lo, t60hi))]
	for _ in range(nmodes - 1):
		modes.append((f * rng.uniform(1.4, 2.9), rng.uniform(0.2, 0.6), rng.uniform(t60lo, t60hi) * 0.6))
	n = ns(max(m[2] for m in modes) * 1.2 + 0.005)
	return pk(modal(n, modes, rng, attack=0.0001))


def scatter(n, rng, count, t0, t1, grain, dist="uniform", tau=0.1, amp=(0.3, 1.0), amp_tau=0.0):
	out = np.zeros(n)
	for _ in range(count):
		if dist == "uniform":
			t = rng.uniform(t0, t1)
		else:
			t = t0 + min(t1 - t0, rng.exponential(tau))
		a = rng.uniform(*amp)
		if amp_tau > 0:
			a *= math.exp(-(t - t0) / amp_tau)
		mix_at(out, grain(rng), t, a)
	return out


def flutter(n, rng, rate, depth, ctrl=1000.0):
	return np.maximum(0.0, 1.0 + depth * dsp.lfo_noise(n, rng, rate, ctrl_rate=ctrl))


def chime(rng, f, dur=1.6, t60=1.3, attack=0.002, hardness=6000.0, beat=1.2):
	"""Small bright bell / glockenspiel-like chime."""
	n = ns(dur)
	modes = modes_from(f, [1.0, 2.756, 5.404, 2.0], [1.0, 0.28, 0.1, 0.06], [t60, t60 * 0.4, t60 * 0.18, t60 * 0.5], hardness)
	return pk(modal(n, modes, rng, attack=attack, beat=beat))


def reverse_tail(x, kind, rng_len=1.0):
	"""Reverb of x (wet only), reversed: a swell that ends where the sound would start."""
	w = dsp.reverb(x, ir(kind), 1.0, 0.0)
	w = w[:ns(rng_len)]
	w = w[::-1].copy()
	return w


def drum_voice(rng, f0, dur=1.6, amp=1.0, slap=0.4, glide=0.12):
	n = ns(dur)
	t = tvec(n)
	amps = [1.0, 0.62, 0.45, 0.36, 0.3, 0.22, 0.18, 0.14, 0.12, 0.08]
	t60s = [0.8, 0.46, 0.36, 0.31, 0.27, 0.23, 0.2, 0.17, 0.16, 0.14]
	gl = np.cumsum(1.0 + glide * np.exp(-t / 0.035)) / SR
	y = np.zeros(n)
	for r, a, t60 in zip(MEMBRANE, amps, t60s):
		a2 = a * rng.uniform(0.8, 1.15)
		y += a2 * np.exp(-dsp.LN1000 * t / t60) * np.sin(TAU * f0 * r * gl + rng.uniform(0, 0.4))
	y *= np.clip(t / 0.0012, 0.0, 1.0)
	y = pk(y)
	y += slap * dsp.pad_to(burst(rng, 0.08, 350, 3500, 0.022, attack=0.0002), n)
	y += 0.3 * dsp.pad_to(click(rng, 0.004, 200, 3000, 0.002), n)
	y += 0.12 * pk(modal(n, [(f0 * 3.6, 1.0, 0.09), (f0 * 6.1, 0.6, 0.06)], rng, attack=0.0005))
	return amp * glue(y, 1.3)


# ================================================================ UI

@recipe("ui_hover", -14.0, "soft bamboo tick")
def ui_hover(rng):
	n = ns(0.07)
	y = modal(n, modes_from(1850.0, [1.0, 1.86, 2.74], [1.0, 0.45, 0.2], [0.03, 0.02, 0.012]), rng, attack=0.0004)
	y += 0.25 * dsp.pad_to(click(rng, 0.004, 2500, 9000, 0.0015), n)
	y += 0.18 * dsp.pad_to(dsp.thump(0.04, 640, 480, 0.01, 0.02), n)
	return dsp.lowpass(y, 8000.0)


@recipe("ui_click", -10.0, "soft wooden click")
def ui_click(rng):
	n = ns(0.11)
	y = modal(n, modes_from(1240.0, [1.0, 1.87, 3.12], [1.0, 0.55, 0.25], [0.055, 0.035, 0.02]), rng, attack=0.0003)
	y += 0.45 * dsp.pad_to(click(rng, 0.004, 1800, 11000, 0.0016), n)
	y += 0.35 * dsp.pad_to(dsp.thump(0.06, 360, 260, 0.01, 0.035), n)
	return verb(dsp.lowpass(y, 9000.0), "tiny", 0.08)


@recipe("ui_confirm", -7.0, "wood knock + rising two-note chime (E6, A6)")
def ui_confirm(rng):
	b = buf(1.5)
	knock = modal(ns(0.15), modes_from(880.0, [1.0, 1.9, 3.3], [1.0, 0.5, 0.2], [0.07, 0.045, 0.025]), rng, attack=0.0004)
	knock += 0.4 * dsp.pad_to(click(rng, 0.004, 1500, 9000, 0.0015), len(knock))
	mix_at(b, knock, 0.0, 0.55)
	mix_at(b, chime(rng, 1318.5, 1.3, 0.9, attack=0.003, hardness=3500), 0.0, 0.55)
	mix_at(b, chime(rng, 1760.0, 1.4, 1.05, attack=0.003, hardness=3500), 0.075, 0.6)
	return verb(b, "plate", 0.16)


@recipe("ui_back", -10.0, "soft low knock + falling flick")
def ui_back(rng):
	b = buf(0.3)
	k = modal(ns(0.14), modes_from(640.0, [1.0, 1.93, 3.4], [1.0, 0.45, 0.18], [0.07, 0.04, 0.02]), rng, attack=0.0004)
	k += 0.3 * dsp.pad_to(click(rng, 0.004, 1200, 7000, 0.0015), len(k))
	mix_at(b, k, 0.0, 0.8)
	w = whoosh(rng, 0.12, [(0, 2600), (0.12, 700)], 0.6, [(0, 0), (0.015, 0.6), (0.12, 0)], tilt=-2)
	mix_at(b, w, 0.0, 0.25)
	return verb(b, "tiny", 0.1)


@recipe("page_turn", -9.0, "paper flick")
def page_turn(rng):
	d = 0.5
	n = ns(d)
	sw = whoosh(rng, d, [(0, 1400), (0.17, 3800), (0.32, 2600), (d, 2000)], 0.75,
				[(0, 0), (0.06, 0.25), (0.17, 0.8), (0.27, 0.45), (0.36, 0.08), (d, 0)], tilt=-1.0)
	# crinkle: dense micro ticks following a bell-shaped density
	cr = np.zeros(n)
	for _ in range(180):
		t = rng.normal(0.18, 0.07)
		if 0.0 <= t < 0.4:
			mix_at(cr, tick(rng, 1800, 8000, 0.0003, 0.0015), t, rng.uniform(0.1, 0.6) * math.exp(-((t - 0.18) / 0.12) ** 2))
	flap = dsp.thump(0.06, 230, 160, 0.01, 0.035, attack=0.002)
	b = sw + 0.55 * cr
	mix_at(b, flap, 0.33, 0.25)
	mix_at(b, burst(rng, 0.05, 600, 3000, 0.025), 0.33, 0.12)
	return dsp.high_shelf(b, 7000.0, -3.0)


@recipe("text_blip", -13.0, "very soft bamboo tick for typewriter text")
def text_blip(rng):
	n = ns(0.045)
	y = modal(n, modes_from(1720.0, [1.0, 1.71, 2.95], [1.0, 0.4, 0.12], [0.018, 0.012, 0.007]), rng, attack=0.0006)
	y += 0.35 * dsp.pad_to(dsp.thump(0.03, 760, 600, 0.008, 0.012, attack=0.0006), n)
	y += 0.08 * dsp.pad_to(burst(rng, 0.006, 2500, 6000, 0.0015, attack=0.0003), n)
	return dsp.lowpass(y, 6500.0)


@recipe("seal_stamp", -6.0, "soft thump of a seal on paper")
def seal_stamp(rng):
	b = buf(0.4)
	mix_at(b, dsp.thump(0.25, 175, 82, 0.022, 0.1, attack=0.0018, drive=1.2), 0.0, 1.0)
	mix_at(b, burst(rng, 0.12, 300, 1500, 0.05, attack=0.001), 0.0, 0.35)
	mix_at(b, burst(rng, 0.08, 900, 5000, 0.028, attack=0.0008), 0.002, 0.16)
	desk = modal(ns(0.2), [(232.0, 0.5, 0.1), (611.0, 0.25, 0.06), (1320.0, 0.1, 0.03)], rng, attack=0.001)
	mix_at(b, desk, 0.0, 0.35)
	mix_at(b, burst(rng, 0.03, 2500, 7000, 0.012, attack=0.002), 0.23, 0.05)  # lift-off peel
	return verb(b, "tiny", 0.1)


@recipe("brush_stroke", -9.0, "ink brush stroke on paper")
def brush_stroke(rng):
	d = 0.7
	n = ns(d)
	src = rng.standard_normal(n) * flutter(n, rng, 70.0, 0.45)
	sw = whoosh(rng, d, [(0, 2300), (0.25, 3400), (0.5, 2800), (d, 2000)], 0.8,
				[(0, 0), (0.07, 0.75), (0.2, 1.0), (0.42, 0.85), (0.55, 0.3), (d, 0)], tilt=-2.5, src=src, smooth_ms=12)
	low = whoosh(rng, d, [(0, 500), (0.3, 750), (d, 600)], 0.7, [(0, 0), (0.08, 0.5), (0.45, 0.4), (0.6, 0), (d, 0)], tilt=0)
	flick = whoosh(rng, 0.16, [(0, 2500), (0.16, 6000)], 0.6, [(0, 0), (0.08, 0.45), (0.16, 0)])
	b = sw + 0.35 * low
	mix_at(b, flick, 0.5, 0.5)
	return dsp.high_shelf(b, 8000.0, -4.0)


@recipe("chapter_gong", -3.0, "deep distant gong with bloom and glide")
def chapter_gong(rng):
	d = 6.5
	n = ns(d)
	t = tvec(n)
	f0 = 98.0
	ratios = [1.0, 1.51, 1.99, 2.43, 2.96, 3.43, 3.97, 4.62, 5.31, 6.08, 7.04, 8.11, 9.3, 10.9, 12.6, 14.8]
	glide = 1.0 - 0.035 * (1.0 - np.exp(-t / 0.9))
	y = np.zeros(n)
	for i, r in enumerate(ratios):
		f = f0 * r * (1.0 + rng.uniform(-0.006, 0.006))
		a = rng.uniform(0.6, 1.0) * r ** -0.55
		t60 = float(np.clip(6.5 * r ** -0.45, 1.4, 6.5))
		e = np.exp(-dsp.LN1000 * t / t60)
		if f > 420.0:  # higher modes bloom in after the strike (nonlinear energy transfer)
			bloom = 0.25 + 0.6 * i / len(ratios)
			e = e * (1.0 - np.exp(-t / bloom)) * 1.6
		ph = np.cumsum(glide) / SR
		y += a * e * (0.6 * np.sin(TAU * f * ph + rng.uniform(0, TAU)) + 0.4 * np.sin(TAU * (f + rng.uniform(0.4, 1.4)) * ph + rng.uniform(0, TAU)))
	y *= np.clip(t / 0.004, 0.0, 1.0)
	mallet = dsp.thump(0.2, 120, 90, 0.02, 0.1, attack=0.003) * 0.5
	mallet += dsp.pad_to(burst(rng, 0.08, 150, 1500, 0.04, attack=0.002), len(mallet)) * 0.2
	y += dsp.pad_to(mallet, n)
	y = dsp.lowpass(y, 3200.0, 0.6)
	y = verb(y, "palace", 0.55, 0.8)
	return y


@recipe("choice_select", -7.0, "wood tap + soft plucked zhu note (E5)")
def choice_select(rng):
	b = buf(1.0)
	tap = modal(ns(0.12), modes_from(1050.0, [1.0, 1.9, 3.1], [1.0, 0.45, 0.2], [0.06, 0.035, 0.02]), rng, attack=0.0004)
	mix_at(b, tap, 0.0, 0.5)
	n = ns(0.9)
	exc = np.hanning(30) * rng.uniform(0.8, 1.0)
	exc = np.concatenate([exc, 0.4 * rng.standard_normal(40) * np.hanning(40)])
	pl = dsp.karplus(659.25, n, exc, t60=0.7, bright=0.75)
	pl = dsp.peak_eq(pl, 1300.0, 1.5, 3.0)
	mix_at(b, pl / max(float(np.max(np.abs(pl))), 1e-9), 0.012, 0.7)
	return verb(b, "room", 0.14)


# ================================================================ swings

@recipe("swing_light", -6.0, "quick light blade swish")
def swing_light(rng):
	d = 0.3
	n = ns(d)
	w = whoosh(rng, d, [(0, 700), (0.055, 2700), (0.2, 1300), (d, 1000)], [(0, 0.75), (0.06, 0.42), (d, 0.6)],
				[(0, 0), (0.05, 1.0), (0.09, 0.5), (0.2, 0.1), (d, 0)], tilt=-1.0, smooth_ms=4)
	wh = whistle(rng, d, [(0, 2400), (0.055, 3900), (0.2, 2700), (d, 2500)], [(0, 0), (0.04, 0.0), (0.058, 0.3), (0.12, 0.04), (d, 0)])
	fl = whoosh(rng, d, [(0, 300), (0.06, 520), (d, 380)], 0.6, [(0, 0), (0.05, 0.35), (0.15, 0.05), (d, 0)])
	fl *= flutter(n, rng, 45.0, 0.7)
	return w + 0.45 * wh + 0.4 * fl


@recipe("swing_heavy", -4.0, "slow heavy whoosh with low body")
def swing_heavy(rng):
	d = 0.58
	n = ns(d)
	w = whoosh(rng, d, [(0, 260), (0.15, 1350), (0.36, 650), (d, 450)], [(0, 0.8), (0.15, 0.55), (d, 0.7)],
				[(0, 0), (0.06, 0.22), (0.145, 1.0), (0.22, 0.6), (0.4, 0.12), (d, 0)], tilt=-2.0, smooth_ms=8)
	low = whoosh(rng, d, [(0, 90), (0.15, 170), (d, 100)], 0.5, [(0, 0), (0.08, 0.3), (0.15, 1.0), (0.3, 0.3), (d, 0)], tilt=0.0)
	t = tvec(n)
	f = 62.0 + 34.0 * np.exp(-((t - 0.15) / 0.07) ** 2)
	woom = dsp.sine(f, n) * env_smooth(n, [(0, 0), (0.09, 0.4), (0.15, 1.0), (0.28, 0.25), (d, 0)], 10)
	wh = whistle(rng, d, [(0, 1500), (0.15, 2600), (0.3, 1700), (d, 1500)], [(0, 0), (0.11, 0.0), (0.155, 0.25), (0.25, 0.03), (d, 0)])
	return w + 0.55 * low + 0.3 * dsp.sat(woom, 1.5) + 0.35 * wh


@recipe("swing_whoosh", -6.0, "generic airy whoosh")
def swing_whoosh(rng):
	d = 0.45
	return whoosh(rng, d, [(0, 420), (0.18, 1900), (0.33, 1000), (d, 800)], [(0, 0.8), (0.18, 0.55), (d, 0.8)],
					[(0, 0), (0.08, 0.35), (0.17, 1.0), (0.26, 0.45), (0.38, 0.06), (d, 0)], tilt=-2.0, smooth_ms=10)


@recipe("spear_thrust", -5.0, "fast thrust: rising stab whoosh + shaft rattle + tip hiss")
def spear_thrust(rng):
	d = 0.34
	b = buf(d)
	w = whoosh(rng, d, [(0, 900), (0.06, 3600), (0.12, 2300), (d, 1500)], [(0, 0.55), (0.06, 0.32), (d, 0.6)],
				[(0, 0), (0.035, 0.55), (0.062, 1.0), (0.1, 0.35), (0.22, 0.05), (d, 0)], tilt=-1.0, smooth_ms=3)
	b += w
	rattle = modal(ns(0.06), [(640.0, 0.5, 0.03), (1460.0, 0.3, 0.02), (2310.0, 0.15, 0.012)], rng, attack=0.0003)
	mix_at(b, rattle, 0.0, 0.3)
	mix_at(b, rattle * 0.6, 0.018, 0.25)
	mix_at(b, burst(rng, 0.06, 4500, 11000, 0.022, attack=0.002), 0.064, 0.35)
	mix_at(b, dsp.thump(0.08, 190, 120, 0.02, 0.05), 0.055, 0.25)
	return b


# ================================================================ hits

@recipe("hit_flesh_light", -3.0, "punchy light hit: click + thump + slap + wet grains")
def hit_flesh_light(rng):
	b = buf(0.32)
	mix_at(b, click(rng, 0.005, 2000, 12000, 0.0022), 0.0, 0.5)
	mix_at(b, dsp.thump(0.24, 175, 72, 0.022, 0.12, attack=0.0006, drive=1.3), 0.0, 1.0)
	mix_at(b, burst(rng, 0.12, 700, 3300, 0.045, attack=0.0003), 0.0, 0.55)
	mix_at(b, burst(rng, 0.16, 150, 1100, 0.075), 0.0, 0.45)
	for _ in range(6):
		mix_at(b, bubble(rng, math.exp(rng.uniform(math.log(900), math.log(2300))), xi=0.6), rng.uniform(0.004, 0.05), rng.uniform(0.05, 0.16))
	return verb(glue(b, 1.6), "room", 0.1)


@recipe("hit_flesh_heavy", -3.0, "heavy hit: sub thump + crunch + wet splatter")
def hit_flesh_heavy(rng):
	b = buf(0.6)
	mix_at(b, click(rng, 0.006, 1500, 12000, 0.0026), 0.0, 0.65)
	mix_at(b, dsp.thump(0.5, 145, 46, 0.035, 0.3, attack=0.0008, drive=1.9), 0.0, 1.0)
	cr = dsp.sat(burst(rng, 0.16, 1400, 5500, 0.06, attack=0.0003), 4.0)
	mix_at(b, cr, 0.001, 0.3)
	mix_at(b, burst(rng, 0.32, 120, 950, 0.15), 0.0, 0.55)
	mix_at(b, burst(rng, 0.1, 600, 2600, 0.05, attack=0.0003), 0.0, 0.5)
	for _ in range(14):
		g = bubble(rng, math.exp(rng.uniform(math.log(700), math.log(2600))), xi=0.7)
		mix_at(b, g, rng.uniform(0.008, 0.17), rng.uniform(0.04, 0.14))
	for _ in range(20):
		mix_at(b, tick(rng, 1200, 5000), rng.uniform(0.005, 0.12), rng.uniform(0.03, 0.12))
	return verb(glue(b, 1.4), "room", 0.16)


@recipe("hit_wood", -3.0, "training-dummy wood knock with straw rustle")
def hit_wood(rng):
	b = buf(0.4)
	n = ns(0.35)
	m = modes_from(235.0, [1.0, 2.18, 3.79, 5.91, 9.02, 12.98], [1.0, 0.8, 0.6, 0.45, 0.3, 0.2], [0.22, 0.14, 0.09, 0.06, 0.04, 0.03], 4500)
	mix_at(b, modal(n, m, rng, attack=0.0003), 0.0, 0.8)
	mix_at(b, click(rng, 0.004, 1200, 9000, 0.002), 0.0, 0.5)
	mix_at(b, dsp.thump(0.12, 135, 95, 0.02, 0.07), 0.0, 0.55)
	mix_at(b, scatter(ns(0.2), rng, 28, 0.004, 0.15, lambda r: tick(r, 1500, 6000), "exp", 0.04, (0.04, 0.12)), 0.0, 1.0)
	return verb(glue(b, 1.2), "room", 0.1)


@recipe("clash", -3.0, "bright metal blade clash with ring and scrape")
def clash(rng):
	d = 0.85
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, click(rng, 0.004, 2500, 16000, 0.0018), 0.0, 0.75)
	mix_at(b, burst(rng, 0.08, 2200, 9000, 0.032), 0.0, 0.5)
	bar = modes_from(640.0, BAR[:5], [0.45, 0.9, 0.8, 0.6, 0.35], [0.24, 0.45, 0.4, 0.3, 0.2])
	b += 0.55 * modal(n, bar, rng, attack=0.0002, beat=4.0)
	b += 0.5 * mode_cluster(rng, n, 12, 1800, 9500, 0.12, 0.5, tilt=-1.5, beat=5.0)
	b += 0.4 * modal(n, [(410.0, 0.5, 0.05), (690.0, 0.35, 0.04)], rng, attack=0.0003)
	sc = whoosh(rng, 0.14, [(0, 4000), (0.12, 8500)], 0.25, [(0, 0), (0.01, 0.3), (0.06, 0.12), (0.14, 0)])
	mix_at(b, sc, 0.006, 0.5)
	return verb(glue(b, 1.3), "room", 0.12)


@recipe("block", -3.0, "guard block: thud + muted metal")
def block(rng):
	d = 0.45
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, click(rng, 0.004, 1500, 10000, 0.0018), 0.0, 0.6)
	mix_at(b, dsp.thump(0.22, 185, 88, 0.02, 0.1, drive=1.5), 0.0, 0.95)
	bar = modes_from(470.0, BAR[:4], [0.7, 0.8, 0.5, 0.3], [0.09, 0.11, 0.07, 0.05])
	b += 0.5 * modal(n, bar, rng, attack=0.0003, beat=3.0)
	b += 0.3 * mode_cluster(rng, n, 8, 1100, 5000, 0.04, 0.12, beat=2.0)
	mix_at(b, burst(rng, 0.08, 500, 4000, 0.03), 0.0, 0.5)
	return verb(glue(b, 1.5), "room", 0.08)


@recipe("parry_perfect", -3.0, "bright ringing shing + arpeggiated chime")
def parry_perfect(rng):
	d = 1.7
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, click(rng, 0.004, 3000, 18000, 0.0015), 0.0, 0.75)
	mix_at(b, burst(rng, 0.06, 2500, 10000, 0.028), 0.0, 0.45)
	fr = [2217.0, 3089.0, 4012.0, 4733.0, 5890.0, 7121.0, 8420.0]
	am = [0.9, 0.8, 0.75, 0.6, 0.5, 0.35, 0.25]
	tt = [1.25, 1.05, 0.9, 0.8, 0.65, 0.5, 0.4]
	b += 0.45 * modal(n, list(zip(fr, am, tt)), rng, attack=0.0002, beat=3.5)
	b += 0.3 * modal(n, modes_from(900.0, BAR[:2], [0.7, 0.6], [0.25, 0.2]), rng, attack=0.0002)
	sh = whoosh(rng, 0.28, [(0, 3500), (0.1, 9500), (0.28, 8000)], 0.3, [(0, 0), (0.012, 0.5), (0.05, 0.3), (0.28, 0)])
	mix_at(b, sh, 0.0, 0.5)
	mix_at(b, chime(rng, 1760.0, 1.6, 1.5, attack=0.002, hardness=9000), 0.022, 0.38)
	mix_at(b, chime(rng, 2637.0, 1.5, 1.3, attack=0.002, hardness=9000), 0.085, 0.3)
	return verb(b, "plate", 0.22)


@recipe("posture_break", -3.0, "big crashing impact: crack, boom, crash, metal crunch, debris")
def posture_break(rng):
	d = 2.0
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.sat(click(rng, 0.008, 800, 14000, 0.0035) * 2.0, 2.0), 0.0, 0.9)
	mix_at(b, dsp.thump(1.4, 112, 36, 0.11, 0.9, attack=0.001, drive=2.3), 0.0, 1.0)
	mix_at(b, burst(rng, 0.6, 300, 7000, 0.38, slope=-2.0), 0.0, 0.55)
	mix_at(b, dsp.sat(burst(rng, 0.25, 900, 3500, 0.15), 4.0), 0.0, 0.25)
	mc = dsp.sat(mode_cluster(rng, ns(0.8), 14, 350, 3200, 0.1, 0.45, beat=6.0), 3.0)
	mix_at(b, mc, 0.0, 0.4)
	deb = scatter(ns(1.2), rng, 45, 0.04, 1.0, lambda r: ping(r, 1800, 7000, 0.02, 0.08) if r.random() < 0.5 else tick(r, 1500, 7000), "exp", 0.2, (0.04, 0.2))
	mix_at(b, deb, 0.0, 1.0)
	return verb(glue(b, 1.2), "hall", 0.2)


@recipe("execution", -3.0, "deep finishing slash + boom")
def execution(rng):
	d = 2.5
	n = ns(d)
	b = np.zeros(n)
	sl = whoosh(rng, 0.22, [(0, 1500), (0.06, 9500), (0.22, 5000)], 0.35, [(0, 0), (0.04, 0.8), (0.065, 1.0), (0.1, 0.3), (0.22, 0)], tilt=-0.5, smooth_ms=2)
	mix_at(b, sl, 0.0, 0.9)
	mix_at(b, mode_cluster(rng, ns(0.6), 6, 4000, 8000, 0.2, 0.4, beat=4.0), 0.06, 0.25)
	mix_at(b, click(rng, 0.006, 1200, 12000, 0.0025), 0.07, 0.75)
	mix_at(b, dsp.thump(0.5, 150, 50, 0.03, 0.3, drive=2.0), 0.07, 0.7)
	mix_at(b, dsp.sat(burst(rng, 0.15, 1300, 5000, 0.05), 4.0), 0.071, 0.25)
	mix_at(b, dsp.thump(1.9, 76, 28, 0.25, 1.4, attack=0.004, drive=2.6), 0.08, 1.0)
	mix_at(b, modal(ns(1.4), [(55.0, 0.4, 1.0), (88.0, 0.2, 0.6), (131.0, 0.1, 0.4)], rng, attack=0.002), 0.08, 0.6)
	dw = whoosh(rng, 0.95, [(0, 900), (0.95, 150)], 0.8, [(0, 0), (0.1, 0.3), (0.95, 0)], tilt=-2.0)
	mix_at(b, dw, 0.12, 0.35)
	return verb(b, "hall", 0.28)


# ================================================================ movement

@recipe("dodge", -6.0, "quick cloth + air swish")
def dodge(rng):
	d = 0.34
	n = ns(d)
	w = whoosh(rng, d, [(0, 600), (0.07, 1700), (0.18, 1000), (d, 800)], 0.7,
				[(0, 0), (0.06, 1.0), (0.12, 0.4), (0.25, 0.05), (d, 0)], tilt=-2.0, smooth_ms=5)
	cl = whoosh(rng, d, [(0, 350), (0.08, 750), (d, 450)], 0.6, [(0, 0), (0.05, 0.6), (0.14, 0.2), (0.26, 0), (d, 0)])
	cl *= flutter(n, rng, 40.0, 0.8)
	b = w + 0.55 * cl
	mix_at(b, burst(rng, 0.05, 300, 2500, 0.03, attack=0.002), 0.0, 0.18)
	return b


@recipe("perfect_dodge", -4.0, "time-slow: sharp whoosh + shimmer pitching down + low thoom")
def perfect_dodge(rng):
	d = 1.4
	n = ns(d)
	t = tvec(n)
	b = np.zeros(n)
	w = whoosh(rng, 0.3, [(0, 900), (0.07, 3500), (0.3, 1600)], 0.55, [(0, 0), (0.05, 1.0), (0.12, 0.35), (0.3, 0)], smooth_ms=3)
	mix_at(b, w, 0.0, 0.75)
	sh = np.zeros(n)
	for f0 in [2350.0, 2960.0, 3520.0, 4180.0, 4700.0, 5590.0]:
		f = f0 * 2.0 ** (-np.minimum(t, 1.0) / 0.95)
		sh += rng.uniform(0.5, 1.0) * np.sin(dsp.phase_from_freq(f, n, rng.uniform(0, TAU)))
	sh *= env_smooth(n, [(0, 0), (0.04, 0.4), (0.12, 1.0), (0.5, 0.45), (1.1, 0.05), (d, 0)], 20)
	sh *= flutter(n, rng, 9.0, 0.25, 300.0)
	b += 0.12 * sh
	mix_at(b, dsp.thump(1.3, 72, 40, 0.25, 0.95, attack=0.05, drive=1.6), 0.03, 0.7)
	return verb(b, "plate", 0.28)


@recipe("jump", -8.0, "foot push + upward cloth whoosh")
def jump(rng):
	d = 0.3
	n = ns(d)
	b = whoosh(rng, d, [(0, 500), (0.1, 1500), (d, 1100)], 0.7, [(0, 0), (0.03, 0.4), (0.09, 0.8), (0.2, 0.1), (d, 0)])
	b *= flutter(n, rng, 30.0, 0.35)
	mix_at(b, dsp.thump(0.08, 125, 80, 0.015, 0.05, attack=0.001), 0.0, 0.6)
	mix_at(b, scatter(ns(0.08), rng, 14, 0.0, 0.05, lambda r: tick(r, 900, 5000), "uniform", 0.0, (0.05, 0.2)), 0.0, 1.0)
	return b


@recipe("land", -5.0, "landing thud + dust scuff")
def land(rng):
	b = buf(0.42)
	mix_at(b, dsp.thump(0.32, 125, 50, 0.025, 0.16, attack=0.0012, drive=1.6), 0.0, 1.0)
	mix_at(b, burst(rng, 0.22, 250, 3500, 0.1, attack=0.002), 0.0, 0.4)
	mix_at(b, scatter(ns(0.2), rng, 24, 0.0, 0.12, lambda r: tick(r, 1000, 5500), "exp", 0.04, (0.05, 0.2)), 0.002, 1.0)
	cl = whoosh(rng, 0.15, [(0, 400), (0.15, 300)], 0.6, [(0, 0.5), (0.15, 0)])
	mix_at(b, cl, 0.0, 0.15)
	return b


@recipe("footstep_dirt", -11.0, "soft dirt step")
def footstep_dirt(rng):
	b = buf(0.18)
	mix_at(b, dsp.thump(0.1, 115, 72, 0.012, 0.045, attack=0.002), 0.0, 0.75)
	mix_at(b, scatter(ns(0.12), rng, 22, 0.0, 0.07, lambda r: tick(r, 800, 5000), "exp", 0.025, (0.1, 0.4)), 0.001, 1.0)
	mix_at(b, burst(rng, 0.08, 300, 2500, 0.035, attack=0.003), 0.0, 0.35)
	return dsp.lowpass(b, 6500.0)


@recipe("footstep_stone", -11.0, "heel-toe tap on stone")
def footstep_stone(rng):
	b = buf(0.18)
	def tap(a):
		n = ns(0.08)
		y = modal(n, [(1150.0, 0.5, 0.03), (2650.0, 0.35, 0.022), (4100.0, 0.2, 0.015)], rng, attack=0.0002)
		y += 0.5 * dsp.pad_to(click(rng, 0.003, 1500, 9000, 0.0014), n)
		y += 0.6 * dsp.pad_to(dsp.thump(0.06, 165, 110, 0.01, 0.03), n)
		return a * y
	mix_at(b, tap(1.0), 0.0)
	mix_at(b, tap(0.45), 0.034)
	mix_at(b, burst(rng, 0.05, 2000, 7000, 0.02), 0.002, 0.12)
	return verb(b, "tiny", 0.15)


@recipe("footstep_wood", -11.0, "hollow plank step")
def footstep_wood(rng):
	b = buf(0.22)
	def tap(a):
		n = ns(0.16)
		y = modal(n, [(185.0, 1.0, 0.09), (410.0, 0.7, 0.07), (770.0, 0.45, 0.05), (1260.0, 0.3, 0.035), (2100.0, 0.15, 0.02)], rng, attack=0.0005)
		y += 0.3 * dsp.pad_to(click(rng, 0.003, 1200, 7000, 0.0015), n)
		y += 0.4 * dsp.pad_to(dsp.thump(0.08, 140, 100, 0.01, 0.05), n)
		return a * y
	mix_at(b, tap(1.0), 0.0)
	mix_at(b, tap(0.4), 0.04)
	return verb(b, "tiny", 0.1)


# ================================================================ skills

@recipe("skill_frost", -3.0, "易水寒: icy crystalline slash with cold wind and tiny shattering")
def skill_frost(rng):
	d = 1.8
	n = ns(d)
	b = np.zeros(n)
	wind = whoosh(rng, 0.75, [(0, 1500), (0.2, 5000), (0.75, 3000)], 0.9, [(0, 0), (0.15, 0.6), (0.3, 0.4), (0.75, 0)], tilt=-1.0, smooth_ms=12)
	mix_at(b, wind, 0.0, 0.45)
	sl = whoosh(rng, 0.22, [(0, 2200), (0.05, 11000), (0.22, 6000)], 0.3, [(0, 0), (0.035, 0.9), (0.055, 1.0), (0.09, 0.25), (0.22, 0)], tilt=0.0, smooth_ms=2)
	mix_at(b, sl, 0.1, 0.8)
	mix_at(b, click(rng, 0.004, 3000, 16000, 0.0015), 0.13, 0.5)
	mix_at(b, dsp.thump(0.2, 220, 140, 0.03, 0.12), 0.13, 0.22)
	c1 = modal(ns(1.5), modes_from(1870.0, [1.0, 2.32, 4.25, 6.63], [0.5, 0.35, 0.25, 0.15], [1.1, 0.8, 0.5, 0.35]), rng, beat=3.0, attack=0.0005)
	c2 = modal(ns(1.5), modes_from(2490.0, [1.0, 2.32, 4.25], [0.4, 0.28, 0.18], [0.9, 0.6, 0.4]), rng, beat=3.0, attack=0.0005)
	mix_at(b, c1, 0.13, 0.35)
	mix_at(b, c2, 0.16, 0.28)
	sp = scatter(ns(1.3), rng, 40, 0.0, 0.9, lambda r: ping(r, 3000, 11000, 0.03, 0.25, 1), "exp", 0.25, (0.03, 0.12))
	mix_at(b, sp, 0.12, 1.0)
	sh = scatter(ns(0.8), rng, 70, 0.0, 0.5, lambda r: tick(r, 3000, 12000, 0.0002, 0.0012), "exp", 0.08, (0.05, 0.3))
	sh += scatter(ns(0.8), rng, 15, 0.0, 0.4, lambda r: ping(r, 4000, 9000, 0.02, 0.06), "exp", 0.1, (0.05, 0.18))
	mix_at(b, sh, 0.13, 1.0)
	fr = burst(rng, 1.0, 5000, 12000, 0.6, attack=0.05) * flutter(ns(1.0), rng, 120.0, 1.2)
	mix_at(b, fr, 0.15, 0.06)
	return verb(b, "plate", 0.3)


@recipe("skill_wind", -3.0, "风萧萧: rushing wind dash with howl")
def skill_wind(rng):
	d = 1.3
	n = ns(d)
	b = whoosh(rng, d, [(0, 300), (0.32, 2300), (0.7, 900), (d, 600)], [(0, 0.9), (0.3, 0.7), (d, 0.9)],
				[(0, 0), (0.12, 0.35), (0.3, 1.0), (0.45, 0.7), (0.9, 0.15), (d, 0)], tilt=-2.5, smooth_ms=12)
	hw = whistle(rng, d, [(0, 260), (0.34, 1900), (0.72, 760), (d, 520)], [(0, 0), (0.15, 0.2), (0.34, 1.0), (0.6, 0.5), (1.0, 0.05), (d, 0)], breath=0.6, q=18.0)
	hw2 = whistle(rng, d, [(0, 350), (0.34, 2550), (0.72, 1010), (d, 700)], [(0, 0), (0.18, 0.15), (0.36, 0.8), (0.6, 0.35), (1.0, 0.0), (d, 0)], breath=0.6, q=18.0)
	b += 0.3 * hw + 0.2 * hw2
	low = whoosh(rng, d, [(0, 80), (0.3, 220), (d, 120)], 0.6, [(0, 0), (0.2, 0.5), (0.32, 1.0), (0.6, 0.3), (d, 0)], tilt=0.0)
	b += 0.45 * low
	sw = whoosh(rng, 0.25, [(0, 1200), (0.06, 4000), (0.25, 2500)], 0.5, [(0, 0), (0.05, 0.7), (0.25, 0)], smooth_ms=3)
	mix_at(b, sw, 0.55, 0.45)
	return verb(b, "room", 0.12)


@recipe("skill_ultimate", -3.0, "图穷匕见 activation: sub boom + metallic shing at t=0, reverse swell peaking ~0.95 s")
def skill_ultimate(rng):
	d = 2.6
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.thump(2.2, 64, 27, 0.3, 1.6, attack=0.002, drive=2.6), 0.0, 1.0)
	mix_at(b, click(rng, 0.006, 1000, 15000, 0.003), 0.0, 0.7)
	shing = [(2960.0, 0.5, 1.4), (3720.0, 0.4, 1.2), (4630.0, 0.35, 1.0), (5810.0, 0.3, 0.8), (7240.0, 0.2, 0.6), (8800.0, 0.12, 0.45)]
	mix_at(b, modal(ns(2.0), shing, rng, attack=0.0002, beat=4.0), 0.0, 0.45)
	sw = whoosh(rng, 0.35, [(0, 3000), (0.12, 10000), (0.35, 8000)], 0.3, [(0, 0), (0.01, 0.6), (0.1, 0.35), (0.35, 0)], smooth_ms=2)
	mix_at(b, sw, 0.0, 0.45)
	# reverse swell: reversed hall tail of a metallic hit, ending at 0.95 s
	src = modal(ns(0.6), [(2400.0, 0.6, 0.4), (3700.0, 0.5, 0.35), (5200.0, 0.4, 0.3), (430.0, 0.5, 0.3), (610.0, 0.4, 0.25)], rng)
	rv = reverse_tail(src, "hall", 1.1)
	rv *= np.linspace(0.0, 1.0, len(rv)) ** 1.5
	rv = rv / max(float(np.max(np.abs(rv))), 1e-9)
	mix_at(b, dsp.fade(rv, 2.0, 4.0), 0.95 - len(rv) / SR, 0.55)
	ri = whoosh(rng, 0.7, [(0, 500), (0.7, 7000)], 0.6, [(0, 0), (0.6, 0.6), (0.69, 1.0), (0.7, 0)], smooth_ms=1)
	mix_at(b, ri, 0.25, 0.35)
	mix_at(b, chime(rng, 4186.0, 0.8, 0.5, attack=0.001, hardness=12000), 0.95, 0.22)
	mix_at(b, chime(rng, 6272.0, 0.7, 0.4, attack=0.001, hardness=12000), 0.955, 0.12)
	return verb(b, "hall", 0.22)


@recipe("ultimate_slash", -3.0, "razor slash")
def ultimate_slash(rng):
	d = 1.05
	n = ns(d)
	b = np.zeros(n)
	rz = whoosh(rng, 0.15, [(0, 2000), (0.035, 14000), (0.15, 9000)], 0.28, [(0, 0), (0.025, 0.9), (0.04, 1.0), (0.07, 0.2), (0.15, 0)],
				tilt=0.0, smooth_ms=1.5, nfft=256, hop=64)
	mix_at(b, rz, 0.0, 1.0)
	mix_at(b, mode_cluster(rng, ns(0.6), 7, 5000, 10000, 0.15, 0.35, beat=5.0), 0.035, 0.3)
	mix_at(b, click(rng, 0.005, 1500, 14000, 0.002), 0.03, 0.5)
	mix_at(b, dsp.thump(0.6, 105, 38, 0.04, 0.4, drive=2.2), 0.03, 0.8)
	tail = whoosh(rng, 0.85, [(0, 6000), (0.85, 1500)], 0.9, [(0, 0), (0.04, 0.35), (0.85, 0)])
	mix_at(b, tail, 0.05, 0.35)
	return verb(b, "room", 0.14)


@recipe("qi_ready", -6.0, "qi meter full: rising breath into a bright fifth chime")
def qi_ready(rng):
	d = 1.4
	b = buf(d)
	br = whoosh(rng, 0.4, [(0, 600), (0.38, 3500)], 0.7, [(0, 0), (0.3, 0.5), (0.38, 0.6), (0.4, 0)])
	mix_at(b, br, 0.0, 0.45)
	mix_at(b, chime(rng, 1568.0, 1.2, 1.0, attack=0.003, hardness=5000), 0.36, 0.55)
	mix_at(b, chime(rng, 2349.3, 1.1, 0.9, attack=0.003, hardness=5000), 0.42, 0.45)
	sp = scatter(ns(0.6), rng, 15, 0.0, 0.45, lambda r: ping(r, 5000, 10000, 0.08, 0.25, 1), "uniform", 0.0, (0.03, 0.09))
	mix_at(b, sp, 0.36, 1.0)
	return verb(b, "plate", 0.3)


# ================================================================ ranged

@recipe("arrow_shot", -4.0, "crossbow release: trigger click, string thwack, bolt whoosh")
def arrow_shot(rng):
	b = buf(0.5)
	trig = modal(ns(0.05), [(2900.0, 0.5, 0.02), (4700.0, 0.4, 0.015), (6900.0, 0.3, 0.01)], rng, attack=0.0001)
	mix_at(b, trig, 0.0, 0.4)
	mix_at(b, click(rng, 0.003, 2000, 10000, 0.0012), 0.0, 0.3)
	mix_at(b, dsp.thump(0.15, 230, 140, 0.01, 0.06, drive=2.0), 0.006, 0.7)
	string = modal(ns(0.2), [(118.0, 0.6, 0.09), (236.0, 0.3, 0.06), (355.0, 0.2, 0.05), (473.0, 0.1, 0.04)], rng, attack=0.0005)
	mix_at(b, string, 0.006, 0.5)
	mix_at(b, modal(ns(0.1), [(420.0, 0.5, 0.05), (980.0, 0.3, 0.03)], rng, attack=0.0003), 0.006, 0.4)
	w = whoosh(rng, 0.28, [(0, 2500), (0.05, 3600), (0.28, 1800)], 0.4, [(0, 0), (0.02, 0.6), (0.28, 0)], smooth_ms=3)
	mix_at(b, w, 0.01, 0.5)
	return verb(b, "room", 0.08)


@recipe("arrow_hit", -3.0, "arrow thunk + quivering shaft")
def arrow_hit(rng):
	b = buf(0.55)
	mix_at(b, click(rng, 0.004, 1500, 12000, 0.0018), 0.0, 0.8)
	mix_at(b, burst(rng, 0.05, 800, 6000, 0.02), 0.0, 0.55)
	mix_at(b, modal(ns(0.15), [(262.0, 0.8, 0.08), (622.0, 0.5, 0.05), (1310.0, 0.3, 0.03)], rng, attack=0.0003), 0.0, 0.7)
	mix_at(b, dsp.thump(0.12, 165, 92, 0.015, 0.07, drive=1.4), 0.0, 0.6)
	n = ns(0.45)
	t = tvec(n)
	q = np.sin(TAU * 205.0 * t) + 0.35 * np.sin(TAU * 410.0 * t + 0.5)
	q *= (0.55 + 0.45 * np.cos(TAU * 27.0 * t)) * dsp.env_exp(n, 0.35, attack=0.004)
	mix_at(b, q, 0.003, 0.22)
	return verb(b, "room", 0.08)


@recipe("arrow_whiz", -6.0, "arrow flying past with doppler whistle")
def arrow_whiz(rng):
	d = 0.65
	n = ns(d)
	t = tvec(n)
	air = whoosh(rng, d, [(0, 2200), (0.28, 3300), (d, 1700)], 0.35, [(0, 0), (0.2, 0.45), (0.29, 1.0), (0.36, 0.4), (d, 0)], smooth_ms=4)
	air *= flutter(n, rng, 80.0, 0.5)
	f = 2600.0 + 800.0 / (1.0 + np.exp((t - 0.29) / 0.03))
	wh = np.sin(dsp.phase_from_freq(f, n)) * env_smooth(n, [(0, 0), (0.22, 0.3), (0.29, 1.0), (0.34, 0.3), (d, 0)], 5)
	return air + 0.25 * wh


# ================================================================ bodies

@recipe("enemy_death", -4.0, "final thud + darkening whoosh + dissolving ink grains")
def enemy_death(rng):
	d = 1.15
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.thump(0.7, 98, 38, 0.06, 0.45, drive=2.0), 0.0, 0.85)
	mix_at(b, click(rng, 0.005, 800, 9000, 0.002), 0.0, 0.3)
	dw = whoosh(rng, 0.95, [(0, 1800), (0.95, 220)], 0.8, [(0, 0), (0.04, 0.6), (0.3, 0.3), (0.95, 0)], tilt=-3.0)
	mix_at(b, dw, 0.0, 0.5)
	gr = scatter(ns(1.0), rng, 40, 0.05, 0.8, lambda r: burst(r, 0.04, 200, 1500, r.uniform(0.01, 0.03), attack=0.003), "exp", 0.25, (0.05, 0.25))
	mix_at(b, gr, 0.0, 0.6)
	return verb(b, "room", 0.18)


@recipe("body_fall", -3.0, "body hits the ground: two impacts, armor rattle, weapon clank")
def body_fall(rng):
	d = 0.95
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.thump(0.4, 108, 45, 0.03, 0.22, attack=0.0015, drive=1.8), 0.0, 1.0)
	mix_at(b, burst(rng, 0.12, 200, 2000, 0.06, attack=0.001), 0.0, 0.4)
	mix_at(b, dsp.thump(0.3, 122, 55, 0.025, 0.16, attack=0.0015, drive=1.5), 0.12, 0.7)
	mix_at(b, burst(rng, 0.1, 200, 2000, 0.05, attack=0.001), 0.12, 0.3)
	ar = scatter(ns(0.5), rng, 18, 0.0, 0.3, lambda r: ping(r, 1500, 5000, 0.03, 0.1, 3), "exp", 0.08, (0.05, 0.2))
	mix_at(b, ar, 0.0, 1.0)
	mix_at(b, burst(rng, 0.4, 300, 3000, 0.2, attack=0.004), 0.0, 0.18)
	clank = modal(ns(0.4), modes_from(720.0, BAR[:4], [0.6, 0.8, 0.5, 0.3], [0.2, 0.25, 0.18, 0.12]), rng, beat=3.0, attack=0.0002)
	mix_at(b, clank, 0.26, 0.25)
	mix_at(b, click(rng, 0.003, 2000, 10000, 0.0015), 0.26, 0.15)
	return verb(b, "room", 0.12)


@recipe("player_hurt", -3.0, "player takes a hit: heavy dull impact + crunch + muffled whoosh")
def player_hurt(rng):
	b = buf(0.6)
	mix_at(b, click(rng, 0.005, 1200, 10000, 0.002), 0.0, 0.55)
	mix_at(b, dsp.thump(0.38, 152, 54, 0.03, 0.2, attack=0.0008, drive=2.3), 0.0, 1.0)
	mix_at(b, dsp.sat(burst(rng, 0.1, 1200, 5000, 0.04), 4.0), 0.0, 0.28)
	mix_at(b, burst(rng, 0.2, 150, 900, 0.1), 0.0, 0.45)
	mw = whoosh(rng, 0.32, [(0, 1300), (0.32, 280)], 0.8, [(0, 0), (0.02, 0.5), (0.32, 0)], tilt=-2.0)
	mix_at(b, mw, 0.0, 0.3)
	return verb(glue(b, 1.3), "room", 0.1)


# ================================================================ story

@recipe("heartbeat", -3.0, "one low double beat (lub-dub)")
def heartbeat(rng):
	b = buf(0.95)
	def beat(f1, f2, t60, amp):
		x = dsp.thump(0.3, f1, f2, 0.03, t60, attack=0.012, drive=1.6)
		x += 0.25 * dsp.pad_to(dsp.lowpass(burst(rng, 0.2, 30, 300, t60 * 0.8, attack=0.01), 180.0), len(x))
		return amp * x
	mix_at(b, beat(78.0, 48.0, 0.15, 1.0), 0.0)
	mix_at(b, beat(90.0, 58.0, 0.12, 0.72), 0.245)
	b = dsp.peak_eq(b, 140.0, 1.2, 4.0)
	return dsp.lowpass(b, 420.0)


@recipe("sword_draw", -4.0, "sword drawn from scabbard: click, metallic slide, ring")
def sword_draw(rng):
	d = 1.4
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, modal(ns(0.06), [(2400.0, 0.4, 0.03), (3900.0, 0.3, 0.02)], rng, attack=0.0002), 0.0, 0.4)
	mix_at(b, click(rng, 0.003, 2000, 9000, 0.0012), 0.0, 0.3)
	ds = 0.55
	ne = ns(ds)
	exc = dsp.band_noise(ne, rng, 1200, 9000) * flutter(ne, rng, 150.0, 0.8)
	exc *= env_smooth(ne, [(0, 0), (0.04, 0.6), (0.3, 1.0), (0.5, 0.9), (ds, 0)], 8)
	res = mode_cluster(rng, ns(0.3), 12, 1800, 8500, 0.06, 0.2, beat=2.0)
	slide = dsp.fftconvolve(exc, res)
	slide /= max(float(np.max(np.abs(slide))), 1e-9)
	slide = dsp.highpass(slide, 900.0)
	mix_at(b, slide, 0.03, 0.55)
	mix_at(b, exc * 0.15, 0.03, 1.0)
	ring = mode_cluster(rng, ns(1.0), 9, 2500, 8000, 0.5, 0.95, beat=3.0)
	mix_at(b, ring, 0.56, 0.4)
	rel = whoosh(rng, 0.2, [(0, 2500), (0.2, 6000)], 0.4, [(0, 0), (0.03, 0.5), (0.2, 0)], smooth_ms=3)
	mix_at(b, rel, 0.55, 0.3)
	return verb(b, "room", 0.15)


@recipe("dagger_reveal", -3.0, "图穷匕见: fast bright unsheathe, long ringing dagger, low dramatic hit")
def dagger_reveal(rng):
	d = 3.0
	n = ns(d)
	b = np.zeros(n)
	ds = 0.22
	ne = ns(ds)
	exc = dsp.band_noise(ne, rng, 2000, 12000) * flutter(ne, rng, 200.0, 0.8)
	exc *= env_smooth(ne, [(0, 0), (0.02, 0.5), (0.16, 1.0), (ds, 0)], 4)
	res = mode_cluster(rng, ns(0.2), 10, 2500, 10000, 0.05, 0.15, beat=2.0)
	sl = dsp.fftconvolve(exc, res)
	sl = dsp.highpass(sl / max(float(np.max(np.abs(sl))), 1e-9), 1500.0)
	mix_at(b, sl, 0.0, 0.5)
	ring = [(3150.0, 0.5, 1.8), (4410.0, 0.45, 1.5), (5230.0, 0.35, 1.3), (6680.0, 0.3, 1.0), (8020.0, 0.2, 0.8), (9500.0, 0.12, 0.6)]
	mix_at(b, modal(ns(2.6), ring, rng, attack=0.0002, beat=3.0), 0.22, 0.5)
	mix_at(b, click(rng, 0.004, 3000, 16000, 0.0015), 0.22, 0.4)
	sh = whoosh(rng, 0.3, [(0, 3000), (0.1, 10000), (0.3, 7000)], 0.3, [(0, 0), (0.01, 0.6), (0.08, 0.3), (0.3, 0)], smooth_ms=2)
	mix_at(b, sh, 0.22, 0.4)
	mix_at(b, dsp.thump(1.6, 62, 32, 0.2, 1.1, attack=0.003, drive=2.0), 0.22, 0.6)
	return verb(b, "palace", 0.3)


@recipe("cloth_tear", -4.0, "a sleeve ripped apart: accelerating fibre snaps")
def cloth_tear(rng):
	d = 0.9
	n = ns(d)
	b = np.zeros(n)
	t = 0.0
	end = 0.58
	while t < end:
		rate = 160.0 + 1000.0 * min(1.0, t / 0.18) * (1.0 - 0.35 * max(0.0, (t - 0.4) / 0.18))
		t += rng.exponential(1.0 / rate)
		if t >= end:
			break
		a = rng.lognormal(0.0, 0.5) * (0.5 + 0.5 * min(1.0, t / 0.1))
		mix_at(b, tick(rng, 900, 6500, 0.0002, 0.0012, (0.7, 2.0)), t, 0.12 * a)
	tex = dsp.band_noise(n, rng, 700, 5000) * env_smooth(n, [(0, 0), (0.03, 0.4), (0.18, 1.0), (0.5, 0.9), (0.6, 0.0), (d, 0)], 6)
	tex *= flutter(n, rng, 300.0, 0.9, 2000.0)
	b += 0.22 * tex
	body = dsp.band_noise(n, rng, 220, 900) * env_smooth(n, [(0, 0), (0.05, 0.5), (0.2, 1.0), (0.58, 0.7), (0.62, 0), (d, 0)], 8)
	b += 0.15 * body
	mix_at(b, tick(rng, 1500, 4000, 0.002, 0.003), 0.585, 0.5)
	flap = whoosh(rng, 0.25, [(0, 900), (0.25, 400)], 0.7, [(0, 0), (0.03, 0.5), (0.25, 0)])
	mix_at(b, flap, 0.59, 0.3)
	return verb(b, "room", 0.1)


@recipe("pillar_hit", -3.0, "dagger strikes a bronze pillar: clang with long ring")
def pillar_hit(rng):
	d = 4.6
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, click(rng, 0.004, 2000, 16000, 0.002), 0.0, 0.9)
	mix_at(b, burst(rng, 0.05, 1500, 9000, 0.02), 0.0, 0.5)
	ratios = [1.0, 1.58, 2.24, 2.91, 3.47, 4.12, 4.93, 5.74, 6.69, 7.61, 8.82, 10.3, 12.1, 14.6, 17.7, 21.4]
	modes = []
	for r in ratios:
		f = 236.0 * r * (1.0 + rng.uniform(-0.004, 0.004))
		a = rng.uniform(0.55, 1.0) * r ** -0.45 * dsp.mallet_gain(f, 6000.0)
		t60 = float(np.clip(4.6 * r ** -0.6, 0.35, 4.6))
		modes.append((f, a, t60))
	mix_at(b, modal(ns(4.6), modes, rng, attack=0.0002, beat=1.5), 0.0, 0.9)
	mix_at(b, mode_cluster(rng, ns(0.6), 5, 4000, 9000, 0.2, 0.5, beat=3.0), 0.0, 0.25)
	mix_at(b, dsp.thump(0.2, 185, 120, 0.02, 0.1), 0.0, 0.3)
	return verb(b, "palace", 0.32)


@recipe("bell_toll", -3.0, "bianzhong-like bronze bell (A3 with weak C4 second tone)")
def bell_toll(rng):
	d = 6.0
	n = ns(d)
	f0 = 220.0
	ratios = [1.0, 1.189, 2.38, 2.71, 3.26, 4.12, 5.02, 6.17, 7.4, 8.9]
	amps = [1.0, 0.28, 0.6, 0.45, 0.35, 0.25, 0.18, 0.12, 0.08, 0.05]
	t60s = [4.6, 3.6, 2.3, 1.9, 1.5, 1.1, 0.85, 0.65, 0.5, 0.4]
	modes = modes_from(f0, ratios, amps, t60s, hardness=2600.0)
	y = modal(n, modes, rng, attack=0.0015, beat=1.4, beat_mix=0.45)
	y += dsp.pad_to(burst(rng, 0.04, 300, 3000, 0.012, attack=0.0005), n) * 0.3
	y += dsp.pad_to(dsp.thump(0.08, 310, 220, 0.01, 0.04), n) * 0.25
	return verb(y, "hall", 0.28)


@recipe("drum_hit", -3.0, "big war drum hit")
def drum_hit(rng):
	y = drum_voice(rng, 68.0, 1.8, 1.0, 0.4)
	return verb(y, "hall", 0.2)


@recipe("alarm_drum", -3.0, "rapid alarm drum roll (~3 s) ending on an accent")
def alarm_drum(rng):
	d = 4.0
	b = buf(d)
	voices = [[drum_voice(rng, 66.0 * rng.uniform(0.985, 1.015), 1.2, 1.0, rng.uniform(0.3, 0.5)) for _ in range(5)],
				[drum_voice(rng, 75.0 * rng.uniform(0.985, 1.015), 1.2, 1.0, rng.uniform(0.3, 0.5)) for _ in range(5)]]
	t = 0.0
	k = 0
	while t < 2.85:
		prog = t / 2.85
		interval = 0.165 - 0.095 * prog ** 0.8
		amp = 0.5 + 0.42 * prog + rng.uniform(-0.06, 0.06)
		if k % 2 == 1:
			amp *= 0.86
		v = voices[k % 2][rng.integers(0, 5)]
		mix_at(b, v, t + rng.uniform(-0.006, 0.006), amp)
		t += interval
		k += 1
	mix_at(b, voices[0][0], 2.95, 1.25)
	mix_at(b, voices[1][1], 2.955, 0.9)
	return verb(b, "hall", 0.22)


@recipe("gate_slam", -3.0, "huge wooden gate slam with iron rattle")
def gate_slam(rng):
	d = 3.6
	n = ns(d)
	b = np.zeros(n)
	ap = whoosh(rng, 0.26, [(0, 200), (0.26, 650)], 0.8, [(0, 0), (0.2, 0.35), (0.26, 0.6)])
	mix_at(b, ap, 0.0, 0.3)
	t0 = 0.26
	mix_at(b, dsp.thump(2.0, 62, 30, 0.2, 1.2, attack=0.002, drive=2.3), t0, 1.0)
	wood = [(92.0, 1.0, 0.6), (205.0, 0.8, 0.45), (338.0, 0.6, 0.35), (515.0, 0.45, 0.25), (760.0, 0.3, 0.18), (1100.0, 0.2, 0.12)]
	mix_at(b, modal(ns(1.0), wood, rng, attack=0.0005), t0, 0.7)
	mix_at(b, burst(rng, 0.4, 150, 5000, 0.2, slope=-3.0), t0, 0.6)
	mix_at(b, click(rng, 0.006, 500, 8000, 0.003), t0, 0.6)
	for _ in range(6):
		base = rng.uniform(500, 900)
		c = modal(ns(0.35), modes_from(base, BAR[:4], [0.6, 0.8, 0.5, 0.3], [0.2, 0.18, 0.12, 0.08]), rng, beat=3.0, attack=0.0002)
		mix_at(b, c, t0 + 0.015 + rng.exponential(0.08), rng.uniform(0.08, 0.25))
	dust = scatter(ns(1.2), rng, 30, 0.02, 1.0, lambda r: tick(r, 800, 5000), "exp", 0.2, (0.02, 0.07))
	mix_at(b, dust, t0, 1.0)
	return verb(b, "palace", 0.32)


def _formant_gain(formants, floor=0.015):
	def g(t, f):
		out = np.full(np.broadcast_shapes(t.shape, f.shape), floor)
		for (F, B, A) in formants:
			out = out + A * np.exp(-0.5 * ((f - F) / B) ** 2)
		return out
	return g


@recipe("crowd_gasp", -5.0, "crowd gasps then murmurs (no words)")
def crowd_gasp(rng):
	d = 2.4
	n = ns(d)
	b = np.zeros(n)
	for _ in range(16):
		on = max(0.0, rng.normal(0.12, 0.05))
		ln = rng.uniform(0.45, 0.8)
		m = ns(ln)
		k = rng.uniform(0.9, 1.12)
		src = rng.standard_normal(m)
		fm = [(700 * k, 120 * k, 1.0), (1200 * k, 160 * k, 0.6), (2550 * k, 220 * k, 0.3)]
		v = dsp.stft_gain(src, _formant_gain(fm), 512, 128)
		v *= env_smooth(m, [(0, 0), (rng.uniform(0.05, 0.1), 1.0), (0.2, 0.55), (ln, 0)], 10)
		if rng.random() < 0.4:
			f0 = rng.uniform(150, 300)
			vs = dsp.saw(f0 * (1 + 0.05 * dsp.lfo_noise(m, rng, 3.0)), m)
			vs = dsp.stft_gain(vs, _formant_gain([(620 * k, 90, 1.0), (1050 * k, 120, 0.5), (2500 * k, 200, 0.2)]), 512, 128)
			v += 0.25 * vs * env_smooth(m, [(0, 0), (0.08, 1.0), (0.25, 0.3), (ln, 0)], 10)
		mix_at(b, v, on, rng.uniform(0.4, 1.0))
	vowels = [(730, 1090, 2440), (530, 1840, 2480), (300, 870, 2240), (570, 840, 2410), (270, 2290, 3010)]
	for _ in range(12):
		on = rng.uniform(0.35, 0.7)
		ln = rng.uniform(1.0, 1.7)
		m = ns(ln)
		f0 = rng.uniform(110, 240) * (1.0 + 0.06 * dsp.lfo_noise(m, rng, 2.0))
		src = dsp.saw(f0, m) + 0.3 * rng.standard_normal(m)
		syl = [vowels[i] for i in rng.integers(0, 5, size=12)]
		rate = rng.uniform(4.0, 6.0)

		def g(t, f, syl=syl, rate=rate):
			idx = np.clip((t * rate).astype(int), 0, len(syl) - 1)[:, 0]
			F = np.array(syl, dtype=np.float64)[idx]
			out = np.full((t.shape[0], f.shape[1]), 0.01)
			for j, (B, A) in enumerate([(90.0, 1.0), (120.0, 0.5), (180.0, 0.25)]):
				out += A * np.exp(-0.5 * ((f - F[:, j:j + 1]) / B) ** 2)
			return out
		v = dsp.stft_gain(src, g, 1024, 256)
		v *= 0.5 + 0.5 * np.sin(TAU * rate * tvec(m) + rng.uniform(0, TAU)) ** 2
		v *= env_smooth(m, [(0, 0), (0.25, 1.0), (ln * 0.6, 0.7), (ln, 0)], 20)
		mix_at(b, v, on, rng.uniform(0.1, 0.22))
	b = dsp.lowpass(b, 4500.0)
	return verb(b, "hall", 0.3)


@recipe("rage", -3.0, "low distorted roar-like swell (no voice)")
def rage(rng):
	d = 2.5
	n = ns(d)
	t = tvec(n)
	env = env_smooth(n, [(0, 0), (1.6, 1.0), (2.1, 0.95), (2.45, 0), (d, 0)], 30) ** 1.6
	pitch = 1.0 + 0.22 * env
	growl = 1.0 + 0.55 * np.sin(TAU * 31.0 * t + 2.0 * dsp.lfo_noise(n, rng, 6.0))
	src = (dsp.saw(46.0 * pitch, n) + dsp.saw(46.7 * pitch, n) + 0.7 * dsp.saw(69.2 * pitch, n)) * growl
	fc = 150.0 + 1300.0 * env
	y = dsp.svf_tv(src, fc, 1.6, "lp")
	br = dsp.svf_tv(rng.standard_normal(n), 300.0 + 1200.0 * env, 1.2, "bp")
	y = y / max(float(np.std(y)), 1e-9) + 0.45 * br / max(float(np.std(br)), 1e-9)
	y *= env
	drive = 1.0 + 3.0 * env
	y = np.tanh(drive * y * 0.6) / np.tanh(drive * 0.6 + 1e-9)
	y += 0.5 * np.sin(TAU * 34.0 * t) * env
	return verb(y, "room", 0.12)


@recipe("medicine_bag", -5.0, "medicine bag thrown: soft thump + dry herb rattle")
def medicine_bag(rng):
	b = buf(0.85)
	mix_at(b, dsp.thump(0.2, 142, 76, 0.02, 0.09, attack=0.002, drive=1.4), 0.0, 0.9)
	mix_at(b, burst(rng, 0.06, 200, 1500, 0.03, attack=0.001), 0.0, 0.4)
	her = scatter(ns(0.5), rng, 60, 0.005, 0.35, lambda r: tick(r, 2000, 7000, 0.0003, 0.0012), "exp", 0.08, (0.05, 0.25))
	her += scatter(ns(0.5), rng, 22, 0.005, 0.3, lambda r: tick(r, 800, 2500, 0.0006, 0.002), "exp", 0.07, (0.05, 0.2))
	mix_at(b, her, 0.0, 1.0)
	mix_at(b, dsp.thump(0.12, 130, 90, 0.02, 0.06, attack=0.002), 0.12, 0.25)
	return verb(b, "room", 0.08)


@recipe("shatter", -3.0, "pottery / jar shatter with bouncing shards")
def shatter(rng):
	d = 1.6
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.thump(0.15, 205, 120, 0.02, 0.07), 0.0, 0.5)
	mix_at(b, click(rng, 0.005, 1500, 15000, 0.002), 0.0, 0.8)
	mix_at(b, mode_cluster(rng, ns(0.4), 10, 1200, 5000, 0.05, 0.2), 0.0, 0.55)
	mix_at(b, burst(rng, 0.3, 1500, 10000, 0.12), 0.0, 0.4)
	sh = scatter(n, rng, 70, 0.008, 1.0, lambda r: ping(r, 2000, 9000, 0.02, 0.12, 3), "exp", 0.15, (0.05, 0.45), amp_tau=0.4)
	b += sh
	for _ in range(6):
		tt = rng.uniform(0.05, 0.25)
		gap = rng.uniform(0.07, 0.14)
		a = rng.uniform(0.15, 0.3)
		p = ping(rng, 2500, 7000, 0.02, 0.06, 2)
		for _k in range(4):
			mix_at(b, p, tt, a)
			tt += gap
			gap *= 0.62
			a *= 0.5
	return verb(b, "room", 0.15)


@recipe("wind_gust", -5.0, "a single wind gust with whistle")
def wind_gust(rng):
	d = 3.0
	n = ns(d)
	env = env_smooth(n, [(0, 0), (0.6, 0.35), (1.15, 1.0), (1.7, 0.6), (2.6, 0.12), (d, 0)], 40)
	base = whoosh(rng, d, [(0, 350), (1.1, 900), (1.6, 700), (d, 400)], 0.9, [(0, 1), (d, 1)], tilt=-3.0) * env
	base *= 1.0 + 0.25 * dsp.lfo_noise(n, rng, 3.0)
	w1 = whistle(rng, d, [(0, 620), (1.15, 980), (1.8, 700), (d, 600)], [(0, 1), (d, 1)], breath=0.7, q=25.0) * env ** 2
	ru = dsp.band_noise(n, rng, 3000, 7000) * env ** 2 * flutter(n, rng, 25.0, 0.8)
	return base + 0.16 * w1 + 0.1 * ru


@recipe("water_splash", -4.0, "splash: plop, spray, bubbles and falling drops")
def water_splash(rng):
	d = 1.5
	n = ns(d)
	b = np.zeros(n)
	mix_at(b, dsp.thump(0.12, 300, 140, 0.015, 0.06), 0.0, 0.5)
	mix_at(b, burst(rng, 0.12, 200, 2500, 0.05, attack=0.001), 0.0, 0.5)
	sp = burst(rng, 0.55, 1200, 12000, 0.25, attack=0.004) * flutter(ns(0.55), rng, 150.0, 1.1, 2000.0)
	mix_at(b, sp, 0.003, 0.4)
	bb = scatter(n, rng, 45, 0.01, 0.6, lambda r: bubble(r, math.exp(r.uniform(math.log(500), math.log(2800))), xi=r.uniform(0.2, 0.8)), "exp", 0.18, (0.05, 0.4))
	b += bb
	dr = scatter(n, rng, 12, 0.3, 1.2, lambda r: bubble(r, math.exp(r.uniform(math.log(900), math.log(2200))), xi=0.6), "uniform", 0.0, (0.03, 0.12))
	b += dr
	return verb(b, "outdoor", 0.1)


def _zhu_excitation(rng, f0, strength=1.0):
	per = SR / f0
	m = 64
	e = np.zeros(m + int(per) + 8)
	pulse = np.hanning(26) * strength
	e[:26] += pulse
	e[:40] += 0.35 * strength * rng.standard_normal(40) * np.hanning(40)
	pos = int(per * 0.13)
	e2 = e.copy()
	e2[pos:] -= 0.85 * e[:len(e) - pos]   # strike position comb
	return e2


def zhu_pluck(rng, f0, dur, amp=1.0, vib_start=-1.0, slide_from=0.0, t60=2.6):
	n = ns(dur)
	t = tvec(n)
	f = f0 * (1.0 + 0.012 * np.exp(-t / 0.03))
	if slide_from > 0:
		f = f * (slide_from / f0 + (1.0 - slide_from / f0) * (1.0 - np.exp(-t / 0.05)))
	if vib_start >= 0:
		v = np.clip((t - vib_start) / 0.3, 0.0, 1.0)
		f = f * (1.0 + 0.0075 * v * np.sin(TAU * 5.2 * np.maximum(t - vib_start, 0.0)))
	exc = _zhu_excitation(rng, f0, 1.0)
	y = dsp.karplus(f, n, exc, t60=t60, bright=0.82)
	y = y / max(float(np.max(np.abs(y))), 1e-9)
	tock = modal(ns(0.06), [(780.0, 0.3, 0.03), (1650.0, 0.2, 0.02)], rng, attack=0.0003)
	tock += 0.4 * dsp.pad_to(click(rng, 0.003, 1500, 8000, 0.0012), len(tock))
	y[:len(tock)] += 0.35 * tock
	return amp * y


def _zhu_body(y):
	y = dsp.peak_eq(y, 190.0, 2.0, 4.0)
	y = dsp.peak_eq(y, 450.0, 3.0, 3.0)
	y = dsp.peak_eq(y, 1100.0, 2.0, 2.0)
	return dsp.high_shelf(y, 5000.0, -4.0)


@recipe("zhu_note", -4.0, "single struck zhu string (A3, slight tension glide)")
def zhu_note(rng):
	y = zhu_pluck(rng, 220.0, 3.0, 1.0, vib_start=0.6)
	return verb(_zhu_body(y), "room", 0.18)


@recipe("zhu_phrase", -4.0, "zhu phrase E4 D4 C4 -> A3 (slide + vibrato), A minor pentatonic")
def zhu_phrase(rng):
	b = buf(4.8)
	mix_at(b, zhu_pluck(rng, 329.63, 1.4, 0.95, t60=1.6), 0.0)
	mix_at(b, zhu_pluck(rng, 293.66, 1.4, 0.8, t60=1.7), 0.42)
	mix_at(b, zhu_pluck(rng, 261.63, 1.6, 0.88, t60=1.9), 0.84)
	mix_at(b, zhu_pluck(rng, 220.0, 3.3, 1.0, vib_start=0.45, slide_from=207.65, t60=2.8), 1.45)
	return verb(_zhu_body(b), "hall", 0.18)
