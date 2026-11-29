#!/usr/bin/env python3
"""Công cụ asset map. Chạy từ BẤT KỲ đâu:  python map/tools/map_assets.py <lệnh>

  scan    quét map/assets/**.png, thêm meta (kích thước + điểm chạm đất) cho ảnh MỚI vào data/meta.json, rồi build.
          Ảnh đã có meta giữ nguyên (muốn tính lại: xoá khoá đó trong meta.json hoặc dùng --redo).
  check   kiểm lỗi: ảnh thiếu/sai chỗ, khoá trong level/theme/registry không có ảnh, ảnh không có alpha...
  build   sinh core/MapMeta.gd và core/MapKeys.gd từ data/meta.json + data/aliases.json (scan gọi sẵn).
  tree    in cây thư mục asset kèm số ảnh.

Chỉ dùng thư viện chuẩn + Pillow.  Xem map/ASSET_GUIDE.md.
"""
import json, os, re, sys
from collections import Counter
try:
    from PIL import Image
except ImportError:
    sys.exit("Cần Pillow:  pip install pillow")

HERE = os.path.dirname(os.path.abspath(__file__))
MAP = os.path.dirname(HERE)
ASSETS = os.path.join(MAP, "assets")
DATA = os.path.join(MAP, "data")
CATEGORIES = {"atlas", "ground", "water", "wall", "tree", "bush", "plant", "rock", "prop", "deco", "house", "misc"}
TILE_CATS = {"ground", "water", "wall"}           # ô lát: bỏ gốc chạm đất, dùng giữa-đáy
NAME_RE = re.compile(r"^[a-z0-9_]+$")


def load_json(p, default):
    try:
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    except FileNotFoundError:
        return default


def pack_cfg(pack):
    return load_json(os.path.join(ASSETS, pack, "pack.json"), {"px_scale": 1})


def all_images():
    """{khoá: đường_dẫn} của mọi PNG trong assets (bỏ custom: tự quản qua registry)."""
    out = {}
    for pack in sorted(os.listdir(ASSETS)):
        pdir = os.path.join(ASSETS, pack)
        if not os.path.isdir(pdir) or pack == "custom":
            continue
        for root, _, files in os.walk(pdir):
            for fn in sorted(files):
                if fn.lower().endswith(".png"):
                    rel = os.path.relpath(os.path.join(root, fn), ASSETS).replace(os.sep, "/")
                    out[rel[:-4]] = os.path.join(root, fn)
    return out


def auto_meta(path, cat, scale):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    bbox = im.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
    if cat in TILE_CATS or not bbox:
        return [w * scale, h * scale, (w // 2) * scale, (h - 1) * scale, 0]
    x0, y0, x1, y1 = bbox
    return [w * scale, h * scale, ((x0 + x1) // 2) * scale, (y1 - 1) * scale, 0]


def cmd_scan(redo=False):
    meta = load_json(os.path.join(DATA, "meta.json"), {})
    imgs = all_images()
    added = []
    for key, path in imgs.items():
        if key in meta and not redo:
            continue
        pack, cat = key.split("/")[0], key.split("/")[1] if key.count("/") >= 2 else ""
        meta[key] = auto_meta(path, cat, int(pack_cfg(pack).get("px_scale", 1)))
        added.append(key)
    for k in [k for k in meta if k not in imgs]:       # meta mồ côi (ảnh đã xoá)
        del meta[k]
        print("  bỏ meta mồ côi:", k)
    with open(os.path.join(DATA, "meta.json"), "w", encoding="utf-8") as f:
        json.dump(dict(sorted(meta.items())), f, indent=0)
    print("scan: %d ảnh, thêm meta cho %d ảnh mới" % (len(imgs), len(added)))
    for k in added:
        print("  +", k, meta[k])
    cmd_build()


def cmd_build():
    meta = load_json(os.path.join(DATA, "meta.json"), {})
    alias = load_json(os.path.join(DATA, "aliases.json"), {})
    lines = ["class_name MapMeta", "extends RefCounted",
             "## SINH TỰ ĐỘNG bởi map/tools/map_assets.py (từ data/meta.json) - ĐỪNG SỬA TAY.",
             "## khoá sprite -> [rộng, cao, gốc_x, gốc_y, viền_cắt]; hiển thị = giá trị x MapArt.SCALE (0.5).",
             "const M := {"]
    lines += ['\t"%s": %s,' % (k, json.dumps(v)) for k, v in sorted(meta.items())]
    lines.append("}")
    with open(os.path.join(MAP, "core", "MapMeta.gd"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    lines = ["class_name MapKeys", "extends RefCounted",
             "## SINH TỰ ĐỘNG bởi map/tools/map_assets.py (từ data/aliases.json) - ĐỪNG SỬA TAY.",
             "## Khoá CŨ (trước khi tái cấu trúc 10/2026) -> khoá mới. Level/server cũ vẫn chạy nhờ bảng này.",
             "const ALIAS := {"]
    lines += ['\t"%s": "%s",' % (k, v) for k, v in sorted(alias.items())]
    lines += ["}", "", "static func canon(key: String) -> String:", "\treturn ALIAS.get(key, key)"]
    with open(os.path.join(MAP, "core", "MapKeys.gd"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("build: MapMeta.gd (%d khoá), MapKeys.gd (%d alias)" % (len(meta), len(alias)))


def _keys_in_text(text):
    return set(re.findall(r'"((?:classic|pixelcrawler|custom)/[a-z0-9_/]+)"', text))


def cmd_check():
    err, warn = [], []
    imgs = all_images()
    meta = load_json(os.path.join(DATA, "meta.json"), {})
    for key, path in imgs.items():
        parts = key.split("/")
        if len(parts) != 3:
            err.append("sai cấp thư mục (cần <pack>/<loại>/<tên>.png): " + key)
            continue
        if parts[1] not in CATEGORIES:
            err.append("loại không hợp lệ '%s' (cho phép: %s): %s" % (parts[1], ", ".join(sorted(CATEGORIES)), key))
        if not NAME_RE.match(parts[2]):
            err.append("tên file chỉ gồm a-z 0-9 _ : " + key)
        im = Image.open(path)
        if parts[1] not in TILE_CATS and "A" not in im.getbands() and im.mode != "P":
            warn.append("không có kênh alpha (nền trong suốt?): " + key)
        if parts[1] in TILE_CATS and im.width != im.height:
            warn.append("ô lát không vuông %dx%d: %s" % (im.width, im.height, key))
        if key not in meta:
            err.append("chưa có meta -> chạy `scan`: " + key)
    used = set()
    for sub in ("levels",):
        d = os.path.join(MAP, sub)
        for fn in os.listdir(d) if os.path.isdir(d) else []:
            if fn.endswith(".json"):
                used |= {(k, fn) for k in _keys_in_text(open(os.path.join(d, fn), encoding="utf-8").read())}
    for fn in ("core/MapArtThemes.gd", "editor/MapCatalog.gd"):
        used |= {(k, fn) for k in _keys_in_text(open(os.path.join(MAP, fn), encoding="utf-8").read())}
    reg = os.path.join(ASSETS, "custom", "registry.json")
    cust = set(f"custom/{fn[:-4]}" for fn in os.listdir(os.path.join(ASSETS, "custom")) if fn.endswith(".png"))
    for k, where in sorted(used):
        if k.startswith("custom/"):
            if k not in cust:
                err.append("%s dùng khoá %s nhưng không có ảnh custom" % (where, k))
        elif k not in imgs:
            err.append("%s dùng khoá %s nhưng không có ảnh" % (where, k))
    unused = set(imgs) - {k for k, _ in used}
    print("Ảnh: %d | khoá được tham chiếu tĩnh: %d | (ảnh còn lại dùng qua MapArtPC/MapCatalog)" % (len(imgs), len({k for k, _ in used})))
    for w in warn:
        print("CẢNH BÁO:", w)
    for e in err:
        print("LỖI:", e)
    print("=> %d lỗi, %d cảnh báo" % (len(err), len(warn)))
    return 1 if err else 0


def cmd_tree():
    imgs = all_images()
    c = Counter("/".join(k.split("/")[:2]) for k in imgs)
    for k in sorted(c):
        print("%-28s %d" % (k, c[k]))


if __name__ == "__main__":
    a = sys.argv[1:] or ["-h"]
    if a[0] == "scan":
        cmd_scan("--redo" in a)
    elif a[0] == "build":
        cmd_build()
    elif a[0] == "check":
        sys.exit(cmd_check())
    elif a[0] == "tree":
        cmd_tree()
    else:
        print(__doc__)
