class_name AdminPanel
extends PanelContainer
## Panel ADMIN (dashboard GM / God). Chỉ hiện nút mở khi server báo `hello.admin >= 4`; quyền thật được server kiểm cho từng lệnh.
## Tab: Người chơi (danh sách online + ô Target + lệnh theo nhóm) · Server (broadcast, đếm quái) · Nhật ký (admin_log).
## Client chỉ gửi yêu cầu (signal `request`) và vẽ theo gói server: admin_open / admin_players / admin_info / admin_log / admin_res.
##   gửi : {"op":"admin_cmd","cmd":"kick","name":"..."} · {"op":"admin_players"} · {"op":"admin_info","name":"..."} · {"op":"admin_log"}
## Bảng lệnh CMD_DEF dưới đây mô tả form nhập cho từng lệnh (trường, kiểu, nhãn); server trả `cmds` = lệnh nhóm bạn được dùng.

signal request(msg: Dictionary)

const PANEL_W := 760.0
const PANEL_H := 512.0
const GM_MIN := 4
const GOD_MIN := 6
const VOC_NAME := {1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin",
	8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const GROUPS := ["1 Player", "2 Tutor", "3 Senior Tutor", "4 Gamemaster", "5 Community Manager", "6 God"]
const SKILLS := ["level", "magic", "fist", "club", "sword", "axe", "dist", "shield", "fish"]
## cmd -> [nhãn nút, kiểu nút, [[trường, loại, nhãn, mặc định]...]] ; loại: text | int | skill | group | check
const CMD_DEF := {
	"goto": ["Goto", "primary", []],
	"summon": ["Summon", "primary", []],
	"town": ["Về town", "primary", []],
	"kick": ["Kick", "danger", []],
	"mute": ["Mute", "primary", [["minutes", "int", "Phút (0 = gỡ)", "30"]]],
	"namelock": ["Namelock", "danger", [["on", "check", "Bật khoá tên", "1"]]],
	"ban": ["Ban", "danger", [["days", "int", "Số ngày", "1"], ["reason", "text", "Lý do", ""]]],
	"unban": ["Unban", "primary", []],
	"add_skill": ["+ Skill", "primary", [["skill", "skill", "Loại", "level"], ["amount", "int", "Số lượng", "1"]]],
	"add_money": ["+ Gold (Bank)", "primary", [["amount", "int", "Số gold", "100000"]]],
	"give_item": ["Tạo item", "primary", [["item", "text", "Tên hoặc id", ""], ["count", "int", "Số lượng", "1"]]],
	"heal": ["Hồi đầy", "primary", []],
	"set_premium": ["Premium", "primary", [["days", "int", "+ngày (0 = xoá)", "30"]]],
	"set_group": ["Đổi nhóm", "danger", [["group", "group", "Nhóm", "1"]]],
}
const CMD_ORDER := ["goto", "summon", "town", "kick", "mute", "namelock", "ban", "unban",
	"add_skill", "add_money", "give_item", "heal", "set_premium", "set_group"]

var group := 1
var group_name := ""
var allowed: Array = []
var players: Array = []
var sel_cmd := ""
var tab := "players"

var tab_btns := {}
var pages := {}
var title_lab: Label
var status_lab: Label
var list_box: VBoxContainer
var target_edit: LineEdit
var info_lab: Label
var cmd_box: HFlowContainer
var form_box: VBoxContainer
var form_ctrls := {}
var run_btn: Button
var bc_edit: LineEdit
var map_edit: LineEdit
var log_box: VBoxContainer
var _filter := ""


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
	title_lab = UiKit.title("Admin", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	var rf := RowKit.act_btn("Làm mới", true, 70, "primary", 26)
	rf.pressed.connect(refresh)
	head.add_child(rf)
	var x := Button.new()
	x.text = "X"
	x.pressed.connect(hide_panel)
	head.add_child(x)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	root.add_child(trow)
	for t in [["players", "Người chơi"], ["server", "Server"], ["log", "Nhật ký"]]:
		var b := RowKit.tab(str(t[1]), t[0] == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(str(t[0])))
		trow.add_child(b)
		tab_btns[str(t[0])] = b
	status_lab = UiKit.lab("", 12, Color(0.8, 0.5, 0.2))
	status_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lab.custom_minimum_size = Vector2(120, 0)
	status_lab.visible = false
	root.add_child(status_lab)
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	pages["players"] = _build_players()
	pages["server"] = _build_server()
	pages["log"] = _build_log()
	for k in pages:
		body.add_child(pages[k])
	_set_tab("players")


func _build_players() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# trái: danh sách online
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(250, 0)
	h.add_child(left)
	var flt := LineEdit.new()
	flt.placeholder_text = "Lọc theo tên..."
	flt.text_changed.connect(func(t: String):
		_filter = t.strip_edges().to_lower()
		_fill_players())
	left.add_child(flt)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 2)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list_box)
	# phải: target + thông tin + lệnh + form
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	h.add_child(right)
	var tr := HBoxContainer.new()
	right.add_child(tr)
	tr.add_child(UiKit.lab("Target:", 13, Color(0.9, 0.9, 0.9)))
	target_edit = LineEdit.new()
	target_edit.placeholder_text = "Tên nhân vật (online hoặc offline)"
	target_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_edit.text_submitted.connect(func(_t: String): _info())
	tr.add_child(target_edit)
	var ib := RowKit.act_btn("Xem", true, 54, "primary", 28)
	ib.pressed.connect(_info)
	tr.add_child(ib)
	var ic := RowKit.card_box()
	right.add_child(ic)
	info_lab = UiKit.lab("Chọn người chơi ở danh sách bên trái hoặc gõ tên.", 12, Color(0.15, 0.15, 0.2))
	info_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lab.custom_minimum_size = Vector2(200, 80)
	ic.add_child(info_lab)
	cmd_box = HFlowContainer.new()
	cmd_box.add_theme_constant_override("h_separation", 4)
	cmd_box.add_theme_constant_override("v_separation", 4)
	right.add_child(cmd_box)
	var fc := RowKit.card_box()
	right.add_child(fc)
	form_box = VBoxContainer.new()
	form_box.add_theme_constant_override("separation", 4)
	fc.add_child(form_box)
	return h


func _build_server() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var c1 := RowKit.card_box()
	v.add_child(c1)
	var b1 := VBoxContainer.new()
	b1.add_theme_constant_override("separation", 4)
	c1.add_child(b1)
	b1.add_child(UiKit.lab("Broadcast (hiện cho mọi người đang online)", 13, Color(0.15, 0.15, 0.2)))
	var r1 := HBoxContainer.new()
	b1.add_child(r1)
	bc_edit = LineEdit.new()
	bc_edit.placeholder_text = "Nội dung thông báo..."
	bc_edit.max_length = 200
	bc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bc_edit.text_submitted.connect(func(_t: String): _broadcast())
	r1.add_child(bc_edit)
	var bb := RowKit.act_btn("Gửi", true, 70, "primary", 30)
	bb.pressed.connect(_broadcast)
	r1.add_child(bb)
	var c2 := RowKit.card_box()
	v.add_child(c2)
	var b2 := VBoxContainer.new()
	b2.add_theme_constant_override("separation", 4)
	c2.add_child(b2)
	b2.add_child(UiKit.lab("Đếm quái đang sống trên map (bỏ trống = map của bạn)", 13, Color(0.15, 0.15, 0.2)))
	var r2 := HBoxContainer.new()
	b2.add_child(r2)
	map_edit = LineEdit.new()
	map_edit.placeholder_text = "id map (vd: city)"
	map_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(map_edit)
	var cb := RowKit.act_btn("Đếm", true, 70, "primary", 30)
	cb.pressed.connect(func(): request.emit({"op": "admin_cmd", "cmd": "count_monsters", "map": map_edit.text.strip_edges()}))
	r2.add_child(cb)
	return v


func _build_log() -> Control:
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(sc)
	log_box = VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 2)
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(log_box)
	return card


# ------------------------------------------------------------------ mở / đóng

func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")
	request.emit({"op": "admin_open"})
	refresh()


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


func reset() -> void:
	players = []
	group = 1
	allowed = []


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)
	size = Vector2(PANEL_W, PANEL_H)


func refresh() -> void:
	request.emit({"op": "admin_players"})
	if tab == "log":
		request.emit({"op": "admin_log", "n": 100})


func _set_tab(t: String) -> void:
	tab = t
	for k in tab_btns:
		(tab_btns[k] as Button).set_pressed_no_signal(k == t)
	for k in pages:
		(pages[k] as Control).visible = (k == t)
	if t == "log":
		request.emit({"op": "admin_log", "n": 100})


# ------------------------------------------------------------------ gói từ server

func on_open(msg: Dictionary) -> void:
	group = int(msg.get("group", 1))
	group_name = str(msg.get("group_name", ""))
	allowed = msg.get("cmds", [])
	title_lab.text = "Admin — %s" % group_name
	_fill_cmds()


func set_players(msg: Dictionary) -> void:
	players = msg.get("players", [])
	_fill_players()


func set_info(msg: Dictionary) -> void:
	var t := PackedStringArray()
	var nm := str(msg.get("name", ""))
	t.append("%s  ·  %s  ·  nhóm %d" % [nm, "ONLINE" if bool(msg.get("online", false)) else "offline", int(msg.get("group", 1))])
	t.append("Level %d%s%s" % [int(msg.get("level", 0)),
		"  ·  BỊ BAN" if bool(msg.get("banned", false)) else "", "  ·  KHOÁ TÊN" if bool(msg.get("namelocked", false)) else ""])
	if bool(msg.get("online", false)):
		var sk: Dictionary = msg.get("skills", {})
		t.append("%s · HP %d/%d · Mana %d/%d · ML %d" % [VOC_NAME.get(int(msg.get("vocation", 0)), "?"), int(msg.get("hp", 0)), int(msg.get("max_hp", 0)),
			int(msg.get("mana", 0)), int(msg.get("max_mana", 0)), int(msg.get("maglevel", 0))])
		t.append("Fist %d · Club %d · Sword %d · Axe %d · Dist %d · Shield %d · Fish %d" % [int(sk.get("0", 10)), int(sk.get("1", 10)), int(sk.get("2", 10)),
			int(sk.get("3", 10)), int(sk.get("4", 10)), int(sk.get("5", 10)), int(sk.get("6", 10))])
		t.append("Gold %s · Bank %s · %s · %s (%d,%d)%s" % [UiKit.fmt_int(int(msg.get("gold", 0))), UiKit.fmt_int(int(msg.get("bank", 0))),
			"Premium" if bool(msg.get("premium", false)) else "Free", str(msg.get("map", "")), int(msg.get("x", 0)), int(msg.get("y", 0)),
			("  ·  MUTE %ds" % int(msg.get("muted", 0))) if int(msg.get("muted", 0)) > 0 else ""])
	info_lab.text = "\n".join(t)


func set_log(msg: Dictionary) -> void:
	for c in log_box.get_children():
		log_box.remove_child(c)
		c.queue_free()
	var rows: Array = msg.get("rows", [])
	if rows.is_empty():
		log_box.add_child(UiKit.lab("Chưa có thao tác nào.", 12, Color(0.4, 0.4, 0.45)))
		return
	for r in rows:
		var ts := Time.get_datetime_dict_from_unix_time(int(float(r.get("ts", 0))) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
		var l := UiKit.lab("%02d/%02d %02d:%02d  %s [%d]  %s → %s  %s\n      %s" % [ts.day, ts.month, ts.hour, ts.minute, str(r.get("actor", "")),
			int(r.get("group", 1)), str(r.get("cmd", "")), str(r.get("target", "")), str(r.get("args", "")), str(r.get("result", ""))], 11, Color(0.15, 0.15, 0.2))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		log_box.add_child(l)


func on_result(msg: Dictionary) -> void:
	var ok := bool(msg.get("ok", false))
	status_lab.visible = true
	status_lab.text = ("✔ " if ok else "✘ ") + str(msg.get("text", ""))
	status_lab.add_theme_color_override("font_color", Color(0.45, 0.85, 0.5) if ok else Color(1.0, 0.45, 0.4))
	if ok:
		refresh()
		if target_edit.text.strip_edges() != "":
			_info()


# ------------------------------------------------------------------ vẽ

func _fill_players() -> void:
	for c in list_box.get_children():
		list_box.remove_child(c)
		c.queue_free()
	var n := 0
	for p in players:
		var nm := str(p.get("name", ""))
		if _filter != "" and not nm.to_lower().contains(_filter):
			continue
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 28)
		b.text = "%s  Lv%d%s%s" % [nm, int(p.get("level", 0)), ("  [G%d]" % int(p.get("group", 1))) if int(p.get("group", 1)) > 1 else "",
			"  [mute]" if bool(p.get("muted", false)) else ""]
		b.tooltip_text = "%s · %s (%d,%d)" % [VOC_NAME.get(int(p.get("vocation", 0)), "?"), str(p.get("map", "")), int(p.get("x", 0)), int(p.get("y", 0))]
		b.pressed.connect(_pick.bind(nm))
		list_box.add_child(b)
		n += 1
	if n == 0:
		list_box.add_child(UiKit.lab("Không có ai.", 12, Color(0.4, 0.4, 0.45)))


func _pick(nm: String) -> void:
	target_edit.text = nm
	_info()


func _info() -> void:
	var nm := target_edit.text.strip_edges()
	if nm != "":
		request.emit({"op": "admin_info", "name": nm})


func _fill_cmds() -> void:
	for c in cmd_box.get_children():
		cmd_box.remove_child(c)
		c.queue_free()
	for cmd in CMD_ORDER:
		if not allowed.has(cmd):
			continue
		var d: Array = CMD_DEF[cmd]
		var b := RowKit.act_btn(str(d[0]), true, 78, str(d[1]), 30)
		b.pressed.connect(_select_cmd.bind(cmd))
		cmd_box.add_child(b)
	_select_cmd("")


func _select_cmd(cmd: String) -> void:
	sel_cmd = cmd
	form_ctrls.clear()
	for c in form_box.get_children():
		form_box.remove_child(c)
		c.queue_free()
	if cmd == "":
		form_box.add_child(UiKit.lab("Chọn một lệnh ở trên.", 12, Color(0.4, 0.4, 0.45)))
		return
	var d: Array = CMD_DEF[cmd]
	form_box.add_child(UiKit.lab("%s → %s" % [str(d[0]), target_edit.text.strip_edges() if target_edit.text.strip_edges() != "" else "(chưa chọn target)"], 13, Color(0.15, 0.15, 0.2)))
	for f in d[2]:
		var r := HBoxContainer.new()
		form_box.add_child(r)
		var lb := UiKit.lab(str(f[2]), 12, Color(0.15, 0.15, 0.2))
		lb.custom_minimum_size = Vector2(120, 0)
		r.add_child(lb)
		var ctl: Control
		match str(f[1]):
			"skill":
				var o := OptionButton.new()
				for s in SKILLS:
					o.add_item(s)
				ctl = o
			"group":
				var o2 := OptionButton.new()
				for g in GROUPS:
					o2.add_item(g)
				ctl = o2
			"check":
				var cb := CheckBox.new()
				cb.button_pressed = str(f[3]) == "1"
				ctl = cb
			_:
				var le := LineEdit.new()
				le.text = str(f[3])
				if str(f[1]) == "int":
					le.placeholder_text = "số"
				ctl = le
		ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(ctl)
		form_ctrls[str(f[0])] = [str(f[1]), ctl]
	run_btn = RowKit.act_btn("Thực hiện", true, 110, "danger" if str(d[1]) == "danger" else "primary", 32)
	run_btn.pressed.connect(_run)
	form_box.add_child(run_btn)


func _run() -> void:
	var nm := target_edit.text.strip_edges()
	if nm == "" or sel_cmd == "":
		status_lab.visible = true
		status_lab.text = "✘ Chưa chọn target hoặc lệnh."
		return
	var msg := {"op": "admin_cmd", "cmd": sel_cmd, "name": nm}
	for k in form_ctrls:
		var e: Array = form_ctrls[k]
		var ctl: Control = e[1]
		match str(e[0]):
			"int":
				msg[k] = int((ctl as LineEdit).text.strip_edges())
			"skill":
				msg[k] = SKILLS[(ctl as OptionButton).selected]
			"group":
				msg[k] = (ctl as OptionButton).selected + 1
			"check":
				msg[k] = (ctl as CheckBox).button_pressed
			_:
				msg[k] = (ctl as LineEdit).text.strip_edges()
	request.emit(msg)


func _broadcast() -> void:
	var t := bc_edit.text.strip_edges()
	if t == "":
		return
	request.emit({"op": "admin_cmd", "cmd": "broadcast", "text": t})
	bc_edit.clear()
