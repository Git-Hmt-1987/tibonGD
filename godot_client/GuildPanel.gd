class_name GuildPanel
extends PanelContainer
## Panel GUILD (server tibia_py/guilds.py, xem GUILD.md). Mở bằng icon cạnh khung chat hoặc phím U.
## Chưa có guild: tạo guild (điều kiện level/premium lấy từ hello.guild) + lời mời đang chờ.
## Có guild: 3 tab — Thành viên (mời / hạng / nhường chủ / đuổi) · Chat guild · Quản lý (lời nhắn MOTD, tên hạng, nick, lời mời đã gửi, rời / giải tán).
## Panel chỉ gửi yêu cầu (signal `request`); server kiểm mọi luật rồi gửi lại gói `guild`.

signal request(msg: Dictionary)          # Main gửi nguyên dict qua _send
signal membership_changed(on: bool)    # có / không có guild -> bật tắt tab chat Guild
signal invites_changed(n: int)           # số lời mời đang chờ (Main/TibiaUI nháy icon)

const PANEL_W := 760.0
const PANEL_H := 470.0
const VOC := {0: "", 1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const RANK_COL := {3: "#e0a020", 2: "#5aaaf0", 1: "#b0b6c0"}
const ON_COL := Color("#2f8f46")
const OFF_COL := Color(0.55, 0.55, 0.6)
const LOG_MAX := 200

var cfg := {"enabled": true, "level_to_form": 8, "premium_to_form": true, "icons": 12}   # hello.guild
var data: Dictionary = {"id": null, "my_invites": []}
var me := ""   # tên nhân vật mình (Main đặt)
var tab := "members"
var _armed := ""           # nút nguy hiểm đang chờ bấm lần 2 (đuổi/nhường/giải tán)
var _chat_log: Array = []  # [{from, rank, level, text}]
var _title: Label
var _title_icon: TextureRect
var _body: VBoxContainer   # nội dung dựng lại theo trạng thái
var _status: Label
var _chat_rt: RichTextLabel
var _chat_edit: LineEdit
var _tab_row: HBoxContainer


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
	_title_icon = TextureRect.new()
	_title_icon.custom_minimum_size = Vector2(28, 28)
	_title_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_icon.visible = false
	head.add_child(_title_icon)
	_title = UiKit.title("Guild", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var x := Button.new()
	x.text = "X"
	x.pressed.connect(hide_panel)
	head.add_child(x)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 6)
	root.add_child(_tab_row)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 0)
	root.add_child(card)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	card.add_child(_body)
	_status = UiKit.lab("", 12, UiTheme.muted())
	_status.clip_text = true
	root.add_child(_status)
	_refresh()


# ---------------------------------------------------------------- mở / đóng
func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")
	request.emit({"op": "guild_info"})


func hide_panel() -> void:
	visible = false
	_armed = ""


func hide_silent() -> void:
	visible = false


func reset() -> void:
	data = {"id": null, "my_invites": []}
	_chat_log.clear()
	tab = "members"
	_armed = ""
	if _body != null:
		_refresh()
	membership_changed.emit(false)
	invites_changed.emit(0)


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func in_guild() -> bool:
	return data.get("id") != null


func my_level() -> int:
	var r = data.get("rank")
	return int((r as Dictionary).get("level", 0)) if r is Dictionary else 0


# ---------------------------------------------------------------- nhận dữ liệu
func set_hello(g: Dictionary) -> void:
	cfg = g


func set_guild(msg: Dictionary) -> void:
	data = msg
	if not in_guild():
		_chat_log.clear()
	_armed = ""
	membership_changed.emit(in_guild())
	invites_changed.emit((msg.get("my_invites", []) as Array).size())
	_refresh()


func add_say(_msg: Dictionary) -> void:
	pass   # chat guild hiển thị ở tab "Guild" của khung chat chính (TibiaUI.guild_line)


static func icon_tex(i: int) -> Texture2D:
	return UiAssets.tex("icons/guild/guild_%d.png" % i)


func set_member_online(char_id: int, on: bool) -> void:
	for m in data.get("members", []):
		if int((m as Dictionary).get("char_id", -1)) == char_id:
			m["online"] = on
	if visible and tab == "members" and in_guild():
		_refresh()


func say_status(t: String) -> void:
	if _status != null:
		_status.text = t


# ---------------------------------------------------------------- dựng giao diện
func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _refresh() -> void:
	if _body == null:
		return
	call_deferred("_center")   # label tự xuống dòng có thể làm panel phình tạm thời -> ép lại cỡ cố định
	_clear(_body)
	_clear(_tab_row)
	_chat_rt = null
	if not in_guild():
		_title.text = "Guild"
		_title_icon.visible = false
		_build_no_guild()
		return
	_title.text = "Guild: %s" % str(data.get("name", ""))
	_title_icon.texture = icon_tex(int(data.get("icon", 0)))
	_title_icon.visible = true
	for t in [["members", "Thành viên"], ["manage", "Quản lý"]]:
		var b := RowKit.tab(str(t[1]), tab == str(t[0]))
		var tid := str(t[0])
		b.pressed.connect(func(): _set_tab(tid))
		_tab_row.add_child(b)
	match tab:
		"manage": _build_manage()
		_: _build_members()


func _set_tab(t: String) -> void:
	tab = t
	_armed = ""
	_refresh()


func _lab(t: String, sz := 12, col := Color(0.1, 0.1, 0.15)) -> Label:
	var l := UiKit.lab(t, sz, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(120, 0)
	return l


func _btn(t: String, kind := "plain", w := 70, cb := Callable()) -> Button:
	var b := RowKit.act_btn(t, true, w, kind, 26)
	b.add_theme_font_size_override("font_size", 11)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## Nút nguy hiểm: bấm lần 1 đổi thành "Chắc chắn?", lần 2 mới gửi.
func _danger(t: String, key: String, w: int, go: Callable) -> Button:
	var armed := _armed == key
	var b := _btn("Chắc chắn?" if armed else t, "danger", w)
	b.pressed.connect(func():
		if _armed == key:
			_armed = ""
			go.call()
		else:
			_armed = key
			_refresh())
	return b


# ---- chưa có guild
func _build_no_guild() -> void:
	var lvl := int(cfg.get("level_to_form", 8))
	var need := "Cần level %d trở lên" % lvl + (" và tài khoản Premium" if bool(cfg.get("premium_to_form", true)) else "") + " để lập guild."
	_body.add_child(_lab("Bạn chưa ở guild nào.", 14, Color("#8a5a00")))
	_body.add_child(_lab(need + " Tên 3-20 ký tự (chữ cái, khoảng trắng, ' hoặc -).", 12, UiTheme.muted()))
	if not bool(cfg.get("enabled", true)):
		_body.add_child(_lab("Server đang tắt quản lý guild trong game.", 12, Color("#b03030")))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	var ed := LineEdit.new()
	ed.placeholder_text = "Tên guild"
	ed.max_length = 20
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ed)
	var go := func(): request.emit({"op": "guild_create", "name": ed.text.strip_edges()})
	ed.text_submitted.connect(func(_t): go.call())
	row.add_child(_btn("Lập guild", "primary", 100, go))
	_body.add_child(HSeparator.new())
	_body.add_child(_lab("Lời mời đang chờ", 13, Color("#8a5a00")))
	var inv: Array = data.get("my_invites", [])
	if inv.is_empty():
		_body.add_child(_lab("Chưa có lời mời nào.", 12, UiTheme.muted()))
	for i in inv:
		var d := i as Dictionary
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		_body.add_child(r)
		r.add_child(_lab("%s  (còn %s)" % [str(d.get("guild", "?")), _fmt_ttl(int(d.get("ttl", 0)))], 13))
		var gid := int(d.get("guild_id", 0))
		r.add_child(_btn("Vào", "primary", 70, func(): request.emit({"op": "guild_join", "guild_id": gid})))
		r.add_child(_btn("Từ chối", "plain", 80, func(): request.emit({"op": "guild_decline", "guild_id": gid})))


static func _fmt_ttl(s: int) -> String:
	if s >= 86400:
		return "%d ngày" % (s / 86400)
	if s >= 3600:
		return "%d giờ" % (s / 3600)
	return "%d phút" % maxi(1, s / 60)


# ---- tab Thành viên
func _build_members() -> void:
	var lv := my_level()
	var members: Array = data.get("members", [])
	var online := 0
	for m in members:
		if bool((m as Dictionary).get("online", false)):
			online += 1
	_body.add_child(_lab("MOTD: %s" % (str(data.get("motd", "")) if str(data.get("motd", "")) != "" else "(chưa đặt)"), 12, Color("#8a5a00")))
	if lv >= 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body.add_child(row)
		var ed := LineEdit.new()
		ed.placeholder_text = "Mời người chơi đang online (gõ tên)"
		ed.max_length = 25
		ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ed)
		var go := func():
			if ed.text.strip_edges() != "":
				request.emit({"op": "guild_invite", "name": ed.text.strip_edges()})
				ed.text = ""
		ed.text_submitted.connect(func(_t): go.call())
		row.add_child(_btn("Mời", "primary", 70, go))
	_body.add_child(_lab("Thành viên: %d  ·  online: %d" % [members.size(), online], 12, UiTheme.muted()))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 200)
	_body.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for m in members:
		list.add_child(_member_row(m as Dictionary, lv))


func _member_row(m: Dictionary, my_lv: int) -> Control:
	var card := RowKit.row_card(34)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	var dot := Label.new()
	dot.text = "●"
	dot.add_theme_color_override("font_color", ON_COL if bool(m.get("online", false)) else OFF_COL)
	h.add_child(dot)
	var lvm := int(m.get("level", 1))
	var nick := str(m.get("nick", ""))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = false
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	rt.custom_minimum_size = Vector2(0, 22)
	rt.clip_contents = true
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", 13)
	rt.add_theme_color_override("default_color", Color(0.1, 0.1, 0.15))
	rt.append_text("[b]%s[/b]%s  [color=#9aa0aa]Lv %d %s[/color]  [color=%s]%s[/color]" % [_esc(str(m.get("name", "?"))), (" [color=#9aa0aa](%s)[/color]" % _esc(nick)) if nick != "" else "", int(m.get("lvl", 1)), VOC.get(int(m.get("voc", 0)), ""), RANK_COL.get(lvm, "#b0b6c0"), _esc(str(m.get("rank", "")))])
	h.add_child(rt)
	var nm := str(m.get("name", ""))
	var mine := nm.to_lower() == me.to_lower()
	if lvm < my_lv and not mine:   # chỉ tác động lên người hạng THẤP hơn mình
		h.add_child(_btn("Nick", "plain", 50, func(): _ask_nick(nm)))
		if my_lv >= 3:
			if lvm == 1:
				h.add_child(_btn("Lên Vice", "plain", 76, func(): request.emit({"op": "guild_rank", "name": nm, "level": 2})))
			elif lvm == 2:
				h.add_child(_btn("Xuống Member", "plain", 100, func(): request.emit({"op": "guild_rank", "name": nm, "level": 1})))
				h.add_child(_danger("Nhường chủ", "pass:" + nm, 90, func(): request.emit({"op": "guild_pass", "name": nm})))
		h.add_child(_danger("Đuổi", "kick:" + nm, 64, func(): request.emit({"op": "guild_kick", "name": nm})))
	return card


func _ask_nick(name: String) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = "Đặt nick cho %s" % name
	var ed := LineEdit.new()
	ed.placeholder_text = "Tối đa 15 ký tự (để trống = xoá nick)"
	ed.max_length = 15
	ed.custom_minimum_size = Vector2(320, 0)
	dlg.add_child(ed)
	dlg.confirmed.connect(func():
		request.emit({"op": "guild_nick", "name": name, "nick": ed.text.strip_edges()})
		dlg.queue_free())
	dlg.canceled.connect(dlg.queue_free)
	add_child(dlg)
	dlg.popup_centered()


# ---- tab Chat
func _build_chat() -> void:
	_chat_rt = RichTextLabel.new()
	_chat_rt.bbcode_enabled = true
	_chat_rt.scroll_following = true
	_chat_rt.selection_enabled = true
	_chat_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_rt.add_theme_color_override("default_color", Color(0.1, 0.1, 0.15))
	_chat_rt.custom_minimum_size = Vector2(0, 150)
	_body.add_child(_chat_rt)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	_chat_edit = LineEdit.new()
	_chat_edit.placeholder_text = "Chat với cả guild, Enter để gửi (hoặc gõ /g ... ở khung chat chính)"
	_chat_edit.max_length = 200
	_chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_chat_edit)
	var go := func():
		var t := _chat_edit.text.strip_edges()
		if t != "":
			request.emit({"op": "guild_say", "text": t})
			_chat_edit.text = ""
	_chat_edit.text_submitted.connect(func(_t): go.call())
	row.add_child(_btn("Gửi", "primary", 70, go))
	_render_chat()


func _render_chat() -> void:
	_chat_rt.clear()
	if _chat_log.is_empty():
		_chat_rt.append_text("[color=#777777]Chưa có tin nhắn guild trong phiên này.[/color]")
		return
	for m in _chat_log:
		var d := m as Dictionary
		_chat_rt.append_text("[color=%s][b]%s:[/b][/color] %s\n" % [RANK_COL.get(int(d.get("level", 1)), "#b0b6c0"), _esc(str(d.get("from", "?"))), _esc(str(d.get("text", "")))])


# ---- tab Quản lý
func _build_manage() -> void:
	var lv := my_level()
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 220)
	_body.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# MOTD
	v.add_child(_lab("Lời nhắn của guild (MOTD)", 13, Color("#8a5a00")))
	if lv >= 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var ed := LineEdit.new()
		ed.text = str(data.get("motd", ""))
		ed.max_length = 255
		ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ed)
		row.add_child(_btn("Lưu", "primary", 70, func(): request.emit({"op": "guild_motd", "text": ed.text})))
	else:
		v.add_child(_lab(str(data.get("motd", "")) if str(data.get("motd", "")) != "" else "(chưa đặt)", 12))
	# biểu tượng guild (chỉ chủ guild đổi được)
	v.add_child(_lab("Biểu tượng guild" + ("" if lv >= 3 else " (chỉ chủ guild đổi)"), 13, Color("#8a5a00")))
	var ig := GridContainer.new()
	ig.columns = 6
	ig.add_theme_constant_override("h_separation", 6)
	ig.add_theme_constant_override("v_separation", 6)
	v.add_child(ig)
	var cur := int(data.get("icon", 0))
	for i in int(cfg.get("icons", 12)):
		var ib := Button.new()
		ib.icon = icon_tex(i)
		ib.expand_icon = true
		ib.custom_minimum_size = Vector2(52, 52)
		ib.focus_mode = Control.FOCUS_NONE
		ib.toggle_mode = true
		ib.button_pressed = (i == cur)
		ib.disabled = lv < 3
		var idx := i
		ib.pressed.connect(func(): request.emit({"op": "guild_icon", "icon": idx}))
		ig.add_child(ib)
	# nick của mình
	v.add_child(_lab("Nick của bạn trong guild", 13, Color("#8a5a00")))
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	v.add_child(nr)
	var ne := LineEdit.new()
	ne.placeholder_text = "Tối đa 15 ký tự"
	ne.max_length = 15
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(ne)
	nr.add_child(_btn("Đặt nick", "plain", 90, func(): request.emit({"op": "guild_nick", "nick": ne.text.strip_edges()})))
	# tên hạng (leader)
	v.add_child(_lab("Hạng trong guild", 13, Color("#8a5a00")))
	for r in data.get("ranks", []):
		var d := r as Dictionary
		var rl := int(d.get("level", 1))
		var rr := HBoxContainer.new()
		rr.add_theme_constant_override("separation", 6)
		v.add_child(rr)
		rr.add_child(_lab("Cấp %d" % rl, 12, Color(RANK_COL.get(rl, "#b0b6c0"))))
		if lv >= 3:
			var re := LineEdit.new()
			re.text = str(d.get("name", ""))
			re.max_length = 20
			re.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rr.add_child(re)
			rr.add_child(_btn("Đổi tên", "plain", 80, func(): request.emit({"op": "guild_rank_name", "level": rl, "name": re.text.strip_edges()})))
		else:
			rr.add_child(_lab(str(d.get("name", "")), 12))
	# lời mời đã gửi (vice+)
	if lv >= 2:
		v.add_child(_lab("Lời mời đã gửi", 13, Color("#8a5a00")))
		var inv: Array = data.get("invites", [])
		if inv.is_empty():
			v.add_child(_lab("Không có lời mời nào đang chờ.", 12, UiTheme.muted()))
		for i in inv:
			var d := i as Dictionary
			var ir := HBoxContainer.new()
			ir.add_theme_constant_override("separation", 6)
			v.add_child(ir)
			ir.add_child(_lab(str(d.get("name", "?")), 12))
			var nm := str(d.get("name", ""))
			ir.add_child(_btn("Thu hồi", "plain", 80, func(): request.emit({"op": "guild_revoke", "name": nm})))
	# rời / giải tán
	v.add_child(HSeparator.new())
	if lv >= 3:
		v.add_child(_lab("Bạn là chủ guild: muốn rời phải nhường chủ cho người khác (tab Thành viên) hoặc giải tán guild. Không giải tán được khi đang war.", 12, UiTheme.muted()))
		v.add_child(_danger("Giải tán guild", "disband", 140, func(): request.emit({"op": "guild_disband", "confirm": true})))
	else:
		v.add_child(_danger("Rời guild", "leave", 120, func(): request.emit({"op": "guild_leave"})))


static func _esc(t: String) -> String:
	return t.replace("[", "[lb]")
