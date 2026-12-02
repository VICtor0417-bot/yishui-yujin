"""给 v06 新版配角/NPC 的像素精灵加 1px 墨色外描边。

背景：v1.5 换用 v06 美术包后，部分配角的贴图几乎没有深色轮廓（缟衣/白衣
送行者、老妇人、侍从等），在薄雾、水面、土墙这类中低对比背景上会糊成一片。
荆轲/秦舞阳的原版精灵是 1px 深墨描边（#201619 一档），这里按同样规格补齐。

做法：逐帧（288x144）取 alpha 剪影，4 邻域外扩 1px，只在剪影外上色，不动原像素。
只处理 sprite.json 里 animations 实际引用的 PNG；不碰头像、不碰旧 v14 图。
重复运行会跳过已备份过的文件，不会叠加第二层描边。

用法:
  python -I tools/v17/outline_npcs.py --root <工程根> [--art <03_美术资源根>] [--dry]
"""
import argparse
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

# 与荆轲/秦舞阳原版描边同一档的墨色（见 tools/sprites/sprite_core.py 的 DARK 色表）
INK = (32, 22, 25, 255)
THRESH = 8

# v06 美术包里的非战斗配角（build_cast.py 的 NPC 表）
TARGETS = [
    "npc_attendant", "npc_boatman", "npc_child", "npc_elder", "npc_farmer",
    "npc_merchant", "npc_mourner", "npc_mourner_b", "npc_old_woman",
    "npc_qin_guard", "npc_qin_guard_b", "npc_qin_official",
    "npc_qin_official_b", "npc_qin_soldier", "npc_qin_soldier_b", "npc_woman",
    "prince_dan", "gao_jianli", "meng_jia",
    "white_guest_a", "white_guest_b", "white_guest_c", "xia_wuju",
]


def dilate4(mask, steps=1):
    r = mask.copy()
    for _ in range(steps):
        g = r.copy()
        g[1:, :] |= r[:-1, :]
        g[:-1, :] |= r[1:, :]
        g[:, 1:] |= r[:, :-1]
        g[:, :-1] |= r[:, 1:]
        r = g
    return r


def outline_cell(cell):
    """cell: HxWx4 uint8. Add 1px outward ink ring. Returns (new_cell, added_px)."""
    a = cell.copy()
    solid = a[..., 3] > THRESH
    if not solid.any():
        return a, 0
    ring = dilate4(solid, 1) & ~solid
    a[ring] = INK
    return a, int(ring.sum())


def process_sheet(path, fw, fh, cols):
    im = Image.open(path)
    mode = im.mode
    arr = np.array(im.convert("RGBA"))
    h, w = arr.shape[:2]
    total = 0
    nrows = max(1, h // fh)
    for r in range(nrows):
        for c in range(cols):
            x0, y0 = c * fw, r * fh
            if x0 + fw > w or y0 + fh > h:
                continue
            cell = arr[y0:y0 + fh, x0:x0 + fw]
            if not (cell[..., 3] > THRESH).any():
                continue
            new, added = outline_cell(cell)
            arr[y0:y0 + fh, x0:x0 + fw] = new
            total += added
    out = Image.fromarray(arr, "RGBA")
    if mode != "RGBA":
        out = out.convert(mode)
    return out, total


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", required=True, help="02_游戏工程_GodotProject")
    ap.add_argument("--art", default="", help="03_美术资源（可选，同路径同步一份）")
    ap.add_argument("--dry", action="store_true", help="只写到 _view，不写工程")
    ap.add_argument("--view", default="", help="dry run 输出目录")
    args = ap.parse_args()

    root = args.root
    char_dir = os.path.join(root, "assets", "characters")
    view_dir = args.view or os.path.join(root, "tools", "v17", "_view")
    backup_dir = os.path.join(root, "tools", "v17", "_backup")
    os.makedirs(view_dir, exist_ok=True)
    if not args.dry:
        os.makedirs(backup_dir, exist_ok=True)

    report = []
    total_files = total_px = 0
    for cid in TARGETS:
        d = os.path.join(char_dir, cid)
        jp = os.path.join(d, "sprite.json")
        if not os.path.isfile(jp):
            print("MISSING manifest", cid)
            continue
        with open(jp, encoding="utf-8") as f:
            info = json.load(f)
        fs = info.get("frame_size", [288, 144])
        fw, fh = int(fs[0]), int(fs[1])
        seen = set()
        for anim, ent in info.get("animations", {}).items():
            fn = str(ent.get("file", anim + ".png"))
            if fn.startswith("res://") or fn in seen:
                continue
            seen.add(fn)
            p = os.path.join(d, fn)
            if not os.path.isfile(p) or not fn.endswith(".png"):
                continue
            cols = int(ent.get("columns", max(1, Image.open(p).width // fw)))
            if args.dry:
                out, added = process_sheet(p, fw, fh, cols)
                rel = os.path.join(cid, fn)
                dst = os.path.join(view_dir, rel)
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                out.save(dst)
            else:
                bdst = os.path.join(backup_dir, cid, fn)
                if os.path.exists(bdst):
                    # 已经改过（有备份），不重复叠描边
                    continue
                os.makedirs(os.path.dirname(bdst), exist_ok=True)
                with open(p, "rb") as f:
                    raw = f.read()
                with open(bdst, "wb") as f:
                    f.write(raw)
                out, added = process_sheet(p, fw, fh, cols)
                out.save(p, optimize=True)
            total_files += 1
            total_px += added
            report.append({"char": cid, "file": fn, "frames": cols, "outline_px": added})
            if args.art:
                artp = os.path.join(args.art, "characters", cid, fn)
                if os.path.isfile(artp) and not args.dry:
                    out.save(artp, optimize=True)
                    report[-1]["art_synced"] = True
        print(f"{cid:20s} {len(seen):2d} sheets")

    print(f"\nTOTAL {total_files} file(s), {total_px} outline px added")
    if not args.dry:
        with open(os.path.join(root, "tools", "v17", "outline_report.json"), "w", encoding="utf-8") as f:
            json.dump(report, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
