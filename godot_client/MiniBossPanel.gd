class_name MiniBossPanel
extends PanelContainer
## Panel MINI BOSS ngoài map kiểu Ragnarok MVP (server tibia_py/world_bosses.py, xem WORLD_BOSSES.md). Mở bằng icon đầu lâu trong Panel icon góc phải-dưới hoặc phím N.
## Bảng thời gian: mỗi mini boss một dòng (tên, level map, vị trí, trạng thái ĐANG SỐNG / đếm ngược hồi sinh, MVP lần cuối). Độc lập với phòng boss (cần gạt).
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)

const PANEL_W := 820.0
const PANEL_H := 560.0

var data := {}
var _t0 := 0.0                 # thời điểm nhận gói (đếm ngược tại chỗ)
var _timers: Array = []        # [Label, spawn_in_s, in_window, window_s, alive]
var _tick := 0.0
var list_box: VBoxContainer
var status_lab: Label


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
	var t := UiKit.title("Mini Boss ngoài map", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(HelpPopup.help_button(show_help))   # nút "?" tròn cạnh nút X
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(hide_panel)
	head.add_child(cb)
	var note := UiKit.lab("Mini boss đứng sẵn ở các map săn. Bị hạ thì đếm ngược hồi sinh (chạy cả khi bạn offline). Người gây sát thương nhiều nhất là MVP.", 12, Color(0.4, 0.4, 0.45))
	note.add_theme_color_override("font_color", UiTheme.muted())
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(PANEL_W - 40, 0)
	root.add_child(note)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 4)
	sc.add_child(list_box)
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.clip_text = true
	root.add_child(status_lab)
	var foot := HBoxContainer.new()
	root.add_child(foot)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var close := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	close.pressed.connect(hide_panel)
	foot.add_child(close)


const HELP_BB := """[b]Mini Boss ngoài map là gì?[/b]
Một số quái mạnh (nhiều máu hơn quái thường) đứng sẵn ở các map săn, kiểu MVP trong Ragnarok. Hạ chúng để nhận kinh nghiệm và loot tốt.

[b]Cách chơi[/b]
- Xem bảng: mỗi dòng cho biết tên, level khuyến nghị của map, map và tọa độ, trạng thái.
- [color=#2f8f46]ĐANG SỐNG[/color]: đi tới map đó và tìm quái ở tọa độ ghi trên bảng.
- Đã bị hạ: có đồng hồ đếm ngược tới lúc hồi sinh. Nếu hiện "Có thể xuất hiện bất cứ lúc nào" nghĩa là đang trong khoảng ngẫu nhiên.
- Giờ hồi sinh được lưu trên server, tắt/mở lại server không làm mất đồng hồ.
- Khi boss xuất hiện hoặc bị hạ, cả server nhận thông báo, bảng này tự làm mới.

[b]Phần thưởng[/b]
Người gây sát thương nhiều nhất là [b]MVP[/b] và nhặt loot trước 30 giây. Những người trong party chia exp cũng được tính kill.

[b]Khác với phòng boss[/b]
Phòng boss (cần gạt trên bệ, đánh cả nhóm trong phòng riêng) là tính năng khác. Mini boss ở thẳng ngoài map, ai cũng đánh được.
"""


func show_help() -> void:
	HelpPopup.open(self, "Mini Boss — luật và cách chơi", HELP_BB)   # khung hướng dẫn dùng chung (HelpPopup.gd), cùng phong cách các panel


func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	if _dirty:
		_dirty = false
		_draw()
	_center()
	call_deferred("_center")
	request.emit({"op": "world_bosses"})


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


func reset() -> void:
	data = {}
	_timers.clear()
	_dirty = false
	if list_box != null and visible:
		_draw()
	elif list_box != null:
		_dirty = true


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


## `world_bosses`: {enabled, now, bosses:[{id,boss,map,map_name,x,y,level_min,level_max,respawn_s,window_s,alive,spawn_in_s,in_window,last_kill,kills}]}
var _dirty := false   # dữ liệu mới đến lúc bảng đang đóng: chỉ lưu, dựng lại khi mở

func set_data(msg: Dictionary) -> void:
	data = msg
	_t0 = Time.get_ticks_msec() / 1000.0
	if not visible:
		_dirty = true
		return
	_draw()


## `world_boss {event: spawn|kill}`: làm mới bảng nếu đang mở.
func on_event(_msg: Dictionary) -> void:
	if visible:
		request.emit({"op": "world_bosses"})


func _process(dt: float) -> void:
	if not visible or _timers.is_empty():
		return
	_tick += dt
	if _tick < 0.5:
		return
	_tick = 0.0
	var el := Time.get_ticks_msec() / 1000.0 - _t0
	for t in _timers:
		(t[0] as Label).text = _status(int(t[1]), bool(t[2]), int(t[3]), bool(t[4]), el)


static func _fmt_t(sec: int) -> String:
	sec = maxi(0, sec)
	return "%d:%02d:%02d" % [sec / 3600, (sec % 3600) / 60, sec % 60]


func _status(spawn_in: int, in_window: bool, window_s: int, alive: bool, elapsed: float) -> String:
	if alive:
		return "ĐANG SỐNG"
	if in_window:
		return "Có thể xuất hiện bất cứ lúc nào"
	var left := spawn_in - int(elapsed)
	if left <= 0:
		return ("Sắp xuất hiện (tối đa +%s)" % _fmt_t(window_s)) if window_s > 0 else "Sắp xuất hiện..."
	return "Hồi sinh sau " + _fmt_t(left)


func _bold(t: String, sz := 13) -> Label:
	var l := UiKit.lab(t, sz, Color(0.1, 0.1, 0.15))
	l.add_theme_font_override("font", UiKit.bold_font())
	return l


func _draw() -> void:
	_clear(list_box)
	_timers.clear()
	if data.is_empty():
		list_box.add_child(UiKit.lab("Đang tải...", 12, Color(0.4, 0.4, 0.45)))
		return
	if not bool(data.get("enabled", true)):
		list_box.add_child(UiKit.lab("Mini boss đang tắt trên server.", 12, Color(0.4, 0.4, 0.45)))
		return
	var el := Time.get_ticks_msec() / 1000.0 - _t0
	for b in data.get("bosses", []):
		var card := RowKit.row_card(56)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		h.add_child(info)
		info.add_child(_bold("%s   Lv %d-%d" % [str(b.get("boss", "")), int(b.get("level_min", 0)), int(b.get("level_max", 0))], 14))
		info.add_child(UiKit.lab("%s (%d, %d) · hồi sinh %s · đã hạ %d lần" % [str(b.get("map_name", b.get("map", ""))), int(b.get("x", 0)), int(b.get("y", 0)), _fmt_t(int(b.get("respawn_s", 0))), int(b.get("kills", 0))], 11, Color(0.4, 0.4, 0.45)))
		var lk = b.get("last_kill")
		if lk is Dictionary:
			var kl: Array = lk.get("killers", [])
			info.add_child(UiKit.lab("Lần cuối: MVP %s%s" % [str(lk.get("mvp", "?")), (" · cùng %d người" % (kl.size() - 1)) if kl.size() > 1 else ""], 11, Color("#b06a00")))
		var alive := bool(b.get("alive", false))
		var st := UiKit.lab_raw(_status(int(b.get("spawn_in_s", 0)), bool(b.get("in_window", false)), int(b.get("window_s", 0)), alive, el), 13, Color("#2f8f46") if alive else Color("#b03a2e"))
		st.add_theme_font_override("font", UiKit.bold_font())
		st.custom_minimum_size = Vector2(240, 0)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(st)
		_timers.append([st, int(b.get("spawn_in_s", 0)), bool(b.get("in_window", false)), int(b.get("window_s", 0)), alive])
		list_box.add_child(card)
