# Định dạng level & quy trình tự thiết kế map

1. **Xuất map hiện có** (server): `python -m tibia_py.map_files export city rat` -> `tibia_py/map_data/city.json`, `rat.json`
   (không ghi id = xuất tất cả). File có tường gốc, cổng (`to`, `tg`), đền và khung nhà (cam) làm mốc.
2. Chép file vào `godot_client/map/levels/`. Mở `map/editor/MapEditor.tscn` (F6) -> **Mở** -> vẽ -> **Lưu (Ctrl+S)**.
3. Chép file vừa lưu về `tibia_py/map_data/<id>.json` rồi **khởi động lại server**. Map nào có file thì dùng file,
   map không có file giữ nguyên bản tự sinh. Xoá file = quay về bản cũ. Cảnh báo (nếu có) in lúc server khởi động.

## Định dạng
```json
{"format":1,"id":"city","name":"Dream Land","theme":"grass","w":64,"h":64,"temple":[32,32],
 "gates":[{"x":32,"y":0,"to":"rat","tg":[32,62]}],
 "wb":"AAAA//8A...",
 "wall_style":"kit_stonewall",
 "decor":[{"k":"xfloor","f":"cobble","x":0,"y":0,"r":"22:1-27;23:1,27","ph":0},
          {"k":"xtree","x":12,"y":9,"f":"pixelcrawler/tree/oak_g4","ph":3},
          {"k":"xdel","x":20,"y":14,"f":"pixelcrawler/bush/bush0g","ph":0},
          {"k":"xwall","x":0,"y":0,"f":"stonewall","ph":0}],
 "houses":[...], "bg":[0.16,0.28,0.16], "kind":"city"}
```
- `wb`: **tường dạng bitmap**: `w*h` bit, bit thứ `i` = ô (cột `i % w`, hàng `i // w`), bit thấp của mỗi byte trước, rồi base64. Map 72x64 chỉ khoảng 0,8 KB (danh sách cũ khoảng 25 KB). Ô tường = chặn đường (server dùng làm va chạm); không gồm tường nhà.
  Định dạng cũ `walls: [[x,y],...]` vẫn đọc được (server, editor, client). Đổi file cũ sang `wb` hàng loạt: `python map/tools/compact_levels.py <thư mục>` (tự kiểm tra giải mã khớp 100%).
- `gates`: `to` = id map đích, `tg` = ô người chơi xuất hiện ở map đích (thiếu `tg` thì server tính theo cổng quay về).
  Cổng của map khác trỏ vào map bạn sửa sẽ được server cập nhật `tg` theo cổng mới nếu map đích có cổng quay lại.
- `wall_style`: `"kit_<id>"` = tường nổi (`dungeon`, `dungeon_crypt`, `dungeon_ember`, `stonewall`, `icewall`, `lavawall`); `"none"` hoặc thiếu = tường theo theme.
- `decor`: **chỉ lưu phần bạn thiết kế**; cây/vật tự rải do game sinh theo theme và tường. Server chuyển tiếp nguyên vẹn trong gói `map`; `f` = khoá sprite (xem `map/README.md`). Các loại mục (`k`):
  | `k` | ý nghĩa |
  |---|---|
  | `xfloor` | **lớp nền**: 1 mục cho mỗi loại lát. `f` = `cobble` (đường cuội tự nối) hoặc khoá sprite ô nền; `r` = các ô theo hàng: `"hàng:x đầu-x cuối,x đơn;hàng:..."` |
  | `xtree`, `xprop` | cây / vật bạn **thêm** vào decor tự sinh (`x`,`y`,`f`) |
  | `xdel` | ô bạn **xoá** decor tự sinh (game bỏ vật ở đúng ô đó) |
  | `xwall` | đánh dấu kiểu tường nổi cho client (`f` = id kit); server chỉ chuyển tiếp |
  File cũ vẫn đọc được: `tree`/`prop` (decor đầy đủ, dùng nguyên), `path`/`ground` (từng ô lát, tự đổi sang lớp nền khi lưu). Không có `decor` thì client tự sinh hết.
- `houses`: chỉ để làm mốc trong editor (nhà do `house_data` quyết định). Tường vẽ đè lên sàn/cửa/ô trước cửa nhà sẽ bị server gỡ.
- Server dùng tường (`wb`/`walls`), `gates`, `temple`, `theme`, `name`, `bg`, `w`, `h` và chuyển tiếp `decor`. Các field khác (`bg`, `kind`...) editor giữ nguyên khi lưu. Quái dựng lại tự động theo tường mới.

## Thêm MAP MỚI / THÀNH PHỐ MỚI (không cần sửa `maps.py`)
1. **Editor -> Map mới**: nhập `id` (chữ thường, không dấu, vd `town2`, `field2`), tên, rộng, cao, **Loại** (Map săn / Thành phố), level gợi ý. File lưu có `"new": true`, `kind`, `rec`.
   Hoặc **mở một map có sẵn, đổi ô `id` rồi Lưu** = tạo bản sao thành map mới (tự đặt `new: true`). Cách này tiện để lấy thành phố cũ làm mẫu.
2. **Vẽ**: tường, nền, decor, đền; công cụ **Cổng**: nhập map đích. Để **"Tự tính ô đến"** bật thì server tự lấy ô ngay trong cổng quay về của map đích.
3. **Cổng hai chiều**: khi lưu, editor tự ghi `links` cho mỗi cổng nằm trên **rìa** map: server thêm cổng quay về ở cạnh đối diện của map đích (nếu map đích chưa có cổng về).
   Cổng không nằm trên rìa (giữa map) thì map đích phải có file/cổng quay về do bạn tự đặt.
4. Chép `<id>.json` vào `tibia_py/map_data/`; map cũ có `links` tới cũng không cần sửa file của nó. **Khởi động lại server**, xem log (cảnh báo `map_files:`).
5. **Quái**: khai báo trong `tibia_py/custom_spawns.json` như mọi map:
   ```json
   "field2": {"mode": "replace", "spawns": [{"monster": "Wolf", "count": 6}, {"monster": "Bear", "count": 3}]}
   ```
   Kiểm tra: `python -m tibia_py.custom_spawns`. Map mới không có mục này thì không có quái. `rec` trong file map là level gợi ý hiện trên sơ đồ.
6. **Thành phố mới** (`kind: "city"`): server tự thêm NPC (Trang bị, Vật dụng, Potion, Dịch Chuyển, Hòm đồ, Nhà) và coi là vùng an toàn, điểm hồi sinh.
   - Nên **64x64, đền (32,32)**: NPC đứng ở toạ độ cố định quanh tâm. Editor vẽ **ô NPC (xanh ngọc)** và **khung nhà (cam)** theo mẫu `map/data/city_template.json`; đừng vẽ tường đè lên.
   - Nhà (`house_data/houses.json`) chỉ có cho các thành phố đã sinh: chạy `python -m tibia_py.gen_houses` sau khi thêm thành phố để tạo nhà cho nó. Không chạy thì thành phố mới chưa có nhà.
   - Nên có cổng nối ra ít nhất 1 map để người chơi vào được (và ít nhất 1 đường về).
