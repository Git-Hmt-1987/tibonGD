class_name TrainSaver
extends CanvasLayer
## Chế độ TIẾT KIỆM PIN khi tập bù nhìn (offline training kiểu Tibia, tạm giữ nhân vật ONLINE).
## - Đang tập (server train_state on, saver=false): hiện nút "Tiết kiệm pin" ở giữa-trên màn hình.
## - Bấm nút -> gửi train_saver{on:true}; server trả train_state{saver:true,pool} -> màn hình tối, ẩn thế giới + UI, hạ FPS, hiện quỹ còn lại.
## - Bấm / phím bất kỳ trên màn tối = thoát và dừng tập (gửi train_stop). Mất kết nối / server dừng tập -> tự khôi phục.

signal saver_requested
signal stop_requested

const SAVER_FPS := 8
var world: CanvasItem
var ui: CanvasItem
var btn: Button
var overlay: ColorRect
var label: Label
var saver_on := false
var _end_s := 0.0
var _old_fps := 0
var _old_low := false
var _hid_world := false
var _hid_ui := false


func setup(world_in: CanvasItem, ui_in: CanvasItem) -> void:
	world = world_in
	ui = ui_in
	layer = 90
	btn = Button.new()
	btn.text = "Tiết kiệm pin"
	btn.visible = false
	btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)   # neo giữa-trên; offset đặt SAU (position tuyệt đối sẽ lệch ra ngoài màn hình)
	btn.offset_left = -62.0
	btn.offset_right = 62.0
	btn.offset_top = 70.0
	btn.offset_bottom = 102.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.12, 0.14, 0.92)
	sb.border_color = Color(0.85, 0.7, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	btn.add_theme_stylebox_override("normal", sb)
	var sh: StyleBoxFlat = sb.duplicate()
	sh.bg_color = Color(0.2, 0.2, 0.24, 0.95)
	btn.add_theme_stylebox_override("hover", sh)
	btn.add_theme_stylebox_override("pressed", sh)
	btn.pressed.connect(func(): saver_requested.emit())
	add_child(btn)
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 1)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	overlay.gui_input.connect(_overlay_input)
	add_child(overlay)
	label = Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.75, 0.75, 0.7))
	overlay.add_child(label)
	var t := Timer.new()
	t.wait_time = 1.0
	t.timeout.connect(_refresh_label)
	add_child(t)
	t.start()


func _overlay_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		stop_requested.emit()


func _input(e: InputEvent) -> void:
	if saver_on and e is InputEventKey and e.pressed and not e.echo:
		stop_requested.emit()
		get_viewport().set_input_as_handled()


func _fmt(sec: float) -> String:
	var s := int(maxf(0.0, sec))
	return "%02d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]


func _refresh_label() -> void:
	if saver_on:
		label.text = "Đang tập bù nhìn (tiết kiệm pin)\nQuỹ tập offline còn: %s\n\nBấm hoặc nhấn phím bất kỳ để dừng tập" % _fmt(_end_s - Time.get_ticks_msec() / 1000.0)


## Main gọi mỗi khi nhận gói train_state.
func on_state(msg: Dictionary) -> void:
	var on := bool(msg.get("on", false))
	var saver := on and bool(msg.get("saver", false))
	btn.visible = on and not saver
	if saver:
		_end_s = Time.get_ticks_msec() / 1000.0 + float(msg.get("pool", 0))
		if not saver_on:
			_enter()
		_refresh_label()
	elif saver_on:
		_leave()


func _enter() -> void:
	saver_on = true
	_old_fps = Engine.max_fps
	_old_low = OS.low_processor_usage_mode
	Engine.max_fps = SAVER_FPS
	OS.low_processor_usage_mode = true
	_hid_world = world != null and world.visible
	_hid_ui = ui != null and ui.visible
	if _hid_world:
		world.visible = false
	if _hid_ui:
		ui.visible = false
	overlay.visible = true


func _leave() -> void:
	saver_on = false
	Engine.max_fps = _old_fps
	OS.low_processor_usage_mode = _old_low
	if _hid_world and world != null:
		world.visible = true
	if _hid_ui and ui != null:
		ui.visible = true
	_hid_world = false
	_hid_ui = false
	overlay.visible = false


## Mất kết nối / thoát: khôi phục mọi thứ, không gửi gì.
func force_off() -> void:
	btn.visible = false
	if saver_on:
		_leave()
