class_name MapFloor
extends RefCounted
## LỚP NỀN của map hiện tại: mỗi ô có thể có 1 loại lát: đường cuội tự nối ("cobble") hoặc ô nền ảnh riêng (khoá sprite).
## Dữ liệu nằm trong decor server gửi / file map. Định dạng gọn: 1 mục cho mỗi loại, các ô gộp theo đoạn trên từng hàng:
##   {"k":"xfloor","f":"cobble","x":0,"y":0,"r":"22:1-27;23:1,27;24:1,27","ph":0}      r = "<hàng>:<x đầu>-<x cuối>,<x đơn>;<hàng>:..."
## Vẫn đọc được định dạng cũ: từng ô {"k":"path"} (cuội) và {"k":"ground","f":<khoá sprite>}.
## MapArt.draw_ground tự vẽ lớp này (sau nền, trước tường nổi). Editor sửa thẳng `cells` rồi gọi touch().

const COBBLE := "cobble"

static var cells := {}            # Vector2i -> loại lát (COBBLE hoặc khoá sprite)
static var _dirty := true
static var _cobble: Array = []    # [sx, sy, idx]: mảnh 16px của đường cuội đã tính viền
static var _tiles := {}           # khoá sprite -> Array[Vector2i]
const CHUNK := 8                  # cạnh khối (ô): mỗi khung chỉ duyệt các khối đang thấy thay vì cả danh sách
static var _cobble_ch := {}        # Vector2i (khối) -> Array[[sx, sy, idx]]
static var _tiles_ch := {}         # khoá sprite -> {Vector2i (khối) -> Array[Vector2i]}


static func clear() -> void:
	cells = {}
	_dirty = true


## Báo `cells` vừa đổi: lần vẽ sau tính lại viền.
static func touch() -> void:
	_dirty = true


## Bóc ô lát ra khỏi danh sách decor (nạp vào `cells`), trả về phần decor còn lại.
static func load_entries(list: Array) -> Array:
	var rest: Array = []
	for d in list:
		var k := str(d.get("k", ""))
		if k == "path":
			cells[Vector2i(int(d["x"]), int(d["y"]))] = COBBLE
		elif k == "ground":
			var f := str(d.get("f", ""))
			if f != "":
				cells[Vector2i(int(d["x"]), int(d["y"]))] = f
		elif k == "xfloor":
			_decode(str(d.get("f", COBBLE)), str(d.get("r", "")))
		else:
			rest.append(d)
	_dirty = true
	return rest


static func _decode(type: String, r: String) -> void:
	for row in r.split(";", false):
		var p := row.split(":")
		if p.size() != 2:
			continue
		var y := int(p[0])
		for seg in p[1].split(",", false):
			if "-" in seg:
				var ab := seg.split("-")
				for x in range(int(ab[0]), int(ab[1]) + 1):
					cells[Vector2i(x, y)] = type
			else:
				cells[Vector2i(int(seg), y)] = type


## Ghi `cells` thành các mục decor "xfloor" (mỗi loại 1 mục).
static func encode() -> Array:
	var by_type := {}   # loại -> {hàng -> [x...]}
	for c in cells:
		var t: String = cells[c]
		if not by_type.has(t):
			by_type[t] = {}
		var rows: Dictionary = by_type[t]
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	var out: Array = []
	var types: Array = by_type.keys()
	types.sort()
	for t in types:
		var rows: Dictionary = by_type[t]
		var ys: Array = rows.keys()
		ys.sort()
		var parts: PackedStringArray = []
		for y in ys:
			var xs: Array = rows[y]
			xs.sort()
			var segs: PackedStringArray = []
			var i := 0
			while i < xs.size():
				var j := i
				while j + 1 < xs.size() and int(xs[j + 1]) == int(xs[j]) + 1:
					j += 1
				segs.append(str(xs[i]) if j == i else "%d-%d" % [xs[i], xs[j]])
				i = j + 1
			parts.append("%d:%s" % [y, ",".join(segs)])
		out.append({"k": "xfloor", "f": t, "x": 0, "y": 0, "r": ";".join(parts), "ph": 0})
	return out


static func _rebuild() -> void:
	_dirty = false
	_tiles = {}
	var subs := {}   # mỗi ô cuội = 4 mảnh 16px (viền tính trên mảnh)
	for c in cells:
		var t: String = cells[c]
		if t == COBBLE:
			var bx: int = c.x * 2
			var by: int = c.y * 2
			for oy in range(2):
				for ox in range(2):
					subs[Vector2i(bx + ox, by + oy)] = true
		else:
			if not _tiles.has(t):
				_tiles[t] = []
			_tiles[t].append(c)
	_cobble = []
	var seen := {}
	for q in subs.keys():
		for ddy in [-1, 0, 1]:
			for ddx in [-1, 0, 1]:
				var p := Vector2i(q.x + ddx, q.y + ddy)
				if seen.has(p):
					continue
				seen[p] = true
				var idx: int = MapArtPC._idx(subs, p.x, p.y)
				if idx != 0:
					_cobble.append([p.x, p.y, idx])
	# chia khối theo ô (sx>>1, sy>>1) để draw() chỉ duyệt khối nằm trong khung nhìn
	_cobble_ch = {}
	for e in _cobble:
		var ck := Vector2i((int(e[0]) >> 1) >> 3, (int(e[1]) >> 1) >> 3)
		if not _cobble_ch.has(ck):
			_cobble_ch[ck] = []
		_cobble_ch[ck].append(e)
	_tiles_ch = {}
	for key in _tiles:
		var by_ck := {}
		for c in _tiles[key]:
			var ck := Vector2i(c.x >> 3, c.y >> 3)
			if not by_ck.has(ck):
				by_ck[ck] = []
			by_ck[ck].append(c)
		_tiles_ch[key] = by_ck


## Vẽ lớp nền cho dải ô nhìn thấy vr. base = vị trí màn hình của ô (0,0); tile = cạnh 1 ô.
static func draw(ci: CanvasItem, vr: Rect2i, base: Vector2, tile: float) -> void:
	if cells.is_empty():
		return
	if _dirty:
		_rebuild()
	var c0 := Vector2i((vr.position.x - 1) >> 3, (vr.position.y - 1) >> 3)   # khối đầu/cuối cần duyệt (dư 1 ô như cũ)
	var c1 := Vector2i((vr.end.x + 1) >> 3, (vr.end.y + 1) >> 3)
	for key in _tiles_ch:   # ô nền ảnh riêng
		var tex: Texture2D = MapArt.tex(String(key))
		if tex == null:
			continue
		var by_ck: Dictionary = _tiles_ch[key]
		for cy in range(c0.y, c1.y + 1):
			for cx in range(c0.x, c1.x + 1):
				var lst = by_ck.get(Vector2i(cx, cy))
				if lst == null:
					continue
				for c in lst:
					if c.x < vr.position.x - 1 or c.x > vr.end.x or c.y < vr.position.y - 1 or c.y > vr.end.y:
						continue
					ci.draw_texture_rect(tex, Rect2(base + Vector2(float(c.x), float(c.y)) * tile, Vector2(tile, tile)), false)
	if _cobble.is_empty():
		return
	var ctex: Texture2D = MapArt.tex(MapArtPC._cobble_atlas())
	if ctex == null:
		return
	var half := Vector2(tile / 2.0, tile / 2.0)
	var spad := Vector2.ZERO if is_equal_approx(tile, 32.0) else Vector2(0.5, 0.5)
	var sub: int = MapArtPC.SUB
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var lst = _cobble_ch.get(Vector2i(cx, cy))
			if lst == null:
				continue
			for e in lst:
				var sx: int = e[0]
				var sy: int = e[1]
				var idx: int = e[2]
				var tx := sx >> 1
				var ty := sy >> 1
				if tx < vr.position.x - 1 or tx > vr.end.x or ty < vr.position.y - 1 or ty > vr.end.y:
					continue
				var v := (sx & 1) + 2 * (sy & 1)
				var src := Rect2(float((idx % 32) * sub), float(v * 256 + (idx / 32) * sub), sub, sub)
				ci.draw_texture_rect_region(ctex, Rect2(base + Vector2(float(sx), float(sy)) * half, half + spad), src, Color.WHITE)
