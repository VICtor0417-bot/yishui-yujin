"""build_sfx.py - render every SFX recipe to res://assets/audio/sfx/<id>.wav

    python -I build_sfx.py                # all ids, parallel
    python -I build_sfx.py clash block    # only these
    python -I build_sfx.py --jobs 4

Each worker renders one recipe and writes its WAV immediately (so partial runs
leave usable files). Post-processing: NaN guard, DC block, tail trim at -72 dB,
1.5 ms digital-silence pre-roll, 2 ms fade-in / 5 ms fade-out, peak normalise
to the recipe's target, TPDF dither, 16-bit PCM mono 44.1 kHz.
"""
from __future__ import annotations

import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import time
import zlib
import numpy as np
import soundfile as sf

import dsp

PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(PROJECT, "assets", "audio", "sfx")

# The shared contract: every one of these must exist.
SFX_IDS = [
	"ui_hover", "ui_click", "ui_confirm", "ui_back", "page_turn", "text_blip", "seal_stamp", "brush_stroke",
	"chapter_gong", "choice_select", "swing_light", "swing_heavy", "swing_whoosh", "spear_thrust",
	"hit_flesh_light", "hit_flesh_heavy", "hit_wood", "clash", "block", "parry_perfect", "posture_break",
	"execution", "dodge", "perfect_dodge", "jump", "land", "footstep_dirt", "footstep_stone", "footstep_wood",
	"skill_frost", "skill_wind", "skill_ultimate", "ultimate_slash", "qi_ready", "arrow_shot", "arrow_hit",
	"arrow_whiz", "enemy_death", "body_fall", "player_hurt", "heartbeat", "sword_draw", "dagger_reveal",
	"cloth_tear", "pillar_hit", "bell_toll", "drum_hit", "alarm_drum", "gate_slam", "crowd_gasp", "rage",
	"medicine_bag", "shatter", "wind_gust", "water_splash", "zhu_note", "zhu_phrase",
]


def finalize(y: np.ndarray, peak_db: float, seed: int) -> np.ndarray:
	y = np.asarray(y, dtype=np.float64)
	if y.ndim != 1:
		y = y.mean(axis=1)
	if not np.all(np.isfinite(y)):
		raise ValueError("non-finite samples")
	if float(np.max(np.abs(y))) <= 0.0:
		raise ValueError("silent render")
	y = dsp.dc_block(y, 18.0)
	y = dsp.trim_tail(y, -72.0, 40.0)
	y = np.concatenate([np.zeros(int(0.0015 * dsp.SR)), y])
	y = dsp.fade(y, 2.0, 5.0)
	y = dsp.normalize(y, peak_db)
	# TPDF dither at 1 LSB, then quantise
	r = np.random.default_rng(seed ^ 0x5EED)
	d = (r.random(len(y)) - r.random(len(y))) / 32768.0
	q = np.clip(np.round((y + d) * 32767.0), -32767, 32767).astype(np.int16)
	q[0] = 0
	q[-1] = 0
	return q


def render_one(sid: str) -> dict:
	import sfx_recipes
	t0 = time.time()
	spec = sfx_recipes.RECIPES[sid]
	seed = zlib.crc32(sid.encode())
	rng = np.random.default_rng(seed)
	y = spec["fn"](rng)
	q = finalize(y, spec["peak"], seed)
	path = os.path.join(OUT_DIR, sid + ".wav")
	tmp = path + ".tmp"
	sf.write(tmp, q, dsp.SR, subtype="PCM_16", format="WAV")
	os.replace(tmp, path)
	x = q.astype(np.float64) / 32767.0
	return {
		"id": sid,
		"dur": len(q) / dsp.SR,
		"peak_db": float(dsp.a2db(np.max(np.abs(x)))),
		"centroid": dsp.spectral_centroid(x),
		"secs": time.time() - t0,
	}


def main(argv) -> int:
	jobs = min(16, os.cpu_count() or 4)
	ids = []
	i = 0
	while i < len(argv):
		a = argv[i]
		if a == "--jobs":
			jobs = int(argv[i + 1])
			i += 2
			continue
		ids.append(a)
		i += 1
	import sfx_recipes
	missing = [s for s in SFX_IDS if s not in sfx_recipes.RECIPES]
	if missing:
		print("MISSING RECIPES:", missing)
	if not ids:
		ids = [s for s in SFX_IDS if s in sfx_recipes.RECIPES]
	os.makedirs(OUT_DIR, exist_ok=True)
	t0 = time.time()
	results = []
	failures = []
	if jobs <= 1 or len(ids) == 1:
		for sid in ids:
			try:
				r = render_one(sid)
				results.append(r)
				print("  %-16s %6.2fs  peak %6.2f dB  centroid %6.0f Hz  (%.1fs)" % (r["id"], r["dur"], r["peak_db"], r["centroid"], r["secs"]), flush=True)
			except Exception as e:  # noqa: BLE001
				failures.append((sid, repr(e)))
				print("  FAILED", sid, repr(e), flush=True)
	else:
		from concurrent.futures import ProcessPoolExecutor, as_completed
		# longest first for better packing
		order = sorted(ids, key=lambda s: -len(s))
		with ProcessPoolExecutor(max_workers=jobs) as ex:
			futs = {ex.submit(render_one, sid): sid for sid in order}
			for f in as_completed(futs):
				sid = futs[f]
				try:
					r = f.result()
					results.append(r)
					print("  %-16s %6.2fs  peak %6.2f dB  centroid %6.0f Hz  (%.1fs)" % (r["id"], r["dur"], r["peak_db"], r["centroid"], r["secs"]), flush=True)
				except Exception as e:  # noqa: BLE001
					failures.append((sid, repr(e)))
					print("  FAILED", sid, repr(e), flush=True)
	print("rendered %d / %d in %.1fs" % (len(results), len(ids), time.time() - t0))
	if failures:
		print("FAILURES:")
		for sid, e in failures:
			print("  ", sid, e)
		return 1
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
