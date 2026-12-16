class_name FriendsPanel
extends PanelContainer
## Panel BẠN BÈ + TIN NHẮN RIÊNG (server tibia_py/social.py, xem SOCIAL.md). Mở bằng icon trong Panel icon hoặc phím O.
## Trái: danh sách bạn (online lên trước, chấm xanh = online) + thêm/sửa/xóa. Phải: khung chat riêng với người đang chọn.
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói server: `friends` / `friend` / `friend_removed` / `pm`
## (và `hello.friends` lúc vào game). Server kiểm mọi luật (giới hạn 20/100 bạn, tên có tồn tại, PM chỉ cho người đang online).
## Bo góc nhỏ (5px), viền mảnh (2px) như HuntingPanel.

signal request(msg: Dictionary)          # Main gửi nguyên dict qua _send
signal unread_changed(total: int)        # số tin chưa đọc đổi: Main nháy icon / hiện chấm đỏ

const PANEL_W := 780.0
const PANEL_H := 560.0
const LIST_W := 330
const VOC := {0: "", 1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const ICONS := ["", "♥", "★", "☠", "✚", "♪", "⚑", "☀", "☾", "✿", "⚔"]     # icon 0..10 (server: FRIEND_ICON_MAX)
const LOG_MAX := 200
const ON_COL := Color("#2f8f46")
const OFF_COL := Color(0.6, 0.6, 0.65)
const FROM_COL := "#2a6a9a"
const TO_COL := "#8a5a10"

var friends: Array = []
var limit := 20
var pm_max := 255
var logs := {}              # tên viết thường -> Array[Dictionary{kind, from, text, t}]
var unread := {}            # tên viết thường -> số tin chưa đọc
var target := ""            # người đang nhắn
var edit_name := ""         # bạn đang mở khung sửa ghi chú ("" = không mở)

var title_lab: Label
var count_lab: Label
var status_lab: Label
var add_edit: LineEdit
var list_box: VBoxContainer
var editor_box: VBoxContainer
var target_edit: LineEdit
var log_rt: RichTextLabel
var msg_edit: LineEdit
var send_btn: Button


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	# --- tiêu đề
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("Bạn bè", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	head.add_child(HelpPopup.help_button(show_help))   # nút "?" tròn cạnh nút X (khung hướng dẫn dùng chung)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	# --- hàng thêm bạn
	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 6)
	root.add_child(add_row)
	add_edit = LineEdit.new()
	add_edit.placeholder_text = "Tên nhân vật muốn kết bạn..."
	add_edit.clear_button_enabled = true
	add_edit.max_length = 25
	add_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_edit.text_submitted.connect(func(_t: String): _on_add())
	add_row.add_child(add_edit)
	var add_btn := RowKit.act_btn("Thêm bạn", true, 90, "primary", 32)
	add_btn.pressed.connect(_on_add)
	add_row.add_child(add_btn)
	count_lab = UiKit.lab("0 / 20", 12, Color(0.4, 0.4, 0.45))
	count_lab.add_theme_color_override("font_color", UiTheme.muted())
	add_row.add_child(count_lab)
	# --- thân: trái danh sách, phải chat
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var left := RowKit.card_box()
	left.custom_minimum_size = Vector2(LIST_W, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left.add_child(lv)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 4)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list_box)
	editor_box = VBoxContainer.new()                 # khung sửa ghi chú, chỉ hiện khi bấm nút sửa
	editor_box.add_theme_constant_override("separation", 4)
	lv.add_child(editor_box)
	var right := RowKit.card_box()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right.add_child(rv)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	rv.add_child(trow)
	trow.add_child(UiKit.lab("Nhắn tới:", 12, Color(0.1, 0.1, 0.15)))
	target_edit = LineEdit.new()
	target_edit.placeholder_text = "Tên người đang online"
	target_edit.max_length = 25
	target_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_edit.text_changed.connect(func(t: String): _set_target(t, false))
	trow.add_child(target_edit)
	log_rt = RichTextLabel.new()
	log_rt.bbcode_enabled = true
	log_rt.scroll_active = true
	log_rt.scroll_following = true
	log_rt.selection_enabled = true
	log_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_rt.custom_minimum_size = Vector2(0, 280)
	rv.add_child(log_rt)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	rv.add_child(mrow)
	msg_edit = LineEdit.new()
	msg_edit.placeholder_text = "Gõ tin nhắn, Enter để gửi..."
	msg_edit.max_length = pm_max
	msg_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_edit.text_submitted.connect(func(_t: String): _on_send())
	mrow.add_child(msg_edit)
	send_btn = RowKit.act_btn("Gửi", true, 70, "primary", 32)
	send_btn.pressed.connect(_on_send)
	mrow.add_child(send_btn)
	# --- đáy
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.clip_text = true
	root.add_child(status_lab)
	var foot := HBoxContainer.new()
	root.add_child(foot)
	var note := UiKit.lab("Tin nhắn riêng chỉ gửi được cho người đang online. Danh sách bạn dùng chung cho cả tài khoản.", 11, Color(0.4, 0.4, 0.45))
	note.add_theme_color_override("font_color", UiTheme.muted())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.clip_text = true
	foot.add_child(note)
	var cb := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	cb.pressed.connect(hide_panel)
	foot.add_child(cb)
	_refresh()


# ---------------------------------------------------------------- hướng dẫn

const HELP_BB := """[b]Bạn bè là gì?[/b]
Danh sách người chơi bạn muốn theo dõi: thấy ngay ai đang online, nhắn tin riêng, và nhận báo khi họ vào hoặc thoát game.

[b]Thêm và quản lý bạn[/b]
1. Gõ tên nhân vật ở ô trên cùng rồi bấm [b]Thêm bạn[/b]. Tên phải là nhân vật có thật, không cần đang online.
2. Tài khoản thường tối đa [b]20 bạn[/b], Premium [b]100[/b]. Danh sách [b]dùng chung cho mọi nhân vật[/b] của cùng một tài khoản.
3. Chấm xanh là bạn đang online, chấm xám là offline. Người online được xếp lên trước.
4. [b]✎[/b] sửa ghi chú, icon và bật [b]Báo khi vào/thoát[/b]: server báo "<tên> has logged in." / "has logged out." mỗi khi bạn đó vào hoặc thoát game.
5. [b]✕[/b] xóa khỏi danh sách. Thêm, xóa, sửa quá nhanh sẽ bị báo "You are exhausted."

[b]Tin nhắn riêng[/b]
Bấm [b]Nhắn[/b] ở một người bạn, hoặc gõ tên vào ô [b]Nhắn tới[/b]. Có thể nhắn cho [b]bất kỳ người nào đang online[/b], không cần là bạn. Tối đa 255 ký tự, gửi quá nhanh sẽ bị chặn tạm thời. Người đã thoát game thì không nhận được tin.

[b]Tin chưa đọc[/b]
Tin mới khi panel đang đóng được đếm là chưa đọc, mở panel và chọn người đó để đọc.

[b]Lưu ý[/b]
Không thể tự thêm mình làm bạn hoặc tự nhắn cho mình. Nhân vật bị xóa sẽ biến khỏi danh sách bạn của mọi người.
"""


func show_help() -> void:
	HelpPopup.open(self, "Bạn bè — luật và cách chơi", HELP_BB)   # khung hướng dẫn dùng chung (HelpPopup.gd), cùng phong cách các panel


# ---------------------------------------------------------------- mở / đóng

## Bấm icon / phím J: đang mở thì đóng, chưa mở thì mở và xin danh sách mới.
func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")
	request.emit({"op": "friend_list"})
	_mark_read(target)
	if target != "":
		msg_edit.grab_focus()


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


## Đổi tài khoản / nhân vật: bỏ dữ liệu cũ.
func reset() -> void:
	friends = []
	logs = {}
	unread = {}
	target = ""
	edit_name = ""
	if status_lab != null:
		status_lab.text = ""
		target_edit.text = ""
		_refresh()
	unread_changed.emit(0)


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


# ---------------------------------------------------------------- nhận dữ liệu

## `friends` {limit, count, list:[entry]} hoặc `hello.friends` {limit, list, pm_max}
func set_friends(msg: Dictionary) -> void:
	friends = (msg.get("list", []) as Array).duplicate()
	limit = int(msg.get("limit", limit))
	pm_max = int(msg.get("pm_max", pm_max))
	if msg_edit != null:
		msg_edit.max_length = pm_max
	_refresh()


## `friend` {entry}: thêm mới hoặc cập nhật một bạn (đổi trạng thái online, ghi chú...).
func upsert(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	var key := str(entry.get("name", "")).to_lower()
	var found := false
	for i in friends.size():
		if str((friends[i] as Dictionary).get("name", "")).to_lower() == key:
			friends[i] = entry
			found = true
			break
	if not found:
		friends.append(entry)
	_refresh()


## `friend_removed` {name}
func remove_friend(friend_name: String) -> void:
	var key := friend_name.to_lower()
	for i in range(friends.size() - 1, -1, -1):
		if str((friends[i] as Dictionary).get("name", "")).to_lower() == key:
			friends.remove_at(i)
	if edit_name.to_lower() == key:
		edit_name = ""
	_refresh()


## `pm` {kind: "from"|"to", from, to, text}: tin nhắn riêng vào/ra.
func add_pm(msg: Dictionary) -> void:
	var kind := str(msg.get("kind", "from"))
	var other := str(msg.get("from", "")) if kind == "from" else str(msg.get("to", ""))
	if other == "":
		return
	var key := other.to_lower()
	if not logs.has(key):
		logs[key] = []
	var arr: Array = logs[key]
	arr.append({"kind": kind, "from": str(msg.get("from", "")), "text": str(msg.get("text", "")), "t": _now()})
	while arr.size() > LOG_MAX:
		arr.pop_front()
	if kind == "from":
		if target == "":
			_set_target(other, true)          # chưa nhắn với ai: tự chọn người vừa nhắn tới (trả lời nhanh)
		if not (visible and target.to_lower() == key):
			unread[key] = int(unread.get(key, 0)) + 1
			unread_changed.emit(unread_total())
	if kind == "to" and target.to_lower() != key:
		_set_target(other, true)
	_refresh()


func show_error(text: String) -> void:
	_set_status(text, true)


func show_info(text: String) -> void:
	_set_status(text, false)


func unread_total() -> int:
	var n := 0
	for k in unread:
		n += int(unread[k])
	return n


func _set_status(t: String, is_err: bool) -> void:
	if status_lab == null:
		return
	status_lab.text = t
	status_lab.add_theme_color_override("font_color", Color("#b03a2e") if is_err else Color("#2f8f46"))


func _now() -> String:
	return Time.get_time_string_from_system().substr(0, 5)


func _esc(t: String) -> String:
	return t.replace("[", "[lb]")             # chống người chơi chèn BBCode vào log


# ---------------------------------------------------------------- hành động

func _on_add() -> void:
	var n := add_edit.text.strip_edges()
	if n == "":
		return
	request.emit({"op": "friend_add", "name": n})
	add_edit.text = ""


func _on_send() -> void:
	var to := target_edit.text.strip_edges()
	var text := msg_edit.text.strip_edges()
	if to == "" or text == "":
		return
	request.emit({"op": "pm", "to": to, "text": text})
	msg_edit.text = ""


func _on_remove(friend_name: String) -> void:
	request.emit({"op": "friend_remove", "name": friend_name})


func _on_edit(friend_name: String) -> void:
	edit_name = "" if edit_name == friend_name else friend_name
	_refresh()


func _on_pick_target(friend_name: String) -> void:
	_set_target(friend_name, true)
	msg_edit.grab_focus()


func _set_target(n: String, update_edit: bool) -> void:
	target = n.strip_edges()
	if update_edit and target_edit != null and target_edit.text != target:
		target_edit.text = target
	_mark_read(target)
	_render_log()


func _mark_read(n: String) -> void:
	var key := n.to_lower()
	if key != "" and unread.has(key):
		unread.erase(key)
		unread_changed.emit(unread_total())


# ---------------------------------------------------------------- vẽ

var _stale := false

func _flush_stale() -> void:
	if _stale and is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	if list_box == null:
		return
	if not is_visible_in_tree():
		_stale = true   # đang đóng: chỉ đánh dấu, dựng lại khi mở (server đẩy trạng thái liên tục, dựng khi đóng là phí)
		if not visibility_changed.is_connected(_flush_stale):
			visibility_changed.connect(_flush_stale)
		return
	_stale = false
	_clear(list_box)
	count_lab.text = "%d / %d" % [friends.size(), limit]
	if friends.is_empty():
		var e := UiKit.lab("Chưa có bạn nào. Gõ tên nhân vật ở ô trên để thêm.", 12, Color(0.4, 0.4, 0.45))
		e.add_theme_color_override("font_color", UiTheme.muted())
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(LIST_W - 30, 0)
		list_box.add_child(e)
	for f in friends:
		list_box.add_child(_friend_row(f as Dictionary))
	_build_editor()
	_render_log()


func _friend_row(f: Dictionary) -> Control:
	var fname := str(f.get("name", ""))
	var online := bool(f.get("online", false))
	var pc := RowKit.card_box()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	h.add_child(UiKit.lab_raw("●", 14, ON_COL if online else OFF_COL))
	var nm := UiKit.lab(fname, 13, Color(0.1, 0.1, 0.15))
	nm.add_theme_font_override("font", UiKit.bold_font())
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	var ic := int(f.get("icon", 0))
	if ic > 0 and ic < ICONS.size():
		h.add_child(UiKit.lab_raw(ICONS[ic], 14, Color("#b06a00")))
	var un := int(unread.get(fname.to_lower(), 0))
	if un > 0:
		h.add_child(UiKit.lab_raw("(%d)" % un, 13, Color("#b03a2e")))
	var bt := RowKit.act_btn("Nhắn", online, 48, "plain", 24)
	bt.tooltip_text = "Nhắn tin riêng" if online else "Bạn này đang offline: tin nhắn riêng chỉ gửi được cho người online."
	bt.pressed.connect(func(): _on_pick_target(fname))
	h.add_child(bt)
	var be := RowKit.act_btn("✎", true, 30, "plain", 24)
	be.tooltip_text = "Sửa ghi chú / icon / báo khi vào-thoát"
	be.pressed.connect(func(): _on_edit(fname))
	h.add_child(be)
	var br := RowKit.act_btn("✕", true, 30, "danger", 24)
	br.tooltip_text = "Xóa khỏi danh sách bạn"
	br.pressed.connect(func(): _on_remove(fname))
	h.add_child(br)
	var voc := str(VOC.get(int(f.get("vocation", 0)), ""))
	var info := "Level %d %s" % [int(f.get("level", 0)), voc]
	if bool(f.get("notify", false)):
		info += "  ·  báo khi vào/thoát"
	var il := UiKit.lab(info, 11, Color(0.4, 0.4, 0.45))
	il.add_theme_color_override("font_color", UiTheme.muted())
	v.add_child(il)
	var desc := str(f.get("desc", ""))
	if desc != "":
		var dl := UiKit.lab(desc, 11, Color("#5a4a2a"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(LIST_W - 40, 0)
		v.add_child(dl)
	return pc


func _build_editor() -> void:
	_clear(editor_box)
	if edit_name == "":
		return
	var f: Dictionary = {}
	for x in friends:
		if str((x as Dictionary).get("name", "")) == edit_name:
			f = x
			break
	if f.is_empty():
		edit_name = ""
		return
	editor_box.add_child(HSeparator.new())
	var t := UiKit.lab("Sửa: %s" % edit_name, 12, Color(0.1, 0.1, 0.15))
	t.add_theme_font_override("font", UiKit.bold_font())
	editor_box.add_child(t)
	var desc := LineEdit.new()
	desc.placeholder_text = "Ghi chú về người bạn này..."
	desc.max_length = 128
	desc.text = str(f.get("desc", ""))
	editor_box.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	editor_box.add_child(row)
	row.add_child(UiKit.lab("Icon:", 12, Color(0.1, 0.1, 0.15)))
	var icon_pick := OptionButton.new()
	for i in ICONS.size():
		icon_pick.add_item("%d %s" % [i, ICONS[i]] if i > 0 else "Không", i)
	icon_pick.select(clampi(int(f.get("icon", 0)), 0, ICONS.size() - 1))
	row.add_child(icon_pick)
	var chk := CheckBox.new()
	chk.text = "Báo khi vào/thoát"
	chk.add_theme_font_size_override("font_size", 11)
	chk.button_pressed = bool(f.get("notify", false))
	row.add_child(chk)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	editor_box.add_child(brow)
	var save := RowKit.act_btn("Lưu", true, 70, "primary", 28)
	save.pressed.connect(func():
		request.emit({"op": "friend_edit", "name": edit_name, "desc": desc.text, "icon": icon_pick.get_selected_id(), "notify": chk.button_pressed})
		edit_name = ""
		_refresh())
	brow.add_child(save)
	var cancel := RowKit.act_btn("Hủy", true, 70, "plain", 28)
	cancel.pressed.connect(func():
		edit_name = ""
		_refresh())
	brow.add_child(cancel)


func _render_log() -> void:
	if log_rt == null:
		return
	log_rt.clear()
	if target == "":
		log_rt.append_text("[color=#777777]Chọn một người bạn (nút Nhắn) hoặc gõ tên người đang online vào ô \"Nhắn tới\" để bắt đầu.[/color]")
		return
	var arr: Array = logs.get(target.to_lower(), [])
	if arr.is_empty():
		log_rt.append_text("[color=#777777]Chưa có tin nhắn nào với %s.[/color]" % _esc(target))
		return
	for m in arr:
		var d := m as Dictionary
		var col := FROM_COL if str(d.get("kind", "")) == "from" else TO_COL
		log_rt.append_text("[color=#888888]%s[/color] [color=%s][b]%s:[/b][/color] %s\n" % [str(d.get("t", "")), col, _esc(str(d.get("from", ""))), _esc(str(d.get("text", "")))])
