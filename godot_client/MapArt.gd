class_name MapArt
extends RefCounted
## Đồ họa map. Mọi thứ chỉ là hình (không va chạm) - va chạm/tường do server quyết định (WALLS).
## Cấu trúc thư mục: xem res://map/README.md. Sprite nằm ở res://map/assets/<pack>/<loại>/<tên>.png, KHOÁ sprite = "<pack>/<loại>/<tên>".
## Theme cũ (mine/hell/desert/sky) ở core/MapArtThemes.gd; theme "grass" + theme lạ ở core/MapArtPC.gd; theme/deco/tường người dùng tự thêm: editor/MapCustom.gd.
## Kích thước/điểm chạm đất của sprite: core/MapMeta.gd (SINH TỰ ĐỘNG bởi map/tools/map_assets.py). Khoá cũ -> mới: core/MapKeys.gd.
## Decor sinh theo map_id (cùng map -> cùng bố cục), sau này thay bằng dữ liệu map thật chỉ cần thay gen_decor().

const ASSET_ROOT := "res://map/assets/"
const SCALE := 0.5          # sprite gốc 64px -> 32px (WorldView.TILE) => cây/props 96-128px chiếm 1.5-2 ô

static var _tex := {}
static var _defs := {}

## Kiểu tường nổi (id kit của MapArtDungeon: "dungeon", "stonewall", "icewall", "lavawall"...) đang dùng cho map hiện tại; "" = theo theme.
## Main đặt từ decor k="xwall" TRƯỚC khi set_map (vì set_map sinh decor); MapEditor đặt theo ô "Kiểu tường".
static var wall_kit := ""


static func clear_cache() -> void:   # MapEditor gọi sau khi thêm theme/ảnh mới
	_defs.clear()
	_tex.clear()
	MapArtDungeon.clear_cache()

## Theme (server gửi map.theme): grass / mine / hell / desert / sky. Theme lạ -> grass. Có cache.
static func theme_def(name: String) -> Dictionary:
	if MapCustom.has_theme(name):   # theme người dùng tự thêm trong MapEditor (MapCustom)
		if not _defs.has(name):
			_defs[name] = MapCustom.theme_def(name)
		return _defs[name]
	if MapArtDungeon.handles(name):   # dungeon / dungeon_crypt / dungeon_ember -> hầm ngục tường nổi (MapArtDungeon.gd)
		return MapArtDungeon.theme_def(name)
	if MapArtCave.handles(name):   # mine / hell -> hang động Pixel Crawler (MapArtCave.gd)
		return MapArtCave.theme_def(name)
	if MapArtPC.handles(name):   # grass + theme lạ -> bộ Pixel Crawler (MapArtPC.gd)
		return MapArtPC.theme_def()
	if not _defs.has(name):
		_defs[name] = MapArtThemes.get_def(name)
	return _defs[name]

## Đổi khoá cũ ("pc/oak_g4", "bt_1", "cu/x"...) sang khoá mới; khoá mới giữ nguyên.
static func canon(key: String) -> String:
	return MapKeys.canon(key)

static func tex(key: String) -> Texture2D:
	key = MapKeys.canon(key)
	if _tex.has(key):
		return _tex[key]
	var path := ASSET_ROOT + key + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img:
			t = ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

## [rộng, cao, gốc_x, gốc_y, viền_cắt] của sprite (px gốc)
static func meta(key: String) -> Array:
	key = MapKeys.canon(key)
	if key.begins_with("custom/"):   # sprite người dùng tự thêm (MapCustom, meta trong registry.json)
		return MapCustom.meta(key)
	return MapMeta.M.get(key, [64, 64, 32, 63, 0])

static func ready() -> bool:
	var th := theme_def("grass")
	return tex(String(th["floor"][0])) != null

static func _hash(x: int, y: int, salt: int) -> int:
	return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0x7FFFFFFF

static func _pick(keys: Array, x: int, y: int, salt: int) -> String:
	return String(keys[_hash(x, y, salt) % keys.size()])

## Vẽ 1 ô nền: bỏ viền lởm chởm (meta[4] px), kéo ra đúng 1 ô + 1px chồng mép để không lộ khe.
static func blit(ci: CanvasItem, key: String, pos: Vector2, ts: Vector2, tint: Color) -> void:
	var t := tex(key)
	if t == null:
		return
	var m: Array = meta(key)
	var ins := float(m[4])
	var sz := Vector2(float(m[0]), float(m[1]))
	ci.draw_texture_rect_region(t, Rect2(pos, ts + Vector2(1, 1)), Rect2(Vector2(ins, ins), sz - Vector2(ins, ins) * 2.0), tint)

## Ô sàn của theme tại cell (dùng cho cổng/đền để cùng màu nền).
static func draw_floor(ci: CanvasItem, th: Dictionary, pos: Vector2, ts: Vector2, cell: Vector2i) -> void:
	if th.has("dungeon"):
		MapArtDungeon.draw_floor(ci, th, pos, ts, cell)
		return
	if th.has("cave"):
		MapArtCave.draw_floor(ci, pos, ts, cell, th)
		return
	if th.get("pc", false):
		MapArtPC.draw_floor(ci, pos, ts, cell)
		return
	blit(ci, _pick(th["floor"], cell.x, cell.y, 1), pos, ts, th["floor_tint"])
	var wash: Color = th["floor_wash"]
	if wash.a > 0.0:
		ci.draw_rect(Rect2(pos, ts), wash)

## Nền + tường + ngoài map cho dải ô nhìn thấy vr. base = tọa độ màn hình góc trái-trên của ô (0,0); t = thời gian anim (s).
static func draw_ground(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int,
		wall_set: Dictionary, th: Dictionary, t: float) -> void:
	var kit := wall_kit
	if kit == "" and th.has("dungeon"):
		kit = String(th["dungeon"])   # theme tường nổi dùng chính kit của nó
	if kit != "" and MapArtDungeon.handles(kit):
		_draw_ground_theme(ci, vr, base, tile, map_w, map_h, {}, th, t)   # nền theo theme, CHƯA có tường
		MapFloor.draw(ci, vr, base, tile)   # lớp nền: đường cuội / ô nền
		MapArtDungeon.draw_walls_over(ci, vr, base, tile, map_w, map_h, wall_set, kit, t)   # tường nổi vẽ đè lên
		return
	_draw_ground_theme(ci, vr, base, tile, map_w, map_h, wall_set, th, t)
	MapFloor.draw(ci, vr, base, tile)   # lớp nền: đường cuội / ô nền (ô lát không bao giờ nằm trên tường)


static func _draw_ground_theme(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float, map_w: int, map_h: int,
		wall_set: Dictionary, th: Dictionary, t: float) -> void:
	if th.has("dungeon"):
		MapArtDungeon.draw_floors(ci, vr, base, tile, map_w, map_h, th)
		return
	if th.has("cave"):
		MapArtCave.draw_ground(ci, vr, base, tile, map_w, map_h, wall_set, th, t)
		return
	if th.get("pc", false):
		MapArtPC.draw_ground(ci, vr, base, tile, map_w, map_h, wall_set, t)
		return
	var ts := Vector2(tile, tile)
	var floors: Array = th["floor"]
	var walls: Array = th["wall"]
	var outs: Array = th["out"]
	var ftint: Color = th["floor_tint"]
	var wtint: Color = th["wall_tint"]
	var otint: Color = th["out_tint"]
	var pulse: bool = th["out_pulse"]
	var wash: Color = th["floor_wash"]   # lớp phủ màu nhạt lên sàn (sky: biến nền be thành trắng xanh như mây); alpha 0 = không phủ
	for ty in range(vr.position.y, vr.end.y):
		for tx in range(vr.position.x, vr.end.x):
			var pos := base + Vector2(tx, ty) * tile
			if tx < 0 or ty < 0 or tx >= map_w or ty >= map_h:
				var f := 0.94 + 0.06 * float(_hash(tx, ty, 3) % 100) / 100.0   # nhiễu nhẹ cho đỡ đều
				if pulse:
					f *= 0.9 + 0.1 * sin(t * 1.6 + float(tx + ty) * 0.35)      # nước lăn tăn / dung nham nhấp nháy
				blit(ci, _pick(outs, tx, ty, 2), pos, ts, otint * Color(f, f, f, 1.0))
				continue
			var cell := Vector2i(tx, ty)
			if wall_set.has(cell):
				blit(ci, _pick(walls, tx, ty, 4), pos, ts, wtint)
				if not wall_set.has(Vector2i(tx, ty - 1)):
					ci.draw_rect(Rect2(pos, Vector2(tile, 2.0)), Color(1, 1, 1, 0.2))      # mép sáng phía bắc
				if not wall_set.has(Vector2i(tx, ty + 1)):                                   # phía nam lộ mặt đứng: tối + viền
					ci.draw_rect(Rect2(pos.x, pos.y + tile - 10.0, tile, 10.0), Color(0, 0, 0, 0.38))
					ci.draw_rect(Rect2(pos.x, pos.y + tile - 10.0, tile, 1.0), Color(0, 0, 0, 0.6))
			else:
				blit(ci, _pick(floors, tx, ty, 1), pos, ts, ftint)
				if wash.a > 0.0:
					ci.draw_rect(Rect2(pos, ts), wash)

## Vẽ sprite đặt gốc (điểm chạm đất) vào giữa-đáy ô tại pos. sy = co giãn dọc quanh gốc (cây lắc nhẹ).
## mul = phóng thêm sprite quanh gốc (WorldView dùng cho decor: map thường to hơn, xem WorldView.DECO_MUL); 1.0 = như cũ.
static func draw_sprite(ci: CanvasItem, key: String, pos: Vector2, tile: float, tint: Color = Color.WHITE, sy: float = 1.0, mul: float = 1.0) -> void:
	var t := tex(key)
	if t == null:
		return
	var m: Array = meta(key)
	var sz := Vector2(float(m[0]), float(m[1])) * SCALE * mul
	var feet := Vector2(float(m[2]), float(m[3])) * SCALE * mul
	sz.y *= sy
	feet.y *= sy
	key = MapKeys.canon(key)
	if _casts_shadow(key):
		var sh := tex("pixelcrawler/misc/shadow")   # bóng đổ mềm dưới gốc
		if sh != null:
			var sw := clampf(sz.x * 0.8, 16.0, 120.0)
			var shs := Vector2(sw, sw * 0.3)
			ci.draw_texture_rect(sh, Rect2(pos + Vector2(tile / 2.0, tile - 1.0) - Vector2(shs.x * 0.5, shs.y * 0.65), shs), false, Color(1, 1, 1, tint.a))
	ci.draw_texture_rect(t, Rect2(pos + Vector2(tile / 2.0, tile - 1.0) - feet, sz), false, tint)

## Cây / bụi / đá / gốc cây của pack Pixel Crawler đổ bóng mềm dưới gốc.
static func _casts_shadow(key: String) -> bool:
	return key.begins_with("pixelcrawler/tree/") or key.begins_with("pixelcrawler/bush/") or key.begins_with("pixelcrawler/rock/") or key == "pixelcrawler/prop/stump" or key.begins_with("pixelcrawler/prop/stump")

static func _wpick(groups: Array, rng: RandomNumberGenerator) -> Array:
	var total := 0
	for g in groups:
		total += int(g["w"])
	var pick := rng.randi() % total
	for g in groups:
		if pick < int(g["w"]):
			return g["f"]
		pick -= int(g["w"])
	return groups[0]["f"]

## Sinh decor: Array of {k: "tree"|"prop", x, y, f: key sprite, ph: pha}.
## Tránh viền map, tường, cổng, đền (cách >=4 ô với cây, >=2 ô với props) và chồng lên nhau (chiếm chỗ theo bề ngang sprite).
static func gen_decor(map_id: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i, theme: String = "grass") -> Array:
	var out: Array = _gen_decor_theme(map_id, w, h, walls, gates, temple, theme)
	if wall_kit != "" and not MapArtDungeon.handles(theme):   # tường nổi thay hình tường của theme: bỏ cây/đá/bụi nằm trên ô tường hoặc ngoài map
		out = out.filter(func(d): return int(d["x"]) >= 0 and int(d["y"]) >= 0 and int(d["x"]) < w and int(d["y"]) < h and not walls.has(Vector2i(int(d["x"]), int(d["y"]))))
	return out


static func _gen_decor_theme(map_id: String, w: int, h: int, walls: Dictionary, gates: Array, temple: Vector2i, theme: String = "grass") -> Array:
	if temple.x > -50:
		MapArtPC.house_theme = theme   # kiểu nhà (MapArtPC.draw_house) theo theme map thật, kể cả desert/sky dùng nền cũ
		MapArtGuild.set_active(MapArtGuild.detect(walls))   # map thành phố có Guild House? (tường khớp bố cục)
		if MapArtGuild.active:
			walls = MapArtGuild.strip(walls)               # nền/rừng/đá của theme không coi tường guild là khối đá/cây
	else:
		MapArtGuild.set_active(false)                      # map săn không có đền -> chắc chắn không phải thành phố
	if MapArtDungeon.handles(theme) and not MapCustom.has_theme(theme):
		return MapArtDungeon.gen_decor(map_id, theme, w, h, walls, gates, temple)
	if MapArtCave.handles(theme) and not MapCustom.has_theme(theme):
		return MapArtCave.gen_decor(map_id, theme, w, h, walls, gates, temple)
	if MapArtPC.handles(theme) and not MapCustom.has_theme(theme):
		return MapArtPC.gen_decor(map_id, w, h, walls, gates, temple)
	var out: Array = []
	if w <= 4 or h <= 4:
		return out
	var th := theme_def(theme)
	var tree_d: float = th["tree_density"]
	var prop_d: float = th["prop_density"]
	var trees: Array = th["trees"]
	var props: Array = th["props"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) & 0x7FFFFFFF
	var taken := {}
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if walls.has(c) or taken.has(c):
				continue
			var near_key := _dist_to_keys(c, gates, temple)
			var r := rng.randf()
			var is_tree := r < tree_d and not trees.is_empty() and near_key >= 4
			var is_prop := r >= tree_d and r < tree_d + prop_d and not props.is_empty() and near_key >= 2
			if not (is_tree or is_prop):
				continue
			var keys: Array = _wpick(trees if is_tree else props, rng)
			var key := String(keys[rng.randi() % keys.size()])
			var rad := int(float(meta(key)[0]) * SCALE / 32.0 * 0.5)   # sprite rộng 2 ô -> chiếm 3x3
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					taken[Vector2i(x + dx, y + dy)] = true
			out.append({"k": "tree" if is_tree else "prop", "x": x, "y": y, "f": key, "ph": rng.randi() % 8})
	return out

static func _dist_to_keys(c: Vector2i, gates: Array, temple: Vector2i) -> int:
	var d := maxi(absi(c.x - temple.x), absi(c.y - temple.y))
	for g in gates:
		d = mini(d, maxi(absi(c.x - g.x), absi(c.y - g.y)))
	return d
