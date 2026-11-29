class_name BossLeverPanel
extends PanelContainer
## Cần gạt boss + phòng boss (server tibia_py/boss_rooms.py, xem BOSSROOMS.md).
## Bấm vào cần gạt trên map → hộp thông tin boss + nút "Gạt cần" (phải đứng trên bệ cùng đồng đội). Trong phòng có đồng hồ đếm ngược ở giữa trên cùng.
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)

const W := 420.0
const H := 330.0

var room := ""                 # id phòng của cần đang xem
var info := {}
var title_lab: Label
var body_lab: RichTextLabel
var lever_btn: Button
var status_lab: Label
var hud: Label                 # đồng hồ trong phòng boss
var _deadline := 0.0           # thời điểm (giây engine) hết giờ
var _hud_prefix := ""


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("Cần gạt boss", 16)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(hide_panel)
	head.add_child(cb)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	body_lab = RichTextLabel.new()
	body_lab.bbcode_enabled = true
	body_lab.fit_content = false
	body_lab.scroll_active = false
	body_lab.add_theme_color_override("default_color", Color(0.1, 0.1, 0.15))
	card.add_child(body_lab)
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lab.custom_minimum_size = Vector2(W - 30, 34)
	root.add_child(status_lab)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	root.add_child(foot)
	lever_btn = RowKit.act_btn("Gạt cần", true, 140, "primary", 36)
	lever_btn.pressed.connect(func(): request.emit({"op": "boss_lever", "room": room}))
	foot.add_child(lever_btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var close := RowKit.act_btn("Đóng", true, 80, "plain", 36)
	close.pressed.connect(hide_panel)
	foot.add_child(close)
	# đồng hồ trong phòng: nhãn riêng nằm cạnh panel (cùng cha)
	hud = UiKit.lab("", 15, Color("#ffe9a8"))
	hud.add_theme_font_override("font", UiKit.bold_font())
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hud.add_theme_constant_override("outline_size", 4)
	hud.visible = false
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.offset_top = 40
	call_deferred("_attach_hud")


func _attach_hud() -> void:
	if get_parent() != null and hud != null and hud.get_parent() == null:
		get_parent().add_child(hud)


func _process(_dt: float) -> void:
	if hud == null or not hud.visible or _deadline <= 0.0:
		return
	var left := maxf(0.0, _deadline - Time.get_ticks_msec() / 1000.0)
	hud.text = "%s %s" % [_hud_prefix, _fmt_clock(int(ceil(left)))]


func _center() -> void:
	RowKit.center(self, W, H)


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false
	if hud != null:
		hud.visible = false
	_deadline = 0.0


## Bấm cần gạt trên map (lever = phần tử `levers` của gói map).
func open_for(lever: Dictionary) -> void:
	room = str(lever.get("id", ""))
	info = {}
	title_lab.text = "Cần gạt: %s" % str(lever.get("name", lever.get("boss", "")))
	status_lab.text = ""
	body_lab.text = "Đang tải..."
	visible = true
	_center()
	call_deferred("_center")
	request.emit({"op": "boss_lever_info", "room": room})


## `boss_lever_info`
func set_info(msg: Dictionary) -> void:
	if str(msg.get("room", "")) != room:
		return
	info = msg
	var t := "[b]%s[/b]\n" % str(msg.get("name", msg.get("boss", "")))
	t += "Level tối thiểu: [b]%d[/b]\n" % int(msg.get("level", 1))
	var mn := int(msg.get("min_players", 1))
	var mx := int(msg.get("max_players", 1))
	t += "Số người: [b]%d – %d[/b] (mỗi người đứng trên một bệ)\n" % [mn, mx]
	t += "Thời gian đánh: [b]%s[/b] · sau khi boss chết còn [b]%ds[/b]\n" % [_fmt_dur(int(msg.get("time_to_defeat_s", 0))), int(msg.get("after_kill_s", 0))]
	t += "Hồi lại sau: [b]%s[/b]\n" % _fmt_dur(int(msg.get("cooldown_s", 0)))
	var my := int(msg.get("my_cooldown_s", 0))
	if my > 0:
		t += "[color=#b03a2e]Bạn phải chờ %s mới đấu lại boss này.[/color]\n" % _fmt_dur(my)
	else:
		t += "[color=#2f8f46]Bạn có thể đấu boss này.[/color]\n"
	if bool(msg.get("disabled", false)):
		t += "[color=#b03a2e]Boss tạm thời bị tắt.[/color]\n"
	elif bool(msg.get("occupied", false)) or bool(msg.get("active", false)):
		t += "[color=#b07a00]Phòng đang có người chiến đấu.[/color]\n"
	body_lab.text = t
	lever_btn.disabled = bool(msg.get("disabled", false))


func show_error(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#b03a2e"))
	status_lab.text = t


func show_info(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#2f8f46"))
	status_lab.text = t


## `boss_room`: vừa vào phòng (deadline_s) hoặc boss chết (defeated + leave_s).
func on_room(msg: Dictionary) -> void:
	visible = false
	if bool(msg.get("defeated", false)):
		_hud_prefix = "Boss đã chết! Rời phòng sau"
		_deadline = Time.get_ticks_msec() / 1000.0 + float(msg.get("leave_s", 60))
	else:
		_hud_prefix = "%s — còn" % str(msg.get("boss", "Boss"))
		_deadline = Time.get_ticks_msec() / 1000.0 + float(msg.get("deadline_s", 0))
	hud.visible = _deadline > 0.0


## `boss_room_end`: bị đưa ra khỏi phòng.
func on_room_end(_msg: Dictionary) -> void:
	hud.visible = false
	_deadline = 0.0


static func _fmt_clock(s: int) -> String:
	return "%d:%02d" % [s / 60, s % 60]


static func _fmt_dur(s: int) -> String:
	if s >= 3600:
		return "%d giờ %d phút" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d phút" % (s / 60)
	return "%d giây" % s
