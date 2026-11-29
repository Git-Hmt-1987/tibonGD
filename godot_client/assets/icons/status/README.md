# icons/status — icon trạng thái trong panel Trạng thái

Mọi icon là PNG vuông (hiện STATUS_ICON x STATUS_ICON, mặc định 24 — chỉnh hằng STATUS_ICON ở đầu TibiaUI.gd), thả vào thư mục này, KHÔNG cần sửa code.

## Quy ước tên
- `cond_<loại>.png`  : condition server gửi (gói `conditions`, trường `t`). `<loại>` đúng khóa dưới đây.
- `status_<tên>_icon.png` : trạng thái khác (No, Cap, PvP).
- Chưa có icon thì game vẽ ô chữ màu (HST, PSN...) — vẫn dùng được.

## Bảng icon
| File chuẩn | Loại / ý nghĩa | Tên cũ vẫn nhận | Hiện có? |
|---|---|---|---|
| `status_food_icon.png` | No (food) | | có |
| `status_cap_icon.png` | Cap (sức chứa) | | có |
| `status_pvp_map_icon.png` | Đang ở map PvP | `map_pvp_icon` | có |
| `status_pvp_fight_icon.png` | Đang giao tranh PvP | `battle_pvp_icon` | có |
| `cond_haste.png` | haste — tăng tốc | | có |
| `cond_poison.png` | poison — độc | | có |
| `cond_fire.png` | fire — cháy | `cond_burning` | có |
| `cond_energy.png` | energy — điện giật | `electric` | có |
| `cond_bleeding.png` | bleeding — chảy máu | `blood` | có |
| `cond_freezing.png` | freezing — đóng băng | `slownstt` | có |
| `cond_drunk.png` | drunk — choáng/say | `status_confused_icon` | có |
| `cond_paralyze.png` | paralyze — tê liệt/chậm | | THIẾU |
| `cond_manashield.png` | manashield — khiên mana | | THIẾU |
| `cond_regeneration.png` | regeneration — hồi phục | | THIẾU |
| `cond_attributes.png` | attributes — buff chỉ số (potion) | | THIẾU |
| `cond_invisible.png` | invisible — tàng hình | | THIẾU |
| `cond_cursed.png` | cursed — bị nguyền | | THIẾU |
| `cond_feared.png` | feared — sợ hãi | | THIẾU |
| `cond_rooted.png` | rooted — bị trói chân | | THIẾU |
| `cond_drown.png` | drown — chết đuối | | THIẾU |
| `cond_dazzled.png` | dazzled — chói mắt | | THIẾU |
| `cond_pacified.png` | pacified — hòa bình | | THIẾU |
| `cond_light.png` | light — phát sáng | | THIẾU (ít quan trọng) |
| `cond_outfit.png` | outfit — đổi ngoại hình | | THIẾU (ít quan trọng) |
| `cond_infight.png` | infight — đang chiến đấu | | THIẾU (ít quan trọng) |

Chạy `rename_status_icons.bat` trong thư mục này để đổi các tên cũ sang tên chuẩn (và dọn file thừa vào `_to_delete`).
Premium nằm riêng: `assets/icons/status_premium.png` hoặc `icons/status_premium.png` (cạnh nút Attack/Balance/Defense).
