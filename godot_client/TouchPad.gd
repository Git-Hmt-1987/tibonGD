class_name TouchPad
extends Control
## Cần điều khiển ảo 8 hướng (thay phím mũi tên/WASD trên điện thoại). Chạm + kéo trong vòng tròn; nhả = dừng.
## Tự theo dõi ngón tay riêng (ScreenTouch/ScreenDrag) nên vừa giữ cần vừa chạm nơi khác trên màn hình được.

signal dir_changed(d: Vector2i)

const R := 62.0        # bán kính vòng ngoài (px giao diện)
const KNOB_R := 25.0
const DEAD := 0.30     # vùng chết (tỉ lệ bán kính)
const DIRS := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]

var dir := Vector2i.ZERO
var finger := -1
var _knob := Vector2.ZERO

func _init() -> void:
	custom_minimum_size = Vector2(R * 2.0 + 8.0, R * 2.0 + 8.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.block_world(self)

func is_active() -> bool:
	return finger != -1

func _centre() -> Vector2:
	return get_global_rect().get_center()

func _hit(p: Vector2) -> bool:
	return p.distance_to(_centre()) <= R * 1.35

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and finger == -1 and _hit(ev.position):
			finger = ev.index
			_update(ev.position)
			get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == finger:
			_release()
	elif ev is InputEventScreenDrag:
		if ev.index == finger:
			_update(ev.position)
	elif not DisplayServer.is_touchscreen_available():   # thử bằng chuột trên máy tính (điện thoại thật: bỏ qua chuột giả lập từ cảm ứng)
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and finger == -1 and _hit(ev.position):
				finger = -2
				_update(ev.position)
			elif not ev.pressed and finger == -2:
				_release()
		elif ev is InputEventMouseMotion and finger == -2:
			_update(ev.position)

func _update(p: Vector2) -> void:
	var v := p - _centre()
	var l := v.length()
	_knob = v if l <= R else v / l * R
	var d := Vector2i.ZERO
	if l / R >= DEAD:
		var sector := int(roundf(atan2(v.y, v.x) / (PI / 4.0))) & 7
		d = DIRS[sector]
	_set_dir(d)
	queue_redraw()

func _release() -> void:
	finger = -1
	_knob = Vector2.ZERO
	_set_dir(Vector2i.ZERO)
	queue_redraw()

func _set_dir(d: Vector2i) -> void:
	if d != dir:
		dir = d
		dir_changed.emit(d)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and finger != -1:
		_release()

func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, R, Color(0.1, 0.085, 0.07, 0.38))
	draw_arc(c, R, 0.0, TAU, 48, Color(0.66, 0.53, 0.31, 0.75), 2.0)
	for i in 8:   # vạch chỉ 8 hướng
		var a := float(i) * PI / 4.0
		draw_line(c + Vector2.from_angle(a) * (R * 0.74), c + Vector2.from_angle(a) * (R - 5.0), Color(0.9, 0.8, 0.6, 0.22), 2.0)
	var k := c + _knob
	draw_circle(k, KNOB_R, Color(0.45, 0.35, 0.2, 0.9 if finger != -1 else 0.6))
	draw_arc(k, KNOB_R, 0.0, TAU, 32, Color(0.95, 0.85, 0.6, 0.9), 2.0)
	draw_circle(k - Vector2(5, 5), 6.0, Color(1, 0.95, 0.8, 0.25))
