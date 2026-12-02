"""v1.6: 接入 v08 动作补充包 + 补几个缺的动作。
  1) 16 个角色的行走表（包里「人物/行走」）覆盖 v15_move.png，并记下逐帧毫秒。
  2) 包里行走仍是原地站姿的（白衣宾客乙）和包里没给的（高渐离）：用站姿做袍摆前后摆动的四帧步态。
  3) 匪首「战败跪下」：踉跄失衡 → 败后跪坐 → 弃刀求饶（v06 剧情单帧）。
  4) 秦王三式、卫尉三式：合成精灵图注册成 v08_a / v08_b / v08_c。
用法: python -I tools/v16/build_v16.py <工程根> <v08「人物」目录> <v06「2_全身（像素资源）」目录>
原图备份在 tools/v16/_backup/。"""
import sys, os, json, glob, shutil
import numpy as np
from PIL import Image
ROOT, V08, V06 = sys.argv[1:4]
FW, FH, FEET = 288, 144, 127
BK = os.path.join(ROOT, "tools/v16/_backup"); os.makedirs(BK, exist_ok=True)
WALK = {"土匪头": "bandit_chief", "山匪": "bandit_sword", "持枪山匪": "bandit_spear", "白衣宾客甲": "white_guest_a",
    "白衣宾客乙": "white_guest_b", "白衣宾客丙": "white_guest_c", "卫尉玄甲": "qin_captain", "秦军剑士": "qin_sword",
    "执矛秦卒": "qin_spear", "秦弩手": "qin_crossbow", "秦军刀兵": "npc_qin_soldier", "持盾秦卒": "npc_qin_soldier_b",
    "卫士": "npc_qin_guard", "执戈郎中": "npc_qin_guard_b", "缟衣送行者": "npc_mourner", "披麻送行者": "npc_mourner_b"}
SKILL = {"qin_king": ("秦王", ["三叠王锋", "玄鸟穿云", "金阙挑月"]), "qin_captain": ("卫尉玄甲", ["玄甲撞关", "裂阶重踏", "铁旋断阵"])}

def cdir(cid): return os.path.join(ROOT, "assets/characters", cid)
def load(cid): return json.load(open(os.path.join(cdir(cid), "sprite.json"), encoding="utf-8"))
def save(cid, info): json.dump(info, open(os.path.join(cdir(cid), "sprite.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
def backup(p):
    b = os.path.join(BK, os.path.relpath(p, ROOT).replace(os.sep, "__"))
    if os.path.exists(p) and not os.path.exists(b): shutil.copy2(p, b)
def cells(im, n): return [im.crop((i * FW, 0, (i + 1) * FW, FH)) for i in range(n)]
def sheet(cs, path):
    im = Image.new("RGBA", (FW * len(cs), FH))
    for i, c in enumerate(cs): im.paste(c, (i * FW, 0))
    im.save(path)
def shift(c, dx, dy):
    o = Image.new("RGBA", (FW, FH)); o.alpha_composite(c, (dx, dy)) if dy >= 0 and dx >= 0 else o.paste(c, (dx, dy)); return o

def robe_step(stand, amp):
    """腰以下逐行水平错开（越靠下越多）：袍摆前摆 / 后摆。"""
    a = np.array(stand); box = stand.getchannel("A").getbbox()
    top, bot = box[1], box[3]; hip = int(top + (bot - top) * 0.58)
    out = np.zeros_like(a); out[:hip] = a[:hip]
    for y in range(hip, bot):
        k = (y - hip + 1) / float(bot - hip)
        out[y] = np.roll(a[y], int(round(amp * k)), axis=0)
    return Image.fromarray(out)

def robe_walk(stand):
    up = shift(stand, 0, -1)
    return [robe_step(stand, 4), up, robe_step(stand, -4), up]

def diff(a, b): return int((np.asarray(a).astype(int) != np.asarray(b).astype(int)).any(axis=2).sum())

# ---- 1/2 行走
for name, cid in WALK.items():
    src = glob.glob(os.path.join(V08, "行走", name, "*", "*精灵图*.png"))[0]
    cfg = json.load(open(glob.glob(os.path.join(V08, "行走", name, "*", "*.json"))[0], encoding="utf-8"))
    im = Image.open(src).convert("RGBA"); cs = cells(im, 4)
    dst = os.path.join(cdir(cid), "v15_move.png"); backup(dst)
    static = diff(cs[0], cs[1]) < 60 or cid == "white_guest_b"   # 包里这一位四帧几乎是同一站姿
    if static:
        cs = robe_walk(cs[1])
    sheet(cs, dst)
    info = load(cid); mv = info["animations"]["move"]
    mv.update({"file": "v15_move.png", "columns": 4, "frames": 4, "loop": True, "milliseconds": cfg["逐帧毫秒"]})
    mv["fps"] = round(1000.0 / (sum(cfg["逐帧毫秒"]) / 4.0), 2)
    info["art_walk"] = "v16:袍摆步态" if static else "v08:" + name
    save(cid, info); print("walk", cid, "robe" if static else "v08")

for cid in ("gao_jianli",):
    dst = os.path.join(cdir(cid), "v15_move.png"); backup(dst)
    stand = cells(Image.open(os.path.join(BK, "assets__characters__%s__v15_move.png" % cid)).convert("RGBA"), 4)[1]
    stand = shift(stand, 0, 1) if cid == "gao_jianli" else stand
    sheet(robe_walk(stand), dst)
    info = load(cid); info["animations"]["move"].update({"fps": 5.5, "milliseconds": [180] * 4}); info["art_walk"] = "v16:袍摆步态"; save(cid, info)
    print("walk", cid, "robe")

# ---- 3 匪首跪下
def pose(name, idx):
    p = [q for q in glob.glob(os.path.join(V06, "剧情单帧", name, "*.png")) if os.path.basename(q).split("_")[2][:2] == "%02d" % idx][0]
    im = Image.open(p).convert("RGBA"); im = im.resize((im.width * 7 // 6, round(im.height * 7 / 6)), Image.NEAREST)
    c = Image.new("RGBA", (FW, FH)); c.alpha_composite(im, (29, 11)); return c
k9, k5, k10 = pose("匪首", 9), pose("匪首", 5), pose("匪首", 10)
sheet([k9, k9, k5, k5, k10], os.path.join(cdir("bandit_chief"), "v16_kneel.png"))
info = load("bandit_chief")
info["animations"]["kneel"] = {"file": "v16_kneel.png", "columns": 5, "frames": 5, "fps": 5, "loop": False, "milliseconds": [160, 160, 260, 500, 400]}
save("bandit_chief", info); print("kneel bandit_chief")
for cid, name, seq in (("bandit_sword", "山匪", [5, 5, 10]), ("bandit_spear", "持枪山匪", [9, 9, 5])):
    cs = [pose(name, i) for i in seq]
    sheet(cs, os.path.join(cdir(cid), "v16_kneel.png"))
    info = load(cid); info["animations"]["kneel"] = {"file": "v16_kneel.png", "columns": 3, "frames": 3, "fps": 5, "loop": False}; save(cid, info)

# ---- 4 技能
for cid, (name, acts) in SKILL.items():
    info = load(cid)
    for tag, act in zip("abc", acts):
        d = os.path.join(V08, "技能", name, act)
        src = glob.glob(os.path.join(d, "*合成精灵图*.png"))[0]
        cfg = json.load(open(glob.glob(os.path.join(d, "*.json"))[0], encoding="utf-8"))
        f = "v08_%s.png" % tag
        Image.open(src).convert("RGBA").save(os.path.join(cdir(cid), f))
        ms = cfg["逐帧毫秒"]
        info["animations"]["v08_" + tag] = {"file": f, "columns": cfg["列数"], "frames": cfg["帧数"], "fps": round(1000.0 * len(ms) / sum(ms), 2),
            "loop": False, "milliseconds": ms, "note": act}
    save(cid, info); print("skills", cid)
