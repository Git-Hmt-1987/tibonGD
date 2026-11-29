# Nguồn và giấy phép của asset trong vfx_kit

**Mỗi asset thêm vào `sheets/` hoặc `tex/` phải có một dòng ở đây** (nguồn, tác giả, giấy phép, link). Không rõ giấy phép = không dùng.

| Asset | Nguồn | Tác giả | Giấy phép | Link |
|---|---|---|---|---|
| Toàn bộ `sheets/*.png` và `tex/*.png` hiện có (đã cắt / resize / đóng gói lại từ gói gốc) | Brackeys VFX Bundle (qua repo "VFX in Godot") | Brackeys | CC0 (phạm vi công cộng) | https://brackeysgames.itch.io/brackeys-vfx-bundle ; https://creativecommons.org/public-domain/cc0/ |

| `sheets/sparkle_burst.png` (hoạt ảnh lấp lánh, 24 khung chọn từ 49 khung gốc) | GitHub RPicster/Godot-particle-and-vfx-textures, thư mục `materials/rendered_particles` | RPicster (Picster) | CC0 1.0 (file LICENSE trong repo) | https://github.com/RPicster/Godot-particle-and-vfx-textures |
| `tex/twirl_04.png`, `tex/spotlight_04.png`, `tex/spotlight_08.png`, `tex/effect_02.png` | cùng repo, `textures/256/alpha/` (effect_4, spotlight_4, spotlight_8, effect_2) | RPicster (Picster) | CC0 1.0 | như trên |

Ghi chú về nguồn gốc: các texture cùng tên trong gói Brackeys (`spotlight_01..08`, `effect_01..03`, `twirl_04`) **trùng ảnh** với repo RPicster (đã so sánh từng điểm ảnh ngày 25/10/2026, sai khác dưới 0,6/255), nên tác giả gốc của chúng là RPicster; `tex/spotlight_03.png` đang dùng cũng thuộc nhóm này.

Ghi chú: CC0 không bắt buộc ghi nguồn, nhưng vẫn ghi lại để biết asset từ đâu mà thay/cập nhật.
Gói có giấy phép khác (CC-BY, CC-BY-SA...) thì ghi rõ yêu cầu (vd phải ghi tên tác giả trong màn hình Credits của game) và báo người phụ trách dự án trước khi đưa vào.

## Binbun Stylized Hit FX (CC0) - bb_* sheets
Bản 3D (Godot 4.6) của Binbun3D (bun3d.com), đã nướng sang sprite 2D 128px (nền đen -> alpha theo độ sáng). Giấy phép CC0, không bắt buộc ghi nguồn.

## pixelfx - melee (MIT) - ml_* sheets
Nguồn: https://github.com/patch-gg/pixelfx (patch-gg; phương pháp của Hugo Duprez). Giấy phép MIT (mã và hiệu ứng, trừ font Patch Pixel, không dùng). 12 hiệu ứng nhóm melee đã xuất sprite sheet, đổi tông sang vàng và căn lại khung (tâm khung = mục tiêu). Không bắt buộc ghi nguồn trong game nhưng nên giữ nguyên thông báo MIT khi phân phối mã nguồn.

## pixelfx - projectiles (MIT) - pj_* sheets
Cùng nguồn pixelfx như mục melee (https://github.com/patch-gg/pixelfx, MIT). Dùng 6 đạn bay lặp (arrow, bullet-tracer, laser-bolt, energy-disc, plasma-shot, rocket) và đoạn nổ của magic-missile; giữ nguyên màu gốc, căn lại khung (đầu đạn / điểm nổ = tâm khung).

## pixelfx - moves (MIT) - mv_* sheets
Cùng nguồn pixelfx (https://github.com/patch-gg/pixelfx, MIT). Dùng 4 đòn giáng xuống đất/trời: holy-smite, lightning-call, earth-stomp, ground-pound; giữ màu gốc, đã căn lại khung (điểm đánh = tâm ngang, mặt đất = mép dưới).

## pixelfx - pack 2 (MIT)
Cùng nguồn pixelfx (https://github.com/patch-gg/pixelfx, MIT). Dùng arcane (arcane-missiles, star-fall, rune-circle, portal), fire (fireball, fire-tornado, flame-pillar, meteor), holy (blessing, divine-shield, feather-burst, heal-aoe, smite), ice (ice-lance, ice-spikes, icicle-fall, snowflake-burst), lightning/thunderclap, nature (leaf-storm, quake, toxic-puddle), pickups, scifi/teleporter-pad, shadow, spawn/summon-rise, status, ui/level-up, moves/dash-strike, projectiles/plasma-shot; đã đổi màu / cắt khung / căn lại tâm khung (tools/pixelfx_to_kit.py).
