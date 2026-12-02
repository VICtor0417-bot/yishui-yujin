"""build_amb.py - render every ambience loop to res://assets/audio/amb/<id>.ogg

    python -I build_amb.py                 # all, parallel
    python -I build_amb.py amb_rain amb_fire

Pipeline per loop: periodic synthesis (amb_recipes) -> exact periodic DC / sub
high-pass in the FFT domain -> BS.1770 loudness normalisation to the target ->
periodic, stereo-linked look-ahead limiter at -3 dBFS -> OGG Vorbis (q~5).
Because every stage is circular the file loops seamlessly (the head is the
natural continuation of the tail). Each worker writes its file as soon as it
is done.
"""
from __future__ import annotations

import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import math
import time
import zlib
import numpy as np
import soundfile as sf

import dsp

PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(PROJECT, "assets", "audio", "amb")

AMB_IDS = ["amb_river", "amb_reeds", "amb_night", "amb_rain", "amb_palace", "amb_wind", "amb_city", "amb_fire"]
# integrated loudness targets (LUFS): a consistent background bed, quieter for the hall
TARGET = {
	"amb_river": -24.0, "amb_reeds": -24.0, "amb_night": -25.0, "amb_rain": -23.5,
	"amb_palace": -26.5, "amb_wind": -24.0, "amb_city": -24.5, "amb_fire": -24.5,
}
CEILING_DB = -3.0
VORBIS_LEVEL = 0.5  # libsndfile compression level; Vorbis quality = 1 - level (~q5, ~160 kbps)


def fft_highpass(y: np.ndarray, fc: float = 22.0) -> np.ndarray:
	"""Exactly periodic high-pass (removes DC and sub-sonic drift)."""
	n = y.shape[0]
	f = np.fft.rfftfreq(n, 1.0 / dsp.SR)
	g = 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** 8)
	g[0] = 0.0
	out = np.empty_like(y)
	for c in range(y.shape[1]):
		out[:, c] = np.fft.irfft(np.fft.rfft(y[:, c]) * g, n)
	return out


def limit_loop(y: np.ndarray, ceiling_db: float, release_ms: float = 150.0, la_ms: float = 2.5) -> np.ndarray:
	"""Stereo-linked look-ahead limiter applied to a periodic signal (wrapped context)."""
	from numpy.lib.stride_tricks import sliding_window_view
	n = y.shape[0]
	ceil = float(dsp.db2a(ceiling_db))
	a0 = np.max(np.abs(y), axis=1)
	if float(np.max(a0)) <= ceil:
		return y
	w = int(0.6 * dsp.SR)
	ext = np.concatenate([a0[n - w:], a0, a0[:w]])
	need = np.minimum(1.0, ceil / np.maximum(ext, 1e-12))
	la = max(2, int(dsp.SR * la_ms / 1000.0))
	padded = np.concatenate([need, np.ones(la)])
	gmin = sliding_window_view(padded, la + 1).min(axis=1)[:len(ext)]
	gpad = np.concatenate([np.full(la - 1, gmin[0]), gmin])
	gs = np.convolve(gpad, np.ones(la) / la, mode="valid")
	rel = math.exp(-1.0 / (dsp.SR * release_ms / 1000.0))
	gl = gs.tolist()
	outg = [1.0] * len(gl)
	g = 1.0
	for i, v in enumerate(gl):
		g = v if v < g else (v + (g - v) * rel)
		outg[i] = g
	gg = np.asarray(outg)[w:w + n]
	return y * gg[:, None]


def shave(y: np.ndarray, ceiling_db: float, knee_db: float = 6.0) -> np.ndarray:
	"""Memoryless soft clip (identity below ceiling - knee, asymptote at the ceiling).
	Used for sparse click-like peaks (crackles, rustle grains) that stick far out of a quiet
	bed: shaving a 1 ms click is inaudible, whereas a limiter would duck the whole bed for
	its release time on every crackle. Being memoryless it keeps the loop periodic."""
	c = float(dsp.db2a(ceiling_db))
	k = float(dsp.db2a(ceiling_db - knee_db))
	a = np.abs(y)
	over = a > k
	out = y.copy()
	out[over] = np.sign(y[over]) * (k + (c - k) * np.tanh((a[over] - k) / (c - k)))
	return out


def render_one(aid: str) -> dict:
	import amb_recipes
	t0 = time.time()
	spec = amb_recipes.AMB[aid]
	n = amb_recipes.loop_len(spec["dur"])
	rng = np.random.default_rng(zlib.crc32(aid.encode()))
	y = np.asarray(spec["fn"](n, rng), dtype=np.float64)
	if y.shape != (n, 2):
		raise ValueError("bad shape %s (expected %s)" % (y.shape, (n, 2)))
	if not np.all(np.isfinite(y)):
		raise ValueError("non-finite samples")
	y = fft_highpass(y, 22.0)
	target = TARGET.get(aid, -24.0)
	limited_db = 0.0
	shaved_db = 0.0
	for _ in range(6):
		L = dsp.loudness(y)["integrated"]
		y = y * 10.0 ** ((target - L) / 20.0)
		pk = float(np.max(np.abs(y)))
		if pk <= dsp.db2a(CEILING_DB):
			break
		over_db = float(dsp.a2db(pk)) - CEILING_DB
		if over_db > 3.0:
			shaved_db = max(shaved_db, over_db)
			y = shave(y, CEILING_DB + 0.2)      # leaves <= 0.2 dB for the limiter below, if anything
			continue
		y = limit_loop(y, CEILING_DB)
		limited_db = max(limited_db, over_db)
	y = y - y.mean(axis=0, keepdims=True)
	if float(np.max(np.abs(y))) > dsp.db2a(CEILING_DB):
		y = limit_loop(y, CEILING_DB)
	L = dsp.loudness(y)
	os.makedirs(OUT_DIR, exist_ok=True)
	path = os.path.join(OUT_DIR, aid + ".ogg")
	tmp = path + ".tmp"
	# libsndfile's Vorbis encoder overflows the native stack when handed one huge buffer
	# (Windows): the worker process dies inside the first write and leaves a header-only
	# 4 KB .tmp behind. Always stream in small blocks.
	data = np.ascontiguousarray(y.astype(np.float32))
	try:
		with sf.SoundFile(tmp, "w", samplerate=dsp.SR, channels=2, format="OGG", subtype="VORBIS",
							compression_level=VORBIS_LEVEL) as fh:
			for s in range(0, n, 4096):
				fh.write(data[s:s + 4096])
		back, sr = sf.read(tmp, always_2d=True)     # verify before replacing the real file
		if sr != dsp.SR or back.shape != (n, 2):
			raise IOError("encode check failed: %s @ %s (expected %s)" % (back.shape, sr, (n, 2)))
		os.replace(tmp, path)
	finally:
		if os.path.exists(tmp):
			os.remove(tmp)
	return {"id": aid, "dur": n / dsp.SR, "lufs": L["integrated"], "st": (L["short_min"], L["short_max"]),
			"peak": float(dsp.a2db(np.max(np.abs(y)))), "limited_db": limited_db, "shaved_db": shaved_db,
			"secs": time.time() - t0, "kb": os.path.getsize(path) / 1024.0}


def main(argv) -> int:
	jobs = 8
	ids = []
	i = 0
	while i < len(argv):
		if argv[i] == "--jobs":
			jobs = int(argv[i + 1])
			i += 2
			continue
		ids.append(argv[i])
		i += 1
	import amb_recipes
	missing = [a for a in AMB_IDS if a not in amb_recipes.AMB]
	if missing:
		print("MISSING RECIPES:", missing)
	if not ids:
		ids = [a for a in AMB_IDS if a in amb_recipes.AMB]
	t0 = time.time()
	fails = []

	def show(r):
		print("  %-11s %5.1fs  %6.1f LUFS  ST %6.1f..%6.1f  peak %5.1f dB  limited %4.1f dB  shaved %4.1f dB  %5.0f KB  (%.0fs)" % (
			r["id"], r["dur"], r["lufs"], r["st"][0], r["st"][1], r["peak"], r["limited_db"], r["shaved_db"], r["kb"], r["secs"]), flush=True)
	# leftovers of a crashed / interrupted earlier build
	if os.path.isdir(OUT_DIR):
		for fn in os.listdir(OUT_DIR):
			if fn.endswith(".ogg.tmp"):
				os.remove(os.path.join(OUT_DIR, fn))
	if jobs <= 1 or len(ids) == 1:
		for aid in ids:
			try:
				show(render_one(aid))
			except Exception as e:  # noqa: BLE001
				import traceback
				traceback.print_exc()
				fails.append((aid, repr(e)))
	else:
		from concurrent.futures import ProcessPoolExecutor, as_completed
		with ProcessPoolExecutor(max_workers=min(jobs, len(ids))) as ex:
			futs = {ex.submit(render_one, aid): aid for aid in ids}
			for f in as_completed(futs):
				aid = futs[f]
				try:
					show(f.result())
				except Exception as e:  # noqa: BLE001
					fails.append((aid, repr(e)))
					print("  FAILED", aid, repr(e), flush=True)
	print("done in %.0fs" % (time.time() - t0))
	if fails:
		print("FAILURES:", fails)
		return 1
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
