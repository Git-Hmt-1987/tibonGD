class_name AutoPill
extends PanelContainer
## Nhãn "Auto ● ON ⚙" (thay nút icon AUTO + ô Cấu hình Auto trong dock):
##  - bấm vào chữ Auto / chấm tròn = bật/tắt AUTO (chấm cam sáng = bật, xám = tắt)
##  - bấm bánh răng = mở Cấu hình Auto.
## API giống Button để code cũ dùng nguyên: `button_pressed`, `set_pressed_no_signal()`, `_apply_tex_tint()`, signal `toggled`.

signal toggled(on: bool)
signal settings_pressed

const ON_COL := Color("#f4a02e")
const OFF_COL := Color("#4b4137")

var button_pressed := false : set = _set_pressed
var _lab: Label
var _state: Label
var _dot: Control
var _hit: Control
var _gear: GearBtn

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
	hit.tooltip_text = "Bật/tắt Auto săn theo vùng (T)"
	hit.gui_input.connect(_on_hit)
	_hit = hit
	h.add_child(hit)
	_lab = UiKit.lab_raw("Auto", 13, Color("#efe4cc"))
	_lab.add_theme_font_override("font", UiKit.bold_font())
	_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.add_child(_lab)
	_dot = Control.new()
	_dot.custom_minimum_size = Vector2(16, 16)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(_draw_dot)
	hit.add_child(_dot)
	_state = UiKit.lab_raw("OFF", 11, Color(0.62, 0.57, 0.5))
	_state.add_theme_font_override("font", UiKit.bold_font())
	_state.custom_minimum_size = Vector2(26, 0)
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.add_child(_state)
	var g := GearBtn.new()
	g.tooltip_text = "Cấu hình Auto (Y)"
	g.pressed.connect(func(): settings_pressed.emit())
	_gear = g
	h.add_child(g)

## Dùng lại kiểu pill này cho nút khác (vd. "EXP ●" ở panel Party): đổi chữ/tooltip, bỏ bánh răng.
func configure(text: String, tip: String, with_gear := true) -> void:
	_lab.text = text
	_hit.tooltip_text = tip
	_gear.visible = with_gear
	var sb := get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null and not with_gear:
		sb.content_margin_left = 7   # gọn: vừa cột trái 240px cùng tiêu đề + gear + X
		sb.content_margin_right = 5
		_hit.add_theme_constant_override("separation", 4)
		_dot.custom_minimum_size = Vector2(14, 14)
		_state.custom_minimum_size = Vector2(22, 0)
		_lab.add_theme_font_size_override("font_size", 12)
		_state.add_theme_font_size_override("font_size", 10)

## Khóa/mở bấm (vd. thành viên party không được bật/tắt chia EXP; vẫn thấy đèn trạng thái).
func set_interactive(on: bool) -> void:
	_hit.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	modulate = Color(1, 1, 1, 1.0 if on else 0.75)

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
	_state.text = "ON" if button_pressed else "OFF"
	_state.add_theme_color_override("font_color", ON_COL if button_pressed else Color(0.62, 0.57, 0.5))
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
