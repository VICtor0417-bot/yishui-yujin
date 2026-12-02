"""profile.py <id> [seconds_per_step] - loudness/brightness timeline of a rendered track."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
import soundfile as sf
import synth as S

tid = sys.argv[1]
step = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0
x, sr = sf.read(os.path.join(HERE, "..", "..", "assets", "audio", "music", tid + ".ogg"), always_2d=True)
m = x.mean(axis=1)
w = int(step * sr)
rows = []
for i in range(0, len(m) - w // 2, w):
    seg = m[i:i + w]
    r = 20 * np.log10(np.sqrt(np.mean(seg ** 2)) + 1e-9)
    X = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    f = np.fft.rfftfreq(len(seg), 1.0 / sr)
    cen = float(np.sum(f * X) / (np.sum(X) + 1e-9))
    rows.append((i / sr, r, cen))
for t, r, c in rows:
    bar = '#' * max(0, int((r + 50) * 1.2))
    print("%6.1fs %6.1f dB  cent %5.0f Hz  %s" % (t, r, c, bar))
# seam detail (100 ms windows around the wrap)
if len(sys.argv) > 3:
    k = int(0.1 * sr)
    seq = np.concatenate([m[-10 * k:], m[:10 * k]])
    print("seam: last 1 s | first 1 s (100 ms RMS dB)")
    print(" ".join("%5.1f" % (20 * np.log10(np.sqrt(np.mean(seq[j:j + k] ** 2)) + 1e-9)) for j in range(0, len(seq), k)))
