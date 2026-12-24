class_name AdminPanel
extends PanelContainer
## Panel ADMIN (dashboard GM / God). Chỉ hiện nút mở khi server báo `hello.admin >= 4`; quyền thật được server kiểm cho từng lệnh.
## Tab: Người chơi (danh sách online + ô Target + lệnh theo nhóm) · Server (broadcast, đếm quái, lưu/đóng/mở server, sinh/xoá quái, ban IP)
## · Thông số (chỉnh config game, chỉ God) · Nhật ký (admin_log có lọc + phân trang).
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
	"ip_ban": ["Ban IP", "danger", [["days", "int", "Số ngày", "1"], ["reason", "text", "Lý do", ""]]],
	"char_level": ["Đặt level", "primary", [["level", "int", "Level mới", "100"]]],
	"char_skill": ["Đặt skill", "primary", [["skill", "skillset", "Loại", "magic"], ["value", "int", "Giá trị mới", "50"]]],
	"char_bank": ["± Bank", "primary", [["amount", "int", "Số gold (âm = trừ)", "100000"]]],
	"char_unstuck": ["Gỡ kẹt", "primary", []],
	"item_add": ["+ Item", "primary", [["item", "text", "Tên hoặc id", ""], ["count", "int", "Số lượng", "1"]]],
	"item_take": ["− Item", "danger", [["item", "text", "Tên hoặc id", ""], ["count", "int", "Số lượng", "1"], ["where", "where", "Lấy từ", "backpack"]]],
	"acc_reset_pw": ["Đổi mật khẩu", "danger", [["password", "text", "Mật khẩu mới", ""]]],
	"acc_delete": ["Xoá tài khoản", "danger", [["confirm", "text", "Gõ lại tên nhân vật", ""]]],
}
const SKILLS_SET := ["magic", "fist", "club", "sword", "axe", "dist", "shield", "fish"]
const EVENT_PRESETS := [["Exp x2", "RATE_EXP", "2"], ["Exp x3", "RATE_EXP", "3"], ["Loot x2", "RATE_LOOT", "2"], ["Spawn x2", "RATE_SPAWN", "2"], ["Skill đảo x2", "ISLAND_SKILL_RATE", "2"]]
const CMD_ORDER := ["goto", "summon", "town", "kick", "mute", "namelock", "ban", "unban",
	"add_skill", "add_money", "give_item", "heal", "set_premium", "set_group", "ip_ban",
	"char_level", "char_skill", "char_bank", "char_unstuck", "item_add", "item_take", "acc_reset_pw", "acc_delete"]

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
var pvp_rows: Array = []
var pvp_filter: LineEdit
var pvp_only_on: CheckBox
var pvp_box: VBoxContainer
var pvp_info: Label
var srv_god_box: VBoxContainer      # các thẻ chỉ God thấy (tab Server)
var closed_lab: Label
var close_text_edit: LineEdit
var spawn_name_edit: LineEdit
var spawn_count_edit: LineEdit
var rm_radius_edit: LineEdit
var ip_edit: LineEdit
var ip_box: VBoxContainer
var cfg_box: VBoxContainer
var cfg_ctrls := {}
var log_page := 0
var log_total := 0
var log_size := 40
var log_actor: LineEdit
var log_cmd: LineEdit
var log_target: LineEdit
var log_days: LineEdit
var log_err: CheckBox
var log_info_lab: Label
var log_prev: Button
var log_next: Button
var warn_lab: Label
var inv_name: LineEdit
var inv_box: VBoxContainer
var trade_box: VBoxContainer
var cd_min_edit: LineEdit
var cd_text_edit: LineEdit
var cd_lab: Label
var ev_hours_edit: LineEdit
var ev_key_edit: LineEdit
var ev_val_edit: LineEdit
var ev_box: VBoxContainer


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
	for t in [["players", "Người chơi"], ["inv", "Đồ"], ["server", "Server"], ["events", "Sự kiện"], ["pvp", "PvP map"], ["cfg", "Thông số"], ["log", "Nhật ký"]]:
		var b := RowKit.tab(str(t[1]), t[0] == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(str(t[0])))
		trow.add_child(b)
		tab_btns[str(t[0])] = b
		if str(t[0]) == "cfg" or str(t[0]) == "events" or str(t[0]) == "pvp":
			b.visible = false      # chỉ hiện cho God (on_open)
	status_lab = UiKit.lab("", 12, Color(0.8, 0.5, 0.2))
	status_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lab.custom_minimum_size = Vector2(120, 0)
	status_lab.visible = false
	root.add_child(status_lab)
	warn_lab = UiKit.lab("", 12, Color(1.0, 0.45, 0.4))
	warn_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_lab.custom_minimum_size = Vector2(120, 0)
	warn_lab.visible = false
	root.add_child(warn_lab)
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	pages["players"] = _build_players()
	pages["inv"] = _build_inv()
	pages["server"] = _build_server()
	pages["events"] = _build_events()
	pages["pvp"] = _build_pvp()
	pages["cfg"] = _build_cfg()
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


func _card_vbox(parent: Control, title: String) -> VBoxContainer:
	var c := RowKit.card_box()
	parent.add_child(c)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 4)
	c.add_child(b)
	b.add_child(UiKit.lab(title, 13, Color(0.15, 0.15, 0.2)))
	return b


func _edit(ph: String, w := 0.0) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	if w > 0.0:
		e.custom_minimum_size = Vector2(w, 0)
	else:
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return e


## Nút gửi lệnh. Nút "danger" cần bấm 2 lần trong 3 giây (lần 1 đổi chữ thành "Chắc chắn?") để tránh bấm nhầm.
func _cmd_btn(text: String, kind: String, w: float, msg_fn: Callable) -> Button:
	var b := RowKit.act_btn(text, true, w, kind, 30)
	b.pressed.connect(func():
		if kind == "danger" and not _arm(b, text):
			return
		request.emit(msg_fn.call()))
	return b


## true = đã xác nhận (nút đang "armed" từ lần bấm trước); false = vừa armed, chờ bấm lần 2.
func _arm(b: Button, orig: String) -> bool:
	if bool(b.get_meta("armed", false)):
		b.set_meta("armed", false)
		b.text = orig
		return true
	b.set_meta("armed", true)
	b.text = "Chắc chắn?"
	get_tree().create_timer(3.0).timeout.connect(func():
		if is_instance_valid(b) and bool(b.get_meta("armed", false)):
			b.set_meta("armed", false)
			b.text = orig)
	return false


func _build_server() -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var b1 := _card_vbox(v, "Broadcast (hiện cho mọi người đang online)")
	var r1 := HBoxContainer.new()
	b1.add_child(r1)
	bc_edit = _edit("Nội dung thông báo...")
	bc_edit.max_length = 200
	bc_edit.text_submitted.connect(func(_t: String): _broadcast())
	r1.add_child(bc_edit)
	var bb := RowKit.act_btn("Gửi", true, 70, "primary", 30)
	bb.pressed.connect(_broadcast)
	r1.add_child(bb)
	var b2 := _card_vbox(v, "Đếm quái đang sống trên map (bỏ trống = map của bạn)")
	var r2 := HBoxContainer.new()
	b2.add_child(r2)
	map_edit = _edit("id map (vd: city)")
	r2.add_child(map_edit)
	r2.add_child(_cmd_btn("Đếm", "primary", 70, func(): return {"op": "admin_cmd", "cmd": "count_monsters", "map": map_edit.text.strip_edges()}))
	# --- các thẻ chỉ God (ẩn nếu không có quyền)
	srv_god_box = VBoxContainer.new()
	srv_god_box.add_theme_constant_override("separation", 8)
	v.add_child(srv_god_box)
	var b3 := _card_vbox(srv_god_box, "Công cụ server")
	closed_lab = UiKit.lab("Trạng thái: ...", 12, Color(0.15, 0.15, 0.2))
	b3.add_child(closed_lab)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 4)
	b3.add_child(r3)
	r3.add_child(_cmd_btn("Lưu tất cả", "primary", 90, func(): return {"op": "admin_cmd", "cmd": "save_all"}))
	close_text_edit = _edit("Lý do/thông báo khi đóng (tuỳ chọn)")
	close_text_edit.max_length = 120
	r3.add_child(close_text_edit)
	r3.add_child(_cmd_btn("Đóng server", "danger", 100, func(): return {"op": "admin_cmd", "cmd": "server_close", "text": close_text_edit.text.strip_edges()}))
	r3.add_child(_cmd_btn("Mở server", "primary", 90, func(): return {"op": "admin_cmd", "cmd": "server_open"}))
	b3.add_child(UiKit.lab("Đóng server: lưu + ngắt mọi người chơi thường; GM trở lên vẫn vào được.", 11, Color(0.4, 0.4, 0.45)))
	var b4 := _card_vbox(srv_god_box, "Quái (tại vị trí của bạn, map của bạn)")
	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 4)
	b4.add_child(r4)
	spawn_name_edit = _edit("Tên quái (vd: Rat)")
	r4.add_child(spawn_name_edit)
	spawn_count_edit = _edit("SL", 50)
	spawn_count_edit.text = "1"
	r4.add_child(spawn_count_edit)
	r4.add_child(_cmd_btn("Sinh quái", "primary", 90, func(): return {"op": "admin_cmd", "cmd": "spawn_monster", "name": spawn_name_edit.text.strip_edges(),
		"count": int(spawn_count_edit.text.strip_edges())}))
	var r5 := HBoxContainer.new()
	r5.add_theme_constant_override("separation", 4)
	b4.add_child(r5)
	r5.add_child(UiKit.lab("Xoá quái, bán kính (0 = cả map):", 12, Color(0.15, 0.15, 0.2)))
	rm_radius_edit = _edit("0", 60)
	rm_radius_edit.text = "0"
	r5.add_child(rm_radius_edit)
	r5.add_child(_cmd_btn("Xoá quái", "danger", 90, func(): return {"op": "admin_cmd", "cmd": "remove_monsters", "radius": int(rm_radius_edit.text.strip_edges())}))
	var b6 := _card_vbox(srv_god_box, "Ban IP đang hiệu lực (ban: chọn người ở tab Người chơi → Ban IP)")
	var r6 := HBoxContainer.new()
	r6.add_theme_constant_override("separation", 4)
	b6.add_child(r6)
	ip_edit = _edit("IP cần gỡ ban")
	r6.add_child(ip_edit)
	r6.add_child(_cmd_btn("Gỡ ban IP", "primary", 100, func(): return {"op": "admin_cmd", "cmd": "ip_unban", "ip": ip_edit.text.strip_edges()}))
	ip_box = VBoxContainer.new()
	ip_box.add_theme_constant_override("separation", 2)
	b6.add_child(ip_box)
	return sc


func _scroll_box(parent: Control) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


func _build_inv() -> Control:
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	var r := HBoxContainer.new()
	v.add_child(r)
	r.add_child(UiKit.lab("Nhân vật:", 13, Color(0.9, 0.9, 0.9)))
	inv_name = _edit("Tên nhân vật (online hoặc offline)")
	inv_name.text_submitted.connect(func(_t: String): _load_inv())
	r.add_child(inv_name)
	var b := RowKit.act_btn("Tải đồ", true, 70, "primary", 28)
	b.pressed.connect(_load_inv)
	r.add_child(b)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(card)
	var inner := VBoxContainer.new()
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(inner)
	var all := _scroll_box(inner)
	inv_box = VBoxContainer.new()
	inv_box.add_theme_constant_override("separation", 2)
	all.add_child(inv_box)
	trade_box = VBoxContainer.new()
	trade_box.add_theme_constant_override("separation", 2)
	all.add_child(trade_box)
	inv_box.add_child(UiKit.lab("Gõ tên (hoặc chọn người ở tab Người chơi) rồi bấm Tải đồ.", 12, Color(0.4, 0.4, 0.45)))
	return v


func _load_inv() -> void:
	var nm := inv_name.text.strip_edges()
	if nm == "":
		nm = target_edit.text.strip_edges()
		inv_name.text = nm
	if nm == "":
		return
	request.emit({"op": "admin_inv", "name": nm})
	request.emit({"op": "admin_trades", "name": nm})


func _build_events() -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var c1 := _card_vbox(v, "Đếm ngược bảo trì (tự broadcast mốc, hết giờ: lưu + đóng server)")
	cd_lab = UiKit.lab("Chưa hẹn giờ.", 12, Color(0.15, 0.15, 0.2))
	c1.add_child(cd_lab)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 4)
	c1.add_child(r1)
	cd_min_edit = _edit("Phút", 60)
	cd_min_edit.text = "10"
	r1.add_child(cd_min_edit)
	cd_text_edit = _edit("Lý do/thông báo (tuỳ chọn)")
	cd_text_edit.max_length = 100
	r1.add_child(cd_text_edit)
	r1.add_child(_cmd_btn("Hẹn đóng", "danger", 90, func(): return {"op": "admin_cmd", "cmd": "server_countdown", "minutes": int(cd_min_edit.text.strip_edges()), "text": cd_text_edit.text.strip_edges()}))
	r1.add_child(_cmd_btn("Huỷ", "primary", 60, func(): return {"op": "admin_cmd", "cmd": "countdown_cancel"}))
	var c2 := _card_vbox(v, "Sự kiện có hạn (tự trả về giá trị cũ khi hết giờ)")
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 4)
	c2.add_child(r2)
	r2.add_child(UiKit.lab("Kéo dài (giờ):", 12, Color(0.15, 0.15, 0.2)))
	ev_hours_edit = _edit("giờ", 60)
	ev_hours_edit.text = "2"
	r2.add_child(ev_hours_edit)
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 4)
	fl.add_theme_constant_override("v_separation", 4)
	c2.add_child(fl)
	for pr in EVENT_PRESETS:
		var key := str(pr[1])
		var val := str(pr[2])
		fl.add_child(_cmd_btn(str(pr[0]), "primary", 100, func(): return {"op": "admin_cmd", "cmd": "event_start", "key": key, "value": val, "hours": ev_hours_edit.text.strip_edges()}))
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 4)
	c2.add_child(r3)
	ev_key_edit = _edit("KHOÁ (vd: RATE_EXP)")
	r3.add_child(ev_key_edit)
	ev_val_edit = _edit("Giá trị", 80)
	r3.add_child(ev_val_edit)
	r3.add_child(_cmd_btn("Bắt đầu", "primary", 80, func(): return {"op": "admin_cmd", "cmd": "event_start", "key": ev_key_edit.text.strip_edges(), "value": ev_val_edit.text.strip_edges(), "hours": ev_hours_edit.text.strip_edges()}))
	var c3 := _card_vbox(v, "Sự kiện đang chạy")
	ev_box = VBoxContainer.new()
	ev_box.add_theme_constant_override("separation", 2)
	c3.add_child(ev_box)
	return sc


## Tab PvP map: bật/tắt PvP từng map (lệnh pvp_map, lưu DB, có hiệu lực ngay, không cần restart).
func _build_pvp() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pvp_info = UiKit.lab("", 12, Color(0.15, 0.15, 0.2))
	pvp_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvp_info.custom_minimum_size = Vector2(120, 0)
	v.add_child(pvp_info)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	v.add_child(r)
	pvp_filter = _edit("Lọc theo tên / id map")
	pvp_filter.text_changed.connect(func(_t): _fill_pvp())
	r.add_child(pvp_filter)
	pvp_only_on = CheckBox.new()
	pvp_only_on.text = "Chỉ map đang PvP"
	pvp_only_on.toggled.connect(func(_b): _fill_pvp())
	r.add_child(pvp_only_on)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	pvp_box = VBoxContainer.new()
	pvp_box.add_theme_constant_override("separation", 3)
	pvp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pvp_box)
	return v


## Gói admin_pvp: danh sách mọi map + trạng thái PvP.
func set_pvp(msg: Dictionary) -> void:
	pvp_rows = msg.get("rows", [])
	var on_n := 0
	for r in pvp_rows:
		if bool(r.get("on", false)):
			on_n += 1
	pvp_info.text = "%d map đang PvP / %d map. Bật là đánh nhau được + áp skull ngay (người trong map được báo). Thành phố/PZ không bật được. Người chơi cần level >= %d." % [on_n, pvp_rows.size(), int(msg.get("min_level", 20))]
	_fill_pvp()


func _fill_pvp() -> void:
	if pvp_box == null:
		return
	for c in pvp_box.get_children():
		pvp_box.remove_child(c)
		c.queue_free()
	var f := pvp_filter.text.strip_edges().to_lower()
	var shown := 0
	for r in pvp_rows:
		var on := bool(r.get("on", false))
		if pvp_only_on.button_pressed and not on:
			continue
		var mid := str(r.get("id", ""))
		var nm := str(r.get("name", mid))
		if f != "" and not (nm.to_lower().contains(f) or mid.to_lower().contains(f)):
			continue
		shown += 1
		var pz := bool(r.get("pz", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		pvp_box.add_child(row)
		var tag := ""
		if pz:
			tag = "  [thành phố/PZ]"
		elif bool(r.get("override", false)):
			tag = "  [admin đặt bởi %s]" % str(r.get("by", ""))
		elif bool(r.get("cfg", false)):
			tag = "  [mặc định config]"
		var lb := UiKit.lab("%s%s  (%s)%s" % ["● " if on else "○ ", nm, mid, tag], 12, Color(0.75, 0.15, 0.1) if on else Color(0.15, 0.15, 0.2))
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.clip_text = true
		row.add_child(lb)
		if pz:
			continue
		var want := not on
		row.add_child(_cmd_btn("Tắt PvP" if on else "Bật PvP", "danger" if not on else "primary", 84, func(): return {"op": "admin_cmd", "cmd": "pvp_map", "map": mid, "on": want}))
	if shown == 0:
		pvp_box.add_child(UiKit.lab("Không có map nào khớp.", 12, Color(0.4, 0.4, 0.45)))


func _build_cfg() -> Control:
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	var hl := UiKit.lab("Thông số game (lưu lại, giữ sau khi khởi động lại server)", 12, Color(0.15, 0.15, 0.2))
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(hl)
	hr.add_child(_cmd_btn("Đặt lại tất cả", "danger", 110, func(): return {"op": "admin_cmd", "cmd": "cfg_reset", "key": "*"}))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	cfg_box = VBoxContainer.new()
	cfg_box.add_theme_constant_override("separation", 3)
	cfg_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cfg_box)
	return card


func _build_log() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 4)
	v.add_child(fr)
	log_actor = _edit("Người làm")
	log_cmd = _edit("Lệnh")
	log_target = _edit("Đối tượng")
	log_days = _edit("Ngày", 56)
	for e in [log_actor, log_cmd, log_target, log_days]:
		(e as LineEdit).text_submitted.connect(func(_t: String): _log_search())
		fr.add_child(e)
	log_err = CheckBox.new()
	log_err.text = "Chỉ lỗi"
	fr.add_child(log_err)
	var fb := RowKit.act_btn("Lọc", true, 56, "primary", 28)
	fb.pressed.connect(_log_search)
	fr.add_child(fb)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(sc)
	log_box = VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 2)
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(log_box)
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 8)
	v.add_child(pr)
	log_prev = RowKit.act_btn("< Trước", true, 80, "primary", 26)
	log_prev.pressed.connect(func(): _log_go(log_page - 1))
	pr.add_child(log_prev)
	log_info_lab = UiKit.lab("", 12, Color(0.8, 0.8, 0.85))
	pr.add_child(log_info_lab)
	log_next = RowKit.act_btn("Sau >", true, 80, "primary", 26)
	log_next.pressed.connect(func(): _log_go(log_page + 1))
	pr.add_child(log_next)
	return v


func _log_search() -> void:
	_log_go(0)


func _log_go(pg: int) -> void:
	log_page = maxi(0, pg)
	request.emit({"op": "admin_log", "n": log_size, "page": log_page, "actor": log_actor.text.strip_edges(), "cmd": log_cmd.text.strip_edges(),
		"target": log_target.text.strip_edges(), "days": int(log_days.text.strip_edges()), "only_err": log_err.button_pressed})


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
		_log_go(log_page)
	elif tab == "inv":
		_load_inv()
	elif tab == "cfg" or tab == "server" or tab == "events" or tab == "pvp":
		_ask_god_data()


func _ask_god_data() -> void:
	if group >= GOD_MIN:
		request.emit({"op": "admin_cfg"})
		request.emit({"op": "admin_ips"})
		request.emit({"op": "admin_events"})
		if tab == "pvp":
			request.emit({"op": "admin_pvp"})


func _set_tab(t: String) -> void:
	tab = t
	for k in tab_btns:
		(tab_btns[k] as Button).set_pressed_no_signal(k == t)
	for k in pages:
		(pages[k] as Control).visible = (k == t)
	if t == "log":
		_log_go(0)
	elif t == "inv":
		if inv_name.text.strip_edges() == "":
			inv_name.text = target_edit.text.strip_edges()
		_load_inv()
	elif t == "cfg" or t == "server" or t == "events" or t == "pvp":
		_ask_god_data()


# ------------------------------------------------------------------ gói từ server

func on_open(msg: Dictionary) -> void:
	group = int(msg.get("group", 1))
	group_name = str(msg.get("group_name", ""))
	allowed = msg.get("cmds", [])
	title_lab.text = "Admin — %s" % group_name
	(tab_btns["cfg"] as Button).visible = allowed.has("cfg_set")
	srv_god_box.visible = allowed.has("save_all")
	(tab_btns["events"] as Button).visible = allowed.has("event_start")
	(tab_btns["pvp"] as Button).visible = allowed.has("pvp_map")
	var warns: Array = msg.get("warns", [])
	warn_lab.visible = not warns.is_empty()
	warn_lab.text = "⚠ " + "\n⚠ ".join(warns) if not warns.is_empty() else ""
	_fill_cmds()
	_ask_god_data()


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
	log_page = int(msg.get("page", 0))
	log_total = int(msg.get("total", 0))
	log_size = maxi(1, int(msg.get("size", log_size)))
	var pages_n := maxi(1, int(ceil(float(log_total) / float(log_size))))
	log_info_lab.text = "Trang %d/%d · %d dòng" % [log_page + 1, pages_n, log_total]
	log_prev.disabled = log_page <= 0
	log_next.disabled = log_page + 1 >= pages_n
	var rows: Array = msg.get("rows", [])
	if rows.is_empty():
		log_box.add_child(UiKit.lab("Không có thao tác nào khớp.", 12, Color(0.4, 0.4, 0.45)))
		return
	for r in rows:
		var ts := Time.get_datetime_dict_from_unix_time(int(float(r.get("ts", 0))) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
		var l := UiKit.lab("%02d/%02d %02d:%02d  %s [%d]  %s → %s  %s\n      %s" % [ts.day, ts.month, ts.hour, ts.minute, str(r.get("actor", "")),
			int(r.get("group", 1)), str(r.get("cmd", "")), str(r.get("target", "")), str(r.get("args", "")), str(r.get("result", ""))], 11, Color(0.15, 0.15, 0.2))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		log_box.add_child(l)


## Gói admin_cfg: danh sách thông số + trạng thái đóng server.
func set_cfg(msg: Dictionary) -> void:
	var closed := bool(msg.get("closed", false))
	closed_lab.text = "Trạng thái: %s" % (("ĐÓNG — " + str(msg.get("closed_text", ""))) if closed else "đang MỞ")
	for c in cfg_box.get_children():
		cfg_box.remove_child(c)
		c.queue_free()
	cfg_ctrls.clear()
	var grp := ""
	for r in msg.get("rows", []):
		if str(r.get("group", "")) != grp:
			grp = str(r.get("group", ""))
			var gl := UiKit.lab(grp, 13, Color(0.35, 0.25, 0.1))
			cfg_box.add_child(gl)
		var key := str(r.get("key", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		cfg_box.add_child(row)
		var lb := UiKit.lab(str(r.get("label", key)), 12, Color(0.15, 0.15, 0.2) if not bool(r.get("changed", false)) else Color(0.7, 0.3, 0.0))
		lb.custom_minimum_size = Vector2(210, 0)
		lb.tooltip_text = "%s\n%s" % [key, str(r.get("note", ""))]
		row.add_child(lb)
		var ctl: Control
		if str(r.get("type", "")) == "bool":
			var cb := CheckBox.new()
			cb.button_pressed = bool(r.get("value", false))
			ctl = cb
		else:
			var le := LineEdit.new()
			le.text = _num_text(r.get("value", 0))
			le.custom_minimum_size = Vector2(90, 0)
			le.alignment = HORIZONTAL_ALIGNMENT_RIGHT
			ctl = le
		row.add_child(ctl)
		cfg_ctrls[key] = [str(r.get("type", "")), ctl]
		var dl := UiKit.lab("mặc định " + _num_text(r.get("default", 0)) if str(r.get("type", "")) != "bool" else ("mặc định " + ("bật" if bool(r.get("default", false)) else "tắt")),
			11, Color(0.4, 0.4, 0.45))
		dl.custom_minimum_size = Vector2(100, 0)
		row.add_child(dl)
		var nl := UiKit.lab(str(r.get("note", "")), 11, Color(0.4, 0.4, 0.45))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		row.add_child(nl)
		row.add_child(_cmd_btn("Lưu", "primary", 50, _cfg_msg.bind(key)))
		var rb := _cmd_btn("↺", "primary", 32, func(): return {"op": "admin_cmd", "cmd": "cfg_reset", "key": key})
		rb.tooltip_text = "Về mặc định"
		row.add_child(rb)


func _num_text(v) -> String:
	if typeof(v) == TYPE_FLOAT:
		return ("%d" % int(v)) if is_equal_approx(v, round(v)) else ("%.2f" % v).rstrip("0").rstrip(".")
	return str(v)


func _cfg_msg(key: String) -> Dictionary:
	var e: Array = cfg_ctrls[key]
	var val
	if str(e[0]) == "bool":
		val = (e[1] as CheckBox).button_pressed
	else:
		val = (e[1] as LineEdit).text.strip_edges()
	return {"op": "admin_cmd", "cmd": "cfg_set", "key": key, "value": val}


## Gói admin_inv: trang bị / túi / kho / Bank của một nhân vật (+ nút lấy đồ nếu có quyền).
func set_inv(msg: Dictionary) -> void:
	for c in inv_box.get_children():
		inv_box.remove_child(c)
		c.queue_free()
	var nm := str(msg.get("name", ""))
	inv_name.text = nm
	inv_box.add_child(UiKit.lab("%s — %s · Bank %s gold" % [nm, "ONLINE" if bool(msg.get("online", false)) else "offline", str(int(msg.get("bank", 0)))], 13, Color(0.15, 0.15, 0.2)))
	var can_take := allowed.has("item_take")
	inv_box.add_child(UiKit.lab("Trang bị", 12, Color(0.35, 0.25, 0.1)))
	var eq: Array = msg.get("equip", [])
	if eq.is_empty():
		inv_box.add_child(UiKit.lab("  (trống)", 11, Color(0.4, 0.4, 0.45)))
	for e in eq:
		inv_box.add_child(UiKit.lab("  %s: %s%s" % [str(e.get("slot", "")), str(e.get("name", "")), (" x%d" % int(e.get("n", 1))) if int(e.get("n", 1)) > 1 else ""], 11, Color(0.15, 0.15, 0.2)))
	_inv_section("Túi (backpack)", msg.get("backpack", []), nm, "backpack", can_take)
	_inv_section("Kho (depot)", msg.get("depot", []), nm, "depot", can_take)


func _inv_section(title: String, rows: Array, nm: String, where: String, can_take: bool) -> void:
	inv_box.add_child(UiKit.lab("%s — %d loại" % [title, rows.size()], 12, Color(0.35, 0.25, 0.1)))
	if rows.is_empty():
		inv_box.add_child(UiKit.lab("  (trống)", 11, Color(0.4, 0.4, 0.45)))
	for r in rows:
		var row := HBoxContainer.new()
		inv_box.add_child(row)
		var lb := UiKit.lab("  %s%s  x%d" % [(str(r.get("city", "")) + " · ") if r.has("city") else "", str(r.get("name", "")), int(r.get("n", 0))], 11, Color(0.15, 0.15, 0.2))
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.clip_text = true
		row.add_child(lb)
		if can_take:
			var iid := int(r.get("id", 0))
			var n := int(r.get("n", 0))
			row.add_child(_cmd_btn("Lấy hết", "danger", 76, func(): return {"op": "admin_cmd", "cmd": "item_take", "name": nm, "item": str(iid), "count": n, "where": where}))


## Gói admin_trades: lịch sử Chợ + thao tác admin lên đồ/tiền của nhân vật.
func set_trades(msg: Dictionary) -> void:
	for c in trade_box.get_children():
		trade_box.remove_child(c)
		c.queue_free()
	var off := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	trade_box.add_child(UiKit.lab("Giao dịch Chợ gần đây", 12, Color(0.35, 0.25, 0.1)))
	var mk: Array = msg.get("market", [])
	if mk.is_empty():
		trade_box.add_child(UiKit.lab("  (chưa có)", 11, Color(0.4, 0.4, 0.45)))
	for r in mk:
		var t := Time.get_datetime_dict_from_unix_time(int(float(r.get("ts", 0))) + off)
		trade_box.add_child(UiKit.lab("  %02d/%02d %02d:%02d  %s %dx %s @ %d  [%s]" % [t.day, t.month, t.hour, t.minute, str(r.get("kind", "")), int(r.get("n", 0)), str(r.get("item", "")), int(r.get("price", 0)), str(r.get("state", ""))], 11, Color(0.15, 0.15, 0.2)))
	trade_box.add_child(UiKit.lab("Thao tác admin lên nhân vật này", 12, Color(0.35, 0.25, 0.1)))
	var ad: Array = msg.get("admin", [])
	if ad.is_empty():
		trade_box.add_child(UiKit.lab("  (chưa có)", 11, Color(0.4, 0.4, 0.45)))
	for r in ad:
		var t2 := Time.get_datetime_dict_from_unix_time(int(float(r.get("ts", 0))) + off)
		var l := UiKit.lab("  %02d/%02d %02d:%02d  %s: %s — %s" % [t2.day, t2.month, t2.hour, t2.minute, str(r.get("actor", "")), str(r.get("cmd", "")), str(r.get("result", ""))], 11, Color(0.15, 0.15, 0.2))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		trade_box.add_child(l)


## Gói admin_events: đếm ngược + sự kiện đang chạy.
func set_events(msg: Dictionary) -> void:
	var cd = msg.get("countdown", null)
	if cd == null:
		cd_lab.text = "Chưa hẹn giờ đóng server."
	else:
		var left := maxi(0, int(float(cd.get("end", 0)) - Time.get_unix_time_from_system()))
		cd_lab.text = "Đóng server sau ~%d phút %d giây (hẹn bởi %s)%s" % [left / 60, left % 60, str(cd.get("by", "")), (" — " + str(cd.get("text", ""))) if str(cd.get("text", "")) != "" else ""]
	for c in ev_box.get_children():
		ev_box.remove_child(c)
		c.queue_free()
	var rows: Array = msg.get("rows", [])
	if rows.is_empty():
		ev_box.add_child(UiKit.lab("Không có sự kiện nào đang chạy.", 11, Color(0.4, 0.4, 0.45)))
	for r in rows:
		var row := HBoxContainer.new()
		ev_box.add_child(row)
		var left2 := maxi(0, int(float(r.get("ends_at", 0)) - Time.get_unix_time_from_system()))
		var lb := UiKit.lab("%s = %s (gốc %s) · còn %dg%02dp · bởi %s" % [str(r.get("label", "")), _num_text(r.get("value", 0)), _num_text(r.get("orig", 0)), left2 / 3600, (left2 % 3600) / 60, str(r.get("by", ""))], 11, Color(0.15, 0.15, 0.2))
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.clip_text = true
		row.add_child(lb)
		var key := str(r.get("key", ""))
		row.add_child(_cmd_btn("Dừng", "danger", 60, func(): return {"op": "admin_cmd", "cmd": "event_stop", "key": key}))


## Gói admin_ips: danh sách IP đang bị ban.
func set_ips(msg: Dictionary) -> void:
	for c in ip_box.get_children():
		ip_box.remove_child(c)
		c.queue_free()
	var rows: Array = msg.get("rows", [])
	if rows.is_empty():
		ip_box.add_child(UiKit.lab("Chưa có IP nào bị ban.", 11, Color(0.4, 0.4, 0.45)))
		return
	for r in rows:
		var ts := Time.get_datetime_dict_from_unix_time(int(float(r.get("expires_at", 0))) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.text = "%s  · tới %02d/%02d %02d:%02d · %s (bởi %s)" % [str(r.get("ip", "")), ts.day, ts.month, ts.hour, ts.minute, str(r.get("reason", "")), str(r.get("by", ""))]
		var ip := str(r.get("ip", ""))
		b.pressed.connect(func(): ip_edit.text = ip)
		ip_box.add_child(b)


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
			"skillset":
				var o3 := OptionButton.new()
				for s2 in SKILLS_SET:
					o3.add_item(s2)
				ctl = o3
			"where":
				var o4 := OptionButton.new()
				o4.add_item("backpack")
				o4.add_item("depot")
				ctl = o4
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
	var danger := str(d[1]) == "danger"
	run_btn = RowKit.act_btn("Thực hiện", true, 110, "danger" if danger else "primary", 32)
	run_btn.pressed.connect(func():
		if danger and not _arm(run_btn, "Thực hiện"):
			return
		_run())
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
			"skillset":
				msg[k] = SKILLS_SET[(ctl as OptionButton).selected]
			"where":
				msg[k] = "depot" if (ctl as OptionButton).selected == 1 else "backpack"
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
