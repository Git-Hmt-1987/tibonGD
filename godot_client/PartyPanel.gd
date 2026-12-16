class_name PartyPanel
extends PanelContainer
## Panel Party (server party.py). Nằm cột trái ngay dưới khối HP/Mana. Thiết kế lại 15/12/2026 theo mẫu:
##   Dòng 1: "PARTY (n)"  ·  pill "EXP ●" (bật/tắt chia EXP, chỉ leader bấm) · ⚙ Setting (leader) hoặc "Rời" (thành viên) · X
##   Dòng 2: dải vàng  "✦ EXP +20% · …"
##   Thân  : mỗi thành viên = avatar tròn + huy hiệu Lv · Tên (nghề) [Chuyển key][Kick] · thanh HP · thanh MP · "EXP: 83.4%"
##   ⚙ mở khung Setting (chỉ leader): Mời · Rời party · Giải tán · ai đang được/không được chia EXP.
## Nhận gói `party`: {id|null, leader, share, min_level, bonus, members:[{id,name,level,vocation,hp,max_hp,mana,max_mana,map,leader,exp_pct,share_st}], invites:[tên], share_active, share_why}
## và `party_invite {from, party, ttl}` / `party_invite_end {party}`. Panel chỉ gửi yêu cầu (signal `action`), server kiểm mọi luật rồi gửi lại trạng thái.
## Icon riêng (tuỳ chọn, đặt ở assets/icons/buttons/): party_key.png (chuyển leader), party_kick.png (đuổi). Thiếu file -> chữ L / X.

signal action(op: String, args: Dictionary)

const VOC_FULL := {1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const ICON_DIR := "res://assets/icons/buttons/"
const COL_NAME := Color("#fff1d0")
const COL_FAR := Color(0.6, 0.58, 0.55)
const COL_GOLD := Color("#f6d27a")
const WHY := {"ok": "được chia EXP", "level": "chênh level quá lớn", "far": "ở quá xa leader", "inactive": "chưa đánh/hồi máu gần đây", "empty": "party chưa đủ người"}

var data: Dictionary = {}
var invites: Dictionary = {}        # party id (int) -> {"from": String, "until": int msec}
var my_id := ""
var _title: Label
var _exp_pill: AutoPill
var _gear: GearBtn
var _leave_head: Button
var _bonus_strip: PanelContainer
var _bonus_lab: Label
var _setting_box: PanelContainer
var _share_lab: Label
var _members_box: VBoxContainer
var _rows: Dictionary = {}          # member id -> {"name","voc","avatar","lv","hp","mp","exp","card"}
var _sig := ""
var _empty_lab: Label
var _pending_box: VBoxContainer
var _pending_sig := "-"
var _inv_box: VBoxContainer
var _inv_sig := "-"
var _name_edit: LineEdit
var _invite_row: HBoxContainer
var _leave_btn: Button
var _disband_btn: Button
var _setting_open := false
var _armed := ""


func build() -> void:
	visible = false
	custom_minimum_size = Vector2(0, 0)
	add_theme_stylebox_override("panel", UiKit.panel_style())
	UiKit.block_world(self)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	# ---- dòng 1: tiêu đề + pill EXP + setting/rời + đóng
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	_title = UiKit.title("PARTY", 12)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_exp_pill = AutoPill.new()   # cùng kiểu nút Auto: chữ + đèn sáng bật / tắt
	_exp_pill.configure("EXP", "Bật/tắt chia EXP trong party (chỉ leader)", false)
	_exp_pill.toggled.connect(func(on: bool): action.emit("party_share", {"on": on}))
	head.add_child(_exp_pill)
	_gear = GearBtn.new()
	_gear.tooltip_text = "Setting party: mời, rời, giải tán, ai được chia EXP"
	_gear.pressed.connect(_toggle_setting)
	head.add_child(_gear)
	_leave_head = RowKit.act_btn("Rời", true, 44, "danger", 22)
	_leave_head.tooltip_text = "Rời party"
	_leave_head.add_theme_font_size_override("font_size", 11)
	_leave_head.pressed.connect(func(): action.emit("party_leave", {}))
	head.add_child(_leave_head)
	var x := Button.new()
	x.text = "X"
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(hide_panel)
	head.add_child(x)
	_slim_head.call_deferred(head)   # sau khi UiKit.head_sep tạo kiểu chip (chạy deferred) mới thu gọn được
	call_deferred("_slim_head", head)
	# ---- dòng 2: dải EXP +%
	_bonus_strip = PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.2, 0.15, 0.07, 0.92)
	bs.set_corner_radius_all(6)
	bs.set_border_width_all(1)
	bs.border_color = Color("#a98650")
	bs.content_margin_left = 8
	bs.content_margin_right = 8
	bs.content_margin_top = 2
	bs.content_margin_bottom = 2
	_bonus_strip.add_theme_stylebox_override("panel", bs)
	v.add_child(_bonus_strip)
	_bonus_lab = UiKit.lab_raw("", 12, COL_GOLD)
	_bonus_lab.add_theme_font_override("font", UiKit.bold_font())
	_bonus_lab.clip_text = true
	_bonus_lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bonus_strip.add_child(_bonus_lab)
	# ---- khung Setting (leader): ⚙ bật/tắt
	_setting_box = PanelContainer.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = Color(0.1, 0.085, 0.07, 0.9)
	ss.set_corner_radius_all(8)
	ss.set_border_width_all(1)
	ss.border_color = Color("#6e5a3a")
	ss.set_content_margin_all(8)
	_setting_box.add_theme_stylebox_override("panel", ss)
	v.add_child(_setting_box)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	_setting_box.add_child(sv)
	_invite_row = HBoxContainer.new()
	_invite_row.add_theme_constant_override("separation", 6)
	sv.add_child(_invite_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Tên người chơi"
	_name_edit.max_length = 20
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 12)
	_name_edit.custom_minimum_size = Vector2(0, 28)
	_name_edit.text_submitted.connect(func(_t): _on_invite())
	_invite_row.add_child(_name_edit)
	var inv_btn := RowKit.act_btn("Mời", true, 56, "primary", 28)
	inv_btn.pressed.connect(_on_invite)
	_invite_row.add_child(inv_btn)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	sv.add_child(foot)
	_leave_btn = RowKit.act_btn("Rời party", true, 80, "plain", 28)
	_leave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leave_btn.pressed.connect(func(): action.emit("party_leave", {}))
	foot.add_child(_leave_btn)
	_disband_btn = RowKit.act_btn("Giải tán", true, 80, "danger", 28)
	_disband_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_disband_btn.pressed.connect(_on_disband)
	foot.add_child(_disband_btn)
	_pending_box = VBoxContainer.new()
	sv.add_child(_pending_box)
	_share_lab = UiKit.lab_raw("", 11, Color(0.85, 0.8, 0.7))
	_share_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_share_lab.custom_minimum_size = Vector2(120, 0)   # label tự xuống dòng PHẢI có bề rộng tối thiểu
	sv.add_child(_share_lab)
	# ---- thân: thành viên
	_members_box = VBoxContainer.new()
	_members_box.add_theme_constant_override("separation", 4)
	v.add_child(_members_box)
	_empty_lab = UiKit.lab("Bạn chưa ở trong party. Nhập tên người chơi để mời (hoặc chuột phải vào người chơi).", 11, Color(0.75, 0.78, 0.85))
	_empty_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_lab.custom_minimum_size = Vector2(120, 0)
	v.add_child(_empty_lab)
	_inv_box = VBoxContainer.new()
	v.add_child(_inv_box)
	var t := Timer.new()           # hết hạn lời mời nhận được (server chỉ đẩy `party` khi đang ở party)
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)
	_refresh()


func show_panel() -> void:
	visible = true
	_refresh()


func hide_panel() -> void:
	visible = false


func toggle() -> void:
	if visible:
		hide_panel()
	else:
		show_panel()


## Gói `party` từ server.
func set_state(msg: Dictionary) -> void:
	data = msg
	_armed = ""
	_refresh()


## Gói `party_invite`: lưu lời mời, tự mở panel.
func add_invite(party_id: int, from: String, ttl: int) -> void:
	invites[party_id] = {"from": from, "until": Time.get_ticks_msec() + ttl * 1000}
	visible = true
	_refresh()


func end_invite(party_id: int) -> void:
	invites.erase(party_id)
	_refresh()


func in_party() -> bool:
	return data.get("id") != null


func is_leader() -> bool:
	return in_party() and str(data.get("leader", "")) == my_id


func _toggle_setting() -> void:
	_setting_open = not _setting_open
	_refresh()


func _on_invite() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		return
	action.emit("party_invite", {"name": n})
	_name_edit.clear()
	_name_edit.release_focus()


func _on_disband() -> void:
	if _armed != "disband":
		_armed = "disband"          # giải tán không hoàn tác: bấm 2 lần
		_refresh()
		return
	_armed = ""
	action.emit("party_disband", {})


func _tick() -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	for pid in invites.keys():
		if int(invites[pid]["until"]) <= now:
			invites.erase(pid)
			changed = true
	if changed:
		_refresh()


# ---------- vẽ ----------

var _stale := false

func _flush_stale() -> void:
	if _stale and is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	if _title == null:
		return
	if not is_visible_in_tree():
		_stale = true   # đang đóng: chỉ đánh dấu, dựng lại khi mở (server đẩy trạng thái liên tục, dựng khi đóng là phí)
		if not visibility_changed.is_connected(_flush_stale):
			visibility_changed.connect(_flush_stale)
		return
	_stale = false
	var inp := in_party()
	var lead := is_leader()
	var members: Array = data.get("members", []) if inp else []
	_title.text = ("PARTY (%d)" % members.size()) if inp else "PARTY"
	_empty_lab.visible = not inp
	_members_box.visible = inp
	_bonus_strip.visible = inp
	_exp_pill.visible = inp
	_gear.visible = lead
	_leave_head.visible = inp and not lead
	if inp:
		var on := bool(data.get("share", false))
		_exp_pill.set_pressed_no_signal(on)
		_exp_pill.set_interactive(lead)
		_exp_pill.tooltip_text = "Chia EXP: %s%s" % ["BẬT" if on else "TẮT", "" if lead else " (chỉ leader đổi được)"]
		_refresh_bonus(on)
	# Setting: leader bấm ⚙ mới mở; chưa có party thì luôn hiện khung mời (để lập party)
	var show_set := (not inp) or (lead and _setting_open)
	_setting_box.visible = show_set
	_leave_btn.visible = inp
	_disband_btn.visible = lead
	_disband_btn.text = "Chắc chắn?" if _armed == "disband" else "Giải tán"
	_refresh_share_info(members, inp)
	_refresh_members(members, lead)
	_refresh_pending(data.get("invites", []) if lead else [])
	_refresh_received()


## Dòng 2: "✦ EXP +20% · ĐANG CHIA" (hoặc lý do chưa chia / tắt).
func _refresh_bonus(on: bool) -> void:
	var pct := int(round((float(data.get("bonus", 1.0)) - 1.0) * 100.0))
	var t := "✦ EXP +%d%%" % pct
	if on and bool(data.get("share_active", false)):
		t += "  ·  Đang chia EXP"
		_bonus_lab.add_theme_color_override("font_color", COL_GOLD)
	elif on:
		t += "  ·  Chưa chia: %s" % str(data.get("share_why", ""))
		_bonus_lab.add_theme_color_override("font_color", Color("#e9a26a"))
	else:
		t += "  ·  Chia EXP tắt"
		_bonus_lab.add_theme_color_override("font_color", Color(0.72, 0.66, 0.55))
	_bonus_lab.text = t
	_bonus_lab.tooltip_text = "Thưởng EXP theo số nghề khác nhau trong party (tối đa 4 nghề).\nChia EXP cho người từ Lv %d trở lên." % int(data.get("min_level", 0))


## Setting: ai đang được / không được chia EXP (server tính share_st từng người).
func _refresh_share_info(members: Array, inp: bool) -> void:
	if not inp:
		_share_lab.text = ""
		_share_lab.visible = false
		return
	_share_lab.visible = true
	var lines: Array = ["Chia EXP cho người từ Lv %d trở lên:" % int(data.get("min_level", 0))]
	for m in members:
		var st := str(m.get("share_st", "ok"))
		lines.append("%s %s (Lv %d) — %s" % ["✔" if st == "ok" else "✘", str(m.get("name", "?")), int(m.get("level", 1)), str(WHY.get(st, st))])
	_share_lab.text = "\n".join(lines)


func _refresh_members(members: Array, lead: bool) -> void:
	var ids: Array = []
	for m in members:
		ids.append("%s:%s" % [str(m.get("id", "")), str(m.get("vocation", ""))])
	var sig := ",".join(ids) + "|" + str(data.get("leader", "")) + "|" + str(lead)
	if sig != _sig:       # đổi thành phần: dựng lại thẻ; còn lại chỉ cập nhật số (không nháy, không mất click)
		_sig = sig
		for c in _members_box.get_children():
			c.queue_free()
		_rows.clear()
		for m in members:
			_build_row(m, lead)
	var my_map := ""
	for m in members:
		if str(m.get("id", "")) == my_id:
			my_map = str(m.get("map", ""))
	for m in members:
		var r: Dictionary = _rows.get(str(m.get("id", "")), {})
		if r.is_empty():
			continue
		var far := str(m.get("map", "")) != my_map
		var nm: Label = r["name"]
		nm.text = str(m.get("name", "?"))
		nm.add_theme_color_override("font_color", COL_FAR if far else COL_NAME)
		(r["voc"] as Label).text = "(%s)%s" % [str(VOC_FULL.get(int(m.get("vocation", 0)), "")), " · xa" if far else ""]
		(r["lv"] as Label).text = "Lv.%d" % int(m.get("level", 1))
		var hp: ProgressBar = r["hp"]
		hp.max_value = maxi(1, int(m.get("max_hp", 1)))
		hp.value = int(m.get("hp", 0))
		hp.tooltip_text = "HP %d/%d" % [int(m.get("hp", 0)), int(m.get("max_hp", 1))]
		var mp: ProgressBar = r["mp"]
		mp.max_value = maxi(1, int(m.get("max_mana", 1)))
		mp.value = int(m.get("mana", 0))
		mp.tooltip_text = "Mana %d/%d" % [int(m.get("mana", 0)), int(m.get("max_mana", 1))]
		(r["exp"] as Label).text = "EXP: %.1f%%" % float(m.get("exp_pct", 0.0))
		(r["card"] as Control).modulate = Color(1, 1, 1, 0.65 if far else 1.0)


func _build_row(m: Dictionary, lead: bool) -> void:
	var mid := str(m.get("id", ""))
	var mname := str(m.get("name", ""))
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.085, 0.07, 0.55)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)
	_members_box.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	# trái: avatar tròn + huy hiệu Lv đè mép dưới (+ vương miện leader)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", -9)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(left)
	var av := Portrait.new()
	av.circle = true
	av.custom_minimum_size = Vector2(46, 46)
	var vid := int(m.get("vocation", 0))
	av.voc = VocSprite.root(vid)
	av.icon_tex = UiAssets.class_tex(str(VOC_FULL.get(vid, "")), "icon")
	left.add_child(av)
	if bool(m.get("leader", false)):
		var crown := UiKit.lab_raw("♛", 14, COL_GOLD)
		crown.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		crown.add_theme_constant_override("outline_size", 4)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crown.tooltip_text = "Leader"
		av.add_child(crown)
		crown.position = Vector2(-2, -6)
	var lv := UiKit.lab_raw("Lv.1", 10, Color("#efe4cc"))
	lv.add_theme_font_override("font", UiKit.bold_font())
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.1, 0.085, 0.07, 0.95)
	lsb.set_corner_radius_all(8)
	lsb.set_border_width_all(1)
	lsb.border_color = Color("#a98650")
	lsb.content_margin_left = 6
	lsb.content_margin_right = 6
	lsb.content_margin_top = 0
	lsb.content_margin_bottom = 0
	lv.add_theme_stylebox_override("normal", lsb)
	lv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(lv)
	# phải: tên (nghề) + nút leader · HP · MP · EXP%
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	col.add_child(top)
	var nm := UiKit.lab_raw("", 14, COL_NAME)
	nm.add_theme_font_override("font", UiKit.bold_font())
	top.add_child(nm)
	var vl := UiKit.lab_raw("", 10, Color(0.72, 0.66, 0.55))
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.clip_text = true
	vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	top.add_child(vl)
	if lead and mid != my_id:
		top.add_child(_icon_btn("party_key", "L", "Chuyển quyền leader cho %s" % mname, func(): action.emit("party_pass", {"name": mname})))
		top.add_child(_icon_btn("party_kick", "X", "Đuổi %s khỏi party" % mname, func(): action.emit("party_kick", {"name": mname})))
	var hp := UiKit.bar(Color(0.2, 0.78, 0.25), 8.0)
	col.add_child(hp)
	var mp := UiKit.bar(Color(0.25, 0.45, 0.95), 6.0)
	col.add_child(mp)
	var ex := UiKit.lab_raw("EXP: 0.0%", 11, Color(0.85, 0.8, 0.7))
	col.add_child(ex)
	_rows[mid] = {"card": card, "name": nm, "voc": vl, "lv": lv, "hp": hp, "mp": mp, "exp": ex}


## Nút icon nhỏ (chuyển key / kick): dùng assets/icons/buttons/<icon>.png nếu có, không thì chữ `fallback`.
func _icon_btn(icon: String, fallback: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(22, 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var path := ICON_DIR + icon + ".png"
	if ResourceLoader.exists(path):
		b.icon = load(path)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		b.text = fallback
		b.add_theme_font_size_override("font_size", 11)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.24, 0.19, 0.13, 0.98) if st == "hover" or st == "hover_pressed" else Color(0.1, 0.085, 0.07, 0.96)
		s.set_corner_radius_all(99)
		s.set_border_width_all(1)
		s.border_color = Color("#a98650")
		s.set_content_margin_all(3)
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", Color("#efe4cc"))
	b.pressed.connect(cb)
	return b


## Nút nhỏ trong hàng (Hủy / Nhận / Bỏ): cùng kiểu RowKit.act_btn với các panel khác. kind: primary | plain | danger.
func _small_btn(t: String, tip: String, cb: Callable, kind := "plain", w := 24) -> Button:
	var b := RowKit.act_btn(t, true, w, kind, 22)
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(cb)
	return b


## Lời mời MÌNH đã gửi (leader thấy trong Setting): có nút Hủy.
func _refresh_pending(names: Array) -> void:
	var sig := ",".join(names)
	if sig == _pending_sig:
		return
	_pending_sig = sig
	for c in _pending_box.get_children():
		c.queue_free()
	for n in names:
		var nn := str(n)
		var row := HBoxContainer.new()
		_pending_box.add_child(row)
		var l := UiKit.lab_raw("Đang mời: %s" % nn, 11, Color(0.9, 0.85, 0.55))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		row.add_child(_small_btn("Hủy", "Thu hồi lời mời", func(): action.emit("party_kick", {"name": nn}), "danger", 38))


## Lời mời MÌNH nhận được (đang chưa ở party hoặc đang ở party khác vẫn hiện): Nhận / Từ chối.
func _refresh_received() -> void:
	var ids: Array = invites.keys()
	ids.sort()
	var sig := ",".join(ids.map(func(i): return str(i)))
	if sig == _inv_sig:
		return
	_inv_sig = sig
	for c in _inv_box.get_children():
		c.queue_free()
	for pid in ids:
		var from := str(invites[pid]["from"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		_inv_box.add_child(row)
		var l := UiKit.lab("%s mời bạn" % from, 12, Color(1.0, 0.9, 0.5))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		row.add_child(_small_btn("Nhận", "Vào party của %s" % from, func(): action.emit("party_accept", {"from": from}), "primary", 44))
		row.add_child(_small_btn("Bỏ", "Từ chối", func(): action.emit("party_decline", {"from": from}), "plain", 34))

func _slim_head(head: HBoxContainer) -> void:
	head.add_theme_constant_override("separation", 2)
	_slim(_gear)
	_slim(_leave_head)
	_gear.custom_minimum_size = Vector2(26, 28)
	_leave_head.custom_minimum_size = Vector2(26, 28)

## Thu gọn nút header (bỏ lề trong thừa) để cả hàng vừa cột trái 240px.
func _slim(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := b.get_theme_stylebox(st)
		if sb != null:
			var d := sb.duplicate() as StyleBox
			d.content_margin_left = 4
			d.content_margin_right = 4
			b.add_theme_stylebox_override(st, d)
