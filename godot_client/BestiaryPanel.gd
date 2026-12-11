class_name BestiaryPanel
extends PanelContainer
## Panel BESTIARY + CHARM (server tibia_py/bestiary.py, xem BESTIARY.md). Mở bằng icon trong Panel icon góc phải-dưới hoặc phím L.
## Tab "Bestiary": cột trái = nhóm quái, giữa = loài trong nhóm (chưa gặp hiện "???"), phải = chi tiết, càng giết nhiều càng lộ nhiều
## (mức 1 <first · 2 ≥first · 3 ≥second · 4 ≥to_kill). Tab "Charm": 25 charm, mở khóa / gán cho loài đang chọn / gỡ / đặt lại.
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói server; server kiểm mọi luật + tiền + điểm.
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)     # Main gửi nguyên dict qua _send

const PANEL_W := 960.0
const PANEL_H := 640.0
const STAR := "★"
const ELEM_NAMES := ["Vật lý", "Lửa", "Đất", "Điện", "Băng", "Thánh", "Tử", "Hồi máu"]
const ELEM_COL := [Color("#6b6b6b"), Color("#d9541e"), Color("#5a8a2a"), Color("#c09a00"), Color("#2a8fc0"), Color("#b0902a"), Color("#6a3a8a"), Color("#2f8f46")]
const STAGE_NAME := {0: "Chưa gặp", 1: "Mới gặp", 2: "Đã biết sơ", 3: "Hiểu rõ", 4: "Hoàn tất"}
const ATTACK_NAME := {0: "Cận chiến", 1: "Tầm xa", 2: "Hiền (không tấn công)"}
const DIFF_NAME := {0: "Phổ biến", 1: "Thường", 2: "Hiếm", 3: "Rất hiếm", 4: "Cực hiếm"}
const RAR_NAME := ["Bane", "Archfoe", "Nemesis"]
const RAR_COL := [Color("#2f8f46"), Color("#b07a00"), Color("#b03a2e")]
const TYPE_NAME := {"offensive": "Tấn công", "defensive": "Phòng thủ", "passive": "Bị động"}
const TYPE_COL := {"offensive": Color("#b03a2e"), "defensive": Color("#2a6fa8"), "passive": Color("#2f8f46")}

var classes: Array = []        # [{class,total,discovered,completed}]
var res := {}                  # tài nguyên charm {points,max,echoes,max_echoes,slots,used,remove_fee,reset_fee,...}
var cur_class := ""
var races: Array = []          # loài của nhóm đang xem
var cur_race := 0              # loài đang xem (id)
var detail := {}               # gói bestiary_race gần nhất
var charms: Array = []         # gói bestiary_charms.charms
var tab := 0                   # 0 bestiary · 1 charm · 2 boss
var boss := {}                 # gói bosstiary_data
var boss_rows: Array = []      # gói bosstiary_bosses (mức độ hiện tại)
var boss_rarity := 0           # 0 Bane · 1 Archfoe · 2 Nemesis
var boss_top: HBoxContainer
var boss_box: VBoxContainer
var body_boss: VBoxContainer
var rar_btns: Array = []

var points_lab: Label
var echoes_lab: Label
var slots_lab: Label
var status_lab: Label
var tab_btns: Array = []
var body_best: HBoxContainer
var body_charm: VBoxContainer
var class_box: VBoxContainer
var race_box: VBoxContainer
var detail_box: VBoxContainer
var charm_box: VBoxContainer
var charm_head: Label
var reset_btn: Button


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
	var t := UiKit.title("Bestiary, Charm & Boss", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(HelpPopup.help_button(show_help))   # nút "?" tròn cạnh nút X
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(hide_panel)
	head.add_child(cb)
	# --- số dư
	var info := RowKit.card_box()
	root.add_child(info)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 18)
	info.add_child(ih)
	points_lab = _stat(ih, "Charm points:")
	echoes_lab = _stat(ih, "Minor echoes:")
	slots_lab = _stat(ih, "Slot charm đã dùng:")
	# --- tab
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 6)
	root.add_child(th)
	for i in 3:
		var b := RowKit.tab(["Bestiary (quái)", "Charm", "Boss (Bosstiary)"][i], i == 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(i))
		th.add_child(b)
		tab_btns.append(b)
	# --- thân: tab Bestiary
	body_best = HBoxContainer.new()
	body_best.add_theme_constant_override("separation", 8)
	body_best.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body_best)
	class_box = _col(body_best, 190, false)
	race_box = _col(body_best, 270, false)
	detail_box = _col(body_best, 0, true)
	# --- thân: tab Charm
	body_charm = VBoxContainer.new()
	body_charm.add_theme_constant_override("separation", 6)
	body_charm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_charm.visible = false
	root.add_child(body_charm)
	var chd := HBoxContainer.new()
	body_charm.add_child(chd)
	charm_head = UiKit.lab("", 12, Color(0.1, 0.1, 0.15))
	charm_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charm_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chd.add_child(charm_head)
	reset_btn = RowKit.act_btn("Đặt lại tất cả charm", true, 150, "danger", 30)
	reset_btn.pressed.connect(func(): request.emit({"op": "bestiary_charm", "action": "reset"}))
	chd.add_child(reset_btn)
	var cc := RowKit.card_box()
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_charm.add_child(cc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cc.add_child(sc)
	charm_box = VBoxContainer.new()
	charm_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charm_box.add_theme_constant_override("separation", 5)
	sc.add_child(charm_box)
	# --- thân: tab Boss
	body_boss = VBoxContainer.new()
	body_boss.add_theme_constant_override("separation", 6)
	body_boss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_boss.visible = false
	root.add_child(body_boss)
	boss_top = HBoxContainer.new()
	boss_top.add_theme_constant_override("separation", 8)
	body_boss.add_child(boss_top)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 6)
	body_boss.add_child(rh)
	for i in 3:
		var rb := RowKit.tab(RAR_NAME[i], i == 0)
		rb.custom_minimum_size = Vector2(110, 30)
		rb.add_theme_font_size_override("font_size", 13)
		rb.pressed.connect(_set_rarity.bind(i))
		rh.add_child(rb)
		rar_btns.append(rb)
	rh.add_child(_small("Bane: boss thường · Archfoe: boss mạnh · Nemesis: boss khó nhất", 300))
	var bc := RowKit.card_box()
	bc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_boss.add_child(bc)
	var bsc := ScrollContainer.new()
	bsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bc.add_child(bsc)
	boss_box = VBoxContainer.new()
	boss_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_theme_constant_override("separation", 4)
	bsc.add_child(boss_box)
	# --- chân
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.clip_text = true
	root.add_child(status_lab)
	var foot := HBoxContainer.new()
	root.add_child(foot)
	var note := UiKit.lab("Giết quái để mở thông tin. Hoàn tất một loài (giết đủ) nhận charm points một lần.", 11, Color(0.4, 0.4, 0.45))
	note.add_theme_color_override("font_color", UiTheme.muted())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.clip_text = true
	foot.add_child(note)
	var close := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	close.pressed.connect(hide_panel)
	foot.add_child(close)


## Cột có card + ScrollContainer; trả về VBox nội dung.
func _col(parent: Control, w: int, expand: bool) -> VBoxContainer:
	var pc := RowKit.card_box()
	pc.custom_minimum_size = Vector2(w, 0)
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if expand:
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	return v


func _stat(parent: Control, label: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	h.add_child(UiKit.lab(label, 12, Color(0.1, 0.1, 0.15)))
	var l := UiKit.lab_raw("0", 14, Color("#b06a00"))
	l.add_theme_font_override("font", UiKit.bold_font())
	h.add_child(l)
	return l


func _bold(t: String, sz := 13, col := Color(0.1, 0.1, 0.15)) -> Label:
	var l := UiKit.lab(t, sz, col)
	l.add_theme_font_override("font", UiKit.bold_font())
	return l


func _small(t: String, w := 0) -> Label:
	var l := UiKit.lab(t, 11, Color(0.4, 0.4, 0.45))
	l.add_theme_color_override("font_color", UiTheme.muted())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w if w > 0 else 220, 0)   # bề rộng tối thiểu: nhãn xuống dòng không bị tính cao quá lúc dựng
	return l


# ---------------------------------------------------------------- hướng dẫn

const HELP_BB := """[b]Bestiary là gì?[/b]
Cuốn sổ ghi lại mọi loài quái bạn đã gặp. Càng giết nhiều một loài, sổ càng [b]lộ thêm thông tin[/b] về loài đó, và khi giết đủ bạn nhận [b]Charm points[/b] để mua [b]Charm[/b] (bùa) tăng sức mạnh khi đánh đúng loài đó.

[b]4 mức mở khóa[/b] (mỗi loài có 3 mốc kill riêng, phụ thuộc số sao ★ của loài)
1. Mới gặp (giết ít nhất 1 con): chỉ thấy tên, sao và loot thường gặp.
2. Đạt mốc 1 (khoảng 20% số kill hoàn tất): lộ máu, exp, tốc độ, giáp, kiểu đánh, số Charm points sẽ nhận.
3. Đạt mốc 2 (khoảng 50%): lộ kháng/yếu từng nguyên tố, nơi xuất hiện, thêm loot hiếm. Từ mức này gán được Minor charm.
4. Hoàn tất (đủ số kill: 25 / 100 / 250 / 500 / 1000 / 2500 tương ứng 0-5 sao): lộ toàn bộ loot, [b]nhận Charm points một lần[/b] (1 / 5 / 15 / 25 / 50 / 100 theo sao). Từ mức này gán được Major charm.
Loài chưa gặp hiện [b]???[/b]. Quái boss không tính.

[b]Cách xem[/b]
Tab [b]Bestiary[/b]: bấm nhóm quái (cột trái) → bấm loài (cột giữa) → xem chi tiết bên phải. Dấu ✔ = đã hoàn tất. Thanh tiến độ cho biết còn bao nhiêu kill tới hoàn tất.

[b]Charm[/b]
- Có 25 charm, mỗi charm 3 cấp. [b]Major[/b] mua bằng Charm points, [b]Minor[/b] mua bằng Minor echoes.
- Mở khóa một Major charm sẽ tặng thêm Minor echoes (cấp càng cao tặng càng nhiều), dùng để mua Minor.
- Loại: [color=#b03a2e]Tấn công[/color] (gây thêm sát thương/tê liệt quái), [color=#2a6fa8]Phòng thủ[/color] (né, phản đòn, tẩy hiệu ứng xấu...), [color=#2f8f46]Bị động[/color] (giảm phạt khi chết, quái không chạy...).
- Sáu charm chưa có cơ chế trong game sẽ bị khóa "chưa khả dụng" để bạn khỏi tiêu điểm vô ích.

[b]Gán charm cho một loài[/b]
1. Qua tab Bestiary, bấm chọn loài muốn gán.
2. Qua tab Charm, mở khóa charm (ít nhất cấp 1), rồi bấm [b]Gán <tên loài>[/b].
3. Major: loài phải [b]hoàn tất[/b]. Minor: loài phải đạt [b]mức 3[/b]. Mỗi loài tối đa 1 Major + 1 Minor, mỗi charm chỉ gán cho 1 loài.
4. Charm chỉ có tác dụng khi bạn chiến đấu với đúng loài đã gán, kích hoạt theo tỉ lệ % hiển thị trên thẻ charm.

[b]Số slot[/b]: người thường 2 · Premium 6 · Premium + Charm Expansion 25 charm gán cùng lúc (xem "Slot charm đã dùng" ở đầu panel).

[b]Phí[/b]
- Gỡ một charm: level × 100 gold (Charm Expansion còn 75%).
- Đặt lại tất cả: 100.000 gold (+ level × 11.000 nếu level > 100). Hoàn lại toàn bộ Charm points đã tiêu, xóa hết cấp và gán, Minor echoes về 0.
- Lỗi/thiếu điểm/thiếu gold sẽ hiện ở dòng thông báo cuối panel. Server kiểm mọi luật, không thể gian lận từ client.

[b]Boss (Bosstiary)[/b]
- Giết boss để lên cấp 1 / 2 / 3 của boss đó và nhận [b]Boss points[/b]. Bane cần 25/100/300 kill (5/15/30 điểm), Archfoe 5/20/60 kill (10/30/60 điểm), Nemesis 1/3/5 kill (10/30/60 điểm). Kill của người trong party đang chia exp cũng được tính.
- Boss points tăng [b]bonus loot[/b] chung (25% ở 0 điểm, tăng dần theo điểm).
- [b]Slot[/b]: slot 1 mở khi có boss đạt cấp 1; slot 2 mở khi đủ 1500 điểm. Boss trong slot làm mọi món loot rớt nhiều hơn theo bonus (+25% nữa nếu boss đã cấp 3). Chọn ở tab Boss, nút "Chọn vào slot".
- Gỡ boss khỏi slot: 2 lần đầu miễn phí, từ lần 3 tốn gold (100.000, 400.000...).
- [b]Boss tăng cường[/b] mỗi ngày (một boss Archfoe): giết nó được kill ×3 và loot +250%. Không gán được vào slot.
- Hiện thế giới mới có rất ít boss ngoài tự nhiên; phòng boss / lever sẽ có ở bước sau.

[b]Mẹo[/b]: ưu tiên hoàn tất những loài bạn săn nhiều (Hunting Task cũng cộng kill vào Bestiary), dồn Major vào loài khó, Minor vào loài hay đánh trúng.
"""

func show_help() -> void:
	HelpPopup.open(self, "Bestiary & Charm — luật và cách chơi", HELP_BB)   # khung hướng dẫn dùng chung (HelpPopup.gd), cùng phong cách các panel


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
	request.emit({"op": "bestiary_open"})
	if tab == 1:
		request.emit({"op": "bestiary_charms"})
	elif tab == 2:
		_ask_boss()


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


## Đổi tài khoản / nhân vật: bỏ dữ liệu cũ.
func reset() -> void:
	classes = []
	res = {}
	cur_class = ""
	races = []
	cur_race = 0
	detail = {}
	charms = []
	boss = {}
	boss_rows = []
	if status_lab != null:
		status_lab.text = ""
		_set_tab(0)
		_refresh()


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _set_tab(i: int) -> void:
	tab = i
	for k in tab_btns.size():
		(tab_btns[k] as Button).set_pressed_no_signal(k == i)
	body_best.visible = (i == 0)
	body_charm.visible = (i == 1)
	body_boss.visible = (i == 2)
	if i == 1 and visible:
		request.emit({"op": "bestiary_charms"})
	elif i == 2 and visible:
		_ask_boss()


func _ask_boss() -> void:
	request.emit({"op": "bosstiary_open"})
	request.emit({"op": "bosstiary_list", "rarity": boss_rarity})


func _set_rarity(i: int) -> void:
	boss_rarity = i
	for k in rar_btns.size():
		(rar_btns[k] as Button).set_pressed_no_signal(k == i)
	boss_rows = []
	_draw_boss()
	request.emit({"op": "bosstiary_list", "rarity": i})


# ---------------------------------------------------------------- nhận dữ liệu

## `bestiary_classes`: {classes:[{class,total,discovered,completed}], charm:{...}}
func set_classes(msg: Dictionary) -> void:
	classes = msg.get("classes", [])
	res = msg.get("charm", res)
	if cur_class == "" and not classes.is_empty():
		cur_class = str((classes[0] as Dictionary).get("class", ""))
		request.emit({"op": "bestiary_class", "class": cur_class})
	_refresh()


## `bestiary_races`: {class, races:[{id,name,kills,stage,stars,completed}]}
func set_races(msg: Dictionary) -> void:
	if str(msg.get("class", "")) != cur_class:
		return
	races = msg.get("races", [])
	_refresh()


## `bestiary_race`: chi tiết một loài (lộ dần theo stage).
func set_race(msg: Dictionary) -> void:
	if int(msg.get("race", 0)) != cur_race:
		return
	detail = msg
	_refresh()


## `bestiary_charms`: {resources, charms, majors, minors}
func set_charms(msg: Dictionary) -> void:
	res = msg.get("resources", res)
	charms = msg.get("charms", [])
	_refresh()


## `bestiary_entry`: vừa đạt mức mới của một loài -> cập nhật ngay nếu đang mở.
func on_entry(msg: Dictionary) -> void:
	if not visible:
		return
	request.emit({"op": "bestiary_open"})
	if cur_class != "":
		request.emit({"op": "bestiary_class", "class": cur_class})
	if cur_race > 0 and int(msg.get("race", 0)) == cur_race:
		request.emit({"op": "bestiary_race", "race": cur_race})


## `bosstiary_data`: điểm, bonus, slot, boss tăng cường.
func set_boss_data(msg: Dictionary) -> void:
	boss = msg
	_draw_boss()


## `bosstiary_bosses`: danh sách boss theo độ hiếm.
func set_boss_list(msg: Dictionary) -> void:
	if int(msg.get("rarity", -1)) != boss_rarity:
		return
	boss_rows = msg.get("bosses", [])
	_draw_boss()


## `bosstiary_entry`: boss lên cấp -> làm mới nếu đang xem tab Boss.
func on_boss_entry(_msg: Dictionary) -> void:
	if visible and tab == 2:
		_ask_boss()


func show_error(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#b03a2e"))
	status_lab.text = t


func show_info(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#2f8f46"))
	status_lab.text = t


# ---------------------------------------------------------------- vẽ

func _refresh() -> void:
	if points_lab == null:
		return
	points_lab.text = "%s / %s" % [UiKit.fmt_int(int(res.get("points", 0))), UiKit.fmt_int(int(res.get("max", 0)))]
	echoes_lab.text = "%s / %s" % [UiKit.fmt_int(int(res.get("echoes", 0))), UiKit.fmt_int(int(res.get("max_echoes", 0)))]
	slots_lab.text = "%d / %d" % [int(res.get("used", 0)), int(res.get("slots", 0))]
	_draw_classes()
	_draw_races()
	_draw_detail()
	_draw_charms()
	_draw_boss()


func _row_btn(text: String, on: bool, sub := "") -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_stylebox_override("normal", CharPanel._box(UiTheme.s(Color("#efe6cc")), UiTheme.s(Color("#c9b98f")), 2, 5))
	b.add_theme_stylebox_override("hover", CharPanel._box(UiTheme.s(Color("#f6eed6")), UiTheme.accent(), 2, 5))
	b.add_theme_stylebox_override("pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 2, 5))
	b.add_theme_stylebox_override("hover_pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 2, 5))
	for cn in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(cn, Color("#2a3354"))
	for cn in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(cn, Color.WHITE)
	if sub != "":
		b.tooltip_text = sub
	return b


func _draw_classes() -> void:
	_clear(class_box)
	if classes.is_empty():
		class_box.add_child(_small("Đang tải...", 160))
		return
	for c in classes:
		var nm := str(c.get("class", ""))
		var b := _row_btn("%s  %d/%d" % [nm, int(c.get("discovered", 0)), int(c.get("total", 0))], nm == cur_class,
			"Đã gặp %d / %d · hoàn tất %d" % [int(c.get("discovered", 0)), int(c.get("total", 0)), int(c.get("completed", 0))])
		b.pressed.connect(_on_class.bind(nm))
		class_box.add_child(b)


func _on_class(nm: String) -> void:
	cur_class = nm
	cur_race = 0
	detail = {}
	races = []
	request.emit({"op": "bestiary_class", "class": nm})
	_refresh()


func _draw_races() -> void:
	_clear(race_box)
	if races.is_empty():
		race_box.add_child(_small("Chọn một nhóm quái bên trái." if cur_class == "" else "Đang tải...", 220))
		return
	for r in races:
		var rid := int(r.get("id", 0))
		var known = r.get("name") != null
		var nm := str(r.get("name")) if known else "???"
		var txt := nm
		if known:
			txt += "   %s" % [str(int(r.get("kills", 0))) + " kill"]
			if bool(r.get("completed", false)):
				txt += "  ✔"
		var b := _row_btn(txt, rid == cur_race, "" if known else "Chưa gặp loài này")
		b.disabled = not known
		b.pressed.connect(_on_race.bind(rid))
		race_box.add_child(b)


func _on_race(rid: int) -> void:
	cur_race = rid
	detail = {}
	request.emit({"op": "bestiary_race", "race": rid})
	_refresh()


func _kv(k: String, v: String, col := Color(0.1, 0.1, 0.15)) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var kl := UiKit.lab(k, 12, Color(0.4, 0.4, 0.45))
	kl.add_theme_color_override("font_color", UiTheme.muted())
	kl.custom_minimum_size = Vector2(96, 0)
	h.add_child(kl)
	var vl := UiKit.lab(v, 12, col)
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size = Vector2(120, 0)
	h.add_child(vl)
	return h


func _draw_detail() -> void:
	_clear(detail_box)
	if cur_race <= 0:
		detail_box.add_child(_small("Chọn một loài để xem thông tin. Càng giết nhiều, càng lộ nhiều chi tiết.", 300))
		return
	if detail.is_empty():
		detail_box.add_child(_small("Đang tải...", 300))
		return
	var st := int(detail.get("stage", 1))
	var kills := int(detail.get("kills", 0))
	var first := int(detail.get("first", 0))
	var second := int(detail.get("second", 0))
	var to_kill := int(detail.get("to_kill", 0))
	var stars := int(detail.get("stars", 0))
	detail_box.add_child(_bold("%s   %s" % [str(detail.get("name", "")), STAR.repeat(stars)], 16, Color("#b06a00")))
	detail_box.add_child(_small("%s · %s" % [str(detail.get("class", "")), STAGE_NAME.get(st, "")], 300))
	# tiến độ kill tới mốc kế tiếp
	var goal := first if kills < first else (second if kills < second else to_kill)
	var bar := UiKit.bar(Color("#4aa05a"), 16.0)
	bar.max_value = maxf(1.0, float(to_kill))
	bar.value = float(mini(kills, to_kill))
	UiKit.bar_overlay(bar, 10).text = "%s / %s kill" % [UiKit.fmt_int(kills), UiKit.fmt_int(to_kill)]
	detail_box.add_child(bar)
	detail_box.add_child(_small("Mốc: %s (thông tin cơ bản) · %s (kháng, nơi xuất hiện) · %s (hoàn tất, mọi loot)%s" % [
		UiKit.fmt_int(first), UiKit.fmt_int(second), UiKit.fmt_int(to_kill),
		"" if kills >= to_kill else "  → mốc kế: " + UiKit.fmt_int(goal)], 300))
	if st >= 2:
		detail_box.add_child(_kv("Máu", UiKit.fmt_int(int(detail.get("hp", 0)))))
		detail_box.add_child(_kv("Kinh nghiệm", UiKit.fmt_int(int(detail.get("exp", 0)))))
		detail_box.add_child(_kv("Tốc độ", UiKit.fmt_int(int(detail.get("speed", 0)))))
		detail_box.add_child(_kv("Giáp", "%d · giảm sát thương %s%%" % [int(detail.get("armor", 0)), str(snappedf(float(detail.get("mitigation", 0.0)), 0.1))]))
		detail_box.add_child(_kv("Kiểu đánh", ATTACK_NAME.get(int(detail.get("attack_mode", 0)), "?")))
		detail_box.add_child(_kv("Charm points", "%d (nhận khi hoàn tất)" % int(detail.get("charm_points", 0)), Color("#b06a00")))
	else:
		detail_box.add_child(_small("Giết thêm để lộ máu, exp, tốc độ, giáp...", 300))
	if st >= 3:
		detail_box.add_child(_bold("Sát thương nhận vào (%)", 12))
		var el: Dictionary = detail.get("elements", {})
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 2)
		for i in 8:
			var v := int(el.get(str(i), el.get(i, 100)))
			var l := UiKit.lab("%s %d%%" % [ELEM_NAMES[i], v], 12, ELEM_COL[i] if v <= 100 else Color("#b03a2e"))
			if v < 100:
				l.tooltip_text = "Kháng"
			elif v > 100:
				l.tooltip_text = "Yếu"
			g.add_child(l)
		detail_box.add_child(g)
		var loc := str(detail.get("locations", ""))
		detail_box.add_child(_kv("Xuất hiện ở", loc if loc != "" else "(không rõ)"))
	else:
		detail_box.add_child(_small("Đạt %s kill để lộ kháng nguyên tố và nơi xuất hiện." % UiKit.fmt_int(second), 300))
	# loot
	var lines: Array = []
	var hidden := 0
	for it in detail.get("loot", []):
		var nm := str(it.get("name", ""))
		if nm == "" or int(it.get("item", 0)) == 0:
			hidden += 1
		else:
			lines.append("%s%s [%s]" % [nm, " (nhiều)" if bool(it.get("multi", false)) else "", DIFF_NAME.get(int(it.get("difficulty", 0)), "?")])
	detail_box.add_child(_bold("Loot", 12))
	if lines.is_empty() and hidden == 0:
		detail_box.add_child(_small("(không có loot)", 300))
	else:
		if not lines.is_empty():
			detail_box.add_child(_small(", ".join(lines), 300))
		if hidden > 0:
			detail_box.add_child(_small("+ %d món chưa lộ (giết thêm để mở)." % hidden, 300))


# ---------------------------------------------------------------- boss

func _top_card(w: int) -> VBoxContainer:
	var pc := RowKit.card_box()
	pc.custom_minimum_size = Vector2(w, 96)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_top.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	return v


func _draw_boss() -> void:
	if boss_top == null:
		return
	_clear(boss_top)
	_clear(boss_box)
	if boss.is_empty():
		boss_box.add_child(_small("Đang tải...", 400))
		return
	var disabled := not bool(boss.get("enabled", true))
	# thẻ 1: điểm + bonus
	var v1 := _top_card(200)
	v1.add_child(_bold("Boss points", 13))
	v1.add_child(UiKit.lab_raw(UiKit.fmt_int(int(boss.get("points", 0))), 18, Color("#b06a00")))
	v1.add_child(_small("Bonus loot: +%d%% · cấp sau +%d%% ở %s điểm" % [int(boss.get("bonus", 0)), int(boss.get("next_bonus", 0)), UiKit.fmt_int(int(boss.get("next_points", 0)))], 180))
	# thẻ 2: boss tăng cường
	var v2 := _top_card(200)
	var bb: Dictionary = boss.get("boosted", {})
	v2.add_child(_bold("Boss tăng cường hôm nay", 13, Color("#b03a2e")))
	v2.add_child(_bold(str(bb.get("name", "")) if str(bb.get("name", "")) != "" else "(chưa có)", 14))
	v2.add_child(_small("Kill ×%d · loot +%d%%. Không gán vào slot được." % [int(bb.get("kill_bonus", 3)), int(bb.get("loot_bonus", 250))], 180))
	# thẻ slot
	for sl in boss.get("slots", []):
		_slot_card(sl)
	if disabled:
		boss_box.add_child(_small("Bosstiary đang tắt trên server.", 400))
		return
	if boss_rows.is_empty():
		boss_box.add_child(_small("Đang tải...", 400))
		return
	var free_slots: Array = []
	for sl in boss.get("slots", []):
		if bool(sl.get("unlocked", false)) and int(sl.get("boss", 0)) == 0:
			free_slots.append(int(sl.get("slot", 0)))
	for r in boss_rows:
		boss_box.add_child(_boss_row(r, free_slots))


func _slot_card(sl: Dictionary) -> void:
	var v := _top_card(210)
	var si := int(sl.get("slot", 0))
	v.add_child(_bold("Slot %d" % si, 13))
	if not bool(sl.get("unlocked", false)):
		v.add_child(_small("Khóa. %s" % ("Cần boss đạt cấp 1." if si == 1 else "Mở khi đủ %s boss points." % UiKit.fmt_int(int(sl.get("unlock_points", 0)))), 190))
		return
	var bid := int(sl.get("boss", 0))
	if bid == 0:
		v.add_child(_small("Trống. Chọn một boss trong danh sách bên dưới.", 190))
		return
	v.add_child(UiKit.lab("%s · cấp %d · +%d%% loot" % [str(sl.get("name", "")), int(sl.get("level", 0)), int(sl.get("bonus", 0))], 12, Color("#2f8f46")))
	var price := int(boss.get("remove_price", 0))
	var rb := RowKit.act_btn("Gỡ (miễn phí)" if price <= 0 else "Gỡ — %s gold" % UiKit.fmt_int(price), true, 100, "danger", 26)
	rb.add_theme_font_size_override("font_size", 11)
	rb.pressed.connect(func(): request.emit({"op": "bosstiary_slot", "action": "remove", "slot": si}))
	v.add_child(rb)


func _boss_row(r: Dictionary, free_slots: Array) -> Control:
	var card := RowKit.row_card(44)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var known = r.get("name") != null
	var rar := int(r.get("rarity", 0))
	var lv := int(r.get("level", 0))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	h.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	info.add_child(top)
	top.add_child(_bold(str(r.get("name")) if known else "???", 13))
	top.add_child(UiKit.lab(RAR_NAME[clampi(rar, 0, 2)], 11, RAR_COL[clampi(rar, 0, 2)]))
	if bool(r.get("boosted", false)):
		top.add_child(UiKit.lab("★ tăng cường", 11, Color("#b03a2e")))
	var lvls: Array = r.get("levels", [])
	var parts: Array = []
	for i in lvls.size():
		parts.append("%s%d: %d kill (+%d)" % ["✔ " if lv > i else "", i + 1, int(lvls[i].get("kills", 0)), int(lvls[i].get("points", 0))])
	info.add_child(UiKit.lab("Đã giết %d · cấp %d/3 · %s" % [int(r.get("kills", 0)), lv, "  ".join(parts)], 11, Color(0.4, 0.4, 0.45)))
	var id := int(r.get("id", 0))
	var in_slot := false
	for sl in boss.get("slots", []):
		if int(sl.get("boss", 0)) == id:
			in_slot = true
	var can := known and lv >= 1 and not bool(r.get("boosted", false)) and not in_slot and not free_slots.is_empty()
	var b := RowKit.act_btn("Đang trong slot" if in_slot else "Chọn vào slot", can, 120, "primary" if can else "plain", 28)
	if not in_slot and lv < 1:
		b.tooltip_text = "Cần giết boss này tới cấp 1."
	elif bool(r.get("boosted", false)):
		b.tooltip_text = "Boss tăng cường không gán được."
	elif free_slots.is_empty() and not in_slot:
		b.tooltip_text = "Không còn slot trống (gỡ boss khác trước hoặc mở slot 2)."
	b.pressed.connect(func(): request.emit({"op": "bosstiary_slot", "action": "select", "slot": int(free_slots[0]), "boss": id}))
	h.add_child(b)
	return card


# ---------------------------------------------------------------- charm

func _draw_charms() -> void:
	if charm_box == null:
		return
	_clear(charm_box)
	var fee_r := int(res.get("remove_fee", 0))
	var fee_all := int(res.get("reset_fee", 0))
	var sel_name := ""
	for r in races:
		if int(r.get("id", 0)) == cur_race and r.get("name") != null:
			sel_name = str(r.get("name"))
	charm_head.text = "Loài đang chọn để gán: %s  ·  Gỡ 1 charm: %s gold  ·  Đặt lại: %s gold (hoàn toàn bộ điểm)" % [
		sel_name if sel_name != "" else "(chưa chọn — chọn ở tab Bestiary)", UiKit.fmt_int(fee_r), UiKit.fmt_int(fee_all)]
	reset_btn.tooltip_text = "Hoàn lại mọi charm points đã tiêu, xóa mọi cấp & gán. Tốn %s gold." % UiKit.fmt_int(fee_all)
	if charms.is_empty():
		charm_box.add_child(_small("Đang tải...", 400))
		return
	var stage_of_sel := int(detail.get("stage", 0)) if int(detail.get("race", 0)) == cur_race else 0
	for c in charms:
		charm_box.add_child(_charm_row(c, sel_name, stage_of_sel))


func _charm_row(c: Dictionary, sel_name: String, sel_stage: int) -> Control:
	var cid := int(c.get("id", 0))
	var major := str(c.get("category", "")) == "major"
	var tier := int(c.get("tier", 0))
	var avail := bool(c.get("available", true))
	var typ := str(c.get("type", ""))
	var card := RowKit.row_card(64)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	h.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	info.add_child(top)
	top.add_child(_bold(str(c.get("name", "")), 14))
	top.add_child(UiKit.lab("%s · %s" % ["Major" if major else "Minor", TYPE_NAME.get(typ, typ)], 11, TYPE_COL.get(typ, Color(0.3, 0.3, 0.3))))
	top.add_child(UiKit.lab(("Cấp %d/3" % tier) if tier > 0 else "Chưa mở", 11, Color("#b06a00") if tier > 0 else Color(0.45, 0.45, 0.5)))
	info.add_child(_small(str(c.get("desc", "")), 380))
	var chance: Array = c.get("chance", [])
	if tier > 0 and chance.size() >= tier:
		info.add_child(_small("Tỉ lệ hiện tại: %s%%%s" % [str(chance[tier - 1]), ("  →  cấp sau: %s%%" % str(chance[tier])) if (tier < 3 and chance.size() > tier) else ""], 380))
	var rn := str(c.get("race_name", ""))
	if int(c.get("race", 0)) > 0 and rn != "":
		info.add_child(UiKit.lab("Đang gán: %s" % rn, 12, Color("#2f8f46")))
	# nút
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	h.add_child(bv)
	var nxt = c.get("next_cost")
	var unit := "điểm" if major else "echoes"
	var have := int(res.get("points", 0)) if major else int(res.get("echoes", 0))
	var ub: Button
	if nxt == null:
		ub = RowKit.act_btn("Tối đa", false, 170, "plain", 28)
	else:
		ub = RowKit.act_btn(("Mở khóa" if tier == 0 else "Nâng lên cấp %d" % (tier + 1)) + " — %s %s" % [UiKit.fmt_int(int(nxt)), unit], avail and have >= int(nxt), 170, "primary", 28)
	if not avail:
		ub.tooltip_text = "Charm này chưa khả dụng (chưa có cơ chế trong game)."
	ub.pressed.connect(func(): request.emit({"op": "bestiary_charm", "action": "unlock", "charm": cid}))
	bv.add_child(ub)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 3)
	bv.add_child(row2)
	var need_st := 4 if major else 3
	var can_assign := avail and tier > 0 and cur_race > 0 and sel_stage >= need_st
	var ab := RowKit.act_btn("Gán" if sel_name == "" else "Gán " + sel_name, can_assign, 112, "plain", 28)
	ab.add_theme_font_size_override("font_size", 11)
	ab.clip_text = true
	if tier > 0 and not can_assign:
		ab.tooltip_text = "Cần chọn một loài ở tab Bestiary: %s." % ("đã hoàn tất" if major else "đạt mức 3 (Hiểu rõ)")
	ab.pressed.connect(func(): request.emit({"op": "bestiary_charm", "action": "assign", "charm": cid, "race": cur_race}))
	row2.add_child(ab)
	var rb := RowKit.act_btn("Gỡ", int(c.get("race", 0)) > 0, 52, "danger", 28)
	rb.tooltip_text = "Gỡ charm khỏi loài (tốn %s gold)" % UiKit.fmt_int(int(res.get("remove_fee", 0)))
	rb.pressed.connect(func(): request.emit({"op": "bestiary_charm", "action": "remove", "charm": cid}))
	row2.add_child(rb)
	return card
