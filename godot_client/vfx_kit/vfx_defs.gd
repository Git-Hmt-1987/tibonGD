extends RefCounted
## Dữ liệu hiệu ứng (chỉ là const, không có logic). Kích thước tính theo "px thiết kế" (1 ô = 64px).
## Muốn chỉnh màu / kích thước / tốc độ một spell: sửa ở KINDS bên dưới.
## Muốn thêm spell mới: thêm 1 khóa vào KINDS (copy một kind có sẵn rồi đổi).

const ROOT := "res://vfx_kit/"

# Sprite sheet đã đóng gói lại: số frame, số cột, kích thước 1 frame (px), fps.
## HỆ SỐ KÍCH THƯỚC cho MỌI hiệu ứng spell (đạn, nổ, vùng, vòng rune...): nhân size + độ lệch của từng lớp.
## 1.0 = như thiết kế gốc; 2.0 = gấp đôi. Đòn đánh thường, field, lên cấp, cổng, icon trạng thái không bị nhân (bridge truyền unscaled).
const SIZE_MUL := 1.2

const SHEETS := {
	"fire_point":     {"count": 30, "cols": 6, "size": 128, "fps": 30.0},
	"explosion":      {"count": 26, "cols": 6, "size": 128, "fps": 30.0},
	"electric_ring":  {"count": 30, "cols": 6, "size": 128, "fps": 36.0},
	"impact_white":   {"count": 14, "cols": 6, "size": 128, "fps": 36.0},
	"big_hit":        {"count": 11, "cols": 6, "size": 128, "fps": 30.0},
	"blood_impact":   {"count": 24, "cols": 6, "size": 64,  "fps": 36.0},
	"wavy_blue":      {"count": 30, "cols": 6, "size": 128, "fps": 30.0},
	"wavy_purple":    {"count": 30, "cols": 6, "size": 128, "fps": 30.0},
	"star_explosion": {"count": 29, "cols": 6, "size": 128, "fps": 36.0},
	# khung CHỮ NHẬT: "size" = rộng, "h" = cao (mặc định = size). Tia sét dọc, điểm chạm đất nằm sát đáy khung.
	"sparkle_burst": {"count": 24, "cols": 6, "size": 128, "fps": 24.0},
	"tiger_claw_combo": {"count": 18, "cols": 6, "size": 128, "fps": 30.0},
	"death_smoke_skull": {"count": 18, "cols": 6, "size": 128, "fps": 30.0},
	"poison_bubbles": {"count": 24, "cols": 6, "size": 128, "fps": 30.0},
	"ice_hit": {"count": 18, "cols": 6, "size": 128, "fps": 30.0},
	"lightning_ice_hit": {"count": 18, "cols": 6, "size": 128, "fps": 30.0},
	"electric_burst": {"count": 16, "cols": 4, "size": 128, "fps": 30.0},
	"lightning_bolt": {"count": 18, "cols": 6, "size": 192, "h": 256, "fps": 36.0},
	# Binbun Stylized Hit FX (CC0, bản 3D) đã nướng sang sprite 2D; nền đen -> alpha theo độ sáng (luôn dùng additive)
	"bb_hit_1":    {"count": 19, "cols": 6, "size": 128, "fps": 30.0},
	"bb_hit_2":    {"count": 19, "cols": 6, "size": 128, "fps": 30.0},
	"bb_impact_1": {"count": 17, "cols": 6, "size": 128, "fps": 30.0},
	"bb_impact_2": {"count": 21, "cols": 6, "size": 128, "fps": 30.0},
	"bb_big_1":    {"count": 32, "cols": 6, "size": 128, "fps": 30.0},
	"bb_big_2":    {"count": 31, "cols": 6, "size": 128, "fps": 30.0},
	"px_circle_explosion": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_explosion": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_blue_circle": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_blue_oval": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_gas": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_gas_circle": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_two_colors": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_nuclear": {"count": 10, "cols": 6, "size": 256, "fps": 14.0},
	"px_fire": {"count": 6, "cols": 6, "size": 128, "fps": 10.0},
	"px_smoke": {"count": 6, "cols": 6, "size": 128, "fps": 8.0},
	"px_lightning_begin": {"count": 5, "cols": 6, "size": 64, "h": 193, "fps": 14.0},
	"px_lightning_cycle": {"count": 6, "cols": 6, "size": 64, "h": 193, "fps": 16.0},
	"px_lightning_end": {"count": 3, "cols": 6, "size": 64, "h": 193, "fps": 14.0},
	"px_lightning_spot": {"count": 4, "cols": 6, "size": 64, "fps": 14.0},
	"px_lightning_part": {"count": 3, "cols": 6, "size": 64, "fps": 14.0},
	# Vệt chém vàng pixel (4x4, khung 256, đã tách nền xanh; lưng cong quay sang phải = hướng đánh)
	"slash_gold": {"count": 16, "cols": 4, "size": 256, "fps": 40.0},
	# Melee (pixelfx, MIT), đã đổi sang tông vàng; khung vuông, TÂM khung = tâm mục tiêu (vệt chém nằm sẵn phía người đánh, quay mặt phải = hướng đánh)
	"ml_claw_swipe": {"count": 28, "cols": 6, "size": 126, "fps": 30.0, "ax": 38, "ay": 64},
	"ml_dagger_flurry": {"count": 30, "cols": 6, "size": 134, "fps": 30.0, "ax": 44, "ay": 63},
	"ml_double_slash": {"count": 25, "cols": 6, "size": 134, "fps": 30.0, "ax": 42, "ay": 62},
	"ml_hammer_smash": {"count": 61, "cols": 6, "size": 262, "fps": 30.0, "ax": 84, "ay": 136},
	"ml_heavy_cleave": {"count": 58, "cols": 6, "size": 232, "fps": 30.0, "ax": 78, "ay": 120},
	"ml_scythe_reap": {"count": 64, "cols": 6, "size": 246, "fps": 30.0, "ax": 64, "ay": 124},
	"ml_spear_sweep": {"count": 46, "cols": 6, "size": 282, "fps": 30.0, "ax": 98, "ay": 151},
	"ml_spin_slash": {"count": 25, "cols": 6, "size": 278, "fps": 30.0, "ax": 82, "ay": 140},
	"ml_sword_slash": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_fire": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_ice": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_energy": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_poison": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_death": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_sword_slash_holy": {"count": 24, "cols": 6, "size": 202, "fps": 30.0, "ax": 70, "ay": 87},
	"ml_thrust": {"count": 24, "cols": 6, "size": 178, "fps": 30.0, "ax": 72, "ay": 87},
	"ml_uppercut": {"count": 27, "cols": 6, "size": 172, "fps": 30.0, "ax": 59, "ay": 56},
	"ml_whip_crack": {"count": 27, "cols": 6, "size": 184, "fps": 30.0, "ax": 74, "ay": 89},
	# Projectiles (pixelfx, MIT): đạn bay lặp, ĐẦU ĐẠN nằm đúng tâm khung (quay quanh đầu đạn); hit = đoạn nổ của magic-missile, tâm khung = điểm nổ
	"pj_arrow": {"count": 18, "cols": 6, "size": 184, "h": 32, "fps": 30.0},
	"pj_bullet_tracer": {"count": 18, "cols": 6, "size": 368, "h": 44, "fps": 30.0},
	"pj_energy_disc": {"count": 15, "cols": 6, "size": 184, "h": 52, "fps": 30.0},
	"pj_laser_bolt": {"count": 15, "cols": 6, "size": 216, "h": 32, "fps": 30.0},
	"pj_plasma_shot": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_rocket": {"count": 36, "cols": 6, "size": 504, "h": 84, "fps": 30.0},
	"pj_magic_missile_hit": {"count": 33, "cols": 6, "size": 92, "h": 92, "fps": 30.0},
	# Moves (pixelfx, MIT): đòn đánh xuống đất/trời; khung chữ nhật, tâm ngang = điểm đánh, MÉP DƯỚI khung = mặt đất (+B px đệm); dùng pivot "bottom"
	"mv_holy_smite": {"count": 70, "cols": 8, "size": 184, "h": 178, "fps": 30.0},
	"mv_lightning_call": {"count": 71, "cols": 8, "size": 234, "h": 261, "fps": 30.0},
	"mv_earth_stomp": {"count": 91, "cols": 8, "size": 314, "h": 138, "fps": 30.0},
	"mv_ground_pound": {"count": 91, "cols": 8, "size": 272, "h": 176, "fps": 30.0},
	# ================= PIXELFX PACK 2 (xem vfx/VFX_NEW_GUIDE.md) =================
	"ar_arcane_missiles": {"count": 33, "cols": 6, "size": 298, "fps": 30.0, "ax": 126, "ay": 142},
	"ar_star_fall": {"count": 67, "cols": 8, "size": 194, "h": 155, "fps": 30.0},
	"ar_rune_circle": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_rune_circle_fire": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_rune_circle_ice": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_rune_circle_earth": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_rune_circle_holy": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_rune_circle_physical": {"count": 120, "cols": 8, "size": 114, "h": 84, "fps": 30.0},
	"ar_portal": {"count": 72, "cols": 8, "size": 142, "h": 110, "fps": 30.0},
	"fi_fireball": {"count": 36, "cols": 6, "size": 224, "h": 56, "fps": 30.0},
	"de_fireball": {"count": 36, "cols": 6, "size": 224, "h": 56, "fps": 30.0},
	"wave_fire": {"count": 8, "cols": 4, "size": 168, "h": 220, "fps": 14.0},
	"wave_ice": {"count": 8, "cols": 4, "size": 168, "h": 220, "fps": 14.0},
	"wave_terra": {"count": 8, "cols": 4, "size": 168, "h": 220, "fps": 14.0},
	"wave_death": {"count": 8, "cols": 4, "size": 168, "h": 220, "fps": 14.0},
	"wave_energy": {"count": 8, "cols": 4, "size": 168, "h": 220, "fps": 14.0},
	"fi_fire_tornado": {"count": 60, "cols": 8, "size": 104, "h": 143, "fps": 30.0},
	"fi_flame_pillar": {"count": 96, "cols": 8, "size": 172, "h": 234, "fps": 30.0},
	"fi_meteor": {"count": 111, "cols": 8, "size": 292, "h": 225, "fps": 30.0},
	"ho_blessing": {"count": 90, "cols": 8, "size": 48, "h": 123, "fps": 30.0},
	"ho_divine_shield": {"count": 72, "cols": 8, "size": 72, "h": 73, "fps": 30.0},
	"ho_feather_burst": {"count": 78, "cols": 8, "size": 160, "fps": 30.0, "ax": 79, "ay": 66},
	"ho_heal_aoe": {"count": 86, "cols": 8, "size": 226, "h": 115, "fps": 30.0},
	"ho_smite": {"count": 77, "cols": 8, "size": 182, "h": 177, "fps": 30.0},
	"ic_ice_lance": {"count": 24, "cols": 6, "size": 292, "h": 64, "fps": 30.0},
	"ic_ice_spikes": {"count": 89, "cols": 8, "size": 476, "h": 98, "fps": 30.0, "ax": 325},   # ax = tâm hàng gai trong khung (hàng gai lệch phải khung): để đặt đúng giữa ô khi trải kín vùng
	"ic_icicle_fall": {"count": 74, "cols": 8, "size": 134, "h": 115, "fps": 30.0},
	"ic_icicle_fall_aoe": {"count": 74, "cols": 8, "size": 134, "h": 115, "fps": 30.0},
	"ic_snowflake_burst": {"count": 94, "cols": 8, "size": 140, "h": 120, "fps": 30.0, "ax": 70, "ay": 59},
	"li_thunderclap": {"count": 55, "cols": 8, "size": 260, "h": 138, "fps": 30.0},
	"na_leaf_storm": {"count": 72, "cols": 8, "size": 104, "h": 92, "fps": 30.0},
	"na_quake": {"count": 90, "cols": 8, "size": 262, "h": 79, "fps": 30.0},
	"na_toxic_puddle": {"count": 120, "cols": 8, "size": 102, "h": 54, "fps": 30.0},
	"pk_coin_spin": {"count": 48, "cols": 8, "size": 38, "h": 37, "fps": 30.0},
	"pk_chest_open": {"count": 131, "cols": 8, "size": 172, "h": 77, "fps": 30.0},
	"sf_teleporter_pad": {"count": 72, "cols": 8, "size": 64, "h": 90, "fps": 30.0},
	"ex_cartoon_pow": {"count": 31, "cols": 6, "size": 184, "h": 144, "fps": 30.0, "ax": 92, "ay": 72},
	"na_root_snare": {"count": 80, "cols": 8, "size": 114, "h": 54, "fps": 30.0},
	# gai đất (earth-spike): 1 lần, 3,4s; khung 272x150, gai nằm giữa khung, mặt đất sát đáy -> pivot "bottom"
	"na_earth_spike": {"count": 103, "cols": 8, "size": 272, "h": 150, "fps": 30.0},
	"sh_shadow_tendrils": {"count": 89, "cols": 8, "size": 144, "h": 96, "fps": 30.0},
	"sh_necro_skulls": {"count": 90, "cols": 8, "size": 100, "h": 95, "fps": 30.0},
	"sp_summon_burst": {"count": 60, "cols": 8, "size": 174, "h": 112, "fps": 46.0},   # 60 khung đầu của sp_summon_rise (vòng ma thuật + nổ), mờ dần ở cuối: quái xuất hiện
	"sp_summon_rise": {"count": 135, "cols": 8, "size": 174, "h": 112, "fps": 30.0},
	"ui_level_up": {"count": 97, "cols": 8, "size": 156, "h": 135, "fps": 30.0},
	"st_bleeding": {"count": 72, "cols": 8, "size": 60, "h": 92, "fps": 30.0},
	"st_confused": {"count": 72, "cols": 8, "size": 60, "h": 140, "fps": 30.0},
	"st_sleep": {"count": 72, "cols": 8, "size": 68, "h": 148, "fps": 30.0},
	"st_slowed": {"count": 72, "cols": 8, "size": 64, "h": 136, "fps": 30.0},
	"st_stunned": {"count": 60, "cols": 8, "size": 60, "h": 112, "fps": 30.0},
	"mv_dash_strike": {"count": 30, "cols": 6, "size": 236, "fps": 30.0, "ax": 106, "ay": 107},
	"pj_plasma_shot_fire": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_ice": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_energy": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_earth": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_death": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_holy": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
	"pj_plasma_shot_physical": {"count": 24, "cols": 6, "size": 216, "h": 60, "fps": 30.0},
}

# Công thức từng loại spell đơn mục tiêu.
#
# Mỗi kind có thể có:
#   "projectile": đạn bay từ caster tới mục tiêu
#       type "sheet": đạn là sprite sheet lặp (key "sheet")
#       type "orb":   đạn là 1 texture tô màu (key "tex")
#       "size" (px), "speed" (px/giây), "color", "additive"
#       "trail": {tex, color, amount, life, size}  (vệt đuôi)
#   "bolt": tia sét tức thời (Line2D răng cưa)
#   "impact": danh sách lớp hiệu ứng khi chạm quái. Mỗi lớp là một trong:
#       {"sheet": tên, ...}   chạy sprite sheet 1 lần
#       {"tex": tên, ...}     texture "bật lên rồi tan"
#       {"burst": tên, ...}   hạt bắn tung tóe
#     key chung: size (px), color, additive, delay (giây), anchor ("art" = tâm hình vẽ thay cho tâm khung, cũng là tâm xoay; SHEETS có "ax"/"ay" = trọng tâm đo sẵn),
#                rot_rand (xoay ngẫu nhiên), face_dir (xoay theo hướng đánh)
#   "blood": true nếu muốn có máu văng (có thể tắt từng lần gọi bằng opts)
const KINDS := {
	# ---------- LỬA: quả cầu lửa bay + nổ ----------
	"fire": {
		"projectile": {
			"type": "sheet", "sheet": "fire_point", "size": 54.0, "speed": 560.0,
			"additive": true, "color": Color(1, 1, 1, 1),
			"trail": {"tex": "flame_01", "color": Color(1.0, 0.55, 0.15, 0.9),
				"amount": 16, "life": 0.35, "size": 30.0},
		},
		"impact": [
			{"sheet": "explosion", "size": 96.0, "rot_rand": true},
			{"tex": "spotlight_03", "size": 120.0, "color": Color(1, 0.7, 0.3, 0.9), "additive": true, "life": 0.25},
			{"burst": "flame_01", "amount": 8, "speed": 70.0, "life": 0.45, "size": 22.0,
				"color": Color(1.0, 0.6, 0.2, 0.9), "additive": true},
		],
	},
	# ---------- SÉT / ENERGY: tia tức thời + vòng điện ----------
	"energy": {
		# tia là ảnh sét (sheet lightning_bolt) kéo giãn nối người bắn -> mục tiêu; "width" = bề ngang tia (px thiết kế)
		"bolt": {"sheet": "lightning_bolt", "width": 100.0, "additive": true, "color": Color(1, 1, 1, 1)},
		"impact": [
			{"sheet": "electric_burst", "size": 120.0, "additive": true},
			{"burst": "star_04", "amount": 7, "speed": 110.0, "life": 0.35, "size": 18.0,
				"color": Color(0.7, 0.9, 1.0, 1.0), "additive": true},
		],
	},
	# ---------- SÉT TỪ TRỜI: tia giáng thẳng xuống đầu mục tiêu (bolt "sky" = độ cao px thiết kế) ----------
	"lightning_strike": {
		"impact": [
			{"sheet": "lightning_bolt", "size": 230.0, "additive": true, "pivot": "bottom", "offset": Vector2(0, 14), "color": Color(1.0, 1.0, 1.0, 1.0)},
			{"tex": "spotlight_03", "size": 260.0, "color": Color(0.75, 0.92, 1.0, 0.95), "additive": true, "life": 0.22},
			{"tex": "spark_06", "size": 130.0, "color": Color(0.8, 0.95, 1.0, 1.0), "additive": true, "life": 0.28, "rot_rand": true},
			{"tex": "spark_05", "size": 100.0, "color": Color(0.7, 0.9, 1.0, 1.0), "additive": true, "life": 0.3, "rot_rand": true, "delay": 0.08},
			{"burst": "star_04", "amount": 12, "speed": 160.0, "life": 0.4, "size": 18.0,
				"color": Color(0.8, 0.95, 1.0, 1.0), "additive": true},
		],
	},
	# ---------- BĂNG: cầu xanh + hơi lạnh ----------
	# ---------- BĂNG (gói ice_hit): băng đánh thẳng vào mục tiêu, không đường bay ----------
	"ice": {
		"impact": [
			{"sheet": "ice_hit", "size": 180.0, "additive": true},
			{"tex": "ice_spark_x", "size": 70.0, "color": Color(0.8, 0.95, 1.0, 1.0), "additive": true, "life": 0.25, "delay": 0.12, "rot_rand": true},
		],
	},
	# ---------- BĂNG (bản tinh thể, làm trước): cầu băng bay + tinh thể mọc ----------
	"ice_crystal": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 52.0, "speed": 500.0,
			"additive": true, "color": Color(0.55, 0.85, 1.0, 1.0),
			"trail": {"tex": "star_04", "color": Color(0.7, 0.92, 1.0, 0.9),
				"amount": 14, "life": 0.35, "size": 20.0},
		},
		"impact": [
			{"sheet": "lightning_ice_hit", "size": 140.0, "additive": true, "offset": Vector2(0, -4)},
			{"tex": "spark_x", "size": 70.0, "color": Color(0.8, 0.95, 1.0, 1.0), "additive": true, "life": 0.25, "delay": 0.1, "rot_rand": true},
		],
	},
	# ---------- MONK: vuốt hổ (Tiger Clash...): vệt vuốt lửa cam xoáy quanh mục tiêu, không đường bay ----------
	"tiger_claw": {
		"impact": [
			{"sheet": "tiger_claw_combo", "size": 150.0, "additive": true, "offset": Vector2(0, -4)},
			{"tex": "tiger_claw_fx", "size": 90.0, "color": Color(1.0, 0.75, 0.35, 0.9), "additive": true, "life": 0.3, "delay": 0.12, "rot_rand": true},
		],
	},
	# ---------- ĐỘC: bong bóng khí độc xanh lục nổi lên từ mặt đất (không đường bay) ----------
	"poison": {
		"impact": [
			{"sheet": "poison_bubbles", "size": 150.0, "additive": true, "offset": Vector2(0, -8)},
			{"tex": "poison_bubble", "size": 70.0, "color": Color(1, 1, 1, 0.7), "additive": true, "life": 0.4, "delay": 0.15},
		],
	},
	# ---------- DEATH (đầu lâu khói): khói đen + đầu lâu trắng bốc lên (blend thường, KHÔNG additive vì khói đen) ----------
	"death_skull": {
		"impact": [
			{"sheet": "death_smoke_skull", "size": 150.0, "additive": false, "offset": Vector2(0, -10)},
		],
	},
	# ---------- DEATH: cầu tím + khói ----------
	"death": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 52.0, "speed": 460.0,
			"additive": true, "color": Color(0.75, 0.3, 1.0, 1.0),
			"trail": {"tex": "smoke_03", "color": Color(0.45, 0.15, 0.65, 0.8),
				"amount": 14, "life": 0.4, "size": 34.0},
		},
		"impact": [
			{"sheet": "wavy_purple", "size": 92.0, "additive": true},
			{"tex": "magic_03", "size": 80.0, "color": Color(0.85, 0.5, 1.0, 1.0), "additive": true, "life": 0.3},
			{"burst": "smoke_03", "amount": 8, "speed": 50.0, "life": 0.6, "size": 30.0,
				"color": Color(0.4, 0.15, 0.55, 0.8), "additive": false},
		],
	},
	# ---------- ĐẤT / ĐỘC: cầu xanh lá + vòng độc + đất bắn ----------
	"earth": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 48.0, "speed": 480.0,
			"additive": true, "color": Color(0.45, 1.0, 0.3, 1.0),
			"trail": {"tex": "smoke_03", "color": Color(0.35, 0.75, 0.2, 0.85),
				"amount": 14, "life": 0.4, "size": 30.0, "additive": false},
		},
		"impact": [
			{"sheet": "electric_ring", "size": 90.0, "additive": true, "rot_rand": true,
				"color": Color(0.5, 1.0, 0.3, 1.0)},
			{"tex": "circle_05", "size": 80.0, "color": Color(0.55, 1.0, 0.35, 0.9), "additive": true, "life": 0.25},
			{"burst": "dirt_01", "amount": 8, "speed": 90.0, "life": 0.5, "size": 22.0,
				"color": Color(0.5, 0.75, 0.3, 1.0), "additive": false},
		],
	},
	# ---------- THÁNH: cầu vàng + sao lóe ----------
	"holy": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 48.0, "speed": 520.0,
			"additive": true, "color": Color(1.0, 0.9, 0.45, 1.0),
			"trail": {"tex": "star_04", "color": Color(1.0, 0.95, 0.6, 0.95),
				"amount": 14, "life": 0.35, "size": 20.0},
		},
		"impact": [
			{"sheet": "impact_white", "size": 84.0, "additive": true, "rot_rand": true,
				"color": Color(1.0, 0.9, 0.5, 1.0)},
			{"tex": "magic_03", "size": 96.0, "color": Color(1.0, 0.92, 0.55, 1.0), "additive": true, "life": 0.35},
			{"burst": "star_04", "amount": 8, "speed": 95.0, "life": 0.5, "size": 16.0,
				"color": Color(1.0, 0.95, 0.65, 1.0), "additive": true},
		],
	},
	# ---------- ĐÁNH THƯỜNG (va chạm vật lý) ----------
	"physical": {
		"impact": [
			{"sheet": "impact_white", "size": 70.0, "additive": true, "rot_rand": true,
				"color": Color(1.0, 0.95, 0.8, 1.0)},
			{"burst": "star_04", "amount": 5, "speed": 100.0, "life": 0.28, "size": 14.0,
				"color": Color(1.0, 0.9, 0.6, 1.0), "additive": true},
		],
		"blood": true,
	},
	# ---------- ĐÁNH THƯỜNG bằng vũ khí thường: chỉ va chạm trắng, không máu, không hạt ----------
	"basic_hit": {
		"impact": [
			{"sheet": "impact_white", "size": 70.0, "additive": true, "rot_rand": true,
				"color": Color(1.0, 0.95, 0.8, 1.0)},
		],
	},
	# ---------- ĐÁNH THƯỜNG trượt / bị chặn hết: một đám khói nhỏ ----------
	"basic_miss": {
		"impact": [
			{"tex": "smoke_03", "size": 64.0, "color": Color(0.85, 0.85, 0.85, 0.75), "additive": false,
				"life": 0.4, "rot_rand": true},
		],
	},
	# ---------- BINBUN HIT FX: va chạm sao / nổ / mảnh vỡ (đã nướng từ 3D) ----------
	"bb_hit_1":    {"impact": [{"sheet": "bb_hit_1", "size": 96.0, "additive": true}]},
	"bb_hit_2":    {"impact": [{"sheet": "bb_hit_2", "size": 110.0, "additive": true}]},
	"bb_impact_1": {"impact": [{"sheet": "bb_impact_1", "size": 120.0, "additive": true, "rot_rand": true}]},
	"bb_impact_2": {"impact": [{"sheet": "bb_impact_2", "size": 130.0, "additive": true, "rot_rand": true}]},
	"bb_big_1":    {"impact": [{"sheet": "bb_big_1", "size": 190.0, "additive": true}]},
	"bb_big_2":    {"impact": [{"sheet": "bb_big_2", "size": 200.0, "additive": true}]},
	# ---------- PIXEL (sheet px_*): spell đơn mục tiêu. Giữ đạn bay của bản cũ, chỉ đổi hiệu ứng trúng ----------
	"fire_px": {
		"projectile": {
			"type": "sheet", "sheet": "fire_point", "size": 54.0, "speed": 560.0,
			"additive": true, "color": Color(1, 1, 1, 1),
			"trail": {"tex": "flame_01", "color": Color(1.0, 0.55, 0.15, 0.9),
				"amount": 16, "life": 0.35, "size": 30.0},
		},
		"impact": [{"sheet": "wave_fire", "size": 76.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 22)}],   # trúng đích: đám cháy wave_fire (thay px_circle_explosion)
	},
	"ice_px": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 52.0, "speed": 500.0,
			"additive": true, "color": Color(0.55, 0.85, 1.0, 1.0),
			"trail": {"tex": "star_04", "color": Color(0.7, 0.92, 1.0, 0.9),
				"amount": 14, "life": 0.35, "size": 20.0},
		},
		"impact": [{"sheet": "px_blue_circle", "size": 240.0, "additive": false}],
	},
	"poison_px": {
		"impact": [{"sheet": "px_gas", "size": 240.0, "additive": false}],
	},
	# ---------- CHÉM: vệt cong theo hướng đánh ----------
	"slash_gold": {
		"impact": [
			{"sheet": "slash_gold", "size": 150.0, "additive": false, "face_dir": true},
		],
		"blood": true,
	},
	# ---------- MELEE (pixelfx, vàng): vệt chém theo hướng đánh, blend thường để giữ màu pixel ----------
	"ml_claw_swipe": {"impact": [{"sheet": "ml_claw_swipe", "size": 202.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_dagger_flurry": {"impact": [{"sheet": "ml_dagger_flurry", "size": 214.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_double_slash": {"impact": [{"sheet": "ml_double_slash", "size": 214.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_hammer_smash": {"impact": [{"sheet": "ml_hammer_smash", "size": 419.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_heavy_cleave": {"impact": [{"sheet": "ml_heavy_cleave", "size": 371.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_scythe_reap": {"impact": [{"sheet": "ml_scythe_reap", "size": 394.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_spear_sweep": {"impact": [{"sheet": "ml_spear_sweep", "size": 451.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_spin_slash": {"impact": [{"sheet": "ml_spin_slash", "size": 445.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash": {"impact": [{"sheet": "ml_sword_slash", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_fire": {"impact": [{"sheet": "ml_sword_slash_fire", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_ice": {"impact": [{"sheet": "ml_sword_slash_ice", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_energy": {"impact": [{"sheet": "ml_sword_slash_energy", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_poison": {"impact": [{"sheet": "ml_sword_slash_poison", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_death": {"impact": [{"sheet": "ml_sword_slash_death", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_sword_slash_holy": {"impact": [{"sheet": "ml_sword_slash_holy", "size": 484.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_thrust": {"impact": [{"sheet": "ml_thrust", "size": 285.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_uppercut": {"impact": [{"sheet": "ml_uppercut", "size": 275.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	"ml_whip_crack": {"impact": [{"sheet": "ml_whip_crack", "size": 294.0, "additive": false, "face_dir": true, "anchor": "art"}]},
	# ---------- PROJECTILES (pixelfx): đạn bay + hiệu ứng trúng có sẵn của kit ----------
	"pj_arrow": {
		"projectile": {"type": "sheet", "sheet": "pj_arrow", "size": 258.0, "speed": 760.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true}],
	},
	"pj_bullet_tracer": {
		"projectile": {"type": "sheet", "sheet": "pj_bullet_tracer", "size": 515.0, "speed": 1100.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true}],
	},
	"pj_laser_bolt": {
		"projectile": {"type": "sheet", "sheet": "pj_laser_bolt", "size": 302.0, "speed": 1000.0, "additive": true, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true}],
	},
	"pj_energy_disc": {
		"projectile": {"type": "sheet", "sheet": "pj_energy_disc", "size": 258.0, "speed": 620.0, "additive": true, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "electric_burst", "size": 100.0, "additive": true}],
	},
	"pj_plasma_shot": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot", "size": 302.0, "speed": 720.0, "additive": true, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "electric_burst", "size": 100.0, "additive": true}],
	},
	"pj_rocket": {
		"projectile": {"type": "sheet", "sheet": "pj_rocket", "size": 706.0, "speed": 640.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "explosion", "size": 110.0, "rot_rand": true}],
	},
	"pj_magic_missile": {
		"projectile": {
			"type": "orb", "tex": "circle_05", "size": 44.0, "speed": 520.0,
			"additive": true, "color": Color(0.8, 0.45, 1.0, 1.0),
			"trail": {"tex": "star_04", "color": Color(0.85, 0.6, 1.0, 0.9), "amount": 14, "life": 0.35, "size": 18.0},
		},
		"impact": [{"sheet": "pj_magic_missile_hit", "size": 166.0, "additive": true}],
	},
	# ---------- MOVES (pixelfx): đòn giáng xuống mục tiêu; chạy ~3-4 giây, đã cắt bỏ đoạn dồn lực đầu clip: đòn trúng ở ~0.2-0.3s ----------
	"mv_holy_smite": {"impact": [{"sheet": "mv_holy_smite", "size": 294.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 62)}]},  # cột sáng thánh giáng xuống (đòn trúng ~0.25s)
	"mv_lightning_call": {"impact": [{"sheet": "mv_lightning_call", "size": 374.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 67)}]},  # sét từ trời đánh xuống (đòn trúng ~0.3s)
	"mv_earth_stomp": {"impact": [{"sheet": "mv_earth_stomp", "size": 502.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 35)}]},  # gai đất trồi lên (đòn trúng ~0.2s)
	"mv_ground_pound": {"impact": [{"sheet": "mv_ground_pound", "size": 435.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 70)}]},  # sóng đập đất + khói quanh điểm đánh (đòn trúng ~0.2s)
	"slash": {
		"impact": [
			{"tex": "slash_03", "size": 116.0, "color": Color(1, 1, 1, 1), "additive": true,
				"life": 0.22, "face_dir": true, "sweep": 14.0},
			{"tex": "slash_03", "size": 90.0, "color": Color(1.0, 0.85, 0.5, 0.8), "additive": true,
				"life": 0.26, "face_dir": true, "sweep": 22.0, "delay": 0.04},
			{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true,
				"color": Color(1.0, 0.95, 0.8, 1.0)},
		],
		"blood": true,
	},
	# ================= PIXELFX PACK 2 (arcane / fire / holy / ice / nature / shadow / status / ...) - xem vfx/VFX_NEW_GUIDE.md =================
	# --- Spell đơn mục tiêu ---
	"ar_arcane_missiles": {"impact": [{"sheet": "ar_arcane_missiles", "size": 387.0, "additive": false, "anchor": "art", "face_dir": true}]},   # energy: 4 phi tiêu tím hội tụ + nổ vòng (đoạn cuối clip, bay tới từ phía người cast)
	"mv_dash_strike": {"impact": [{"sheet": "mv_dash_strike", "size": 378.0, "additive": false, "anchor": "art", "face_dir": true}]},   # monk: lướt tới chém
	"fi_fireball": {
		"projectile": {"type": "sheet", "sheet": "fi_fireball", "size": 246.0, "speed": 560.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [
			{"sheet": "explosion", "size": 96.0, "rot_rand": true},
			{"tex": "spotlight_03", "size": 120.0, "color": Color(1, 0.7, 0.3, 0.9), "additive": true, "life": 0.25},
			{"burst": "flame_01", "amount": 8, "speed": 70.0, "life": 0.45, "size": 22.0,
				"color": Color(1.0, 0.6, 0.2, 0.9), "additive": true},
		],
	},   # fire đơn hồi nhanh: cầu lửa bay lặp + nổ
	"de_fireball": {
		"projectile": {"type": "sheet", "sheet": "de_fireball", "size": 246.0, "speed": 560.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "sh_shadow_tendrils", "size": 230.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 51)}],
	},   # death đơn hồi nhanh: cầu lửa đen trắng + xúc tu bóng tối ở chỗ trúng
	"fi_fire_tornado": {"impact": [{"sheet": "fi_fire_tornado", "size": 166.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 33), "loop": true, "duration": 2.4, "fade": 0.3}]},   # fire đơn dame to hồi lâu: lốc lửa lặp 2,4 giây
	"ic_ice_lance": {
		"projectile": {"type": "sheet", "sheet": "ic_ice_lance", "size": 321.0, "speed": 720.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "ic_snowflake_burst", "size": 196.0, "additive": false, "anchor": "art"}],
	},   # ice đơn cast nhanh: giáo băng bay lặp + bông tuyết nổ trên quái
	"ic_icicle_fall": {"impact": [{"sheet": "ic_icicle_fall", "size": 214.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 43)}]},   # ice đơn dame cast lâu: trụ băng rơi từ trời (giống lightning-call)
	"na_leaf_storm": {"impact": [{"sheet": "na_leaf_storm", "size": 166.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 25), "loop": true, "duration": 1.8, "fade": 0.3}]},   # earth đơn: lốc lá quanh mục tiêu
	"ex_cartoon_pow": {"impact": [{"sheet": "ex_cartoon_pow", "size": 120.0, "additive": false, "anchor": "art"}]},   # chữ POW! truyện tranh (không xoay theo hướng đánh): Spiritual Outburst, mỗi mục tiêu một cái
	"fi_flame_pillar": {"impact": [{"sheet": "fi_flame_pillar", "size": 103.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 28)}]},   # fire đơn: cột lửa trồi lên tại mục tiêu (AREAS cùng tên cho fire wave)
	"na_root_snare": {"impact": [{"sheet": "na_root_snare", "size": 182.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38)}]},   # earth: rễ cây trói trồi lên (AREAS cùng tên: mỗi ô một cụm rễ)
	"sh_shadow_tendrils": {"impact": [{"sheet": "sh_shadow_tendrils", "size": 230.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 51)}]},   # death: xúc tu bóng tối trồi lên tại mục tiêu
	"sh_necro_skulls": {"impact": [{"sheet": "sh_necro_skulls", "size": 160.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 24), "loop": true, "duration": 2.2, "fade": 0.3}]},   # death đơn: đầu lâu đen trắng xoay quanh mục tiêu
	"na_earth_spike": {"impact": [{"sheet": "na_earth_spike", "size": 240.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 17)}]},   # earth đơn (Strong/Ultimate Terra Strike): gai đất trồi lên tại mục tiêu; bản vùng: AREAS cùng tên
	"ho_smite": {"impact": [{"sheet": "ho_smite", "size": 146.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 37)}]},   # holy: cột sáng giáng xuống (bản AOE rơi ngẫu nhiên: AREAS ho_smite)
	# --- Hồi máu / buff bản thân (cần VfxBridge xử lý heal/buff: xem VFX_NEW_GUIDE.md mục 6) ---
	"ho_blessing": {"impact": [{"sheet": "ho_blessing", "size": 85.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 50), "loop": true, "duration": 1.8, "fade": 0.3}]},   # heal bản thân
	"ho_divine_shield": {"impact": [{"sheet": "ho_divine_shield", "size": 86.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 30), "loop": true, "duration": 3.0, "fade": 0.3}]},   # tăng giáp bản thân
	"ho_feather_burst": {"impact": [{"sheet": "ho_feather_burst", "size": 192.0, "additive": false, "anchor": "art"}]},   # buff có ích bản thân (chùm lông vũ)
	"ho_heal_aoe": {"impact": [{"sheet": "ho_heal_aoe", "size": 226.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 44)}]},   # heal AOE (AREAS cùng tên cho spell nhiều ô)
	# --- Cast / cổng / hồi sinh: hiệu ứng LẶP, dùng fx.start_loop(kind, parent, pos) rồi fx.stop_loop(node) ---
	"ar_rune_circle": {"impact": [{"sheet": "ar_rune_circle", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},   # vòng rune lúc cast spell 2s (màu theo element: _fire _ice _earth _holy _physical; không hậu tố = energy tím)
	"ar_rune_circle_fire": {"impact": [{"sheet": "ar_rune_circle_fire", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},
	"ar_rune_circle_ice": {"impact": [{"sheet": "ar_rune_circle_ice", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},
	"ar_rune_circle_earth": {"impact": [{"sheet": "ar_rune_circle_earth", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},
	"ar_rune_circle_holy": {"impact": [{"sheet": "ar_rune_circle_holy", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},
	"ar_rune_circle_physical": {"impact": [{"sheet": "ar_rune_circle_physical", "size": 137.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 38), "loop": true}]},
	"ar_portal": {"impact": [{"sheet": "ar_portal", "size": 170.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 25), "loop": true}]},   # cổng dịch chuyển (lặp)
	"sf_teleporter_pad": {"impact": [{"sheet": "sf_teleporter_pad", "size": 77.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 27), "loop": true}]},   # animation teleport (lặp)
	# --- Hiệu ứng trên ô: FIELD (rune lửa/điện/độc), spawn, nhặt đồ, UI ---
	"na_quake": {"impact": [{"sheet": "na_quake", "size": 105.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 29)}]},   # FIELD lửa: than hồng trên mặt đất (1 ô)
	"li_thunderclap": {"impact": [{"sheet": "li_thunderclap", "size": 117.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 44)}]},   # FIELD điện: nổ điện trên mặt đất (1 ô; phát lại mỗi 1,8s)
	"na_toxic_puddle": {"impact": [{"sheet": "na_toxic_puddle", "size": 102.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 22), "loop": true}]},   # FIELD độc: vũng độc lặp (1 ô)
	"sp_summon_burst": {"impact": [{"sheet": "sp_summon_burst", "size": 300.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 45)}]},   # quái xuất hiện trên map (VfxBridge.on_creature_spawn)
	"sp_summon_rise": {"impact": [{"sheet": "sp_summon_rise", "size": 244.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 43)}]},   # triệu hồi quái (spawn) tại ô
	"ui_level_up": {"impact": [{"sheet": "ui_level_up", "size": 203.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 44)}]},   # lên cấp: đặt tại chân nhân vật
	"pk_chest_open": {"impact": [{"sheet": "pk_chest_open", "size": 172.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 28)}]},   # hòm rơi ra từ quái
	"pk_coin_spin": {"impact": [{"sheet": "pk_coin_spin", "size": 30.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 16), "loop": true}]},   # đồng vàng xoay (lặp)
	# --- Trạng thái: LẶP, pivot = điểm gắn (đầu: ngay trên đỉnh đầu; bleeding: giữa thân). fx.start_loop rồi stop_loop khi hết trạng thái ---
	"st_bleeding": {"impact": [{"sheet": "st_bleeding", "size": 48.0, "additive": false, "loop": true}]},   # trên người
	"st_confused": {"impact": [{"sheet": "st_confused", "size": 48.0, "additive": false, "loop": true}]},   # trên đầu
	"st_sleep": {"impact": [{"sheet": "st_sleep", "size": 54.0, "additive": false, "loop": true}]},   # trên đầu, ngủ trên giường
	"st_slowed": {"impact": [{"sheet": "st_slowed", "size": 51.0, "additive": false, "loop": true}]},   # trên đầu
	"st_stunned": {"impact": [{"sheet": "st_stunned", "size": 48.0, "additive": false, "loop": true}]},   # trên đầu
	# --- Đạn đánh thường của wand/rod, đổi màu theo thuộc tính (đạn bay lặp + va chạm tô màu) ---
	"pj_plasma_shot_fire": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_fire", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.6, 0.25, 1)}],
	},
	"pj_plasma_shot_ice": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_ice", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(0.7, 0.9, 1.0, 1)}],
	},
	"pj_plasma_shot_energy": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_energy", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(0.7, 0.75, 1.0, 1)}],
	},
	"pj_plasma_shot_earth": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_earth", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(0.6, 1.0, 0.4, 1)}],
	},
	"pj_plasma_shot_death": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_death", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(0.8, 0.5, 1.0, 1)}],
	},
	"pj_plasma_shot_holy": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_holy", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.95, 0.6, 1)}],
	},
	"pj_plasma_shot_physical": {
		"projectile": {"type": "sheet", "sheet": "pj_plasma_shot_physical", "size": 302.0, "speed": 620.0, "additive": false, "color": Color(1, 1, 1, 1)},
		"impact": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(1, 1, 1, 1)}],
	},
}


# Spell VÙNG (AOE): hiệu ứng NHẸ trên TỪNG Ô của vùng, lan dần ra (sóng) thay vì một hiệu ứng nặng.
#   "tile":   danh sách lớp vẽ trên mỗi ô (cùng cú pháp lớp như "impact" ở trên; nên chỉ dùng sheet/tex, KHÔNG dùng burst vì có thể ~100 ô)
#   "center": lớp bổ sung ở TÂM vùng, chỉ dùng khi vùng là quả cầu rơi xa người cast (mode "ball")
#   "step":   giây trễ cho mỗi ô khoảng cách tính từ điểm bắt đầu lan (0 = nổ cùng lúc)
# Kiểu nào không có trong AREAS thì spell vùng của kiểu đó rơi về hiệu ứng cũ (khối màu tạm).
const _PHYS_AREA := {
	"step": 0.04,
	"tile": [
		{"sheet": "impact_white", "size": 70.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.95, 0.8, 1.0)},
	],
	"center": [
		{"sheet": "big_hit", "size": 140.0, "additive": true, "color": Color(1.0, 0.95, 0.8, 1.0)},
	],
}

const AREAS := {
	"fire": {
		"step": 0.045,
		"tile": [
			{"sheet": "fire_point", "size": 80.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.62, 0.28, 1.0)},
		],
		"center": [
			{"sheet": "explosion", "size": 170.0, "rot_rand": true},
			{"tex": "spotlight_03", "size": 220.0, "color": Color(1, 0.7, 0.3, 0.9), "additive": true, "life": 0.3},
		],
	},
	"energy": {
		"step": 0.04,
		"tile": [
			{"sheet": "electric_burst", "size": 78.0, "additive": true, "rot_rand": true},
		],
		"center": [
			{"sheet": "electric_burst", "size": 180.0, "additive": true},
		],
	},
	"ice": {
		"step": 0.05,
		"tile": [
			{"sheet": "ice_hit", "size": 84.0, "additive": true, "rot_rand": true},
		],
		"center": [
			{"sheet": "ice_hit", "size": 180.0, "additive": true},
		],
	},
	"ice_crystal": {
		"step": 0.05,
		"tile": [
			{"sheet": "wavy_blue", "size": 86.0, "additive": true, "color": Color(0.6, 0.85, 1.0, 1.0)},
		],
		"center": [
			{"tex": "star_08", "size": 150.0, "color": Color(0.75, 0.95, 1.0, 1.0), "additive": true, "life": 0.35, "rot_rand": true},
			{"sheet": "wavy_blue", "size": 130.0, "additive": true},
		],
	},
	"poison": {
		"step": 0.05,
		"tile": [
			{"sheet": "poison_bubbles", "size": 84.0, "additive": true, "rot_rand": false},
		],
		"center": [
			{"sheet": "poison_bubbles", "size": 180.0, "additive": true},
		],
	},
	"death_skull": {
		"step": 0.05,
		"tile": [
			{"sheet": "death_smoke_skull", "size": 80.0, "additive": false},
		],
		"center": [
			{"sheet": "death_smoke_skull", "size": 180.0, "additive": false},
		],
	},
	"death": {
		"step": 0.05,
		"tile": [
			{"sheet": "wavy_purple", "size": 86.0, "additive": true},
		],
		"center": [
			{"tex": "magic_03", "size": 130.0, "color": Color(0.85, 0.5, 1.0, 1.0), "additive": true, "life": 0.35},
			{"sheet": "wavy_purple", "size": 130.0, "additive": true},
		],
	},
	"earth": {
		"step": 0.05,
		"tile": [
			{"sheet": "electric_ring", "size": 70.0, "additive": true, "rot_rand": true, "color": Color(0.5, 1.0, 0.3, 1.0)},
			{"tex": "dirt_01", "size": 64.0, "color": Color(0.5, 0.75, 0.3, 1.0), "life": 0.4, "rot_rand": true},
		],
		"center": [
			{"sheet": "electric_ring", "size": 160.0, "additive": true, "rot_rand": true, "color": Color(0.5, 1.0, 0.3, 1.0)},
			{"tex": "circle_05", "size": 150.0, "color": Color(0.55, 1.0, 0.35, 0.9), "additive": true, "life": 0.3},
		],
	},
	"holy": {
		"step": 0.045,
		"tile": [
			{"sheet": "impact_white", "size": 78.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.9, 0.5, 1.0)},
			{"tex": "magic_03", "size": 70.0, "color": Color(1.0, 0.92, 0.55, 1.0), "additive": true, "life": 0.3},
		],
		"center": [
			{"tex": "magic_03", "size": 160.0, "color": Color(1.0, 0.92, 0.55, 1.0), "additive": true, "life": 0.4},
			{"sheet": "impact_white", "size": 150.0, "additive": true, "color": Color(1.0, 0.9, 0.5, 1.0)},
		],
	},
	# PIXEL (px_*): spell vùng, sóng lan trên mặt đất
	"fire_px": {
		"step": 0.06,
		"tile": [{"sheet": "wave_fire", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],   # thay px_explosion
		"center": [{"sheet": "wave_fire", "size": 120.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 34)}],   # thay px_circle_explosion
	},
	"ice_px": {
		"step": 0.05,
		"tile": [{"sheet": "px_blue_oval", "size": 100.0, "additive": false}],
		"center": [{"sheet": "px_blue_circle", "size": 200.0, "additive": false}],
	},
	"poison_px": {
		"step": 0.05,
		"tile": [{"sheet": "px_gas_circle", "size": 100.0, "additive": false}],
		"center": [{"sheet": "px_gas_circle", "size": 200.0, "additive": false}],
	},
	# ---------- SPELL VÙNG của knight: hiệu ứng nhẹ trên từng ô + MỘT hiệu ứng lớn tại người cast ("origin") ----------
	# "origin": lớp chạy 1 lần tại người cast; "fwd" = đẩy tâm khung tới trước theo hướng đánh (px thiết kế) để gốc vệt chém nằm đúng người cast
	"ml_spin_slash": {
		"step": 0.04,
		"tile": [{"sheet": "impact_white", "size": 56.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.95, 0.8, 1.0)}],
		"origin": [{"sheet": "ml_spin_slash", "size": 445.0, "additive": false, "anchor": "art"}],   # CỐ ĐỊNH quanh người cast (không xoay theo hướng, không đẩy ra trước): Berserk, Fierce Berserk, Sweeping Takedown
	},
	"ml_double_slash": {
		"step": 0.04,
		"tile": [{"sheet": "impact_white", "size": 56.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.95, 0.8, 1.0)}],
		"origin": [{"sheet": "ml_double_slash", "size": 214.0, "additive": false, "face_dir": true, "fwd": 99.0}],
	},
	"ml_scythe_reap": {   # Front Sweep: một nhát liềm quét trước mặt người cast
		"origin": [{"sheet": "ml_scythe_reap", "size": 394.0, "additive": false, "face_dir": true, "anchor": "art"}],
	},
	"ml_dagger_flurry": {   # Flurry of Blows (monk, vùng): chuỗi dao quanh người cast
		"origin": [{"sheet": "ml_dagger_flurry", "size": 214.0, "additive": false, "face_dir": true, "anchor": "art"}],
	},
	"mv_ground_pound": {
		"step": 0.05,
		"tile": [{"sheet": "impact_white", "size": 60.0, "additive": true, "rot_rand": true, "color": Color(1.0, 0.95, 0.8, 1.0)}],
		"origin": [{"sheet": "mv_ground_pound", "size": 435.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 70)}],
	},
	"physical": _PHYS_AREA,
	"slash": _PHYS_AREA,
	# ================= PIXELFX PACK 2: spell vùng. Khóa mới (vfx_manager.cast_area): "scatter" (thả ngẫu nhiên khắp vùng), "centroid" (1 lần tại tâm vùng), "mirror" (lật theo hướng) =================
	"fi_flame_pillar": {   # fire wave: mỗi ô một cột lửa, trễ theo khoảng cách -> sóng trước sau
		"step": 0.12,
		"tile": [{"sheet": "fi_flame_pillar", "size": 103.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 28)}],
	},
	"wave_fire": {   # Fire Wave / Great Fire Wave: mỗi ô một đám cháy (8 khung), trễ theo khoảng cách -> sóng lửa lan ra
		"step": 0.08,
		"tile": [{"sheet": "wave_fire", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],
	},
	"wave_ice": {   # Ice wave: giống wave_fire (8 khung 168x220, size 72, step 0,08)
		"step": 0.08,
		"tile": [{"sheet": "wave_ice", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],
	},
	"wave_terra": {   # Terra wave: giống wave_fire (8 khung 168x220, size 72, step 0,08)
		"step": 0.08,
		"tile": [{"sheet": "wave_terra", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],
	},
	"wave_death": {   # Death wave: giống wave_fire (8 khung 168x220, size 72, step 0,08)
		"step": 0.08,
		"tile": [{"sheet": "wave_death", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],
	},
	"wave_energy": {   # Energy wave: giống wave_fire (8 khung 168x220, size 72, step 0,08)
		"step": 0.08,
		"tile": [{"sheet": "wave_energy", "size": 72.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 21)}],
	},
	"fi_fire_tornado": {   # fire wave: mỗi ô một lốc lửa, trễ theo khoảng cách
		"step": 0.12,
		"tile": [{"sheet": "fi_fire_tornado", "size": 120.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 24)}],
	},
	"fi_meteor": {   # Hell's Core: thiên thạch rơi ngẫu nhiên liên tục phủ kín vùng + than hồng trên mặt đất
		"scatter": [
			{"sheet": "fi_meteor", "size": 234.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 34), "per_tile": 0.3, "max": 24, "duration": 3.5, "jitter": 0.5},
			{"sheet": "na_quake", "size": 262.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 29), "per_tile": 0.12, "max": 8, "duration": 3.0, "jitter": 0.5},
		],
	},
	"ar_star_fall": {   # Rage of the Skies: sao băng energy rơi ngẫu nhiên liên tục phủ kín vùng
		"scatter": [{"sheet": "ar_star_fall", "size": 155.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 30), "per_tile": 0.35, "max": 30, "duration": 3.0, "jitter": 0.5}],
	},
	"ho_smite": {   # holy AOE: cột sáng giáng ngẫu nhiên phủ kín vùng
		"scatter": [{"sheet": "ho_smite", "size": 146.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 37), "per_tile": 0.3, "max": 24, "duration": 3.0, "jitter": 0.5}],
	},
	"ic_icicle_fall_aoe": {   # ice AOE: trụ băng rơi ngẫu nhiên phủ kín vùng
		"scatter": [{"sheet": "ic_icicle_fall_aoe", "size": 107.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 28), "per_tile": 0.35, "max": 30, "duration": 3.0, "jitter": 0.5}],
	},
	"ic_ice_spikes": {   # ice wave: MỖI Ô một hàng gai băng (phủ kín vùng wave), lan dần từ người cast; art nhìn ngang: lật theo hướng trái/phải
		"step": 0.05,
		"tile": [{"sheet": "ic_ice_spikes", "size": 230.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 14), "mirror": true}],
	},
	"li_thunderclap": {   # energy wave / AOE đất (Energy Wave, Energy Beam, rune điện...): mỗi ô một vụ nổ điện trên mặt đất, lan dần từ người cast
		"step": 0.05,
		"tile": [{"sheet": "li_thunderclap", "size": 117.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 44)}],
	},
	"na_root_snare": {   # earth wave / AOE nhỏ: mỗi ô một cụm rễ trồi lên, lan dần từ người cast
		"step": 0.07,
		"tile": [{"sheet": "na_root_snare", "size": 110.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 23)}],
	},
	"na_root_snare_big": {   # earth AOE lớn (Wrath of Nature, Terra Burst): rễ trồi ngẫu nhiên khắp vùng
		"scatter": [{"sheet": "na_root_snare", "size": 110.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 23), "per_tile": 0.5, "max": 40, "duration": 1.4, "jitter": 0.5}],
	},
	"na_earth_spike": {   # earth wave (Terra Wave): MỖI Ô một gai đất (phủ kín vùng), lan dần từ người cast
		"step": 0.06,
		"tile": [{"sheet": "na_earth_spike", "size": 190.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 13)}],
	},
	"sh_shadow_tendrils": {   # death wave / AOE: xúc tu bóng tối trồi lên trên từng ô
		"step": 0.06,
		"tile": [{"sheet": "sh_shadow_tendrils", "size": 150.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 33)}],
	},
	"ho_heal_aoe": {   # heal AOE: vòng hồi máu tại tâm vùng
		"centroid": [{"sheet": "ho_heal_aoe", "size": 226.0, "additive": false, "pivot": "bottom", "offset": Vector2(0, 44)}],
	},
}