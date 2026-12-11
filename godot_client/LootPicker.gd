class_name LootPicker
extends PanelContainer
## Bảng chọn món cho ô "nhặt đồ chỉ định" của Auto Loot: 4 tab (Vũ khí / Trang bị / Đạn / Khác) + tìm kiếm + lưới thẻ 2 cột x 4 hàng + phân trang.
## Danh sách món do SERVER gửi (op `loot_catalog {tab}` -> `loot_catalog {tab, items:[[id, tên], ...]}`), client nhớ theo tab và tự lọc bằng thanh tìm kiếm.
## Dùng: add_child -> build() -> open_for(ô_mở, id_đang_chọn). Chọn thẻ -> signal picked(id); "Xoá ô" -> picked(0).

signal tab_requested(tab: String)
signal picked(item_id: int)

const W := 560.0
const H := 450.0
const PER_PAGE := 8
const TABS := [["weapon", "Vũ khí"], ["equip", "Trang bị"], ["ammo", "Đạn"], ["other", "Khác"]]
const TAB_COLORS := {"weapon": Color(0.9, 0.5, 0.4), "equip": Color(0.55, 0.7, 0.95), "ammo": Color(0.85, 0.75, 0.4), "other": Color(0.62, 0.72, 0.85)}

var tab := "weapon"
var query := ""
var current_id := 0
var catalogs := {}     # tab -> Array [[id, tên], ...] (nhận từ server)
var opener: Control    # ô vuông đang mở bảng (bấm lại / bấm ra ngoài thì đóng)

var _grid: GridContainer
var _pager: Pager
var _count: Label
var _now: Label
var _search: LineEdit
var _tab_btns := {}


func build() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style())
	top_level = true     # container cha không sắp xếp; toạ độ theo màn hình
	visible = false
	z_index = 60
	custom_minimum_size = Vector2(W, H)
	UiKit.block_world(self)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	var tt := UiKit.title("Chọn món nhặt", 16)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tt)
	var x := Button.new()
	x.text = "X"
	x.pressed.connect(close)
	head.add_child(x)
	_now = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	_now.add_theme_color_override("font_color", UiTheme.muted())
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_now)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for t in TABS:
		var tb := Button.new()
		tb.text = str(t[1])
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 34)
		tb.add_theme_font_size_override("font_size", 14)
		tb.add_theme_font_override("font", UiKit.bold_font())
		tb.add_theme_stylebox_override("normal", CharPanel._box(UiTheme.s(Color("#e8dcc0")), UiTheme.s(Color("#c9b98f")), 2, 5))
		tb.add_theme_stylebox_override("hover", CharPanel._box(UiTheme.s(Color("#f1e7cc")), UiTheme.accent(), 2, 5))
		tb.add_theme_stylebox_override("pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 2, 5))
		tb.add_theme_stylebox_override("hover_pressed", CharPanel._box(UiTheme.accent(), UiTheme.accent_dark(), 2, 5))
		for cn in ["font_pressed_color", "font_hover_pressed_color"]:
			tb.add_theme_color_override(cn, Color.WHITE)
		tb.pressed.connect(_set_tab.bind(str(t[0])))
		tabs.add_child(tb)
		_tab_btns[str(t[0])] = tb
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CharPanel._card_box())
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	_search = LineEdit.new()
	_search.placeholder_text = "Tìm theo tên..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(t: String):
		query = t.strip_edges().to_lower()
		_pager.page = 0
		_fill())
	cv.add_child(_search)
	var area := VBoxContainer.new()   # đúng 4 hàng thẻ, cao cố định, KHÔNG cuộn: lăn chuột = đổi trang
	area.custom_minimum_size = Vector2(0, 4 * 50 + 3 * 6)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	cv.add_child(area)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(_grid)
	_count = UiKit.lab("", 11, Color(0.4, 0.4, 0.45))
	_count.add_theme_color_override("font_color", UiTheme.muted())
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_count)
	_pager = Pager.new()
	_pager.page_changed.connect(func(_p): _fill())
	var foot := HBoxContainer.new()
	cv.add_child(foot)
	var fl := Control.new()
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fl)
	_pager.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.add_child(_pager)
	var fr := HBoxContainer.new()
	fr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fr.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(fr)
	var clear := Button.new()
	clear.text = "Xoá ô"
	clear.focus_mode = Control.FOCUS_NONE
	clear.custom_minimum_size = Vector2(0, 28)
	clear.add_theme_font_size_override("font_size", 13)
	clear.add_theme_font_override("font", UiKit.bold_font())
	var red := Color("#e57373")
	clear.add_theme_stylebox_override("normal", CharPanel._box(red, red.darkened(0.25), 2, 5))
	clear.add_theme_stylebox_override("hover", CharPanel._box(red.lightened(0.12), red.darkened(0.25), 2, 5))
	clear.add_theme_stylebox_override("pressed", CharPanel._box(red.darkened(0.1), red.darkened(0.35), 2, 5))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		clear.add_theme_color_override(cn, Color.WHITE)
	clear.pressed.connect(func():
		picked.emit(0)
		close())
	fr.add_child(clear)
	_pager.attach_wheel(area)


## Mở bảng cạnh ô `slot`; `cur` = id đang chọn ở ô đó (0 = trống). Tab mở đầu = tab của món đang chọn nếu đã biết, không thì tab hiện tại.
func open_for(slot: Control, cur: int) -> void:
	opener = slot
	current_id = cur
	query = ""
	_search.text = ""
	_pager.page = 0
	_now.text = ("Đang chọn: %s" % TibiaUI.name_of(cur)) if cur > 0 else "Ô trống · chọn một thẻ bên dưới"
	visible = true
	_set_tab(tab)
	_place(slot)
	_place.call_deferred(slot)


func close() -> void:
	visible = false
	opener = null


## Đổi map: danh sách món theo quái của map, nên bỏ cache cũ (lần mở/đổi tab kế tiếp sẽ xin lại).
func reset_catalogs() -> void:
	catalogs.clear()
	if visible:
		close()


## Server trả danh sách của một tab.
func set_catalog(p_tab: String, items: Array) -> void:
	var list: Array = []
	for e in items:
		if e is Array and e.size() >= 2:
			list.append([int(e[0]), str(e[1])])
	catalogs[p_tab] = list
	if visible and p_tab == tab:
		_fill()


func _place(slot: Control) -> void:
	if slot == null or not is_instance_valid(slot):
		return
	var vp := get_viewport_rect().size
	var w := minf(W, vp.x - 16.0)
	size = Vector2(w, maxf(size.y, H))
	var pos := slot.global_position + Vector2(0, slot.size.y + 4.0)
	if pos.y + size.y > vp.y - 6.0:
		pos.y = slot.global_position.y - size.y - 4.0
	global_position = Vector2(clampf(pos.x, 8.0, maxf(8.0, vp.x - w - 8.0)), clampf(pos.y, 8.0, maxf(8.0, vp.y - size.y - 8.0)))


func _input(ev: InputEvent) -> void:
	if visible and ev is InputEventMouseButton and ev.pressed:
		if not get_global_rect().has_point(ev.position) and not (opener != null and is_instance_valid(opener) and opener.get_global_rect().has_point(ev.position)):
			close()


func _set_tab(t: String) -> void:
	tab = t
	_pager.page = 0
	if not catalogs.has(tab):
		tab_requested.emit(tab)   # chưa có danh sách của tab này: xin server (về qua set_catalog)
	_fill()


func _card(title: String, sub: String, accent: Color, tex: Texture2D, tip: String, is_cur: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var base := UiTheme.accent_light() if is_cur else Color("#fbf3dc")
	var edge := UiTheme.accent() if is_cur else Color("#bfae82")
	b.add_theme_stylebox_override("normal", CharPanel._box(base, edge, 3 if is_cur else 2, 5))
	b.add_theme_stylebox_override("hover", CharPanel._box(base.lightened(0.2), UiTheme.accent(), 2, 5))
	b.add_theme_stylebox_override("pressed", CharPanel._box(base, UiTheme.accent_dark(), 3, 5))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	var ph := PanelContainer.new()
	ph.custom_minimum_size = Vector2(38, 38)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_theme_stylebox_override("panel", CharPanel._box(UiTheme.s(Color("#e8dcc0")), accent, 2, 5))
	if tex != null:
		var ic := TextureRect.new()
		ic.texture = tex
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(ic)
	else:
		var gl := UiKit.lab_raw(title.left(1).to_upper(), 17, UiTheme.muted())
		gl.add_theme_font_override("font", UiKit.bold_font())
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(gl)
	row.add_child(ph)
	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 0)
	row.add_child(mid)
	var t1 := UiKit.lab(title, 13, Color(0.1, 0.1, 0.15))
	t1.add_theme_font_override("font", UiKit.bold_font())
	t1.clip_text = true
	t1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(t1)
	var t2 := UiKit.lab(sub, 11, Color(0.4, 0.4, 0.45))
	t2.add_theme_color_override("font_color", UiTheme.muted())
	t2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(t2)
	return b


func _fill() -> void:
	for c in _grid.get_children():   # gỡ NGAY (không chỉ queue_free) để panel không phình khi đổi trang
		_grid.remove_child(c)
		c.queue_free()
	for k in _tab_btns:
		_tab_btns[k].button_pressed = (k == tab)
	if not catalogs.has(tab):
		_pager.set_total(0, PER_PAGE)
		_count.text = ""
		_grid.add_child(UiKit.lab("Đang tải danh sách...", 12, Color(0.4, 0.4, 0.45)))
		return
	var list: Array = []
	for e in catalogs[tab]:
		if query == "" or str(e[1]).to_lower().find(query) >= 0:
			list.append(e)
	_pager.set_total(list.size(), PER_PAGE)
	if list.is_empty():
		_count.text = ""
		_grid.add_child(UiKit.lab("Không có kết quả phù hợp." if query != "" else "Quái ở map này không rớt món nào thuộc tab này.", 12, Color(0.4, 0.4, 0.45)))
		return
	_count.text = "%d món" % list.size()
	var accent: Color = TAB_COLORS.get(tab, Color(0.6, 0.7, 0.9))
	for e in Pager.slice(list, _pager.page, PER_PAGE):
		var iid: int = e[0]
		var nm: String = e[1]
		var card := _card(nm, "#%d" % iid, accent, IconBtn.load_icon("item_%d" % iid), "%s\nBấm để chọn" % nm, iid == current_id)
		card.pressed.connect(func():
			picked.emit(iid)
			close())
		_grid.add_child(card)
