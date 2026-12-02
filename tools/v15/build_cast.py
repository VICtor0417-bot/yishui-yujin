"""v1.5: 按 v06 美术交接包把全部配角/敌兵的全身像换成新设定。
交接包每人只有「剧情单帧」姿势（192x112）和「力竭骤然倒地」序列（288x144 游戏比例），
这里把姿势放大 7/6 到游戏比例，再按判定帧排成待机 / 行走 / 攻击 / 格挡 / 受击表。
用法: python -I tools/v15/build_cast.py <工程根> <交接包「2_全身（像素资源）」目录>
"""
import sys, os, json, glob
from PIL import Image

ROOT, PACK = sys.argv[1], sys.argv[2]
FW, FH = 288, 144
AX, AY = 140, 127
OFF = (29, 11)

# id: (包内角色名, 待机, 行走, 额外动作 {anim: [pose,...]})
NPC = {
    "npc_attendant": ("宫中侍从", 1, None, {}),
    "npc_boatman": ("船夫", 1, None, {}),
    "npc_child": ("孩童", 1, 3, {}),
    "npc_elder": ("老者", 1, 3, {}),
    "npc_farmer": ("农夫", 1, None, {}),
    "npc_merchant": ("商贩", 1, 4, {}),
    "npc_mourner": ("缟衣送行者", 1, 3, {}),
    "npc_mourner_b": ("披麻送行者", 1, 2, {}),
    "npc_old_woman": ("老妇人", 1, 2, {}),
    "npc_qin_guard": ("卫士", 1, 2, {}),
    "npc_qin_guard_b": ("执戈郎中", 1, 2, {}),
    "npc_qin_official": ("关吏", 1, None, {}),
    "npc_qin_official_b": ("谒者", 1, 4, {}),
    "npc_qin_soldier": ("秦军刀兵", 1, 2, {}),
    "npc_qin_soldier_b": ("持盾秦卒", 1, 2, {}),
    "npc_woman": ("妇人", 1, 2, {}),
    "prince_dan": ("太子丹", 1, 2, {"guard": [4]}),
    "gao_jianli": ("高渐离", 1, None, {"skill": [2, 3, 3, 1, 3, 3], "guard": [10]}),
    "meng_jia": ("蒙嘉", 1, 5, {}),
    "white_guest_a": ("白衣宾客甲", 1, 4, {}),
    "white_guest_b": ("白衣宾客乙", 1, None, {}),
    "white_guest_c": ("白衣宾客丙", 1, 2, {}),
    "xia_wuju": ("御医夏无且", 1, 2, {"light": [7, 7, 7, 8, 8, 8, 8, 1]}),
}
# 战斗角色: I 待机 K 行走 N 跑 W/S 轻击蓄势/出手 W2/S2 重击 W3/S3 大招 R 收势 G 格挡 H 受击 L 腾跃
COMBAT = {
    "qin_sword": ("秦军剑士", dict(I=1, K=2, N=4, W=6, S=8, W2=5, S2=8, W3=6, S3=8, R=9, G=7, H=10, L=4)),
    "qin_spear": ("执矛秦卒", dict(I=1, K=2, N=7, W=5, S=6, W2=5, S2=8, W3=4, S3=8, R=7, G=4, H=9, L=7)),
    "qin_crossbow": ("秦弩手", dict(I=1, K=2, N=3, W=4, S=8, W2=6, S2=7, W3=6, S3=7, R=8, G=5, H=10, L=3, LIGHT2="heavy")),
    "qin_captain": ("卫尉", dict(I=1, K=2, N=11, W=6, S=7, W2=4, S2=13, W3=4, S3=8, R=5, G=9, H=12, L=11)),
    "bandit_sword": ("山匪", dict(I=1, K=2, N=6, W=4, S=7, W2=4, S2=7, W3=4, S3=7, R=9, G=9, H=5, L=8)),
    "bandit_spear": ("持枪山匪", dict(I=1, K=2, N=2, W=6, S=7, W2=4, S2=7, W3=6, S3=8, R=8, G=4, H=9, L=2)),
    "bandit_chief": ("匪首", dict(I=1, K=2, N=2, W=6, S=7, W2=6, S2=8, W3=6, S3=8, R=1, G=6, H=9, L=2)),
}


def poses(name):
    out = {}
    for p in sorted(glob.glob(os.path.join(PACK, "剧情单帧", name, "*.png"))):
        idx = int(os.path.basename(p).split("_")[2][:2])
        im = Image.open(p).convert("RGBA")
        im = im.resize((im.width * 7 // 6, round(im.height * 7 / 6)), Image.NEAREST)
        cell = Image.new("RGBA", (FW, FH))
        cell.alpha_composite(im, OFF)
        out[idx] = cell
    return out


def shift(cell, dy):
    out = Image.new("RGBA", (FW, FH))
    out.alpha_composite(cell, (0, dy))
    return out


def sheet(cells, path):
    im = Image.new("RGBA", (FW * len(cells), FH))
    for i, c in enumerate(cells):
        im.paste(c, (i * FW, 0))
    im.save(path)


def fall_sheet(name, dst):
    src = glob.glob(os.path.join(PACK, "全员倒地", name, "*", "*人物精灵表*.png"))
    if not src:
        return False
    Image.open(src[0]).convert("RGBA").save(dst)
    return True


def entry(file, n, fps, loop):
    return {"file": file, "columns": n, "frames": n, "fps": fps, "loop": loop}


def build(cid, name, anims, contact=None):
    d = os.path.join(ROOT, "assets", "characters", cid)
    jp = os.path.join(d, "sprite.json")
    info = json.load(open(jp, encoding="utf-8"))
    old = info.get("animations", {})
    new = {}
    for a, (cells, fps, loop) in anims.items():
        f = "v15_%s.png" % a
        sheet(cells, os.path.join(d, f))
        new[a] = entry(f, len(cells), fps, loop)
    if fall_sheet(name, os.path.join(d, "v15_story_fall.png")):
        e = dict(old.get("story_fall", {"fps": 10, "loop": False}))
        e.update({"file": "v15_story_fall.png", "columns": 6, "frames": 6})
        new["story_fall"] = e
    info["animations"] = new
    info["frame_size"] = [FW, FH]
    info["anchor"] = [AX, AY]
    info["scale"] = 1.55
    box = anims["idle"][0][0].getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    info["head_height"] = AY - box[1] + 2
    info["art"] = "v06:" + name
    info.pop("base", None)
    if contact:
        info["contact"] = contact
    else:
        info.pop("contact", None)
    json.dump(info, open(jp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("built", cid, sorted(new.keys()))


def walk_cells(P, idle, walk):
    stand = P[0] if 0 in P else P[idle]
    if walk is None:
        return [shift(stand, -1), stand, shift(stand, -1), stand]
    # 带杖/带物的姿势和定装立姿差别大，交替会跳；用行走姿势自身的起伏做步态。
    return [P[walk], shift(P[walk], -1), P[walk], shift(P[walk], 1)]


def main():
    for cid, (name, idle, walk, extra) in NPC.items():
        P = poses(name)
        anims = {"idle": ([P[idle]], 4, True), "move": (walk_cells(P, idle, walk), 5.5, True)}
        for a, seq in extra.items():
            anims[a] = ([P[i] for i in seq], 9 if len(seq) > 2 else 4, False)
        build(cid, name, anims)
    for cid, (name, r) in COMBAT.items():
        P = poses(name)
        g = lambda k: P[r[k]]
        I, W, S, R = g("I"), g("W"), g("S"), g("R")
        dash = [g("N"), S, S, S, R]
        dc = 1
        if cid == "qin_captain":
            dash = [g("N")] * 4 + [g("S")] * 5 + [R, R]
            dc = 4
        light2 = [W, W, W, S, S, R, R, I]
        if r.get("LIGHT2") == "heavy":
            light2 = [g("W2")] * 3 + [g("S2")] * 2 + [R, R, I]
        anims = {
            "idle": ([I, I, shift(I, 1), shift(I, 1)], 3, True),
            "move": ([g("K"), shift(P[0], -1), g("K"), P[0]], 6, True),
            "run": ([g("N"), g("K"), g("N"), shift(g("K"), -1)], 9, True),
            "light": ([W, W, W, S, S, R, R, I], 24, False),
            "light2": (light2, 24, False),
            "heavy": ([I] + [g("W2")] * 6 + [g("S2")] * 3 + [R, R], 20, False),
            "skill": ([g("W3")] * 2 + [g("S3")] * 4 + [R] * 7 + [I], 24, False),
            "dash": (dash, 16, False),
            "guard": ([g("G")] * 3, 15, False),
            "jump": ([g("L")] * 6, 20, False),
            "hurt": ([g("H")] * 5 + [I], 18, False),
        }
        build(cid, name, anims, {"light": 3, "light2": 3, "heavy": 7, "skill": 2, "dash": dc, "jump": 2})


main()
