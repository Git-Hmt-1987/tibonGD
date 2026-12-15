class_name VocSprite
extends RefCounted
## Animation 4 vocation từ sprite sheet (thay KnightSprite.gd). Mỗi vocation có 1 sheet lưới 4 cột; cấu hình ở SPECS.
## Trạng thái: IDLE / WALK / ATTACK (đánh thường, effect `hit` có `from`) / CAST (spell, gói `fx`) / DEAD.
## Mọi chỗ "đoán" hướng/hàng nằm trong SPECS — hình nhìn sai hướng hay sai hàng thì chỉ sửa ở đó.
##
## Khóa tùy chọn trong SPECS (có mặc định, các vocation cũ không cần khai báo):
##   flip (true)            : false = sheet có đủ 4 hướng riêng -> KHÔNG lật ngang (Paladin mới).
##   idle_n/idle_fps        : số khung + tốc độ idle (mặc định 4 khung, IDLE_FPS).
##   walk_n/walk_fps        : số khung + tốc độ đi (mặc định 4 khung, WALK_FPS). Chu kỳ chạy liên tục, không reset mỗi bước.
##   attack_first           : khung bắt đầu của lần đánh (bỏ phần giương cung, vì server báo đòn đã trúng/bắn ngay).
##   attack_time/cast_time  : giây cho 1 lần đánh / thi pháp (mặc định ATTACK_TIME / CAST_TIME).
##   attack_path/attack_cell/attack_feet : đòn đánh nằm ở atlas RIÊNG với kích thước ô khác (Druid: 192px, vì có hiệu ứng rộng);
##                            không khai báo thì dùng chung atlas/ô/chân với các trạng thái khác. Hàng `attack` tính theo atlas riêng đó.
##   dead_fallback          : không có asset gục -> xoay khung idle xuống 90° nằm ngang (tạo 1 lần khi nạp texture).
##
## Paladin + Druid (atlas 64px, đóng gói bằng tools/pack_frames.py): hàng 0-3 idle, 4-7 đi, 8-11 đánh (13 khung; Paladin thả tên ở khung 9,
##   Druid phóng lao rời tay ở khung 10), 12-15 thi pháp (7 khung); mỗi nhóm 4 hàng theo thứ tự xuống, lên, trái, phải.
##
## Spec "v2" (cả 5 vocation hiện tại): atlas do tools/build_vocation_atlas.py đóng gói; SPECS[voc]["clips"][clip] = danh sách BIẾN THỂ,
##   mỗi biến thể = {góc nhìn: [hàng, số khung]}. Góc nhìn S / E / P / NE / N (xem comment trong SPECS[3]); thiếu góc nào thì tự lấy góc gần nhất.
##   clip: idle · walk (0 = chạy, 1 = đi chậm) · attack · cast (xoay vòng theo `variant`) · hurt · dead · cheer. Thời gian: idle_fps, attack_times[], cast_times[], dead_time, cheer_time.
##
## Layout CHUẨN của cả 5 vocation (sprites/vocation/<tên>_m.png, 352x1056 = 4 cột x 12 hàng, ô 88px, hàng ngang nhìn PHẢI):
##   hàng 0/1/2 idle xuống/lên/ngang · 3/4/5 đi xuống/lên/ngang · 6/7/8 đánh xuống/lên/ngang (4 khung)
##   hàng 9/10/11 ngồi câu cá (1 khung/hàng, chưa dùng — khóa "fish" trong SPECS). Thi pháp dùng chung hàng đánh. Chưa có hình gục -> dead_fallback.
##   File: knight_m=Knight, paladin_m=Paladin, mage_m=Sorcerer, socerrer_m=Druid, monk_m=Monk.

## 0-3 = 4 hướng cũ (quái / NPC / vocation spec cũ). 4-7 = hướng chéo: chỉ vocation spec "v2" dùng, vocation khác tự rút về S/N.
enum Dir { S, N, W, E, SW, SE, NW, NE }
## HURT (khung trúng đòn) và CHEER (ăn mừng lên cấp) chỉ spec "v2" có; vocation khác bỏ qua. Thêm CUỐI enum để quái/NPC không bị lệch.
enum State { IDLE, WALK, ATTACK, CAST, DEAD, HURT, CHEER }

const IDLE_FPS := 4.0
const WALK_FPS := 10.0
const ATTACK_TIME := 0.30    # giây cho 1 lần đánh
const CAST_TIME := 0.45      # giây cho 1 lần thi pháp

# ---------- "juice" (chỉnh ở đây) ----------
const SHADOW_A := 0.20          # độ đậm bóng đổ dưới chân
const SHADOW_W := 0.60          # bán trục ngang bóng / nửa khung
const SHADOW_H := 0.10          # bán trục dọc bóng / chiều cao khung
const BREATH_AMP := 0.010       # nhịp thở khi đứng (tỉ lệ chiều cao)
const WALK_BOB := 0.035         # nhún khi đi (tỉ lệ chiều cao)
const WALK_SQUASH := 0.018      # squash/stretch khi đi
const LUNGE := 0.050            # lao tới khi đánh/thi pháp (tỉ lệ chiều cao)
const HIT_SHAKE := 0.020        # rung khi trúng đòn (tỉ lệ chiều cao)
const HIT_PUSH := 0.012         # đẩy lùi khi trúng đòn (tỉ lệ chiều cao)
const DEATH_BLEND := 0.18       # giây chuyển từ khung đứng sang tư thế gục
const DEATH_FADE := 0.45        # giây mờ dần trước khi xác biến mất

# faces_left: hàng "ngang" trong sheet nhìn TRÁI? (true -> hướng Đông phải lật ngang)
# attack_faces_left: hàng đánh nhìn TRÁI?
const SPECS := {
		4: {  # Knight (hiệp sĩ kiếm + khiên) — atlas v2 do tools/build_vocation_atlas.py đóng gói từ sheet 216 khung.
		# Hàng = (clip, biến thể, góc nhìn); cột = khung theo thứ tự phát. Góc nhìn: S mặt · E 3/4 phải-xuống · P profile phải · NE 3/4 lưng phải · N lưng.
		# 8 hướng: Đ/T dùng P nếu clip có (không thì E); ĐN/TN dùng E; ĐB/TB dùng NE; phía TÂY lật ngang từ phía ĐÔNG.
		"v2": true, "path": "res://sprites/vocation/knight_v2_atlas.png",
		"cell": Vector2(135, 135), "feet": Vector2(68, 112), "scale": 0.310,   # sheet giữ 100% (không thu) khi đóng gói; scale 0.62 -> cao ≈ cỡ hero cũ
		"flip": true, "faces_left": false, "attack_faces_left": false,   # sheet chỉ có phía phải -> lật ngang cho phía trái
		"clips": {
			"idle": [
				{"S": [0, 4], "E": [1, 4], "P": [2, 4], "NE": [3, 4], "N": [4, 4]},
			],
			"walk": [
				{"S": [5, 4], "N": [6, 4], "NE": [7, 6], "E": [8, 6], "P": [9, 6]},
				{"S": [10, 4], "N": [11, 4], "NE": [12, 4], "E": [13, 4], "P": [14, 4]},
			],
			"attack": [
				{"S": [15, 6], "E": [16, 3], "NE": [17, 3], "N": [18, 3]},
				{"S": [19, 6], "E": [20, 3], "NE": [21, 3], "N": [22, 3]},
				{"S": [23, 6], "E": [24, 3], "NE": [25, 3], "N": [26, 3]},
			],
			"cast": [
				{"S": [27, 6], "E": [28, 3], "NE": [29, 3], "N": [30, 3]},
				{"S": [31, 6], "E": [32, 3], "NE": [33, 3], "N": [34, 3]},
				{"S": [35, 8], "E": [36, 3], "NE": [37, 4], "N": [38, 4]},
				{"S": [39, 8], "E": [40, 4], "NE": [41, 4], "N": [42, 4]},
			],
			"hurt": [
				{"S": [43, 1], "E": [44, 1], "P": [45, 1], "NE": [46, 1], "N": [47, 1]},
			],
			"dead": [
				{"E": [48, 9]},
			],
			"cheer": [
				{"S": [49, 8]},
			],
		},
		"idle_fps": 4.0, "walk_fps": 10.0,   # walk_fps chỉ dùng khi không có quãng đường trượt; bình thường pha đi theo quãng đường
		"attack_times": [0.45, 0.45, 0.45], "cast_times": [0.65, 0.65, 0.75, 0.65],   # giây cho 1 lần đánh / thi pháp, theo từng biến thể
		"dead_time": 1.10, "cheer_time": 1.20,
	},
	3: {  # Paladin = Archer (elf cung thủ) — atlas v2 do tools/build_vocation_atlas.py đóng gói từ sheet 216 khung.
		# Hàng = (clip, biến thể, góc nhìn); cột = khung theo thứ tự phát. Góc nhìn: S mặt · E 3/4 phải-xuống · P profile phải · NE 3/4 lưng phải · N lưng.
		# 8 hướng: Đ/T dùng P nếu clip có (không thì E); ĐN/TN dùng E; ĐB/TB dùng NE; phía TÂY lật ngang từ phía ĐÔNG.
		"v2": true, "path": "res://sprites/vocation/paladin_archer_atlas.png",
		"cell": Vector2(135, 135), "feet": Vector2(68, 112), "scale": 0.310,   # sheet giữ 100% (không thu) khi đóng gói; scale 0.62 -> cao ≈ cỡ hero cũ
		"flip": true, "faces_left": false, "attack_faces_left": false,   # sheet chỉ có phía phải -> lật ngang cho phía trái
		"clips": {
			"idle": [
				{"S": [0, 14], "E": [1, 11], "NE": [2, 4], "N": [3, 4]},
			],
			"walk": [
				{"S": [4, 4], "N": [5, 4], "NE": [6, 6], "E": [7, 6], "P": [8, 6]},
				{"S": [9, 4], "N": [10, 4], "NE": [11, 4], "E": [12, 4], "P": [13, 4]},
			],
			"attack": [
				{"S": [14, 4], "E": [15, 3], "NE": [16, 3], "N": [17, 3]},
				{"S": [18, 5], "E": [19, 2], "NE": [20, 3], "N": [21, 3]},
				{"S": [22, 5], "E": [23, 2], "NE": [24, 3], "N": [25, 3]},
			],
			"cast": [
				{"S": [26, 6], "E": [27, 3], "NE": [28, 3], "N": [29, 3]},
				{"S": [30, 6], "E": [31, 3], "NE": [32, 3], "N": [33, 3]},
				{"S": [34, 8], "E": [35, 4], "NE": [36, 4], "N": [37, 4]},
				{"S": [38, 8], "E": [39, 4], "NE": [40, 4], "N": [41, 4]},
			],
			"hurt": [
				{"S": [42, 1], "E": [43, 1], "P": [44, 1], "NE": [45, 1], "N": [46, 1]},
			],
			"dead": [
				{"E": [47, 9]},
			],
			"cheer": [
				{"S": [48, 8]},
			],
		},
		"idle_fps": 6.0, "walk_fps": 10.0,   # walk_fps chỉ dùng khi không có quãng đường trượt; bình thường pha đi theo quãng đường
		"attack_times": [0.5, 0.5, 0.5], "cast_times": [0.7, 0.7, 0.8, 0.7],   # giây cho 1 lần đánh / thi pháp, theo từng biến thể
		"dead_time": 1.10, "cheer_time": 1.20,
	},
	1: {  # Sorcerer (gậy trăng sao, tóc bạc) — atlas v2 do tools/build_vocation_atlas.py đóng gói từ sheet 216 khung.
		# Hàng = (clip, biến thể, góc nhìn); cột = khung theo thứ tự phát. Góc nhìn: S mặt · E 3/4 phải-xuống · P profile phải · NE 3/4 lưng phải · N lưng.
		# 8 hướng: Đ/T dùng P nếu clip có (không thì E); ĐN/TN dùng E; ĐB/TB dùng NE; phía TÂY lật ngang từ phía ĐÔNG.
		"v2": true, "path": "res://sprites/vocation/sorcerer_v2_atlas.png",
		"cell": Vector2(135, 135), "feet": Vector2(68, 112), "scale": 0.310,   # sheet giữ 100% (không thu) khi đóng gói; scale 0.62 -> cao ≈ cỡ hero cũ
		"flip": true, "faces_left": false, "attack_faces_left": false,   # sheet chỉ có phía phải -> lật ngang cho phía trái
		"clips": {
			"idle": [
				{"S": [0, 4], "E": [1, 4], "P": [2, 4], "NE": [3, 4], "N": [4, 4]},
			],
			"walk": [
				{"S": [5, 4], "N": [6, 4], "NE": [7, 6], "E": [8, 6], "P": [9, 6]},
				{"S": [10, 4], "N": [11, 4], "NE": [12, 4], "E": [13, 4], "P": [14, 4]},
			],
			"attack": [
				{"S": [15, 6], "E": [16, 3], "NE": [17, 3], "N": [18, 3]},
				{"S": [19, 6], "E": [20, 3], "NE": [21, 3], "N": [22, 3]},
				{"S": [23, 6], "E": [24, 3], "NE": [25, 3], "N": [26, 3]},
			],
			"cast": [
				{"S": [27, 6], "E": [28, 3], "NE": [29, 3], "N": [30, 3]},
				{"S": [31, 6], "E": [32, 3], "NE": [33, 3], "N": [34, 3]},
				{"S": [35, 8], "E": [36, 4], "NE": [37, 4], "N": [38, 4]},
				{"S": [39, 8], "E": [40, 4], "NE": [41, 4], "N": [42, 4]},
			],
			"hurt": [
				{"S": [43, 1], "E": [44, 1], "P": [45, 1], "NE": [46, 1], "N": [47, 1]},
			],
			"dead": [
				{"E": [48, 9]},
			],
			"cheer": [
				{"S": [49, 8]},
			],
		},
		"idle_fps": 5.0, "walk_fps": 10.0,   # walk_fps chỉ dùng khi không có quãng đường trượt; bình thường pha đi theo quãng đường
		"attack_times": [0.5, 0.5, 0.5], "cast_times": [0.7, 0.7, 0.8, 0.7],   # giây cho 1 lần đánh / thi pháp, theo từng biến thể
		"dead_time": 1.10, "cheer_time": 1.20,
	},
	2: {  # Druid (đàn lia, tóc xanh) — atlas v2 do tools/build_vocation_atlas.py đóng gói từ sheet 216 khung.
		# Hàng = (clip, biến thể, góc nhìn); cột = khung theo thứ tự phát. Góc nhìn: S mặt · E 3/4 phải-xuống · P profile phải · NE 3/4 lưng phải · N lưng.
		# 8 hướng: Đ/T dùng P nếu clip có (không thì E); ĐN/TN dùng E; ĐB/TB dùng NE; phía TÂY lật ngang từ phía ĐÔNG.
		"v2": true, "path": "res://sprites/vocation/druid_v2_atlas.png",
		"cell": Vector2(135, 135), "feet": Vector2(68, 112), "scale": 0.310,   # sheet giữ 100% (không thu) khi đóng gói; scale 0.62 -> cao ≈ cỡ hero cũ
		"flip": true, "faces_left": false, "attack_faces_left": false,   # sheet chỉ có phía phải -> lật ngang cho phía trái
		"clips": {
			"idle": [
				{"S": [0, 4], "E": [1, 4], "P": [2, 4], "NE": [3, 4], "N": [4, 4]},
			],
			"walk": [
				{"S": [5, 4], "N": [6, 4], "NE": [7, 6], "E": [8, 6], "P": [9, 6]},
				{"S": [10, 4], "N": [11, 4], "NE": [12, 4], "E": [13, 4], "P": [14, 4]},
			],
			"attack": [
				{"S": [15, 6], "E": [16, 3], "NE": [17, 3], "N": [18, 3]},
				{"S": [19, 6], "E": [20, 3], "NE": [21, 3], "N": [22, 3]},
				{"S": [23, 6], "E": [24, 3], "NE": [25, 3], "N": [26, 3]},
			],
			"cast": [
				{"S": [27, 6], "E": [28, 3], "NE": [29, 3], "N": [30, 3]},
				{"S": [31, 6], "E": [32, 3], "NE": [33, 3], "N": [34, 3]},
				{"S": [35, 8], "E": [36, 4], "NE": [37, 4], "N": [38, 4]},
				{"S": [39, 8], "E": [40, 4], "NE": [41, 4], "N": [42, 4]},
			],
			"hurt": [
				{"S": [43, 1], "E": [44, 1], "P": [45, 1], "NE": [46, 1], "N": [47, 1]},
			],
			"dead": [
				{"E": [48, 9]},
			],
			"cheer": [
				{"S": [49, 8]},
			],
		},
		"idle_fps": 5.0, "walk_fps": 10.0,   # walk_fps chỉ dùng khi không có quãng đường trượt; bình thường pha đi theo quãng đường
		"attack_times": [0.5, 0.5, 0.5], "cast_times": [0.7, 0.7, 0.8, 0.7],   # giây cho 1 lần đánh / thi pháp, theo từng biến thể
		"dead_time": 1.10, "cheer_time": 1.20,
	},
	9: {  # Monk (song kiếm áo choàng đỏ) — atlas v2 do tools/build_vocation_atlas.py đóng gói từ sheet 216 khung.
		# Hàng = (clip, biến thể, góc nhìn); cột = khung theo thứ tự phát. Góc nhìn: S mặt · E 3/4 phải-xuống · P profile phải · NE 3/4 lưng phải · N lưng.
		# 8 hướng: Đ/T dùng P nếu clip có (không thì E); ĐN/TN dùng E; ĐB/TB dùng NE; phía TÂY lật ngang từ phía ĐÔNG.
		"v2": true, "path": "res://sprites/vocation/monk_v2_atlas.png",
		"cell": Vector2(135, 135), "feet": Vector2(68, 112), "scale": 0.310,   # sheet giữ 100% (không thu) khi đóng gói; scale 0.62 -> cao ≈ cỡ hero cũ
		"flip": true, "faces_left": false, "attack_faces_left": false,   # sheet chỉ có phía phải -> lật ngang cho phía trái
		"clips": {
			"idle": [
				{"S": [0, 4], "E": [1, 6], "P": [2, 4], "NE": [3, 4], "N": [4, 4]},
			],
			"walk": [
				{"S": [5, 4], "N": [6, 4], "NE": [7, 6], "E": [8, 6], "P": [9, 6]},
				{"S": [10, 4], "N": [11, 4], "NE": [12, 4], "E": [13, 4], "P": [14, 4]},
			],
			"attack": [
				{"S": [15, 6], "E": [16, 3], "NE": [17, 3], "N": [18, 3]},
				{"S": [19, 6], "E": [20, 3], "NE": [21, 3], "N": [22, 3]},
				{"S": [23, 6], "E": [24, 2], "NE": [25, 3], "N": [26, 3]},
			],
			"cast": [
				{"S": [27, 6], "E": [28, 3], "NE": [29, 3], "N": [30, 3]},
				{"S": [31, 6], "E": [32, 3], "NE": [33, 3], "N": [34, 3]},
				{"S": [35, 8], "E": [36, 4], "NE": [37, 4], "N": [38, 4]},
				{"S": [39, 8], "E": [40, 4], "NE": [41, 4], "N": [42, 4]},
			],
			"hurt": [
				{"S": [43, 1], "E": [44, 1], "P": [45, 1], "NE": [46, 1], "N": [47, 1]},
			],
			"dead": [
				{"E": [48, 9]},
			],
			"cheer": [
				{"S": [49, 8]},
			],
		},
		"idle_fps": 5.0, "walk_fps": 10.0,   # walk_fps chỉ dùng khi không có quãng đường trượt; bình thường pha đi theo quãng đường
		"attack_times": [0.45, 0.45, 0.45], "cast_times": [0.65, 0.65, 0.75, 0.65],   # giây cho 1 lần đánh / thi pháp, theo từng biến thể
		"dead_time": 1.10, "cheer_time": 1.20,
	},
}

static var _tex := {}      # voc (hoặc "voc:atk") -> Texture2D
static var _tried := {}    # cùng khóa -> bool
static var _preloaded: bool = false   # preload_all() đã chạy chưa
static var _lie := {}      # voc -> {tex, size, feet}: khung idle xoay 90° làm tư thế gục (chỉ vocation có dead_fallback)

## Tên nghề (server gửi) -> mã vocation; -1 = không rõ.
static func voc_of_name(n: String) -> int:
	match n.strip_edges().to_lower():
		"sorcerer", "master sorcerer": return 1   # nghề thăng cấp dùng chung sprite với nghề gốc
		"druid", "elder druid": return 2
		"paladin", "royal paladin": return 3
		"knight", "elite knight": return 4
		"monk", "exalted monk": return 9
	return -1

## Mã nghề (kể cả nghề thăng cấp 5-8, 10) -> nghề gốc có sprite (vocations.xml fromvoc).
static func root(v: int) -> int:
	match v:
		5: return 1
		6: return 2
		7: return 3
		8: return 4
		10: return 9
	return v

## Chiều cao thân nhìn thấy (px) của khung đứng ở zoom = 1 (đo ~92px trên ô 135px) -> dùng để chọn zoom cho vừa khung.
static func body_height(voc: int) -> float:
	var sp: Dictionary = SPECS[voc]
	var k: float = float((sp["cell"] as Vector2).x) / 135.0
	return 92.0 * k * float(sp["scale"]) * HERO_SCALE

## Vùng cắt avatar (đầu + vai) từ khung idle nhìn thẳng, theo thời gian t. {tex, rect, ok}. Cắt thẳng từ sprite, không vẽ lại.
static func portrait_crop(voc: int, t: float) -> Dictionary:
	if not SPECS.has(voc) or not SPECS[voc].get("v2", false):
		return {"ok": false}
	var tex := texture(voc)
	if tex == null:
		return {"ok": false}
	var f: Dictionary = frame(voc, State.IDLE, Dir.S, t)
	var src: Rect2 = f["src"]
	var feet: Vector2 = f["feet"]
	var k: float = src.size.x / 135.0
	var side := 70.0 * k
	var r := Rect2(src.position + feet + Vector2(-side * 0.5, -96.0 * k), Vector2(side, side))
	return {"ok": true, "tex": tex, "rect": r}

static func is_v2(voc: int) -> bool:
	return SPECS.has(voc) and bool(SPECS[voc].get("v2", false))

static func _times(sp: Dictionary, key: String, vi: int, dflt: float) -> float:
	var a = sp.get(key, null)
	if a is Array and not a.is_empty():
		return float(a[posmod(vi, a.size())])
	return dflt

## `variant` chỉ có nghĩa với spec v2 (mỗi biến thể có thời lượng riêng); spec cũ bỏ qua.
static func attack_time(voc: int, variant := 0) -> float:
	if not SPECS.has(voc):
		return ATTACK_TIME
	if SPECS[voc].get("v2", false):
		return _times(SPECS[voc], "attack_times", variant, ATTACK_TIME)
	return float(SPECS[voc].get("attack_time", ATTACK_TIME))

static func cast_time(voc: int, variant := 0) -> float:
	if not SPECS.has(voc):
		return CAST_TIME
	if SPECS[voc].get("v2", false):
		return _times(SPECS[voc], "cast_times", variant, CAST_TIME)
	return float(SPECS[voc].get("cast_time", CAST_TIME))

## Thời lượng ăn mừng (giây); 0 = vocation không có clip cheer.
static func cheer_time(voc: int) -> float:
	if is_v2(voc) and SPECS[voc]["clips"].has("cheer"):
		return float(SPECS[voc].get("cheer_time", 1.0))
	return 0.0

## Hướng 8 từ độ lệch (dx, dy) — theo GÓC (đánh mục tiêu lệch (3,1) vẫn ra hướng Đông, (1,1) ra Đông-Nam).
static func dir8_from_delta(dx: int, dy: int, fallback: int = Dir.S) -> int:
	if dx == 0 and dy == 0:
		return fallback
	match posmod(int(roundf(atan2(float(dy), float(dx)) / (PI / 4.0))), 8):
		0: return Dir.E
		1: return Dir.SE
		2: return Dir.S
		3: return Dir.SW
		4: return Dir.W
		5: return Dir.NW
		6: return Dir.N
	return Dir.NE

## Vocation spec cũ chỉ có 4 hướng: hướng chéo rút về trục dọc (đúng hành vi cũ của dir_from_delta).
static func _legacy_dir(dir: int) -> int:
	if dir < 4:
		return dir
	return Dir.S if (dir == Dir.SW or dir == Dir.SE) else Dir.N

## Tư thế gục dự phòng: cắt khung idle hướng xuống, xoay 90° theo chiều kim đồng hồ (đầu về bên phải), neo ở đáy-giữa thân.
static func _lie_info(voc: int) -> Dictionary:
	if _lie.has(voc):
		return _lie[voc]
	_lie[voc] = {}
	var tex := texture(voc)
	if tex == null:
		return _lie[voc]
	var sp: Dictionary = SPECS[voc]
	var cell: Vector2 = sp["cell"]
	var img := tex.get_image()
	if img == null:
		return _lie[voc]
	if img.is_compressed():
		img.decompress()
	var row: int = sp["idle"][Dir.S]
	var part := img.get_region(Rect2i(0, row * int(cell.y), int(cell.x), int(cell.y)))
	part.rotate_90(CLOCKWISE)
	var used := part.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return _lie[voc]
	_lie[voc] = {"tex": ImageTexture.create_from_image(part), "size": Vector2(part.get_size()),
		"feet": Vector2(used.position.x + used.size.x / 2.0, used.position.y + used.size.y)}
	return _lie[voc]

## Nạp sẵn TẤT CẢ atlas vocation một lần (gọi khi vào map: load lâu hơn một chút nhưng giữa trận không khựng khi có vocation mới xuất hiện).
static func preload_all() -> void:
	if _preloaded:
		return
	_preloaded = true
	for voc_key in SPECS.keys():
		var v: int = int(voc_key)
		var sp: Dictionary = SPECS[v]
		var t1: Texture2D = texture(v)
		if sp.has("attack_path"):
			var t2: Texture2D = texture(v, true)
			if t2 == null and t1 == null:
				continue

static func has(voc: int) -> bool:
	return SPECS.has(voc) and texture(voc) != null

## Texture chính của vocation. `atk = true` -> atlas riêng của đòn đánh (nếu spec có `attack_path`), không có thì trả texture chính.
static func texture(voc: int, atk := false) -> Texture2D:
	if not SPECS.has(voc):
		return null
	var key = voc
	var path: String = SPECS[voc]["path"]
	if atk and SPECS[voc].has("attack_path"):
		key = "%d:atk" % voc
		path = SPECS[voc]["attack_path"]
	if not _tex.has(key) and not _tried.get(key, false):
		_tried[key] = true
		if ResourceLoader.exists(path):
			_tex[key] = load(path)
		else:
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img:
				_tex[key] = ImageTexture.create_from_image(img)
	return _tex.get(key, null)

## dx,dy = bước di chuyển cuối cùng (Tibia: y-1 = lên/Bắc).
static func dir_from_delta(dx: int, dy: int, fallback: int = Dir.S) -> int:
	if dx == 0 and dy == 0:
		return fallback
	if absi(dx) > absi(dy):
		return Dir.E if dx > 0 else Dir.W
	return Dir.S if dy > 0 else Dir.N

## Khung hình hiện tại: {src: Rect2, flip: bool, feet: Vector2 (neo trong sheet)}. t = giây kể từ lúc bắt đầu trạng thái
## (IDLE: đồng hồ chung). wdist = quãng đường đã đi (ô) khi WALK: >= 0 thì chọn khung theo quãng đường (chân bám đất).
static func frame(voc: int, state: int, dir: int, t: float, variant := 0, wdist := -1.0) -> Dictionary:
	var sp: Dictionary = SPECS[voc]
	if sp.get("v2", false):
		return _frame2(sp, state, dir, t, variant, wdist)
	dir = _legacy_dir(dir)
	var cell: Vector2 = sp["cell"]
	var row := 0
	var col := 0
	var faces_left: bool = sp["faces_left"]
	match state:
		State.WALK:
			row = sp["walk"][dir]
			var n_w := maxi(1, int(sp.get("walk_n", 4)))
			if wdist >= 0.0:
				col = clampi(int(floor(fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0) * float(n_w))), 0, n_w - 1)
			else:
				col = int(t * float(sp.get("walk_fps", WALK_FPS))) % n_w
		State.ATTACK:
			row = sp["attack"][dir]
			if sp.has("attack_alt_rows"):   # đòn lẻ/chẵn đổi kiểu chém (thuận / ngược)
				row += (variant % 2) * int(sp["attack_alt_rows"])
			var n: int = sp["attack_frames"]
			var first: int = sp.get("attack_first", 0)
			var span := maxi(1, n - first)
			col = first + clampi(int(t / float(sp.get("attack_time", ATTACK_TIME)) * span), 0, span - 1)
			faces_left = sp["attack_faces_left"]
			if sp.has("attack_path"):   # atlas riêng: ô và chân riêng, flip theo spec như cũ
				var acell: Vector2 = sp["attack_cell"]
				var aflip := false
				if sp.get("flip", true):
					aflip = (faces_left if dir == Dir.E else (not faces_left if dir == Dir.W else false))
				return {"src": Rect2(col * acell.x, row * acell.y, acell.x, acell.y), "flip": aflip, "feet": sp["attack_feet"], "atk": true}
		State.CAST:
			row = sp["cast"][dir]
			var n2: int = sp["cast_frames"]
			col = clampi(int(t / float(sp.get("cast_time", CAST_TIME)) * n2), 0, n2 - 1)
		State.DEAD:
			if sp.has("dead_rect"):
				var r: Rect2 = sp["dead_rect"]
				return {"src": r, "flip": false, "feet": Vector2(r.size.x / 2.0, r.size.y)}
			if sp.get("dead_fallback", false):
				var li := _lie_info(voc)
				if not li.is_empty():
					return {"src": Rect2(Vector2.ZERO, li["size"]), "flip": false, "feet": li["feet"], "lie": true}
				row = sp["idle"][Dir.S]   # chưa tạo được khung xoay -> đứng yên tạm
			else:
				row = sp["dead_row"]
		_:
			row = sp["idle"][dir]
			col = int(t * float(sp.get("idle_fps", IDLE_FPS))) % int(sp.get("idle_n", 4))
	var flip := false
	if state != State.DEAD and sp.get("flip", true):
		if dir == Dir.E:
			flip = faces_left
		elif dir == Dir.W:
			flip = not faces_left
	return {"src": Rect2(col * cell.x, row * cell.y, cell.x, cell.y), "flip": flip, "feet": sp["feet"]}

# ---------- spec v2: clip theo (trạng thái, biến thể, góc nhìn) ----------
const V2_VIEW := {Dir.S: "S", Dir.N: "N", Dir.E: "P", Dir.W: "P", Dir.SE: "E", Dir.SW: "E", Dir.NE: "NE", Dir.NW: "NE"}
const V2_FALLBACK := {"P": ["E", "S"], "E": ["S", "P"], "NE": ["N", "E"], "N": ["NE", "S"], "S": ["E", "P"]}

## Một khung của spec v2. Đông/Tây dùng góc P (profile, chỉ có ở đi/chạy) nếu clip có, không thì góc E; phía Tây/Tây-Nam/Tây-Bắc lật ngang.
## wdist >= 0 (WALK): chọn khung theo quãng đường đã đi -> chân bám đất. DEAD: t = giây kể từ lúc chết (khung cuối giữ nguyên).
static func _frame2(sp: Dictionary, state: int, dir: int, t: float, variant: int, wdist: float) -> Dictionary:
	var cell: Vector2 = sp["cell"]
	var clip := "idle"
	match state:
		State.WALK: clip = "walk"
		State.ATTACK: clip = "attack"
		State.CAST: clip = "cast"
		State.DEAD: clip = "dead"
		State.HURT: clip = "hurt"
		State.CHEER: clip = "cheer"
	if not sp["clips"].has(clip):
		clip = "idle"
	var vs: Array = sp["clips"][clip]
	var vi := posmod(variant, vs.size())
	var views: Dictionary = vs[vi]
	var want: String = V2_VIEW[dir]
	var order: Array = [want]
	order.append_array(V2_FALLBACK.get(want, []))
	order.append_array(["E", "S", "P", "NE", "N"])
	var key := ""
	for k in order:
		if views.has(k):
			key = str(k)
			break
	var ri: Array = views[key]
	var row := int(ri[0])
	var n := maxi(1, int(ri[1]))
	var col := 0
	match state:
		State.WALK:
			if wdist >= 0.0:
				col = clampi(int(floor(fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0) * float(n))), 0, n - 1)
			else:
				col = int(t * float(sp.get("walk_fps", WALK_FPS))) % n
		State.ATTACK:
			col = clampi(int(t / maxf(0.05, _times(sp, "attack_times", vi, ATTACK_TIME)) * float(n)), 0, n - 1)
		State.CAST:
			col = clampi(int(t / maxf(0.05, _times(sp, "cast_times", vi, CAST_TIME)) * float(n)), 0, n - 1)
		State.DEAD:
			col = clampi(int(t / maxf(0.05, float(sp.get("dead_time", 1.0))) * float(n)), 0, n - 1)
		State.CHEER:
			col = clampi(int(t / maxf(0.05, float(sp.get("cheer_time", 1.0))) * float(n)), 0, n - 1)
		State.HURT:
			col = 0
		_:
			col = int(t * float(sp.get("idle_fps", IDLE_FPS))) % n
	var mirror := dir == Dir.W or dir == Dir.SW or dir == Dir.NW
	return {"src": Rect2(col * cell.x, row * cell.y, cell.x, cell.y), "flip": mirror, "feet": sp["feet"]}

## Vẽ lên CanvasItem `ci` (gọi trong _draw): chân ở giữa-đáy ô `tile_pos` (góc trái-trên ô, cạnh `tile`).
const HERO_SCALE := 1.95   # phóng to nhân vật 1.5 lần rồi +30% nữa = 1.95 (chân giữ nguyên vị trí, cao lên phía trên)

## `t`: giây kể từ lúc bắt đầu trạng thái. Riêng DEAD: **giây kể từ lúc chết**.
## `flash`: đang trúng đòn (rung + đẩy lùi). `dead_left`: thời gian còn nằm gục (<0 = vẽ thẳng tư thế gục).
## `wdist`: quãng đường đã đi (ô) khi WALK — >= 0 thì khung + nhún tính theo quãng đường (chân bám đất).
static func draw(ci: CanvasItem, voc: int, tile_pos: Vector2, tile: float, state: int, dir: int, t: float,
		tint := Color.WHITE, variant := 0, flash := false, dead_left := -1.0, wdist := -1.0, zoom := 1.0) -> void:
	var main_tex := texture(voc)
	if main_tex == null:
		return
	var sp: Dictionary = SPECS[voc]
	var cell: Vector2 = sp["cell"]
	var sc: float = float(sp["scale"]) * HERO_SCALE * zoom   # zoom: phóng thêm (panel Nhân vật)
	var v2: bool = sp.get("v2", false)
	if not v2:
		dir = _legacy_dir(dir)
	var f: Dictionary
	if v2 and flash and (state == State.IDLE or state == State.WALK):
		f = _frame2(sp, State.HURT, dir, t, 0, wdist)   # đang trúng đòn: khung giật mình thay cho khung đứng/chạy
	else:
		f = frame(voc, state, dir, t, variant, wdist)
	var src: Rect2 = f["src"]
	var feet: Vector2 = f["feet"]
	var tex := main_tex
	if f.get("atk", false):
		tex = texture(voc, true)   # atlas riêng của đòn đánh
		if tex == null:
			return
	if f.get("lie", false):
		tex = _lie_info(voc)["tex"] as Texture2D   # khung đã xoay nằm ngang, ghi đè texture chính
		tint = tint * Color(0.72, 0.72, 0.8)   # tối đi cho ra vẻ đã gục
	var feet_screen := tile_pos + Vector2(tile / 2.0, tile - 1.0)
	var size := src.size * sc
	var feet_off := feet * sc
	var at := maxf(t, 0.0)
	var dirv := SpriteFx.dir_vec(dir)

	# ---------- chết (v2): phát clip ngã -> nằm, rồi mờ dần ----------
	if v2 and state == State.DEAD and dead_left >= 0.0:
		var fade2 := 1.0 if dead_left >= DEATH_FADE else clampf(dead_left / DEATH_FADE, 0.0, 1.0)
		SpriteFx.shadow(ci, feet_screen + Vector2(0, -1), feet_off.x * SHADOW_W, feet_off.y * SHADOW_H, SHADOW_A * fade2)
		var dt2 := tint
		dt2.a *= fade2
		SpriteFx.blit(ci, tex, src, feet_screen, feet_off, size, 1.0, 1.0, Vector2.ZERO, f["flip"], dt2)
		return

	# ---------- chết: khung đứng mờ dần -> tư thế gục hiện ra -> mờ dần rồi biến mất ----------
	if state == State.DEAD and dead_left >= 0.0:
		var k := clampf(at / DEATH_BLEND, 0.0, 1.0)
		var fade := 1.0 if dead_left >= DEATH_FADE else clampf(dead_left / DEATH_FADE, 0.0, 1.0)
		var sink := k * feet_off.y * 0.05
		SpriteFx.shadow(ci, feet_screen + Vector2(0, -1), feet_off.x * SHADOW_W,
			feet_off.y * SHADOW_H, SHADOW_A * fade)
		if k < 1.0:
			var ct := tint
			ct.a *= 1.0 - k
			var srow: int = sp["idle"][dir]
			SpriteFx.blit(ci, main_tex, Rect2(0.0, float(srow) * cell.y, cell.x, cell.y), feet_screen,
				sp["feet"] * sc, cell * sc, 1.0, 1.0 - 0.2 * k, Vector2(0, sink * 0.5), false, ct)
		var dt := tint
		dt.a *= k * fade
		SpriteFx.blit(ci, tex, src, feet_screen, feet_off, size, 1.0, 1.0, Vector2(0, sink), false, dt)
		return

	# ---------- juice theo trạng thái (neo ở chân) ----------
	var kx := 1.0
	var ky := 1.0
	var off := Vector2.ZERO
	match state:
		State.IDLE:
			var br := sin(at * 2.0 + SpriteFx.phase_of(str(voc)))
			ky = 1.0 + BREATH_AMP * br
			kx = 1.0 - BREATH_AMP * 0.5 * br
		State.WALK:
			var ph: float
			if wdist >= 0.0:
				ph = fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0)   # 1 chu kỳ = 2 bước = 2 ô -> chân bám đất
			else:
				var fps_w := maxf(1.0, float(sp.get("walk_fps", WALK_FPS)))
				var n_w := maxi(1, int(sp.get("walk_n", 4)))
				var cyc := maxf(0.08, float(n_w) / fps_w)
				ph = fposmod(at, cyc) / cyc
			var sw := sin(ph * TAU)
			off.y = -absf(sw) * feet_off.y * WALK_BOB
			ky = 1.0 + WALK_SQUASH * sw
			kx = 1.0 - WALK_SQUASH * sw
		State.ATTACK, State.CAST:
			var dur := cast_time(voc, variant) if state == State.CAST else attack_time(voc, variant)
			var lunge := sin(clampf(at / maxf(0.05, dur), 0.0, 1.0) * PI)
			off += dirv * feet_off.y * LUNGE * lunge
			ky = 1.0 - 0.02 * lunge
			kx = 1.0 + 0.01 * lunge
	if flash:
		off.x += sin(at * 72.0) * feet_off.y * HIT_SHAKE
		off -= dirv * feet_off.y * HIT_PUSH

	SpriteFx.shadow(ci, feet_screen + Vector2(0, -1), feet_off.x * SHADOW_W, feet_off.y * SHADOW_H, SHADOW_A)
	SpriteFx.blit(ci, tex, src, feet_screen, feet_off, size, kx, ky, off, f["flip"], tint)
