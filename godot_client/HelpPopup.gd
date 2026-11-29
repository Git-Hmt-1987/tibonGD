class_name HelpPopup
extends RefCounted
## Khung "Hướng dẫn / luật và cách chơi" DÙNG CHUNG cho các panel (Hunting, Bestiary, Mini Boss...), cùng phong cách các panel khác:
## header xanh + nút X đỏ, thân là thẻ sáng cuộn được, nút "Đã hiểu" cuối khung. Bo góc nhỏ (5px), viền mảnh (2px).
## Nút "?" tròn cạnh nút X trong header: head.add_child(HelpPopup.help_button(show_help))
## Dùng: HelpPopup.open(self, "Tiêu đề", HELP_BB)   (host = panel gọi, khung nằm cùng cha với panel, hiện trên mọi panel)
## Host nằm trong container (vd panel Trạng thái trong cột trái): HelpPopup.open(host, "Tiêu đề", BB, ui_full_screen_node)
## Nội dung là BBCode. Dòng nào chỉ gồm "[b]...[/b]" sẽ thành tiêu đề mục (chữ xanh, to hơn).

const W := 640.0
const H := 560.0
const TEXT_COL := Color("#2b2a33")
const NAME := "HelpPopupLayer"


static func open(host: Node, title: String, bbcode: String, layer_parent: Node = null) -> void:
	# layer_parent: node phủ cả màn hình để gắn khung vào. Bỏ trống = cha của host (đúng với các panel con trực tiếp của TibiaUI).
	# Host nằm trong container (VBox cột trái...) thì PHẢI truyền layer_parent, nếu không khung bị container ép nhỏ -> chữ rỗng.
	var parent: Node = layer_parent if layer_parent != null else (host.get_parent() if host.get_parent() != null else host.get_tree().root)
	var old := parent.get_node_or_null(NAME)
	if old != null:
		old.queue_free()
	# nền mờ + chặn chuột xuống map; bấm ra ngoài khung = đóng
	var layer := Control.new()
	layer.name = NAME
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 200
	UiKit.block_world(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var close := func(): layer.queue_free()
	layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			var box: Control = layer.get_node("Box")
			if not box.get_global_rect().has_point(ev.global_position):
				close.call())
	# khung
	var pc := UiKit.panel()
	pc.name = "Box"
	layer.add_child(pc)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	pc.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	var t := UiKit.title(title, 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(close)
	head.add_child(cb)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_color_override("default_color", TEXT_COL)
	rt.add_theme_font_size_override("normal_font_size", 14)
	rt.add_theme_font_size_override("bold_font_size", 15)
	rt.add_theme_font_override("bold_font", UiKit.bold_font())
	rt.add_theme_constant_override("line_separation", 3)
	rt.text = _style(bbcode)
	sc.add_child(rt)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(foot)
	var ok := RowKit.act_btn("Đã hiểu", true, 130, "primary", 34)
	ok.pressed.connect(close)
	foot.add_child(ok)
	parent.add_child(layer)
	var fit := func():
		var vp := layer.size if layer.size.x > 0.0 else layer.get_viewport_rect().size
		var sz := Vector2(minf(W, vp.x - 16.0), minf(H, vp.y - 16.0))
		pc.custom_minimum_size = sz
		pc.size = sz
		pc.position = ((vp - sz) / 2.0).floor()
	layer.resized.connect(fit)
	fit.call()
	fit.call_deferred()


## Tiêu đề mục: dòng chỉ có [b]...[/b] -> chữ xanh đậm to hơn; phần còn lại giữ nguyên.
static func _style(bb: String) -> String:
	var col := UiTheme.accent_dark().to_html(false)
	var out: PackedStringArray = []
	for line in bb.strip_edges().split("\n"):
		var s := line.strip_edges()
		if s.begins_with("[b]") and s.ends_with("[/b]") and s.count("[b]") == 1:
			out.append("[color=#%s][font_size=16][b]%s[/b][/font_size][/color]" % [col, s.substr(3, s.length() - 7)])
		else:
			out.append(line)
	return "\n".join(out)


## Nút "?" tròn nhỏ đặt cạnh nút đóng X (trong header panel). Không chữ "Hướng dẫn".
static func help_button(on_press: Callable) -> Button:
	var b := Button.new()
	b.text = "?"
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Hướng dẫn"
	b.pressed.connect(on_press)
	_round_style(b)
	# UiKit.head_sep tô lại mọi nút trong header (kiểu chip) ở cuối frame -> áp lại kiểu tròn sau đó
	b.tree_entered.connect(func():
		await b.get_tree().process_frame
		if is_instance_valid(b):
			_round_style(b))
	return b


static func _round_style(b: Button) -> void:
	var acc := UiTheme.accent_dark()
	var mk := func(bg: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.set_corner_radius_all(99)
		sb.set_border_width_all(2)
		sb.border_color = acc
		sb.set_content_margin_all(0)
		return sb
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, mk.call(Color(1, 1, 1, 0.95)))
	for st in ["hover", "hover_pressed"]:
		b.add_theme_stylebox_override(st, mk.call(Color(0.86, 0.92, 1.0)))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.78, 0.86, 1.0)))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cn, acc)
	b.add_theme_font_override("font", UiKit.bold_font())
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size = Vector2(22, 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER