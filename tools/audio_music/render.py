"""
render.py - render the soundtrack.

usage:  python -I render.py [track ...] [-j N]
        (no track names = all tracks in tracks/)

Every track module tracks/<id>.py defines build() -> dict:
    audio   (2, n) float mix (pre-master)
    loop    bool   (True: circular / seamless loop of exactly n samples)
    lufs    target integrated loudness (default -17)
    cut     optional hard cut time (s) for one-shots (tension)
    glue    optional compress() kwargs for the master bus
    ceiling optional limiter ceiling in dBFS (default -1.3; Vorbis overshoots by a few tenths)
    quality optional Vorbis quality 0..1 (default 0.45)
    checks  optional [(label, mono_dry_stem, notes, tempo)] melody verification
    title   descriptive title
The OGG is written to res://assets/audio/music/<id>.ogg, then decoded back
and analysed; a per-track JSON report goes to tools/audio_music/out/.
"""
from __future__ import annotations

import importlib.util
import json
import math
import os
import sys
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MUSIC = os.path.join(ROOT, "assets", "audio", "music")
OUTD = os.path.join(HERE, "out")
TRACKS = os.path.join(HERE, "tracks")

ORDER = ["title", "farewell", "farewell_song", "river_night", "journey", "battle", "qin_palace",
         "tension", "boss_king", "escape", "lament", "return", "ending", "spar_tense", "palace_strike"]


def load_track(tid):
    spec = importlib.util.spec_from_file_location("track_" + tid, os.path.join(TRACKS, tid + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def analyse(path, loop, expect_n=None):
    import numpy as np
    import soundfile as sf
    import synth as S
    x, sr = sf.read(path, always_2d=True)
    x = x.T
    n = x.shape[1]
    pk = float(np.max(np.abs(x)))
    rms = float(np.sqrt(np.mean(x * x)))
    r = dict(duration=n / sr, frames=n, expect_frames=expect_n,
             peak_dbfs=20 * math.log10(pk + 1e-12), rms_dbfs=20 * math.log10(rms + 1e-12),
             lufs=S.lufs(x), dc=float(np.max(np.abs(x.mean(axis=1)))),
             clipped=int(np.sum(np.abs(x) >= 0.9999)), size_mb=os.path.getsize(path) / 1e6)
    w = S.ns(0.5)

    def spec_db(seg):
        m = seg.mean(axis=0) * np.hanning(seg.shape[1])
        X = np.abs(np.fft.rfft(m)) + 1e-9
        f = np.fft.rfftfreq(len(m), 1.0 / sr)
        # 1/3-octave band energies between 100 Hz and 10 kHz
        edges = 100.0 * 2.0 ** (np.arange(0, 20) / 3.0)
        e = [np.sum(X[(f >= edges[i]) & (f < edges[i + 1])] ** 2) for i in range(len(edges) - 1)]
        return 10 * np.log10(np.array(e) + 1e-12)

    def lvl(seg):
        return 20 * math.log10(float(np.sqrt(np.mean(seg * seg))) + 1e-12)

    if loop:
        tail, head = x[:, -w:], x[:, :w]
        r['seam_rms_db'] = lvl(tail) - lvl(head)
        r['seam_spec_db'] = float(np.mean(np.abs(spec_db(tail) - spec_db(head))))
        # baseline: two adjacent windows mid-track
        mid = n // 2
        a, b = x[:, mid - w:mid], x[:, mid:mid + w]
        r['mid_rms_db'] = lvl(a) - lvl(b)
        r['mid_spec_db'] = float(np.mean(np.abs(spec_db(a) - spec_db(b))))
        # sample discontinuity at the wrap vs typical sample-to-sample step
        d = np.abs(np.diff(x, axis=1))
        r['seam_jump'] = float(np.max(np.abs(x[:, 0] - x[:, -1])))
        r['p999_step'] = float(np.percentile(d, 99.9))
    else:
        r['end_rms_dbfs'] = lvl(x[:, -w:])
        r['start_rms_dbfs'] = lvl(x[:, :w])
    return r


def render_one(tid):
    import numpy as np
    import synth as S
    import theme as T  # noqa (warms the module)
    t_start = time.time()
    mod = load_track(tid)
    S.seed(abs(hash(tid)) % 100000 if False else sum(map(ord, tid)) * 7 + 3)
    res = mod.build()
    x = np.asarray(res['audio'], float)
    loop = bool(res.get('loop', True))
    target = float(res.get('lufs', -17.0))
    t_build = time.time() - t_start
    if not np.all(np.isfinite(x)):
        raise RuntimeError("non-finite samples in %s" % tid)
    y = S.master(x, loop, target_lufs=target, ceiling_db=float(res.get('ceiling', -1.3)), glue=res.get('glue'))
    if not loop:
        cut = res.get('cut')
        if cut:
            n = S.ns(cut)
            y = y[:, :n].copy()
            k = S.ns(0.012)
            y[:, -k:] *= np.linspace(1.0, 0.0, k)
        else:
            # trim trailing silence (below -66 dBFS), keep 0.3 s, fade 0.25 s
            env = np.max(np.abs(y), axis=0)
            idx = np.nonzero(env > S.dbl(-66.0))[0]
            end = min(y.shape[1], (idx[-1] if len(idx) else y.shape[1]) + S.ns(0.3))
            y = y[:, :end].copy()
            k = min(end, S.ns(0.25))
            y[:, -k:] *= np.linspace(1.0, 0.0, k) ** 2
        k = S.ns(0.004)
        y[:, :k] *= np.linspace(0.0, 1.0, k)
    os.makedirs(MUSIC, exist_ok=True)
    os.makedirs(OUTD, exist_ok=True)
    path = os.path.join(MUSIC, tid + ".ogg")
    tmp = path + ".tmp.ogg"
    S.write_ogg(tmp, y, quality=float(res.get('quality', 0.45)))
    os.replace(tmp, path)
    rep = analyse(path, loop, y.shape[1])
    rep['id'] = tid
    rep['title'] = res.get('title', '')
    rep['loop'] = loop
    rep['target_lufs'] = target
    rep['build_s'] = t_build
    rep['total_s'] = time.time() - t_start
    rep['stem_levels'] = res.get('levels', {})
    checks = []
    for label, mono, notes, tempo, *rest in res.get('checks', []):
        off = rest[0] if rest else 0.0
        found = T.note_check(mono, notes, tempo, off)
        checks.append(dict(label=label,
                           expected=[e for e, m, ok in found],
                           measured=[(S.name(m) if m is not None else None) for e, m, ok in found],
                           cents=[(round((m - round(m)) * 100) if m is not None else None) for e, m, ok in found],
                           ok=sum(1 for e, m, ok in found if ok), total=len(found)))
    rep['checks'] = checks
    with open(os.path.join(OUTD, tid + ".json"), "w", encoding="utf-8") as f:
        json.dump(rep, f, ensure_ascii=False, indent=1)
    return rep


def _worker(tid):
    try:
        return tid, render_one(tid), None
    except Exception:
        return tid, None, traceback.format_exc()


def fmt(rep):
    s = "%-14s %6.1fs %s pk %6.2f rms %6.2f lufs %6.2f dc %.5f clip %d %4.2fMB" % (
        rep['id'], rep['duration'], 'L' if rep['loop'] else '1', rep['peak_dbfs'], rep['rms_dbfs'], rep['lufs'],
        rep['dc'], rep['clipped'], rep['size_mb'])
    if rep['loop']:
        s += " | seam rms %+5.2f spec %4.2f (mid %+5.2f %4.2f) jump %.4f/%.4f" % (
            rep['seam_rms_db'], rep['seam_spec_db'], rep['mid_rms_db'], rep['mid_spec_db'],
            rep['seam_jump'], rep['p999_step'])
    else:
        s += " | start %6.1f end %6.1f dBFS" % (rep['start_rms_dbfs'], rep['end_rms_dbfs'])
    s += "  [%.0fs]" % rep['total_s']
    return s


def main(argv):
    jobs = 4
    names = []
    i = 0
    while i < len(argv):
        if argv[i] == '-j':
            jobs = int(argv[i + 1])
            i += 2
            continue
        names.append(argv[i])
        i += 1
    if not names:
        names = [t for t in ORDER if os.path.exists(os.path.join(TRACKS, t + ".py"))]
    reps = []
    if jobs <= 1 or len(names) == 1:
        for tid in names:
            tid, rep, err = _worker(tid)
            if err:
                print("FAILED", tid, "\n", err, flush=True)
            else:
                print(fmt(rep), flush=True)
                reps.append(rep)
    else:
        import multiprocessing as mp
        ctx = mp.get_context("spawn")
        with ctx.Pool(min(jobs, len(names)), maxtasksperchild=1) as pool:
            for tid, rep, err in pool.imap_unordered(_worker, names):
                if err:
                    print("FAILED", tid, "\n", err, flush=True)
                else:
                    print(fmt(rep), flush=True)
                    reps.append(rep)
    for rep in reps:
        for c in rep.get('checks', []):
            print("  %-12s %-26s %d/%d  %s" % (rep['id'], c['label'], c['ok'], c['total'],
                                                " ".join("%s%s" % (e, '' if m == e else '(' + str(m) + ')')
                                                         for e, m in zip(c['expected'], c['measured']))))
    return reps


if __name__ == "__main__":
    main(sys.argv[1:])
