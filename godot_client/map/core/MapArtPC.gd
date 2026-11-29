class_name MapArtPC
extends RefCounted
## Map ngoài trời kiểu Pixel Crawler (theme "grass" và theme lạ). Mine/hell/desert/sky vẫn dùng bộ cũ (MapArtThemes).
## - Nền: ô cỏ 32px + lớp đất / đá / nước hòa trộn trên LƯỚI CON 16px (atlas 512 mẫu theo 9 ô lân cận, nướng sẵn bằng tools/build_pc_map.py).
## - Ngoài map = nước có bờ; đường đất nối cổng <-> đền, bãi đất trống, sân đá quanh đền/cổng.
## - Ô tường (WALLS của server) = rừng (cây) hoặc tảng đá lẻ. Mọi thứ chỉ là hình, va chạm do server quyết.
## - Sprite vẽ scale 1.0 (meta gấp đôi để khớp MapArt.SCALE=0.5). Xem MapArt.gd để biết các điểm nối.

const SUB := 16
const CH := 8                                  # chunk: 8x8 ô
const OLD_THEMES := ["mine", "hell", "desert", "sky", "seabed", "dead", "cursed"]
const FAR := 2                                 # quá ngoài map FAR ô = nước thuần

## Map hiền hòa có VƯỜN CÓ RÀO (hàng rào Craftpix + luống đất + cây trồng + bù nhìn) dựng trên các khối đá tường ĐẶC (không đi được => đúng nghĩa).
## Thêm/bớt map_id ở đây; bỏ trống = không có vườn. Các map khác vẫn là khối rừng.
const GARDEN_MAPS := ["meadow", "mix_e", "mix_w", "pond"]
const SHOW_STREETS := false   # false = không vẽ đường cuội trắng trước thềm nhà / đại lộ giữa 2 dãy nhà
const GARDEN_PCT := 55
## Mái nhà: BẬT. Mái đóng; chỉ mở (mờ dần) khi hero ĐỨNG SÁT một ô cửa sổ của nhà đó (trong WINDOW_RANGE ô) hoặc đang ở trong nhà — kiểu Tibia cũ. Đặt false để bỏ hẳn mái.
const ROOFS := true
const WINDOW_RANGE := 1                        # khoảng cách (Chebyshev, tính theo ô) từ ô cửa sổ để mái mở
static var _states := {}                       # map_id -> trạng thái nền
static var dirt_zone := Rect2i()                # ô (đơn vị ô map) phủ nền đất nâu như đường đi: khu tập bù nhìn (WorldView.set_training đặt, rỗng = không có)
static var _active := ""                       # map đang hiển thị (gen_decor thật, temple hợp lệ)
static var _def := {}
static var house_theme := "grass"              # "grass" | "mine" | "hell" | "desert" | "sky": kiểu nhà - gen_decor của map thật đặt

static func handles(theme: String) -> bool:
	return not OLD_THEMES.has(theme)

static func theme_def() -> Dictionary:
	if _def.is_empty():
		_def = {"pc": true, "floor": ["pc/g_grass"], "wall": ["pc/g_grass"], "out": ["pc/g_water"],
			"floor_tint": Color.WHITE, "wall_tint": Color.WHITE, "out_tint": Color.WHITE, "out_pulse": true,
			"floor_wash": Color(0, 0, 0, 0), "prop_tint": Color.WHITE,
			"tree_density": 0.0, "prop_density": 0.0, "trees": [], "props": []}
	return _def

static func _hash(x: int, y: int, salt: int) -> int:
	return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0x7FFFFFFF

# ------------------------------------------------------------------ nền
static func draw_floor(ci, pos: Vector2, ts: Vector2, cell: Vector2i) -> void:
	var t: Texture2D = MapArt.tex("pc/g_grass")
	if t == null:
		return
	var v := _hash(cell.x, cell.y, 1) % 16
	ci.draw_texture_rect_region(t, Rect2(pos, ts + Vector2(1, 1)), Rect2(float(v % 4) * 32.0, float(v / 4) * 32.0, 32, 32), Color.WHITE)

static func draw_ground(ci, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int, wall_set: Dictionary, t: float) -> void:
	var grass: Texture2D = MapArt.tex("pc/g_grass")
	var water: Texture2D = MapArt.tex("pc/g_water")
	if grass == null or water == null:
		return
	var st: Dictionary = _states.get(_active, {})
	var pure: Dictionary = st.get("pure", {})
	var ts := Vector2(tile, tile)
	var pad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2.ONE
	var grass_tint := Color(0.86, 0.95, 0.9)   # hạ độ chói của cỏ gốc
	for ty in range(vr.position.y, vr.end.y):
		for tx in range(vr.position.x, vr.end.x):
			var pos := base + Vector2(tx, ty) * tile
			var cell := Vector2i(tx, ty)
			var outside := tx < 0 or ty < 0 or tx >= map_w or ty >= map_h
			var far := tx < -FAR or ty < -FAR or tx >= map_w + FAR or ty >= map_h + FAR
			if far or pure.has(cell) or (st.is_empty() and outside):
				var f := 0.99 + 0.01 * float(_hash(tx, ty, 3) % 100) / 100.0
				f *= 0.96 + 0.04 * sin(t * 1.6 + float(tx + ty) * 0.35)
				var v := _hash(tx, ty, 2) % 4
				ci.draw_texture_rect_region(water, Rect2(pos, ts + pad), Rect2(float(v) * 32.0, 0, 32, 32), Color(f, f, f, 1.0))
			else:
				var gv := _hash(tx, ty, 1) % 16
				ci.draw_texture_rect_region(grass, Rect2(pos, ts + pad), Rect2(float(gv % 4) * 32.0, float(gv / 4) * 32.0, 32, 32),
					grass_tint)
	if st.is_empty():
		return
	var chunks: Dictionary = st["chunks"]
	var half := Vector2(tile / 2.0, tile / 2.0)
	var spad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2(0.5, 0.5)
	var texs: Array = [MapArt.tex("pc/bl_dirt"), MapArt.tex("pc/bl_stone"), MapArt.tex("pc/bl_water"), MapArt.tex("pc/bl_soil"), MapArt.tex("pc/cp_garden")]
	var wf := 0.97 + 0.03 * sin(t * 1.6)
	var wcol := Color(wf, wf, wf, 1.0)
	for cy in range(floori(float(vr.position.y) / CH), floori(float(vr.end.y - 1) / CH) + 1):
		for cx in range(floori(float(vr.position.x) / CH), floori(float(vr.end.x - 1) / CH) + 1):
			var arr = chunks.get(Vector2i(cx, cy))
			if arr == null:
				continue
			var n: int = arr.size() / 4
			for i in n:
				var sx: int = arr[i * 4]
				var sy: int = arr[i * 4 + 1]
				var kind: int = arr[i * 4 + 2]
				var idx: int = arr[i * 4 + 3]
				var tex: Texture2D = texs[kind]
				if tex == null:
					continue
				var v := (sx & 1) + 2 * (sy & 1)
				var src := Rect2(float((idx % 32) * SUB), float(v * 256 + (idx / 32) * SUB), SUB, SUB)
				if kind == 4:      # sprite vườn: mảnh rào / cây trồng, atlas ngang 16px
					src = Rect2(float(idx * SUB), 0, SUB, SUB)
				ci.draw_texture_rect_region(tex, Rect2(base + Vector2(sx, sy) * half, half + spad), src, wcol if kind == 2 else Color.WHITE)

# ------------------------------------------------------------------ dựng nền theo map
static func _idx(set: Dictionary, sx: int, sy: int) -> int:
	var v := 0
	var b := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if set.has(Vector2i(sx + dx, sy + dy)):
				v |= 1 << b
			b += 1
	return v

static func _add(chunks: Dictionary, sx: int, sy: int, kind: int, idx: int) -> void:
	var key := Vector2i(floori(float(sx >> 1) / CH), floori(float(sy >> 1) / CH))
	if not chunks.has(key):
		chunks[key] = PackedInt32Array()
	var a: PackedInt32Array = chunks[key]
	a.append(sx); a.append(sy); a.append(kind); a.append(idx)
	chunks[key] = a

static func _stamp(set: Dictionary, walls: Dictionary, cx: int, cy: int, r: float, rng: RandomNumberGenerator, noise: float, sw: int, sh: int) -> void:
	var ri := int(ceil(r + 1.0))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var d := float(dx * dx) + float(dy * dy) * 1.3 + rng.randf() * noise
			var sx := cx + dx
			var sy := cy + dy
			if d < r * r and sx >= 2 and sy >= 2 and sx < sw - 2 and sy < sh - 2 and not walls.has(Vector2i(sx >> 1, sy >> 1)):
				set[Vector2i(sx, sy)] = true

static func build_ground(map_id: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(map_id) ^ 0x51ED) & 0x7FFFFFFF
	var sw := w * 2
	var sh := h * 2
	var dirt := {}
	var stone := {}
	var tc := temple * 2 + Vector2i(1, 1)
	# đường đất cổng -> đền (đi lượn, rộng ~3 ô con)
	for g in gates:
		var p: Vector2i = Vector2i(g.x, g.y) * 2 + Vector2i(1, 1)
		var guard := (w + h) * 6
		while p != tc and guard > 0:
			guard -= 1
			var dx := tc.x - p.x
			var dy := tc.y - p.y
			var mx := absi(dx) > absi(dy)
			if rng.randf() < 0.22:
				mx = not mx
			if mx and dx != 0:
				p.x += signi(dx)
			elif dy != 0:
				p.y += signi(dy)
			elif dx != 0:
				p.x += signi(dx)
			_stamp(dirt, walls, p.x, p.y, 1.9, rng, 0.9, sw, sh)
	# bãi đất trống
	for i in maxi(2, int(float(w * h) / 700.0)):
		for _try in 12:
			var c := Vector2i(rng.randi_range(6, maxi(7, sw - 7)), rng.randi_range(6, maxi(7, sh - 7)))
			if not walls.has(Vector2i(c.x >> 1, c.y >> 1)):
				_stamp(dirt, walls, c.x, c.y, rng.randf_range(3.0, 6.0), rng, 5.0, sw, sh)
				break
	if dirt_zone.size.x > 0:   # khu tập bù nhìn: nền đất nâu phủ kín vùng (autotile tự viền mép)
		for zy in range(dirt_zone.position.y * 2, dirt_zone.end.y * 2):
			for zx in range(dirt_zone.position.x * 2, dirt_zone.end.x * 2):
				if zx >= 2 and zy >= 2 and zx < sw - 2 and zy < sh - 2 and not walls.has(Vector2i(zx >> 1, zy >> 1)):
					dirt[Vector2i(zx, zy)] = true
	# sân đá quanh đền và cổng
	_stamp(stone, walls, tc.x, tc.y, 5.0, rng, 5.0, sw, sh)
	for g in gates:
		_stamp(stone, walls, g.x * 2 + 1, g.y * 2 + 1, 3.0, rng, 3.0, sw, sh)
	# bờ biển: vài ô con ngoài map là đất liền cho viền tự nhiên (ngoài map không đi được)
	var coast := {}
	for sy in range(-3, sh + 3):
		for sx in range(-3, sw + 3):
			if sx >= 0 and sy >= 0 and sx < sw and sy < sh:
				continue
			var d := maxi(maxi(-sx, sx - sw + 1), maxi(-sy, sy - sh + 1))
			var pr := 0.4 if d == 1 else (0.14 if d == 2 else 0.0)
			if rng.randf() < pr:
				coast[Vector2i(sx, sy)] = true
	var wset := {}
	for sy in range(-8, sh + 8):
		for sx in range(-8, sw + 8):
			if (sx < 0 or sy < 0 or sx >= sw or sy >= sh) and not coast.has(Vector2i(sx, sy)):
				wset[Vector2i(sx, sy)] = true
	var chunks := {}
	for kind in 2:
		var s: Dictionary = dirt if kind == 0 else stone
		var seen := {}
		for k in s.keys():
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := Vector2i(k.x + dx, k.y + dy)
					if seen.has(q):
						continue
					seen[q] = true
					var idx := _idx(s, q.x, q.y)
					if idx != 0:
						_add(chunks, q.x, q.y, kind, idx)
	var pure := {}
	for cy in range(-3, h + 3):
		for cx in range(-3, w + 3):
			var idxs := []
			var allfull := true
			var any := false
			for j in 2:
				for i in 2:
					var id := _idx(wset, cx * 2 + i, cy * 2 + j)
					idxs.append(id)
					if id != 511:
						allfull = false
					if id != 0:
						any = true
			if allfull:
				pure[Vector2i(cx, cy)] = true
			elif any:
				var n := 0
				for j in 2:
					for i in 2:
						if idxs[n] != 0:
							_add(chunks, cx * 2 + i, cy * 2 + j, 2, idxs[n])
						n += 1
	# vườn có rào trên khối đá đặc tách rời (hình chữ nhật đầy 3..8 ô, không chạm viền)
	var garden := {}
	var centers: Array = []
	if GARDEN_MAPS.has(map_id):
		for comp in MapArtCave._components(walls):
			if not MapArtCave._solid(comp, walls):
				continue
			var gx0 := 9999; var gy0 := 9999; var gx1 := -1; var gy1 := -1
			for p in comp:
				gx0 = mini(gx0, p.x); gy0 = mini(gy0, p.y); gx1 = maxi(gx1, p.x); gy1 = maxi(gy1, p.y)
			var bw := gx1 - gx0 + 1
			var bh := gy1 - gy0 + 1
			if gx0 <= 0 or gy0 <= 0 or gx1 >= w - 1 or gy1 >= h - 1 or comp.size() != bw * bh or bw < 3 or bh < 3 or bw > 8 or bh > 8:
				continue
			if _hash(gx0, gy0, hash(map_id) & 0xFFFF) % 100 >= GARDEN_PCT:
				continue
			for p in comp:
				garden[p] = true
			centers.append(Vector2i(gx0 + bw / 2, gy0 + bh / 2))
			_make_garden(chunks, map_id, gx0 * 2, gy0 * 2, gx1 * 2 + 1, gy1 * 2 + 1)
	_states[map_id] = {"chunks": chunks, "pure": pure, "dirt": dirt, "stone": stone, "garden": garden, "centers": centers}

## Vườn trong ô con [sx0..sx1]x[sy0..sy1]: luống đất ở trong, viền hàng rào (autotile 8 mảnh), cây trồng xếp hàng. Vẽ ở tầng nền (dưới nhân vật).
static func _make_garden(chunks: Dictionary, map_id: String, sx0: int, sy0: int, sx1: int, sy1: int) -> void:
	var soil := {}
	for sy in range(sy0 + 1, sy1):
		for sx in range(sx0 + 1, sx1):
			soil[Vector2i(sx, sy)] = true
	var seen := {}
	for k in soil.keys():
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var q := Vector2i(k.x + dx, k.y + dy)
				if seen.has(q):
					continue
				seen[q] = true
				var idx := _idx(soil, q.x, q.y)
				if idx != 0:
					_add(chunks, q.x, q.y, 3, idx)
	for sx in range(sx0, sx1 + 1):                         # rào trên / dưới
		_add(chunks, sx, sy0, 4, 0 if sx == sx0 else (2 if sx == sx1 else 1))
		_add(chunks, sx, sy1, 4, 5 if sx == sx0 else (7 if sx == sx1 else 6))
	for sy in range(sy0 + 1, sy1):                         # rào trái / phải
		_add(chunks, sx0, sy, 4, 3)
		_add(chunks, sx1, sy, 4, 4)
	var hs := hash(map_id) & 0xFFFF
	for sy in range(sy0 + 2, sy1, 2):                      # cây trồng: hàng cách hàng, loại theo cột
		for sx in range(sx0 + 1, sx1):
			var kind := _hash((sx - sx0 - 1) / 2, sx0, hs) % 6
			var young := _hash(sx, sy, hs) % 100 < 28
			_add(chunks, sx, sy, 4, (16 if young else 10) + kind)

static func _on_path(st: Dictionary, x: int, y: int) -> bool:
	if st.is_empty():
		return false
	var d: Dictionary = st["dirt"]
	var s: Dictionary = st["stone"]
	for j in 2:
		for i in 2:
			var q := Vector2i(x * 2 + i, y * 2 + j)
			if d.has(q) or s.has(q):
				return true
	return false

# ------------------------------------------------------------------ decor
const TREES_OAK := ["oak_g4", "oak_g4", "oak_g4", "oak_g5", "oak_g5", "oak_g5", "oak_y4", "oak_y5"]
const TREES_OAK_FALL := ["oak_y4", "oak_y5", "oak_o4", "oak_o5", "oak_a4", "oak_a5", "oak_g4", "oak_g5"]
const TREES_CON := ["con_g3", "con_g3b", "con_g4", "con_g4b", "con_g5", "con_g5b", "con_g4", "con_g5", "con_t4", "con_t5"]
const TREES_PINE := ["pine_g3", "pine_g4", "pine_g3", "pine_g4", "pine_g4", "pine_y3", "pine_y4"]
const TREES_PINE_FALL := ["pine_y3", "pine_y4", "pine_b3", "pine_b4", "pine_r3", "pine_g4"]
const TREES_DEAD := ["oakdead4", "oakdead5", "pinedead"]
const BUSHES := ["bush0g", "bush1g", "bush2g", "bush3g", "bush0g", "bush1g", "bush2g", "bush0y", "bush1y", "bush2y", "bush1a", "bush2a", "bush1r", "bush3y"]
const FLOWERS := ["fl_w1", "fl_w2", "fl_b1", "fl_b2", "fl_y1", "fl_y2", "fl_o1", "fl_o2"]
const TUFTS := ["tuft1", "tuft2", "tuft3", "tuft4", "tuft5", "sprout1", "sprout2", "sprout3"]
const FERNS := ["reed1", "reed2", "leaf2", "fox1", "fox2", "fox3"]
const ROCKS := ["rock_g_tall", "rock_g_round", "rock_g_flat", "rock_b_round", "rock_b_flat", "pebble1", "pebble2", "pebble3"]
const MUSH := ["mush1", "mush2", "mush3", "mush_red", "mush_blue"]
const MISC := ["stump1", "stump2", "stump3", "logs", "deadbush1", "deadbush2"]
const CP_PROPS := ["cp_stump_s", "cp_stump_t", "cp_log", "cp_mush_c", "cp_flower_pink", "cp_flower_y1", "cp_flower_o", "cp_grass_tall", "cp_beige_b", "cp_blue_b", "cp_tuft_a"]   # Craftpix

static func _pick_tree(rng: RandomNumberGenerator, style: int) -> String:
	var r := rng.randf()
	var pool: Array
	match style:
		0:   # rừng sồi
			pool = TREES_OAK if r < 0.78 else (TREES_CON if r < 0.93 else TREES_PINE)
		1:   # rừng lá kim
			pool = TREES_CON if r < 0.74 else (TREES_OAK if r < 0.9 else TREES_PINE)
		_:   # rừng mùa thu (sồi vàng/cam + thông)
			pool = TREES_OAK_FALL if r < 0.55 else (TREES_PINE_FALL if r < 0.85 else TREES_CON)
	if rng.randf() < 0.025:
		pool = TREES_DEAD
	return "pc/" + String(pool[rng.randi() % pool.size()])

static func _pick(rng: RandomNumberGenerator, a: Array) -> String:
	return "pc/" + String(a[rng.randi() % a.size()])

static func gen_decor(map_id: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i) -> Array:
	var out: Array = []
	if w <= 4 or h <= 4:
		return out
	var real := temple.x > -50                   # ảnh thu nhỏ của WorldMapPanel gọi với temple (-99,-99)
	if real:
		build_ground(map_id, w, h, walls, gates, temple)
		_active = map_id
		house_theme = "grass"
	var st: Dictionary = _states.get(map_id, {}) if real else {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) & 0x7FFFFFFF
	var style := int(rng.randi() % 3)
	var taken := {}
	# 1) tường = rừng / tảng đá lẻ
	var garden: Dictionary = st.get("garden", {})
	for c in walls.keys():
		if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h or garden.has(c):
			continue
		var nb := 0
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if (dx != 0 or dy != 0) and walls.has(Vector2i(c.x + dx, c.y + dy)):
					nb += 1
		if nb == 0:
			out.append({"k": "prop", "x": c.x, "y": c.y, "f": _pick(rng, ["rock_g_tall", "rock_g_round", "rock_b_round"]), "ph": 0})
			continue
		if not taken.has(c) and rng.randf() < 0.55:
			var key := _pick_tree(rng, style)
			out.append({"k": "tree", "x": c.x, "y": c.y, "f": key, "ph": rng.randi() % 8})
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					taken[Vector2i(c.x + dx, c.y + dy)] = true
		elif rng.randf() < 0.5:
			out.append({"k": "prop", "x": c.x, "y": c.y, "f": _pick(rng, BUSHES), "ph": 0})
	for gc in st.get("centers", []):
		out.append({"k": "prop", "x": gc.x, "y": gc.y, "f": "pc/cp_scarecrow", "ph": 0})
	# 2) khung rừng quanh viền + 3) khu trống rải cây/bụi/hoa
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if walls.has(c):
				continue
			var near_key := _dist_to_keys(c, gates, temple)
			var edge := x < 3 or y < 3 or x >= w - 3 or y >= h - 3
			var r := rng.randf()
			if _on_path(st, x, y) or taken.has(c):
				continue
			if near_key >= 4 and r < (0.30 if edge else 0.032):
				var key := _pick_tree(rng, style)
				var rad := int(float(MapMeta.M.get(MapKeys.canon(key), [64, 64])[0]) * 0.5 / 32.0 * 0.5)
				for dy in range(-rad, rad + 1):
					for dx in range(-rad, rad + 1):
						taken[Vector2i(x + dx, y + dy)] = true
				out.append({"k": "tree", "x": x, "y": y, "f": key, "ph": rng.randi() % 8})
				continue
			if near_key < 2:
				continue
			var p := rng.randf()
			var f := ""
			if p < 0.07:
				f = _pick(rng, BUSHES)
			elif p < 0.16:
				f = _pick(rng, FLOWERS)
			elif p < 0.38:
				f = _pick(rng, TUFTS)
			elif p < 0.43:
				f = _pick(rng, FERNS)
			elif p < 0.455:
				f = _pick(rng, ROCKS)
			elif p < 0.475:
				f = _pick(rng, MUSH)
			elif p < 0.485:
				f = _pick(rng, MISC)
			elif p < 0.50:
				f = _pick(rng, CP_PROPS)
			if f != "":
				out.append({"k": "prop", "x": x, "y": y, "f": f, "ph": 0})
	out.sort_custom(func(a, b): return int(a["y"]) < int(b["y"]) or (int(a["y"]) == int(b["y"]) and int(a["x"]) < int(b["x"])))
	return out

static func _dist_to_keys(c: Vector2i, gates: Array, temple: Vector2i) -> int:
	var d := maxi(absi(c.x - temple.x), absi(c.y - temple.y))
	for g in gates:
		d = mini(d, maxi(absi(c.x - g.x), absi(c.y - g.y)))
	return d

# ------------------------------------------------------------------ NHÀ (bố cục server: rect gồm tường, door trên viền, beds head/foot)
## Vẽ SÀN + tường + cửa + cửa sổ + giường của 1 nhà (dưới props/nhân vật). Mái vẽ riêng ở draw_roof (trên nhân vật, mờ khi hero ở trong).
## org = toạ độ màn hình của góc trái-trên ô (rect.x0, rect.y0). Sprite native 16px-tile: ô 32px = 2 tile.
## Kiểu nhà theo theme: hậu tố ảnh tường, hàng sàn trong g_floor, cặp mái (hàng set*2 trong g_roof: 0 gỗ,1 xanh,2 đá phiến,3 đỏ thẫm,4 ngói đỏ,5 đất nung,6 cát vàng,7 trắng xanh).
static func _wall_sfx() -> String:
	match house_theme:
		"mine", "hell":
			return "_stone"
		"desert":
			return "_sand"
		"sky":
			return "_sky"
		"dead":
			return "_dead"
		"cursed":
			return "_cursed"
	return ""

static func _floor_row(hs: int) -> int:
	match house_theme:
		"mine", "hell":
			return 3
		"desert":
			return 4
		"sky":
			return 5
		"dead":
			return 6
		"cursed":
			return 7
	return [0, 1, 2][hs % 3]

static func _roof_set(par: int) -> int:
	match house_theme:
		"mine":
			return [2, 0][par]
		"hell":
			return [3, 2][par]
		"desert":
			return [5, 6][par]
		"sky":
			return [1, 7][par]
		"dead":
			return [8, 2][par]
		"cursed":
			return [9, 3][par]
	return [4, 0][par]

## ĐƯỜNG CUỘI trước cửa: sân rộng 4 ô x 1 ô sát nhà rồi lối hẹp 2 ô x 2 ô, dựng trên lưới con 16px (blend atlas bl_cobble). Cache theo nhà.
static var _apron := {}

static func _apron_data(h: Dictionary) -> Dictionary:
	var key := "%s|%s" % [str(h.get("id", "")), str(h.get("rect", []))]
	if _apron.has(key):
		return _apron[key]
	var res := {"subs": {}, "cells": {}, "entries": []}
	var rc: Array = h.get("rect", [])
	var dr: Array = h.get("door", [])
	if rc.size() >= 4 and dr.size() >= 2:
		var dx := int(dr[0]); var dy := int(dr[1])
		var fy := dy + (1 if dy >= int(rc[3]) else -1)
		if h.has("front") and (h["front"] as Array).size() >= 2:
			fy = int((h["front"] as Array)[1])
		var dir := 1 if fy > dy else -1
		var subs: Dictionary = res["subs"]
		for k in 6:
			var half_w := 4 if k < 2 else 2
			for i in range(-half_w + 1, half_w + 1):
				var sy := fy * 2 + (k if dir > 0 else 1 - k)
				subs[Vector2i(dx * 2 + i, sy)] = true
		var cells: Dictionary = res["cells"]
		for q in subs.keys():
			cells[Vector2i(q.x >> 1, q.y >> 1)] = true
		var seen := {}
		var ents: Array = res["entries"]
		for q in subs.keys():
			for ddy in [-1, 0, 1]:
				for ddx in [-1, 0, 1]:
					var p := Vector2i(q.x + ddx, q.y + ddy)
					if seen.has(p):
						continue
					seen[p] = true
					var idx := _idx(subs, p.x, p.y)
					if idx != 0:
						ents.append([p.x, p.y, idx])
	_apron[key] = res
	return res

## ĐƯỜNG PHỐ: hợp của mọi sân cuội trước cửa + đại lộ nằm giữa 2 dãy nhà (rộng 3 ô, chạy hết chiều ngang dãy nhà). Gộp chung một tập ô con để viền blend liền mạch.
static var _street := {}

static func _street_data(houses: Array) -> Dictionary:
	var key := ""
	for h in houses:
		key += "%s%s;" % [str(h.get("id", "")), str(h.get("rect", []))]
	if _street.has(key):
		return _street[key]
	var subs := {}
	var cells := {}
	var north_f := -1
	var south_f := -1
	var xa := 1 << 30
	var xb := -1
	for h in houses:
		var ap := _apron_data(h)
		for q in (ap["subs"] as Dictionary).keys():
			subs[q] = true
		var rc: Array = h.get("rect", [])
		var fr: Array = h.get("front", [])
		if rc.size() >= 4 and fr.size() >= 2:
			xa = mini(xa, int(rc[0]))
			xb = maxi(xb, int(rc[2]))
			if int(fr[1]) > int(rc[3]):
				north_f = int(fr[1])
			else:
				south_f = int(fr[1])
	if north_f >= 0 and south_f > north_f:
		var mid := (north_f + south_f) / 2
		for ty in range(mid - 1, mid + 2):
			for sy in [ty * 2, ty * 2 + 1]:
				for sx in range(xa * 2, (xb + 1) * 2):
					subs[Vector2i(sx, sy)] = true
	for q in subs.keys():
		cells[Vector2i(q.x >> 1, q.y >> 1)] = true
	var ents := []
	var seen := {}
	for q in subs.keys():
		for ddy in [-1, 0, 1]:
			for ddx in [-1, 0, 1]:
				var p := Vector2i(q.x + ddx, q.y + ddy)
				if seen.has(p):
					continue
				seen[p] = true
				var idx := _idx(subs, p.x, p.y)
				if idx != 0:
					ents.append([p.x, p.y, idx])
	var res := {"cells": cells, "entries": ents}
	_street[key] = res
	return res

## ô thế giới c nằm trên đường phố/sân cuội -> WorldView lọc props (cây/bụi...) khỏi đường.
static func in_apron(houses: Array, c: Vector2i) -> bool:
	if houses.is_empty():
		return false
	return (_street_data(houses)["cells"] as Dictionary).has(c)

## Vẽ cả đường phố một lần (gọi trước khi vẽ các nhà). org = vị trí màn hình của ô (0,0).
static func draw_streets(ci, houses: Array, org: Vector2, tile: float, vis: Rect2i) -> void:
	if not SHOW_STREETS:
		return
	var tex: Texture2D = MapArt.tex(_cobble_atlas())
	if tex == null or houses.is_empty():
		return
	var half := Vector2(tile / 2.0, tile / 2.0)
	var spad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2(0.5, 0.5)
	for e in _street_data(houses)["entries"]:
		var sx: int = e[0]; var sy: int = e[1]; var idx: int = e[2]
		var tx := sx >> 1
		var ty := sy >> 1
		if tx < vis.position.x - 1 or tx > vis.end.x or ty < vis.position.y - 1 or ty > vis.end.y:
			continue
		var v := (sx & 1) + 2 * (sy & 1)
		var src := Rect2(float((idx % 32) * SUB), float(v * 256 + (idx / 32) * SUB), SUB, SUB)
		ci.draw_texture_rect_region(tex, Rect2(org + Vector2(float(sx), float(sy)) * half, half + spad), src, Color.WHITE)

## (cũ) Đường lát / ô nền giờ do MapFloor.draw vẽ (MapArt.draw_ground tự gọi). Giữ 2 hàm rỗng để WorldView cũ vẫn gọi được; xoá cùng 2 dòng gọi trong WorldView khi tiện.
static func draw_paths(_ci, _decor: Array, _org: Vector2, _tile: float, _vis: Rect2i) -> void:
	pass


static func draw_grounds(_ci, _decor: Array, _org: Vector2, _tile: float, _vis: Rect2i) -> void:
	pass


## Atlas cuội theo kiểu nhà: hai thành phố tối dùng cuội cùng tông với nền.
static func _cobble_atlas() -> String:
	match house_theme:
		"dead":
			return "pc/bl_cbonecobble"
		"cursed":
			return "pc/bl_cfleshpath"
	return "pc/bl_cobble"

static func _draw_apron(ci, h: Dictionary, org: Vector2, tile: float, x0: int, y0: int) -> void:
	var tex: Texture2D = MapArt.tex(_cobble_atlas())
	if tex == null:
		return
	var half := Vector2(tile / 2.0, tile / 2.0)
	var spad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2(0.5, 0.5)
	for e in _apron_data(h)["entries"]:
		var sx: int = e[0]; var sy: int = e[1]; var idx: int = e[2]
		var v := (sx & 1) + 2 * (sy & 1)
		var src := Rect2(float((idx % 32) * SUB), float(v * 256 + (idx / 32) * SUB), SUB, SUB)
		ci.draw_texture_rect_region(tex, Rect2(org + Vector2(float(sx - x0 * 2), float(sy - y0 * 2)) * half, half + spad), src, Color.WHITE)

static func _house_style(h: Dictionary) -> int:
	return hash(str(h.get("id", ""))) & 0x7FFFFFFF

static func draw_house(ci, h: Dictionary, org: Vector2, tile: float, mine: bool, taken: bool) -> void:
	var rc: Array = h.get("rect", [])
	var dr: Array = h.get("door", [])
	if rc.size() < 4 or dr.size() < 2:
		return
	var x0 := int(rc[0]); var y0 := int(rc[1]); var x1 := int(rc[2]); var y1 := int(rc[3])
	var w := x1 - x0 + 1
	var hh := y1 - y0 + 1
	var dx := int(dr[0]) - x0
	var dy := int(dr[1]) - y0
	var k := tile / 32.0
	var hs := _house_style(h)
	var ts := Vector2(tile, tile)
	var pad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2.ONE
	var fl: Texture2D = MapArt.tex("pc/g_floor")
	if fl != null:
		var ftype: int = _floor_row(hs)
		for r in hh:
			for c in w:
				var v := _hash(c, r, hs) % 4
				ci.draw_texture_rect_region(fl, Rect2(org + Vector2(c, r) * tile, ts + pad), Rect2(float(v) * 32.0, float(ftype) * 32.0, 32, 32), Color.WHITE)
	# cột gỗ hai bên
	var sfx := _wall_sfx()
	var bl: Texture2D = MapArt.tex("pc/h_beam_l" + sfx)
	var br: Texture2D = MapArt.tex("pc/h_beam_r" + sfx)
	if bl != null and br != null:
		var bwl := float(bl.get_width()) * k
		var bwr := float(br.get_width()) * k
		for r in range(1, hh - 1):
			ci.draw_texture_rect(bl, Rect2(org + Vector2(0, float(r) * tile), Vector2(bwl, tile + pad.y)), false, Color.WHITE)
			ci.draw_texture_rect(br, Rect2(org + Vector2(float(w) * tile - bwr, float(r) * tile), Vector2(bwr, tile + pad.y)), false, Color.WHITE)
	# giường (server: head/foot; sprite mặc định đầu ở trên, xoay sẵn 4 hướng)
	var bi := 0
	for b in h.get("beds", []):
		var hd: Array = b.get("head", [])
		var ft: Array = b.get("foot", [])
		if hd.size() < 2 or ft.size() < 2:
			continue
		var hx := int(hd[0]); var hy := int(hd[1]); var fx := int(ft[0]); var fy := int(ft[1])
		var dirn := "u"
		if hx == fx:
			dirn = "u" if hy < fy else "d"
		else:
			dirn = "l" if hx < fx else "r"
		var cols := ["cream", "blue", "red", "green"]
		var bt: Texture2D = MapArt.tex("pc/h_bed_%s_%s" % [cols[(hs / 7 + bi) % 4], dirn])
		bi += 1
		if bt == null:
			continue
		var uo := org + Vector2(float(mini(hx, fx) - x0), float(mini(hy, fy) - y0)) * tile
		var us := Vector2(float(absi(hx - fx) + 1), float(absi(hy - fy) + 1)) * tile
		var bs := bt.get_size() * k
		ci.draw_texture_rect(bt, Rect2((uo + (us - bs) / 2.0).round(), bs), false, Color.WHITE)
	# tường sau (hàng trên, mặt tường cao 49px nhô lên 17px) và tường trước (hàng dưới)
	var back: Texture2D = MapArt.tex("pc/h_back" + sfx)
	var front: Texture2D = MapArt.tex("pc/h_front" + sfx)
	var cottage := house_theme == "grass" and MapArt.tex("pc/cp_stone_tile") != null   # Craftpix: mặt tiền đá + cửa vòm ở hàng có cửa
	var stone: Texture2D = MapArt.tex("pc/cp_stone_tile")
	var cwin: Texture2D = MapArt.tex("pc/cp_window_0")
	var door_row := dy
	for c in w:
		var cottage_back := cottage and door_row == 0
		var cottage_front := cottage and door_row == hh - 1
		if back != null and not cottage_back:
			ci.draw_texture_rect(back, Rect2(org + Vector2(float(c) * tile, tile - 49.0 * k), Vector2(tile + pad.x, 49.0 * k)), false, Color.WHITE)
		if front != null and not cottage_front:
			ci.draw_texture_rect(front, Rect2(org + Vector2(float(c) * tile, float(hh - 1) * tile), Vector2(tile + pad.x, tile)), false, Color.WHITE)
		if cottage and (cottage_back or cottage_front):
			var fy := org.y + float(door_row) * tile
			for i in 2:
				ci.draw_texture_rect(stone, Rect2(Vector2(org.x + float(c) * tile + float(i) * tile / 2.0, fy), Vector2(tile / 2.0 + pad.x, tile)), false, Color.WHITE)
			if cwin != null and c >= 1 and c < w - 1 and c % 3 == 1 and absi(c - dx) >= 2:
				ci.draw_texture_rect(cwin, Rect2(Vector2(org.x + float(c) * tile + 4.0 * k, fy), cwin.get_size() * k), false, Color.WHITE)
	var win: Texture2D = MapArt.tex("pc/h_window")
	if win != null:
		var wx := (tile - float(win.get_width()) * k) / 2.0
		for c in range(1, w - 1):
			if c % 3 != 1:
				continue
			var near_door := absi(c - dx) < 2
			if not (cottage and door_row == 0) and not (door_row == 0 and near_door):                  # tường sau / hàng trên (mặt tường cao 49px)
				ci.draw_texture_rect(win, Rect2(org + Vector2(float(c) * tile + wx, tile - 44.0 * k), win.get_size() * k), false, Color.WHITE)
			if not (cottage and door_row == hh - 1) and not (door_row == hh - 1 and near_door):        # tường trước / hàng dưới (cao 32px)
				ci.draw_texture_rect(win, Rect2(org + Vector2(float(c) * tile + wx, float(hh - 1) * tile + 3.0 * k), win.get_size() * k), false, Color.WHITE)
	# cửa: chưa có chủ = ván gỗ, có chủ khác = đóng đinh, nhà của mình = cổng vòm mở
	var dn := "pc/h_door_plank"
	if mine:
		dn = "pc/h_arch_open"
	elif taken:
		dn = "pc/h_door_stud"
	if cottage:
		dn = "pc/cp_doorway_open" if mine else "pc/cp_door_arch"
	var dt: Texture2D = MapArt.tex(dn)
	if dt != null:
		var dsz := dt.get_size() * k
		var cell := org + Vector2(float(dx), float(dy)) * tile
		ci.draw_texture_rect(dt, Rect2((cell + Vector2((tile - dsz.x) / 2.0, tile - dsz.y)).round(), dsz), false, Color.WHITE)

## Ô cửa sổ của nhà (tọa độ ô thế giới) — KHỚP chính xác chỗ draw_house vẽ cửa sổ. Server không có dữ liệu cửa sổ nên quy ước này nằm ở client.
static func window_cells(h: Dictionary) -> Array:
	var out: Array = []
	var rc: Array = h.get("rect", [])
	var dr: Array = h.get("door", [])
	if rc.size() < 4 or dr.size() < 2:
		return out
	var x0 := int(rc[0]); var y0 := int(rc[1]); var x1 := int(rc[2]); var y1 := int(rc[3])
	var w := x1 - x0 + 1
	var dx := int(dr[0]) - x0
	var dy := int(dr[1]) - y0
	var y_door := y0 + dy
	var y_other := y1 if dy == 0 else y0
	for c in range(1, w - 1):
		if c % 3 != 1:
			continue
		if absi(c - dx) >= 2:
			out.append(Vector2i(x0 + c, y_door))      # tường có cửa (mặt tiền): chừa chỗ quanh cửa
		out.append(Vector2i(x0 + c, y_other))         # tường đối diện (mặt sau)
	return out

## true nếu hero đứng sát một ô cửa sổ của nhà (<= WINDOW_RANGE ô, kể cả chéo).
static func near_window(h: Dictionary, hero: Vector2i) -> bool:
	for c in window_cells(h):
		if maxi(absi(c.x - hero.x), absi(c.y - hero.y)) <= WINDOW_RANGE:
			return true
	return false

## Mái nhà (vẽ SAU nhân vật). alpha 1 = đóng mái, ~0 = mở (hero trong nhà hoặc sát cửa sổ). Mái phủ mọi hàng TRỪ hai hàng tường trước/sau.
## ext_e = false khi cột tường phải là cột chung với nhà kề bên phải (nhà kề tự phủ cột đó) -> hai mái nối nhau, có đường phân chia.
static func draw_roof(ci, h: Dictionary, org: Vector2, tile: float, alpha: float, ext_e: bool = true) -> void:
	if not ROOFS or alpha < 0.02:
		return
	var rc: Array = h.get("rect", [])
	var dr: Array = h.get("door", [])
	if rc.size() < 4 or dr.size() < 2:
		return
	var x0 := int(rc[0]); var y0 := int(rc[1]); var x1 := int(rc[2]); var y1 := int(rc[3])
	var w := x1 - x0 + 1
	var hh := y1 - y0 + 1
	var r0 := 1                                    # mái phủ phần BÊN TRONG; hai hàng tường (trước/sau, có cửa sổ) luôn nhìn thấy
	var nrows := hh - 2
	if nrows < 1:
		return
	var k := tile / 32.0
	var hs := _house_style(h)
	var rt: Texture2D = MapArt.tex("pc/g_roof")
	if rt == null:
		return
	var par := (floori(float(x0) / 6.0) + floori(float(y0) / 5.0)) % 2   # nhà kề nhau đổi màu
	var set_i: int = _roof_set(par)
	var cols := w if ext_e else w - 1
	var pad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2.ONE
	var col := Color(1, 1, 1, alpha)
	for i in nrows:
		var light := float(i) < float(nrows) / 2.0
		var row := set_i * 2 + (0 if light else 1)
		for c in cols:
			var v := _hash(c, i + y0, hs) % 4
			ci.draw_texture_rect_region(rt, Rect2(org + Vector2(float(c), float(r0 + i)) * tile, Vector2(tile, tile) + pad), Rect2(float(v) * 32.0, float(row) * 32.0, 32, 32), col)
	var top := org.y + float(r0) * tile
	var wpx := float(cols) * tile
	if set_i == 4:                                 # ống khói + khói hoạt ảnh (6 khung)
		var chy: Texture2D = MapArt.tex("pc/cp_chimney")
		if chy != null:
			var cpos := Vector2(org.x + tile * 1.2, top + tile * 1.7 - float(chy.get_height()) * k)   # ống khói đứng trên mái
			ci.draw_texture_rect(chy, Rect2(cpos.round(), chy.get_size() * k), false, col)
			var sm: Texture2D = MapArt.tex("pc/cp_smoke_f%d" % (int(Time.get_ticks_msec() / 130) % 6))
			if sm != null:
				ci.draw_texture_rect(sm, Rect2((cpos + Vector2(-8.0 * k, -40.0 * k)).round(), sm.get_size() * k), false, Color(1, 1, 1, alpha * 0.9))
	var mid := top + float(nrows) * tile / 2.0
	ci.draw_rect(Rect2(org.x - 2.0 * k, mid - 3.0 * k, wpx + 4.0 * k, 6.0 * k), Color(0.27, 0.16, 0.08, alpha))
	ci.draw_rect(Rect2(org.x - 2.0 * k, mid - 3.0 * k, wpx + 4.0 * k, 1.5 * k), Color(0.78, 0.55, 0.32, alpha))
	ci.draw_rect(Rect2(org.x, top + float(nrows) * tile, wpx, 8.0 * k), Color(0, 0, 0, 0.28 * alpha))      # bóng mái đổ xuống
	ci.draw_rect(Rect2(org.x - 2.0 * k, top - 2.0 * k, wpx + 4.0 * k, float(nrows) * tile + 4.0 * k), Color(0.12, 0.07, 0.04, alpha), false, 2.0)
