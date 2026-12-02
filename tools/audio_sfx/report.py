"""report.py - verify and analyse every rendered SFX / ambience file.

    python -I report.py            # full report (also written to report.txt)
    python -I report.py sfx clash  # only selected SFX ids (detailed envelope)
    python -I report.py amb        # only ambience

Checks: contract id coverage, format (rate / channels / subtype), duration,
sample peak, clipping, NaN, DC, first/last sample, loudness (BS.1770),
envelope (attack, -20/-40 dB decay), spectral centroid + band energy split,
and for ambience the loop seam (sample jump, RMS step and spectral flux at the
wrap point vs the rest of the file), measured on the decoded OGG.
"""
from __future__ import annotations

import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import json
import math
import numpy as np
import soundfile as sf

import dsp
from build_sfx import SFX_IDS, OUT_DIR as SFX_DIR, PROJECT

AMB_DIR = os.path.join(PROJECT, "assets", "audio", "amb")
AMB_IDS = ["amb_river", "amb_reeds", "amb_night", "amb_rain", "amb_palace", "amb_wind", "amb_city", "amb_fire"]
BANDS = [(0, 80, "sub"), (80, 300, "low"), (300, 1200, "lmid"), (1200, 4000, "mid"), (4000, 10000, "high"), (10000, 22050, "air")]

lines: list = []


def out(s: str = "") -> None:
	print(s, flush=True)
	lines.append(s)


def band_pct(x: np.ndarray) -> list:
	X = np.abs(np.fft.rfft(x)) ** 2
	f = np.fft.rfftfreq(len(x), 1.0 / dsp.SR)
	tot = max(float(np.sum(X)), 1e-20)
	return [100.0 * float(np.sum(X[(f >= lo) & (f < hi)])) / tot for lo, hi, _ in BANDS]


def env_db(x: np.ndarray, ms: float = 5.0) -> np.ndarray:
	return dsp.env_profile(x, ms)


def momentary_max(x: np.ndarray, win: float) -> float:
	"""Max K-weighted loudness over `win` s windows; short files are zero padded."""
	xx = x if x.ndim == 2 else x[:, None]
	W = int(win * dsp.SR)
	if xx.shape[0] < W:
		xx = np.concatenate([xx, np.zeros((W - xx.shape[0], xx.shape[1]))])
	kw = np.stack([dsp._k_weight(xx[:, c]) for c in range(xx.shape[1])], axis=1)
	ms = dsp._block_ms(kw, win, win / 4.0)
	return float(-0.691 + 10 * np.log10(max(float(np.max(ms)), 1e-20)))


def analyse_sfx(sid: str, detail: bool) -> dict:
	path = os.path.join(SFX_DIR, sid + ".wav")
	info = sf.info(path)
	x, sr = sf.read(path, dtype="float64", always_2d=False)
	problems = []
	if sr != 44100:
		problems.append("rate %d" % sr)
	if info.channels != 1:
		problems.append("channels %d" % info.channels)
	if info.subtype != "PCM_16":
		problems.append("subtype " + info.subtype)
	if not np.all(np.isfinite(x)):
		problems.append("NaN/Inf")
	peak = float(np.max(np.abs(x)))
	clip = int(np.sum(np.abs(x) >= 0.99997))
	if clip:
		problems.append("clipped %d" % clip)
	if abs(x[0]) > 1e-3 or abs(x[-1]) > 1e-3:
		problems.append("edge %.4f/%.4f" % (x[0], x[-1]))
	dc = float(np.mean(x))
	if abs(dc) > 2e-3:
		problems.append("dc %.4f" % dc)
	e = env_db(x, 5.0)
	ip = int(np.argmax(e))
	pk_db = float(e[ip])
	after = e[ip:]

	def first_below(d):
		idx = np.nonzero(after < pk_db - d)[0]
		return (ip + int(idx[0])) * 5.0 if len(idx) else float("nan")
	r = {
		"id": sid, "dur": len(x) / sr, "peak_db": float(dsp.a2db(peak)),
		"m400": momentary_max(x, 0.4), "m100": momentary_max(x, 0.1),
		"crest": float(dsp.a2db(peak) - dsp.a2db(np.sqrt(np.mean(x ** 2)))),
		"attack_ms": ip * 5.0, "d20_ms": first_below(20.0), "d40_ms": first_below(40.0),
		"centroid": dsp.spectral_centroid(x), "bands": band_pct(x), "problems": problems,
	}
	if detail:
		r["env10"] = env_db(x, 10.0).tolist()
	return r


def seam_stats(x: np.ndarray) -> dict:
	"""x: (n, 2) decoded loop. Compare the wrap point with every other point."""
	m = x.mean(axis=1)
	d = np.abs(np.diff(m))
	jump = abs(float(m[0] - m[-1]))
	p999 = float(np.percentile(d, 99.9))
	W = int(0.05 * dsp.SR)
	rms = lambda s: float(dsp.a2db(np.sqrt(np.mean(s ** 2) + 1e-20)))
	rms_step = rms(m[:W]) - rms(m[-W:])
	# typical 50 ms RMS step anywhere
	nb = len(m) // W
	blk = np.sqrt(np.mean(m[:nb * W].reshape(nb, W) ** 2, axis=1) + 1e-20)
	steps = np.abs(np.diff(dsp.a2db(blk)))
	# spectral flux across the seam vs elsewhere (100 ms windows)
	F = 4096
	def spec(seg):
		return np.log(np.abs(np.fft.rfft(seg * np.hanning(len(seg)))) + 1e-9)
	seam_flux = float(np.mean(np.abs(spec(m[:F]) - spec(m[-F:]))))
	rng = np.random.default_rng(0)
	fl = []
	for _ in range(60):
		i = int(rng.integers(F, len(m) - F))
		fl.append(float(np.mean(np.abs(spec(m[i:i + F]) - spec(m[i - F:i])))))
	fl = np.array(fl)
	return {"jump": jump, "jump_ratio": jump / max(p999, 1e-9), "rms_step_db": rms_step,
			"rms_step_p95": float(np.percentile(steps, 95)),
			"flux_z": (seam_flux - float(np.mean(fl))) / max(float(np.std(fl)), 1e-9)}


def analyse_amb(aid: str) -> dict:
	path = os.path.join(AMB_DIR, aid + ".ogg")
	info = sf.info(path)
	x, sr = sf.read(path, dtype="float64", always_2d=True)
	problems = []
	if sr != 44100:
		problems.append("rate %d" % sr)
	if x.shape[1] != 2:
		problems.append("channels %d" % x.shape[1])
	if not np.all(np.isfinite(x)):
		problems.append("NaN/Inf")
	dur = x.shape[0] / sr
	if not (59.0 <= dur <= 91.0):
		problems.append("duration %.1f" % dur)
	peak = float(np.max(np.abs(x)))
	if peak >= 0.999:
		problems.append("clipping")
	L = dsp.loudness(x)
	c = float(np.corrcoef(x[:, 0], x[:, 1])[0, 1])
	s = seam_stats(x)
	if s["jump_ratio"] > 1.0:
		problems.append("seam jump")
	if abs(s["rms_step_db"]) > max(1.5, 2.0 * s["rms_step_p95"]):
		problems.append("seam rms step")
	if s["flux_z"] > 3.0:
		problems.append("seam spectral flux")
	m = x.mean(axis=1)
	return {"id": aid, "dur": dur, "subtype": info.subtype, "peak_db": float(dsp.a2db(peak)), "lufs": L["integrated"],
			"st_min": L["short_min"], "st_max": L["short_max"], "corr": c, "centroid": dsp.spectral_centroid(m[:dsp.SR * 20]),
			"bands": band_pct(m), "seam": s, "problems": problems, "kb": os.path.getsize(path) / 1024.0}


def main(argv) -> int:
	mode = argv[0] if argv else "all"
	sel = argv[1:]
	bad = 0
	res = {"sfx": [], "amb": []}
	if mode in ("all", "sfx"):
		out("== SFX  (%s)" % SFX_DIR)
		have = {f[:-4] for f in os.listdir(SFX_DIR) if f.endswith(".wav")} if os.path.isdir(SFX_DIR) else set()
		others = sorted(f for f in os.listdir(SFX_DIR) if not f.endswith(".wav") and not f.endswith(".import")) if os.path.isdir(SFX_DIR) else []
		missing = [s for s in SFX_IDS if s not in have]
		extra = sorted(have - set(SFX_IDS))
		out("files: %d wav, contract ids: %d, missing: %s, extra: %s, other files: %s" % (len(have), len(SFX_IDS), missing or "-", extra or "-", others or "-"))
		bad += len(missing)
		out("%-16s %6s %6s %6s %6s %5s %6s %6s %6s %6s  %s  %s" % ("id", "dur", "peak", "M400", "M100", "crest", "att", "-20dB", "-40dB", "cent", "sub/low/lmid/mid/high/air %", "problems"))
		ids = sel or [s for s in SFX_IDS if s in have]
		for sid in ids:
			r = analyse_sfx(sid, bool(sel))
			res["sfx"].append(r)
			b = "/".join("%2.0f" % v for v in r["bands"])
			out("%-16s %6.2f %6.1f %6.1f %6.1f %5.1f %6.0f %6.0f %6.0f %6.0f  %s  %s" % (
				sid, r["dur"], r["peak_db"], r["m400"], r["m100"], r["crest"], r["attack_ms"], r["d20_ms"], r["d40_ms"],
				r["centroid"], b, ",".join(r["problems"]) or "ok"))
			if r["problems"]:
				bad += 1
			if sel:
				ev = r["env10"]
				out("    env(10ms dB): " + " ".join("%.0f" % v for v in ev[:80]))
		tot = sum(r["dur"] for r in res["sfx"])
		out("total SFX duration %.1f s" % tot)
	if mode in ("all", "amb"):
		out("")
		out("== AMBIENCE  (%s)" % AMB_DIR)
		have = {f[:-4] for f in os.listdir(AMB_DIR) if f.endswith(".ogg")} if os.path.isdir(AMB_DIR) else set()
		missing = [a for a in AMB_IDS if a not in have]
		out("files: %d ogg, missing: %s" % (len(have), missing or "-"))
		bad += len(missing)
		out("%-11s %5s %6s %6s %6s %6s %5s %6s %5s  %-24s %s" % ("id", "dur", "LUFS", "STmin", "STmax", "peak", "corr", "cent", "KB", "sub/low/lmid/mid/high/air", "seam: jump_ratio rms_step(p95) flux_z | problems"))
		ids = sel or [a for a in AMB_IDS if a in have]
		for aid in ids:
			r = analyse_amb(aid)
			res["amb"].append(r)
			s = r["seam"]
			b = "/".join("%2.0f" % v for v in r["bands"])
			out("%-11s %5.1f %6.1f %6.1f %6.1f %6.1f %5.2f %6.0f %5.0f  %-24s %.2f %+.2f(%.2f) %+.1f | %s" % (
				aid, r["dur"], r["lufs"], r["st_min"], r["st_max"], r["peak_db"], r["corr"], r["centroid"], r["kb"], b,
				s["jump_ratio"], s["rms_step_db"], s["rms_step_p95"], s["flux_z"], ",".join(r["problems"]) or "ok"))
			if r["problems"]:
				bad += 1
	out("")
	out("RESULT: %s" % ("PASS" if bad == 0 else "%d problem(s)" % bad))
	if not sel:
		with open(os.path.join(HERE, "report.txt"), "w", encoding="utf-8") as fh:
			fh.write("\n".join(lines) + "\n")
		with open(os.path.join(HERE, "report.json"), "w", encoding="utf-8") as fh:
			json.dump(res, fh, indent=1)
	return 0 if bad == 0 else 1


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
