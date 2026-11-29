# Map: phía server và liên kết với client

Từ 29/10/2026 toàn bộ phần map của client nằm trong `godot_client/map/` — đọc `godot_client/map/README.md` (cấu trúc, khoá sprite),
`EDITOR_GUIDE.md` (MapEditor), `LEVEL_FORMAT.md` (định dạng file level), `ASSET_GUIDE.md` (thêm asset mới).
Tài liệu này chỉ ghi phần **server**.

## Server (`tibia_py/map_files.py`)
- Khi `maps.py` import, nạp `tibia_py/map_data/<id>.json` (nếu có) đè lên map tự sinh: tường, cổng, đền, `theme`, `name`, `bg`, `w`, `h`.
  Map không có file giữ bản tự sinh; xoá file = quay về bản cũ. Cảnh báo in lúc khởi động (`maps.SPAWN_REPORT`).
- `decor` trong file chỉ là hình: server chuyển tiếp trong gói `map` (`net.map_pub`); client dùng thay cho decor tự sinh. Khoá sprite dạng
  `pixelcrawler/tree/oak_g4` (khoá cũ `pc/...`, `bt_1`... vẫn chạy nhờ `MapKeys`).
- **Map mới / thành phố mới** (`new: true`, id chưa có trong `maps.py`): server tạo map từ file. Điều kiện: `id` dạng `^[a-z][a-z0-9_]{0,31}$`, `w`/`h` trong 8–1000, `kind` = `hunt` hoặc `city` (lạ -> hunt), `rec` = [level thấp, cao]; thiếu `temple` -> giữa map. File sai chỉ bị bỏ qua và in cảnh báo `map_files:` lúc khởi động. Map mới không có quái cho tới khi khai báo trong `custom_spawns.json`; thành phố mới tự có NPC (Trang bị, Vật dụng, Potion, Dịch Chuyển, Hòm đồ, Nhà), là vùng an toàn và điểm hồi sinh; nhà chỉ có sau khi chạy `python -m tibia_py.gen_houses`.
- **`links`** (editor tự ghi cho cổng nằm ở rìa map): `{"to": <map đích>, "side": N|S|E|W}` = thêm cổng QUAY VỀ ở cạnh `side` của map đích (giữa cạnh, lệch sang bên nếu đã có cổng khác), bỏ qua nếu map đích đã có cổng về. Ô đến `tg` thiếu thì server tự tính theo cổng quay về; cổng của map khác trỏ vào map vừa sửa cũng được cập nhật `tg`.
- Server bỏ qua khoá lạ (`deco_set`, `wall_style`, ...) và nhận nguyên `theme` (kể cả theme tự thêm). Tường vẽ đè lên sàn/cửa/ô trước cửa nhà bị gỡ.
- Xuất map hiện có làm mốc: `python -m tibia_py.map_files export [id ...]` (không ghi id = tất cả) -> `tibia_py/map_data/`.
- Test: `tests/test_map_files.py`.

## Quy trình (tóm tắt)
Xuất từ server -> chép vào `godot_client/map/levels/` -> vẽ bằng MapEditor -> chép file lưu về `tibia_py/map_data/<id>.json` -> khởi động lại server.
`godot_client/map/levels/` hiện có sẵn 76 file = đúng bản tự sinh hiện tại của server (đã đối chiếu tường/cổng/đền/theme/tên); `tibia_py/map_data/` còn trống,
tức mọi map vẫn là bản tự sinh.

## Xuất bản web
`map/assets/custom/registry.json` (sổ theme/ảnh tự thêm) không phải resource nên phải có trong `include_filter` của preset Web (đã thêm vào
`export_presets.cfg`). Ảnh thì Godot tự xuất.