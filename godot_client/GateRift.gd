class_name GateRift
extends RefCounted
## Cổng dungeon giữa map = VẾT NỨT / HỐ SÂU vẽ bằng code (không cần ảnh): miệng hố ghồ ghề, lõi tối phát sáng nhấp nháy,
## vết nứt tỏa ra, hạt (bụi/tia lửa/bào tử/sương) bay lên. Màu theo kiểu dungeon (kit) của map đích. Lối ra (trong dungeon) = cột sáng.
## Server gửi gates[i].fx = "rift:<kit>" (cổng vào dungeon) hoặc "exit" (cổng ra khỏi dungeon). WorldView gọi draw() mỗi frame.

const SCALE_X := 1.8   # bán kính ngang miệng hố, tính theo ô (miệng rộng ~3.6 ô)
const SCALE_Y := 1.15   # bán kính dọc (~2 ô)
## kit -> [màu viền đá, màu phát sáng, màu hạt, kiểu hạt]  (kiểu: dust / spark / spore / mist)
const KITS := {
	"stonewall":     [Color(0.36, 0.33, 0.30), Color(0.95, 0.78, 0.45), Color(0.85, 0.78, 0.65), "dust"],
	"dungeon":       [Color(0.24, 0.21, 0.31), Color(0.62, 0.42, 0.98), Color(0.78, 0.65, 1.00), "spore"],
	"dungeon_crypt": [Color(0.20, 0.26, 0.23), Color(0.38, 0.95, 0.55), Color(0.65, 1.00, 0.72), "spore"],
	"dungeon_ember": [Color(0.27, 0.17, 0.15), Color(1.00, 0.52, 0.20), Color(1.00, 0.70, 0.30), "spark"],
	"lavawall":      [Color(0.18, 0.09, 0.07), Color(1.00, 0.36, 0.10), Color(1.00, 0.62, 0.20), "spark"],
	"icewall":       [Color(0.45, 0.58, 0.72), Color(0.55, 0.88, 1.00), Color(0.85, 0.95, 1.00), "mist"],
	"swamp":         [Color(0.20, 0.27, 0.18), Color(0.55, 0.85, 0.35), Color(0.75, 0.95, 0.55), "spore"],
	"savanna":       [Color(0.40, 0.30, 0.14), Color(1.00, 0.78, 0.30), Color(1.00, 0.90, 0.55), "dust"],
	"lizard":        [Color(0.45, 0.36, 0.22), Color(1.00, 0.62, 0.25), Color(1.00, 0.82, 0.50), "dust"],
	"factory":       [Color(0.20, 0.22, 0.28), Color(1.00, 0.55, 0.15), Color(1.00, 0.75, 0.35), "spark"],
	"coast":         [Color(0.30, 0.45, 0.50), Color(0.45, 0.90, 1.00), Color(0.85, 1.00, 1.00), "mist"],
	"mushroom":      [Color(0.20, 0.10, 0.26), Color(0.85, 0.40, 1.00), Color(0.95, 0.70, 1.00), "spore"],
}
const EXIT_COL := Color(1.0, 0.92, 0.62)


static func _rnd(seed: int, i: int) -> float:
	var v := sin(float(seed) * 12.9898 + float(i) * 78.233) * 43758.5453
	return v - floor(v)


## Đa giác ghồ ghề quanh tâm: n đỉnh, bán kính (rx, ry) nhân hệ số, jag = độ gồ ghề 0..1.
static func _blob(seed: int, n: int, rx: float, ry: float, jag: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var k := 1.0 - jag * _rnd(seed, i) * 0.55
		pts.append(Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return pts


static func _shift(p: PackedVector2Array, c: Vector2, s := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(c + v * s)
	return out


## ci: CanvasItem đang vẽ; tl: góc trên-trái ô cổng (toạ độ màn hình); tile: cạnh 1 ô (px); fx: "rift:<kit>" | "exit"; t: giây; seed: số cố định theo ô.
static func draw(ci: CanvasItem, tl: Vector2, tile: float, fx: String, t: float, seed: int) -> void:
	var c := tl + Vector2(tile, tile) * 0.5
	if fx == "exit":
		_draw_exit(ci, c, tile, t, seed)
		return
	var kit := fx.substr(5) if fx.begins_with("rift:") else "dungeon"
	var def: Array = KITS.get(kit, KITS["dungeon"])
	var rim: Color = def[0]
	var glow: Color = def[1]
	var mote: Color = def[2]
	var style: String = def[3]
	var rx := tile * SCALE_X
	var ry := tile * SCALE_Y
	var pulse := 0.5 + 0.5 * sin(t * 2.2 + float(seed % 17))
	var base := _blob(seed, 14, rx, ry, 0.9)
	# bóng đổ + vệt đất bị nứt quanh miệng hố
	ci.draw_colored_polygon(_shift(base, c + Vector2(0, tile * 0.08), 1.28), Color(0, 0, 0, 0.28))
	# viền đá sáng hơn một chút
	ci.draw_colored_polygon(_shift(base, c, 1.08), rim.lightened(0.18))
	ci.draw_colored_polygon(_shift(base, c, 1.0), rim.darkened(0.25))
	# vết nứt tỏa ra từ miệng hố
	for k in 8:
		var a := TAU * (float(k) + _rnd(seed, 40 + k) * 0.6) / 8.0
		var d := Vector2(cos(a), sin(a) * 0.72)
		var p0 := c + Vector2(d.x * rx, d.y * ry) * 0.95
		var pts := PackedVector2Array([p0])
		var cur := p0
		var segs := 3 + int(_rnd(seed, 60 + k) * 2.0)
		for s in segs:
			var jit := Vector2(_rnd(seed, 80 + k * 7 + s) - 0.5, _rnd(seed, 120 + k * 7 + s) - 0.5) * tile * 0.35
			cur += d * tile * (0.15 + 0.09 * _rnd(seed, 160 + k)) + jit
			pts.append(cur)
		ci.draw_polyline(pts, Color(0.03, 0.02, 0.03, 0.9), maxf(2.0, tile * 0.07))
		ci.draw_polyline(pts, Color(glow.r, glow.g, glow.b, 0.22 + 0.25 * pulse), maxf(1.0, tile * 0.025))
	# thành hố tối dần xuống lõi, lõi phát sáng nhấp nháy
	ci.draw_colored_polygon(_shift(base, c, 0.84), rim.darkened(0.55))
	ci.draw_colored_polygon(_shift(base, c + Vector2(0, tile * 0.04), 0.68), Color(0.02, 0.015, 0.03))
	for g in 4:
		var f := 0.52 - 0.11 * float(g)
		ci.draw_colored_polygon(_shift(base, c + Vector2(0, tile * 0.04), f), Color(glow.r, glow.g, glow.b, (0.10 + 0.10 * pulse) * (1.0 + 0.5 * float(g))))
	ci.draw_colored_polygon(_shift(base, c + Vector2(0, tile * 0.05), 0.18), Color(glow.r, glow.g, glow.b, 0.35 + 0.35 * pulse))
	# hạt bay lên từ miệng hố
	var n := 14
	for i in n:
		var ph := fmod(t * (0.35 + 0.25 * _rnd(seed, 200 + i)) + _rnd(seed, 230 + i), 1.0)
		var px := (_rnd(seed, 260 + i) - 0.5) * rx * 1.25 + sin(t * 1.6 + float(i)) * tile * 0.12
		var py := ry * 0.2 - ph * tile * (1.5 if style == "spark" else 1.1)
		var al := sin(ph * PI) * 0.85
		var pos := c + Vector2(px, py)
		match style:
			"mist":
				ci.draw_circle(pos, tile * (0.18 + 0.12 * ph), Color(mote.r, mote.g, mote.b, al * 0.22))
			"dust":
				ci.draw_circle(pos, tile * 0.035, Color(mote.r, mote.g, mote.b, al * 0.8))
			_:
				ci.draw_circle(pos, tile * 0.045, Color(mote.r, mote.g, mote.b, al))
				ci.draw_circle(pos, tile * 0.09, Color(glow.r, glow.g, glow.b, al * 0.25))


## Lối ra dungeon: vòng sáng nhạt + cột sáng bốc lên + mũi tên chỉ lên.
static func _draw_exit(ci: CanvasItem, c: Vector2, tile: float, t: float, seed: int) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 2.0 + float(seed % 13))
	var col := EXIT_COL
	var ring := _blob(seed, 20, tile * 1.1, tile * 0.7, 0.15)
	ci.draw_colored_polygon(_shift(ring, c, 1.0), Color(col.r, col.g, col.b, 0.14 + 0.10 * pulse))
	ci.draw_colored_polygon(_shift(ring, c, 0.7), Color(col.r, col.g, col.b, 0.18 + 0.12 * pulse))
	ci.draw_colored_polygon(_shift(ring, c, 0.38), Color(1, 1, 1, 0.30 + 0.25 * pulse))
	var h := tile * 2.6
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-tile * 0.5, 0), c + Vector2(tile * 0.5, 0), c + Vector2(tile * 0.22, -h), c + Vector2(-tile * 0.22, -h)]),
		Color(col.r, col.g, col.b, 0.10 + 0.07 * pulse))
	for k in 3:
		var ph := fmod(t * 0.6 + float(k) / 3.0, 1.0)
		var y := -ph * tile * 1.6
		var al := sin(ph * PI) * 0.8
		ci.draw_polyline(PackedVector2Array([c + Vector2(-tile * 0.28, y), c + Vector2(0, y - tile * 0.28), c + Vector2(tile * 0.28, y)]), Color(1, 1, 1, al), maxf(2.0, tile * 0.07))
	for i in 8:
		var ph := fmod(t * 0.4 + _rnd(seed, i) , 1.0)
		var pos := c + Vector2((_rnd(seed, 20 + i) - 0.5) * tile * 0.9, -ph * tile * 2.2)
		ci.draw_circle(pos, tile * 0.04, Color(col.r, col.g, col.b, sin(ph * PI) * 0.8))
