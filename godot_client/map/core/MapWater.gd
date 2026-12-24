class_name MapWater
## Ô nước lội được: hiệu ứng mặt nước + phần nước che chân. Mỗi đoạn là [y, x_đầu, x_cuối].
const DATA := {
	"map_moi_test": [[6,12,13], [6,15,15], [6,27,30], [7,12,16], [7,26,31], [8,11,16], [8,26,31], [9,10,14], [9,28,31], [9,33,33], [10,10,13], [10,29,33], [11,10,13], [11,30,32], [19,12,13], [19,29,32], [20,11,14], [20,29,32], [21,11,15], [21,27,32], [22,11,17], [22,26,32], [23,12,17], [23,26,30], [24,14,16], [24,26,29]],
}

static var _cache := {}

static func cells(map_id: String) -> Dictionary:
	if not _cache.has(map_id):
		var d := {}
		for r in DATA.get(map_id, []):
			for x in range(r[1], r[2] + 1):
				d[Vector2i(x, r[0])] = true
		_cache[map_id] = d
	return _cache[map_id]

## Vệt sáng trôi trên mặt nước. origin = toạ độ màn hình của ô (0,0).
static func draw_surface(ci: CanvasItem, map_id: String, t: float, origin: Vector2, tile: float, view: Rect2i) -> void:
	for c in cells(map_id):
		if not view.has_point(c):
			continue
		var seed_v: int = (c.x * 73 + c.y * 131) % 97
		var u := fposmod(t * 0.45 + seed_v / 97.0, 1.0)
		var a := sin(u * PI) * 0.45
		var p := origin + Vector2(c) * tile + Vector2(4.0 + u * 8.0, 6.0 + float(seed_v % 20))
		ci.draw_line(p, p + Vector2(10, 0), Color(0.85, 0.97, 1.0, a), 2.0)

## Vẽ SAU nhân vật: lớp nước che chân + vòng gợn.
static func draw_over(ci: CanvasItem, p: Vector2, tile: float, t: float, moving: bool) -> void:
	var c := p + Vector2(tile * 0.5, tile * 0.95)
	var half := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		half.append(c + Vector2(cos(a) * tile * 0.45, sin(a) * tile * 0.28 - tile * 0.08))
	ci.draw_colored_polygon(half, Color(0.29, 0.56, 0.62, 0.85))
	var speed := 2.2 if moving else 0.8
	for k in 2:
		var u := fposmod(t * speed + k * 0.5, 1.0)
		var rad := tile * (0.3 + u * 0.35)
		var ring := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			ring.append(c + Vector2(cos(a) * rad, sin(a) * rad * 0.35 - tile * 0.08))
		ci.draw_polyline(ring, Color(0.85, 0.97, 1.0, 0.6 * (1.0 - u)), 1.5)
