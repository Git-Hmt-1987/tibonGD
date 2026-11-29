class_name VfxCast
extends Node2D
## Hiệu ứng "đang cast" (spell có thời gian cast): do VfxBridge.on_cast_start tạo, on_cast_end kết thúc.
##  - mode "caster": vòng tích lực xoay + thanh tiến độ trên đầu người cast (bám theo người cast)
##  - mode "tiles" : ô cảnh báo vùng sẽ bị ảnh hưởng (đậm dần theo tiến độ)
## Chỉ vẽ bằng hàm _draw (không cần ảnh). Quá thời gian cast + 2 giây mà chưa nhận cast_end thì tự biến mất.

const COLORS := {
	"fire": Color(1.0, 0.5, 0.15), "ice": Color(0.55, 0.85, 1.0), "energy": Color(0.55, 0.75, 1.0),
	"earth": Color(0.55, 0.85, 0.35), "holy": Color(1.0, 0.92, 0.55), "death": Color(0.75, 0.45, 0.95),
	"physical": Color(1.0, 0.85, 0.5),
}
const FADE_S := 0.22
const HALF := 30.0                 # nửa cạnh ô cảnh báo (px thiết kế; ô = 64)

var mode := "caster"
var caster_id := ""
var ms := 1000
var color := Color(1.0, 0.9, 0.6)
var cells: Array = []              # tâm các ô (tọa độ lớp), chỉ mode "tiles"
var has_rune := false             # true: đã có vòng rune sprite dưới chân -> không vẽ vòng/hạt tay (vẫn giữ cung tiến độ + thanh)
var bridge: Node = null            # VfxBridge
var _t := 0.0
var _fade := -1.0                  # >= 0: đang mờ dần
var _ok := false


static func color_for(el: String) -> Color:
	return COLORS.get(el, Color(1.0, 0.9, 0.6))


func setup(p_mode: String, p_id: String, p_ms: int, p_color: Color, p_bridge: Node, p_cells: Array) -> void:
	mode = p_mode
	caster_id = p_id
	ms = maxi(1, p_ms)
	color = p_color
	bridge = p_bridge
	cells = p_cells
	z_index = 50 if mode == "caster" else 5


func finish(ok: bool) -> void:
	if _fade < 0.0:
		_fade = 0.0
		_ok = ok


func _process(dt: float) -> void:
	_t += dt
	if _fade >= 0.0:
		_fade += dt
		if _fade >= FADE_S:
			queue_free()
			return
		modulate.a = 1.0 - _fade / FADE_S
	elif _t > float(ms) / 1000.0 + 2.0:
		queue_free()
		return
	if mode == "caster" and bridge != null and is_instance_valid(bridge):
		position = bridge.caster_pos(caster_id, position)
	queue_redraw()


func _progress() -> float:
	return clampf(_t / (float(ms) / 1000.0), 0.0, 1.0)


func _draw() -> void:
	var p := 1.0 if _fade >= 0.0 and _ok else _progress()
	if mode == "tiles":
		_draw_tiles(p)
	else:
		_draw_caster(p)


func _draw_tiles(p: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 7.0)
	var fill := Color(color, 0.05 + 0.13 * p + 0.03 * pulse)
	var edge := Color(color, 0.25 + 0.35 * p)
	for c in cells:
		var r := Rect2(c - Vector2(HALF, HALF), Vector2(HALF * 2.0, HALF * 2.0))
		draw_rect(r, fill, true)
		draw_rect(r, edge, false, 1.5)


func _draw_caster(p: float) -> void:
	var r := 30.0 + 3.0 * sin(_t * 6.0)
	# vòng tích lực + các vạch xoay
	if not has_rune:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, 0.45), 2.0)
		for i in 6:
			var a := _t * 2.2 + float(i) * TAU / 6.0
			draw_line(Vector2.from_angle(a) * (r - 7.0), Vector2.from_angle(a) * (r + 2.0), Color(color, 0.8), 2.0)
	# cung tiến độ
	draw_arc(Vector2.ZERO, r + 7.0, -PI / 2.0, -PI / 2.0 + TAU * p, 48, Color(color, 0.95), 3.0)
	# hạt bị hút vào tâm
	if not has_rune:
		for i in 8:
			var f := fposmod(_t * 1.3 + float(i) / 8.0, 1.0)
			var rad := lerpf(62.0, 6.0, f)
			draw_circle(Vector2.from_angle(_t * 3.0 + float(i) * 0.785) * rad, 2.0, Color(color, 0.25 + 0.6 * f))
	# thanh tiến độ phía trên đầu
	var bar := Rect2(Vector2(-24.0, -54.0), Vector2(48.0, 6.0))
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.6), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * p, bar.size.y)), Color(color, 0.95), true)
	draw_rect(bar, Color(1.0, 1.0, 1.0, 0.55), false, 1.0)
	# cast xong: vòng sáng nở ra
	if _fade >= 0.0 and _ok:
		var f2 := _fade / FADE_S
		draw_arc(Vector2.ZERO, lerpf(r, r * 2.6, f2), 0.0, TAU, 48, Color(color, 0.9 * (1.0 - f2)), 3.0)
