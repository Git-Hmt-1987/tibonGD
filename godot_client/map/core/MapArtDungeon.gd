class_name MapArtDungeon
extends RefCounted
## Bộ "tường nổi" (mép tường có mặt trên + mặt trước + chi tiết góc, lõi tường dày là khối đặc) cho 6 theme:
##   dungeon / dungeon_crypt / dungeon_ember  - hầm ngục (sàn ván gỗ, tường gạch, đá tối)
##   stonewall                                 - tường đá ngoài trời (sàn cỏ, tường đá tảng có rêu, đá vụn bên ngoài)
##   icewall                                   - tường băng (sàn tuyết, tường băng trong, nhũ băng, khối băng tối)
##   lavawall                                  - tường nham thạch (sàn tro, tường bazan nứt phát sáng, hồ dung nham động bên ngoài)
##   swamp      - đầm lầy (sàn bùn, bờ sậy, nước đục động)          savanna  - thảo nguyên / rừng thú hoá (sàn cỏ khô, tường tán rừng)
##   lizard     - phế tích Lizard/Draken (sàn cát, tường đá sa thạch) factory  - nhà máy (sàn thép, tường tấm kim loại có vạch cảnh báo)
##   coast      - bờ biển (sàn cát, bờ nước nông có bọt, biển động)  mushroom - rừng nấm (sàn rêu tím, tường mũ nấm khổng lồ, hư không bào tử)
## Kit có thể dùng ẢNH CÓ SẴN trong assets cho nền (floor "tex") và khối đặc (deep "tex") thay vì vẽ bằng code; tường vẫn vẽ bằng code.
## Dùng được 2 cách: (1) chọn làm THEME (nền + tường cùng kit); (2) chọn ở mục "Kiểu tường" > "Tường nổi" để ghép tường nổi lên BẤT KỲ theme nền nào
## (MapArt.wall_kit; editor lưu thành decor k="xwall" để server chuyển cho client). Cách (2): nền do theme vẽ, MapArtDungeon chỉ vẽ tường/khối đặc/bóng.
## Hình mỗi ô tường CHỈ phụ thuộc 8 ô quanh nó (không dùng dãy ngẫu nhiên chung) => sửa 1 ô tường chỉ đổi vài ô quanh đó, bố cục không xáo.
## Mọi mảnh 32x32 sinh bằng code lúc cần (có cache). Muốn thay bằng ảnh của bạn: đặt PNG 32x32 vào
##   res://map/assets/dungeon/<kit>/<tên>.png    tên: floor_0..3 | rock_0..3 (khối đặc) | shade (bóng đổ xuống sàn phía nam tường) | w_<chữ ký>_<0|1>
## chữ ký tường = 4 ký tự cạnh Bắc,Đông,Nam,Tây (F=sàn, C=mép tường, R=khối đặc/ngoài map) + 4 bit góc trong (TB,ĐB,ĐN,TN). Xem _wall_name().

const S := 32          # kích thước 1 ô (px)
const FACE_H := 13     # chiều cao mặt trước tường (px) khi phía nam là sàn

## Mỗi kit: pal = bảng màu (xem pal()), floor/cap/deep/stud = kiểu vẽ, dens = xác suất (‰) mỗi khối 2x2 ô có 1 vật, tree_pct = % vật là cây,
## props = [{w: trọng số, f: [khoá sprite]}], trees = [khoá sprite], tint = màu nền cho chỗ khác đọc theme_def.
const KITS := {
	"dungeon": {"floor": "planks", "cap": "brick", "deep": "rock", "stud": "rivet", "dens": 170, "tree_pct": 0, "trees": [], "tint": Color(0.7, 0.55, 0.42),
		"props": [
			{"w": 3, "f": ["classic/prop/crate_1", "classic/prop/crate_2", "classic/prop/crate_3", "classic/prop/barrel_1", "classic/prop/barrel_2", "classic/prop/crate_stack"]},
			{"w": 3, "f": ["classic/deco/bone_1", "classic/deco/bone_2", "classic/deco/skull", "classic/deco/bone_pile"]},
			{"w": 2, "f": ["classic/rock/mid_2", "classic/rock/mid_3", "classic/rock/small_1", "classic/rock/small_2", "classic/rock/small_3"]},
			{"w": 1, "f": ["classic/prop/torch", "classic/prop/skull_post"]}]},
	"dungeon_crypt": {"floor": "planks", "cap": "brick", "deep": "rock", "stud": "rivet", "dens": 150, "tree_pct": 0, "trees": [], "tint": Color(0.6, 0.62, 0.72),
		"props": [
			{"w": 4, "f": ["classic/deco/bone_1", "classic/deco/bone_2", "classic/deco/skull", "classic/deco/bone_pile", "classic/deco/beast_skull"]},
			{"w": 2, "f": ["classic/rock/mid_2", "classic/rock/small_1", "classic/rock/small_2"]},
			{"w": 1, "f": ["classic/prop/torch", "classic/prop/skull_post", "classic/prop/barrel_1"]}]},
	"dungeon_ember": {"floor": "planks", "cap": "brick", "deep": "rock", "stud": "rivet", "dens": 160, "tree_pct": 0, "trees": [], "tint": Color(0.7, 0.45, 0.38),
		"props": [
			{"w": 3, "f": ["classic/prop/ore_rocks", "classic/prop/crate_1", "classic/prop/barrel_2"]},
			{"w": 2, "f": ["classic/deco/bone_pile", "classic/deco/beast_skull", "classic/deco/skull"]},
			{"w": 2, "f": ["pixelcrawler/rock/obs_round", "pixelcrawler/rock/obs_flat", "pixelcrawler/rock/obs_pebble1", "pixelcrawler/rock/obs_pebble2"]},
			{"w": 1, "f": ["classic/prop/torch", "classic/prop/campfire"]}]},
	"stonewall": {"floor": "grass", "cap": "boulder", "deep": "rubble", "stud": "moss", "dens": 260, "tree_pct": 10, "tint": Color(0.55, 0.78, 0.42),
		"trees": ["pixelcrawler/tree/oak_g4", "pixelcrawler/tree/oak_g5", "pixelcrawler/tree/pine_g3"],
		"props": [
			{"w": 6, "f": ["classic/bush/bush_1", "classic/bush/bush_2", "classic/bush/bush_3", "classic/bush/bush_4"]},
			{"w": 7, "f": ["pixelcrawler/plant/fl_w1", "pixelcrawler/plant/fl_w2", "pixelcrawler/plant/fl_b1", "pixelcrawler/plant/fl_y1", "pixelcrawler/plant/fl_o1"]},
			{"w": 10, "f": ["classic/plant/grass_tuft_1", "classic/plant/grass_tuft_2", "classic/plant/grass_tuft_3"]},
			{"w": 3, "f": ["classic/rock/mossy_mid_1", "classic/rock/mossy_mid_2", "classic/rock/mossy_small_1", "classic/rock/mossy_small_2", "classic/rock/mossy_small_3"]}]},
	"icewall": {"floor": "snow", "cap": "ice", "deep": "icedeep", "stud": "crystal", "dens": 200, "tree_pct": 14, "tint": Color(0.82, 0.9, 0.98),
		"trees": ["pixelcrawler/tree/pine_b3", "pixelcrawler/tree/pine_b4"],
		"props": [
			{"w": 4, "f": ["pixelcrawler/rock/pebble1", "pixelcrawler/rock/pebble2", "pixelcrawler/rock/pebble3", "classic/rock/small_1", "classic/rock/small_2"]},
			{"w": 2, "f": ["pixelcrawler/rock/rock_g_round", "pixelcrawler/rock/rock_g_flat", "classic/rock/mid_1"]},
			{"w": 2, "f": ["classic/deco/bone_1", "classic/deco/skull", "classic/deco/bone_pile"]},
			{"w": 1, "f": ["classic/prop/campfire"]}]},
	"lavawall": {"floor": "ash", "cap": "basalt", "deep": "lava", "stud": "ember", "anim": {"c": Color(1.0, 0.55, 0.1), "a": 0.06, "b": 0.07}, "dens": 180, "tree_pct": 8, "tint": Color(0.36, 0.3, 0.3),
		"trees": ["pixelcrawler/tree/pinedead", "pixelcrawler/tree/oakdead4"],
		"props": [
			{"w": 4, "f": ["pixelcrawler/rock/obs_round", "pixelcrawler/rock/obs_flat", "pixelcrawler/rock/obs_tall", "pixelcrawler/rock/obs_pebble1", "pixelcrawler/rock/obs_pebble2", "pixelcrawler/rock/obs_pebble3"]},
			{"w": 2, "f": ["classic/deco/bone_pile", "classic/deco/beast_skull", "classic/deco/skull", "classic/deco/bone_1"]},
			{"w": 2, "f": ["classic/prop/ore_rocks", "classic/rock/mid_2"]},
			{"w": 1, "f": ["classic/prop/torch", "classic/prop/skull_post"]}]},
	"swamp": {"floor": "tex", "floor_src": ["classic/ground/outdoor_2"], "floor_tint": Color(0.62, 0.56, 0.36), "cap": "reeds", "deep": "tex",
		"deep_src": ["classic/water/outdoor_water"], "deep_tint": Color(0.42, 0.62, 0.44), "stud": "reed", "shore": true, "dens": 240, "tree_pct": 12, "tint": Color(0.5, 0.45, 0.3),
		"anim": {"c": Color(0.45, 0.65, 0.35), "a": 0.05, "b": 0.05},
		"trees": ["pixelcrawler/tree/ud_tree1", "pixelcrawler/tree/ud_tree2", "pixelcrawler/tree/ud_tree3", "pixelcrawler/tree/ud_deadtree1", "pixelcrawler/tree/ud_deadtree2", "pixelcrawler/tree/oakdead4"],
		"props": [
			{"w": 6, "f": ["pixelcrawler/plant/reed1", "pixelcrawler/plant/reed2"]},
			{"w": 2, "f": ["pixelcrawler/deco/ud_thorn1", "pixelcrawler/deco/ud_thorn2", "pixelcrawler/deco/ud_thorn3", "pixelcrawler/deco/ud_thorn4"]},
			{"w": 3, "f": ["classic/rock/mossy_small_1", "classic/rock/mossy_small_2", "classic/rock/mossy_small_3", "classic/rock/mossy_mid_1"]},
			{"w": 2, "f": ["pixelcrawler/prop/log", "pixelcrawler/prop/logs", "pixelcrawler/prop/stump1", "pixelcrawler/prop/stump2"]},
			{"w": 3, "f": ["pixelcrawler/deco/ud_plant1", "pixelcrawler/deco/ud_plant2", "pixelcrawler/deco/ud_plant3", "pixelcrawler/deco/ud_plant4"]},
			{"w": 2, "f": ["pixelcrawler/bush/deadbush1", "pixelcrawler/bush/deadbush2"]},
			{"w": 1, "f": ["classic/deco/beast_skull", "classic/deco/bone_1", "classic/deco/bone_pile"]}]},
	"savanna": {"floor": "tex", "floor_src": ["classic/ground/outdoor_1"], "floor_tint": Color(1.14, 1.04, 0.66), "cap": "canopy", "deep": "forest", "stud": "moss", "dens": 250, "tree_pct": 16, "tint": Color(1.0, 0.9, 0.55),
		"trees": ["pixelcrawler/tree/oak_y4", "pixelcrawler/tree/oak_y5", "pixelcrawler/tree/oak_o4", "pixelcrawler/tree/pine_y3", "pixelcrawler/tree/pine_y4"],
		"props": [
			{"w": 5, "f": ["classic/plant/dry_shrub"]},
			{"w": 8, "f": ["pixelcrawler/plant/tuft1", "pixelcrawler/plant/tuft2", "pixelcrawler/plant/tuft3", "pixelcrawler/plant/tuft4", "pixelcrawler/plant/tuft_a", "pixelcrawler/plant/grass_tall"]},
			{"w": 4, "f": ["classic/deco/bone_1", "classic/deco/bone_2", "classic/deco/bone_pile", "classic/deco/beast_skull", "classic/deco/skull", "pixelcrawler/deco/ud_bonebig6", "pixelcrawler/deco/ud_bonebig9"]},
			{"w": 3, "f": ["classic/rock/mid_1", "classic/rock/mid_2", "classic/rock/small_1", "classic/rock/small_2"]},
			{"w": 2, "f": ["pixelcrawler/prop/stump1", "pixelcrawler/prop/stump2", "pixelcrawler/prop/stump_big"]},
			{"w": 1, "f": ["pixelcrawler/deco/fox1", "pixelcrawler/deco/fox2", "pixelcrawler/deco/fox3"]}]},
	"lizard": {"floor": "tex", "floor_src": ["classic/ground/sand_2"], "floor_tint": Color(0.95, 0.92, 0.7), "cap": "ruin", "deep": "tex",
		"deep_src": ["classic/wall/desert"], "deep_tint": Color(0.78, 0.72, 0.52), "stud": "moss", "dens": 190, "tree_pct": 6, "tint": Color(0.95, 0.9, 0.65),
		"trees": ["classic/tree/palm_1", "classic/tree/palm_2"],
		"props": [
			{"w": 6, "f": ["pixelcrawler/deco/ud_ruin1", "pixelcrawler/deco/ud_ruin2", "pixelcrawler/deco/ud_ruin3", "pixelcrawler/deco/ud_ruin4", "pixelcrawler/deco/ud_ruin5", "pixelcrawler/deco/cl_ruin3", "pixelcrawler/deco/cl_ruin4"]},
			{"w": 4, "f": ["pixelcrawler/deco/ud_broken1", "pixelcrawler/deco/ud_broken2", "pixelcrawler/deco/ud_broken3", "pixelcrawler/deco/ud_broken4"]},
			{"w": 3, "f": ["pixelcrawler/deco/ud_rock1", "pixelcrawler/deco/ud_rock2", "pixelcrawler/deco/ud_rock3", "pixelcrawler/deco/ud_rock4"]},
			{"w": 4, "f": ["pixelcrawler/deco/ud_plant1", "pixelcrawler/deco/ud_plant2", "pixelcrawler/deco/ud_plant3", "pixelcrawler/bush/bush0g", "pixelcrawler/bush/bush1g"]},
			{"w": 1, "f": ["pixelcrawler/deco/crys_g0", "pixelcrawler/deco/crys_g1", "pixelcrawler/deco/crys_g2"]},
			{"w": 2, "f": ["pixelcrawler/deco/ud_skulls", "pixelcrawler/deco/ud_bone1", "pixelcrawler/deco/ud_bone3"]}]},
	"factory": {"floor": "tex", "floor_src": ["classic/ground/cave_floor_3"], "floor_tint": Color(0.62, 0.66, 0.78), "cap": "plate", "deep": "machine", "stud": "bolt", "dens": 200, "tree_pct": 0, "trees": [], "tint": Color(0.6, 0.64, 0.74),
		"props": [
			{"w": 5, "f": ["classic/prop/crate_1", "classic/prop/crate_2", "classic/prop/crate_3", "classic/prop/crate_stack", "pixelcrawler/prop/crates"]},
			{"w": 4, "f": ["classic/prop/barrel_1", "classic/prop/barrel_2", "pixelcrawler/prop/barrel"]},
			{"w": 3, "f": ["classic/prop/mine_cart", "pixelcrawler/prop/coal_heap", "classic/prop/ore_rocks", "classic/prop/ore_sack"]},
			{"w": 2, "f": ["pixelcrawler/prop/mine_beam", "pixelcrawler/prop/mine_post"]},
			{"w": 1, "f": ["pixelcrawler/prop/woodpile"]}]},
	"coast": {"floor": "tex", "floor_src": ["classic/ground/sand_1"], "floor_tint": Color(1.08, 1.02, 0.86), "cap": "shore", "deep": "tex",
		"deep_src": ["classic/water/outdoor_water"], "deep_tint": Color(0.6, 0.9, 1.05), "stud": "foam", "shore": true, "dens": 220, "tree_pct": 14, "tint": Color(1.0, 0.95, 0.8),
		"anim": {"c": Color(0.9, 1.0, 1.0), "a": 0.03, "b": 0.05},
		"trees": ["classic/tree/palm_1", "classic/tree/palm_2"],
		"props": [
			{"w": 6, "f": ["classic/deco/shell_1", "classic/deco/shell_2", "classic/deco/shells", "classic/deco/starfish", "seabed/deco/shell_conch_1", "seabed/deco/shell_cowrie_1", "seabed/deco/shell_pearl_1"]},
			{"w": 2, "f": ["classic/deco/crab", "seabed/deco/crab_giant"]},
			{"w": 3, "f": ["classic/deco/driftwood", "pixelcrawler/prop/log"]},
			{"w": 6, "f": ["classic/plant/beach_grass_1", "classic/plant/beach_grass_2", "classic/plant/beach_grass_3", "classic/plant/beach_grass_4"]},
			{"w": 1, "f": ["seabed/prop/wreck_boat", "seabed/prop/ship_wheel", "seabed/prop/anchor"]},
			{"w": 2, "f": ["classic/rock/small_1", "classic/rock/small_2", "classic/rock/mid_1"]}]},
	"mushroom": {"floor": "tex", "floor_src": ["classic/ground/outdoor_1"], "floor_tint": Color(0.66, 0.5, 0.82), "cap": "shroom", "deep": "myc", "stud": "spore", "dens": 260, "tree_pct": 22, "tint": Color(0.6, 0.45, 0.75),
		"trees": ["pixelcrawler/plant/mush_big"],
		"props": [
			{"w": 10, "f": ["pixelcrawler/plant/mush1", "pixelcrawler/plant/mush2", "pixelcrawler/plant/mush3", "pixelcrawler/plant/mush_blue", "pixelcrawler/plant/mush_c", "pixelcrawler/plant/mush_red"]},
			{"w": 3, "f": ["pixelcrawler/deco/crys_p0", "pixelcrawler/deco/crys_p1", "pixelcrawler/deco/crys_p2", "pixelcrawler/deco/crys_b0", "pixelcrawler/deco/crys_b1"]},
			{"w": 3, "f": ["pixelcrawler/plant/sprout1", "pixelcrawler/plant/sprout2", "pixelcrawler/plant/sprout3", "pixelcrawler/deco/ud_plant1", "pixelcrawler/deco/ud_plant2"]},
			{"w": 3, "f": ["pixelcrawler/plant/tuft1", "pixelcrawler/plant/tuft2", "pixelcrawler/plant/tuft3"]},
			{"w": 2, "f": ["classic/rock/mossy_small_1", "classic/rock/mossy_small_2", "classic/rock/mossy_small_3"]},
			{"w": 1, "f": ["pixelcrawler/deco/leaf1", "pixelcrawler/deco/leaf2"]}]},
}

static var _tex := {}  # "theme|tên" -> Texture2D
static var _pals := {}
static var _defs := {}


static func handles(name: String) -> bool:
	return KITS.has(name)


static func kit(name: String) -> Dictionary:
	return KITS.get(name, KITS["dungeon"])


static func clear_cache() -> void:
	_tex.clear()
	_pals.clear()
	_defs.clear()
	_wc_key = ""   # bỏ cache tường theo map (xem _ensure_wall_cache)


## Dict theme cho các chỗ khác trong game/editor đọc (khoá giống theme cũ; "dungeon" đánh dấu để MapArt chuyển về đây).
static func theme_def(name: String) -> Dictionary:
	if _defs.has(name):
		return _defs[name]
	var k := kit(name)
	_defs[name] = {"dungeon": name, "floor": ["classic/ground/cave_floor_1"], "floor_tint": k["tint"], "floor_wash": Color(0, 0, 0, 0),
		"wall": ["classic/ground/cave_floor_2"], "wall_tint": Color(0.4, 0.36, 0.34), "out": ["classic/ground/cave_floor_2"],
		"out_tint": Color(0.2, 0.17, 0.17), "out_pulse": false, "trees": [], "tree_density": 0.0, "props": [], "prop_density": 0.0,
		"prop_tint": Color.WHITE}
	return _defs[name]


## Bảng màu: floor/cap/face/rock x (thường, _l sáng, _d tối); rim = viền phía khối đặc; acc = màu nhấn (đinh tán, rêu, tia sáng, dung nham).
static func pal(name: String) -> Dictionary:
	if _pals.has(name):
		return _pals[name]
	var p: Dictionary
	match name:
		"dungeon_crypt":
			p = {"floor": Color8(84, 88, 100), "floor_l": Color8(102, 107, 120), "floor_d": Color8(64, 68, 80),
				"cap": Color8(96, 100, 112), "cap_l": Color8(142, 148, 164), "cap_d": Color8(62, 66, 78),
				"face": Color8(54, 58, 70), "face_l": Color8(82, 88, 104), "face_d": Color8(32, 34, 44),
				"rock": Color8(30, 32, 40), "rock_l": Color8(46, 50, 62), "rock_d": Color8(20, 21, 28), "rim": Color8(20, 21, 28), "acc": Color8(190, 198, 214)}
		"dungeon_ember":
			p = {"floor": Color8(92, 56, 46), "floor_l": Color8(112, 70, 56), "floor_d": Color8(70, 40, 34),
				"cap": Color8(104, 76, 68), "cap_l": Color8(150, 112, 96), "cap_d": Color8(68, 46, 44),
				"face": Color8(66, 40, 38), "face_l": Color8(96, 62, 56), "face_d": Color8(40, 22, 24),
				"rock": Color8(36, 24, 24), "rock_l": Color8(56, 38, 36), "rock_d": Color8(24, 14, 16), "rim": Color8(24, 14, 16), "acc": Color8(214, 150, 96)}
		"stonewall":
			p = {"floor": Color8(84, 128, 62), "floor_l": Color8(104, 152, 74), "floor_d": Color8(64, 104, 48),
				"cap": Color8(128, 126, 120), "cap_l": Color8(174, 172, 162), "cap_d": Color8(86, 84, 82),
				"face": Color8(92, 90, 88), "face_l": Color8(130, 128, 122), "face_d": Color8(52, 50, 52),
				"rock": Color8(70, 72, 74), "rock_l": Color8(100, 102, 102), "rock_d": Color8(44, 46, 50), "rim": Color8(40, 42, 46), "acc": Color8(88, 140, 60)}
		"icewall":
			p = {"floor": Color8(198, 214, 232), "floor_l": Color8(232, 242, 250), "floor_d": Color8(160, 182, 210),
				"cap": Color8(170, 208, 232), "cap_l": Color8(240, 250, 255), "cap_d": Color8(110, 150, 196),
				"face": Color8(120, 170, 214), "face_l": Color8(190, 228, 248), "face_d": Color8(66, 104, 160),
				"rock": Color8(44, 70, 112), "rock_l": Color8(78, 112, 164), "rock_d": Color8(26, 44, 80), "rim": Color8(40, 70, 120), "acc": Color8(255, 255, 255)}
		"lavawall":
			p = {"floor": Color8(58, 48, 48), "floor_l": Color8(76, 64, 62), "floor_d": Color8(40, 32, 34),
				"cap": Color8(70, 58, 60), "cap_l": Color8(104, 86, 84), "cap_d": Color8(40, 32, 36),
				"face": Color8(44, 34, 38), "face_l": Color8(70, 54, 56), "face_d": Color8(26, 20, 24),
				"rock": Color8(150, 44, 18), "rock_l": Color8(226, 104, 30), "rock_d": Color8(70, 22, 16), "rim": Color8(214, 84, 26), "acc": Color8(255, 170, 50)}
		"swamp":
			p = {"floor": Color8(110, 96, 60), "floor_l": Color8(132, 116, 76), "floor_d": Color8(80, 70, 44),
				"cap": Color8(58, 78, 44), "cap_l": Color8(104, 130, 74), "cap_d": Color8(34, 48, 30),
				"face": Color8(78, 58, 38), "face_l": Color8(112, 86, 56), "face_d": Color8(42, 30, 22),
				"rock": Color8(30, 46, 34), "rock_l": Color8(46, 70, 50), "rock_d": Color8(20, 32, 24), "rim": Color8(24, 34, 26), "acc": Color8(150, 110, 60)}
		"savanna":
			p = {"floor": Color8(150, 140, 70), "floor_l": Color8(176, 164, 90), "floor_d": Color8(110, 100, 50),
				"cap": Color8(62, 116, 50), "cap_l": Color8(116, 172, 80), "cap_d": Color8(34, 74, 36),
				"face": Color8(86, 60, 38), "face_l": Color8(126, 92, 56), "face_d": Color8(46, 32, 22),
				"rock": Color8(26, 60, 34), "rock_l": Color8(46, 100, 52), "rock_d": Color8(16, 40, 24), "rim": Color8(18, 44, 24), "acc": Color8(236, 196, 72)}
		"lizard":
			p = {"floor": Color8(200, 180, 130), "floor_l": Color8(224, 206, 156), "floor_d": Color8(160, 140, 96),
				"cap": Color8(176, 152, 100), "cap_l": Color8(220, 200, 146), "cap_d": Color8(110, 90, 58),
				"face": Color8(124, 100, 64), "face_l": Color8(164, 138, 92), "face_d": Color8(70, 54, 34),
				"rock": Color8(120, 100, 70), "rock_l": Color8(150, 128, 90), "rock_d": Color8(80, 64, 44), "rim": Color8(54, 42, 28), "acc": Color8(84, 134, 70)}
		"factory":
			p = {"floor": Color8(80, 84, 96), "floor_l": Color8(100, 106, 120), "floor_d": Color8(60, 64, 76),
				"cap": Color8(98, 106, 120), "cap_l": Color8(152, 162, 180), "cap_d": Color8(58, 64, 78),
				"face": Color8(64, 70, 84), "face_l": Color8(98, 106, 122), "face_d": Color8(34, 38, 48),
				"rock": Color8(36, 40, 52), "rock_l": Color8(60, 66, 82), "rock_d": Color8(22, 24, 32), "rim": Color8(22, 24, 32), "acc": Color8(236, 184, 40)}
		"coast":
			p = {"floor": Color8(226, 206, 150), "floor_l": Color8(244, 226, 176), "floor_d": Color8(190, 170, 120),
				"cap": Color8(92, 176, 206), "cap_l": Color8(190, 238, 246), "cap_d": Color8(52, 124, 166),
				"face": Color8(226, 240, 240), "face_l": Color8(255, 255, 255), "face_d": Color8(176, 200, 200),
				"rock": Color8(40, 100, 150), "rock_l": Color8(70, 140, 190), "rock_d": Color8(28, 70, 110), "rim": Color8(34, 96, 136), "acc": Color8(255, 255, 255)}
		"mushroom":
			p = {"floor": Color8(100, 76, 120), "floor_l": Color8(124, 96, 146), "floor_d": Color8(76, 56, 96),
				"cap": Color8(146, 52, 118), "cap_l": Color8(204, 112, 172), "cap_d": Color8(84, 30, 78),
				"face": Color8(224, 206, 172), "face_l": Color8(246, 234, 206), "face_d": Color8(150, 128, 96),
				"rock": Color8(28, 16, 42), "rock_l": Color8(56, 32, 76), "rock_d": Color8(14, 8, 24), "rim": Color8(40, 16, 46), "acc": Color8(110, 232, 222)}
		_:
			p = {"floor": Color8(96, 70, 50), "floor_l": Color8(114, 86, 62), "floor_d": Color8(74, 53, 38),
				"cap": Color8(98, 86, 80), "cap_l": Color8(138, 124, 112), "cap_d": Color8(64, 54, 50),
				"face": Color8(60, 49, 46), "face_l": Color8(86, 72, 66), "face_d": Color8(38, 30, 30),
				"rock": Color8(36, 29, 29), "rock_l": Color8(52, 43, 41), "rock_d": Color8(24, 19, 20), "rim": Color8(24, 19, 20), "acc": Color8(176, 156, 124)}
	_pals[name] = p
	return p


static func _h(x: int, y: int, salt: int) -> int:
	return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0x7FFFFFFF


# ------------------------------------------------------------------ phân loại ô
## Ngoài map = khối đặc.
static func _is_wall(walls: Dictionary, w: int, h: int, x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= w or y >= h or walls.has(Vector2i(x, y))


static func _is_floor(walls: Dictionary, w: int, h: int, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h and not walls.has(Vector2i(x, y))


## Ô tường "đặc" = cả 8 ô quanh đều là tường/ngoài map -> vẽ khối đặc (đá/băng/dung nham) thay vì mặt tường.
static func _is_deep(walls: Dictionary, w: int, h: int, x: int, y: int) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if not _is_wall(walls, w, h, x + dx, y + dy):
				return false
	return true


## F = sàn, C = mép tường (có mặt tường), R = khối đặc / ngoài map.
static func _kind(walls: Dictionary, w: int, h: int, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h:
		return "R"
	if not walls.has(Vector2i(x, y)):
		return "F"
	return "R" if _is_deep(walls, w, h, x, y) else "C"


static func _wall_name(walls: Dictionary, w: int, h: int, x: int, y: int) -> String:
	var kn := _kind(walls, w, h, x, y - 1)
	var ke := _kind(walls, w, h, x + 1, y)
	var ks := _kind(walls, w, h, x, y + 1)
	var kw := _kind(walls, w, h, x - 1, y)
	var d := ""
	d += "1" if (kn != "F" and kw != "F" and _is_floor(walls, w, h, x - 1, y - 1)) else "0"   # góc trong Tây-Bắc
	d += "1" if (kn != "F" and ke != "F" and _is_floor(walls, w, h, x + 1, y - 1)) else "0"   # Đông-Bắc
	d += "1" if (ks != "F" and ke != "F" and _is_floor(walls, w, h, x + 1, y + 1)) else "0"   # Đông-Nam
	d += "1" if (ks != "F" and kw != "F" and _is_floor(walls, w, h, x - 1, y + 1)) else "0"   # Tây-Nam
	return "w_%s%s%s%s%s_%d" % [kn, ke, ks, kw, d, _h(x, y, 5) % 2]


static func draw_floors(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int, th: Dictionary) -> void:
	var theme: String = th["dungeon"]
	var kd := kit(theme)
	# TỐI ƯU (web): lấy sẵn 4 mảnh sàn / 4 mảnh khối đặc 1 lần mỗi khung, không ghép chuỗi + tra cache cho từng ô nữa.
	var fl_tex: Array = []
	var dp_tex: Array = []
	if kd["floor"] != "tex":
		for i in 4:
			fl_tex.append(_kit_tex(theme, "floor_%d" % i))
	if kd["deep"] != "tex":
		for i in 4:
			dp_tex.append(_kit_tex(theme, "rock_%d" % i))
	var sq := Vector2(tile + 1.0, tile + 1.0)
	for ty in range(vr.position.y, vr.end.y):
		for tx in range(vr.position.x, vr.end.x):
			var pos := base + Vector2(tx, ty) * tile
			if tx >= 0 and ty >= 0 and tx < map_w and ty < map_h:
				if fl_tex.is_empty():
					_floor_cell(ci, theme, kd, tx, ty, pos, tile)
				else:
					ci.draw_texture_rect(fl_tex[_h(tx, ty, 1) % 4], Rect2(pos, sq), false)
			elif dp_tex.is_empty():
				_deep_cell(ci, theme, kd, tx, ty, pos, tile)
			else:
				ci.draw_texture_rect(dp_tex[_h(tx, ty, 2) % 4], Rect2(pos, sq), false)


## Ô sàn của kit: ảnh CÓ SẴN trong assets (floor "tex", có tint) hoặc mảnh sinh bằng code.
static func _floor_cell(ci: CanvasItem, theme: String, kd: Dictionary, tx: int, ty: int, pos: Vector2, tile: float) -> void:
	if kd["floor"] == "tex":
		var src: Array = kd["floor_src"]
		MapArt.blit(ci, String(src[_h(tx, ty, 1) % src.size()]), pos, Vector2(tile, tile), kd["floor_tint"])
	else:
		ci.draw_texture_rect(_kit_tex(theme, "floor_%d" % (_h(tx, ty, 1) % 4)), Rect2(pos, Vector2(tile + 1.0, tile + 1.0)), false)


## Khối đặc (đá / nước / dung nham / tán rừng...): ảnh có sẵn (deep "tex") hoặc mảnh sinh bằng code.
static func _deep_cell(ci: CanvasItem, theme: String, kd: Dictionary, tx: int, ty: int, pos: Vector2, tile: float) -> void:
	if kd["deep"] == "tex":
		var src: Array = kd["deep_src"]
		MapArt.blit(ci, String(src[_h(tx, ty, 2) % src.size()]), pos, Vector2(tile, tile), kd["deep_tint"])
	else:
		ci.draw_texture_rect(_kit_tex(theme, "rock_%d" % (_h(tx, ty, 2) % 4)), Rect2(pos, Vector2(tile + 1.0, tile + 1.0)), false)


# ------------------------------------------------------------------ CACHE TƯỜNG THEO MAP (tối ưu cho web)
## Trước đây MỖI KHUNG, với mỗi ô tường đang thấy, code tính lại chữ ký tường (12 lần tra từ điển + 9 lần kiểm tra "khối đặc" + ghép chuỗi + tra cache
## texture) và mảnh tường mới lần đầu thấy còn bị SINH BẰNG CODE (vẽ từng pixel) ngay lúc đang đi -> trên web (GDScript chậm hơn) bị khựng.
## Giờ: khi vào map (lần vẽ đầu tiên) dựng 1 lần cho CẢ map: lưới loại ô + texture của từng ô tường, và sinh sẵn mọi mảnh cần dùng. Mỗi khung chỉ còn tra mảng.
const WK_FLOOR := 0   # sàn
const WK_SHADE := 1   # sàn có tường ở phía bắc (đổ bóng)
const WK_DEEP := 2    # khối đặc / ngoài map
const WK_WALL := 3    # tường có mặt (dùng texture riêng)
static var _wc_key := ""
static var _wc_w := 0
static var _wc_h := 0
static var _wc_flag := PackedByteArray()
static var _wc_tex: Array = []            # chỉ số y*w+x -> Texture2D (ô WK_WALL), còn lại null
static var _wc_shade: Texture2D = null
static var _wc_deep: Array = []           # 4 mảnh khối đặc (khi deep không phải "tex")


## Loại ô theo lưới byte: 0 = F (sàn), 1 = C (mép tường), 2 = R (khối đặc / ngoài map). Giống _kind() nhưng O(1) trên mảng.
static func _wall_grid(walls: Dictionary, w: int, h: int) -> PackedByteArray:
	var wg := PackedByteArray()
	wg.resize(w * h)
	for c in walls:
		var v := c as Vector2i
		if v.x >= 0 and v.y >= 0 and v.x < w and v.y < h:
			wg[v.y * w + v.x] = 1
	var kg := PackedByteArray()
	kg.resize(w * h)
	for y in h:
		for x in w:
			if wg[y * w + x] == 0:
				continue
			var deep := true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h and wg[ny * w + nx] == 0:
						deep = false
			kg[y * w + x] = 2 if deep else 1
	return kg


static func _kc(kg: PackedByteArray, w: int, h: int, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return 2
	return kg[y * w + x]


## Cùng kết quả với _wall_name() nhưng dùng lưới kg.
static func _wall_name_g(kg: PackedByteArray, w: int, h: int, x: int, y: int) -> String:
	var kn := _kc(kg, w, h, x, y - 1)
	var ke := _kc(kg, w, h, x + 1, y)
	var ks := _kc(kg, w, h, x, y + 1)
	var kw := _kc(kg, w, h, x - 1, y)
	var d := ""
	d += "1" if (kn != 0 and kw != 0 and _kc(kg, w, h, x - 1, y - 1) == 0 and x - 1 >= 0 and y - 1 >= 0) else "0"
	d += "1" if (kn != 0 and ke != 0 and _kc(kg, w, h, x + 1, y - 1) == 0 and x + 1 < w and y - 1 >= 0) else "0"
	d += "1" if (ks != 0 and ke != 0 and _kc(kg, w, h, x + 1, y + 1) == 0 and x + 1 < w and y + 1 < h) else "0"
	d += "1" if (ks != 0 and kw != 0 and _kc(kg, w, h, x - 1, y + 1) == 0 and x - 1 >= 0 and y + 1 < h) else "0"
	return "w_%s%s%s%s%s_%d" % ["FCR"[kn], "FCR"[ke], "FCR"[ks], "FCR"[kw], d, _h(x, y, 5) % 2]


static func _ensure_wall_cache(wall_set: Dictionary, w: int, h: int, kit_id: String) -> void:
	var key := "%s|%d|%d|%d" % [kit_id, w, h, wall_set.size()]
	if key == _wc_key:
		return
	_wc_key = key
	_wc_w = w
	_wc_h = h
	var kg := _wall_grid(wall_set, w, h)
	_wc_flag = PackedByteArray()
	_wc_flag.resize(w * h)
	_wc_tex = []
	_wc_tex.resize(w * h)
	for y in h:
		for x in w:
			var i := y * w + x
			var k := int(kg[i])
			if k == 0:
				_wc_flag[i] = WK_SHADE if (y > 0 and kg[(y - 1) * w + x] != 0 and wall_set.has(Vector2i(x, y - 1))) else WK_FLOOR
			elif k == 2:
				_wc_flag[i] = WK_DEEP
			else:
				_wc_flag[i] = WK_WALL
				_wc_tex[i] = _kit_tex(kit_id, _wall_name_g(kg, w, h, x, y))   # sinh sẵn mảnh tường ngay lúc vào map
	_wc_shade = _kit_tex(kit_id, "shade")
	_wc_deep = []
	if kit(kit_id)["deep"] != "tex":
		for i in 4:
			_wc_deep.append(_kit_tex(kit_id, "rock_%d" % i))


static func draw_walls_over(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int,
		wall_set: Dictionary, kit_id: String, t: float) -> void:
	_ensure_wall_cache(wall_set, map_w, map_h, kit_id)
	var kd := kit(kit_id)
	var anim: Dictionary = kd.get("anim", {})
	var ts := Vector2(tile + 1.0, tile + 1.0)
	var flags := _wc_flag
	var has_anim := not anim.is_empty()
	for ty in range(vr.position.y, vr.end.y):
		for tx in range(vr.position.x, vr.end.x):
			var pos := base + Vector2(tx, ty) * tile
			var inside := tx >= 0 and ty >= 0 and tx < map_w and ty < map_h
			var fl := WK_DEEP
			if inside:
				fl = flags[ty * map_w + tx]
			if fl == WK_FLOOR:
				continue
			if fl == WK_SHADE:
				ci.draw_texture_rect(_wc_shade, Rect2(pos, ts), false)   # có tường phía bắc -> bóng đổ
				continue
			if fl == WK_DEEP:
				if _wc_deep.is_empty():
					_deep_cell(ci, kit_id, kd, tx, ty, pos, tile)
				else:
					ci.draw_texture_rect(_wc_deep[_h(tx, ty, 2) % 4], Rect2(pos, ts), false)
				if has_anim:   # nước / dung nham nhấp nháy, mỗi ô lệch pha theo toạ độ
					var ac: Color = anim["c"]
					var a := float(anim["a"]) + float(anim["b"]) * sin(t * 1.6 + float(_h(tx, ty, 9) % 628) / 100.0)
					ci.draw_rect(Rect2(pos, ts), Color(ac.r, ac.g, ac.b, a))
			else:
				ci.draw_texture_rect(_wc_tex[ty * map_w + tx], Rect2(pos, ts), false)


## Nền + tường của theme kit (dùng khi theme chính là kit).
static func draw_ground(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int,
		wall_set: Dictionary, th: Dictionary, t: float) -> void:
	draw_floors(ci, vr, base, tile, map_w, map_h, th)
	draw_walls_over(ci, vr, base, tile, map_w, map_h, wall_set, String(th["dungeon"]), t)


static func draw_floor(ci: CanvasItem, th: Dictionary, pos: Vector2, ts: Vector2, cell: Vector2i) -> void:
	var theme := String(th["dungeon"])
	_floor_cell(ci, theme, kit(theme), cell.x, cell.y, pos, ts.x)


# ------------------------------------------------------------------ decor (ổn định: mỗi ô tự quyết định theo toạ độ, không dùng dãy ngẫu nhiên chung)
## Mỗi khối 2x2 ô có xác suất `dens`‰ có 1 vật; vị trí trong khối, loại vật, cây hay vật nhỏ do hash(toạ độ). Không đặt sát tường (giữ lối đi) hay sát cổng/đền.
## Đổi tường chỉ đổi decor ở các khối bị ảnh hưởng; phần còn lại giữ nguyên.
static func gen_decor(map_id: String, theme: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i) -> Array:
	var out: Array = []
	if w <= 4 or h <= 4:
		return out
	var k := kit(theme)
	var dens: int = int(k["dens"])
	var props: Array = k["props"]
	var trees: Array = k["trees"]
	var tree_pct: int = int(k["tree_pct"])
	var salt := hash(map_id) & 0xFFFF
	var real := temple.x > -50
	for by in range((h >> 1) + 1):
		for bx in range((w >> 1) + 1):
			if _h(bx, by, 11 + salt) % 1000 >= dens:
				continue
			var h2 := _h(bx, by, 23 + salt)
			var x := bx * 2 + (h2 & 1)
			var y := by * 2 + ((h2 >> 1) & 1)
			if x < 1 or y < 1 or x >= w - 1 or y >= h - 1:
				continue
			var near_wall := false
			if bool(k.get("shore", false)):
				near_wall = walls.has(Vector2i(x, y))   # đầm lầy / bờ biển: sậy, vỏ sò sát mép nước cũng được
			else:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if walls.has(Vector2i(x + dx, y + dy)):
							near_wall = true
			if near_wall:
				continue
			if real and MapArt._dist_to_keys(Vector2i(x, y), gates, temple) < 3:
				continue
			var hv := _h(x, y, 31 + salt)
			if not trees.is_empty() and _h(x, y, 41 + salt) % 100 < tree_pct:
				out.append({"k": "tree", "x": x, "y": y, "f": String(trees[(hv >> 4) % trees.size()]), "ph": 0})
			else:
				out.append({"k": "prop", "x": x, "y": y, "f": _pick_prop(props, hv), "ph": 0})
	out.sort_custom(func(a, b): return int(a["y"]) < int(b["y"]) or (int(a["y"]) == int(b["y"]) and int(a["x"]) < int(b["x"])))
	return out


static func _pick_prop(props: Array, hv: int) -> String:
	var total := 0
	for g in props:
		total += int(g["w"])
	var r := hv % total
	for g in props:
		if r < int(g["w"]):
			var keys: Array = g["f"]
			return String(keys[(hv >> 4) % keys.size()])
		r -= int(g["w"])
	return String(props[0]["f"][0])


# ------------------------------------------------------------------ sinh mảnh
static func _kit_tex(theme: String, name: String) -> Texture2D:
	var key := theme + "|" + name
	if _tex.has(key):
		return _tex[key]
	var tex: Texture2D = null
	var path := "res://map/assets/dungeon/%s/%s.png" % [theme, name]   # ảnh người dùng thay (nếu có)
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			tex = ImageTexture.create_from_image(im)
	if tex == null:
		tex = ImageTexture.create_from_image(_make(theme, name))
	_tex[key] = tex
	return tex


static func _make(theme: String, name: String) -> Image:
	var p := pal(theme)
	var k := kit(theme)
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	if name.begins_with("floor_"):
		_draw_floor(img, p, k, int(name.substr(6)))
	elif name == "shade":   # bóng đổ xuống sàn phía nam tường: 7 hàng trên cùng, đậm dần lên trên
		img.fill(Color(0, 0, 0, 0))
		for y in range(7):
			img.fill_rect(Rect2i(0, y, S, 1), Color(0, 0, 0, 0.5 * (1.0 - float(y) / 7.0)))
	elif name.begins_with("rock_"):
		_draw_deep(img, p, k, int(name.substr(5)))
	else:
		_draw_wall(img, p, k, name)
	return img


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < S and y < S:
		img.set_pixel(x, y, c)


static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for yy in range(cy - r, cy + r + 1):
		for xx in range(cx - r, cx + r + 1):
			if (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) <= r * r:
				_px(img, xx, yy, c)


static func _line(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var n := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in range(n + 1):
		var f := float(i) / float(maxi(n, 1))
		_px(img, roundi(lerpf(float(x0), float(x1), f)), roundi(lerpf(float(y0), float(y1), f)), c)


static func _draw_floor(img: Image, p: Dictionary, k: Dictionary, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + v * 977
	var fl: Color = p["floor"]
	var fl_l: Color = p["floor_l"]
	var fl_d: Color = p["floor_d"]
	img.fill(fl)
	var kind: String = k["floor"]
	if kind == "tex":
		return   # sàn lấy từ ảnh có sẵn (xem _floor_cell)
	if kind == "planks":   # ván gỗ ngang, mỗi ván cao 8px
		for row in range(4):
			var y0 := row * 8
			img.fill_rect(Rect2i(0, y0, S, 8), fl.lerp(fl_l if rng.randf() < 0.5 else fl_d, 0.3))
			img.fill_rect(Rect2i(0, y0, S, 1), fl_l.lerp(fl, 0.4))
			img.fill_rect(Rect2i(0, y0 + 7, S, 1), fl_d)
			img.fill_rect(Rect2i(rng.randi_range(4, S - 5), y0 + 1, 1, 6), fl_d)   # mối nối dọc
		for i in range(36):
			_px(img, rng.randi() % S, rng.randi() % S, fl.lerp(fl_d if rng.randf() < 0.5 else fl_l, 0.45))
	elif kind == "grass":
		for i in range(90):
			_px(img, rng.randi() % S, rng.randi() % S, fl.lerp(fl_d if rng.randf() < 0.5 else fl_l, 0.5))
		for i in range(9):   # ngọn cỏ sáng
			var x := rng.randi_range(1, S - 3)
			var y := rng.randi_range(3, S - 2)
			_px(img, x, y, fl_l)
			_px(img, x, y - 1, fl_l)
			_px(img, x + 1, y - 2, fl_l)
		for i in range(3):
			var x := rng.randi_range(0, S - 2)
			var y := rng.randi_range(0, S - 1)
			_px(img, x, y, fl_d)
			_px(img, x + 1, y, fl_d)
	elif kind == "snow":
		for i in range(70):
			_px(img, rng.randi() % S, rng.randi() % S, fl.lerp(fl_d if rng.randf() < 0.55 else fl_l, 0.5))
		for i in range(2):   # vết nứt mảnh trên tuyết
			var x := rng.randi_range(4, S - 12)
			var y := rng.randi_range(4, S - 4)
			for j in range(rng.randi_range(5, 9)):
				_px(img, x + j, y + int(j / 3.0) % 2, fl.lerp(fl_d, 0.7))
		for i in range(5):
			_px(img, rng.randi() % S, rng.randi() % S, Color.WHITE)
	else:   # ash: nền tro núi lửa, thỉnh thoảng có đốm than hồng
		for i in range(110):
			_px(img, rng.randi() % S, rng.randi() % S, fl.lerp(fl_d if rng.randf() < 0.6 else fl_l, 0.55))
		for i in range(3):
			_px(img, rng.randi() % S, rng.randi() % S, Color8(210, 92, 30))
		for i in range(2):
			var x := rng.randi_range(0, S - 7)
			var y := rng.randi() % S
			for j in range(rng.randi_range(3, 6)):
				_px(img, x + j, y + rng.randi_range(0, 1), fl_d)


## Khối đặc: đá tối (rock), đá tảng xám có rêu (rubble), khối băng góc cạnh (icedeep), hồ dung nham (lava).
static func _draw_deep(img: Image, p: Dictionary, k: Dictionary, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4300 + v * 613
	var rock: Color = p["rock"]
	var rock_l: Color = p["rock_l"]
	var rock_d: Color = p["rock_d"]
	img.fill(rock)
	var kind: String = k["deep"]
	if kind == "rock" or kind == "rubble":
		var big := kind == "rubble"
		for i in range(9 if big else 10):
			var bw := rng.randi_range(7, 13) if big else rng.randi_range(4, 9)
			var bh := rng.randi_range(5, 10) if big else rng.randi_range(3, 7)
			var bx := rng.randi_range(1, S - bw - 1)
			var by := rng.randi_range(1, S - bh - 1)
			img.fill_rect(Rect2i(bx, by, bw, bh), rock_l)
			img.fill_rect(Rect2i(bx, by + bh - 1, bw, 1), rock_d)
			img.fill_rect(Rect2i(bx + bw - 1, by, 1, bh), rock_d)
			if big:
				img.fill_rect(Rect2i(bx + 1, by + 1, maxi(1, bw / 2), 1), rock_l.lerp(Color.WHITE, 0.25))
		for i in range(30):
			_px(img, rng.randi() % S, rng.randi() % S, rock_d if rng.randf() < 0.5 else rock_l)
		if big:   # rêu
			for i in range(10):
				_px(img, rng.randi() % S, rng.randi() % S, rock_l.lerp(p["acc"], 0.6))
	elif kind == "icedeep":
		for i in range(7):   # mặt băng góc cạnh
			var x := rng.randi_range(0, S - 7)
			var y := rng.randi_range(0, S - 7)
			var fw := rng.randi_range(6, 14)
			var fh := rng.randi_range(6, 14)
			var col := rock.lerp(rock_l, rng.randf() * 0.8)
			for r in range(fh):
				var half := int(float(fw) * 0.5 * float(r) / float(fh))
				img.fill_rect(Rect2i(x + fw / 2 - half, y + r, half * 2 + 1, 1), col)
			_line(img, x + fw / 2, y, x, y + fh - 1, rock_l.lerp(Color.WHITE, 0.5))
		for i in range(12):
			_px(img, rng.randi() % S, rng.randi() % S, Color8(200, 230, 255))
	elif kind == "forest":   # tán rừng đặc
		for i in range(11):
			var fr := rng.randi_range(4, 8)
			var fcx := rng.randi_range(0, S)
			var fcy := rng.randi_range(0, S)
			_disc(img, fcx, fcy, fr, rock.lerp(rock_l, rng.randf() * 0.9))
			_disc(img, fcx - 1, fcy - 1, fr - 2, rock_l.lerp(Color8(120, 170, 90), rng.randf() * 0.4))
		for i in range(24):
			_px(img, rng.randi() % S, rng.randi() % S, rock_d)
	elif kind == "machine":   # tấm máy: ống, đinh, đèn báo
		for y in range(0, S, 8):
			img.fill_rect(Rect2i(0, y, S, 1), rock_l)
		for px0 in [rng.randi_range(3, 12), rng.randi_range(18, 28)]:
			img.fill_rect(Rect2i(px0, 0, 2, S), rock_l)
			img.fill_rect(Rect2i(px0 + 2, 0, 1, S), rock_d)
		for i in range(4):
			var mbx := rng.randi_range(2, S - 5)
			var mby := rng.randi_range(2, S - 5)
			img.fill_rect(Rect2i(mbx, mby, 3, 3), rock_l)
			_px(img, mbx + 1, mby + 1, Color8(236, 150, 40) if rng.randf() < 0.5 else rock_d)
	elif kind == "myc":   # sợi nấm tối + đốm bào tử phát sáng
		for i in range(9):
			var hx := float(rng.randi() % S)
			var hy := float(rng.randi() % S)
			var ha := rng.randf() * 6.28
			for j in range(rng.randi_range(8, 18)):
				ha += rng.randf_range(-0.5, 0.5)
				hx += cos(ha)
				hy += sin(ha)
				_px(img, roundi(hx), roundi(hy), rock.lerp(rock_l, 0.8))
		for i in range(14):
			_px(img, rng.randi() % S, rng.randi() % S, rock.lerp(p["acc"], 0.85))
	elif kind == "tex":
		pass   # khối đặc lấy từ ảnh có sẵn (xem _deep_cell)
	else:   # lava
		for i in range(8):
			var bw := rng.randi_range(5, 12)
			var bh := rng.randi_range(4, 8)
			img.fill_rect(Rect2i(rng.randi_range(0, S - bw), rng.randi_range(0, S - bh), bw, bh), rock.lerp(rock_l, 0.55 + rng.randf() * 0.3))
		for i in range(3):   # điểm nóng
			var bw := rng.randi_range(2, 5)
			var bh := rng.randi_range(2, 3)
			img.fill_rect(Rect2i(rng.randi_range(0, S - bw), rng.randi_range(0, S - bh), bw, bh), p["acc"])
		for i in range(6):   # vảy đá nguội
			var bw := rng.randi_range(4, 8)
			var bh := rng.randi_range(3, 5)
			img.fill_rect(Rect2i(rng.randi_range(1, S - bw - 1), rng.randi_range(1, S - bh - 1), bw, bh), rock_d.lerp(Color8(30, 14, 14), 0.5))


## Chi tiết ở góc ngoài của mép tường: đinh tán / rêu / tinh thể / đốm than.
static func _stud(img: Image, p: Dictionary, k: Dictionary, x: int, y: int) -> void:
	var acc: Color = p["acc"]
	var kind: String = k["stud"]
	if kind == "rivet":
		img.fill_rect(Rect2i(x, y, 3, 3), acc)
		_px(img, x + 2, y + 2, p["cap_d"])
		_px(img, x, y, p["cap_l"])
	elif kind == "moss":
		img.fill_rect(Rect2i(x, y + 1, 4, 2), acc)
		img.fill_rect(Rect2i(x + 1, y, 2, 4), acc)
		_px(img, x + 1, y + 1, acc.lerp(Color.WHITE, 0.35))
	elif kind == "reed":
		img.fill_rect(Rect2i(x + 1, y, 1, 5), p["cap_l"])
		img.fill_rect(Rect2i(x + 1, y - 1, 1, 2), acc)
	elif kind == "bolt":
		img.fill_rect(Rect2i(x, y, 3, 3), acc)
		_px(img, x + 2, y + 2, p["cap_d"])
		_px(img, x, y, Color8(255, 230, 150))
	elif kind == "foam":
		img.fill_rect(Rect2i(x, y + 1, 4, 1), Color.WHITE)
		img.fill_rect(Rect2i(x + 1, y, 2, 3), Color.WHITE)
	elif kind == "spore":
		img.fill_rect(Rect2i(x, y, 2, 2), acc)
		_px(img, x - 1, y, Color(p["cap"]).lerp(acc, 0.4))
		_px(img, x + 2, y + 1, Color(p["cap"]).lerp(acc, 0.4))
	elif kind == "crystal":
		_px(img, x + 1, y, Color.WHITE)
		_px(img, x + 1, y + 2, Color.WHITE)
		img.fill_rect(Rect2i(x, y + 1, 3, 1), Color.WHITE)
		_px(img, x + 1, y + 1, Color8(150, 210, 255))
	else:
		img.fill_rect(Rect2i(x, y, 2, 2), acc)
		_px(img, x, y, Color8(255, 230, 150))


## name = "w_<N><E><S><W><4 bit góc trong>_<biến thể>"
static func _draw_wall(img: Image, p: Dictionary, k: Dictionary, name: String) -> void:
	var parts := name.split("_")
	var code: String = parts[1]
	var v := int(parts[2])
	var kn: String = code[0]
	var ke: String = code[1]
	var ks: String = code[2]
	var kw: String = code[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + v * 389 + hash(code) % 1000
	var cap: Color = p["cap"]
	var cl: Color = p["cap_l"]
	var cdk: Color = p["cap_d"]
	var fc: Color = p["face"]
	var fcl: Color = p["face_l"]
	var fd: Color = p["face_d"]
	var rim: Color = p["rim"]
	var acc: Color = p["acc"]
	var style: String = k["cap"]
	img.fill(cap)
	# --- mặt trên theo kiểu tường
	if style == "brick":   # gạch 16x16 so le
		for i in range(34):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.5 else cdk, 0.35))
		var seam := cap.lerp(cdk, 0.55)
		img.fill_rect(Rect2i(15, 0, 1, 16), seam)
		img.fill_rect(Rect2i(7, 16, 1, 16), seam)
		img.fill_rect(Rect2i(23, 16, 1, 16), seam)
		img.fill_rect(Rect2i(0, 15, S, 1), seam)
		img.fill_rect(Rect2i(0, 16, S, 1), cap.lerp(cl, 0.18))
	elif style == "boulder":   # đá tảng xếp 3 hàng, khe lệch, chấm rêu
		for i in range(40):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.5 else cdk, 0.3))
		var seam2 := cap.lerp(cdk, 0.7)
		var ys := [0, 10 + v, 21 + v, S]
		for bi in range(3):
			var ya: int = ys[bi]
			var yb: int = ys[bi + 1]
			if bi > 0:
				img.fill_rect(Rect2i(0, ya, S, 1), seam2)
			img.fill_rect(Rect2i(rng.randi_range(5, 12), ya, 1, yb - ya), seam2)
			img.fill_rect(Rect2i(rng.randi_range(18, 27), ya, 1, yb - ya), seam2)
			img.fill_rect(Rect2i(0, ya + 1, S, 1), cap.lerp(cl, 0.22))
		for i in range(6):
			var mx := rng.randi() % S
			var my := rng.randi() % S
			_px(img, mx, my, cap.lerp(acc, 0.7))
			_px(img, mx + 1, my, cap.lerp(acc, 0.5))
	elif style == "ice":   # băng trong: dốc sáng + vệt phản chiếu chéo + đường nứt
		for y in range(S):
			img.fill_rect(Rect2i(0, y, S, 1), cl.lerp(cap, minf(1.0, float(y) / float(S) * 1.4)))
		for i in range(2):
			var gx := rng.randi_range(2, S - 10)
			_line(img, gx, S, gx + 10, 0, cap.lerp(Color.WHITE, 0.6))
			_line(img, gx + 3, S, gx + 13, 0, cap.lerp(Color.WHITE, 0.3))
		for i in range(3):
			var cx := rng.randi_range(0, S - 8)
			var cy := rng.randi_range(0, S - 8)
			_line(img, cx, cy, cx + 7, cy + 4, cap.lerp(cdk, 0.55))
		for i in range(8):
			_px(img, rng.randi() % S, rng.randi() % S, Color.WHITE)
	elif style == "reeds":   # bờ sậy: nhiều sợi đứng, thỉnh thoảng có bông nâu
		for i in range(40):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cdk, rng.randf() * 0.6))
		for x in range(0, S, 2):
			var rtop := rng.randi_range(0, 10)
			var rln := rng.randi_range(10, 24)
			img.fill_rect(Rect2i(x, rtop, 1, rln), cap.lerp(cl if rng.randf() < 0.5 else cdk, 0.55 + rng.randf() * 0.3))
			if rng.randf() < 0.18:
				img.fill_rect(Rect2i(x, rtop, 1, 3), acc)
	elif style == "canopy":   # tán lá: các cụm lá tròn sáng/tối
		for i in range(30):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cdk, rng.randf() * 0.7))
		for i in range(8):
			var cr := rng.randi_range(4, 7)
			var ccx := rng.randi_range(-1, S)
			var ccy := rng.randi_range(-1, S)
			_disc(img, ccx, ccy, cr, cap.lerp(cdk, 0.35))
			_disc(img, ccx - 1, ccy - 1, cr - 2, cap.lerp(cl, 0.55 + rng.randf() * 0.35))
	elif style == "ruin":   # đá sa thạch xếp hàng, nứt, thỉnh thoảng có ô khắc ký hiệu
		for i in range(40):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.5 else cdk, 0.3))
		var seam3 := cap.lerp(cdk, 0.7)
		var ys3 := [0, 10 + v, 21 + v, S]
		for bi in range(3):
			var ya3: int = ys3[bi]
			var yb3: int = ys3[bi + 1]
			if bi > 0:
				img.fill_rect(Rect2i(0, ya3, S, 1), seam3)
			img.fill_rect(Rect2i(rng.randi_range(5, 12), ya3, 1, yb3 - ya3), seam3)
			img.fill_rect(Rect2i(rng.randi_range(18, 27), ya3, 1, yb3 - ya3), seam3)
			img.fill_rect(Rect2i(0, ya3 + 1, S, 1), cap.lerp(cl, 0.22))
		if v == 1:
			var gc := cap.lerp(cdk, 0.8)
			img.fill_rect(Rect2i(11, 11, 10, 1), gc)
			img.fill_rect(Rect2i(11, 20, 10, 1), gc)
			img.fill_rect(Rect2i(11, 11, 1, 10), gc)
			img.fill_rect(Rect2i(20, 11, 1, 10), gc)
			_line(img, 13, 15, 18, 15, gc)
			_line(img, 15, 13, 15, 18, gc)
		for i in range(2):
			var kx := rng.randi_range(0, S - 9)
			var ky := rng.randi_range(0, S - 9)
			_line(img, kx, ky, kx + rng.randi_range(3, 7), ky + rng.randi_range(3, 7), cap.lerp(cdk, 0.8))
		for i in range(6):
			var rmx := rng.randi() % S
			var rmy := rng.randi() % S
			_px(img, rmx, rmy, cap.lerp(acc, 0.7))
			_px(img, rmx + 1, rmy, cap.lerp(acc, 0.5))
	elif style == "plate":   # tấm thép 16x16: khe, đinh tán, vân xước
		for i in range(30):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.5 else cdk, 0.25))
		for yy in range(2, S, 4):
			img.fill_rect(Rect2i(0, yy, S, 1), cap.lerp(cl, 0.12))
		var seam4 := cap.lerp(cdk, 0.8)
		img.fill_rect(Rect2i(15, 0, 1, S), seam4)
		img.fill_rect(Rect2i(0, 15, S, 1), seam4)
		img.fill_rect(Rect2i(16, 0, 1, S), cap.lerp(cl, 0.3))
		img.fill_rect(Rect2i(0, 16, S, 1), cap.lerp(cl, 0.3))
		for bx in [3, 12, 19, 28]:
			for by in [3, 12, 19, 28]:
				_px(img, bx, by, cap.lerp(acc, 0.35))
				_px(img, bx + 1, by + 1, cdk)
	elif style == "shore":   # nước nông: dốc sáng ở trên, gợn sóng, đốm tối
		for y in range(S):
			img.fill_rect(Rect2i(0, y, S, 1), cl.lerp(cap, minf(1.0, 0.4 + float(y) / float(S) * 0.7)))
		for i in range(7):
			var wx := rng.randi_range(0, S - 9)
			var wy := rng.randi() % S
			_line(img, wx, wy, wx + 3, wy - 1, cap.lerp(cl, 0.7))
			_line(img, wx + 3, wy - 1, wx + 6, wy, cap.lerp(cl, 0.7))
		for i in range(10):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cdk, 0.5))
	elif style == "shroom":   # mũ nấm: mảng sáng + chấm trắng
		for i in range(34):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.4 else cdk, 0.35))
		for i in range(3):
			var sr := rng.randi_range(5, 8)
			var sx := rng.randi_range(2, S - 2)
			var sy := rng.randi_range(0, S)
			_disc(img, sx, sy, sr, cap.lerp(cl, 0.5))
			_disc(img, sx - 1, sy - 1, sr - 3, cap.lerp(cl, 0.85))
		for i in range(5):
			_disc(img, rng.randi_range(2, S - 2), rng.randi_range(2, S - 2), [1, 1, 2][rng.randi() % 3], Color8(250, 240, 226))
	else:   # basalt: đá núi lửa tối với 2 khe nứt phát sáng
		for i in range(60):
			_px(img, rng.randi() % S, rng.randi() % S, cap.lerp(cl if rng.randf() < 0.4 else cdk, 0.4))
		for i in range(2):
			var cx := rng.randi_range(3, S - 4)
			var cy := rng.randi_range(0, 6)
			while cy < S - 2:
				var ny := cy + rng.randi_range(3, 6)
				var nx := clampi(cx + rng.randi_range(-3, 3), 1, S - 2)
				_line(img, cx, cy, nx, ny, cdk.lerp(acc, 0.8))
				_line(img, cx + 1, cy, nx + 1, ny, cdk.lerp(p["rock_d"], 0.7))
				cx = nx
				cy = ny
	# --- mặt trước (khi phía nam là sàn)
	var cap_h := S   # chiều cao vùng mặt trên
	if ks == "F":
		var fy := S - FACE_H
		cap_h = fy
		for r in range(FACE_H):
			img.fill_rect(Rect2i(0, fy + r, S, 1), fc.lerp(fd, float(r) / (float(FACE_H) * 1.6)))
		img.fill_rect(Rect2i(0, fy, S, 1), cdk)
		img.fill_rect(Rect2i(0, fy + 1, S, 1), fcl)
		img.fill_rect(Rect2i(0, S - 1, S, 1), fd)
		if style == "brick" or style == "boulder" or style == "ruin":
			var x := 5 + (v * 4) % 9
			while x < S - 1:   # khe gạch dọc trên mặt trước
				img.fill_rect(Rect2i(x, fy + 2, 1, FACE_H - 3), fd)
				x += 11
		for i in range(10):
			_px(img, rng.randi() % S, fy + 2 + rng.randi() % (FACE_H - 3), fc.lerp(fcl if rng.randf() < 0.5 else fd, 0.4))
		if style == "ice":   # nhũ băng rủ xuống
			for x in range(2, S - 2, 5):
				var ih := rng.randi_range(3, 6)
				for j in range(ih):
					img.fill_rect(Rect2i(x, fy + 2 + j, maxi(1, 2 - int(j / 3.0)), 1), fcl)
		elif style == "canopy":   # thân cây
			for x in range(3, S - 2, 7):
				img.fill_rect(Rect2i(x, fy + 2, 2, FACE_H - 3), fd)
				img.fill_rect(Rect2i(x + 1, fy + 2, 1, FACE_H - 3), fc.lerp(fcl, 0.4))
		elif style == "plate":   # vạch cảnh báo vàng - đen
			for r in range(FACE_H - 4, FACE_H):
				for x in range(S):
					_px(img, x, fy + r, acc if (((x + r) >> 2) & 1) == 0 else Color8(40, 40, 44))
		elif style == "reeds":   # rễ / bùn
			for x in range(1, S, 3):
				img.fill_rect(Rect2i(x, fy + 2, 1, rng.randi_range(4, 9)), fd)
		elif style == "shroom":   # thân nấm có vân
			for x in range(2, S - 2, 4):
				img.fill_rect(Rect2i(x, fy + 2, 1, FACE_H - 3), fc.lerp(fd, 0.45))
		elif style == "shore":   # vệt cát ướt sát chân bọt
			img.fill_rect(Rect2i(0, fy + FACE_H - 3, S, 3), Color8(214, 196, 150))
		elif style == "basalt":   # chân tường rực đỏ như đang chạm dung nham
			for r in range(4):
				img.fill_rect(Rect2i(0, S - 1 - r, S, 1), fd.lerp(acc, 0.55 - float(r) * 0.12))
			for i in range(4):
				_px(img, rng.randi() % S, S - 2 - rng.randi() % 3, Color8(255, 200, 90))
	# --- mép theo từng hướng: sàn = vát sáng/tối, khối đặc = viền (rim), tường nối tiếp = không vẽ
	if kn == "F":
		img.fill_rect(Rect2i(0, 0, S, 1), cl)
		img.fill_rect(Rect2i(0, 1, S, 1), cap.lerp(cl, 0.5))
	elif kn == "R":
		img.fill_rect(Rect2i(0, 0, S, 2), rim)
	if kw == "F":
		img.fill_rect(Rect2i(0, 0, 1, cap_h), cl)
		img.fill_rect(Rect2i(1, 0, 1, cap_h), cap.lerp(cl, 0.5))
		if cap_h < S:
			img.fill_rect(Rect2i(0, cap_h, 1, S - cap_h), fd)
	elif kw == "R":
		img.fill_rect(Rect2i(0, 0, 2, S), rim)
	if ke == "F":
		img.fill_rect(Rect2i(S - 1, 0, 1, cap_h), cdk)
		img.fill_rect(Rect2i(S - 2, 0, 1, cap_h), cap.lerp(cdk, 0.5))
		if cap_h < S:
			img.fill_rect(Rect2i(S - 1, cap_h, 1, S - cap_h), fd)
	elif ke == "R":
		img.fill_rect(Rect2i(S - 2, 0, 2, S), rim)
	if ks == "R":
		img.fill_rect(Rect2i(0, S - 2, S, 2), rim)
	# --- chi tiết ở góc ngoài (cả hai cạnh kề đều là sàn)
	if kn == "F" and kw == "F":
		_stud(img, p, k, 3, 3)
	if kn == "F" and ke == "F":
		_stud(img, p, k, S - 6, 3)
	if ks == "F" and kw == "F":
		_stud(img, p, k, 3, cap_h - 6)
	if ks == "F" and ke == "F":
		_stud(img, p, k, S - 6, cap_h - 6)
	# --- góc trong (sàn lấn vào chéo): vát nhỏ
	if code[4] == "1":
		img.fill_rect(Rect2i(0, 0, 3, 3), cl)
	if code[5] == "1":
		img.fill_rect(Rect2i(S - 3, 0, 3, 3), cl)
	if code[6] == "1":
		img.fill_rect(Rect2i(S - 3, S - 3, 3, 3), cdk)
	if code[7] == "1":
		img.fill_rect(Rect2i(0, S - 3, 3, 3), cdk)