class_name HighscorePanel
extends PanelContainer
## Panel HIGHSCORES (bảng xếp hạng). Mở bằng icon btn_hightscores trong dock hoặc phím R.
## Hàng 1: tiêu đề + nút X. Hàng 2: tab Level / Magic / Fist / Sword / Axe / Club / Dist / Shield / Fish  +  bộ lọc Vocation.
## Thân: Rank - Name - Vocation - Level (cột cuối đổi nhãn theo tab: Level hoặc Magic Level/Fist/...). Chân: Pages + Results.
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói server `highscores`:
##   gửi : {"op":"highscores","skill":"level","voc":"all","page":0}      (page 0-based; voc: all|knight|druid|sorcerer|paladin|monk)
##   nhận: {"op":"highscores","skill":"level","voc":"all","page":0,"per_page":20,"total":1000,"updated":"9 minutes ago",
##          "rows":[{"rank":1,"name":"...","voc":"Elder Druid","value":3243}, ...]}

signal request(msg: Dictionary)

const PANEL_W := 700.0
const PANEL_H := 520.0
const PER_PAGE := 12
const SKILLS := [["level", "Level"], ["magic", "Magic"], ["fist", "Fist"], ["sword", "Sword"], ["axe", "Axe"],
	["club", "Club"], ["dist", "Dist"], ["shield", "Shield"], ["fish", "Fish"]]
const SKILL_COL := {"level": "Level", "magic": "Magic Lv", "fist": "Fist", "sword": "Sword", "axe": "Axe",
	"club": "Club", "dist": "Dist", "shield": "Shield", "fish": "Fish"}
const VOCS := [["all", "All"], ["knight", "Knight"], ["druid", "Druid"], ["sorcerer", "Sorcerer"], ["paladin", "Paladin"], ["monk", "Monk"]]
const W_RANK := 52
const W_VOC := 150
const W_VAL := 90

var skill := "level"
var voc := "all"
var page := 0
var rows: Array = []
var total := 0

var tab_btns := {}
var voc_opt: OptionButton
var rows_box: VBoxContainer
var val_head: Label
var upd_lab: Label
var res_lab: Label
var status_lab: Label
var pager: Pager


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	# --- hàng 1: tiêu đề (giữ nguyên kiểu panel khác) + cập nhật lần cuối
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	var tt := UiKit.title("Highscores", 17)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tt)
	upd_lab = UiKit.lab("", 12, Color(0.9, 0.9, 0.9))
	head.add_child(upd_lab)
	var x := Button.new()
	x.text = "X"
	x.pressed.connect(hide_panel)
	head.add_child(x)
	# --- hàng 2: tab kỹ năng + lọc nghề
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	root.add_child(trow)
	for s in SKILLS:
		var b := RowKit.tab(str(s[1]), s[0] == skill)
		b.custom_minimum_size = Vector2(0, 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_set_skill.bind(str(s[0])))
		trow.add_child(b)
		tab_btns[str(s[0])] = b
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 6)
	root.add_child(fr)
	fr.add_child(UiKit.lab("Vocation:", 13, Color(0.9, 0.9, 0.9)))
	voc_opt = OptionButton.new()
	voc_opt.focus_mode = Control.FOCUS_NONE
	voc_opt.custom_minimum_size = Vector2(150, 30)
	for i in VOCS.size():
		voc_opt.add_item(str(VOCS[i][1]), i)
	voc_opt.item_selected.connect(_on_voc)
	fr.add_child(voc_opt)
	status_lab = UiKit.lab("", 12, Color(0.8, 0.5, 0.2))
	status_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fr.add_child(status_lab)
	# --- bảng
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	card.add_child(cv)
	var hd := _row_ctrl("Rank", "Name", "Vocation", "Level", true, 0)
	val_head = hd.get_child(0).get_child(3)
	cv.add_child(hd)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 2)
	rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(rows_box)
	pager_wheel_setup(rows_box)
	# --- chân trang: Pages + Results
	var foot := HBoxContainer.new()
	root.add_child(foot)
	foot.add_child(UiKit.lab("Pages:", 13, Color(0.9, 0.9, 0.9)))
	pager = Pager.new()
	pager.alignment = BoxContainer.ALIGNMENT_BEGIN
	pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.page_changed.connect(func(pg: int):
		page = pg
		_request())
	foot.add_child(pager)
	res_lab = UiKit.lab("Results: 0", 13, Color(0.9, 0.9, 0.9))
	foot.add_child(res_lab)
	_fill()


func pager_wheel_setup(area: Control) -> void:
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_WHEEL_UP:
				pager.go(pager.page - 1)
				area.accept_event()
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				pager.go(pager.page + 1)
				area.accept_event())


## Một hàng bảng: [Rank | Name (giãn) | Vocation | Value]. odd = tô nền xen kẽ.
func _row_ctrl(a: String, b: String, c: String, d: String, header: bool, idx: int) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	if header:
		sb.bg_color = UiTheme.s(Color("#d8c9a0"))
	elif idx % 2 == 1:
		sb.bg_color = UiTheme.s(Color("#efe4c6"))
	else:
		sb.bg_color = UiTheme.s(Color("#fffdf6"))
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	pc.add_child(h)
	var txt := [a, b, c, d]
	for i in 4:
		var l := UiKit.lab(str(txt[i]), 13, Color(0.15, 0.15, 0.2))
		if header or i == 1:
			UiKit.make_bold(l)
		if i == 0:
			l.custom_minimum_size = Vector2(W_RANK, 0)
		elif i == 1:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		elif i == 2:
			l.custom_minimum_size = Vector2(W_VOC, 0)
		else:
			l.custom_minimum_size = Vector2(W_VAL, 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
	return pc


func _set_skill(id: String) -> void:
	skill = id
	for k in tab_btns:
		(tab_btns[k] as Button).set_pressed_no_signal(k == id)
	page = 0
	_request()


func _on_voc(idx: int) -> void:
	voc = str(VOCS[idx][0])
	page = 0
	_request()


func _request() -> void:
	status_lab.text = "Đang tải..."
	request.emit({"op": "highscores", "skill": skill, "voc": voc, "page": page})


## Gói server `highscores`. Bỏ qua gói cũ nếu người chơi đã đổi tab/bộ lọc trong lúc chờ.
func set_data(msg: Dictionary) -> void:
	if str(msg.get("skill", skill)) != skill or str(msg.get("voc", voc)) != voc:
		return
	rows = msg.get("rows", [])
	total = int(msg.get("total", rows.size()))
	page = int(msg.get("page", page))
	var per := int(msg.get("per_page", PER_PAGE))
	upd_lab.text = ("Last Update: " + str(msg["updated"])) if msg.has("updated") else ""
	status_lab.text = ""
	pager.page = page
	pager.set_total(total, per)
	_fill()


func _fill() -> void:
	val_head.text = str(SKILL_COL.get(skill, "Level"))
	res_lab.text = "Results: " + UiKit.fmt_int(total)
	for c in rows_box.get_children():
		rows_box.remove_child(c)
		c.queue_free()
	var i := 0
	for r in rows:
		rows_box.add_child(_row_ctrl(str(int(r.get("rank", 0))), str(r.get("name", "")), str(r.get("voc", "")), UiKit.fmt_int(int(r.get("value", 0))), false, i))
		i += 1
	if rows.is_empty():
		var e := UiKit.lab("Chưa có dữ liệu.", 13, Color(0.4, 0.4, 0.45))
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows_box.add_child(e)


func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	_request()


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


func reset() -> void:
	rows = []
	total = 0
	page = 0
	if rows_box != null:
		_fill()


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)
