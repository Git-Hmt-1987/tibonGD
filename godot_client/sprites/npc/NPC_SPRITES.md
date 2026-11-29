# Sprite NPC và NPC tự đi

## Cách hoạt động

- 16 nhân vật nằm ở `sprites/npc/npc_01.png` đến `npc_16.png`. Mỗi file là một sheet **3 cột x 4 hàng**, ô 48x72 px, nền trong suốt.
- Hàng: 0 = nhìn xuống, 1 = nhìn trái, 2 = nhìn phải, 3 = nhìn lên. Cột 1 là khung đứng, cột 0 và 2 là hai bước chân.
- Đang đi thì chạy chu kỳ chân 1-0-1-2 (8 khung/giây). Đứng yên thì về khung đứng. Hướng nhìn lấy từ hướng bước cuối, giống nhân vật người chơi.
- NPC tự đi trên **server** (`tibia_py/npc.py`, hàm `wander_tick`): đi quanh ô đặt trong vùng **3x3** (bán kính 1), chỉ đi 4 hướng, mỗi lần đi liền 1 đến 3 bước (0,45 giây/bước) rồi nghỉ 3 đến 8 giây.
- NPC không bước lên tường, cổng warp, cửa nhà, field, người chơi, quái hay NPC khác. Map không có người chơi thì NPC đứng yên (đỡ tốn CPU).
- Hòm đồ và Nhà vẫn đứng yên vì là vật thể, không phải người.

## Danh sách nhân vật

| Id | Mô tả | Đang dùng cho |
|---|---|---|
| `npc_01` | Nữ tu xám | Agnes (Potion) |
| `npc_02` | Nữ tu xanh đen | chưa dùng (gợi ý tên: Sơ Clara) |
| `npc_03` | Người đàn ông mũ kem, áo vest nâu | chưa dùng (gợi ý tên: Tomas) |
| `npc_04` | Người đàn ông tóc vàng, râu | Borin (Trang bị) |
| `npc_05` | Cô gái mũ trùm tím | Zephyra (Dịch Chuyển) |
| `npc_06` | Cô gái mũ nâu cắm lông | Mira (Vật dụng) |
| `npc_07` | Cung thủ mũ xanh lá cắm lông | chưa dùng (gợi ý tên: Robin) |
| `npc_08` | Người đàn ông mũ xanh dương | chưa dùng (gợi ý tên: Edric) |
| `npc_09` | Ông lão mũ xám | chưa dùng (gợi ý tên: Ông Harlan) |
| `npc_10` | Người mũ trùm vàng nhạt | chưa dùng (gợi ý tên: Lysa) |
| `npc_11` | Người đàn ông tóc đen, áo xám | chưa dùng (gợi ý tên: Marek) |
| `npc_12` | Người đàn ông tóc nâu, áo xanh lá | chưa dùng (gợi ý tên: Darian) |
| `npc_13` | Cậu bé mũ kem | chưa dùng (gợi ý tên: Pip) |
| `npc_14` | Cậu bé tóc nâu | chưa dùng (gợi ý tên: Tobi) |
| `npc_15` | Cô bé khăn trắng | chưa dùng (gợi ý tên: Wren) |
| `npc_16` | Cô bé tóc tết | chưa dùng (gợi ý tên: Elsie) |

## Gán sprite và tên cho NPC

Sửa `tibia_py/npc_data/npcs.json`, mỗi NPC có các trường:

- `name`: tên riêng hiện trên đầu (và trong panel mua bán, dạng "Borin (Trang bị)").
- `title`: chức danh hiện nhỏ dưới tên. Có thể bỏ trống.
- `sprite`: id trong bảng trên. Bỏ trống thì vẽ hình khối cũ.
- `wander`: bán kính tự đi (1 = vùng 3x3, 2 = vùng 5x5). Bỏ trống hoặc 0 = đứng yên.

Thêm NPC mới: nhân một dòng NPC có sẵn, đổi `id`, `name`, `x`, `y`, `sprite`. Nếu NPC `per_city` thì tự xuất hiện ở mọi thành phố.

## Chỉnh nhịp đi

Ở phần "NPC tự đi quanh vị trí đặt" cuối `tibia_py/npc.py`:

- `WANDER_PAUSE = (3.0, 8.0)`: nghỉ giữa các lần đi (giây).
- `WANDER_STEPS = (1, 3)`: số bước mỗi lần đi.
- `WANDER_STEP_S = 0.45`: thời gian một bước. Client trượt theo đúng giá trị này.

## Thêm nhân vật sprite mới

Làm PNG đúng quy cách (3x4 ô 48x72, nền trong suốt, chân sát đáy ô), đặt vào `sprites/npc/`, rồi thêm một dòng vào `SPECS` trong `NpcSprite.gd` với `top` là hàng pixel đỉnh đầu trong ô.

## Gói tin

- `spawn` của NPC có thêm `sprite` và `title`.
- NPC di chuyển dùng `creature_move {id, x, y, ms}`, `ms` là thời gian một bước.
