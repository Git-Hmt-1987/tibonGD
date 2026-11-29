# Pack VFX 2: arcane / fire / holy / ice / nature / shadow / status / ...

Tài liệu này mô tả 48 sheet mới (nguồn pixelfx, MIT), cách chúng được gán cho spell, và những việc **phía code (agent ghép)** cần làm để chạy hết. Mọi spell id dưới đây là id server gửi (xem cột `id` trong `spell_vfx.tsv`).

**Chưa chạy trong Godot.** Sheet, vị trí đặt (chân / tâm) và các dòng khai báo được kiểm tra bằng ảnh xem trước và kiểm tra trùng id; code mới trong `vfx_manager.gd` chưa chạy thử.

## 1. Gồm những gì

| Việc | File |
|---|---|
| 48 sheet PNG mới | `vfx_kit/sheets/*.png` (tổng khoảng 24 MB) |
| Khai báo `SHEETS`, `KINDS`, `AREAS` | `vfx_kit/vfx_defs.gd` (file hiện tại của bạn + 159 dòng thêm, không sửa dòng cũ) |
| Gán spell (49 spell) | `vfx/spell_vfx.tsv` (chỉ điền ô `vfx_id` đang trống; giá trị bạn đã điền được giữ nguyên) |
| Tính năng mới của manager | `vfx_kit/vfx_manager.gd` + `vfx_manager_new_features.patch` (diff so với file hiện tại của bạn) |
| Công cụ | `tools/pixelfx_to_kit.py`: thêm anchor `gpivot` / `art`, đổi màu `mono` (đen trắng), `--trim-end` |

## 2. Gán spell (theo mô tả của bạn)

### Spell đơn mục tiêu

| VFX | Spell | Ghi chú |
|---|---|---|
| `ar_arcane_missiles` | `buzz`, `energy`, `electrify` | Energy: 4 phi tiêu tím hội tụ + nổ vòng. Chỉ lấy đoạn cuối clip (bỏ đoạn phóng ở người cast) |
| `fi_fireball` | `apprentices_strike`, `flame`, `ignite`, `sflame` | Fire đơn hồi nhanh: cầu lửa bay lặp + nổ |
| `fi_fire_tornado` | `ultimate_flame_strike` | Fire đơn dame to hồi lâu: lốc lửa lặp 2,4 giây |
| `de_fireball` | `death_strike` | Death đơn hồi nhanh: fireball đen trắng + xúc tu bóng tối ở chỗ trúng |
| `sh_necro_skulls` | `curse` | Death đơn: đầu lâu đen trắng xoay quanh mục tiêu (2,2 giây) |
| `ic_ice_lance` | `ice` | Ice đơn cast nhanh: giáo băng bay lặp + bông tuyết nổ trên quái |
| `ic_icicle_fall` | `sice`, `ultimate_ice_strike` | Ice đơn dame cast lâu: trụ băng rơi từ trời (giống lightning-call) |
| `na_leaf_storm` | `terra` | Earth đơn: lốc lá quanh mục tiêu (giống sét) |
| `mv_dash_strike` | `mystic_repulse` | Monk đơn gần: lướt chém. Mô tả không nêu spell nên mình chọn Mystic Repulse; đổi trong `spell_vfx.tsv` nếu muốn spell khác |

### Spell vùng (AOE)

| VFX (AREAS) | Spell | Ghi chú |
|---|---|---|
| `fi_flame_pillar` | `fire_wave`, `great_fire_wave` | Fire wave: mỗi ô một cột lửa, trễ theo khoảng cách nên tạo thành sóng trước sau |
| `fi_meteor` | `hells_core` | Thiên thạch rơi ngẫu nhiên liên tục phủ kín vùng, kèm than hồng trên mặt đất |
| `ar_star_fall` | `rage_of_the_skies` | Sao băng energy rơi ngẫu nhiên liên tục (bão energy) |
| `ho_smite` | `divcal` | Holy AOE: cột sáng giáng ngẫu nhiên phủ kín vùng (giống meteor) |
| `ic_icicle_fall_aoe` | `eternal_winter`, `ice_burst` | Ice AOE: trụ băng rơi ngẫu nhiên thật nhiều ô |
| `ic_ice_spikes` | `ice_wave`, `strong_ice_wave`, `chill_out` | Ice wave: một hàng gai băng mọc từ người cast theo hướng đánh. Art nhìn ngang nên lật trái/phải theo hướng (khóa `mirror`) |
| `ho_heal_aoe` | `mass_healing`, `mass_spirit_mend` | Heal AOE: vòng hồi máu tại tâm vùng |

### Hồi máu và buff bản thân (cần bước ở mục 5.2)

| VFX | Spell |
|---|---|
| `ho_blessing` (heal bản thân) | `lightheal`, `intense_healing`, `ultimate_healing`, `restoration`, `divine_healing`, `salvation`, `natures_embrace`, `bruise_bane`, `wound`, `intense_wound_cleansing`, `fair_wound_cleansing`, `restore_balance`, `spirit_mend`, `magic_patch` |
| `ho_divine_shield` (tăng giáp) | `protector`, `magic_shield` |
| `ho_feather_burst` (buff có ích) | `haste`, `strong_haste`, `swift_foot`, `sharpshooter`, `charge`, `blood_rage` |

Đã có từ các gói trước (đúng mô tả của bạn): `mv_earth_stomp`, `mv_lightning_call`, `mv_holy_smite` (Strong/Ultimate Terra, Lightning/Strong/Ultimate Energy, Holy Flash), `ml_*` (claw-swipe, sword-slash, spin-slash, thrust, dagger-flurry) và đạn `pj_*`.

## 3. VFX không gắn với spell (agent ghép gắn vào sự kiện)

| VFX | Dùng cho | Cách gọi |
|---|---|---|
| `ar_rune_circle` (+ `_fire`, `_ice`, `_earth`, `_holy`, `_physical`) | Vòng rune dưới chân lúc **cast 2 giây** | `start_loop` lúc `cast_start`, `stop_loop` lúc `cast_end`. Chọn bản theo `el` trong gói `cast_start`: energy hoặc death = không hậu tố (tím), fire/ice/earth/holy/physical = hậu tố tương ứng |
| `ar_portal` | Cổng dịch chuyển (lặp) | `start_loop` tại ô cổng |
| `sf_teleporter_pad` | Animation teleport (lặp) | `start_loop` tại ô bệ dịch chuyển, hoặc phát khi nhân vật dịch chuyển |
| `st_bleeding`, `st_confused`, `st_slowed`, `st_stunned`, `st_sleep` | Trạng thái (lặp). `pivot` = điểm gắn: đầu = ngay đỉnh đầu, bleeding = giữa thân | `start_loop` khi trạng thái bật, `stop_loop` khi hết. Xem mục 5.3 |
| `na_quake` / `li_thunderclap` / `na_toxic_puddle` | **Field** lửa / điện / độc đọng trên mặt đất (1 ô mỗi field) | Xem mục 5.4 |
| `pk_coin_spin` | Đồng vàng xoay (lặp) | `start_loop` tại ô có vàng |
| `pk_chest_open` | Hòm rơi ra từ quái | `impact_at` tại ô quái chết |
| `sp_summon_rise` | Triệu hồi quái của vocation | `impact_at` tại ô quái triệu hồi xuất hiện |
| `ui_level_up` | Lên cấp | `impact_at` tại chân nhân vật |
| `pj_plasma_shot_fire/ice/energy/earth/death/holy/physical` | Đạn đánh thường của wand, rod, đổi màu theo thuộc tính | Xem mục 5.5 |

## 4. Tính năng mới của `vfx_manager.gd`

Mọi khóa mới đều tùy chọn; file cũ chạy như cũ.

| Khóa / hàm | Tác dụng |
|---|---|
| lớp sheet: `"loop": true`, `"duration"`, `"fade"` | Sheet lặp. Có `duration`: mờ vào, chạy đủ số giây rồi mờ ra và tự hủy. Không có `duration`: lặp mãi, bạn tự hủy bằng `stop_loop` |
| lớp sheet: `"mirror": true` | Lật ngang khi hướng đánh sang trái (art nhìn ngang) |
| AREAS: `"scatter": [lớp + per_tile, max, duration, jitter]` | Thả ngẫu nhiên khắp vùng trong `duration` giây: `per_tile` lần thả mỗi ô, `max` trần, `jitter` = độ lệch trong ô (0,5 = nửa ô) |
| AREAS: `"centroid": [lớp]` | Chạy 1 lần tại tâm vùng (cả wave lẫn ball) |
| `start_loop(kind, parent, pos, opts)` | Dựng hiệu ứng lặp, trả về node để bám theo / hủy. `opts.scale` nhân kích thước |
| `stop_loop(node, fade)` | Mờ ra rồi hủy |

Sóng có độ trễ (flame-pillar) dùng khóa `step` có sẵn của AREAS (`"step": 0.12`, trễ tối đa 0,6 giây).

## 5. Việc phía code (agent ghép)

`VfxBridge.gd` ghi rõ "chưa làm: heal/buff, đạn của chiêu quái, mana shield", nên các mục sau cần code mới.

1. **Cast 2 giây (rune-circle):** trong `on_cast_start` gọi `fx.start_loop("ar_rune_circle" + suffix, layer, _pos_of(id))`, lưu node vào `_casts[id]`, và `stop_loop` trong `_end_cast`. Có thể bỏ vòng vẽ bằng `_draw` của `VfxCast` ở chế độ "caster" cho spell 2 giây (giữ thanh tiến độ và ô cảnh báo).
2. **Heal và buff:** các `vfx_id` `ho_*` trong `spell_vfx.tsv` chỉ có tác dụng khi server gửi `fx` có `tiles` là ô người cast cho spell hồi máu / buff, và bridge gọi `impact_at(kind, vị trí người cast)` cho spell tự cast. Hiện server gửi `effect kind=heal` (số hồi) trong `exec_combat`; cần kiểm tra spell buff (`haste`, `protector`...) có gửi `fx` không, nếu không thì thêm.
3. **Trạng thái:** server gửi `conds` trong gói entity (`net.py`). Gợi ý ghép: `bleeding` → `st_bleeding`, `drunk` → `st_confused`, `paralyze` → `st_slowed`. Server **chưa có** điều kiện stun và ngủ trên giường: `st_stunned` dùng cho `feared` / `rooted` hoặc điều kiện stun sau này, `st_sleep` để dành cho tính năng giường.
4. **Field:** gợi ý `FIELD_VFX := {"fire": "na_quake", "energy": "li_thunderclap", "poison": "na_toxic_puddle"}`. `na_toxic_puddle` lặp sẵn nên `start_loop`; `na_quake` và `li_thunderclap` là clip 1 lần, phát lại theo chu kỳ khoảng 3 giây và 1,8 giây (hoặc đổi `"loop": true` trong KINDS để manager lặp).
5. **Wand và rod:** gợi ý bảng `WAND_SHOT_KIND := {"fire": "pj_plasma_shot_fire", "ice": "pj_plasma_shot_ice", "energy": "pj_plasma_shot_energy", "earth": "pj_plasma_shot_earth", "death": "pj_plasma_shot_death", "holy": "pj_plasma_shot_holy", "physical": "pj_plasma_shot_physical"}` theo thuộc tính của wand / rod. Đạn đánh thường đi qua đường `shoot_fx` (bridge chưa xử lý), không đi qua `fx.ani` của spell nên không dùng chung `ANI_KIND`.

## 6. Lưu ý khi thử

- Các sheet `ho_*` hồi máu, buff đều đặt ở chân nhân vật (pivot "bottom" + offset giống các `mv_*`).
- Kích thước (`size` trong KINDS / AREAS) là ước lượng theo cỡ nhân vật; chỉnh `size` sau khi xem trong game. Với vùng lớn như Hell's Core, nếu thấy dày thì giảm `per_tile` hoặc `max`.
- `scatter` rải ngẫu nhiên mỗi lần cast nên mỗi lần nhìn khác nhau; thiên thạch và sao băng là clip dài 3,7 giây và 2,2 giây, tổng thời gian hiệu ứng vùng khoảng 7 giây với Hell's Core.
- Clip nặng nhất: `fi_meteor` và `fi_flame_pillar` (khoảng 1,5 MB mỗi file). Nếu cần giảm dung lượng hoặc bộ nhớ, có thể bỏ bớt `--trim-end` thêm hoặc giảm số khung.
- Chưa làm `holy/resurrection` (bạn ghi "chưa có chưa làm").
