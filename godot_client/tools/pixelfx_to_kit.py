#!/usr/bin/env python3
"""Đổi sprite sheet xuất từ pixelfx (PNG + JSON) thành sheet dùng trong vfx_kit và in sẵn 2 dòng cần dán vào vfx_kit/vfx_defs.gd.

Cách dùng (cần Python 3 + Pillow: pip install pillow):
  python tools/pixelfx_to_kit.py <thư mục chứa name.png + name.json> --prefix ml_ --anchor target --out vfx_kit/sheets
  python tools/pixelfx_to_kit.py ~/pixelfx/sheets/melee/sword-slash --prefix ml_ --anchor target --recolor gold --out vfx_kit/sheets

--anchor  điểm của sheet gốc sẽ trở thành TÂM khung (= nơi hiệu ứng được đặt trong game):
    target        đòn đánh vào mục tiêu đứng trước người đánh (melee: sword-slash, heavy-cleave...). Tâm = mục tiêu giả định.
    pivot         đạn bay: đầu đạn (pivot của pixelfx) là tâm khung (projectiles: arrow, laser-bolt, rocket...).
    ground        đòn giáng xuống đất/trời (moves: holy-smite, lightning-call...): tâm ngang = điểm trúng (tâm pixel sáng nhất), MÉP DƯỚI = mặt đất.
                  Dùng pivot "bottom" + offset trong KINDS (script in ra).
    gpivot        như ground nhưng tâm ngang = pivot của pixelfx (hiệu ứng đứng trên mặt đất: pillar, rune-circle, summon...).
    art           giữ nguyên khung gốc, chỉ đo trọng tâm hình vẽ (ax/ay) + anchor "art" (hiệu ứng trúng quái: snowflake-burst, feather-burst).
--trim N / --trim-end N  bỏ N frame đầu / cuối (cắt đoạn dồn lực để đòn trúng sớm; với spell có thời gian cast thì cắt gần hết đoạn dồn lực).
--recolor <tên>  đổi mọi màu bão hòa sang bảng màu: gold, fire, ice, energy, poison, earth, death, holy, physical; hoặc mono = đen trắng (sửa PALETTES để thêm màu).
--suffix  hậu tố tên, vd --recolor fire --suffix _fire -> ml_sword_slash_fire.
--no-art  với --anchor target, script in thêm "ax"/"ay" (trọng tâm hình vẽ) và "anchor": "art" (vfx_manager căn tâm theo hình vẽ, không theo tâm khung); thêm --no-art để tắt.
--scale   hệ số phóng khi in dòng KINDS (px thiết kế / px pixelfx). Mặc định 1.6 (nhân vật pixelfx cao 38px ~ 61px thiết kế).
"""
import argparse, colorsys, json, math, os, sys
from PIL import Image

# Bảng màu (tối -> sáng, 6 mức; mức cuối là lõi sáng). Chọn bằng --recolor <tên>.
PALETTES = {
    "gold":     [(0x7a, 0x2e, 0x00), (0xc2, 0x5a, 0x00), (0xf5, 0x9a, 0x0a), (0xff, 0xd2, 0x3a), (0xff, 0xf2, 0xa0), (0xff, 0xff, 0xff)],
    "fire":     [(0x4a, 0x0a, 0x00), (0xa6, 0x1c, 0x00), (0xee, 0x4a, 0x0a), (0xff, 0x9a, 0x1a), (0xff, 0xd8, 0x4a), (0xff, 0xf6, 0xc8)],
    "ice":      [(0x06, 0x2a, 0x40), (0x0c, 0x6a, 0x8a), (0x2b, 0xb8, 0xd8), (0x8e, 0xe6, 0xf2), (0xda, 0xf8, 0xfc), (0xff, 0xff, 0xff)],
    "energy":   [(0x14, 0x10, 0x4a), (0x3a, 0x2f, 0xb8), (0x6a, 0x8c, 0xff), (0xb4, 0xd8, 0xff), (0xff, 0xf7, 0xa0), (0xff, 0xff, 0xff)],
    "poison":   [(0x0f, 0x3a, 0x12), (0x2f, 0x7a, 0x1f), (0x5f, 0xc8, 0x3a), (0xa8, 0xf0, 0x70), (0xe6, 0xff, 0xc0), (0xff, 0xff, 0xff)],
    "earth":    [(0x2e, 0x1c, 0x0c), (0x5a, 0x3a, 0x1a), (0x8f, 0x62, 0x28), (0xc7, 0x9a, 0x4a), (0xec, 0xd1, 0x94), (0xff, 0xf5, 0xdc)],
    "death":    [(0x1a, 0x06, 0x26), (0x4b, 0x14, 0x70), (0x8a, 0x2f, 0xc4), (0xc2, 0x6b, 0xe8), (0xec, 0xb5, 0xff), (0xff, 0xf0, 0xff)],
    "holy":     [(0x8a, 0x6a, 0x20), (0xe0, 0xb8, 0x4a), (0xff, 0xe9, 0x8a), (0xff, 0xfb, 0xe0), (0xff, 0xff, 0xf4), (0xff, 0xff, 0xff)],
    "physical": [(0x2a, 0x2f, 0x38), (0x5c, 0x66, 0x73), (0x98, 0xa3, 0xb0), (0xcf, 0xd7, 0xe0), (0xf0, 0xf4, 0xf8), (0xff, 0xff, 0xff)],
}
GAMMA = {"gold": 1.0}   # đường cong sáng: >1 = thân vệt giữ màu, chỉ lõi sáng nhất mới tới trắng (gold giữ 1.0 như bản cũ)
KEEP_WARM = {"gold"}   # gold giữ nguyên tia lửa cam của bản gốc; các màu khác đổi cả tia lửa cho cùng tông
def ramp(t, pal):
    t = max(0.0, min(1.0, t)) * (len(pal) - 1)
    i = min(int(t), len(pal) - 2)
    f = t - i
    a, b = pal[i], pal[i + 1]
    return tuple(round(a[k] + (b[k] - a[k]) * f) for k in range(3))


def saturated(r, g, b, keep_warm=False):
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    return s > 0.15 and not (keep_warm and 0.03 <= h <= 0.15)


def recolor(im, name):
    if name == "mono":   # đen trắng: bỏ màu, giữ sáng tối (death)
        px = im.load()
        for y in range(im.size[1]):
            for x in range(im.size[0]):
                r, g, b, a = px[x, y]
                if a:
                    v = int(255 * (max(0.0, min(1.0, (0.299 * r + 0.587 * g + 0.114 * b) / 255.0)) ** 1.15))
                    px[x, y] = (v, v, v, a)
        return im
    pal, kw, gm = PALETTES[name], name in KEEP_WARM, GAMMA.get(name, 3.0)
    px = im.load()
    w, h = im.size
    ls = sorted(0.299 * px[x, y][0] + 0.587 * px[x, y][1] + 0.114 * px[x, y][2]
                for y in range(h) for x in range(w) if px[x, y][3] and saturated(*px[x, y][:3], keep_warm=kw))
    if not ls:
        return im
    lo, hi = ls[int(len(ls) * 0.02)], ls[int(len(ls) * 0.98)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and saturated(r, g, b, keep_warm=kw):
                px[x, y] = (*ramp(max(0.0, min(1.0, ((0.299 * r + 0.587 * g + 0.114 * b) - lo) / max(1, hi - lo))) ** gm * (1.0 if name == "gold" else 0.93), pal), a)
    return im


def art_center(frames, cell_w, cell_h):
    """Trọng tâm hình vẽ (theo độ đục alpha, gộp mọi frame, lấy mẫu mỗi 3 px): giống vfx_manager._art_center -> dùng làm "ax"/"ay" trong SHEETS."""
    s = sx = sy = 0.0
    for f in frames:
        px = f.getchannel("A").load()
        for y in range(0, cell_h, 3):
            for x in range(0, cell_w, 3):
                a = px[x, y]
                if a > 8:
                    s += a
                    sx += a * x
                    sy += a * y
    return (round(sx / s), round(sy / s)) if s > 0 else (cell_w // 2, cell_h // 2)


def bbox(f):
    return f.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()


def convert(src, out, prefix="px_", anchor="target", trim=0, trim_end=0, recolor_name=None, suffix="", scale=1.6, cols=0, art=True, name=None):
    """Đổi 1 hiệu ứng pixelfx (thư mục chứa <tên>.png + <tên>.json) thành sheet cho vfx_kit. Trả về dict thông số.
    anchor: target | pivot | gpivot | ground | art  (xem mô tả đầu file)."""
    jp = src if src.endswith(".json") else os.path.join(src, os.path.basename(src.rstrip("/\\")) + ".json")
    name = name or os.path.splitext(os.path.basename(jp))[0]
    j = json.load(open(jp, encoding="utf-8"))
    m = j["meta"]["pixelfx"]
    fw, fh = m["frameSize"]
    C, n = m["columns"], m["frames"]
    px, py = m["pivot"]
    im = Image.open(os.path.join(os.path.dirname(jp), os.path.splitext(os.path.basename(jp))[0] + ".png")).convert("RGBA")
    if recolor_name:
        im = recolor(im, recolor_name)
    frames = [im.crop(((i % C) * fw, (i // C) * fh, (i % C) * fw + fw, (i // C) * fh + fh)) for i in range(n)]
    frames = frames[trim:len(frames) - trim_end if trim_end else len(frames)]
    while len(frames) > 1 and bbox(frames[-1]) is None:
        frames.pop()
    if not frames:
        raise SystemExit("không còn frame nào sau khi cắt (--trim quá lớn)")

    def extents(ax, ay):
        dx = up = down = 0
        for f in frames:
            bb = bbox(f)
            if bb:
                dx, up, down = max(dx, abs(bb[0] - ax), abs(bb[2] - ax)), max(up, ay - bb[1]), max(down, bb[3] - ay)
        return dx, up, down

    B = 0
    if anchor == "art":                      # không dựng lại khung: giữ nguyên, chỉ đo trọng tâm hình vẽ
        W, H, place = fw, fh, (0, 0)
    elif anchor == "pivot":                  # pivot = tâm khung (đạn: đầu đạn; status: điểm gắn)
        W, H = 2 * max(px, fw - px), 2 * max(py, fh - py)
        place = (W // 2 - px, H // 2 - py)
    elif anchor in ("gpivot", "ground"):     # tâm ngang = điểm trúng; mép dưới khung = mặt đất (+B px đệm)
        ax = px
        if anchor == "ground":
            best, pts = -1, []
            for f in frames:
                d = f.load()
                p_ = [(x, y) for y in range(fh) for x in range(fw)
                      if d[x, y][3] > 150 and 0.299 * d[x, y][0] + 0.587 * d[x, y][1] + 0.114 * d[x, y][2] > 190]
                if len(p_) > best:
                    best, pts = len(p_), p_
            ax = round(sum(p_[0] for p_ in pts) / len(pts)) if pts else px
        dx, up, down = extents(ax, py)
        W, B = 2 * math.ceil(dx) + 2, max(0, math.ceil(down)) + 1
        H = math.ceil(up) + B + 1
        place = (W // 2 - ax, H - B - py)
    else:                                    # target: tâm = mục tiêu cách người đánh targets[0] px
        tg = (m.get("act") or {}).get("targets") or [0]
        ax, ay = px + tg[0], py - 19
        dx, up, down = extents(ax, ay)
        half = max(dx, up, down)
        W = H = 2 * math.ceil(half) + 2
        place = (W // 2 - ax, H // 2 - ay)

    cols = cols or (8 if len(frames) > 40 else 6)
    rows = math.ceil(len(frames) / cols)
    sheet = Image.new("RGBA", (W * cols, H * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        c.paste(f, place)
        sheet.paste(c, ((i % cols) * W, (i // cols) * H))
    sid = prefix + name.replace("-", "_") + suffix
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, sid + ".png"), optimize=True)
    r = {"id": sid, "count": len(frames), "cols": cols, "size": W, "h": H, "fps": float(m["fps"]), "loop": bool(m.get("loop")),
         "B": B, "anchor": anchor, "scale": scale, "dur": len(frames) / float(m["fps"])}
    if art and anchor in ("target", "art"):
        r["ax"], r["ay"] = art_center([sheet.crop(((i % cols) * W, (i // cols) * H, (i % cols) * W + W, (i // cols) * H + H)) for i in range(len(frames))], W, H)
    return r


def sheets_line(r):
    h = f', "h": {r["h"]}' if r["h"] != r["size"] else ""
    a = f', "ax": {r["ax"]}, "ay": {r["ay"]}' if "ax" in r else ""
    return f'\t"{r["id"]}": {{"count": {r["count"]}, "cols": {r["cols"]}, "size": {r["size"]}{h}, "fps": {r["fps"]}{a}}},'


def kinds_line(r):
    sid, size = r["id"], round(r["size"] * r["scale"])
    if r["anchor"] in ("gpivot", "ground"):
        off = round(14 + r["B"] * r["scale"])
        lay = f'{{"sheet": "{sid}", "size": {size}.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, {off})}}'
        return f'\t"{sid}": {{"impact": [{lay}]}},'
    if r["anchor"] == "pivot":
        return (f'\t"{sid}": {{\n\t\t"projectile": {{"type": "sheet", "sheet": "{sid}", "size": {size}.0, "speed": 700.0, "additive": false, "color": Color(1, 1, 1, 1)}},\n'
                f'\t\t"impact": [{{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true}}],\n\t}},')
    art = ', "anchor": "art"' if "ax" in r else ""
    return f'\t"{sid}": {{"impact": [{{"sheet": "{sid}", "size": {size}.0, "additive": false, "face_dir": true{art}}}]}},'


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src", help="thư mục chứa <tên>.png và <tên>.json của pixelfx (hoặc đường dẫn tới file .json)")
    ap.add_argument("--prefix", default="px_", help="tiền tố tên sheet/kind (ml_ melee, pj_ đạn, mv_ đòn giáng...)")
    ap.add_argument("--anchor", choices=["target", "pivot", "gpivot", "ground", "art"], default="target")
    ap.add_argument("--trim", type=int, default=0)
    ap.add_argument("--trim-end", type=int, default=0)
    ap.add_argument("--recolor", choices=sorted(PALETTES) + ["mono"], default=None, help="đổi màu theo bảng màu: " + ", ".join(sorted(PALETTES)) + ", mono (đen trắng)")
    ap.add_argument("--suffix", default="", help="hậu tố thêm vào tên sheet/id (vd _fire)")
    ap.add_argument("--scale", type=float, default=1.6)
    ap.add_argument("--cols", type=int, default=0, help="số cột của sheet mới (mặc định 6, hoặc 8 khi > 40 frame)")
    ap.add_argument("--no-art", action="store_true", help="không in anchor \"art\" / ax,ay")
    ap.add_argument("--out", default=".")
    a = ap.parse_args()
    r = convert(a.src, a.out, a.prefix, a.anchor, a.trim, a.trim_end, a.recolor, a.suffix, a.scale, a.cols, not a.no_art)
    print(f"Đã ghi {os.path.join(a.out, r['id'] + '.png')}  ({r['count']} frame, khung {r['size']}x{r['h']}, {r['cols']} cột, {'lặp' if r['loop'] else 'chạy 1 lần'})\n")
    print("# Dán vào SHEETS trong vfx_kit/vfx_defs.gd:")
    print(sheets_line(r) + "\n")
    print("# Dán vào KINDS:")
    print(kinds_line(r))


if __name__ == "__main__":
    main()
