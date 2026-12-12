class_name FightPill
extends PanelContainer
## Nhãn chế độ đánh "Atk ● Bal ● Def ●" — cùng kiểu với nhãn Auto: mỗi mục có đèn sáng (cam) / tối, bấm để chọn (chỉ 1 mục sáng).

signal selected(mode: String)

const ON_COL := Color("#f4a02e")
const OFF_COL := Color("#4b4137")
const MODES := [
	["attack", "Atk", "Attack (dmg 100%, def 50%)"],
	["balanced", "Bal", "Balance (dmg 75%, def 75%)"],
	["defense", "Def", "Defense (dmg 50%, def 100%)"],
]

var mode := "attack"
var _labs := {}
var _dots := {}

func _init() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.105, 0.085, 0.94)
	sb.set_corner_radius_all(15)
	sb.set_border_width_all(2)
	sb.border_color = Color("#a98650")
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	add_theme_stylebox_override("panel", sb)
	UiKit.block_world(self)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	add_child(h)
	for m in MODES:
		var id: String = m[0]
		var seg := HBoxContainer.new()
		seg.add_theme_constant_override("separation", 4)
		seg.mouse_filter = Control.MOUSE_FILTER_STOP
		seg.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		seg.tooltip_text = m[2]
		seg.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				selected.emit(id)
				accept_event())
		h.add_child(seg)
		var l := UiKit.lab_raw(m[1], 13, Color("#efe4cc"))
		l.add_theme_font_override("font", UiKit.bold_font())
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.add_child(l)
		var d := Control.new()
		d.custom_minimum_size = Vector2(16, 16)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.draw.connect(_draw_dot.bind(d, id))
		seg.add_child(d)
		_labs[id] = l
		_dots[id] = d
	set_mode(mode)

func set_mode(m: String) -> void:
	mode = m
	for id in _labs:
		(_labs[id] as Label).add_theme_color_override("font_color", Color("#fff1d0") if id == m else Color("#b9ad98"))
		(_dots[id] as Control).queue_redraw()

func _draw_dot(d: Control, id: String) -> void:
	var c := d.size / 2.0
	if id == mode:
		d.draw_circle(c, 8.0, Color(ON_COL.r, ON_COL.g, ON_COL.b, 0.28))
		d.draw_circle(c, 5.5, ON_COL)
		d.draw_circle(c - Vector2(1.5, 1.5), 2.0, Color(1, 0.93, 0.7, 0.9))
	else:
		d.draw_circle(c, 5.5, OFF_COL)
		d.draw_arc(c, 5.5, 0.0, TAU, 20, Color("#7a6648"), 1.0)
