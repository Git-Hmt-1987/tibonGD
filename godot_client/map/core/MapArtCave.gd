class_name MapArtCave
extends RefCounted
## Map hang động Pixel Crawler cho theme "mine" (hầm mỏ) và "hell" (địa ngục). Cùng khuôn với MapArtPC (lưới con 16px, atlas 512 mẫu).
## - Tường server (viền + khối đá) = KHỐI ĐÁ nổi: mặt trên + mặt vách + bóng đổ (atlas bl_rock_*). Ngoài map = đá đặc.
## - Khối đá tách rời, đặc (>=2 ô bề ngang), không dính viền, không phải tường nhà: có xác suất thành HỐ SÂU (mine) / HỒ LAVA (hell).
##   Vẫn là ô tường của server nên đúng nghĩa "không đi được".
## - Nền: đất/đá (mine) hoặc tro (hell); đường mòn nối cổng <-> đền, sân đá/phiến quanh đền & cổng, bãi đất trống.
## - Props: đá, tinh thể, than, gỗ chống lò, nấm (mine); đá obsidian, tàn lửa, vết nứt dung nham (hell). Không có cây.

const SUB := 16
const CH := 8
const FAR := 2
const THEMES := ["mine", "hell", "dead", "cursed"]
const DEFAULT_FLOOR := {"mine": "dirt", "hell": "ash", "dead": "bone", "cursed": "flesh"}

static var _states := {}
static var _active := ""
static var _defs := {}

static func handles(theme: String) -> bool:
	return THEMES.has(theme)

static func theme_def(theme: String) -> Dictionary:
	if not _defs.has(theme):
		_defs[theme] = {"pc": true, "cave": theme, "floor": ["pc/g_cave_dirt"], "wall": ["pc/g_cave_dirt"], "out": ["pc/g_cave_dirt"],
			"floor_tint": Color.WHITE, "wall_tint": Color.WHITE, "out_tint": Color.WHITE, "out_pulse": false,
			"floor_wash": Color(0, 0, 0, 0),
			"prop_tint": {"mine": Color(0.92, 0.93, 1.0), "hell": Color(1.0, 0.88, 0.82), "dead": Color(0.93, 1.0, 0.95), "cursed": Color(1.0, 0.9, 0.9)}.get(theme, Color.WHITE),
			"tree_density": 0.0, "prop_density": 0.0, "trees": [], "props": []}
	return _defs[theme]

static func profile(map_id: String, theme: String) -> Dictionary:
	var h := hash(map_id) & 0x7FFFFFFF
	if theme == "hell":
		return {"rock": "obsidian", "floor": "ash", "path": "cinder", "plaza": "slab", "pool": "lava"}
	if theme == "dead":      # Thành phố chết: đá nghĩa địa xám xanh, đường cuội xương, hồ axit
		return {"rock": "bone", "floor": "bone", "path": "bonecobble", "plaza": "crypt", "pool": "acid"}
	if theme == "cursed":    # Thành phố nguyền rủa: đất thịt, vách gân đỏ, hồ mực đen
		return {"rock": "flesh", "floor": "flesh", "path": "fleshpath", "plaza": "fleshslab", "pool": "ink"}
	return {"rock": ["slate", "brown"][h % 2], "floor": ["dirt", "stone"][(h >> 3) % 2], "path": "gravel", "plaza": "stoneplaza", "pool": "pit"}

static func _hash(x: int, y: int, salt: int) -> int:
	return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0x7FFFFFFF

# ------------------------------------------------------------------ vẽ
static func draw_floor(ci, pos: Vector2, ts: Vector2, cell: Vector2i, th: Dictionary) -> void:
	var fl: String = DEFAULT_FLOOR.get(str(th.get("cave", "mine")), "dirt")
	var t: Texture2D = MapArt.tex("pc/g_cave_" + fl)
	if t == null:
		return
	var v := _hash(cell.x, cell.y, 1) % 16
	ci.draw_texture_rect_region(t, Rect2(pos, ts + Vector2(1, 1)), Rect2(float(v % 4) * 32.0, float(v / 4) * 32.0, 32, 32), Color.WHITE)

static func draw_ground(ci, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int, wall_set: Dictionary, th: Dictionary, t: float) -> void:
	var st: Dictionary = _states.get(_active, {})
	var prof: Dictionary = st.get("prof", profile("", str(th.get("cave", "mine"))))
	var floor_t: Texture2D = MapArt.tex("pc/g_cave_" + str(prof["floor"]))
	var rock_t: Texture2D = MapArt.tex("pc/g_rock_" + str(prof["rock"]))
	if floor_t == null or rock_t == null:
		return
	var pure: Dictionary = st.get("pure", {})
	var ts := Vector2(tile, tile)
	var pad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2.ONE
	var dim_far := Color(0.72, 0.72, 0.76)
	for ty in range(vr.position.y, vr.end.y):
		for tx in range(vr.position.x, vr.end.x):
			var pos := base + Vector2(tx, ty) * tile
			var cell := Vector2i(tx, ty)
			var far := tx < -FAR or ty < -FAR or tx >= map_w + FAR or ty >= map_h + FAR
			if far or pure.has(cell) or (st.is_empty() and (tx < 0 or ty < 0 or tx >= map_w or ty >= map_h)):
				var rv := _hash(tx, ty, 2) % 4
				ci.draw_texture_rect_region(rock_t, Rect2(pos, ts + pad), Rect2(float(rv) * 32.0, 0, 32, 32), dim_far if (tx < 0 or ty < 0 or tx >= map_w or ty >= map_h) else Color.WHITE)
			else:
				var fv := _hash(tx, ty, 1) % 16
				ci.draw_texture_rect_region(floor_t, Rect2(pos, ts + pad), Rect2(float(fv % 4) * 32.0, float(fv / 4) * 32.0, 32, 32), Color.WHITE)
	if st.is_empty():
		return
	var chunks: Dictionary = st["chunks"]
	var half := Vector2(tile / 2.0, tile / 2.0)
	var spad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2(0.5, 0.5)
	var texs: Array = [MapArt.tex("pc/bl_c" + str(prof["path"])), MapArt.tex("pc/bl_c" + str(prof["plaza"])),
		MapArt.tex("pc/bl_" + str(prof["pool"])), MapArt.tex("pc/bl_rock_" + str(prof["rock"]))]
	var lf := 0.92 + 0.08 * sin(t * 2.0)
	var lava_col := Color(lf, lf, lf, 1.0)
	var is_lava: bool = prof["pool"] == "lava" or prof["pool"] == "acid"   # lava / axit nhấp nháy sáng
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
				ci.draw_texture_rect_region(tex, Rect2(base + Vector2(sx, sy) * half, half + spad), src, lava_col if (kind == 2 and is_lava) else Color.WHITE)

# ------------------------------------------------------------------ dựng map
static func _components(walls: Dictionary) -> Array:
	var seen := {}
	var comps: Array = []
	for c in walls.keys():
		if seen.has(c):
			continue
		var stack := [c]
		var comp: Array = []
		seen[c] = true
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			comp.append(p)
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := Vector2i(p.x + dx, p.y + dy)
					if (dx != 0 or dy != 0) and walls.has(q) and not seen.has(q):
						seen[q] = true
						stack.append(q)
		comps.append(comp)
	return comps

static func _solid(comp: Array, walls: Dictionary) -> bool:
	if comp.size() < 6:
		return false
	for p in comp:
		var nb := 0
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if (dx != 0 or dy != 0) and walls.has(Vector2i(p.x + dx, p.y + dy)):
					nb += 1
		if nb < 3:
			return false
	return true

static func build_ground(map_id: String, theme: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(map_id) ^ 0xCA7E) & 0x7FFFFFFF
	var prof := profile(map_id, theme)
	var sw := w * 2
	var sh := h * 2
	# hố / lava: khối đá đặc, tách rời, không chạm viền
	var pool := {}
	var pct: int = {"hell": 50, "dead": 40, "cursed": 40}.get(theme, 28)
	for comp in _components(walls):
		var touch := false
		for p in comp:
			if p.x <= 0 or p.y <= 0 or p.x >= w - 1 or p.y >= h - 1:
				touch = true
				break
		if touch or not _solid(comp, walls):
			continue
		var f: Vector2i = comp[0]
		if _hash(f.x, f.y, hash(map_id) & 0xFFFF) % 100 < pct:
			for p in comp:
				pool[p] = true
	# đường mòn, sân, bãi đất
	var path := {}
	var plaza := {}
	var tc := temple * 2 + Vector2i(1, 1)
	for g in gates:
		var p: Vector2i = Vector2i(g.x, g.y) * 2 + Vector2i(1, 1)
		var guard := (w + h) * 6
		while p != tc and guard > 0:
			guard -= 1
			var dx := tc.x - p.x
			var dy := tc.y - p.y
			var mx := absi(dx) > absi(dy)
			if rng.randf() < 0.25:
				mx = not mx
			if mx and dx != 0:
				p.x += signi(dx)
			elif dy != 0:
				p.y += signi(dy)
			elif dx != 0:
				p.x += signi(dx)
			MapArtPC._stamp(path, walls, p.x, p.y, 1.7, rng, 0.9, sw, sh)
	for i in maxi(2, int(float(w * h) / 600.0)):
		for _try in 12:
			var c := Vector2i(rng.randi_range(6, maxi(7, sw - 7)), rng.randi_range(6, maxi(7, sh - 7)))
			if not walls.has(Vector2i(c.x >> 1, c.y >> 1)):
				MapArtPC._stamp(path, walls, c.x, c.y, rng.randf_range(2.6, 5.0), rng, 5.0, sw, sh)
				break
	MapArtPC._stamp(plaza, walls, tc.x, tc.y, 5.0, rng, 5.0, sw, sh)
	for g in gates:
		MapArtPC._stamp(plaza, walls, g.x * 2 + 1, g.y * 2 + 1, 3.0, rng, 3.0, sw, sh)
	# tập ô con: đá (tường - hố, cộng ngoài map) và hố
	var rockset := {}
	var poolset := {}
	for sy in range(-8, sh + 8):
		for sx in range(-8, sw + 8):
			var c := Vector2i(sx >> 1, sy >> 1)
			var outside := c.x < 0 or c.y < 0 or c.x >= w or c.y >= h
			if (outside or walls.has(c)) and not pool.has(c):
				rockset[Vector2i(sx, sy)] = true
			if pool.has(c):
				poolset[Vector2i(sx, sy)] = true
	var chunks := {}
	var kinds: Array = [path, plaza, poolset]
	for kind in 3:
		var s: Dictionary = kinds[kind]
		var seen := {}
		for k in s.keys():
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := Vector2i(k.x + dx, k.y + dy)
					if seen.has(q):
						continue
					seen[q] = true
					var idx := MapArtPC._idx(s, q.x, q.y)
					if idx != 0:
						MapArtPC._add(chunks, q.x, q.y, kind, idx)
	var pure := {}
	for cy in range(-3, h + 3):
		for cx in range(-3, w + 3):
			var ids := []
			var allfull := true
			var any := false
			for j in 2:
				for i in 2:
					var id := MapArtPC._idx(rockset, cx * 2 + i, cy * 2 + j)
					ids.append(id)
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
						if ids[n] != 0:
							MapArtPC._add(chunks, cx * 2 + i, cy * 2 + j, 3, ids[n])
						n += 1
	_states[map_id] = {"prof": prof, "chunks": chunks, "pure": pure, "path": path, "plaza": plaza, "pool": pool}

static func _on_path(st: Dictionary, x: int, y: int) -> bool:
	if st.is_empty():
		return false
	for j in 2:
		for i in 2:
			var q := Vector2i(x * 2 + i, y * 2 + j)
			if (st["path"] as Dictionary).has(q) or (st["plaza"] as Dictionary).has(q):
				return true
	return false

# ------------------------------------------------------------------ decor (chỉ props, không có cây)
const PEBBLES := ["pebble1", "pebble2", "pebble3"]
const CRYS_MINE := ["crys_b0", "crys_b1", "crys_b2", "crys_p0", "crys_p1", "crys_g0", "crys_g1"]
const CRYS_HELL := ["crys_r0", "crys_r1", "crys_r2", "crys_r3"]
const MUSH := ["mush1", "mush2", "mush3", "mush_red"]
const SUPPORT := ["mine_post", "woodpile", "mine_beam"]
## Thành phố chết (pack Undead) / nguyền rủa (pack Cursed Land): [danh sách sprite, xác suất mỗi ô trống]
const UD_TABLE := [
	[["ud_grave1", "ud_grave3", "ud_grave5", "ud_grave8", "ud_grave11", "ud_grave14", "ud_grave17"], 0.040],
	[["ud_bone1", "ud_bone3", "ud_bone4", "ud_bone5", "ud_bone15", "ud_bone16", "ud_bone17", "ud_bone18"], 0.025],
	[["ud_bonebig6", "ud_bonebig9", "ud_bonebig12", "ud_bonebig14"], 0.008],
	[["ud_thorn1", "ud_thorn2", "ud_thorn3", "ud_thorn4", "ud_thorn5", "ud_thorn6"], 0.020],
	[["ud_plant1", "ud_plant2", "ud_plant3", "ud_plant4", "ud_plant5"], 0.015],
	[["ud_rock1", "ud_rock2", "ud_rock3", "ud_rock4", "ud_rock5"], 0.015],
	[["ud_crystal1", "ud_crystal2", "ud_crystal3", "ud_crystal4"], 0.008],
	[["ud_broken1", "ud_broken2", "ud_broken3", "ud_broken4", "ud_broken5"], 0.012],
	[["ud_deadtree1", "ud_deadtree2", "ud_deadtree3"], 0.007],
	[["ud_arm1", "ud_arm2", "ud_arm3", "ud_arm4"], 0.006],
	[["ud_ruin1", "ud_ruin2", "ud_ruin3", "ud_ruin4", "ud_ruin5"], 0.0035],
	[["ud_skulls"], 0.003],
	[["ud_tree1", "ud_tree2", "ud_tree3"], 0.005]]
const CL_TABLE := [
	[["cl_bone2", "cl_bone3", "cl_bone4", "cl_bone10", "cl_bone11"], 0.015],
	[["cl_eyeplant1", "cl_eyeplant2", "cl_eyeplant3"], 0.015],
	[["cl_fetus1", "cl_fetus2", "cl_fetus3"], 0.008],
	[["cl_jaws1", "cl_jaws2", "cl_jaws3"], 0.006],
	[["cl_manyeyes1", "cl_manyeyes2", "cl_manyeyes3"], 0.012],
	[["cl_meat1", "cl_meat2", "cl_meat3"], 0.008],
	[["cl_pustule1", "cl_pustule2", "cl_pustule3"], 0.015],
	[["cl_rock1", "cl_rock2", "cl_rock3", "cl_rock4"], 0.015],
	[["cl_rockb2", "cl_rockb3", "cl_rockb4"], 0.008],
	[["cl_rockeye1", "cl_rockeye2", "cl_rockeye3", "cl_rockeye4"], 0.008],
	[["cl_ruin3", "cl_ruin4", "cl_ruin5", "cl_ruin6"], 0.003],
	[["cl_spike2", "cl_spike3", "cl_spike4"], 0.010],
	[["cl_tentacle1", "cl_tentacle2", "cl_tentacle3"], 0.010],
	[["cl_tubular1", "cl_tubular2", "cl_tubular3"], 0.015],
	[["cl_veins4"], 0.005]]

static func _pick_table(rng: RandomNumberGenerator, p: float, table: Array) -> String:
	var acc := 0.0
	for row in table:
		acc += float(row[1])
		if p < acc:
			var names: Array = row[0]
			return "pc/" + String(names[rng.randi() % names.size()])
	return ""

static func _pick(rng: RandomNumberGenerator, a: Array) -> String:
	return "pc/" + String(a[rng.randi() % a.size()])

static func gen_decor(map_id: String, theme: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i) -> Array:
	var out: Array = []
	if w <= 4 or h <= 4:
		return out
	var real := temple.x > -50
	if real:
		build_ground(map_id, theme, w, h, walls, gates, temple)
		_active = map_id
		MapArtPC.house_theme = theme
	var st: Dictionary = _states.get(map_id, {}) if real else {}
	var prof: Dictionary = st.get("prof", profile(map_id, theme))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) & 0x7FFFFFFF
	var rich := rng.randf() < 0.35                 # map nhiều tinh thể
	var rocks: Array
	match str(prof["rock"]):
		"slate":
			rocks = ["rock_g_tall", "rock_g_round", "rock_g_flat", "rock_d_round"]
		"brown":
			rocks = ["rock_b_tall", "rock_b_round", "rock_b_flat", "rock_d_round"]
		_:
			rocks = ["obs_tall", "obs_round", "obs_flat"]
	var hell := theme == "hell"
	var pool: Dictionary = st.get("pool", {})
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if walls.has(c) or _on_path(st, x, y) or MapArtPC._dist_to_keys(c, gates, temple) < 2:
				continue
			var p := rng.randf()
			var f := ""
			if theme == "dead":
				f = _pick_table(rng, p, UD_TABLE)
			elif theme == "cursed":
				f = _pick_table(rng, p, CL_TABLE)
			elif hell:
				if p < 0.05:
					f = _pick(rng, ["ember1", "ember2", "ember3"])
				elif p < 0.075:
					f = _pick(rng, ["crack1", "crack2", "crack3"])
				elif p < 0.115:
					f = _pick(rng, ["obs_pebble1", "obs_pebble2", "obs_pebble3"])
				elif p < 0.130:
					f = _pick(rng, rocks)
				elif p < 0.138:
					f = _pick(rng, CRYS_HELL)
			else:
				var cry := 0.012 + (0.016 if rich else 0.0)
				if p < 0.06:
					f = _pick(rng, PEBBLES)
				elif p < 0.078:
					f = _pick(rng, rocks)
				elif p < 0.078 + cry:
					f = _pick(rng, CRYS_MINE)
				elif p < 0.078 + cry + 0.003:
					f = "pc/coal_heap"
				elif p < 0.078 + cry + 0.015:
					f = _pick(rng, MUSH)
				elif p < 0.078 + cry + 0.020:
					f = _pick(rng, SUPPORT)
			if f != "":
				var kind := "prop"
				if (theme == "dead" or theme == "cursed") and int(MapMeta.M.get(MapKeys.canon(f), [64, 64])[1]) / 2 >= 90:
					kind = "tree"      # vật thể cao (cây chết, tàn tích, xúc tu...) vẽ sau nhân vật, mờ khi có người đứng dưới
				out.append({"k": kind, "x": x, "y": y, "f": f, "ph": 0})
	out.sort_custom(func(a, b): return int(a["y"]) < int(b["y"]) or (int(a["y"]) == int(b["y"]) and int(a["x"]) < int(b["x"])))
	return out
