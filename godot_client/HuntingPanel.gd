class_name HuntingPanel
extends PanelContainer
## Panel HUNTING TASK (server tibia_py/hunting.py, xem HUNTING.md). Mở bằng icon trong Panel icon góc phải-dưới hoặc phím H.
## 3 slot, mỗi slot theo `state` server gửi: 0 khóa · 1 nghỉ (đếm ngược) · 2 chọn từ lưới 9 loài · 3 chọn từ danh sách đầy đủ (Prey Card)
## · 4 đang làm (thanh tiến độ) · 5 xong (Nhận thưởng).
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói `hunt_data` / `hunt_slot`; server kiểm mọi luật + tiền + thẻ.
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)     # Main gửi nguyên dict qua _send

const PANEL_W := 860.0
const PANEL_H := 640.0
const LOCKED := 0
const INACTIVE := 1
const SELECTION := 2
const LIST_SELECTION := 3
const ACTIVE := 4
const COMPLETED := 5
const STAR := "★"
const DIFF_NAME := {1: "Dễ", 2: "Vừa", 3: "Khó"}
const DIFF_COL := {1: Color("#2f8f46"), 2: Color("#b07a00"), 3: Color("#b03a2e")}
const CARD_W := 270

var data := {}
var races := {}            # id (int) -> race dict, gộp từ mọi gói
var all_races: Array = []  # chỉ có trong gói `full` (mở panel): mọi loài chọn được bằng thẻ
var options: Array = []    # bảng thưởng (difficulty, rarity, first_*, second_*)
var sel := {}              # slot id -> race id đang chọn trong lưới
var up := {}               # slot id -> tick "Nâng cấp"
var list_filter := ""
var _t0 := 0.0             # thời điểm nhận gói (để đếm ngược wait_s / free_reroll_s tại chỗ)

## Thanh tiến độ cùng kiểu thanh HP của game: viền navy bo góc, nền tối, phần đầy có gradient (sáng trên – tối dưới), chữ trắng có viền, căn giữa.
class HuntBar extends Control:
	var value := 0.0
	var max_value := 1.0
	var fill_top := Color("#7be495")
	var fill_bot := Color("#2c9c4e")
	var label := ""

	func _init() -> void:
		custom_minimum_size = Vector2(0, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(v: float, m: float, top: Color, bot: Color, txt: String) -> void:
		value = v
		max_value = maxf(1.0, m)
		fill_top = top
		fill_bot = bot
		label = txt
		queue_redraw()

	func _box(col: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
		var b := StyleBoxFlat.new()
		b.bg_color = col
		b.border_color = border
		b.set_border_width_all(bw)
		b.set_corner_radius_all(r)
		return b

	func _draw() -> void:
		var ci := get_canvas_item()
		_box(Color("#12162a"), Color("#0b0e1c"), 2, 5).draw(ci, Rect2(Vector2.ZERO, size))
		var frac := clampf(value / max_value, 0.0, 1.0)
		if frac > 0.0:
			var inner := Rect2(Vector2(2, 2), Vector2(maxf(4.0, (size.x - 4.0) * frac), size.y - 4.0))
			_box(fill_bot, fill_bot, 0, 3).draw(ci, inner)
			var hl := StyleBoxFlat.new()
			hl.bg_color = fill_top
			hl.corner_radius_top_left = 3
			hl.corner_radius_top_right = 3
			hl.draw(ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.5)))
		var font: Font = UiKit.bold_font()
		var fs := 13
		var pos := Vector2(0, (size.y - font.get_height(fs)) * 0.5 + font.get_ascent(fs))
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 4, Color("#0b0e1c"))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)


var title_lab: Label
var points_lab: Label
var cards_lab: Label
var money_lab: Label
var status_lab: Label
var slots_box: HBoxContainer
var _cols := {}            # slot id -> VBoxContainer nội dung thẻ
var _timers := {}          # slot id -> [Label chờ, Button reroll, free_reroll_s gốc, wait_s gốc]
var _tick := 0.0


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
	title_lab = UiKit.title("Hunting Task", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	head.add_child(HelpPopup.help_button(show_help))   # nút "?" tròn cạnh nút X
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	# --- hàng số dư
	var info := RowKit.card_box()
	root.add_child(info)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 18)
	info.add_child(ih)
	points_lab = _stat(ih, "Điểm Hunting:")
	cards_lab = _stat(ih, "Prey Card:")
	money_lab = _stat(ih, "Gold (túi + Bank):")
	# --- 3 slot
	slots_box = HBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 8)
	slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(slots_box)
	for i in 3:
		var pc := RowKit.card_box()
		pc.custom_minimum_size = Vector2(CARD_W, 0)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slots_box.add_child(pc)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_child(sc)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_EXPAND_FILL     # trong ScrollContainer: để spacer đẩy nút xuống đáy như cũ
		sc.add_child(v)
		_cols[i + 1] = v
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.clip_text = true
	root.add_child(status_lab)
	var foot := HBoxContainer.new()
	root.add_child(foot)
	var note := UiKit.lab("Giết đủ số quái của loài đã chọn để nhận điểm. Nhận thưởng xong slot nghỉ 20 giờ.", 11, Color(0.4, 0.4, 0.45))
	note.add_theme_color_override("font_color", UiTheme.muted())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.clip_text = true
	foot.add_child(note)
	var cb := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	cb.pressed.connect(hide_panel)
	foot.add_child(cb)


func _stat(parent: Control, label: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var n := UiKit.lab(label, 12, Color(0.1, 0.1, 0.15))
	h.add_child(n)
	var l := UiKit.lab_raw("0", 14, Color("#b06a00"))
	l.add_theme_font_override("font", UiKit.bold_font())
	h.add_child(l)
	return l


func _bold(t: String, sz := 13) -> Label:
	var l := UiKit.lab(t, sz, Color(0.1, 0.1, 0.15))
	l.add_theme_font_override("font", UiKit.bold_font())
	return l


func _small(t: String, col := Color(0.4, 0.4, 0.45)) -> Label:
	var l := UiKit.lab(t, 11, col)
	l.add_theme_color_override("font_color", UiTheme.muted())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_W - 28, 0)   # có bề rộng tối thiểu: nhãn tự xuống dòng không bị tính cao hàng nghìn px lúc dựng
	return l


# ---------------------------------------------------------------- hướng dẫn

const HELP_BB := """[b]Hunting Task là gì?[/b]
Chọn một loài quái, giết đủ số con yêu cầu để nhận [b]điểm Hunting[/b].

[b]Cách chơi[/b]
1. Mỗi slot đang ở trạng thái [b]chọn[/b]: có lưới 9 loài ngẫu nhiên theo level của bạn.
2. Bấm vào một ô loài (ô được chọn đổi màu nổi bật, chữ trắng, có dấu ✔; viền xanh/cam/đỏ chỉ là độ khó), xem dòng giải thích bên dưới: số quái cần giết và điểm thưởng. Rồi bấm [b]Bắt đầu săn loại quái này[/b]. Dưới ô còn có mục [b]Nơi săn[/b]: map nào có loài đó và đường đi từ thành phố.
3. Ra ngoài giết đúng loài đó. [b]Quái giết trước khi bấm Bắt đầu không được tính.[/b] Thanh tiến độ trong slot tăng sau mỗi con. Cả party đang chia exp cùng được tính; quái do người triệu hồi và boss thì không.
4. Đủ số con, slot báo [b]xong[/b]: bấm [b]Nhận thưởng[/b]. Độ hiếm 4-5 sao có 5% nhân đôi điểm và 5% thêm 50%.
5. Nhận thưởng xong slot [b]nghỉ 20 giờ[/b] rồi mới chọn task mới.

[b]Độ khó và số quái[/b]
Dễ (0-1 sao): 25 con. Vừa (2-3 sao): 100 con. Khó (4-5 sao): 400 con. Loài khó thưởng nhiều hơn. Độ hiếm thưởng (số sao ở đầu thẻ) càng cao điểm càng nhiều.

[b]Nâng cấp ×2[/b]
Khi bạn đã giết đủ số con để [b]mở khóa[/b] một loài (hover ô loài để xem), bạn có thể tick Nâng cấp: số quái gấp đôi, điểm thưởng gấp đôi.

[b]Đổi danh sách / hủy[/b]
Đổi danh sách miễn phí mỗi 20 giờ. Chưa tới hạn thì mất [b]level × 200 gold[/b] (lấy từ túi trước, thiếu thì lấy Bank). Hủy task đang làm cũng mất level × 200 gold và mất tiến độ.

[b]Prey Card[/b]
Dùng 1 thẻ để đổi độ hiếm thưởng, 5 thẻ để chọn bất kỳ loài nào (không bị giới hạn trong lưới 9 loài). Thẻ do GM hoặc nhiệm vụ cấp.

[b]Slot[/b]
Slot 1 mở sẵn. Slot 2 cần tài khoản Premium. Slot 3 đang khóa.

[b]Điểm Hunting[/b]
Hiện là số dư, sau này dùng để đổi danh hiệu hoặc vật phẩm.
"""

func show_help() -> void:
	HelpPopup.open(self, "Hunting Task — luật và cách chơi", HELP_BB)   # khung hướng dẫn dùng chung (HelpPopup.gd), cùng phong cách các panel


# ---------------------------------------------------------------- mở / đóng

## Bấm icon / phím H: đang mở thì đóng, chưa mở thì mở và xin dữ liệu mới.
func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")
	request.emit({"op": "hunt_open"})


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


## Đổi tài khoản / nhân vật: bỏ dữ liệu cũ.
func reset() -> void:
	data = {}
	races = {}
	all_races = []
	options = []
	sel = {}
	up = {}
	list_filter = ""
	_timers.clear()
	if status_lab != null:
		status_lab.text = ""
		for k in _cols:
			_clear(_cols[k])
		points_lab.text = "0"
		cards_lab.text = "0"
		money_lab.text = "0"


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


# ---------------------------------------------------------------- nhận dữ liệu

## `hunt_data`: {enabled, points, cards, money, reroll_price, bonus_reroll_cards, list_all_cards, slots, races, [options, all_races]}
func set_data(msg: Dictionary) -> void:
	data = msg
	_t0 = Time.get_ticks_msec() / 1000.0
	for k in (msg.get("races", {}) as Dictionary):
		_merge_race(int(k), msg["races"][k])
	if msg.has("options"):
		options = msg["options"]
	if msg.has("all_races"):
		all_races = msg["all_races"]
		for r in all_races:
			_merge_race(int(r.get("id", 0)), r)
	_refresh()


## Gộp thông tin loài mới vào bản cũ: gói không có `where` (all_races) không được xóa gợi ý nơi săn đã có.
func _merge_race(rid: int, r: Dictionary) -> void:
	var cur: Dictionary = (races.get(rid, {}) as Dictionary).duplicate()
	cur.merge(r, true)
	races[rid] = cur


## `hunt_slot`: tiến độ một slot đổi (mỗi lần giết) {slot:{…}, races:{id:{…}}}
func set_slot(msg: Dictionary) -> void:
	if data.is_empty():
		return
	for k in (msg.get("races", {}) as Dictionary):
		_merge_race(int(k), msg["races"][k])
	var s: Dictionary = msg.get("slot", {})
	var slots: Array = data.get("slots", [])
	for i in slots.size():
		if int(slots[i].get("id", 0)) == int(s.get("id", -1)):
			slots[i] = s
	if visible:
		_refresh()


## Lỗi / thông báo server khi panel đang mở (msg.code bắt đầu bằng hunt_) -> dòng trạng thái.
func show_error(text: String) -> void:
	_set_status(text, true)


func show_info(text: String) -> void:
	_set_status(text, false)


func _set_status(t: String, is_err: bool) -> void:
	if status_lab == null:
		return
	status_lab.text = t
	status_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.75, 0.25, 0.2) if is_err else Color(0.1, 0.45, 0.2)))


func _elapsed() -> float:
	return Time.get_ticks_msec() / 1000.0 - _t0


func _process(dt: float) -> void:
	if not visible or _timers.is_empty():
		return
	_tick += dt
	if _tick < 1.0:
		return
	_tick = 0.0
	var el := _elapsed()
	for sid in _timers:
		var t: Array = _timers[sid]
		if t[0] != null and is_instance_valid(t[0]):
			t[0].text = _fmt_wait(maxi(0, int(t[3]) - int(el)))
		if t[1] != null and is_instance_valid(t[1]):
			t[1].text = _reroll_text(maxi(0, int(t[2]) - int(el)))


func _fmt_wait(sec: int) -> String:
	return "%d:%02d:%02d" % [sec / 3600, (sec % 3600) / 60, sec % 60]


func _reroll_text(free_s: int) -> String:
	if free_s <= 0:
		return "Đổi danh sách (miễn phí)"
	return "Đổi danh sách (%s gold · hoặc đợi %s)" % [UiKit.fmt_int(int(data.get("reroll_price", 0))), _fmt_wait(free_s)]


# ---------------------------------------------------------------- vẽ

func _refresh() -> void:
	if points_lab == null:
		return
	if not bool(data.get("enabled", true)):
		for k in _cols:
			_clear(_cols[k])
		_cols[1].add_child(_bold("Hunting Task đang tắt."))
		return
	points_lab.text = UiKit.fmt_int(int(data.get("points", 0)))
	cards_lab.text = str(int(data.get("cards", 0)))
	money_lab.text = UiKit.fmt_int(int(data.get("money", 0)))
	_timers.clear()
	var slots: Array = data.get("slots", [])
	for k in _cols:
		_clear(_cols[k])
	for s in slots:
		var sid := int(s.get("id", 0))
		if _cols.has(sid):
			_build_slot(_cols[sid], s)


func _race(rid: int) -> Dictionary:
	return races.get(rid, {"id": rid, "name": "#%d" % rid, "stars": 0, "difficulty": 1, "kills": 0, "to_kill": 0, "unlocked": false})


## Ép mọi phần tử về int (số trong JSON luôn là float trong Godot nên has()/find() với int không khớp).
func _ints(a: Array) -> Array:
	var out: Array = []
	for x in a:
		out.append(int(x))
	return out


func _stars(n: int) -> String:
	return STAR.repeat(clampi(n, 0, 5)) if n > 0 else "–"


func _opt(diff: int, rarity: int) -> Dictionary:
	for o in options:
		if int(o.get("difficulty", 0)) == diff and int(o.get("rarity", 0)) == rarity:
			return o
	return {}


func _build_slot(v: VBoxContainer, s: Dictionary) -> void:
	var sid := int(s.get("id", 0))
	var st := int(s.get("state", 0))
	var head := HBoxContainer.new()
	v.add_child(head)
	var hl := _bold("Slot %d" % sid, 14)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	if st == SELECTION or st == LIST_SELECTION or st == ACTIVE or st == COMPLETED:
		var rar := int(s.get("rarity", 1))
		var rl := UiKit.lab("Độ hiếm thưởng: %s" % _stars(rar), 11, Color(0.5, 0.35, 0.1))
		rl.tooltip_text = "Độ hiếm càng cao thì điểm thưởng càng nhiều."
		head.add_child(rl)
	v.add_child(HSeparator.new())
	match st:
		LOCKED:
			var t := "Slot này đang khóa."
			if sid == 2:
				t = "Slot 2 mở khi tài khoản có Premium."
			elif sid == 3:
				t = "Slot 3 đang khóa (mở bằng cấu hình HUNT_FREE_THIRD_SLOT trên server)."
			v.add_child(_small(t))
		INACTIVE:
			v.add_child(_small("Vừa nhận thưởng, slot đang nghỉ. Còn:"))
			var wl := UiKit.lab_raw(_fmt_wait(int(s.get("wait_s", 0))), 22, Color("#b06a00"))
			wl.add_theme_font_override("font", UiKit.bold_font())
			wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(wl)
			_timers[sid] = [wl, null, 0, int(s.get("wait_s", 0))]
		SELECTION:
			_build_selection(v, s)
		LIST_SELECTION:
			_build_list_selection(v, s)
		ACTIVE, COMPLETED:
			_build_active(v, s, st == COMPLETED)


func _build_selection(v: VBoxContainer, s: Dictionary) -> void:
	var sid := int(s.get("id", 0))
	var lst: Array = _ints(s.get("list", []))   # JSON của Godot trả mọi số là float: Array.has(int) sẽ sai nếu không ép int
	v.add_child(_small("Chọn 1 loài để săn:"))
	v.add_child(_small("Quái giết trước khi bắt đầu KHÔNG được tính."))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	if not lst.has(int(sel.get(sid, 0))):
		sel[sid] = 0
	for rid in lst:
		var r := _race(int(rid))
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(80, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text = "%s\n%s" % [str(r.get("name", "")), _stars(int(r.get("stars", 0)))]
		b.tooltip_text = "%s\nĐộ khó: %s · %s sao\nTổng đã giết (Bestiary, không phải tiến độ task): %s · cần %s để mở khóa nâng cấp x2%s" % [str(r.get("name", "")), DIFF_NAME.get(int(r.get("difficulty", 1)), "?"),
			int(r.get("stars", 0)), UiKit.fmt_int(int(r.get("kills", 0))), UiKit.fmt_int(int(r.get("to_kill", 0))),
			"\nĐã mở khóa: có thể nâng cấp (x2)" if bool(r.get("unlocked", false)) else ""]
		b.add_theme_font_size_override("font_size", 11)
		var dcol: Color = DIFF_COL.get(int(r.get("difficulty", 1)), Color.GRAY)
		b.add_theme_stylebox_override("normal", CharPanel._box(UiTheme.s(Color("#f6eed6")), dcol.lightened(0.3), 2, 5))
		b.add_theme_stylebox_override("hover", CharPanel._box(UiTheme.s(Color("#fffdf6")), dcol, 2, 5))
		b.add_theme_stylebox_override("pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 3, 5))
		b.add_theme_stylebox_override("hover_pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 3, 5))
		for cn in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(cn, Color(0.1, 0.1, 0.15))
		for cn in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(cn, Color.WHITE)
		b.button_pressed = int(sel.get(sid, 0)) == int(rid)
		if b.button_pressed:
			b.text = "✔ " + b.text
		b.pressed.connect(_on_pick.bind(sid, int(rid)))
		grid.add_child(b)
	var chosen := int(sel.get(sid, 0))
	var chk := CheckBox.new()
	chk.text = "Nâng cấp (x2 số quái, x2 thưởng)"
	chk.add_theme_font_size_override("font_size", 11)
	var can_up := chosen > 0 and bool(_race(chosen).get("unlocked", false))
	chk.disabled = not can_up
	chk.button_pressed = can_up and bool(up.get(sid, false))
	chk.tooltip_text = "Chỉ nâng cấp được khi đã giết đủ số quái để mở khóa loài này." if not can_up else "Nâng cấp loài này."
	chk.toggled.connect(func(on: bool): up[sid] = on; _refresh())
	v.add_child(chk)
	v.add_child(_small(_preview(s, chosen, chk.button_pressed)))
	if chosen > 0:
		v.add_child(_where_box(_race(chosen), true))
	var pick := RowKit.act_btn("Bắt đầu săn loại quái này" if chosen > 0 else "Hãy chọn quái đi săn", chosen > 0, 100, "primary", 36)
	pick.tooltip_text = "Bấm một ô quái trong lưới để chọn (ô được chọn đổi màu, chữ trắng, có dấu ✔; viền xanh/cam/đỏ chỉ là độ khó), rồi bấm nút này để bắt đầu." if chosen <= 0 else "Bắt đầu task với loài đã chọn."
	pick.pressed.connect(_on_select.bind(sid))
	v.add_child(pick)
	var rr := RowKit.act_btn(_reroll_text(int(s.get("free_reroll_s", 0))), true, 100, "plain", 30)
	rr.add_theme_font_size_override("font_size", 11)
	rr.pressed.connect(_act.bind(sid, "list_reroll"))
	v.add_child(rr)
	_timers[sid] = [null, rr, int(s.get("free_reroll_s", 0)), 0]
	var br := RowKit.act_btn("Đổi độ hiếm thưởng (%d Prey Card)" % int(data.get("bonus_reroll_cards", 1)), int(data.get("cards", 0)) >= int(data.get("bonus_reroll_cards", 1)), 100, "plain", 30)
	br.add_theme_font_size_override("font_size", 11)
	br.pressed.connect(_act.bind(sid, "rewards_reroll"))
	v.add_child(br)
	var la := RowKit.act_btn("Chọn bất kỳ loài (%d Prey Card)" % int(data.get("list_all_cards", 5)), int(data.get("cards", 0)) >= int(data.get("list_all_cards", 5)), 100, "plain", 30)
	la.add_theme_font_size_override("font_size", 11)
	la.pressed.connect(_act.bind(sid, "list_all_cards"))
	v.add_child(la)


## Khung "Nơi săn" (dữ liệu `where` từ server: maps, route, note). compact=true: gọn cho màn chọn; false: đầy đủ cho slot đang làm.
func _where_box(r: Dictionary, compact: bool) -> Control:
	var w: Dictionary = r.get("where", {})
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var ms: Array = w.get("maps", [])
	var head := _bold("Nơi săn", 12)
	head.add_theme_color_override("font_color", Color("#2a6a9a"))
	box.add_child(head)
	var shown := mini(ms.size(), 2 if compact else 4)
	for i in shown:
		var m: Dictionary = ms[i]
		var rec: Array = m.get("rec", [0, 0])
		var ml := _small("▸ %s  (cấp %d–%d)" % [str(m.get("name", "")), int(rec[0]), int(rec[1])])
		ml.add_theme_color_override("font_color", Color(0.1, 0.1, 0.15))
		box.add_child(ml)
	if ms.size() > shown:
		box.add_child(_small("… và %d vùng khác" % (ms.size() - shown)))
	var route := str(w.get("route", ""))
	if route != "":
		box.add_child(_small("Đường đi: " + route))
	var note := str(w.get("note", ""))
	if note != "":
		var nl := _small(note)
		nl.add_theme_color_override("font_color", Color("#5a4a2a"))
		box.add_child(nl)
	return box


func _preview(s: Dictionary, rid: int, upgrade: bool) -> String:
	if rid <= 0:
		return "Chọn một ô để xem số quái và điểm thưởng."
	var r := _race(rid)
	var o := _opt(int(r.get("difficulty", 1)), int(s.get("rarity", 1)))
	if o.is_empty():
		return "%s · cần giết %s con" % [str(r.get("name", "")), UiKit.fmt_int(int(r.get("to_kill", 0)))]
	var k := int(o.get("second_kills" if upgrade else "first_kills", 0))
	var rw := int(o.get("second_reward" if upgrade else "first_reward", 0))
	return "%s: giết %s con, thưởng %s điểm (độ khó %s)." % [str(r.get("name", "")), UiKit.fmt_int(k), UiKit.fmt_int(rw), DIFF_NAME.get(int(r.get("difficulty", 1)), "?")]


func _build_list_selection(v: VBoxContainer, s: Dictionary) -> void:
	var sid := int(s.get("id", 0))
	v.add_child(_small("Đã dùng Prey Card: chọn BẤT KỲ loài nào."))
	var search := LineEdit.new()
	search.placeholder_text = "Tìm loài..."
	search.clear_button_enabled = true
	search.text = list_filter
	v.add_child(search)
	var holder := Control.new()   # bọc ItemList trong Control thường: ItemList nhiều dòng sẽ không đẩy cỡ panel phình ra
	holder.custom_minimum_size = Vector2(0, 200)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	v.add_child(holder)
	var il := ItemList.new()
	il.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(il)
	var ids: Array = []
	var fill := func():
		il.clear()
		ids.clear()
		var q := search.text.strip_edges().to_lower()
		for r in all_races:
			var nm := str(r.get("name", ""))
			if q != "" and nm.to_lower().find(q) < 0:
				continue
			il.add_item("%s   %s" % [nm, _stars(int(r.get("stars", 0)))])
			ids.append(int(r.get("id", 0)))
			if ids.size() >= 250:
				break
	fill.call()
	search.text_changed.connect(func(t: String): list_filter = t; fill.call())
	var chk := CheckBox.new()
	chk.text = "Nâng cấp (nếu loài đã mở khóa)"
	chk.add_theme_font_size_override("font_size", 11)
	chk.button_pressed = bool(up.get(sid, false))
	chk.toggled.connect(func(on: bool): up[sid] = on)
	v.add_child(chk)
	var pick := RowKit.act_btn("Chọn loài này", false, 100)
	v.add_child(pick)
	il.item_selected.connect(func(i: int):
		sel[sid] = ids[i]
		pick.disabled = false)
	pick.pressed.connect(func():
		var rid := int(sel.get(sid, 0))
		if rid > 0:
			request.emit({"op": "hunt_action", "slot": sid, "action": "select", "race": rid, "upgrade": chk.button_pressed}))


func _build_active(v: VBoxContainer, s: Dictionary, done: bool) -> void:
	var sid := int(s.get("id", 0))
	var r := _race(int(s.get("race", 0)))
	var nm := _bold(str(r.get("name", "")), 16)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override("font_color", UiTheme.ink(Color(0.85, 0.35, 0.2)))
	v.add_child(nm)
	var sub := _small("%s · độ khó %s%s" % [_stars(int(r.get("stars", 0))), DIFF_NAME.get(int(r.get("difficulty", 1)), "?"), " · ĐÃ NÂNG CẤP x2" if bool(s.get("upgrade", false)) else ""])
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var need := maxi(1, int(s.get("need", 1)))
	var kills := mini(int(s.get("kills", 0)), need)
	var bar := HuntBar.new()
	if done:
		bar.setup(kills, need, Color("#ffe27a"), Color("#d49a12"), "Hoàn thành  %s/%s" % [UiKit.fmt_int(kills), UiKit.fmt_int(need)])
	else:
		bar.setup(kills, need, Color("#7be495"), Color("#2c9c4e"), "%s/%s" % [UiKit.fmt_int(kills), UiKit.fmt_int(need)])
	v.add_child(bar)
	var rw := _bold("Thưởng: %s điểm" % UiKit.fmt_int(int(s.get("reward", 0))), 14)
	rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rw.add_theme_color_override("font_color", Color("#b06a00"))
	v.add_child(rw)
	if int(s.get("rarity", 1)) >= 4:
		v.add_child(_small("Độ hiếm cao: có 5% nhận gấp đôi, 5% nhận thêm 50%."))
	v.add_child(HSeparator.new())
	v.add_child(_where_box(r, false))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	if done:
		var claim := RowKit.act_btn("Nhận thưởng", true, 100, "primary", 36)
		claim.pressed.connect(_act.bind(sid, "claim"))
		v.add_child(claim)
	else:
		v.add_child(_small("Giết quái thuộc loài này để tăng tiến độ (cả party đang chia exp cũng được tính)."))
		var cancel := RowKit.act_btn("Hủy task (%s gold)" % UiKit.fmt_int(int(data.get("reroll_price", 0))), true, 100, "danger", 30)
		cancel.pressed.connect(_on_cancel.bind(sid))
		v.add_child(cancel)


# ---------------------------------------------------------------- hành động

func _on_pick(sid: int, rid: int) -> void:
	sel[sid] = rid if int(sel.get(sid, 0)) != rid else 0
	_refresh()


func _on_select(sid: int) -> void:
	var rid := int(sel.get(sid, 0))
	if rid <= 0:
		return
	var upg := bool(up.get(sid, false)) and bool(_race(rid).get("unlocked", false))
	request.emit({"op": "hunt_action", "slot": sid, "action": "select", "race": rid, "upgrade": upg})
	sel[sid] = 0
	up[sid] = false


func _on_cancel(sid: int) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.dialog_text = "Hủy task đang làm? Mất %s gold và tiến độ hiện tại." % UiKit.fmt_int(int(data.get("reroll_price", 0)))
	dlg.title = "Hủy Hunting Task"
	dlg.confirmed.connect(func():
		_act(sid, "cancel")
		dlg.queue_free())
	dlg.canceled.connect(func(): dlg.queue_free())
	get_tree().root.add_child(dlg)   # cửa sổ con để ở root: không làm panel đổi cỡ
	dlg.popup_centered()


func _act(sid: int, action: String) -> void:
	request.emit({"op": "hunt_action", "slot": sid, "action": action})
