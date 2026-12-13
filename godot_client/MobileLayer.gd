class_name MobileLayer
extends CanvasLayer
## Lớp điều khiển cảm ứng (chỉ tạo khi Mobile.is_mobile()): cần điều khiển, nút Phóng to / Thu nhỏ / Toàn màn hình,
## tự phóng giao diện cho vừa ngón tay, nhắc xoay ngang khi đang cầm dọc, chạm thêm 1 ngón khi đang giữ cần.

var main: Node
var pad: TouchPad
var _hint: ColorRect
var _bar: HBoxContainer
var _last_win := Vector2i.ZERO
var _dismissed := false   # người chơi chạm bỏ qua nhắc xoay (đến khi xoay máy lần nữa)

func setup(m: Node) -> void:
	main = m
	layer = 20
	pad = TouchPad.new()
	pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pad.offset_left = 22
	pad.offset_right = 22 + pad.size.x
	pad.offset_bottom = -(168 + 14 + 40)   # nằm TRÊN khung chat + hàng Food/Capacity (không che chat)
	pad.offset_top = pad.offset_bottom - pad.size.y
	pad.dir_changed.connect(func(d: Vector2i): main.touch_dir = d)
	add_child(pad)
	# cụm nút nhỏ: zoom + / - / toàn màn hình (đặt trái ô Gold, trên cùng)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 6)
	_bar.anchor_left = 1.0
	_bar.anchor_right = 1.0
	_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bar.offset_right = -(228 + 8 + 6 + 140 + 8)
	_bar.offset_top = 8
	add_child(_bar)
	_bar.add_child(_btn("+", func(): main.world.zoom_step(1)))
	_bar.add_child(_btn("-", func(): main.world.zoom_step(-1)))
	_bar.add_child(_btn("FS", _toggle_fullscreen))
	UiKit.block_world(_bar)
	# nhắc xoay ngang
	_hint = ColorRect.new()
	_hint.color = Color(0.05, 0.04, 0.035, 0.96)
	_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := Label.new()
	l.text = "Xoay ngang điện thoại để chơi\n(chạm để bỏ qua)"
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color("#efe4cc"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint.add_child(l)
	_hint.visible = false
	_hint.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_dismissed = true
			_hint.visible = false)
	add_child(_hint)
	var win := main.get_window()
	win.size_changed.connect(_refit)
	_refit()
	main.ui.set_chat_collapsed(true)   # chat gọn (màn hình nhỏ); bấm ▴ để mở rộng + gõ

func _process(_dt: float) -> void:
	var login = main.get("login_screen")
	var in_game: bool = login == null or not (login as LoginScreen).is_open()
	pad.visible = in_game
	_bar.visible = in_game
	# Safari/Chrome iOS đôi khi KHÔNG báo size_changed khi xoay máy -> kiểm tra kích thước mỗi khung hình
	var ws := DisplayServer.window_get_size()
	if ws != _last_win:
		_last_win = ws
		_dismissed = false
		_refit()

## Phóng giao diện theo kích thước thật; hiện nhắc khi màn hình dọc.
func _refit() -> void:
	var win := main.get_window()
	var s := Mobile.ui_scale()
	if not is_equal_approx(win.content_scale_factor, s):
		win.content_scale_factor = s
	var ps := DisplayServer.window_get_size()
	_hint.visible = ps.y > ps.x and not _dismissed

func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if OS.has_feature("web") and not full:   # Android Chrome: khoá xoay ngang khi đã toàn màn hình
		JavaScriptBridge.eval("try{screen.orientation.lock('landscape').catch(function(){})}catch(e){}")

func _btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 38)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_font_override("font", UiKit.bold_font())
	b.add_theme_color_override("font_color", Color("#efe4cc"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.105, 0.085, 0.9) if st != "pressed" else Color(0.4, 0.3, 0.17, 0.95)
		sb.set_corner_radius_all(15)
		sb.set_border_width_all(2)
		sb.border_color = Color("#a98650")
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	return b

## Đang giữ cần mà chạm thêm 1 ngón: Godot chỉ giả lập chuột từ ngón ĐẦU, nên tự phát cú click cho ngón thứ hai.
func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed and pad.is_active() and ev.index != pad.finger and not pad._hit(ev.position):
		var wp: Vector2 = get_viewport().get_final_transform() * ev.position   # toạ độ cửa sổ (đã gồm hệ số phóng)
		var mb := InputEventMouseButton.new()
		mb.position = wp
		mb.global_position = wp
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT
		mb.pressed = true
		Input.parse_input_event(mb)
		var up := mb.duplicate() as InputEventMouseButton
		up.pressed = false
		up.button_mask = 0
		Input.parse_input_event(up)
