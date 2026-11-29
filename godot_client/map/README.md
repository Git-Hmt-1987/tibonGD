# Hệ thống Map (client)

Mọi thứ liên quan đến map nằm trong `res://map/`. Server (`tibia_py`) quyết định tường/cổng/va chạm; client chỉ vẽ.

```
map/
├─ README.md            <- bạn đang đọc
├─ ASSET_GUIDE.md       <- agent nhận asset mới: cách bóc tách, đặt tên, đăng ký
├─ EDITOR_GUIDE.md      <- hướng dẫn các tính năng MapEditor
├─ LEVEL_FORMAT.md      <- định dạng file level (.json) + quy trình đưa lên server
├─ core/                <- code vẽ map trong game (+ 2 file SINH TỰ ĐỘNG)
│   ├─ MapArt.gd          điểm vào: draw_ground / draw_sprite / gen_decor / tex / meta (+ wall_kit: kiểu tường nổi đang dùng)
│   ├─ MapFloor.gd        lớp nền: đường cuội tự nối + ô nền ảnh riêng (lưu theo đoạn trong decor `xfloor`)
│   ├─ MapArtDungeon.gd   tường nổi (12 kit: hầm ngục, đá ngoài trời, băng, nham thạch, đầm lầy, thảo nguyên, Lizard, nhà máy, bờ biển, rừng nấm) + theme của chúng
│   ├─ MapArtCave.gd      theme hang động: hầm mỏ, địa ngục, nghĩa địa, đất nguyền rủa
│   ├─ MapArtPC.gd        theme "grass" kiểu Pixel Crawler: nền hoà trộn, đường, rừng, nhà
│   ├─ MapArtThemes.gd    theme kiểu lát ô cũ: desert / sky / seabed
│   ├─ MapMeta.gd         [sinh tự động] kích thước + điểm chạm đất của mọi sprite
│   ├─ MapKeys.gd         [sinh tự động] bảng đổi khoá CŨ -> khoá mới (level/server cũ vẫn chạy)
│   └─ MapLoader.gd       (cũ, chưa dùng) import map.json vào TileMapLayer
├─ editor/              <- trình thiết kế map (chạy MapEditor.tscn, F6)
│   ├─ MapEditor.tscn / MapEditor.gd
│   ├─ MapCatalog.gd      danh mục Theme, Kiểu tường (tường nổi) và bảng chọn decor (quét thẳng từ ảnh)
│   └─ MapCustom.gd       ảnh người dùng tự thêm trong editor (decor, ô nền)
├─ assets/              <- TOÀN BỘ ảnh, chia theo bộ asset (pack) rồi theo loại
│   ├─ classic/           bộ cũ 64px (Outdoor/Cave/Beach)    pack.json
│   ├─ pixelcrawler/      Pixel Crawler 16px                  pack.json
│   ├─ seabed/            vật thể đáy biển (san hô, vỏ sò, xác tàu...) pack.json
│   └─ custom/            do người dùng thêm qua editor      pack.json + registry.json
├─ data/                <- nguồn dữ liệu cho tool (KHÔNG load lúc chạy game)
│   ├─ meta.json          meta mọi sprite   (tool sinh core/MapMeta.gd từ đây)
│   └─ aliases.json       khoá cũ -> mới    (tool sinh core/MapKeys.gd từ đây)
├─ levels/              <- file map đã thiết kế (<id>.json), id = key trong maps.py của server
└─ tools/
    ├─ map_assets.py      scan / check / build / tree
    └─ compact_levels.py  nén tường của file level (walls -> wb bitmap base64): thư mục levels/ và tibia_py/map_data/
```

## Khoá sprite (quan trọng)
Mỗi sprite có **khoá = đường dẫn tương đối trong `assets/` bỏ `.png`**:

`pixelcrawler/tree/oak_g4` -> `res://map/assets/pixelcrawler/tree/oak_g4.png`

Khoá dùng ở mọi nơi: theme, deco, level (`decor[].f`), registry. `MapArt.tex(khoá)` / `MapArt.meta(khoá)`.
Khoá cũ (`pc/oak_g4`, `bt_1`, `cu/abc`) vẫn dùng được: `MapKeys.canon()` tự đổi sang khoá mới.

## Loại (thư mục cấp 2)
| loại | nội dung | ghi chú |
|---|---|---|
| `ground` | ô nền lát kín | vuông |
| `water` | nước, dung nham | vuông |
| `wall` | ô tường lát kín | vuông |
| `atlas` | atlas nền do code ghép (Pixel Crawler) | không dùng như sprite rời |
| `tree` | cây | gốc chạm đất = giữa-đáy |
| `bush` | bụi | |
| `plant` | cỏ, hoa, nấm, dương xỉ | |
| `rock` | đá | |
| `prop` | vật dụng (thùng, đuốc, gốc cây, hàng rào...) | |
| `deco` | trang trí (xương, vỏ sò, lá rơi...) | |
| `house` | bộ phận nhà (tường, cửa, giường, mái) | MapArtPC ghép |
| `misc` | khác (bóng đổ...) | |

## Lệnh hay dùng
```
python map/tools/map_assets.py scan    # có ảnh mới: thêm meta + build
python map/tools/map_assets.py check   # kiểm lỗi toàn bộ asset/level/theme
python map/tools/map_assets.py tree    # thống kê
```
Mở editor: Godot -> mở `res://map/editor/MapEditor.tscn` -> F6. Xem `EDITOR_GUIDE.md`.

## Lịch sử
- 10/2026: tái cấu trúc. Trước đó ảnh nằm phẳng ở `res://sprites/map/` (tên `bt_1`, `tr_3`...) và `pc/`, `cu/`; level ở `res://maps/`; code rải ở thư mục gốc.
  Ảnh `dl_*` / `dp_*` (thử nghiệm Dream Land v1, không còn dùng) đã bỏ.
- 10/29/2026: thêm pack `seabed` (40 sprite đáy biển: plant/rock/prop/deco), theme `seabed`, deco `Rạn san hô` / `Xác tàu & cổ vật`, tường `Rạn san hô` / `Bụi san hô` / `Đá đáy biển` (nhóm "Biển" trong editor).

## Giai đoạn 4 (Pixel Crawler: hang động, vườn, nhà)
- `core/MapArtCave.gd`: theme `mine` / `hell` vẽ bằng bộ hang động Pixel Crawler (nền, vách đá, mảng đá/đất, decor tinh thể/than/nham thạch). Được `MapArt` ưu tiên trước `MapArtPC`.
- `core/MapArtPC.gd`: thêm vườn (`GARDEN_MAPS`, sprite `atlas/garden`, `atlas/blend_*`) và nhà (`house/*`, `draw_house`, `draw_roof`). Mái nhà mờ dần khi nhân vật bước vào (WorldView `_draw_house_roofs`).
- Sprite mới nằm trong `assets/pixelcrawler/{atlas,house,plant,prop,rock,deco,tree,misc}`; khoá cũ `pc/...` vẫn dùng được qua `data/aliases.json`.
- Lưu ý: bộ Craftpix (vườn, cottage) chưa xác minh giấy phép; kiểm tra trước khi phát hành.
- GĐ6–7: mái nhà mở khi nhân vật đứng sát ô cửa sổ (`MapArtPC.near_window`, `WINDOW_RANGE`); mọi nhà có cửa sổ ở cả tường trước và sau; mái chỉ phủ phần bên trong.
- GĐ8: đường cuội trước cửa mọi nhà (`atlas/blend_cobble`, `MapArtPC.in_apron`); nhà cho thành phố `desert` (hậu tố `_sand`) và `sky` (`_sky`): `house/{back,front,beam_l,beam_r}_{sand,sky}`; `MapArt.gen_decor` đặt `MapArtPC.house_theme` theo theme map thật. WorldView không còn chặn nhà theo theme.
