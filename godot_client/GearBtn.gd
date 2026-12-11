class_name GearBtn
extends Button
## Nút bánh răng tròn (nền tối, viền đồng) dùng cho "cài đặt": cạnh nhãn Auto, header panel Skills...
## Chỉ lo hình; ai dùng tự nối signal `pressed`.

const BG := Color(0.1, 0.085, 0.07, 0.96)
const BG_HOVER := Color(0.24, 0.19, 0.13, 0.98)
const BORDER := Color("#a98650")

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(22, 22)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BG_HOVER if st == "hover" or st == "hover_pressed" else BG
		sb.set_corner_radius_all(99)
		sb.set_border_width_all(1)
		sb.border_color = BORDER
		sb.set_content_margin_all(0)
		add_theme_stylebox_override(st, sb)

func _draw() -> void:
	DockIcons.draw(self, "autocfg", size / 2.0, minf(size.x, size.y) * 0.36)
