#!/usr/bin/env python3
"""Đóng gói sheet archer (12 cột x 18 hàng, ô ~134px, 216 khung) thành atlas Paladin cho VocSprite (spec "v2").

Chạy:  python3 build_paladin_atlas.py <sheet.png> <out_atlas.png> <out_spec.json>
Mỗi (clip, biến thể, góc nhìn) = 1 hàng atlas; các khung xếp theo cột theo thứ tự phát.
Chỉ số khung i = hàng*12 + cột trong sheet gốc (i0 = góc trên-trái).
"""
import json
import sys

import numpy as np
from PIL import Image

SRC_COLS, SRC_ROWS = 12, 18
CELL_OUT = 68          # ô atlas (px)
PRE = 0.5              # thu nhỏ trước (nét pixel-art gọn hơn so với thu nhỏ lúc vẽ)

# ---- Quy ước góc nhìn trong sheet (đã kiểm từng khung) ----
#   S  = nhìn thẳng (mặt)         E  = 3/4 nhìn sang PHẢI-xuống (mặt thấy)   P = profile bên phải (chỉ có ở đi/chạy)
#   NE = 3/4 quay lưng, bên phải  N  = quay lưng
# Hướng TÂY / ĐÔNG-NAM... lật ngang trong code (sheet chỉ có phía phải).
R = lambda a, b: list(range(a, b + 1))

CLIPS = {
    # idle: S có nháy mắt (khung 4,5); E nháy mắt (7,8); NE/N hair sway
    "idle": [{
        "S": R(0, 3) * 3 + [4, 5],
        "E": [6] * 8 + [7, 8, 7],
        "NE": [9, 10, 11, 10],
        "N": [12, 13, 14, 13],
    }],
    # walk: biến thể 0 = CHẠY (mặc định), 1 = đi chậm (khi bị chậm / paralyze)
    "walk": [
        {"S": R(53, 56), "N": R(57, 60), "NE": R(47, 52), "E": R(41, 46), "P": R(35, 40)},
        {"S": R(15, 18), "N": R(31, 34), "NE": R(27, 30), "E": R(19, 22), "P": R(23, 26)},
    ],
    # attack (bắn cung): 3 biến thể xoay vòng; bỏ khung hiệu ứng dính liền (78 sét vàng, 112 sét xanh)
    "attack": [
        {"S": R(66, 69), "E": R(61, 63), "NE": R(70, 72), "N": R(73, 75)},
        {"S": R(80, 84), "E": [76, 77], "NE": R(85, 87), "N": R(88, 90)},
        {"S": R(115, 119), "E": [111, 113], "NE": R(120, 122), "N": R(123, 125)},
    ],
    # cast (thi pháp): 4 biến thể xoay vòng
    "cast": [
        {"S": R(129, 134), "E": R(126, 128), "NE": R(135, 137), "N": R(138, 140)},   # trăng khuyết
        {"S": R(144, 149), "E": R(141, 143), "NE": R(150, 152), "N": R(153, 155)},   # quả cầu sáng
        {"S": R(95, 102), "E": R(91, 94), "NE": R(103, 106), "N": R(107, 110)},      # giương cung giữ
        {"S": R(160, 167), "E": R(156, 159), "NE": R(168, 171), "N": R(172, 175)},   # buff hạ cung
    ],
    # trúng đòn (1 khung, hiện trong lúc flash)
    "hurt": [{"S": [195], "E": [196], "P": [196], "NE": [197], "N": [199]}],
    # chết: đứng -> gục -> nằm (chỉ có phía phải; mọi hướng dùng chung, lật theo hướng)
    "dead": [{"E": R(204, 211) + [202]}],
    # ăn mừng (lên cấp): mọi hướng dùng khung nhìn thẳng
    "cheer": [{"S": R(212, 215) * 2}],
}
TIMES = {
    "idle_fps": 6.0,
    "attack_times": [0.50, 0.50, 0.50],
    "cast_times": [0.70, 0.70, 0.80, 0.70],
    "dead_time": 1.10,
    "cheer_time": 1.20,
    "walk_fps": 10.0,
}


def premul_resize(img: Image.Image, size):
    a = np.asarray(img.convert("RGBA")).astype(np.float32) / 255.0
    a[..., :3] *= a[..., 3:4]
    p = Image.fromarray((a * 255).round().astype(np.uint8), "RGBA")
    # resize kênh riêng (float) để không viền đen: dùng LANCZOS trên từng kênh đã nhân alpha
    ch = [Image.fromarray(np.asarray(p)[..., k]).resize(size, Image.LANCZOS) for k in range(4)]
    out = np.stack([np.asarray(c).astype(np.float32) / 255.0 for c in ch], axis=-1)
    al = out[..., 3:4]
    rgb = np.where(al > 1e-4, out[..., :3] / np.maximum(al, 1e-4), 0.0)
    al = np.where(al > 0.5, 1.0, np.clip(al * 1.6, 0, 1))   # giữ cạnh gọn, không mờ
    res = np.concatenate([np.clip(rgb, 0, 1), al], axis=-1)
    return Image.fromarray((res * 255).round().astype(np.uint8), "RGBA")


def main():
    src, out_png, out_json = sys.argv[1:4]
    sheet = Image.open(src).convert("RGBA")
    cw, ch = sheet.width / SRC_COLS, sheet.height / SRC_ROWS

    def frame(i):
        r, c = divmod(i, SRC_COLS)
        box = (round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch))
        f = sheet.crop(box)
        canvas = Image.new("RGBA", (134, 134), (0, 0, 0, 0))
        canvas.paste(f, (0, 0))
        small = premul_resize(canvas, (int(134 * PRE), int(134 * PRE)))
        cell = Image.new("RGBA", (CELL_OUT, CELL_OUT), (0, 0, 0, 0))
        cell.paste(small, (0, 0))
        return cell

    rows = []            # [(state, variant, view, [frame idx])]
    for st, variants in CLIPS.items():
        for vi, views in enumerate(variants):
            for view, seq in views.items():
                rows.append((st, vi, view, seq))
    max_cols = max(len(r[3]) for r in rows)
    atlas = Image.new("RGBA", (max_cols * CELL_OUT, len(rows) * CELL_OUT), (0, 0, 0, 0))
    cache = {}
    spec = {k: [] for k in CLIPS}
    for st in CLIPS:
        spec[st] = [dict() for _ in CLIPS[st]]
    for ri, (st, vi, view, seq) in enumerate(rows):
        for ci, i in enumerate(seq):
            if i not in cache:
                cache[i] = frame(i)
            atlas.paste(cache[i], (ci * CELL_OUT, ri * CELL_OUT))
        spec[st][vi][view] = [ri, len(seq)]
    atlas.save(out_png, optimize=True)
    used = sorted({i for r in rows for i in r[3]})
    unused = [i for i in range(SRC_COLS * SRC_ROWS) if i not in used]
    json.dump({"clips": spec, "times": TIMES, "cell": CELL_OUT, "atlas": [atlas.width, atlas.height],
               "used": len(used), "unused": unused}, open(out_json, "w"), indent=1)
    print("atlas", atlas.size, "rows", len(rows), "used", len(used), "/216")
    print("unused:", unused)


main()
