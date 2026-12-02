"""
qc.py - verify every shipped audio file (decode, duration, peak, loudness, DC, loop seam).

usage:  python -I qc.py            # music + ambience + sfx summary, writes out/qc.json and out/qc.txt

Loop seam test: the file is wrapped (tail followed by head) and the first and
second sample differences across the wrap are compared with the 99.9th
percentile of the same differences inside the file.  A click shows up as a
ratio well above 1; a continuous wrap is indistinguishable from the interior
(ratio <~ 1).  seam_lvl is the level step between the last and first 0.25 s.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
import soundfile as sf
import synth as S

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
ONE_SHOT = {"farewell_song", "tension", "lament", "ending"}       # mirrors game/core/Audio.gd
MUSIC = ["title", "farewell", "farewell_song", "river_night", "journey", "battle", "qin_palace", "tension",
         "boss_king", "escape", "lament", "return", "ending", "spar_tense", "palace_strike"]
AMB = ["amb_river", "amb_reeds", "amb_night", "amb_rain", "amb_palace", "amb_wind", "amb_city", "amb_fire"]
SFX = ("ui_hover ui_click ui_confirm ui_back page_turn text_blip seal_stamp brush_stroke chapter_gong choice_select "
       "swing_light swing_heavy swing_whoosh spear_thrust hit_flesh_light hit_flesh_heavy hit_wood clash block "
       "parry_perfect posture_break execution dodge perfect_dodge jump land footstep_dirt footstep_stone "
       "footstep_wood skill_frost skill_wind skill_ultimate ultimate_slash qi_ready arrow_shot arrow_hit arrow_whiz "
       "enemy_death body_fall player_hurt heartbeat sword_draw dagger_reveal cloth_tear pillar_hit bell_toll "
       "drum_hit alarm_drum gate_slam crowd_gasp rage medicine_bag shatter wind_gust water_splash zhu_note "
       "zhu_phrase").split()


def db(v):
    return 20.0 * math.log10(max(float(v), 1e-12))


def analyse(path, loop):
    x, sr = sf.read(path, always_2d=True)
    x = x.T.astype(np.float64)
    n = x.shape[1]
    r = dict(file=os.path.relpath(path, AUDIO).replace("\\", "/"), sr=sr, ch=x.shape[0], dur=n / sr,
             peak_db=db(np.max(np.abs(x))), lufs=float(S.lufs(x)) if n > sr else None,
             dc=float(np.max(np.abs(x.mean(axis=1)))), clipped=int(np.sum(np.abs(x) >= 0.999)),
             kb=os.path.getsize(path) / 1024.0, loop=loop, finite=bool(np.all(np.isfinite(x))))
    if loop:
        d1 = np.abs(np.diff(x, axis=1))
        d2 = np.abs(np.diff(x, n=2, axis=1))
        k = 64
        wrap = np.concatenate([x[:, -k:], x[:, :k]], axis=1)
        w1 = np.abs(np.diff(wrap, axis=1))[:, k - 2:k + 1]
        w2 = np.abs(np.diff(wrap, n=2, axis=1))[:, k - 3:k + 1]
        r['seam_d1'] = float(np.max(w1) / max(np.percentile(d1, 99.9), 1e-9))
        r['seam_d2'] = float(np.max(w2) / max(np.percentile(d2, 99.9), 1e-9))
        q = int(0.25 * sr)
        r['seam_lvl'] = db(np.sqrt(np.mean(x[:, :q] ** 2))) - db(np.sqrt(np.mean(x[:, -q:] ** 2)))
        # same level step between two adjacent windows in the middle (what "normal" looks like)
        m = n // 2
        r['mid_lvl'] = db(np.sqrt(np.mean(x[:, m:m + q] ** 2))) - db(np.sqrt(np.mean(x[:, m - q:m] ** 2)))
    else:
        q = int(0.05 * sr)
        r['head_db'] = db(np.sqrt(np.mean(x[:, :q] ** 2)))
        r['tail_db'] = db(np.sqrt(np.mean(x[:, -q:] ** 2)))
    return r


def verdict(r, kind):
    bad = []
    if not r['finite'] or r['sr'] != 44100:
        bad.append("format")
    if r['peak_db'] > -0.9:
        bad.append("peak")
    if r['clipped']:
        bad.append("clip")
    if r['dc'] > 0.002:
        bad.append("dc")
    if r['loop'] and (r['seam_d1'] > 1.5 or r['seam_d2'] > 1.5):
        bad.append("seam")
    if kind != 'sfx' and not r['loop'] and r['tail_db'] > -55.0:
        bad.append("tail")
    return ",".join(bad) if bad else "ok"


def main():
    rows, lines, missing = [], [], []
    hdr = "%-26s %7s %7s %7s %8s %6s %-8s %s" % ("file", "dur s", "peak dB", "LUFS", "dc", "KB", "type", "seam d1/d2 x p99.9, lvl step dB (mid) | verdict")
    for kind, ids, ext in (("music", MUSIC, ".ogg"), ("amb", AMB, ".ogg")):
        lines.append(hdr)
        for i in ids:
            p = os.path.join(AUDIO, kind, i + ext)
            if not os.path.exists(p):
                missing.append(kind + "/" + i)
                lines.append("%-26s MISSING" % (kind + "/" + i))
                continue
            loop = not (kind == "music" and i in ONE_SHOT)
            r = analyse(p, loop)
            r['verdict'] = verdict(r, kind)
            rows.append(r)
            extra = ("%.2f/%.2f  %+.1f (%+.1f)" % (r['seam_d1'], r['seam_d2'], r['seam_lvl'], r['mid_lvl'])) if loop \
                else ("head %.0f tail %.0f dBFS" % (r['head_db'], r['tail_db']))
            lines.append("%-26s %7.1f %7.2f %7.2f %8.5f %6.0f %-8s %s | %s" % (
                r['file'], r['dur'], r['peak_db'], r['lufs'], r['dc'], r['kb'], "loop" if loop else "one-shot", extra,
                r['verdict']))
        lines.append("")
    sx = []
    for i in SFX:
        p = os.path.join(AUDIO, "sfx", i + ".wav")
        if not os.path.exists(p):
            missing.append("sfx/" + i)
            continue
        r = analyse(p, False)
        r['verdict'] = verdict(r, 'sfx')
        sx.append(r)
    bad = [r['file'] + ":" + r['verdict'] for r in sx if r['verdict'] != 'ok']
    lines.append("sfx: %d/%d present, peak %.1f..%.1f dBFS, dur %.2f..%.2f s, max |dc| %.5f, problems: %s" % (
        len(sx), len(SFX), min(r['peak_db'] for r in sx), max(r['peak_db'] for r in sx), min(r['dur'] for r in sx),
        max(r['dur'] for r in sx), max(r['dc'] for r in sx), ", ".join(bad) or "none"))
    mus = [r['lufs'] for r in rows if r['file'].startswith("music")]
    amb = [r['lufs'] for r in rows if r['file'].startswith("amb")]
    if mus and amb:
        lines.append("music LUFS %.1f..%.1f (mean %.1f)   ambience LUFS %.1f..%.1f (mean %.1f)   gap %.1f dB" % (
            min(mus), max(mus), np.mean(mus), min(amb), max(amb), np.mean(amb), np.mean(mus) - np.mean(amb)))
    lines.append("missing: " + (", ".join(missing) or "none"))
    text = "\n".join(lines)
    os.makedirs(os.path.join(HERE, "out"), exist_ok=True)
    with open(os.path.join(HERE, "out", "qc.txt"), "w", encoding="utf-8") as f:
        f.write(text + "\n")
    with open(os.path.join(HERE, "out", "qc.json"), "w", encoding="utf-8") as f:
        json.dump(dict(files=rows, sfx=sx, missing=missing), f, indent=1)
    print(text)
    return 1 if missing or any(r['verdict'] != 'ok' for r in rows + sx) else 0


if __name__ == "__main__":
    sys.exit(main())
