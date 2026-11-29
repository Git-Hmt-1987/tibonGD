# Hướng dẫn cho agent: bóc tách & đưa asset map mới vào dự án

Mục tiêu: nhận một gói ảnh (tileset, poster, sprite sheet...) -> cắt thành PNG rời -> đặt đúng thư mục/tên -> chạy tool -> dùng được trong game và MapEditor.
Đọc `README.md` (cấu trúc + khoá sprite) trước.

## 0. Quy trình tóm tắt
1. Xem ảnh nguồn, xác định **bộ asset (pack)** và **loại** từng ảnh. Đọc điều khoản (Terms/License) của pack.
2. Bóc tách -> PNG rời nền trong suốt (mục 3).
3. Đặt vào `res://map/assets/<pack>/<loại>/<tên>.png` (mục 1-2). Pack mới: tạo `pack.json` (mục 4).
4. `python map/tools/map_assets.py scan` -> tự thêm meta, sinh `MapMeta.gd`. Rồi `check` phải ra `0 lỗi`.
5. Đưa vào danh mục để chọn được trong editor (mục 6) và/hoặc theme (mục 7).
6. Mở Godot một lần để import ảnh (hoặc chạy `godot --headless --editor --quit --path .`), mở MapEditor kiểm tra bằng mắt.
7. Báo lại: số ảnh, pack, thư mục, chất lượng/điểm yếu (đừng giấu), điều khoản bản quyền.

## 1. Chọn bộ asset (pack) = thư mục cấp 1
- Mỗi **nguồn/phong cách** một pack, tên viết thường không dấu: `classic`, `pixelcrawler`, `tinyswords`... Không trộn 2 phong cách trong 1 pack.
- `custom/` dành riêng cho MapEditor (đừng tự đặt file vào đó, trừ khi hiểu `registry.json`).
- Sprite của pack đã có thì thêm vào pack đó; chỉ tạo pack mới khi nguồn/phong cách mới.

## 2. Chọn loại (thư mục cấp 2) và đặt tên
Loại hợp lệ: `ground water wall atlas tree bush plant rock prop deco house misc` (bảng ở README). Tool `check` báo lỗi nếu sai.
Tên file: **chữ thường, số, gạch dưới** (`^[a-z0-9_]+$`), mô tả được nội dung, đánh số biến thể: `oak_g4`, `rock_mid_2`, `grass_tuft_3`.
Cấp thư mục đúng 3: `<pack>/<loại>/<tên>.png`. Không thêm cấp con.
Ví dụ: cây sồi mùa thu -> `pixelcrawler/tree/oak_o4.png`; thùng gỗ -> `classic/prop/crate_1.png`.

## 3. Bóc tách ảnh (kinh nghiệm đã dùng)
- **Nền trong suốt** (alpha). Poster nền ô vuông/màu: khử nền theo màu (vd magenta `(r-g)>40 & (b-g)>40`) hoặc theo checker, rồi mở rộng 1px để bỏ viền màu.
- Tách từng sprite bằng **thành phần liên thông** (scipy `ndimage.label`, dilate 1-3px để gom nét rời); sprite chồng nhau theo cột thì cắt thêm theo hàng/cột trống.
- **Cắt sát viền** trong suốt (`getbbox`). Bỏ mảnh nhiễu (< ~40px), chữ chú thích, lưới, watermark.
- **Pixel art: chỉ dùng nearest-neighbor**, không làm mờ. Giảm màu (24-32) nếu ảnh nguồn bị nén JPEG; alpha cắt ngưỡng 128 để không viền mờ.
- Ô lát (`ground/water/wall`): cắt **vùng thuần**, không lẫn viền/bóng/phần trong suốt; kiểm tra lát kề nhau không lộ đường nối. Muốn đẹp hơn thì dùng 2x2 tile 16px lặp lại thành ô 32px.
- Atlas (`atlas`): ảnh ghép sẵn do code đọc (xem `MapArtPC.gd`). Đừng cắt nhỏ; chỉ thêm khi viết thêm code đọc nó.
- Ảnh phải xem lại bằng mắt (contact sheet có nhãn) trước khi chốt. Nói rõ nếu nguồn là poster/ảnh nén -> chất lượng giới hạn.

## 4. Kích thước & tỉ lệ (px_scale)
Game: 1 ô = 32px. Sprite vẽ ra = `meta (rộng, cao) x 0.5` (`MapArt.SCALE`). Mỗi pack có `pack.json`:
```json
{"name": "Pixel Crawler (Anokolisa)", "px_scale": 2, "native_px": 16, "source": "...", "license": "..."}
```
- **`px_scale`** = hệ số `meta / kích thước PNG`. Tool `scan` tính `meta = kích thước PNG x px_scale`.
- Pack **64px native** (tranh vẽ, tile 64px thu về 32px): để PNG nguyên, `px_scale: 1` -> hiển thị 0.5x.
- Pack **16px native** (pixel art, 1 tile 16px): để PNG nguyên kích thước gốc, `px_scale: 2` -> hiển thị đúng 1:1 (1 ô = 2 tile).
- Cây/props cao cỡ 2-4 ô, người chơi ~1 ô: nếu sprite quá to/nhỏ so với nhân vật, chỉnh PNG hoặc `px_scale`, đừng sửa code vẽ.
- Muốn một sprite riêng lệch kích thước: sửa tay giá trị trong `data/meta.json` rồi `build`.

## 5. Meta (điểm chạm đất)
`meta = [rộng, cao, gốc_x, gốc_y, viền_cắt]` (đơn vị đã x px_scale; vẽ nhân 0.5).
- `scan` tự tính **gốc** = giữa đáy phần có hình (x giữa bbox, y dòng opaque cuối) cho `tree bush plant rock prop deco house misc`; với `ground water wall atlas` gốc = giữa-đáy ảnh.
- Cây thân nghiêng / vật có "chân" lệch: sửa `gốc_x, gốc_y` trong `data/meta.json` cho đúng chỗ chạm đất rồi `python map/tools/map_assets.py build`.
- `viền_cắt` > 0 chỉ cho ô lát có viền lởm chởm cần bỏ khi lát (hiếm).
- Muốn tính lại meta của ảnh đã có: xoá khoá trong `meta.json` hoặc `scan --redo`.

## 6. Ảnh xuất hiện trong MapEditor thế nào
- **Decor** (cây, bụi, hoa, đá, vật dụng, trang trí, nhà): sau khi `map_assets.py scan` + `build` (sinh lại `core/MapMeta.gd`), mọi ảnh trong thư mục loại `tree bush plant rock prop deco house` **tự có trong bảng chọn decor** (lọc theo Loại và Gói). Không phải sửa `MapCatalog`.
- **Ô nền để lát**: ảnh vuông lặp kín, thêm bằng nút "+" ở mục *Ô lát* của editor (vào gói `custom`).
- **Tường nổi**: sinh bằng code (`core/MapArtDungeon.gd`, bảng `KITS` + hàm `pal`). Muốn thay hình bằng ảnh: đặt PNG 32x32 vào `res://map/assets/dungeon/<kit>/<tên>.png` (tên mảnh xem đầu file `MapArtDungeon.gd`). Muốn thêm kit mới: thêm vào `KITS`, `pal()` và `MapCatalog.wall_styles()`.
Luôn dùng **khoá mới đầy đủ** (`classic/rock/big_1`). Người dùng cuối thêm riêng qua nút "+" trong editor (không cần sửa code).

## 7. Theme nền mới
- Kiểu cũ (lát ô): thêm `case` trong `core/MapArtThemes.gd` (`floor/wall/out` = danh sách khoá ô lát, tint, tree/prop...). Thêm tên vào `MapCatalog.themes()`.
- Kiểu Pixel Crawler (nền hoà trộn): sửa `core/MapArtPC.gd` (chỉ khi thật sự cần). Hang động: `core/MapArtCave.gd`. Tường nổi: `core/MapArtDungeon.gd`.
- Theme server gửi qua `map.theme`; theme lạ -> `grass`.

## 8. Checklist trước khi báo xong
- [ ] PNG nền trong suốt, cắt sát, không viền màu thừa, đã xem bằng mắt
- [ ] Đúng `<pack>/<loại>/<tên>.png`, tên hợp lệ
- [ ] `pack.json` (px_scale, source, license) đúng
- [ ] `map_assets.py scan` rồi `check` = **0 lỗi**
- [ ] Ảnh hiện đúng trong bảng decor (đúng thư mục loại) hoặc theme đã thêm vào `MapCatalog.themes()`, và đã thử trong editor
- [ ] Ghi chú nguồn + bản quyền + điểm yếu chất lượng
- [ ] KHÔNG đổi tên/xoá khoá đang dùng (level và server giữ khoá trong `decor[].f`). Muốn đổi tên: thêm vào `data/aliases.json` (`"khoá_cũ": "khoá_mới"`) rồi `build`.
