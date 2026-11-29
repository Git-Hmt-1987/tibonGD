#!/usr/bin/env python3
"""Lắp các bộ phận (từ part_extract.py) theo rig JSON, dựng khung hình cho từng hướng và trạng thái, rồi ép về pixel-art bằng `clean`.
Cần Python 3 + Pillow + numpy.

Hai kiểu xuất (dùng một hoặc cả hai):
  1) ATLAS CHO GAME (khuyên dùng)  ->  sprites/creeps/<slug>/<slug>_atlas.png + .json   (đúng định dạng CreepSprite.gd)
       python tools/rig_bake.py --parts dragon/parts --rig dragon/rig_dragon.json --game-out sprites/creeps/dragon
  2) SHEET 5 KHUNG x 4 HƯỚNG kiểu beetle5 (nền magenta + đường kẻ trắng; cũ, vẫn dùng được)
       python tools/rig_bake.py --parts dragon/parts --rig dragon/rig_dragon.json --out build/dragon_big.png --clean-out build/dragon_sheet.png [--clip walk]

RIG JSON (v2):
  {"name": "dragon", "canvas": [640, 480],                          # ô dựng (px nguồn); gốc toạ độ = GIỮA-ĐÁY, đáy cách mặt đất --margin px
   "export": {"cell": 96, "base": 6, "fit": 0, "quant": "color", "colors": 16, "accent": 3,        # tham số cho `clean`
              "scale": 0.5, "fps": {"idle": 2, "walk": 8, "attack": 10}, "attack_time": 0.5, "hit_center": [0, -0.4],   # ghi vào .json cho game
              "bake_scale": 0.5},                                   # dựng ở 0.5x để nhẹ RAM; 1.0 nếu cần mịn hơn
   "dirs": {"down": {"nodes": [NODE, ...]}, "up": {...}, "right": {...}, "left": {"mirror": "right"}},
   "clips": {"idle":  {"frames": 2, "nodes": {"<id nút>": {"dx": [..], "dy": [..], "rot": [..], "scale": [..]}}},
             "walk": {...}, "attack": {...}, "cast": {...} (tuỳ chọn),
             "dead":  {"frames": 1, "dir": "down", "nodes": {...}}},           # dead: 1 hàng, dựng từ hướng "dir"
   "variants": {"fire": {"hue": 120, "range": [230, 330], "val": 1.15}}}       # đổi màu cả con (--variant fire)
  NODE: {"id": "head", "part": "head_front",       # tên mảnh trong parts.json
         "parent": "chest",                        # (tuỳ chọn) nút cha; không có = gốc
         "pos": [x, y],                            # vị trí ĐIỂM XOAY của nút, tính từ điểm xoay của cha (không cha: từ gốc canvas)
         "pivot": [0.5, 1.0],                      # điểm xoay trong mảnh, 0..1 (x phải, y xuống); mặc định tâm
         "rot": 0, "scale": 1 hoặc [sx, sy], "flip": false, "z": 0,   # z lớn vẽ sau (trên)
         "tint": {"hue": 0, "sat": 1, "val": 1, "range": [0, 360], "min_sat": 40}}   # (tuỳ chọn) đổi màu riêng mảnh này
  Giá trị trong clip CỘNG thêm vào nút theo từng khung (ngắn hơn số khung thì lặp giá trị cuối): dx, dy (px), rot (độ), scale (nhân).
  Rig cũ (v1: không có "clips", animation nằm trong node.anim, 5 khung) vẫn chạy: coi như clip "walk" 5 khung.
Toạ độ: x sang phải, y xuống; chân nên đặt gần y = 0.
Trạng thái game: idle, walk, attack, cast, dead. Hướng: S=down, N=up, W=left, E=right. Thiếu hướng thì dùng "down"; thiếu clip dead thì dùng khung đầu của idle.
"""
import argparse, json, os, subprocess, sys
import numpy as np
from PIL import Image

VARIANT = [None]          # tint áp cho mọi nút chưa có tint riêng (chọn bằng --variant)
GAME_DIRS = [("S", "down"), ("N", "up"), ("W", "left"), ("E", "right")]     # khớp CreepSprite.DIRS
STATES = ["idle", "walk", "attack", "cast"]


def arr_of(v, n, default):
    if v is None:
        return [default] * n
    if not isinstance(v, (list, tuple)):
        return [float(v)] * n
    v = list(v) + [v[-1]] * (n - len(v)) if v else [default] * n
    return [float(x) for x in v[:n]]


def mat(tx, ty, rot, sx, sy):
    r = np.deg2rad(rot); c, s = np.cos(r), np.sin(r)
    return np.array([[c * sx, -s * sy, tx], [s * sx, c * sy, ty], [0, 0, 1.0]])


def tinted(img, tint):
    """Đổi màu mảnh theo HSV. tint: {"hue": độ xoay màu, "sat": x, "val": x, "range": [từ, đến] độ sắc độ (0..360) chỉ đổi điểm có màu trong khoảng
    này (mặc định mọi màu), "min_sat": 0..255 bỏ qua điểm gần xám (mặc định 40: giữ viền đen, sừng kem)}. Mắt đỏ, sừng kem ngoài `range` được giữ nguyên."""
    if not tint:
        return img
    a = img.getchannel("A")
    hsv = np.array(img.convert("RGB").convert("HSV")).astype(np.float32)
    deg = hsv[..., 0] * 360.0 / 255.0
    lo, hi = tint.get("range", [0, 360])
    m = ((deg >= lo) & (deg <= hi)) if lo <= hi else ((deg >= lo) | (deg <= hi))
    m &= hsv[..., 1] > tint.get("min_sat", 40)
    hsv[..., 0] = np.where(m, (hsv[..., 0] + tint.get("hue", 0) / 360.0 * 255.0) % 255.0, hsv[..., 0])
    hsv[..., 1] = np.where(m, np.clip(hsv[..., 1] * tint.get("sat", 1), 0, 255), hsv[..., 1])
    hsv[..., 2] = np.where(m, np.clip(hsv[..., 2] * tint.get("val", 1), 0, 255), hsv[..., 2])
    out = Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB")
    out.putalpha(a)
    return out


def get_clips(rig):
    clips = rig.get("clips")
    if clips:
        return clips
    return {"walk": {"frames": int(rig.get("frames", 5)), "legacy": True}}       # rig v1


def channels(clip, node):
    if clip is None or clip.get("legacy"):
        return node.get("anim", {})
    return clip.get("nodes", {}).get(node["id"], {})


def render_frame(nodes, parts, clip, f, size, margin, bs=1.0):
    """-> mảng float premultiplied (Hb, Wb, 4) 0..1. size = (W, H) theo đơn vị nguồn; bs = hệ số dựng (0.5 = nửa kích thước, nhẹ RAM)."""
    W, H = int(round(size[0] * bs)), int(round(size[1] * bs))
    origin = np.array([W / 2.0, H - margin * bs])
    base = np.diag([bs, bs, 1.0])
    order = {n["id"]: n for n in nodes}
    world = {}

    def get_world(n):
        if n["id"] in world:
            return world[n["id"]]
        px, py = n.get("pos", [0, 0])
        an = channels(clip, n)
        rot = n.get("rot", 0) + arr_of(an.get("rot"), 99, 0)[f]
        dx, dy = arr_of(an.get("dx"), 99, 0)[f], arr_of(an.get("dy"), 99, 0)[f]
        sc = n.get("scale", 1)
        sx, sy = (sc if isinstance(sc, (list, tuple)) else (sc, sc))
        asc = arr_of(an.get("scale"), 99, 1)[f]
        sx, sy = sx * asc * (-1 if n.get("flip") else 1), sy * asc
        local = mat(px + dx, py + dy, rot, sx, sy)
        M = (get_world(order[n["parent"]]) @ local) if n.get("parent") else (base @ local)
        world[n["id"]] = M
        return M

    canvas = np.zeros((H, W, 4), np.float32)
    for n in sorted(nodes, key=lambda n: n.get("z", 0)):
        if n["part"] not in parts:
            sys.exit("Không có mảnh '%s' trong parts.json" % n["part"])
        img = tinted(parts[n["part"]], n.get("tint") or VARIANT[0])
        w, h = img.size
        pv = n.get("pivot", [0.5, 0.5]); ppx, ppy = pv[0] * w, pv[1] * h
        M = get_world(n)
        try:
            Li = np.linalg.inv(M[:2, :2])
        except np.linalg.LinAlgError:
            continue
        T = M[:2, 2] + origin
        t = -Li @ T + np.array([ppx, ppy])
        a = np.array(img).astype(np.float32); al = a[..., 3:4] / 255.0
        pm = np.concatenate([a[..., :3] * al, a[..., 3:4]], axis=2).astype(np.uint8)                 # premultiplied
        warped = pm_transform(pm, (W, H), (Li[0, 0], Li[0, 1], t[0], Li[1, 0], Li[1, 1], t[1]))
        src = warped.astype(np.float32) / 255.0
        canvas = src + canvas * (1 - src[..., 3:4])
    return canvas


def pm_transform(pm, size, data):
    chans = [np.array(Image.fromarray(pm[..., i]).transform(size, Image.AFFINE, data, resample=Image.BICUBIC)) for i in range(4)]
    out = np.stack(chans, axis=2)
    out[..., :3] = np.minimum(out[..., :3], out[..., 3:4])        # bicubic có thể vượt: giữ premultiplied hợp lệ
    return out


def to_rgba(canvas):
    """premultiplied float -> RGBA uint8 thẳng (không lem nền)."""
    a = canvas[..., 3:4]
    rgb = np.where(a > 1e-4, canvas[..., :3] / np.maximum(a, 1e-4), 0)
    return (np.clip(np.concatenate([rgb, a], axis=2), 0, 1) * 255 + 0.5).astype(np.uint8)


class Baker:
    def __init__(self, rig, parts, margin, bs):
        self.rig, self.parts, self.margin, self.bs = rig, parts, margin, bs
        self.W, self.H = rig.get("canvas", [640, 480])
        self.Wb, self.Hb = int(round(self.W * bs)), int(round(self.H * bs))
        self.clips = get_clips(rig)
        self._cache = {}

    def frame(self, dirname, clip_name, f):
        """RGBA uint8 (Hb, Wb, 4) của hướng + clip + khung; hướng thiếu dùng 'down', hướng mirror thì lật ngang."""
        dirs = self.rig["dirs"]
        spec = dirs.get(dirname) or dirs["down"]
        src_dir, mirror = spec.get("mirror", dirname), "mirror" in spec
        key = (src_dir, clip_name, f)
        if key not in self._cache:
            self._cache[key] = render_frame(dirs[src_dir]["nodes"], self.parts, self.clips.get(clip_name), f, (self.W, self.H), self.margin, self.bs)
        cv = self._cache[key]
        return to_rgba(cv[:, ::-1] if mirror else cv)


def clean_cmd(src, out, ex, grid, margin_px, alpha, align, extra):
    cmd = [sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "creature_sheet.py"), "clean", src, "--out", out,
           "--cell", str(int(ex.get("cell", 48))), "--base", str(int(ex.get("base", 6))), "--fit", str(int(ex.get("fit", 36 if align == "row" else 0))),
           "--tol", str(int(ex.get("tol", 60))), "--debris", "0", "--align", align, "--ground-margin", str(margin_px)]      # int(): Godot ghi số JSON dạng 96.0
    if grid:
        cmd += ["--grid", grid]
    if ex.get("ramp"):
        cmd += ["--ramp", ex["ramp"]]
    else:
        cmd += ["--quant", ex.get("quant", "lum"), "--colors", str(int(ex.get("colors", 6))), "--qweight", ex.get("qweight", "sqrt"), "--accent", str(int(ex.get("accent", 3)))]
    if alpha:
        cmd.append("--alpha")
    return cmd + extra.split()


def bake_sheet(bk, a):
    """Sheet 5 khung x 4 hướng của MỘT clip (mặc định walk) - định dạng beetle5."""
    rig = bk.rig
    clip_name = a.clip or ("walk" if "walk" in bk.clips else next(iter(bk.clips)))
    nf = int(bk.clips[clip_name].get("frames", 5))
    order = rig.get("dir_order", ["down", "up", "right", "left"])
    sheet = np.zeros((len(order) * bk.Hb, nf * bk.Wb, 4), np.uint8)
    for r, d in enumerate(order):
        if d not in rig["dirs"]:
            continue
        for f in range(nf):
            sheet[r * bk.Hb:(r + 1) * bk.Hb, f * bk.Wb:(f + 1) * bk.Wb] = bk.frame(d, clip_name, f)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    Image.fromarray(sheet).save(a.out)
    print("Đã ghi %s (%dx%d, clip %s: %d hướng x %d khung, ô %dx%d)" % (a.out, sheet.shape[1], sheet.shape[0], clip_name, len(order), nf, bk.Wb, bk.Hb))
    if a.clean_out:
        ex = dict(rig.get("export", {}))
        subprocess.check_call(clean_cmd(a.out, a.clean_out, ex, "%dx%d" % (nf, len(order)), bk.margin * bk.bs, a.alpha, "row", a.extra))


def bake_atlas(bk, a):
    """Atlas cho game: hàng idle|walk|attack|cast_<S|N|W|E> + 'dead', mỗi hàng nhiều khung; ghi <slug>_atlas.png + .json."""
    rig, ex = bk.rig, dict(bk.rig.get("export", {}))
    slug = (a.slug or rig.get("name", "creature")).strip().lower().replace(" ", "_")
    states = [s for s in STATES if s in bk.clips]
    if not states:
        sys.exit("Rig không có clip nào trong idle/walk/attack/cast (cần ít nhất idle hoặc walk).")
    rows = []                                      # (khoá hàng, tên clip, hướng, số khung)
    for s in states:
        for letter, dname in GAME_DIRS:
            rows.append(("%s_%s" % (s, letter), s, dname, int(bk.clips[s].get("frames", 1))))
    dead = bk.clips.get("dead")
    if dead:
        rows.append(("dead", "dead", dead.get("dir", "down"), int(dead.get("frames", 1))))
    else:
        print("Cảnh báo: rig không có clip 'dead' -> dùng khung đầu của %s làm hình gục (CreepSprite không vẽ nếu thiếu hàng dead)." % states[0])
        rows.append(("dead", states[0], "down", 1))
    cols = max(r[3] for r in rows)
    big = np.zeros((len(rows) * bk.Hb, cols * bk.Wb, 4), np.uint8)
    for ri, (key, clip_name, dname, nf) in enumerate(rows):
        for f in range(nf):
            big[ri * bk.Hb:(ri + 1) * bk.Hb, f * bk.Wb:(f + 1) * bk.Wb] = bk.frame(dname, clip_name, f)
    os.makedirs(a.game_out, exist_ok=True)
    big_path = os.path.join(a.game_out, slug + "_big.png")
    Image.fromarray(big).save(big_path)
    atlas_path = os.path.join(a.game_out, slug + "_atlas.png")
    subprocess.check_call(clean_cmd(big_path, atlas_path, ex, "%dx%d" % (cols, len(rows)), bk.margin * bk.bs, True, "canvas", a.extra))
    if not a.keep_big:
        os.remove(big_path)
    cell, base = int(ex.get("cell", 48)), int(ex.get("base", 6))
    nfr = {}
    for key, clip_name, dname, nf in rows:
        nfr["dead" if key == "dead" else clip_name] = int(nf)
    info = {"cell": cell, "feet": [cell // 2, cell - base], "scale": ex.get("scale", 0.5),
            "fps": ex.get("fps", {"idle": 2, "walk": 8, "attack": 10}), "attack_time": ex.get("attack_time", 0.5),
            "hit_center": ex.get("hit_center", [0, -0.4]), "rows": {r[0]: i for i, r in enumerate(rows)}, "frames": nfr}
    if "cast" in bk.clips:
        info["cast_time"] = ex.get("cast_time", info["attack_time"])
    with open(os.path.join(a.game_out, slug + "_atlas.json"), "w", encoding="utf-8") as fh:
        json.dump(info, fh, ensure_ascii=False, indent=1)
    print("Đã ghi atlas game: %s + .json (%d hàng x %d cột, ô %d px). Chép cả thư mục vào res://sprites/creeps/%s/" % (atlas_path, len(rows), cols, cell, slug))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--parts", required=True, help="thư mục part_extract (có parts.json)")
    ap.add_argument("--rig", required=True)
    ap.add_argument("--game-out", help="thư mục ghi <slug>_atlas.png/.json cho game (sprites/creeps/<slug>)")
    ap.add_argument("--slug", help="tên file atlas (mặc định: name trong rig, chữ thường, '_' thay khoảng trắng)")
    ap.add_argument("--keep-big", action="store_true", help="giữ lại ảnh lớn trung gian <slug>_big.png")
    ap.add_argument("--out", help="[sheet 5x4 cũ] sheet lớn trung gian (nền trong suốt, ô = canvas)")
    ap.add_argument("--clean-out", help="[sheet 5x4 cũ] chạy `clean` và ghi sheet pixel-art ra file này"); ap.add_argument("--alpha", action="store_true", help="--clean-out xuất nền trong suốt")
    ap.add_argument("--clip", help="[sheet 5x4 cũ] clip cần dựng (mặc định walk)")
    ap.add_argument("--variant", help="tên biến thể màu trong rig (mục \"variants\"), vd fire / poison / ice")
    ap.add_argument("--margin", type=int, default=12, help="đáy canvas cách mặt đất bao nhiêu px (đơn vị nguồn)")
    ap.add_argument("--bake-scale", type=float, help="hệ số dựng (mặc định: export.bake_scale, atlas 0.5, sheet cũ 1.0)")
    ap.add_argument("--extra", default="", help="tham số thêm cho clean, vd \"--outline dark --dark 0.5\"")
    a = ap.parse_args()
    if not a.game_out and not a.out:
        sys.exit("Cần --game-out (atlas game) hoặc --out (sheet 5x4 cũ).")
    pj = json.load(open(os.path.join(a.parts, "parts.json"), encoding="utf-8"))
    parts = {p["name"]: Image.open(os.path.join(a.parts, p["file"])).convert("RGBA") for p in pj["parts"]}
    rig = json.load(open(a.rig, encoding="utf-8"))
    if a.variant:
        if a.variant not in rig.get("variants", {}):
            sys.exit("Rig không có biến thể '%s' (có: %s)" % (a.variant, ", ".join(rig.get("variants", {})) or "không"))
        VARIANT[0] = rig["variants"][a.variant]
    ex = rig.get("export", {})
    if a.out:
        bake_sheet(Baker(rig, parts, a.margin, a.bake_scale or 1.0), a)
    if a.game_out:
        bake_atlas(Baker(rig, parts, a.margin, a.bake_scale or ex.get("bake_scale", 0.5)), a)
    return 0


if __name__ == "__main__":
    sys.exit(main())
