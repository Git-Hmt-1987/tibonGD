class_name RunPill
extends PanelContainer
## Nhãn "Run ●" thay nút icon Đuổi theo: bấm bật/tắt, đèn cam = bật. API giống Button (button_pressed, set_pressed_no_signal, toggled).
## Nhãn "Auto ● ON ⚙" (thay nút icon AUTO + ô Cấu hình Auto trong dock):
##  - bấm vào chữ Auto / chấm tròn = bật/tắt AUTO (chấm cam sáng = bật, xám = tắt)
##  - bấm bánh răng = mở Cấu hình Auto.
## API giống Button để code cũ dùng nguyên: `button_pressed`, `set_pressed_no_signal()`, `_apply_tex_tint()`, signal `toggled`.

signal toggled(on: bool)

const ON_COL := Color("#f4a02e")
const OFF_COL := Color("#4b4137")

var button_pressed := false : set = _set_pressed
var _lab: Label
var _dot: Control

func _init() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.105, 0.085, 0.94)
	sb.set_corner_radius_all(15)
	sb.set_border_width_all(2)
	sb.border_color = Color("#a98650")
	sb.content_margin_left = 10
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	add_theme_stylebox_override("panel", sb)
	UiKit.block_world(self)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	add_child(h)
	var hit := HBoxContainer.new()   # vùng bấm bật/tắt
	hit.add_theme_constant_override("separation", 6)
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = "Đuổi theo target: BẬT = đuổi + đánh · TẮT = đứng im, chỉ đánh khi trong tầm (F)"
	hit.gui_input.connect(_on_hit)
	h.add_child(hit)
	_lab = UiKit.lab_raw("Run", 13, Color("#efe4cc"))
	_lab.add_theme_font_override("font", UiKit.bold_font())
	_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.add_child(_lab)
	_dot = Control.new()
	_dot.custom_minimum_size = Vector2(16, 16)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(_draw_dot)
	hit.add_child(_dot)

func _on_hit(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		button_pressed = not button_pressed
		accept_event()

var _mute := false

func _set_pressed(on: bool) -> void:
	if button_pressed == on:
		return
	button_pressed = on
	_apply_tex_tint()
	if not _mute:
		toggled.emit(on)

func set_pressed_no_signal(on: bool) -> void:
	_mute = true
	button_pressed = on
	_mute = false
	_apply_tex_tint()

func _apply_tex_tint() -> void:
	if _lab == null:
		return
	_lab.add_theme_color_override("font_color", Color("#fff1d0") if button_pressed else Color("#b9ad98"))
	_dot.queue_redraw()

func _draw_dot() -> void:
	var c := _dot.size / 2.0
	if button_pressed:
		_dot.draw_circle(c, 8.0, Color(ON_COL.r, ON_COL.g, ON_COL.b, 0.28))
		_dot.draw_circle(c, 5.5, ON_COL)
		_dot.draw_circle(c - Vector2(1.5, 1.5), 2.0, Color(1, 0.93, 0.7, 0.9))
	else:
		_dot.draw_circle(c, 5.5, OFF_COL)
		_dot.draw_arc(c, 5.5, 0.0, TAU, 20, Color("#7a6648"), 1.0)
