"""Self-test for dsp.py: compares the vectorised IIR with a naive loop, checks
filter responses, STFT identity, KS pitch and loudness reference values."""
import os
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import numpy as np
import dsp

rng = np.random.default_rng(1)


def naive_biquad(x, b, a):
	b0, b1, b2 = [v / a[0] for v in b]
	a1, a2 = a[1] / a[0], a[2] / a[0]
	y = np.zeros_like(x)
	x1 = x2 = y1 = y2 = 0.0
	for i, v in enumerate(x):
		o = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2, x1 = x1, v
		y2, y1 = y1, o
		y[i] = o
	return y


x = rng.standard_normal(30000)
worst = 0.0
for kind, f0, q, g in [("lp", 200, 0.707, 0), ("lp", 15000, 0.707, 0), ("hp", 30, 0.6, 0), ("bp", 1000, 8, 0),
						("peak", 300, 2, 6), ("ls", 120, 0.707, -6), ("hs", 5000, 0.707, 4), ("lp", 40, 0.5, 0),
						("bp", 60, 30, 0), ("hp", 20000, 0.707, 0)]:
	b, a = dsp.rbj(kind, f0, q, g)
	y1 = dsp.biquad(x, b, a)
	y2 = naive_biquad(x, b, a)
	err = float(np.max(np.abs(y1 - y2)) / (np.max(np.abs(y2)) + 1e-12))
	worst = max(worst, err)
	print(f"biquad {kind:5s} f0={f0:6} q={q:5} rel.err={err:.2e}")
print("worst biquad error", worst)

# frequency response of lowpass at cutoff: impulse response FFT
imp = np.zeros(65536)
imp[0] = 1
for kind, f0 in [("lp", 1000), ("hp", 1000)]:
	h = dsp.biquad(imp, *dsp.rbj(kind, f0, 0.7071))
	H = np.abs(np.fft.rfft(h))
	f = np.fft.rfftfreq(len(h), 1 / dsp.SR)
	i = np.argmin(np.abs(f - f0))
	print(kind, "gain at fc %.2f dB" % (20 * np.log10(H[i])))

# one-pole
h = dsp.onepole_lp(imp, 1000)
H = np.abs(np.fft.rfft(h))
f = np.fft.rfftfreq(len(h), 1 / dsp.SR)
print("onepole lp at 1k: %.2f dB" % (20 * np.log10(H[np.argmin(np.abs(f - 1000))])))

# STFT identity
y = dsp.stft_gain(x, lambda t, f: np.ones((t.shape[0], f.shape[1])))
print("stft identity err %.2e" % float(np.max(np.abs(y - x))))
yc = dsp.stft_gain(x[:4096 * 4], lambda t, f: np.ones((t.shape[0], f.shape[1])), circular=True)
print("stft circular identity err %.2e" % float(np.max(np.abs(yc - x[:4096 * 4]))))

# svf vs biquad lowpass (both 2nd order butterworth-ish)
s = dsp.svf_tv(x, 800.0, 0.7071, "lp")
bq = dsp.lowpass(x, 800.0, 0.7071)
print("svf vs biquad lp diff %.3e" % float(np.max(np.abs(s - bq)) / np.max(np.abs(bq))))

# Karplus pitch
n = dsp.ns(1.0)
exc = rng.standard_normal(100) * np.hanning(100)
ks = dsp.karplus(220.0, n, exc, t60=2.0, bright=0.7)
seg = ks[4410:4410 + 32768] if len(ks) > 4410 + 32768 else ks[2000:]
X = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), 1 << 18))
f = np.fft.rfftfreq(1 << 18, 1 / dsp.SR)
m = (f > 150) & (f < 300)
print("KS 220 Hz -> measured %.2f Hz" % f[m][np.argmax(X[m])])

# loudness: 1 kHz sine at -20 dBFS stereo should be about -20 LUFS (+ -3.01 for one channel)
t = dsp.tvec(dsp.ns(5.0))
sn = 0.1 * np.sin(2 * math.pi * 1000 * t)
print("loudness 1k -20dBFS mono:", dsp.loudness(sn))
print("loudness 1k -20dBFS stereo:", dsp.loudness(np.stack([sn, sn], 1)))

# limiter
z = rng.standard_normal(20000) * 0.3
z[5000] = 3.0
lz = dsp.limiter(z, -3.0)
print("limiter peak %.2f dBFS" % float(dsp.a2db(np.max(np.abs(lz)))))
ir = dsp.make_ir(1.5, rng)
print("IR shape", ir.shape, "energy", float(np.sum(ir ** 2)))
print("smooth_fast_len(1000001)=", dsp.smooth_fast_len(1000001))
