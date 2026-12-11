class_name PointShopPanel
extends PanelContainer
## Panel NPC "Cửa hàng điểm" (server points_shop.py, xem POINT_SHOP.md). Click NPC type "pointshop" -> server gửi `pointshop_pub`:
##   {id,name,task,boss:{available,points,spent},max_qty,items:[{id,tab,name,desc,price,kind,item,item_name,count,level,limit,bought,remaining,blocked}]}
## Hai tab: "Hunting Task" (tiêu Hunting Task points) và "Boss Points" (tiêu số dư Boss Points: đã kiếm − đã tiêu; điểm đã kiếm vẫn giữ bonus loot).
## Mỗi dòng: icon, tên + mô tả, giá, số gói, nút Mua. Mua nhiều tiền (>= CONFIRM_FROM điểm) cần bấm 2 lần ("Chắc chắn?").
## Server kiểm mọi điều kiện và gửi lại `pointshop_pub` sau mỗi lần mua; panel chỉ gửi yêu cầu `pshop_buy` và vẽ lại.
## Bo góc nhỏ (5px), viền mảnh (2px).

signal buy(npc_id: String, item_id: String, n: int)
signal closed(npc_id: String)

const PANEL_W := 640.0
const PANEL_H := 540.0
const PER_PAGE := 6
const ROW_H := 62
const CONFIRM_FROM := 500          # tổng điểm của lần mua từ mức này trở lên thì cần bấm 2 lần
const SINGLE := ["charm_expansion", "stamina", "boss_cd_reset"]   # mirror points_shop.SINGLE: chỉ mua 1 gói
const BLOCK_TEXT := {"level": "Chưa đủ level", "limit": "Đã mua hết", "owned": "Đã sở hữu"}

var npc_id := ""
var data := {}
var tab := "task"
var armed := ""                    # "<item id>:<n>" đang chờ bấm lần 2
var qty := {}                      # item id -> số gói đang chọn (giữ khi vẽ lại)
var title_lab: Label
var task_lab: Label
var boss_lab: Label
var boss_pill: Control
var status_lab: Label
var rows: VBoxContainer
var pager: Pager
var tab_btns := {}


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	clip_contents = true
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	v.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("Cửa hàng điểm", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	# hai ô số dư
	var bal := HBoxContainer.new()
	bal.add_theme_constant_override("separation", 8)
	v.add_child(bal)
	var tp := _pill("Hunting Task", Color("#2f6fb3"))
	task_lab = tp.get_meta("val")
	bal.add_child(tp)
	boss_pill = _pill("Boss Points", Color("#b3552f"))
	boss_lab = boss_pill.get_meta("val")
	bal.add_child(boss_pill)
	# tab
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	for t in [["task", "Hunting Task"], ["boss", "Boss Points"]]:
		var b := RowKit.tab(str(t[1]), t[0] == tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key := str(t[0])
		b.pressed.connect(func(): _set_tab(key))
		tabs.add_child(b)
		tab_btns[key] = b
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.add_theme_color_override("font_color", UiTheme.muted())
	status_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lab.custom_minimum_size = Vector2(PANEL_W - 24.0, 32)
	v.add_child(status_lab)
	var area := VBoxContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	v.add_child(area)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	area.add_child(rows)
	pager = Pager.new()
	pager.page_changed.connect(func(_p): _refresh())
	v.add_child(pager)
	pager.attach_wheel(area)


## Ô số dư: nhãn nhỏ + số đậm. Số nằm trong meta "val" để cập nhật.
func _pill(title: String, col: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := CharPanel._box(UiTheme.s(Color("#fffaf0")), col, 2, 5)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	var t := UiKit.lab_raw(title, 13, Color(0.35, 0.35, 0.42))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var val := UiKit.lab_raw("0", 16, col)
	val.add_theme_font_override("font", UiKit.bold_font())
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	p.set_meta("val", val)
	return p


## Server gửi `pointshop_pub` (mở NPC, hoặc sau mỗi lần mua).
func show_panel(msg: Dictionary) -> void:
	if str(msg.get("id", "")) != npc_id:
		pager.page = 0
		status_lab.text = ""
	npc_id = str(msg.get("id", ""))
	data = msg
	armed = ""
	visible = true
	_refresh()
	_center()


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)


func hide_panel() -> void:
	if visible:
		visible = false
		closed.emit(npc_id)


## Ẩn mà không báo server (panel NPC khác thay thế, hoặc server tự đóng).
func hide_silent() -> void:
	visible = false


func _set_tab(t: String) -> void:
	tab = t
	armed = ""
	pager.page = 0
	_refresh()


func _items() -> Array:
	var out: Array = []
	for it in data.get("items", []):
		if str(it.get("tab", "")) == tab:
			out.append(it)
	return out


func _balance(t: String) -> int:
	if t == "task":
		return int(data.get("task", 0))
	return int(data.get("boss", {}).get("available", 0))


func _refresh() -> void:
	title_lab.text = str(data.get("name", "Cửa hàng điểm"))
	task_lab.text = UiKit.fmt_int(_balance("task"))
	var b: Dictionary = data.get("boss", {})
	boss_lab.text = UiKit.fmt_int(int(b.get("available", 0)))
	boss_pill.tooltip_text = "Điểm đã kiếm: %s  ·  đã tiêu: %s\nTiêu điểm KHÔNG làm mất bonus loot Reward Chest hay slot Bosstiary." % [
		UiKit.fmt_int(int(b.get("points", 0))), UiKit.fmt_int(int(b.get("spent", 0)))]
	for k in tab_btns:
		tab_btns[k].set_pressed_no_signal(k == tab)
	for c in rows.get_children():
		rows.remove_child(c)   # gỡ ngay để min-size không cộng dồn thẻ cũ
		c.queue_free()
	var list := _items()
	pager.set_total(list.size(), PER_PAGE)
	if list.is_empty():
		rows.add_child(UiKit.lab("(Chưa có món nào)", 13, Color(0.4, 0.4, 0.45)))
	else:
		for it in Pager.slice(list, pager.page, PER_PAGE):
			rows.add_child(_row(it))
	_center()
	call_deferred("_center")


func _max_qty(it: Dictionary) -> int:
	if SINGLE.has(str(it.get("kind", ""))):
		return 1
	var m := int(data.get("max_qty", 100))
	var lim = it.get("remaining")
	if lim != null:
		m = mini(m, int(lim))
	return maxi(1, m)


func _row(it: Dictionary) -> Control:
	var iid := str(it.get("id", ""))
	var price := int(it.get("price", 0))
	var kind := str(it.get("kind", ""))
	var blocked = it.get("blocked")
	var maxq := _max_qty(it)
	var n := clampi(int(qty.get(iid, 1)), 1, maxq)
	var card := RowKit.row_card(ROW_H)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	h.add_child(_icon(it))
	var sub := _sub_text(it)
	var nb := RowKit.name_box(str(it.get("name", "?")), sub)
	card.tooltip_text = str(it.get("desc", ""))
	h.add_child(nb)
	var total_lab := UiKit.lab_raw("", 14, Color("#8a4b12"))
	total_lab.add_theme_font_override("font", UiKit.bold_font())
	total_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total_lab.custom_minimum_size = Vector2(86, 0)
	total_lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(total_lab)
	var spin: SpinBox = null
	if maxq > 1:
		spin = SpinBox.new()
		spin.min_value = 1
		spin.max_value = maxq
		spin.value = n
		spin.step = 1
		spin.custom_minimum_size = Vector2(76, 30)
		spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		RowKit.right_spin(spin)
		spin.tooltip_text = "Số gói (tối đa %d)" % maxq
		h.add_child(spin)
	var enough := _balance(tab) >= price * n
	var label := "Mua"
	if armed == "%s:%d" % [iid, n]:
		label = "Chắc chắn?"
	var btn := RowKit.act_btn(label, blocked == null and enough, 92, "primary", 34)
	if blocked != null:
		btn.text = str(BLOCK_TEXT.get(str(blocked), "Không mua được"))
		btn.custom_minimum_size = Vector2(110, 34)
	elif not enough:
		btn.tooltip_text = "Không đủ điểm (cần %s, có %s)" % [UiKit.fmt_int(price * n), UiKit.fmt_int(_balance(tab))]
	h.add_child(btn)
	_set_total(total_lab, price, n)
	var update := func(val: float):
		var q := clampi(int(val), 1, maxq)
		qty[iid] = q
		armed = ""
		_set_total(total_lab, price, q)
		var ok := blocked == null and _balance(tab) >= price * q
		btn.disabled = not ok
		if ok:
			btn.text = "Mua"
	if spin != null:
		spin.value_changed.connect(update)
	btn.pressed.connect(func():
		var q := clampi(int(spin.value) if spin != null else 1, 1, maxq)
		var key := "%s:%d" % [iid, q]
		if price * q >= CONFIRM_FROM and armed != key:
			armed = key
			btn.text = "Chắc chắn?"
			return
		armed = ""
		status_lab.text = ""
		buy.emit(npc_id, iid, q))
	return card


func _set_total(l: Label, price: int, n: int) -> void:
	l.text = "%s điểm" % UiKit.fmt_int(price * n)


func _sub_text(it: Dictionary) -> String:
	var parts: Array = []
	var d := str(it.get("desc", ""))
	if d != "":
		parts.append(d)
	if int(it.get("level", 1)) > 1:
		parts.append("Cần level %d" % int(it.get("level", 1)))
	var lim := int(it.get("limit", 0))
	if lim > 0:
		parts.append("Đã mua %d/%d" % [int(it.get("bought", 0)), lim])
	return "  ·  ".join(parts)


## Icon: món vật phẩm dùng icon item thật; còn lại (Prey Card, charm, stamina, reset) là ô màu có chữ cái.
func _icon(it: Dictionary) -> Control:
	var kind := str(it.get("kind", ""))
	if kind == "item" and int(it.get("item", 0)) > 0:
		return RowKit.item_icon(int(it.get("item", 0)), str(it.get("item_name", it.get("name", ""))), 44)
	var glyph := {"prey_cards": "P", "charm_points": "C", "charm_expansion": "C+", "stamina": "S", "boss_cd_reset": "R"}
	var col := {"prey_cards": "#7a5fc2", "charm_points": "#2f8f8a", "charm_expansion": "#2f8f8a", "stamina": "#3f9a4a", "boss_cd_reset": "#b3552f"}
	var frame := PanelContainer.new()
	var c := Color(str(col.get(kind, "#888888")))
	frame.add_theme_stylebox_override("panel", CharPanel._box(c.lightened(0.55), c, 2, 5))
	frame.custom_minimum_size = Vector2(44, 44)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UiKit.lab_raw(str(glyph.get(kind, "?")), 16, c.darkened(0.25))
	l.add_theme_font_override("font", UiKit.bold_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(l)
	return frame


func show_error(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#b03a2e"))
	status_lab.text = t


func show_ok(t: String) -> void:
	status_lab.add_theme_color_override("font_color", Color("#2f8f46"))
	status_lab.text = t
