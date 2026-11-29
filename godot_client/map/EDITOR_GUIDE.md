# MapEditor - hướng dẫn tính năng

**Mở:** Godot -> `res://map/editor/MapEditor.tscn` -> **F6** (Run Current Scene). Phải chạy từ Godot editor thì mới ghi được file vào project.
Hình vẽ trong editor dùng đúng code vẽ của game (`MapArt`), và decor trong editor là **đúng thuật toán của game**, nên thấy gì là game hiện y vậy.

## 1. Điều khiển
| thao tác | tác dụng |
|---|---|
| Chuột trái | vẽ / thêm |
| Chuột phải | xoá / bỏ |
| Chuột giữa, hoặc giữ **Space** + kéo trái | di chuyển bản đồ |
| Lăn chuột (trên vùng vẽ) | thu phóng 15%-400% quanh vị trí chuột |
| **1-5** | chọn công cụ |
| **G** / **P** / **C** (hoặc Home) | bật/tắt lưới / xem thử (ẩn lưới, cổng, đền, khung nhà) / căn giữa |
| **Ctrl+Z**, **Ctrl+Y** (hoặc Ctrl+Shift+Z) | hoàn tác / làm lại (tối đa 200 bước) |
| **Ctrl+S** | lưu |

## 2. Bố cục
**Thanh trên (9 nút):** Map mới - Mở - Lưu - ô `id` - Hoàn tác - Làm lại - Lưới - Xem thử - Căn giữa.
**Dock trái, 4 khu** (khu của công cụ đang dùng sáng viền, có chấm ●):
| khu | gồm |
|---|---|
| **NỀN (theme)** | Theme; Ô lát (+); công cụ **2 Nền** |
| **TƯỜNG (vật cản)** | công cụ **1 Tường** + ô *Kiểu vẽ* (Cọ / Hình chữ nhật / Đổ vùng); Cỡ cọ; Kiểu tường; Viền tường |
| **DECO (trang trí)** | công cụ **3 Decor**; Làm mới decor; + Thêm ảnh decor; bảng chọn decor (lọc theo *Loại* và *Gói*) |
| **CỔNG & ĐỀN** | công cụ **4 Cổng**, **5 Đền hồi sinh** |

Đáy: công cụ, tên map, kích thước, ô đang trỏ, zoom, số tường / cổng / mục decor (`*` đầu dòng = chưa lưu).

## 3. Công cụ
1. **Tường** - trái = vẽ tường, phải = xoá. Ba kiểu vẽ: **Cọ** (kéo liền nét, dùng Cỡ cọ), **Hình chữ nhật** (kéo khung rồi thả), **Đổ vùng** (đổ cả vùng liền kề). **Viền tường** thêm tường quanh rìa map.
2. **Nền** - lát loại đang chọn ở mục *Ô lát*: **đường cuội** (tự nối viền) hoặc ô nền ảnh của bạn. Trái = lát, phải = gỡ, kéo liền nét, dùng Cỡ cọ. Không lát được lên ô tường; vẽ tường đè lên ô lát sẽ gỡ ô lát đó.
3. **Decor** - trái = đặt vật đang chọn ở bảng dưới; phải = xoá decor (kéo chuột phải để xoá nhiều). Chọn một ảnh trong bảng sẽ tự chuyển sang công cụ này.
4. **Cổng** - trái vào ô trống = tạo cổng (hỏi *map đích* và *ô đến*); trái vào cổng có sẵn = sửa; phải = xoá.
5. **Đền** - trái = đặt đền hồi sinh (1 ô).

## 4. Theme và Kiểu tường (ghép chéo thoải mái)
- **Theme** = nền + cây/vật tự rải. **Đây là thứ duy nhất server gửi cho client (`map.theme`).** Gồm theme có sẵn (đồng cỏ, hầm mỏ, địa ngục, sa mạc, trời mây, đáy biển, nghĩa địa, đất nguyền rủa) và 12 theme tường nổi (hầm ngục x3, đá ngoài trời, băng, nham thạch, đầm lầy, thảo nguyên, phế tích Lizard, nhà máy, bờ biển, rừng nấm). Các theme tường nổi dùng ảnh nền/nước có sẵn trong assets, tường vẽ bằng code.
- **Kiểu tường** = *Theo theme* (mặc định) hoặc một **tường nổi**: Hầm ngục (gạch nâu / xám xanh / đỏ than), Đá ngoài trời, Băng, Nham thạch, Đầm lầy (bờ sậy), Tán rừng, Đá sa thạch Lizard, Tấm thép nhà máy, Nước nông bờ biển, Mũ nấm khổng lồ. Tường nổi ghép được với **mọi theme nền** (vd nền cỏ + tường đá, nền sa mạc + tường nham thạch). Server không cần biết: kiểu tường đi kèm trong decor (`xwall`).
- Hình mỗi ô tường chỉ phụ thuộc 8 ô quanh nó, nên sửa 1 ô tường chỉ đổi vài ô xung quanh. Thay ảnh bằng PNG của bạn: xem đầu `core/MapArtDungeon.gd`.

## 5. Decor
- **Decor tự sinh** do game quyết định theo theme và tường (đúng thuật toán game). Editor hiện y như vậy và **không lưu** chúng, nên file chỉ vài KB.
- Bạn có thể **thêm** (công cụ Decor, trái) và **xoá** (phải) từng vật. File chỉ lưu phần bạn thêm (`xtree`/`xprop`) và các ô bạn đã xoá (`xdel`).
- **Làm mới decor** rải lại toàn bộ như game: giữ ô lát và chi tiết bạn thêm, nhưng các ô bạn đã xoá sẽ hiện lại. Đổi kiểu tường cũng làm mới như vậy. Hoàn tác được.
- Bảng decor tự quét từ ảnh trong `assets`: lọc *Loại* (Cây, Bụi, Cây nhỏ & hoa, Đá, Vật dụng, Trang trí, Nhà) và *Gói* (Classic, Pixel Crawler, Đáy biển, Của bạn).
- Decor chỉ là hình: đặt cây lên ô trống không chặn đường; muốn chặn phải vẽ tường.

## 6. Thêm ảnh của riêng bạn (nút **+**)
- **+ Thêm ảnh decor**: tên, loại *vật nhỏ* hoặc *cây* (cây mờ khi nhân vật đứng sau), phóng ảnh x1-x4 (pixel art 16px nên x2), chọn **nhiều PNG** cùng lúc. Ảnh được cắt sát viền, gốc = giữa đáy. Xuất hiện ở gói *Của bạn*.
- **+ ở mục Ô lát**: ảnh PNG **vuông, lặp kín** (mỗi ảnh = 1 loại ô nền, co về đúng 1 ô). Tự chọn ngay để lát.
Ảnh chép vào `res://map/assets/custom/`, khai báo trong `registry.json` (**nhớ chép cả thư mục `assets/custom/` sang bản client đang chạy**). Muốn thêm số lượng lớn / bộ asset chuyên nghiệp: xem `ASSET_GUIDE.md`.

## 7. File & level
- **Map mới**: nhập `id`, tên, rộng, cao (8-1000), **Loại** (Map săn / Thành phố; Thành phố tự đặt 64x64) và level gợi ý. Tự thêm viền tường. File ghi `new: true` để server tạo map mới.
- **Tạo bản sao**: mở một map, đổi ô `id`, Lưu = map mới (tự `new: true`).
- **Cổng**: có ô **"Tự tính ô đến"** (mặc định bật). Cổng trên rìa map tự sinh `links` (cổng quay về ở map đích) khi lưu.
- **Thành phố**: editor vẽ ô NPC (xanh ngọc) và khung nhà (cam) theo mẫu chung để bạn chừa chỗ.
- **Mở**: chọn file trong `res://map/levels/`. **Lưu (Ctrl+S)**: ghi `res://map/levels/<id>.json`.
- **File cũ** (decor đầy đủ kiểu cũ): decor ≤ 400 mục giữ làm chi tiết bạn thêm; nhiều hơn thì coi là tự rải và thay bằng decor của game (có thông báo; file gốc chỉ đổi khi bạn Lưu). Ô lát cũ (`path`/`ground`) tự đổi sang lớp nền. Kiểu tường cũ (rừng, tảng đá...) về *Theo theme*.
- **`id` phải trùng key map trong `maps.py` của server** (vd `city`, `rat`). Sai id -> server bỏ qua file.
- Khung nhà (`houses`, màu cam) chỉ để làm mốc, không sửa được. Các field khác (`bg`, `kind`, `rec`...) giữ nguyên khi lưu.
- Quy trình xuất map từ server, đưa level về server, định dạng file: `LEVEL_FORMAT.md`.

## 8. Giới hạn đã biết
- Cổng không có hoàn tác cho việc *sửa* map đích/ô đến (chỉ thêm/xoá có hoàn tác).
- Ô tường đè lên sàn/cửa/ô trước cửa nhà sẽ bị server gỡ khi nạp.
- Tường cao đúng 1 ô, chưa có tường chéo. Chưa có chọn vùng / sao chép-dán, đổi kích thước map đã tạo, đặt nhà.
- Rải lại decor (Làm mới, đổi kiểu tường) sẽ làm mất các lần xoá decor trước đó.
