class_name MapArtGuild
extends RefCounted
## GUILD HOUSE (pack Craftpix "guild house"): tòa nhà ~1 màn hình game (32x17 ô) trong MỌI thành phố, chứa toàn bộ NPC, bố trí theo khu:
##   Lò rèn (Trang bị) | Giả kim (Potion) | Kho (Hòm đồ) | Văn phòng (Nhà) | Sảnh giữa: Dịch Chuyển (phía Bắc, gương rồng) + Vật dụng (phía Nam).
## Bố cục (tường, đồ đạc chặn đường, vị trí NPC) sinh từ tools/build_guild.py vào MapArtGuildData.gd và KHỚP server
## (map_data/*.json của map kind=city + npcs.json; áp bằng tools/apply_guild_server.py).
## Client không nhận cờ "có guild house" từ server -> tự nhận biết: map có >= 90% ô tường của bố cục ở đúng vị trí.
## NPC (kể cả "Hòm đồ" và "Nhà") dùng sprite NPC cũ (NpcSprite, field `sprite` trong npcs.json), KHÔNG dùng nhân vật của pack.
## Ảnh nằm ở res://map/assets/guild/house/ (khoá "guild/house/<tên>").
## Đồ đạc CHẶN đường vẽ theo hàng cùng với nhân vật (draw_item) để NPC/quái đứng sau quầy/kệ bị che đúng; sàn/tường/thảm vẽ trước (draw_base).

static var active := false
static var _wset := {}
static var _order: Array = []

static func _init_sets() -> void:
	if not _wset.is_empty():
		return
	for c in MapArtGuildData.WALLS:
		_wset[Vector2i(c[0], c[1])] = true
	_order = MapArtGuildData.WALLS.duplicate()
	_order.sort_custom(func(a, b): return int(a[1]) < int(b[1]) or (int(a[1]) == int(b[1]) and int(a[0]) < int(b[0])))

static func rect_i() -> Rect2i:
	var r: Array = MapArtGuildData.RECT
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))

static func set_active(v: bool) -> void:
	active = v

static func detect(walls: Dictionary) -> bool:
	_init_sets()
	var hit := 0
	for c in _wset.keys():
		if walls.has(c):
			hit += 1
	return hit >= int(float(_wset.size()) * 0.9)

static func in_guild(c: Vector2i) -> bool:
	return active and rect_i().has_point(c)

## bản sao `walls` không có ô trong vùng guild house (để nền/rừng/đá của theme không coi tường guild là khối đá/cây)
static func strip(walls: Dictionary) -> Dictionary:
	var out := {}
	var r := rect_i()
	for c in walls.keys():
		if not r.has_point(c):
			out[c] = true
	return out

static func _hash(x: int, y: int) -> int:
	return ((x * 73856093) ^ (y * 19349663)) & 0x7FFFFFFF

static func _key(it: Dictionary) -> int:
	return (0 if not bool(it["block"]) else 1) * 1000000 + int(it["y"]) * 1000 + int(it["x"])

## Vẽ sàn + tường + thảm (tầng nền, dưới nhân vật). org = toạ độ màn hình của ô góc trái-trên của tòa nhà.
static func draw_base(ci, org: Vector2, tile: float, t: float) -> void:
	if not active:
		return
	_init_sets()
	var k := tile / 32.0
	var R: Array = MapArtGuildData.RECT
	var rx := int(R[0]); var ry := int(R[1]); var rw := int(R[2]); var rh := int(R[3])
	var ts := Vector2(tile, tile)
	var pad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2.ONE
	var floor_t: Texture2D = MapArt.tex("guild/house/floor")
	if floor_t != null:
		for cy in rh:
			for cx in rw:
				ci.draw_texture_rect_region(floor_t, Rect2(org + Vector2(cx, cy) * tile, ts + pad), Rect2(float(_hash(cx, cy) % 4) * 32.0, 64, 32, 32), Color.WHITE)   # nền gạch cho cả tòa
		for room in MapArtGuildData.ROOMS:
			var rc: Array = room["rect"]
			for cy in range(int(rc[1]), int(rc[3]) + 1):
				for cx in range(int(rc[0]), int(rc[2]) + 1):
					ci.draw_texture_rect_region(floor_t, Rect2(org + Vector2(cx - rx, cy - ry) * tile, ts + pad),
						Rect2(float(_hash(cx, cy) % 4) * 32.0, float(int(room["floor"])) * 32.0, 32, 32), Color.WHITE)
	var face: Texture2D = MapArt.tex("guild/house/wall_face")
	var cob: Texture2D = MapArt.tex("guild/house/wall_cobble")
	var win: Texture2D = MapArt.tex("pixelcrawler/house/window")
	var ymax := ry + rh - 1
	for c in _order:
		var cx: int = c[0]; var cy: int = c[1]
		var pos := org + Vector2(cx - rx, cy - ry) * tile
		var ox := float(_hash(cx, cy) % 6) * 8.0
		if cy == ymax:
			if cob != null:   # tường Nam: thấp (nhìn từ trong thấy đỉnh tường)
				ci.draw_texture_rect_region(cob, Rect2(pos, ts + pad), Rect2(ox, 0, 32, 32), Color.WHITE)
		elif cy == ry or cy == 11:
			if face != null:
				ci.draw_texture_rect_region(face, Rect2(pos + Vector2(0, tile - 48.0 * k), Vector2(tile + pad.x, 48.0 * k)), Rect2(ox, 0, 32, 48), Color.WHITE)
				if win != null and cx % 3 == 1 and (cx < 28 or cx > 35):
					ci.draw_texture_rect(win, Rect2(pos + Vector2((tile - float(win.get_width()) * k) / 2.0, tile - 42.0 * k), win.get_size() * k), false, Color.WHITE)
		else:
			if cob != null:
				ci.draw_texture_rect_region(cob, Rect2(pos, ts + pad), Rect2(ox, 0, 32, 32), Color.WHITE)
	# thảm (không chặn): nằm dưới chân người
	for it in MapArtGuildData.FURNITURE:
		if not bool(it["block"]):
			draw_item(ci, org, tile, t, it)

static var _solid: Array = []

## Đồ đạc CHẶN đường, sắp theo hàng đáy (y) rồi x: WorldView vẽ xen với nhân vật theo hàng.
static func solid_items() -> Array:
	if _solid.is_empty():
		for it in MapArtGuildData.FURNITURE:
			if bool(it["block"]):
				_solid.append(it)
		_solid.sort_custom(func(a, b): return _key(a) < _key(b))
	return _solid

## Vẽ 1 món đồ đạc (it = phần tử MapArtGuildData.FURNITURE).
static func draw_item(ci, org: Vector2, tile: float, t: float, it: Dictionary) -> void:
	var k := tile / 32.0
	var R: Array = MapArtGuildData.RECT
	var rx := int(R[0]); var ry := int(R[1])
	var nm: String = it["s"]
	var tex: Texture2D = null
	var src := Rect2()
	var sz := Vector2.ZERO
	if nm == "forge":
		tex = MapArt.tex("guild/house/forge")
		src = Rect2(float(int(t * 7.0) % 6) * 64.0, 0, 64, 96)   # Forge.png: 6 khung 64x96
		sz = Vector2(64, 96)
	else:
		tex = MapArt.tex("guild/house/f_" + nm)
		if tex != null:
			sz = tex.get_size()
			src = Rect2(Vector2.ZERO, sz)
	if tex == null:
		return
	var fw := float(int(it["w"]))
	var px := org.x + (float(int(it["x"]) - rx) + fw / 2.0) * tile - sz.x * k / 2.0
	var py := org.y + float(int(it["y"]) - ry + 1) * tile - sz.y * k - 1.0 * k
	ci.draw_texture_rect_region(tex, Rect2(Vector2(px, py).round(), sz * k), src, Color.WHITE)

