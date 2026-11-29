"""Nén dữ liệu tường trong file level: `walls` (danh sách [x, y], ~8 byte/ô) -> `wb` (bitmap base64, ~w*h/6 byte).
Map 72x64: ~25 KB -> ~0,8 KB. Server (tibia_py/map_files.py), MapEditor và client đọc được cả hai dạng.

  python map/tools/compact_levels.py <thư mục|file.json> [...]      # sửa tại chỗ (tự kiểm tra giải mã khớp 100% trước khi ghi)
  python map/tools/compact_levels.py --dry <thư mục>                # chỉ báo kích thước, không ghi
  python map/tools/compact_levels.py --backup <thư mục>             # giữ bản gốc thành <tên>.json.bak

Định dạng wb: w*h bit, bit thứ i = ô (cột i % w, hàng i // w), bit thấp của mỗi byte trước, rồi base64.
Chạy cho cả res://map/levels/ (godot_client/map/levels) và tibia_py/map_data/.
"""
import base64
import glob
import json
import os
import sys


def encode(walls, w, h):
    b = bytearray((w * h + 7) >> 3)
    for x, y in walls:
        i = y * w + x
        b[i >> 3] |= 1 << (i & 7)
    return base64.b64encode(bytes(b)).decode("ascii")


def decode(s, w, h):
    b = base64.b64decode(s)
    return {(i % w, i // w) for i in range(min(len(b) * 8, w * h)) if (b[i >> 3] >> (i & 7)) & 1}


def convert(path, dry, backup):
    raw = open(path, encoding="utf-8").read()
    d = json.loads(raw)
    if "wb" in d or "walls" not in d:
        return None
    w, h = int(d["w"]), int(d["h"])
    walls = {(int(x), int(y)) for x, y in d["walls"]}
    if any(not (0 <= x < w and 0 <= y < h) for x, y in walls):
        print("  BỎ QUA %s: có ô tường ngoài map" % os.path.basename(path))
        return None
    wb = encode(walls, w, h)
    if decode(wb, w, h) != walls:
        print("  BỎ QUA %s: giải mã không khớp" % os.path.basename(path))
        return None
    del d["walls"]
    d["wb"] = wb
    out = json.dumps(d, ensure_ascii=False, separators=(",", ":"))
    if not dry:
        if backup:
            os.replace(path, path + ".bak")
        with open(path, "w", encoding="utf-8") as f:
            f.write(out)
    return len(raw.encode("utf-8")), len(out.encode("utf-8"))


def main(argv):
    dry = "--dry" in argv
    backup = "--backup" in argv
    targets = [a for a in argv if not a.startswith("--")]
    files = []
    for t in targets:
        files += sorted(glob.glob(os.path.join(t, "*.json"))) if os.path.isdir(t) else [t]
    if not files:
        print(__doc__)
        return
    before = after = n = 0
    for f in files:
        r = convert(f, dry, backup)
        if r:
            n += 1
            before += r[0]
            after += r[1]
            print("  %-28s %7d -> %6d byte" % (os.path.basename(f), r[0], r[1]))
    print("%s %d file: %d KB -> %d KB" % ("(chạy thử) " if dry else "Đã nén", n, before // 1024, after // 1024))


if __name__ == "__main__":
    main(sys.argv[1:])
