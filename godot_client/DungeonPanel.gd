class_name DungeonPanel
extends PanelContainer
## Panel DUNGEON (server tibia_py/dungeons.py, xem DUNGEONS.md). Mở bằng icon trong Panel icon góc phải-dưới hoặc phím G.
## Sảnh: chọn dungeon (tab) + độ khó, xem thưởng, lập tổ đội (mã phòng) / ghép tự động / vào bằng mã, xếp hàng, VÀO.
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói `dungeon_list` / `dungeon_team` / `dungeon_teams`; server kiểm mọi luật.
## Trạng thái tổ đội (`dungeon_team.state`): lobby · queued (xếp hàng) · ready (tới lượt, xác nhận) · running (đang chạy).
## Style theo RowKit/CharPanel: thẻ kem, tab + nút xanh, bo góc nhỏ R (5px) viền 2px.

signal request(msg: Dictionary)     # Main gửi nguyên dict qua _send

const PANEL_W := 560.0
const PANEL_H := 700.0
const R := 5                       # bo góc nút/ô. Đặt 10 để bo tròn như CharPanel
const SLOT_H := 150
const VOC_NAMES := {1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const SMALL_WORDS := ["of", "the", "and", "in", "for", "to"]
const CREAM := Color("#fbf3dc")
const CREAM_BD := Color("#bfae82")
const EMPTY_BG := Color("#efe6cc")
const EMPTY_BD := Color("#c9b98f")
const HELP_BB := """[b]Cách chơi[/b]
• Đứng trong khu an toàn (PZ), chọn dungeon + độ khó rồi bấm [b]Tạo đội[/b] (có mã phòng), [b]Tự động ghép[/b] hoặc nhập mã để [b]Gia nhập đội[/b]. Tối đa 3 người, cần đủ level của độ khó.
• [b]Đăng chiêu mộ[/b] bật thì đội của bạn hiện trong danh sách đội mở và được ghép tự động.
• Chỉ [b]trưởng nhóm[/b] bấm [b]VÀO[/b]. Mỗi dungeon chỉ chạy một nhóm một lúc: đang có nhóm khác thì đội xếp hàng; tới lượt, trưởng nhóm có 30 giây để [b]XÁC NHẬN[/b].
• Trong dungeon: dọn hết quái của map thì cổng sang map sau mở. Map cuối có boss. Hạ boss: hòm thưởng hiện giữa map và cổng warp ra; có 60 giây để mở hòm rồi ra ngoài.
• Quái và boss trong dungeon [b]không có exp và loot[/b]. Chết thì về thành phố hồi sinh (không bị phạt), đồng đội còn sống vẫn ở lại.
• Mỗi nhân vật chỉ nhận thưởng [b]một lần[/b] cho mỗi độ khó; nhận rồi vẫn vào lại được nhưng không có hòm.
• Hết giờ (mặc định 15 phút) cả đội bị đưa ra ngoài."""

var my_id := ""                  # id người chơi của mình (Main gán): so với `leader` để biết có phải trưởng nhóm
var enabled := true              # server `dungeon_list.enabled`
var dungeons: Array = []         # dungeon_list.dungeons
var team: Dictionary = {}        # dungeon_team hiện tại ({} = chưa ở trong đội nào)
var open_teams: Array = []       # dungeon_teams.teams (các đội đang chiêu mộ)
var sel_dungeon := ""
var sel_diff := ""
var want_open := false           # bật "Đăng chiêu mộ" trước khi lập đội
var _ready_at := 0.0             # giây engine hết hạn xác nhận (state ready)
var _msg_text := ""
var _msg_err := false
var _code_text := ""

var tabs_box: HBoxContainer
var diff_box: HBoxContainer
var info_box: VBoxContainer
var reward_box: HBoxContainer
var members_box: HBoxContainer
var state_lab: Label
var msg_lab: Label
var open_box: VBoxContainer
var mid_box: HBoxContainer
var code_box: HBoxContainer
var code_edit: LineEdit
var _main_btn: Button


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	set_process(false)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	var title := UiKit.title("Dungeon", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(HelpPopup.help_button(show_help))   # nút "?" tròn cạnh nút X
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	# phần thân cuộn được: màn hình thấp (điện thoại) thì cuộn, nút đóng ở thanh tiêu đề luôn thấy
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	# --- tab dungeon + 3 nút độ khó
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 6)
	body.add_child(tabs_box)
	diff_box = HBoxContainer.new()
	diff_box.add_theme_constant_override("separation", 6)
	body.add_child(diff_box)
	# --- thông tin + thưởng
	var info := RowKit.card_box()
	body.add_child(info)
	info_box = VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 1)
	info.add_child(info_box)
	var rcard := RowKit.card_box()
	body.add_child(rcard)
	reward_box = HBoxContainer.new()
	reward_box.add_theme_constant_override("separation", 6)
	rcard.add_child(reward_box)
	# --- 3 ô thành viên
	members_box = HBoxContainer.new()
	members_box.add_theme_constant_override("separation", 8)
	members_box.custom_minimum_size = Vector2(0, SLOT_H)
	body.add_child(members_box)
	# --- dòng trạng thái + lỗi
	state_lab = UiKit.lab("", 13, Color(0.35, 0.35, 0.4))
	state_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_lab.custom_minimum_size = Vector2(0, 20)
	body.add_child(state_lab)
	msg_lab = UiKit.lab("", 13, Color(0.1, 0.45, 0.2))
	msg_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(msg_lab)
	# --- danh sách đội mở (chỉ hiện khi chưa có đội)
	open_box = VBoxContainer.new()
	open_box.add_theme_constant_override("separation", 4)
	open_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(open_box)
	# --- nút
	mid_box = HBoxContainer.new()
	mid_box.add_theme_constant_override("separation", 10)
	mid_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(mid_box)   # cố định dưới đáy panel, không nằm trong vùng cuộn
	code_box = HBoxContainer.new()
	code_box.add_theme_constant_override("separation", 6)
	code_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(code_box)   # cố định dưới đáy panel, không nằm trong vùng cuộn


# ---------------------------------------------------------------- mở / đóng

## Bấm icon / phím G: đang mở thì đóng, chưa mở thì mở và xin dữ liệu mới.
func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")
	_refresh()
	request.emit({"op": "dungeon_list"})


func hide_panel() -> void:
	visible = false
	set_process(false)


func hide_silent() -> void:
	visible = false
	set_process(false)


## Đổi tài khoản / nhân vật: bỏ dữ liệu cũ.
func reset() -> void:
	dungeons = []
	team = {}
	open_teams = []
	sel_dungeon = ""
	sel_diff = ""
	want_open = false
	_msg_text = ""
	_code_text = ""
	_ready_at = 0.0
	_refresh()


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func show_help() -> void:
	HelpPopup.open(self, "Dungeon — luật và cách chơi", HELP_BB)


# ---------------------------------------------------------------- nhận gói từ server

## `dungeon_list`: {enabled, dungeons:[...], team}
func set_list(msg: Dictionary) -> void:
	enabled = bool(msg.get("enabled", true))
	var ds = msg.get("dungeons", [])
	dungeons = ds if ds is Array else []
	var t = msg.get("team")
	if t is Dictionary and str(t.get("code", "")) != "":
		team = t
	else:
		team = {}
	_team_changed()
	_refresh()
	if visible and not _in_team():
		_request_open_teams()


## `dungeon_team`: tổ đội đổi (server đẩy cho cả đội); code rỗng = không còn trong đội nào.
func set_team(msg: Dictionary) -> void:
	if str(msg.get("code", "")) == "":
		team = {}
	else:
		team = msg
	_team_changed()
	_refresh()


## `dungeon_teams`: các đội đang chiêu mộ của dungeon đang chọn.
func set_teams(msg: Dictionary) -> void:
	var tl = msg.get("teams", [])
	open_teams = tl if tl is Array else []
	if str(msg.get("dungeon", "")) == sel_dungeon:
		_build_open_teams()


func show_error(text: String) -> void:
	_msg_text = text
	_msg_err = true
	_update_msg()


func show_info(text: String) -> void:
	_msg_text = text
	_msg_err = false
	_update_msg()


func _team_changed() -> void:
	if _state() == "ready":
		_ready_at = Time.get_ticks_msec() / 1000.0 + float(team.get("ready_s", 0))
	_msg_text = ""


# ---------------------------------------------------------------- tiện ích dữ liệu

func _in_team() -> bool:
	return not team.is_empty() and str(team.get("code", "")) != ""


func _state() -> String:
	return str(team.get("state", "")) if _in_team() else ""


func _is_leader() -> bool:
	return _in_team() and my_id != "" and str(team.get("leader", "")) == my_id


func _dungeon(id: String) -> Dictionary:
	for d in dungeons:
		if str(d.get("id", "")) == id:
			return d
	return {}


func _diff(d: Dictionary, id: String) -> Dictionary:
	for x in d.get("difficulties", []):
		if str(x.get("id", "")) == id:
			return x
	return {}


func _ready_left() -> int:
	return maxi(0, int(ceil(_ready_at - Time.get_ticks_msec() / 1000.0)))


## "plate armor" -> "Plate Armor" (server gửi tên item chữ thường).
static func _nice(s: String) -> String:
	var out: PackedStringArray = []
	var first := true
	for w in s.split(" ", false):
		if not first and SMALL_WORDS.has(w):
			out.append(w)
		else:
			out.append(w.left(1).to_upper() + w.substr(1))
		first = false
	return " ".join(out)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


# ---------------------------------------------------------------- dựng giao diện

func _refresh() -> void:
	if tabs_box == null:
		return
	if _in_team():   # đang ở trong đội: bám theo dungeon / độ khó của đội
		sel_dungeon = str(team.get("dungeon", sel_dungeon))
		sel_diff = str(team.get("diff", sel_diff))
	if _dungeon(sel_dungeon).is_empty() and not dungeons.is_empty():
		sel_dungeon = str(dungeons[0].get("id", ""))
		sel_diff = ""
	var d := _dungeon(sel_dungeon)
	if _diff(d, sel_diff).is_empty() and not d.is_empty():
		sel_diff = _default_diff(d)
	var x := _diff(d, sel_diff)
	_build_tabs()
	_build_diffs(d)
	_build_info(d, x)
	_build_rewards(x)
	_build_members(d)
	_build_open_teams()
	_build_buttons(d, x)
	state_lab.text = _state_text()
	_update_msg()
	set_process(visible and _state() == "ready")


## Độ khó mặc định: cao nhất mà mình đủ level, không có thì độ khó đầu tiên.
func _default_diff(d: Dictionary) -> String:
	var best := ""
	for x in d.get("difficulties", []):
		if best == "":
			best = str(x.get("id", ""))
		if bool(x.get("can_enter", false)):
			best = str(x.get("id", ""))
	return best


func _build_tabs() -> void:
	_clear(tabs_box)
	if dungeons.is_empty():
		tabs_box.add_child(UiKit.lab("Chưa có dungeon nào.", 13, Color(0.4, 0.4, 0.45)))
		return
	for d in dungeons:
		var id := str(d.get("id", ""))
		var b := RowKit.tab(str(d.get("name", id)), id == sel_dungeon)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_dungeon.bind(id))
		tabs_box.add_child(b)


func _build_diffs(d: Dictionary) -> void:
	_clear(diff_box)
	for x in d.get("difficulties", []):
		var id := str(x.get("id", ""))
		var can := bool(x.get("can_enter", true))
		var txt := str(x.get("name", id))
		if not can:
			txt += "  (Lv %d)" % int(x.get("level", 1))
		var b := RowKit.tab(txt, id == sel_diff)
		b.custom_minimum_size = Vector2(0, 42)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not can
		if not can:
			b.tooltip_text = "Cần Lv %d" % int(x.get("level", 1))
		elif bool(x.get("claimed", false)):
			b.tooltip_text = "Bạn đã nhận thưởng độ khó này (vẫn vào lại được, không có hòm)."
		b.pressed.connect(_pick_diff.bind(id))
		diff_box.add_child(b)


func _build_info(d: Dictionary, x: Dictionary) -> void:
	_clear(info_box)
	if d.is_empty() or x.is_empty():
		info_box.add_child(UiKit.lab("Chọn một dungeon.", 13, Color(0.4, 0.4, 0.45)))
		return
	var nm := UiKit.lab("%s — %s" % [str(d.get("name", "")), str(x.get("name", ""))], 15, Color(0.1, 0.1, 0.15))
	nm.add_theme_font_override("font", UiKit.bold_font())
	info_box.add_child(nm)
	var rec = x.get("rec", [])
	var rec_txt := ""
	if rec is Array and rec.size() == 2:
		rec_txt = "  ·  Đề xuất Lv %d–%d" % [int(rec[0]), int(rec[1])]
	var l2 := UiKit.lab("Yêu cầu Lv %d%s  ·  Tối đa %d người  ·  %d phút" % [int(x.get("level", 1)), rec_txt, int(d.get("max_players", 3)),
		maxi(1, int(d.get("time_limit_s", 900)) / 60)], 12, Color(0.4, 0.4, 0.45))
	l2.add_theme_color_override("font_color", UiTheme.muted())
	info_box.add_child(l2)
	var maps = d.get("maps", [])
	if maps is Array and not maps.is_empty():
		var l3 := UiKit.lab(" › ".join(PackedStringArray(maps)), 11, Color(0.4, 0.4, 0.45))
		l3.add_theme_color_override("font_color", UiTheme.muted())
		l3.clip_text = true
		l3.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info_box.add_child(l3)


func _build_rewards(x: Dictionary) -> void:
	_clear(reward_box)
	var t := UiKit.lab("Thưởng", 14, Color(0.1, 0.1, 0.15))
	t.add_theme_font_override("font", UiKit.bold_font())
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reward_box.add_child(t)
	var claimed := bool(x.get("claimed", false))
	var rw = x.get("rewards", [])
	if not (rw is Array) or rw.is_empty():
		var none := UiKit.lab("(chưa có phần thưởng cho nghề của bạn)", 12, Color(0.4, 0.4, 0.45))
		none.add_theme_color_override("font_color", UiTheme.muted())
		none.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reward_box.add_child(none)
	else:
		for r in rw:
			var nm := _nice(str(r.get("name", "")))
			var n := int(r.get("count", 1))
			var ic := RowKit.item_icon(int(r.get("id", 0)), nm, 46)
			ic.tooltip_text = ("%s x%d" % [nm, n]) if n > 1 else nm
			if claimed:
				ic.modulate = Color(1, 1, 1, 0.45)
			reward_box.add_child(ic)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_box.add_child(sp)
	if claimed:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", CharPanel._box(Color("#d9efd3"), Color("#7bb36f"), 2, R))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(UiKit.lab("Đã nhận", 12, Color(0.1, 0.4, 0.15)))
		reward_box.add_child(chip)
	var pv := RowKit.act_btn("Xem trước thưởng", not x.is_empty(), 130, "plain", 28)
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.pressed.connect(_show_preview)
	reward_box.add_child(pv)


func _build_members(d: Dictionary) -> void:
	_clear(members_box)
	var mx := int(team.get("max", 3)) if _in_team() else int(d.get("max_players", 3))
	var ms: Array = team.get("members", []) if _in_team() else []
	for i in maxi(1, mx):
		members_box.add_child(_member_slot(ms[i] if i < ms.size() else {}))


func _member_slot(m: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, SLOT_H)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if m.is_empty():
		card.add_theme_stylebox_override("panel", CharPanel._box(EMPTY_BG, EMPTY_BD, 2, R))
		var empty := UiKit.lab("Trống", 14, Color(0.4, 0.4, 0.45))
		empty.add_theme_color_override("font_color", UiTheme.muted())
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(empty)
		return card
	card.add_theme_stylebox_override("panel", CharPanel._box(CREAM, CREAM_BD, 2, R))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	# huy hiệu trưởng nhóm (ô khác để khoảng trống cùng chiều cao cho thẳng hàng)
	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.custom_minimum_size = Vector2(0, 22)
	v.add_child(badge_row)
	if bool(m.get("leader", false)):
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 2, 9))
		var cl := UiKit.lab_raw("1P", 12, Color.WHITE)
		cl.add_theme_font_override("font", UiKit.bold_font())
		chip.add_child(cl)
		badge_row.add_child(chip)
	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var mvoc := VocSprite.root(int(m.get("vocation", 0)))
	if VocSprite.has(mvoc) and VocSprite.is_v2(mvoc):   # nghề có sprite v2: animation idle thay icon tĩnh
		var stage := MemberStage.new()
		stage.setup(mvoc, str(m.get("id", "")).hash() % 1000 * 0.013)
		icon_row.add_child(stage)
	else:
		icon_row.add_child(_voc_badge(mvoc, 52))
	v.add_child(icon_row)
	var mine := str(m.get("id", "")) == my_id and my_id != ""
	var nm := UiKit.lab(str(m.get("name", "?")) + (" (bạn)" if mine else ""), 14, Color(0.1, 0.1, 0.15))
	nm.add_theme_font_override("font", UiKit.bold_font())
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.custom_minimum_size = Vector2(60, 0)
	v.add_child(nm)
	var voc := str(VOC_NAMES.get(int(m.get("vocation", 0)), ""))
	var sub := UiKit.lab("Lv %d%s" % [int(m.get("level", 1)), (" · " + voc) if voc != "" else ""], 11, Color(0.4, 0.4, 0.45))
	sub.add_theme_color_override("font_color", UiTheme.muted())
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	if _is_leader() and _state() == "lobby" and not mine:   # trưởng nhóm mời người khác ra khỏi đội
		var kick := RowKit.act_btn("Mời ra", true, 70, "danger", 22)
		kick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		kick.pressed.connect(_kick.bind(str(m.get("id", ""))))
		v.add_child(kick)
	return card


## Icon nghề (assets/icons/classes/<nghề>_icon.png qua UiAssets.class_tex); chưa có thì hình tròn + chữ cái đầu.
func _voc_badge(voc: int, px: int) -> Control:
	var nm := str(VOC_NAMES.get(voc, ""))
	var tex = UiAssets.class_tex(nm, "icon") if nm != "" else null
	if tex != null:
		var trect := TextureRect.new()
		trect.texture = tex
		trect.custom_minimum_size = Vector2(px, px)
		trect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return trect
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(px, px)
	pc.add_theme_stylebox_override("panel", CharPanel._box(UiTheme.accent().lightened(0.4), UiTheme.accent_dark(), 2, px / 2))
	var l := UiKit.lab(nm.left(1) if nm != "" else "?", 20, Color(0.1, 0.1, 0.15))
	l.add_theme_font_override("font", UiKit.bold_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _build_open_teams() -> void:
	if open_box == null:
		return
	_clear(open_box)
	if _in_team() or dungeons.is_empty():
		open_box.visible = false
		return
	open_box.visible = true
	var head := HBoxContainer.new()
	open_box.add_child(head)
	var t := UiKit.lab("Đội đang chiêu mộ", 14, Color(0.1, 0.1, 0.15))
	t.add_theme_font_override("font", UiKit.bold_font())
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(t)
	var rf := RowKit.act_btn("Làm mới", true, 74, "plain", 26)
	rf.pressed.connect(_request_open_teams)
	head.add_child(rf)
	if open_teams.is_empty():
		var none := UiKit.lab("Chưa có đội nào chiêu mộ cho độ khó này.", 12, Color(0.4, 0.4, 0.45))
		none.add_theme_color_override("font_color", UiTheme.muted())
		open_box.add_child(none)
		return
	var d := _dungeon(sel_dungeon)
	var shown := 0
	for t2 in open_teams:
		if shown >= 4:
			break
		shown += 1
		var df := _diff(d, str(t2.get("diff", "")))
		var card := RowKit.row_card(40)
		open_box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		h.add_child(RowKit.name_box(str(t2.get("leader", "?")),
			"%s · %d/%d người" % [str(df.get("name", t2.get("diff", ""))), int(t2.get("members", 1)), int(t2.get("max", 3))]))
		var go := RowKit.act_btn("Vào", true, 56, "primary", 26)
		go.pressed.connect(_join_code.bind(str(t2.get("code", ""))))
		h.add_child(go)


func _build_buttons(d: Dictionary, x: Dictionary) -> void:
	_clear(mid_box)
	_clear(code_box)
	_main_btn = null
	code_edit = null
	var in_team := _in_team()
	var st := _state()
	var can := bool(x.get("can_enter", false)) if not x.is_empty() else false
	var leader := _is_leader()
	# --- hàng 1: Đăng chiêu mộ | Tự động ghép | nút chính (Tạo đội / VÀO / XÁC NHẬN...)
	var rec_on := bool(team.get("open", false)) if in_team else want_open
	var rec_btn := RowKit.act_btn("Đăng chiêu mộ" + (": BẬT" if rec_on else ""), (not in_team) or (leader and st == "lobby"), 170, "primary" if rec_on else "plain", 36)
	rec_btn.tooltip_text = "Bật để đội hiện trong danh sách đội mở và được người khác ghép vào."
	rec_btn.pressed.connect(_toggle_open)
	mid_box.add_child(rec_btn)
	var auto_btn := RowKit.act_btn("Tự động ghép", (not in_team) and can and enabled, 150, "primary", 36)
	auto_btn.tooltip_text = "Vào một đội đang chiêu mộ cùng dungeon + độ khó, không có thì tự lập đội."
	auto_btn.pressed.connect(_auto)
	mid_box.add_child(auto_btn)
	var text := "Tạo đội"
	var en := can and enabled
	var kind := "primary"
	var cb: Callable = _create_team
	if in_team:
		match st:
			"queued":
				if leader:
					text = "Hủy hàng chờ"
					kind = "danger"
					cb = _cancel
				else:
					text = "Đang xếp hàng"
					en = false
			"ready":
				if leader:
					text = "XÁC NHẬN (%ds)" % _ready_left()
					cb = _start
				else:
					text = "Chờ trưởng nhóm"
					en = false
			"running":
				text = "Đang chạy"
				en = false
			_:
				if leader:
					text = "XẾP HÀNG" if bool(team.get("busy", false)) else "VÀO"
					cb = _start
					en = true
				else:
					text = "Chờ trưởng nhóm"
					en = false
	_main_btn = RowKit.act_btn(text, en, 160, kind, 36)
	_main_btn.pressed.connect(cb)
	mid_box.add_child(_main_btn)
	# --- hàng 2: [Nhập mã phòng | Gia nhập đội] (hoặc [Mã phòng | Sao chép] khi đã có đội) + Rời đội
	if in_team:
		var lab := UiKit.lab("Mã phòng:", 14, Color(0.1, 0.1, 0.15))
		code_box.add_child(lab)
		var code := UiKit.lab(str(team.get("code", "")), 16, Color(0.1, 0.1, 0.15))
		code.add_theme_font_override("font", UiKit.bold_font())
		code_box.add_child(code)
		var cp := RowKit.act_btn("Sao chép", true, 80, "plain", 30)
		cp.pressed.connect(_copy_code)
		code_box.add_child(cp)
	else:
		code_edit = LineEdit.new()
		code_edit.placeholder_text = "Nhập mã phòng"
		code_edit.max_length = 10
		code_edit.custom_minimum_size = Vector2(170, 32)
		code_edit.text = _code_text
		code_edit.text_changed.connect(func(tx: String):
			_code_text = tx.strip_edges().to_upper())
		code_edit.text_submitted.connect(func(_tx: String): _join_from_edit())
		code_box.add_child(code_edit)
		var jn := RowKit.act_btn("Gia nhập đội", enabled, 120, "plain", 32)
		jn.pressed.connect(_join_from_edit)
		code_box.add_child(jn)
	var leave := RowKit.act_btn("Rời đội", in_team and st != "running", 90, "plain", 32)
	leave.pressed.connect(_leave)
	code_box.add_child(leave)


func _state_text() -> String:
	var d := _dungeon(sel_dungeon)
	if _in_team():
		match _state():
			"queued":
				return "Đang có nhóm khác trong dungeon. Đội bạn xếp thứ %d / %d." % [int(team.get("queue_pos", 0)), int(team.get("queue_len", 0))]
			"ready":
				return "Tới lượt! Trưởng nhóm cần xác nhận trong %d giây." % _ready_left()
			"running":
				return "Đội bạn đang chạy dungeon."
		if bool(team.get("busy", false)):
			return "Dungeon đang có nhóm chạy hoặc đang chờ: bấm XẾP HÀNG để vào hàng chờ."
		return "Đội đã sẵn sàng. Trưởng nhóm bấm VÀO để bắt đầu." if _is_leader() else "Chờ trưởng nhóm bấm VÀO."
	if d.is_empty():
		return ""
	if not enabled:
		return "Hệ thống Dungeon đang tắt."
	if bool(d.get("busy", false)):
		return "Dungeon đang có nhóm chạy (%d đội đang chờ)." % int(d.get("queue_len", 0))
	return "Hãy lập đội hoặc ghép tự động. Cần đứng trong khu an toàn (PZ)."


func _update_msg() -> void:
	if msg_lab == null:
		return
	msg_lab.text = _msg_text
	msg_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.75, 0.25, 0.2) if _msg_err else Color(0.1, 0.45, 0.2)))


func _process(_dt: float) -> void:
	if not visible or _state() != "ready":
		set_process(false)
		return
	if _main_btn != null and _is_leader():
		_main_btn.text = "XÁC NHẬN (%ds)" % _ready_left()
	if state_lab != null:
		state_lab.text = _state_text()


# ---------------------------------------------------------------- thao tác

func _pick_dungeon(id: String) -> void:
	if _in_team():   # đang ở trong đội: không đổi dungeon
		_refresh()
		return
	sel_dungeon = id
	sel_diff = ""
	_msg_text = ""
	_refresh()
	_request_open_teams()


func _pick_diff(id: String) -> void:
	if _in_team():
		if _is_leader() and _state() == "lobby" and id != sel_diff:
			request.emit({"op": "dungeon_team_diff", "diff": id})
		_refresh()
		return
	sel_diff = id
	_msg_text = ""
	_refresh()
	_request_open_teams()


func _request_open_teams() -> void:
	if sel_dungeon == "" or _in_team():
		return
	request.emit({"op": "dungeon_team_list", "dungeon": sel_dungeon, "diff": sel_diff})


func _create_team() -> void:
	if sel_dungeon == "" or sel_diff == "":
		show_error("Hãy chọn dungeon và độ khó.")
		return
	request.emit({"op": "dungeon_team_create", "dungeon": sel_dungeon, "diff": sel_diff, "open": want_open})


func _auto() -> void:
	if sel_dungeon == "" or sel_diff == "":
		show_error("Hãy chọn dungeon và độ khó.")
		return
	request.emit({"op": "dungeon_team_auto", "dungeon": sel_dungeon, "diff": sel_diff})


func _join_from_edit() -> void:
	var c := _code_text.strip_edges().to_upper()
	if c == "":
		show_error("Hãy nhập mã phòng.")
		return
	_join_code(c)


func _join_code(code: String) -> void:
	if code == "":
		return
	request.emit({"op": "dungeon_team_join", "code": code})


func _toggle_open() -> void:
	if _in_team():
		if _is_leader() and _state() == "lobby":
			request.emit({"op": "dungeon_team_open", "open": not bool(team.get("open", false))})
		return
	want_open = not want_open
	_refresh()


func _start() -> void:
	request.emit({"op": "dungeon_team_start"})


func _cancel() -> void:
	request.emit({"op": "dungeon_team_cancel"})


func _leave() -> void:
	request.emit({"op": "dungeon_team_leave"})


func _kick(pid: String) -> void:
	if pid != "":
		request.emit({"op": "dungeon_team_kick", "id": pid})


func _copy_code() -> void:
	DisplayServer.clipboard_set(str(team.get("code", "")))
	show_info("Đã sao chép mã phòng.")


## "Xem trước thưởng": liệt kê TẤT CẢ phần thưởng của độ khó, nhóm theo nghề.
func _show_preview() -> void:
	var d := _dungeon(sel_dungeon)
	var x := _diff(d, sel_diff)
	if x.is_empty():
		return
	var groups := {}
	var order: Array = []
	for r in x.get("all_rewards", []):
		var key := "Mọi nghề"
		var vocs = r.get("vocs", [])
		if vocs is Array and not vocs.is_empty():
			var names: PackedStringArray = []
			for v in vocs:
				names.append(str(VOC_NAMES.get(int(v), "?")))
			key = " / ".join(names)
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		var n := int(r.get("count", 1))
		groups[key].append(_nice(str(r.get("name", ""))) + (" x%d" % n if n > 1 else ""))
	var bb := "[b]%s — %s[/b]  (Lv %d+)\n\n" % [str(d.get("name", "")), str(x.get("name", "")), int(x.get("level", 1))]
	if order.is_empty():
		bb += "Chưa có phần thưởng."
	for k in order:
		bb += "[b]%s[/b]: %s\n" % [k, ", ".join(PackedStringArray(groups[k]))]
	bb += "\nMỗi nhân vật nhận [b]một lần[/b]; bạn nhận phần của nghề mình."
	HelpPopup.open(self, "Thưởng dungeon", bb)


## Ô thành viên đội: animation idle của nhân vật (VocSprite spec v2). STAGE_H / FILL chỉnh độ lớn.
class MemberStage extends Control:
	const STAGE_H := 96.0
	const FILL := 0.90
	var voc := -1
	var t := 0.0

	func setup(v: int, t0: float) -> void:
		voc = v
		t = t0   # lệch pha để các ô không cử động đồng bộ
		custom_minimum_size = Vector2(80.0, STAGE_H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			t += dt
			queue_redraw()

	func _draw() -> void:
		if voc < 0:
			return
		var zoom := clampf((size.y - 10.0) / VocSprite.body_height(voc) * FILL, 0.4, 6.0)
		var feet := Vector2(size.x * 0.5, size.y - 8.0)
		VocSprite.draw(self, voc, feet - Vector2(16.0, 31.0), 32.0, VocSprite.State.IDLE, VocSprite.Dir.S, t,
			Color.WHITE, 0, false, -1.0, -1.0, zoom)