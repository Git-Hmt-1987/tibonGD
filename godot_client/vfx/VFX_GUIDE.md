# Hướng dẫn ghép spell và VFX

File cấu hình chính: **`vfx/spell_vfx.tsv`**. Mỗi dòng là một spell của server (165 spell). Bạn chỉ cần dán **id VFX** vào cột `vfx_id`, lưu lại, chạy game.

## 1. Cách hoạt động

1. Server cast spell thì gửi gói `fx` kèm **id spell** (cột `id` trong file TSV, không phải tên hay câu thần chú).
2. `VfxMap` tra id đó trong `spell_vfx.tsv`. Có `vfx_id` thì dùng, trống thì dùng hiệu ứng mặc định theo element, đạn bay, hằng hiệu ứng ô (xem cột `ghi_chú`).
3. `VfxBridge` đọc id VFX trong `vfx_kit/vfx_defs.gd` rồi vẽ: spell đơn mục tiêu dùng bảng `KINDS`, spell vùng dùng bảng `AREAS` (nếu id chưa có công thức vùng thì vẽ **một** hiệu ứng ở tâm vùng).

## 2. Ghép trong 4 bước

1. Mở `vfx/spell_vfx.tsv` bằng Excel, Google Sheets hoặc Notepad. Cột ngăn bằng Tab.
2. Tìm spell theo cột `tên` hoặc `id`. Chỉ các spell có `loại` là *tấn công đơn / vùng / chuỗi* mới có VFX.
3. Dán id từ mục 4 vào cột `vfx_id` (cột thứ 8). Xóa nội dung ô để quay về hiệu ứng mặc định.
4. Lưu lại ở dạng **Tab-separated (.tsv), UTF-8**, giữ nguyên tên file, rồi chạy game. Không cần sửa code.

Nếu id sai, Godot báo trong bảng Output: `VFX: spell '...' trỏ tới id '...' không có trong vfx_kit/vfx_defs.gd`, và spell đó tự dùng hiệu ứng cũ.

## 3. Chọn id theo loại spell

| Loại spell | Id nên dùng | Ghi chú |
|---|---|---|
| Tấn công đơn, đứng gần mục tiêu | `ml_*`, `slash_gold`, `tiger_claw`, `physical` | `ml_*` quay theo hướng đánh |
| Tấn công đơn, bay tới mục tiêu | `fire`, `ice_crystal`, `death`, `earth`, `holy`, `pj_*` | đạn bay rồi nổ |
| Tấn công đơn, đánh từ trời / đất | `mv_holy_smite`, `mv_lightning_call`, `mv_earth_stomp`, `lightning_strike` | không có đạn, hiệu ứng nằm ở mục tiêu |
| Tấn công vùng quanh người cast | `ml_spin_slash`, `ml_double_slash`, `mv_ground_pound`, `fire_px`, `ice_px`, `poison_px`, `physical` | các id trong cột "vùng" của mục 4 |
| Tấn công vùng ở xa (quả cầu rơi xuống) | `fire`, `energy`, `ice`, `earth`, `holy`, `death` | vẽ sóng lan từ tâm vùng |
| Vùng nhưng id chỉ có bản đơn | bất kỳ id trong `KINDS` | vẽ một hiệu ứng ở tâm vùng |

## 4. Danh sách id VFX hợp lệ

Cột **vùng** = có công thức riêng cho spell vùng (sóng lan từng ô). Còn lại chỉ vẽ một hiệu ứng ở tâm vùng.

| Id | Vùng | Mô tả |
|---|---|---|
| `fire`, `fire_px` | có | Quả cầu lửa bay + nổ (`_px` là bản pixel) |
| `energy` | có | Tia sét tức thời + vòng điện |
| `lightning_strike` | không | Tia sét giáng thẳng xuống đầu mục tiêu |
| `ice`, `ice_px`, `ice_crystal` | có | Băng: cầu xanh + hơi lạnh / tinh thể |
| `poison`, `poison_px` | có | Bong bóng khí độc |
| `death`, `death_skull` | có | Cầu tím + khói / đầu lâu khói |
| `earth` | có | Cầu xanh lá + vòng độc + đất bắn |
| `holy` | có | Cầu vàng + sao lóe |
| `physical` | có | Va chạm vật lý |
| `slash`, `slash_gold` | `slash` có | Vệt chém cong (`slash_gold`: vàng pixel của knight) |
| `tiger_claw` | không | Vuốt hổ cam (Monk) |
| `basic_hit`, `basic_miss` | không | Đánh thường trúng (va chạm trắng) / trượt (khói) |
| `bb_hit_1`, `bb_hit_2`, `bb_impact_1`, `bb_impact_2`, `bb_big_1`, `bb_big_2` | không | Va chạm sao / nổ / mảnh vỡ (BinBun), 6 kiểu |
| `ml_claw_swipe` | không | Vuốt ba vệt |
| `ml_dagger_flurry` | không | Mưa dao găm |
| `ml_double_slash` | **có** | Hai nhát chéo (spell vùng phía trước) |
| `ml_hammer_smash` | không | Búa đập |
| `ml_heavy_cleave` | không | Chém nặng |
| `ml_scythe_reap` | không | Lưỡi hái |
| `ml_spear_sweep` | không | Quét giáo |
| `ml_spin_slash` | **có** | Chém xoay (spell vùng quanh người) |
| `ml_sword_slash` | không | Chém kiếm cong |
| `ml_thrust` | không | Đâm thẳng |
| `ml_uppercut` | không | Đấm móc |
| `ml_whip_crack` | không | Quất roi |
| `pj_arrow`, `pj_bullet_tracer`, `pj_laser_bolt`, `pj_energy_disc`, `pj_plasma_shot`, `pj_rocket` | không | Đạn bay lặp (tên, vệt đạn, laser, đĩa năng lượng, plasma, tên lửa) rồi nổ |
| `pj_magic_missile` | không | Cầu ma thuật tím có đuôi sao rồi nổ |
| `mv_holy_smite` | không | Cột sáng thánh giáng xuống |
| `mv_lightning_call` | không | Sét xanh từ trời |
| `mv_earth_stomp` | không | Gai đất trồi lên |
| `mv_ground_pound` | **có** | Sóng đập đất + khói (spell vùng quanh người) |

Nguồn `ml_*`, `pj_*`, `mv_*`: thư viện pixelfx (MIT), xem `vfx_kit/CREDITS.md`.

## 5. Các spell đã ghép sẵn

| id | Spell | Vocation | Loại | VFX |
|---|---|---|---|---|
| `brutal` | Brutal Strike | Knight | tấn công đơn | `ml_heavy_cleave` |
| `whirl` | Whirlwind Throw | Knight | tấn công đơn | `ml_spin_slash` |
| `ground` | Groundshaker | Knight | tấn công vùng | `mv_ground_pound` |
| `berserk` | Berserk | Knight | tấn công vùng | `ml_spin_slash` |
| `inflict_wound` | Inflict Wound | Knight | tấn công đơn | `ml_claw_swipe` |
| `front_sweep` | Front Sweep | Knight | tấn công vùng | `ml_double_slash` |
| `fierce` | Fierce Berserk | Knight | tấn công vùng | `ml_spin_slash` |
| `annihi` | Annihilation | Knight | tấn công đơn | `ml_hammer_smash` |
| `executioners_throw` | Executioner's Throw | Knight | tấn công đơn | `ml_sword_slash` |
| `lightning` | Lightning | Sorcerer | tấn công đơn | `mv_lightning_call` |
| `strong_energy_strike` | Strong Energy Strike | Sorcerer | tấn công đơn | `mv_lightning_call` |
| `ultimate_energy_strike` | Ultimate Energy Strike | Sorcerer | tấn công đơn | `mv_lightning_call` |
| `strong_terra_strike` | Strong Terra Strike | Druid | tấn công đơn | `mv_earth_stomp` |
| `ultimate_terra_strike` | Ultimate Terra Strike | Druid | tấn công đơn | `mv_earth_stomp` |
| `ethereal` | Ethereal Spear | Paladin | tấn công đơn | `pj_arrow` |
| `holy_flash` | Holy Flash | Paladin | tấn công đơn | `mv_holy_smite` |
| `sethereal` | Strong Ethereal Spear | Paladin | tấn công đơn | `pj_arrow` |
| `swift_jab` | Swift Jab | Monk | tấn công đơn | `ml_thrust` |
| `tiger_clash` | Tiger Clash | Monk | tấn công đơn | `tiger_claw` |
| `double_jab` | Double Jab | Monk | tấn công đơn | `ml_thrust` |
| `greater_tiger_clash` | Greater Tiger Clash | Monk | tấn công đơn | `tiger_claw` |
| `flurry_of_blows` | Flurry of Blows | Monk | tấn công vùng | `ml_dagger_flurry` |
| `sweeping_takedown` | Sweeping Takedown | Monk | tấn công vùng | `ml_spin_slash` |
| `chained_penance` | Chained Penance | Monk | tấn công chuỗi | `ml_whip_crack` |
| `greater_flurry_of_blows` | Greater Flurry of Blows | Monk | tấn công vùng | `ml_dagger_flurry` |
| `forceful_uppercut` | Forceful Uppercut | Monk | tấn công đơn | `ml_uppercut` |
| `devastating_knockout` | Devastating Knockout | Monk | tấn công đơn | `ml_hammer_smash` |

Các spell tấn công còn lại để trống, dùng hiệu ứng mặc định theo element. Hồi máu, buff, party và tạo rune không dùng cột `vfx_id`. **Rune không nằm trong file này**: rune vẫn dùng hiệu ứng theo hằng đạn bay / hằng ô như cũ.

## 6. Thời gian cast

File: `tibia_py/spell_data/cast_times.json` (id spell → mili giây). Xóa dòng là spell đó cast tức thì, thêm dòng là có thời gian cast. **Rune không bao giờ có thời gian cast.**

| Spell | id | Thời gian |
|---|---|---|
| Rage of the Skies | `rage_of_the_skies` | 2 giây |
| Wrath of Nature | `wrath_of_nature` | 2 giây |
| Eternal Winter | `eternal_winter` | 2 giây |
| Hell's Core | `hells_core` | 2 giây |
| Ice Burst | `ice_burst` | 2 giây |
| Terra Burst | `terra_burst` | 2 giây |
| Groundshaker | `ground` | 1 giây |
| Divine Caldera | `divcal` | 1 giây |

Luật:

- Kiểm tra đủ mana và điều kiện lúc **bắt đầu** cast. Mana trừ khi cast **xong**. Cooldown (riêng và nhóm) tính từ lúc bắt đầu.
- Vùng và hướng được **khóa** lúc bắt đầu; client hiện ô cảnh báo.
- Đang cast thì không đánh thường (đòn đến hạn ra ngay sau khi cast xong), không cast spell khác, không dùng rune. Potion vẫn dùng được.
- Hủy cast khi: đi chuyển, chết, đổi map, bị hoảng sợ hoặc pacified, hết mana lúc kết thúc. Hủy thì **hoàn cooldown, không mất mana**, và có thông báo "Your spell was interrupted.".
- Bị đánh **không** làm hủy cast.

Gói tin mới (thêm vào PROTOCOL.md):

- `cast_start {id, spell, ms, el, from, tiles}`: bắt đầu cast; `tiles` là các ô vùng (tối đa 128).
- `cast_end {id, spell, ok, why?}`: kết thúc; `ok=false` là bị hủy, `why` là `move|dead|map|stun|mana|gone`.
- `fx` có thêm trường `spell`: id spell đang thực thi (cả spell tức thì lẫn spell cast lâu).

## 7. Thêm hiệu ứng pixelfx mới

Dùng `tools/pixelfx_to_kit.py` (cần Python 3 và `pip install pillow`):

```
python tools/pixelfx_to_kit.py <thư mục pixelfx đã xuất>/melee/sword-slash --prefix ml_ --anchor target --recolor gold --out vfx_kit/sheets
```

- `--anchor target`: đòn đánh vào mục tiêu đứng trước người đánh (melee).
- `--anchor pivot`: đạn bay (đầu đạn là tâm khung).
- `--anchor ground`: đòn giáng từ trời / đất (mép dưới khung là mặt đất). Thêm `--trim N` để bỏ N frame đầu.

Script ghi file PNG và **in sẵn 2 dòng** cần dán vào `vfx_kit/vfx_defs.gd` (một dòng vào `SHEETS`, một dòng vào `KINDS`). Sau đó dùng id mới trong `spell_vfx.tsv`. Nhớ thêm một dòng vào `vfx_kit/CREDITS.md`.

## 8. Kiểm tra khi không thấy hiệu ứng

1. Cột `id` đúng chưa. Id server khác tên file Lua với một số spell cũ, ví dụ Groundshaker là `ground`, Annihilation là `annihi`, Whirlwind Throw là `whirl`.
2. File lưu đúng dạng Tab-separated, UTF-8, không thêm hay bớt cột. Excel: *Save As → Text (Tab delimited)* rồi đổi đuôi thành `.tsv`.
3. Bảng Output của Godot có cảnh báo `VFX: spell ...` không (id VFX sai).
4. Có PNG skin trong `assets/fx` cho spell, đạn hoặc ô đó không: skin luôn được ưu tiên hơn VFX này.
5. Spell tự buff, hồi máu không có ô mục tiêu nên không có VFX.
6. Bản build xuất ra: `export_presets.cfg` phải có `vfx/spell_vfx.tsv` trong `include_filter` (đã sửa trong gói này).
