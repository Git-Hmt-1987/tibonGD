#!/usr/bin/env python3
"""Công cụ cho sheet quái vật theo MẪU beetle5.PNG (cần Python 3 + Pillow, numpy):

  5 khung x 4 hướng, ô 48x48, ngăn cách 1 px trắng, lề 2 px, nền magenta (255,0,255).
  Hàng: 0 = xuống (S, nhìn về phía người xem), 1 = lên (N), 2 = phải (E), 3 = trái (W).
  Bảng màu: 6 sắc (beetle: xám 25/49/74/133/182/226), viền tối 1 px, sáng từ trên-trái.

Lệnh:
  check   <sheet>                          kiểm tra có đúng quy cách mẫu không, báo cáo bảng màu / từng ô
  recolor <sheet> --ramp fire --out f.png  đổi 6 sắc theo thuộc tính (fire ice energy poison earth death holy gold physical)
  clean   <ảnh AI> --out sheet.png [--palette beetle5.PNG | --ramp poison] [--fit 36] [--resample mode|area]
                                           chuẩn hóa ảnh do AI sinh: tách nền, cắt 5x4 ô, thu về cỡ mẫu, ép bảng màu, canh chân/giữa
Thêm --alpha để xuất bản nền trong suốt, ô liền nhau 240x192 (dùng cho Godot) thay vì bản mẫu có đường kẻ trắng.
"""
import argparse, sys
import numpy as np
from PIL import Image

COLS, ROWS, CELL, GAP, MARGIN = 5, 4, 48, 1, 2
KEY, LINE = (255, 0, 255), (255, 255, 255)
DIRS = ["xuống (S)", "lên (N)", "phải (E)", "trái (W)"]
RAMPS = {   # 6 mức tối -> sáng
    "fire":     [(0x2a, 0x08, 0x00), (0x6e, 0x14, 0x00), (0xb8, 0x32, 0x08), (0xee, 0x6a, 0x10), (0xff, 0xb0, 0x30), (0xff, 0xea, 0x9a)],
    "ice":      [(0x06, 0x1c, 0x30), (0x0e, 0x48, 0x70), (0x2a, 0x88, 0xb8), (0x62, 0xc0, 0xe0), (0xa8, 0xe6, 0xf6), (0xe8, 0xfb, 0xff)],
    "energy":   [(0x10, 0x0c, 0x38), (0x2c, 0x24, 0x88), (0x50, 0x5c, 0xd8), (0x7a, 0xa8, 0xff), (0xc4, 0xe0, 0xff), (0xff, 0xf8, 0xb0)],
    "poison":   [(0x08, 0x24, 0x0a), (0x1a, 0x52, 0x14), (0x3c, 0x94, 0x24), (0x70, 0xd0, 0x3c), (0xb4, 0xf0, 0x7a), (0xea, 0xff, 0xc4)],
    "earth":    [(0x22, 0x14, 0x08), (0x48, 0x2c, 0x12), (0x7a, 0x52, 0x20), (0xb0, 0x80, 0x3a), (0xd8, 0xb4, 0x6c), (0xf4, 0xe0, 0xb0)],
    "death":    [(0x12, 0x04, 0x1c), (0x34, 0x0c, 0x52), (0x66, 0x22, 0x98), (0x9a, 0x4a, 0xc8), (0xc8, 0x88, 0xe8), (0xf0, 0xd0, 0xff)],
    "holy":     [(0x5a, 0x44, 0x10), (0xa8, 0x84, 0x28), (0xe0, 0xb8, 0x48), (0xff, 0xe0, 0x80), (0xff, 0xf4, 0xc0), (0xff, 0xff, 0xf4)],
    "gold":     [(0x3a, 0x1c, 0x00), (0x7a, 0x44, 0x00), (0xc0, 0x80, 0x08), (0xf0, 0xc0, 0x20), (0xff, 0xe4, 0x6a), (0xff, 0xf8, 0xc0)],
    "physical": [(0x14, 0x18, 0x20), (0x34, 0x3c, 0x48), (0x62, 0x6e, 0x7c), (0x98, 0xa4, 0xb2), (0xc8, 0xd2, 0xdc), (0xf0, 0xf4, 0xf8)],
}


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def cell_box(col, row):
    x = MARGIN + col * (CELL + GAP)
    y = MARGIN + row * (CELL + GAP)
    return x, y, x + CELL, y + CELL


def load_sheet(path):
    """Đọc sheet mẫu -> mảng RGBA (24,0): key/đường kẻ thành trong suốt) kích thước 240x192, ô liền nhau."""
    im = Image.open(path).convert("RGB")
    a = np.array(im)
    out = np.zeros((ROWS * CELL, COLS * CELL, 4), np.uint8)
    for r in range(ROWS):
        for c in range(COLS):
            x0, y0, x1, y1 = cell_box(c, r)
            cell = a[y0:y1, x0:x1]
            iskey = (cell == np.array(KEY)).all(axis=2) | (cell == np.array(LINE)).all(axis=2)
            blk = np.zeros((CELL, CELL, 4), np.uint8)
            blk[..., :3] = cell
            blk[..., 3] = np.where(iskey, 0, 255)
            out[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = blk
    return out


def to_template(alpha_sheet):
    """Mảng 240x192 RGBA -> ảnh bố cục mẫu (nền magenta + đường kẻ trắng)."""
    W = MARGIN + COLS * CELL + (COLS - 1) * GAP + MARGIN - 1
    H = MARGIN + ROWS * CELL + (ROWS - 1) * GAP + MARGIN - 1
    im = Image.new("RGB", (W + 1, H + 1), LINE)
    for r in range(ROWS):
        for c in range(COLS):
            x0, y0, _, _ = cell_box(c, r)
            blk = Image.new("RGB", (CELL, CELL), KEY)
            src = Image.fromarray(alpha_sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL], "RGBA")
            blk.paste(src.convert("RGB"), (0, 0), src.getchannel("A"))
            im.paste(blk, (x0, y0))
    return im


def save(alpha_sheet, out, alpha):
    if alpha:
        Image.fromarray(alpha_sheet, "RGBA").save(out)
    else:
        to_template(alpha_sheet).save(out)
    print("Đã ghi", out, "(nền trong suốt, ô liền nhau)" if alpha else "(bố cục mẫu: nền magenta + đường kẻ trắng)")


def palette_of(sheet):
    cols = {}
    flat = sheet.reshape(-1, 4)
    for px in flat[flat[:, 3] > 0][:, :3]:
        cols[tuple(int(v) for v in px)] = cols.get(tuple(int(v) for v in px), 0) + 1
    return sorted(cols, key=lum), cols


# ---------------------------------------------------------------- check
def cmd_check(a):
    im = Image.open(a.sheet)
    print(f"Kích thước: {im.size}  (mẫu beetle5: 248x199)  chế độ {im.mode}")
    rgb = np.array(im.convert("RGB"))
    ok = True
    for r in range(ROWS):
        for c in range(COLS):
            x0, y0, x1, y1 = cell_box(c, r)
            if x1 > rgb.shape[1] or y1 > rgb.shape[0]:
                ok = False
    if not ok:
        print("KHÔNG khớp: ảnh nhỏ hơn bố cục 5x4 ô 48x48. Dùng lệnh `clean` để chuẩn hóa.")
        return 1
    sheet = load_sheet(a.sheet)
    pal, cnt = palette_of(sheet)
    print(f"Bảng màu ({len(pal)} sắc, không tính nền): " + " ".join("#%02x%02x%02x" % c for c in pal))
    print("Nền: magenta" if (rgb[MARGIN, MARGIN] == KEY).all() else "Cảnh báo: góc ô đầu không phải magenta (255,0,255)")
    for r in range(ROWS):
        row = []
        for c in range(COLS):
            blk = sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL, 3] > 0
            ys, xs = np.where(blk)
            row.append(f"{xs.min()}-{xs.max()}x{ys.min()}-{ys.max()}" if len(xs) else "TRỐNG")
        print(f"  hàng {r} {DIRS[r]:10}: " + "  ".join(row))
    return 0


# ---------------------------------------------------------------- recolor
def cmd_recolor(a):
    sheet = load_sheet(a.sheet)
    pal, _ = palette_of(sheet)
    ramp = RAMPS[a.ramp]
    if len(pal) > len(ramp):
        sys.exit(f"Sheet có {len(pal)} sắc, nhiều hơn bảng màu {len(ramp)} sắc: dùng sheet có ít sắc hơn hoặc thêm sắc vào RAMPS.")
    # ánh xạ theo thứ hạng sáng; nếu ít sắc hơn 6 thì lấy đều trên dải
    idx = [round(i * (len(ramp) - 1) / max(1, len(pal) - 1)) for i in range(len(pal))] if len(pal) < len(ramp) else list(range(len(pal)))
    mp = {pal[i]: ramp[idx[i]] for i in range(len(pal))}
    out = sheet.copy()
    for src, dst in mp.items():
        m = (sheet[..., :3] == np.array(src)).all(axis=2) & (sheet[..., 3] > 0)
        out[m, :3] = dst
    save(out, a.out, a.alpha)
    return 0


# ---------------------------------------------------------------- clean
def kmeans1d(v, k, iters=40):
    """K-means 1 chiều (độ sáng) khởi tạo theo phân vị -> k tâm đã sắp tăng dần."""
    c = np.quantile(v, (np.arange(k) + 0.5) / k)
    for _ in range(iters):
        idx = np.abs(v[:, None] - c[None, :]).argmin(1)
        for j in range(k):
            if (idx == j).any():
                c[j] = v[idx == j].mean()
        c.sort()
    return c


def blur(a, sigma):
    r = max(1, int(round(sigma * 3)))
    k = np.exp(-(np.arange(-r, r + 1) ** 2) / (2 * sigma * sigma)); k /= k.sum()
    p = np.pad(a, ((r, r), (0, 0)), mode="edge")
    a = sum(k[i] * p[i:i + a.shape[0]] for i in range(2 * r + 1))
    p = np.pad(a, ((0, 0), (r, r)), mode="edge")
    return sum(k[i] * p[:, i:i + a.shape[1]] for i in range(2 * r + 1))


def drop_debris(mask, frac):
    """Bỏ các mảng rời nhỏ hơn `frac` x mảng lớn nhất (bụi do AI sinh ra); giữ mọi mảng còn lại (vd tay rời thân)."""
    if frac <= 0 or not mask.any():
        return mask
    H, W = mask.shape
    lab = np.zeros((H, W), np.int32); sizes = [0]
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n = len(sizes); lab[y0, x0] = n; stack = [(y0, x0)]; cnt = 0
        while stack:
            y, x = stack.pop(); cnt += 1
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = n; stack.append((ny, nx))
        sizes.append(cnt)
    keep = np.array([False] + [s >= frac * max(sizes) for s in sizes[1:]])
    return keep[lab]


def add_accents(P, cols, m, min_frac, min_dist=60.0):
    """Median-cut chia theo diện tích nên bỏ sót cụm màu NHỎ nhưng nổi bật (mắt đỏ, đá quý, lửa). Thêm tối đa m màu nhấn:
    gom điểm ảnh vào ô màu thô (16 mức/kênh), chọn ô đủ lớn (>= min_frac tổng điểm) cách xa nhất bảng màu hiện có (>= min_dist trong RGB)."""
    if m <= 0:
        return P
    cols = cols.astype(float); b = (cols // 16).astype(int)
    key = b[:, 0] * 256 + b[:, 1] * 16 + b[:, 2]
    uk, inv, cnt = np.unique(key, return_inverse=True, return_counts=True)
    means = np.zeros((len(uk), 3)); np.add.at(means, inv, cols); means /= cnt[:, None]
    for _ in range(m):
        d = np.sqrt(((means[:, None, :] - P[None]) ** 2).sum(2)).min(1)
        score = np.where((cnt >= min_frac * len(cols)) & (d >= min_dist), d * np.sqrt(cnt), 0)
        j = int(score.argmax())
        if score[j] <= 0:
            break
        P = np.vstack([P, means[j]])
    return P


def label_pixels(vals, mask, centers, rgb=False):
    """Nhãn gần nhất (chỉ số tâm/màu) cho các điểm trong `mask`; chia khúc để sheet lớn không tốn RAM. -> mảng int16 cùng cỡ mask."""
    out = np.zeros(mask.shape, np.int16)
    ys, xs = np.nonzero(mask)
    for i in range(0, len(ys), 200000):
        y, x = ys[i:i + 200000], xs[i:i + 200000]
        v = vals[y, x]
        d = ((v[:, None, :] - centers[None]) ** 2).sum(2) if rgb else np.abs(v[:, None] - centers[None, :])
        out[y, x] = d.argmin(1)
    return out


def cmd_clean(a):
    """Chuẩn hóa ảnh AI (v2, 11/2026). Sửa các lỗi của bản đầu:
      * ép màu theo ĐỘ SÁNG (k-means chung cả sheet) thay vì khoảng cách RGB: ảnh xanh lá ép vào bảng xám không còn bị tối đen, mất xương/sọ;
      * tách nền mềm + khử lem magenta ở rìa (không còn viền tím/xanh lạ);
      * thu nhỏ kiểu `mode` (chọn mức sáng chiếm nhiều nhất trong từng ô, thiên về mức tối): giữ viền, hốc mắt, khe xương sắc nét như pixel-art vẽ tay;
      * bỏ bụi rời, viền ngoài 1 px tối như mẫu."""
    src = np.array(Image.open(a.src).convert("RGBA")).astype(np.float32)
    if not a.bg and (src[..., 3] == 0).mean() > 0.02 and (src[..., 3] < 255).any():
        alpha, fg = src[..., 3] / 255.0, src[..., :3]       # PNG có kênh alpha thật (vd từ rig_bake.py): dùng luôn, không đoán nền
    else:
        arr = src[..., :3]
        if a.bg:
            h = a.bg.lstrip("#")
            bg = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
        else:
            bg = np.median(np.concatenate([arr[0], arr[-1], arr[:, 0], arr[:, -1]]), axis=0)     # trung vị cả 4 cạnh
        dist = np.abs(arr - bg).sum(axis=2)
        lo, hi = a.tol * 2 / 3, a.tol * 7 / 3
        alpha = np.clip((dist - lo) / (hi - lo), 0, 1)
        fg = np.clip((arr - (1 - alpha[..., None]) * bg) / np.maximum(alpha[..., None], 1e-3), 0, 255)   # bỏ màu nền lẫn ở rìa
    hard = alpha > 0.5
    H, W = hard.shape
    cw, ch = W / COLS, H / ROWS
    # 1) cắt theo lưới chia đều, bỏ bụi, đo bbox từng khung
    bbox = {}
    for r in range(ROWS):
        for c in range(COLS):
            x0, x1, y0, y1 = int(round(c * cw)), int(round((c + 1) * cw)), int(round(r * ch)), int(round((r + 1) * ch))
            m = drop_debris(hard[y0:y1, x0:x1], a.debris)
            hard[y0:y1, x0:x1] = m
            ys, xs = np.where(m)
            if len(xs):
                bbox[(c, r)] = (x0 + xs.min(), x0 + xs.max() + 1, y0 + ys.min(), y0 + ys.max() + 1)
    if not bbox:
        sys.exit("Không tìm thấy nội dung (kiểm tra --bg / --tol).")
    big = max(max(b[1] - b[0], b[3] - b[2]) for b in bbox.values())
    if a.align == "canvas":
        # giữ nguyên vị trí đã dựng: gốc (giữa-đáy ô nguồn, cách đáy --ground-margin px) -> (giữa ô, cách đáy ô --base px). Hệ số thu nhỏ tự vừa ô.
        gxy = {k: (k[0] * cw + cw / 2.0, (k[1] + 1) * ch - a.ground_margin) for k in bbox}
        up = max(gxy[k][1] - b[2] for k, b in bbox.items()); half = max(max(abs(b[0] - gxy[k][0]), abs(b[1] - gxy[k][0])) for k, b in bbox.items())
        s = min((CELL - a.base - 1) / max(up, 1.0), (CELL / 2.0 - 1) / max(half, 1.0))
        if a.fit > 0:
            s = min(s, a.fit / big)
    else:
        s = a.fit / big        # một hệ số thu nhỏ chung: mọi khung cùng tỉ lệ
    # 2) bảng màu: theo mẫu (--palette), bảng thuộc tính (--ramp) hoặc N sắc lấy từ chính ảnh (giữ tông gốc)
    L = (0.299 * fg[..., 0] + 0.587 * fg[..., 1] + 0.114 * fg[..., 2]).astype(np.float32)
    if a.palette:
        pal = np.array(palette_of(load_sheet(a.palette))[0], float)
    elif a.ramp:
        pal = np.array(RAMPS[a.ramp], float)
    else:
        pal = None
    color_quant = a.quant == "color" and pal is None
    lvq = None
    if color_quant:       # con nhiều tông màu (rồng tím + sừng kem + mắt đỏ...): rút về N màu THẬT thay vì N mức sáng cùng 1 tông
        if a.resample != "mode":
            sys.exit("--quant color chỉ dùng với --resample mode")
        px8 = fg[hard].astype(np.uint8)
        if a.qweight != "area":      # mắt đỏ, sừng kem... chiếm ít điểm nhưng quan trọng: giảm trọng số vùng rộng để chúng vẫn có màu riêng
            code = (px8[:, 0].astype(np.int64) << 16) | (px8[:, 1].astype(np.int64) << 8) | px8[:, 2]
            uc, cnt = np.unique(code, return_counts=True)
            reps = np.ones(len(uc), int) if a.qweight == "unique" else np.maximum(1, np.round(np.sqrt(cnt)).astype(int))
            uc = np.repeat(uc, reps)
            px8 = np.stack([(uc >> 16) & 255, (uc >> 8) & 255, uc & 255], axis=1).astype(np.uint8)
        m_acc = max(0, min(a.accent, a.colors - 2))
        q = Image.fromarray(px8.reshape(-1, 1, 3)).quantize(colors=a.colors - m_acc, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        P = np.array(q.getpalette()[:3 * len(q.getcolors())], float).reshape(-1, 3)
        P = add_accents(P, fg[hard], m_acc, a.accent_px)
        pal = P[np.argsort(0.299 * P[:, 0] + 0.587 * P[:, 1] + 0.114 * P[:, 2])]      # sắp theo độ sáng: chỉ số thấp = tối (viền, w_dark dùng đúng)
        lvq = label_pixels(fg, hard, pal, rgb=True)
    shade = len(pal) if pal is not None else a.colors
    cent = None if color_quant else kmeans1d(L[hard], shade)       # chung cả sheet: 20 khung dùng cùng ngưỡng, không nhấp nháy
    if a.resample == "mode":
        lv = lvq if color_quant else label_pixels(L, hard, cent)
        w_dark = 1.0 + a.dark * (shade - 1 - np.arange(shade)) / max(1, shade - 1)     # mức tối được cộng điểm: giữ viền, mắt, khe xương
    placed = {}
    for (c, r), (bx0, bx1, by0, by1) in bbox.items():
        nw, nh = max(1, round((bx1 - bx0) * s)), max(1, round((by1 - by0) * s))
        if a.resample == "mode":
            xe, ye = np.linspace(bx0, bx1, nw + 1), np.linspace(by0, by1, nh + 1)
            lvf = np.zeros((nh, nw), int); op = np.zeros((nh, nw), bool)
            for j in range(nh):
                ya = int(np.floor(ye[j])); yb = max(int(np.ceil(ye[j + 1])), ya + 1)
                for i in range(nw):
                    xa = int(np.floor(xe[i])); xb = max(int(np.ceil(xe[i + 1])), xa + 1)
                    hm = hard[ya:yb, xa:xb]
                    if hm.mean() < 0.5:
                        continue
                    lvf[j, i] = (np.bincount(lv[ya:yb, xa:xb][hm], minlength=shade) * w_dark).argmax(); op[j, i] = True
            lvl_img, lum_img = lvf, None
        else:     # area / lanczos: thu nhỏ trung bình rồi (tùy chọn) làm nét độ sáng
            pm = np.dstack([L[by0:by1, bx0:bx1] * alpha[by0:by1, bx0:bx1], alpha[by0:by1, bx0:bx1]]).astype(np.float32)
            ch2 = [np.array(Image.fromarray(pm[..., i], mode="F").resize((nw, nh), Image.BOX if a.resample == "area" else Image.LANCZOS)) for i in range(2)]
            ar = ch2[1]; op = ar >= 0.5
            lum_img = np.where(ar > 1e-3, ch2[0] / np.maximum(ar, 1e-3), 0)
            lvl_img = None
        placed[(c, r)] = (lvl_img, lum_img, op, (bx0 + bx1) / 2 * s - c * cw * s, by1 * s, bx0, by0)
    # 3) canh theo hàng: giữ nhịp nhún giữa các khung, chân cách đáy `base` px
    LV = np.zeros((ROWS * CELL, COLS * CELL), int); LM = np.zeros((ROWS * CELL, COLS * CELL)); OP = np.zeros((ROWS * CELL, COLS * CELL), bool)
    for r in range(ROWS):
        items = [(k, v) for k, v in placed.items() if k[1] == r]
        if not items:
            continue
        cx = np.mean([v[3] for _, v in items]); bottom = max(v[4] for _, v in items)
        for (c, _), (lvl_img, lum_img, op, mx, my, bx0, by0) in items:
            h, w = op.shape
            if a.align == "canvas":
                gx, gy = gxy[(c, r)]
                ox = int(round(CELL / 2.0 + (bx0 - gx) * s)); oy = int(round(CELL - a.base + (by0 - gy) * s))
            else:
                ox = int(round(CELL / 2 + (mx - cx) - w / 2)); oy = int(round(CELL - a.base + (my - bottom) - h))
            ox, oy = max(0, min(CELL - w, ox)), max(0, min(CELL - h, oy))
            ys, xs = slice(r * CELL + oy, r * CELL + oy + h), slice(c * CELL + ox, c * CELL + ox + w)
            OP[ys, xs] |= op
            if lvl_img is not None:
                LV[ys, xs] = np.where(op, lvl_img, LV[ys, xs])
            else:
                LM[ys, xs] = np.where(op, lum_img, LM[ys, xs])
    if a.resample != "mode":
        if a.sharpen > 0:
            m = OP.astype(float)
            LM = np.where(OP, LM + a.sharpen * (LM - blur(LM * m, 0.9) / np.maximum(blur(m, 0.9), 1e-3)), LM)
        LV = np.abs(LM[..., None] - cent[None, None, :]).argmin(-1)
    # 4) viền ngoài tối 1 px như mẫu
    if a.outline != "none":
        pad = np.pad(OP, 1)
        edge = OP & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        LV = np.where(edge, np.minimum(LV, 0 if a.outline == "dark" else 1), LV)
    # 5) tô màu theo mức sáng
    if pal is None:
        lvs = label_pixels(L, hard, cent)
        pal = np.array([np.median(fg[hard & (lvs == j)], axis=0) if (hard & (lvs == j)).any() else [cent[j]] * 3 for j in range(shade)])
    out = np.zeros((ROWS * CELL, COLS * CELL, 4), np.uint8)
    out[..., :3] = np.where(OP[..., None], pal[LV], 0).astype(np.uint8)
    out[..., 3] = np.where(OP, 255, 0)
    save(out, a.out, a.alpha)
    fit_txt = f"tự vừa ô {CELL}px" if a.align == "canvas" else f"cỡ lớn nhất {big}px -> {a.fit}px"
    print(f"Hệ số thu nhỏ {s:.3f} ({fit_txt}), {shade} {'màu' if color_quant else 'mức sáng'}, thu nhỏ kiểu {a.resample}. "
          "Chạy `check`, rồi xem bằng mắt: AI hay sai ở hướng nhìn và nhịp các khung.")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("check"); c.add_argument("sheet"); c.add_argument("--cell", type=int); c.set_defaults(f=cmd_check)
    r = sub.add_parser("recolor"); r.add_argument("sheet"); r.add_argument("--ramp", required=True, choices=sorted(RAMPS)); r.add_argument("--out", required=True); r.add_argument("--alpha", action="store_true"); r.add_argument("--cell", type=int); r.set_defaults(f=cmd_recolor)
    k = sub.add_parser("clean"); k.add_argument("src"); k.add_argument("--out", required=True); k.add_argument("--alpha", action="store_true")
    k.add_argument("--palette", help="sheet mẫu để lấy bảng màu (vd layout_mau/beetle_physical.png): ép theo ĐỘ SÁNG vào các sắc của sheet đó")
    k.add_argument("--ramp", choices=sorted(RAMPS), help="dùng thẳng bảng 6 sắc theo thuộc tính (fire ice ... poison) thay vì --palette")
    k.add_argument("--colors", type=int, default=6, help="số mức sáng khi KHÔNG dùng --palette/--ramp (giữ tông màu gốc của ảnh)")
    k.add_argument("--bg", help="màu nền #rrggbb (mặc định: trung vị 4 cạnh ảnh)"); k.add_argument("--tol", type=int, default=60, help="ngưỡng tách nền (tăng nếu còn viền nền, giảm nếu mất rìa)")
    k.add_argument("--fit", type=int, default=36, help="cạnh lớn nhất của con vật sau khi thu về (mẫu beetle: ~28-34 px; người/xương: 36-40 để còn rõ mặt)"); k.add_argument("--base", type=int, default=6, help="chân cách đáy ô bao nhiêu px")
    k.add_argument("--resample", choices=["mode", "area", "lanczos"], default="mode", help="cách thu nhỏ: mode (mặc định, sắc nét, giữ viền/mắt) | area (mượt) | lanczos")
    k.add_argument("--smooth", action="store_true", help="tương đương --resample area (giữ cho tương thích bản cũ)")
    k.add_argument("--dark", type=float, default=0.35, help="[mode] thiên về mức tối 0..1: cao hơn = viền/khe xương đậm hơn")
    k.add_argument("--sharpen", type=float, default=0.8, help="[area/lanczos] độ làm nét độ sáng")
    k.add_argument("--outline", choices=["soft", "dark", "none"], default="soft", help="viền ngoài: soft = tối nhất hoặc kế tối, dark = luôn mức tối nhất, none")
    k.add_argument("--quant", choices=["lum", "color"], default="lum", help="lum: N mức sáng (1 tông, hợp mẫu beetle) | color: N màu thật bằng median-cut (con nhiều tông: rồng, ma...), kèm --colors 12..16")
    k.add_argument("--accent", type=int, default=3, help="[--quant color] số màu nhấn tối đa dành cho cụm màu nhỏ nhưng nổi bật (mắt, đá, lửa)")
    k.add_argument("--accent-px", type=float, default=0.0005, help="[--quant color] cụm màu nhấn phải chiếm ít nhất tỉ lệ này tổng điểm ảnh (mặc định 0.05%)")
    k.add_argument("--grid", help="lưới nguồn CỘTxHÀNG (mặc định 5x4); atlas game nhiều hàng dùng vd 5x13")
    k.add_argument("--align", choices=["row", "canvas"], default="row", help="row: canh lại theo từng hàng (mẫu beetle) | canvas: giữ đúng vị trí đã dựng quanh mặt đất (atlas game, không nhảy khi đổi trạng thái)")
    k.add_argument("--ground-margin", type=float, default=12, help="[--align canvas] mặt đất cách đáy ô NGUỒN bao nhiêu px")
    k.add_argument("--qweight", choices=["area", "sqrt", "unique"], default="sqrt", help="[--quant color] trọng số khi chọn màu: area = theo diện tích, unique = mỗi màu 1 phiếu (giữ chi tiết nhỏ như mắt), sqrt = trung gian")
    k.add_argument("--cell", type=int, help="cạnh ô đầu ra (mặc định 48 như mẫu beetle; con lớn dùng 64/96/128, nhớ chỉnh --fit/--base)")
    k.add_argument("--debris", type=float, default=0.01, help="bỏ mảng rời nhỏ hơn tỉ lệ này so với mảng lớn nhất trong ô (0 = giữ hết)")
    k.set_defaults(f=cmd_clean)
    a = ap.parse_args()
    if getattr(a, "cell", None):
        globals()["CELL"] = a.cell
    if getattr(a, "grid", None):
        cc, rr = a.grid.lower().split("x")
        globals()["COLS"], globals()["ROWS"] = int(cc), int(rr)
    if getattr(a, "smooth", False) and getattr(a, "resample", "mode") == "mode":
        a.resample = "area"
    sys.exit(a.f(a))


if __name__ == "__main__":
    main()
