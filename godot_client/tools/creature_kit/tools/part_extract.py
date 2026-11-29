#!/usr/bin/env python3
"""Bóc tách bộ phận từ sheet "part sheet" (nhiều mảnh rời trên nền trong suốt hoặc nền phẳng). Cần Python 3 + Pillow + numpy.

  python tools/part_extract.py sheet.png --out dragon/parts [--names dragon/names.json] [--merge 6] [--min-area 400]

Đầu ra trong --out:
  parts/<tên>.png   từng mảnh đã cắt sát viền (RGBA)
  atlas.png         tất cả mảnh xếp chung 1 ảnh (shelf packing, cách nhau 2 px)
  parts.json        id, tên, kích thước, vị trí gốc trong sheet, ô trong atlas  <- file rig_bake.py đọc
  contact.png       ảnh liệt kê có đánh số để đặt tên

Nền: nếu ảnh có kênh alpha thật (alpha >= --alpha-th là vật thể) thì dùng alpha; không thì lấy màu nền = trung vị 4 cạnh ảnh
(--bg #rrggbb để ép) và tách mềm như lệnh `clean`. Thứ tự mảnh: từ trên xuống, trái sang phải (dải 130 px) để id ổn định.
--merge N gộp các mảnh có hộp bao cách nhau <= N px thành 1 mảnh (vd 2 mắt dính nhau, sừng rời thân).
--names là json {"p01": "head_front", ...}; thiếu id nào thì đặt tên "part_<id>".
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw


def build_mask(img, a):
    arr = np.array(img.convert("RGBA"))
    al = arr[..., 3]
    if not a.bg and (al < 255).any() and (al == 0).mean() > 0.02:      # có alpha thật
        return arr, al >= a.alpha_th
    rgb = arr[..., :3].astype(float)
    if a.bg:
        h = a.bg.lstrip("#"); bg = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
    else:
        bg = np.median(np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]]), axis=0)
    dist = np.abs(rgb - bg).sum(axis=2)
    alpha = np.clip((dist - a.tol * 2 / 3) / (a.tol * 5 / 3), 0, 1)
    arr[..., :3] = np.clip((rgb - (1 - alpha[..., None]) * bg) / np.maximum(alpha[..., None], 1e-3), 0, 255).astype(np.uint8)
    arr[..., 3] = (alpha * 255).astype(np.uint8)
    return arr, alpha > 0.5


def components(mask):
    H, W = mask.shape
    lab = np.zeros((H, W), np.int32); boxes = [None]; sizes = [0]
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n = len(boxes); lab[y0, x0] = n; st = [(y0, x0)]; c = 0; b = [y0, x0, y0, x0]
        while st:
            y, x = st.pop(); c += 1
            if y < b[0]: b[0] = y
            if x < b[1]: b[1] = x
            if y > b[2]: b[2] = y
            if x > b[3]: b[3] = x
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = n; st.append((ny, nx))
        boxes.append(b); sizes.append(c)
    return lab, boxes, sizes


def merge_close(lab, boxes, sizes, gap):
    """Gộp mảnh có hộp bao cách nhau <= gap px (union-find); trả (lab mới, boxes, sizes)."""
    n = len(boxes) - 1
    parent = list(range(n + 1))
    def f(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]; i = parent[i]
        return i
    for i in range(1, n + 1):
        for j in range(i + 1, n + 1):
            a, b = boxes[i], boxes[j]
            if a[1] - gap <= b[3] and b[1] - gap <= a[3] and a[0] - gap <= b[2] and b[0] - gap <= a[2]:
                parent[f(j)] = f(i)
    remap = {}
    for i in range(1, n + 1):
        remap.setdefault(f(i), len(remap) + 1)
    table = np.zeros(n + 1, np.int32)
    for i in range(1, n + 1):
        table[i] = remap[f(i)]
    nb = [None] + [[10 ** 9, 10 ** 9, -1, -1] for _ in remap]; ns = [0] * (len(remap) + 1)
    for i in range(1, n + 1):
        k = table[i]; b = boxes[i]; t = nb[k]
        nb[k] = [min(t[0], b[0]), min(t[1], b[1]), max(t[2], b[2]), max(t[3], b[3])]; ns[k] += sizes[i]
    return table[lab], nb, ns


def pack(sizes, pad=2, width=1024):
    """Shelf packing: sizes [(w,h)] -> ([(x,y)], (W,H))."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    pos = [None] * len(sizes); x = y = rowh = 0; maxw = 0
    for i in order:
        w, h = sizes[i]
        if x + w + pad > width:
            x, y, rowh = 0, y + rowh + pad, 0
        pos[i] = (x, y); x += w + pad; rowh = max(rowh, h); maxw = max(maxw, x)
    return pos, (maxw, y + rowh + pad)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sheet"); ap.add_argument("--out", required=True); ap.add_argument("--names")
    ap.add_argument("--alpha-th", type=int, default=128); ap.add_argument("--bg"); ap.add_argument("--tol", type=int, default=60)
    ap.add_argument("--min-area", type=int, default=400, help="bỏ mảnh nhỏ hơn số px này (bụi)")
    ap.add_argument("--merge", type=int, default=0, help="gộp mảnh cách nhau <= N px")
    a = ap.parse_args()
    img = Image.open(a.sheet); arr, mask = build_mask(img, a)
    lab, boxes, sizes = components(mask)
    if a.merge > 0:
        lab, boxes, sizes = merge_close(lab, boxes, sizes, a.merge)
    keep = [i for i in range(1, len(boxes)) if sizes[i] >= a.min_area]
    keep.sort(key=lambda i: (boxes[i][0] // 130, boxes[i][1]))
    names = json.load(open(a.names, encoding="utf-8")) if a.names else {}
    os.makedirs(os.path.join(a.out, "parts"), exist_ok=True)
    parts, crops = [], []
    for k, i in enumerate(keep, 1):
        y0, x0, y1, x1 = boxes[i]
        crop = arr[y0:y1 + 1, x0:x1 + 1].copy()
        crop[..., 3] = np.where(lab[y0:y1 + 1, x0:x1 + 1] == i, crop[..., 3], 0)       # chỉ giữ điểm của mảnh này
        crop[..., :3] = np.where(crop[..., 3:4] > 0, crop[..., :3], 0)
        pid = "p%02d" % k; name = names.get(pid) or ("part_" + pid)
        Image.fromarray(crop).save(os.path.join(a.out, "parts", name + ".png"))
        parts.append({"id": pid, "name": name, "file": "parts/%s.png" % name, "w": int(x1 - x0 + 1), "h": int(y1 - y0 + 1),
                      "src": [int(x0), int(y0)], "area": int(sizes[i])})
        crops.append(Image.fromarray(crop))
    pos, (AW, AH) = pack([(p["w"], p["h"]) for p in parts])
    atlas = Image.new("RGBA", (AW, AH), (0, 0, 0, 0))
    for p, c, (x, y) in zip(parts, crops, pos):
        atlas.paste(c, (x, y)); p["rect"] = [x, y, p["w"], p["h"]]
    atlas.save(os.path.join(a.out, "atlas.png"))
    json.dump({"source": os.path.basename(a.sheet), "atlas": {"file": "atlas.png", "w": AW, "h": AH}, "parts": parts},
              open(os.path.join(a.out, "parts.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    cell, cols = 150, 9
    rows = (len(parts) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * (cell + 14)), (200, 200, 200, 255)); d = ImageDraw.Draw(sheet)
    for k, (p, c) in enumerate(zip(parts, crops)):
        sc = min((cell - 8) / c.width, (cell - 8) / c.height, 1.0)
        ci = c.resize((max(1, int(c.width * sc)), max(1, int(c.height * sc))), Image.LANCZOS)
        cx, cy = (k % cols) * cell, (k // cols) * (cell + 14)
        sheet.alpha_composite(ci, (cx + (cell - ci.width) // 2, cy + 14 + (cell - ci.height) // 2))
        d.text((cx + 3, cy + 1), "%s %s" % (p["id"], p["name"][:16]), fill=(0, 0, 0, 255))
    sheet.convert("RGB").save(os.path.join(a.out, "contact.png"))
    print("Đã tách %d mảnh (bỏ %d mảnh nhỏ) -> %s" % (len(parts), len(boxes) - 1 - len(keep), a.out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
