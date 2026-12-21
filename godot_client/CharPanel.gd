class_name CharPanel
extends HBoxContainer
## Panel Character kiểu mới: [Nhân vật: tên + hero + ô trang bị] [Túi đồ: tab loại, tìm kiếm, lưới 6x6, gold] [Chi tiết vật phẩm].
## TibiaUI tạo 1 CharPanel, nối signal và gọi set_equip / set_items / set_identity / set_soul_cap / set_money.
## Ảnh hero đứng: assets/icons/classes/<knight|paladin|druid|sorcerer>_class.png ; icon nghề: <nghề>_icon.png (xem UiAssets.class_tex).
## Icon item: assets/icons/items/item_<id>.png (chưa có thì hiện chữ tên).

signal unequip(slot: String)
signal use_item(iid: int)
signal throw_item(iid: int, n: int)   # nút Ném bỏ: quăng n cái xuống ô dưới chân (server `ground_throw`, đồ nằm trên đất ai cũng nhặt được)
signal throw_equip(slot: String, n: int)   # chuột phải ô trang bị -> Ném bỏ (server `ground_throw` from=equip)
signal closed
signal open_container(uid: int)    # mở container trong túi (server `cont_open`)
signal cont_put(uid: int, item: int, n: int)    # kéo đồ từ túi chính vào container (server `cont_put`)
signal cont_take(uid: int, item: int, n: int)   # kéo đồ từ container ra túi chính (`cont_take`)
signal cont_move(uid: int, to: int)             # chuyển container (to = 0: túi chính, khác: uid container đích)
signal throw_container(uid: int)   # ném cả container xuống đất (server `ground_throw` from=container)

const PER_PAGE := 36            # 6 cột x 6 hàng
const COLS := 6
const CELL := 50
const GRID_GAP := 7
const DETAIL_W := 330.0   # = bề rộng panel Nhân vật
## [id loại, chữ, icon vector dự phòng, tên file PNG trong assets/icons/buttons/]
const CATS := [["all", "Tất cả", "all", "icon_tat_ca"], ["equip", "Trang bị", "battle", "icon_trang_bi"],
	["food", "Thức ăn", "food", "icon_thuc_an"], ["valuables", "Quý giá", "gem", "icon_quy_gia"],
	["others", "Khác", "misc", "icon_khac"]]
## Nhãn các chỉ số vật phẩm (server gửi trong backpack[iid].stats = {"atk": 38, "def": 12, ...}); khóa lạ hiện nguyên tên.
const STAT_LABELS := {"atk": "Tấn công (ATK)", "def": "Phòng thủ (DEF)", "arm": "Giáp (ARM)", "bonus": "Bonus",
	"range": "Tầm đánh", "speed": "Tốc đánh", "weight": "Trọng lượng", "req_lv": "Cấp yêu cầu", "hands": "Cầm tay",
	"elem": "Nguyên tố", "dmg": "Sát thương", "vocs": "Nghề", "desc": "Mô tả", "hit": "Hit", "flee": "Flee"}
## Ô trang bị: [slot server, chú thích]
const LEFT_SLOTS := [["Neck", "Dây chuyền"], ["R-Hand", "Vũ khí"], ["L-Hand", "Khiên"], ["Ring", "Nhẫn"]]
const RIGHT_SLOTS := [["Head", "Mũ"], ["Armor", "Giáp"], ["Legs", "Quần"], ["Boots", "Giày"]]
const BOTTOM_SLOTS := [["Ammo", "Đạn"]]   # hàng cuối: Đạn | Cap | Soul

var equip_btns := {}            # slot -> Button
var items := {}                 # {iid: {n, cat}} server gửi
var cat := "all"
var query := ""
var sort_mode := 0              # 0 mặc định, 1 theo tên, 2 theo số lượng
var selected := 0
var insts: Array = []           # container trong túi chính: [{uid,id,name,volume?,used?}] (server backpack.inst)
var cont_stack: Array = []       # đường đi mở container lồng nhau: [gốc, con, cháu...]; đỉnh = cái đang hiện lưới
var cont_data := {}             # gói `container` mới nhất của container ở đỉnh
var cont_box: VBoxContainer     # khung lưới container trong cột chi tiết
var cont_grid: GridContainer
var d_row: Control
var d_card: Control
var sel_uid := 0                # container đang chọn (0 = không)
var page_pager: Pager
var grid: GridContainer
var cat_btns := {}
var search: LineEdit
var gold_lab: Label
var count_lab: Label
var sort_btn: Button
var name_lab: Label
var sub_lab: Label
var stage: HeroStage
var cap_tile: StatTile
var soul_tile: StatTile
var captions := {}   # iid -> chuỗi caption server gửi kèm gói npc_shop (dự phòng khi backpack chưa có stats)
var detail: PanelContainer
var d_name: Label
var d_icon: Control
var d_cat: Label
var d_info: Label
var d_stats: VBoxContainer   # bảng chỉ số: ATK / DEF / ARM / Bonus... (từ stats server gửi)
var d_use: Button
var d_throw: Button         # Ném bỏ vật phẩm đang chọn xuống đất
var d_qty: SpinBox          # số lượng ném (chỉ hiện khi vật phẩm xếp chồng > 1)
var _gold := 0
var _bank := 0
var _voc := ""
var _equip_counts := {}      # slot -> số lượng (R-Hand/Ammo xếp chồng)
var _equip_ids := {}         # slot -> iid đang mặc
var _slot_menu: PopupMenu
var _menu_slot := ""
var sel_slot := ""            # ô trang bị đang chọn (hiện chi tiết + nút Gỡ); "" = đang chọn đồ trong túi
var _equip_stats := {}       # str(iid) -> chỉ số đồ đang mặc (server gửi trong gói equip)
var _qty_item := 0           # vật phẩm đã đặt số lượng mặc định (= toàn bộ) cho ô d_qty


func build() -> void:
	visible = false
	add_theme_constant_override("separation", 8)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	_build_character()
	_build_bag()
	_build_detail()
	_slot_menu = PopupMenu.new()
	_slot_menu.add_item("Ném bỏ", 0)
	_slot_menu.id_pressed.connect(func(_id: int):
		if _menu_slot != "" and int(_equip_ids.get(_menu_slot, 0)) > 0:
			throw_equip.emit(_menu_slot, maxi(1, int(_equip_counts.get(_menu_slot, 1)))))
	add_child(_slot_menu)
	set_items({})


# ------------------------------------------------------------------ cột 1: nhân vật

func _build_character() -> void:
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(330, 0)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var h := UiKit.title("Nhân vật", 17)
	v.add_child(h)
	UiKit.head_sep(h)
	# 2 tab: Trang bị (đang dùng) / Thời trang (chưa có)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	var t1 := _tab("Trang bị", true)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(t1)
	var t2 := _tab("Thời trang", false)
	t2.disabled = true
	t2.tooltip_text = "Chưa có"
	t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(t2)
	# thẻ bên trong
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_box())
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 0)
	card.add_child(cv)
	# dòng riêng trên cùng: tên + Lv · nghề
	name_lab = UiKit.lab("—", 17, Color(0.1, 0.1, 0.15))
	name_lab.add_theme_font_override("font", UiKit.bold_font())
	name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lab.clip_text = true
	cv.add_child(name_lab)
	sub_lab = UiKit.lab("", 12, Color(0.45, 0.45, 0.5))
	sub_lab.add_theme_color_override("font_color", UiTheme.muted())
	sub_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(sub_lab)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 2)
	cv.add_child(mid)
	mid.add_child(_slot_col(LEFT_SLOTS))
	stage = HeroStage.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(120, 200)
	mid.add_child(stage)
	mid.add_child(_slot_col(RIGHT_SLOTS))
	# hàng cuối: Đạn - Cap - Soul (icon + số như ô Túi đồ)
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 20)
	cv.add_child(bot)
	for s2 in BOTTOM_SLOTS:
		bot.add_child(_slot_cell(s2[0], s2[1]))
	cap_tile = StatTile.new()
	cap_tile.setup("cap_icon", "misc", "Cap")
	bot.add_child(_tile_cell(cap_tile, "Cap"))
	soul_tile = StatTile.new()
	soul_tile.setup("soul_icon", "gem", "Soul")
	bot.add_child(_tile_cell(soul_tile, "Soul"))


func _tile_cell(t: Control, caption: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(t)
	var gap := Control.new()
	gap.custom_minimum_size.y = 3
	v.add_child(gap)
	var l := UiKit.lab(caption, 10, Color(0.3, 0.3, 0.35))
	l.custom_minimum_size.y = 16
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.add_theme_color_override("font_color", UiTheme.muted())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


func _slot_col(defs: Array) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	for s in defs:
		c.add_child(_slot_cell(s[0], s[1]))
	return c


func _slot_cell(slot: String, caption: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var b := Button.new()
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.expand_icon = true
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(func(): _select_slot(slot))   # click trái: xem chi tiết (nút Gỡ nằm ở panel chi tiết)
	b.gui_input.connect(func(ev: InputEvent):   # chuột phải ô đang có đồ: menu Ném bỏ (ném cả stack)
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and int(_equip_ids.get(slot, 0)) > 0:
			_menu_slot = slot
			_slot_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO)))
	_style_slot(b, false)
	b.tooltip_text = "%s (trống)" % caption
	v.add_child(b)
	equip_btns[slot] = b
	var cl := UiKit.lab_raw("", 11, Color.WHITE)
	cl.add_theme_font_override("font", UiKit.bold_font())
	cl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cl.add_theme_constant_override("outline_size", 4)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	b.add_child(cl)
	cl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.offset_right = -5
	cl.offset_bottom = -2
	b.set_meta("count_lab", cl)
	var gap := Control.new()   # đệm để chữ chú thích không đè viền ô
	gap.custom_minimum_size.y = 3
	v.add_child(gap)
	var l := UiKit.lab(caption, 10, Color(0.3, 0.3, 0.35))
	l.custom_minimum_size.y = 16
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.add_theme_color_override("font_color", UiTheme.muted())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


func _style_slot(b: Button, filled: bool, sel := false) -> void:
	var bg := UiTheme.s(Color("#f7d77c")) if filled else UiTheme.s(Color("#ece0c0"))
	var bd := Color("#b98a2a") if filled else Color("#c9b98f")
	if sel:
		bd = UiTheme.accent()
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, _box(bg, bd, 3 if sel else 2, 10))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.15), UiTheme.accent(), 2, 10))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.08), UiTheme.accent_dark(), 2, 10))
	b.add_theme_stylebox_override("hover_pressed", _box(bg.darkened(0.08), UiTheme.accent_dark(), 2, 10))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(cn, UiTheme.ink_color())


# ------------------------------------------------------------------ cột 2: túi đồ

func _build_bag() -> void:
	var p := UiKit.panel()
	# không đặt bề rộng tối thiểu: panel co theo lưới 6 cột (CELL/GRID_GAP) nên vừa khít, không thừa hai bên
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	var t := UiKit.title("Túi đồ", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.text = "X"
	x.pressed.connect(func(): closed.emit())
	head.add_child(x)
	# tab loại (icon + chữ)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	for c in CATS:
		var b := CatTab.new()
		b.setup(str(c[0]), str(c[1]), str(c[2]), str(c[3]))
		b.pressed.connect(_set_cat.bind(str(c[0])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		cat_btns[str(c[0])] = b
	cat_btns["all"].button_pressed = true
	# ô tìm kiếm
	search = LineEdit.new()
	search.placeholder_text = "Tìm theo tên..."
	search.clear_button_enabled = true
	var sb := _box(UiTheme.field_bg(), UiTheme.accent_dark(), 2, 16)
	sb.content_margin_left = 12
	search.add_theme_stylebox_override("normal", sb)
	search.add_theme_stylebox_override("focus", _box(UiTheme.field_bg(), UiTheme.accent(), 2, 16))
	search.text_changed.connect(func(tx: String):
		query = tx.strip_edges().to_lower()
		page_pager.page = 0
		_rebuild())
	v.add_child(search)
	# lưới 6x6 (chia trang, cuộn chuột = đổi trang)
	var gcard := PanelContainer.new()
	gcard.add_theme_stylebox_override("panel", _card_box())
	gcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gcard)
	var gv := VBoxContainer.new()
	gcard.add_child(gv)
	var area := VBoxContainer.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gv.add_child(area)
	grid = GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", GRID_GAP)
	grid.add_theme_constant_override("v_separation", GRID_GAP)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	area.add_child(grid)
	area.set_drag_forwarding(Callable(), _can_drop_main, _drop_main)   # thả đồ từ container ra đây = lấy ra túi chính
	page_pager = Pager.new()
	page_pager.page_changed.connect(func(_p): _rebuild())
	gv.add_child(page_pager)
	page_pager.attach_wheel(area)
	# chân: gold | đếm | sắp xếp
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	var gp := PanelContainer.new()
	gp.add_theme_stylebox_override("panel", _box(UiTheme.field_bg(), UiTheme.accent_dark(), 2, 14))
	gp.custom_minimum_size = Vector2(96, 28)
	foot.add_child(gp)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 4)
	gp.add_child(gh)
	var coin := ActionDock.DockGlyph.new()
	coin.glyph = "coin"
	coin.custom_minimum_size = Vector2(20, 20)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(coin)
	gold_lab = UiKit.lab("0", 14, (Color(0.98, 0.8, 0.3) if UiTheme.DARK_GLASS else Color(0.72, 0.45, 0.05)))
	gold_lab.add_theme_color_override("font_color", (Color(0.98, 0.8, 0.3) if UiTheme.DARK_GLASS else Color(0.72, 0.45, 0.05)))
	gold_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gh.add_child(gold_lab)
	count_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	count_lab.add_theme_color_override("font_color", UiTheme.muted())
	count_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(count_lab)
	sort_btn = _blue_btn("Sắp xếp: mặc định")
	sort_btn.pressed.connect(func():
		sort_mode = (sort_mode + 1) % 3
		_rebuild())
	foot.add_child(sort_btn)


# ------------------------------------------------------------------ cột 3: chi tiết vật phẩm

func _build_detail() -> void:
	detail = UiKit.panel()
	detail.custom_minimum_size = Vector2(DETAIL_W, 0)
	detail.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detail.clip_contents = true
	add_child(detail)   # luôn chiếm chỗ khi mở panel -> các panel không bị đẩy khi chọn/bỏ chọn vật phẩm
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	detail.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	d_name = UiKit.title("Vật phẩm", 16)
	d_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_name.clip_text = true
	head.add_child(d_name)
	var row := HBoxContainer.new()
	d_row = row
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(UiTheme.s(Color("#e8dcc0")), Color("#9c8a5e"), 3, 12))
	frame.custom_minimum_size = Vector2(96, 96)
	row.add_child(frame)
	d_icon = ItemIcon.new()
	d_icon.custom_minimum_size = Vector2(88, 88)
	frame.add_child(d_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	d_cat = UiKit.lab_raw("", 12, Color.WHITE)
	d_cat.add_theme_font_override("font", UiKit.bold_font())
	d_cat.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(d_cat)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_box())
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_card = card
	v.add_child(card)
	cont_box = VBoxContainer.new()   # lưới container (hiện thay card khi chọn container)
	cont_box.visible = false
	cont_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cont_box.set_drag_forwarding(Callable(), _can_drop_cont, _drop_cont)
	v.add_child(cont_box)
	cont_grid = GridContainer.new()
	cont_grid.columns = 5
	cont_grid.add_theme_constant_override("h_separation", 5)
	cont_grid.add_theme_constant_override("v_separation", 5)
	cont_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont_box.add_child(cont_grid)
	var take_all := _blue_btn("Lấy hết ra")
	take_all.custom_minimum_size = Vector2(0, 32)
	take_all.tooltip_text = "Chuyển toàn bộ đồ và túi con trong container này ra túi chính (món nào quá nặng sẽ ở lại)"
	take_all.pressed.connect(_take_all_out)
	cont_box.add_child(take_all)
	var cvv := VBoxContainer.new()
	cvv.add_theme_constant_override("separation", 4)
	card.add_child(cvv)
	d_info = UiKit.lab("", 13, Color(0.1, 0.1, 0.15))
	d_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cvv.add_child(d_info)
	var sc := ScrollContainer.new()   # chiều cao cố định, bảng chỉ số dài thì cuộn; không cuộn ngang
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 60)
	cvv.add_child(sc)
	d_stats = VBoxContainer.new()
	d_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_stats.add_theme_constant_override("separation", 0)
	sc.add_child(d_stats)
	d_use = _blue_btn("Dùng")
	d_use.custom_minimum_size = Vector2(0, 34)
	d_use.pressed.connect(func():
		if sel_slot != "":
			unequip.emit(sel_slot)               # đồ đang mặc: nút "Gỡ"
			sel_slot = ""
			_restyle_slots()
			_refresh_detail()
		elif sel_uid > 0:
			go_back()
		elif selected > 0:
			use_item.emit(selected))
	v.add_child(d_use)
	var foot2 := HBoxContainer.new()   # hàng Ném bỏ: [số lượng (chỉ khi xếp chồng)] [Ném bỏ]
	foot2.add_theme_constant_override("separation", 6)
	v.add_child(foot2)
	d_qty = SpinBox.new()
	d_qty.min_value = 1
	d_qty.max_value = 1
	d_qty.step = 1
	d_qty.value = 1
	d_qty.custom_minimum_size = Vector2(100, 34)
	d_qty.update_on_text_changed = true         # gõ số là có giá trị ngay (nút Ném bỏ không nhận focus nên Enter/focus-out không tới)
	d_qty.select_all_on_focus = true            # bấm vào ô là chọn hết số cũ, gõ đè luôn
	d_qty.tooltip_text = "Số lượng muốn ném"
	foot2.add_child(d_qty)
	d_throw = _blue_btn("Ném bỏ")
	d_throw.custom_minimum_size = Vector2(0, 34)
	d_throw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_throw.tooltip_text = "Ném vật phẩm xuống ô dưới chân (ai cũng nhặt được)"
	d_throw.pressed.connect(func():
		if sel_slot != "" and int(_equip_ids.get(sel_slot, 0)) > 0:
			throw_equip.emit(sel_slot, maxi(1, int(_equip_counts.get(sel_slot, 1))))   # đồ đang mặc: ném cả stack
		elif sel_uid > 0:
			throw_container.emit(_cont_top())
		elif selected > 0 and items.has(selected):
			d_qty.apply()                           # chốt số đang gõ dở (phòng khi update_on_text_changed chưa kịp)
			throw_item.emit(selected, int(d_qty.value)))
	foot2.add_child(d_throw)


# ------------------------------------------------------------------ API

func set_identity(nm: String, level: int, voc_name: String) -> void:
	name_lab.text = nm
	sub_lab.text = "Lv %d%s" % [level, " · " + voc_name if voc_name != "" else ""]
	if voc_name != _voc:
		_voc = voc_name
		stage.set_voc(voc_name)


func set_money(gold: int, bank: int) -> void:
	_gold = gold
	_bank = bank
	gold_lab.text = UiKit.fmt_int(gold)
	gold_lab.get_parent().get_parent().tooltip_text = "Gold trong túi: %s\nBank: %s" % [UiKit.fmt_int(gold), UiKit.fmt_int(bank)]


func set_soul_cap(soul: int, max_soul: int, free_cap: float, max_cap: float) -> void:
	soul_tile.set_value(str(soul), "Soul: %d/%d" % [soul, max_soul])
	cap_tile.set_value(_oz(free_cap), "Capacity còn trống: %s / %s oz" % [_oz(free_cap), _oz(max_cap)])


## Lưu caption (chỉ số dạng chữ) từ các dòng Mua/Bán của shop NPC để hiện ở panel chi tiết.
func add_captions(rows: Array) -> void:
	for r in rows:
		if r is Dictionary and r.has("id") and str(r.get("caption", "")) != "":
			captions[int(r["id"])] = str(r["caption"])
	if detail != null and selected > 0:
		_refresh_detail()


## Chỉ số đồ đang mặc (gói equip.stats): gọi TRƯỚC set_equip để panel chi tiết có số liệu ngay.
func set_equip_stats(stats: Dictionary) -> void:
	for k in stats:
		_equip_stats[str(k)] = stats[k]


func set_equip(equip: Dictionary, counts := {}) -> void:
	for slot in equip_btns:
		var b: Button = equip_btns[slot]
		var iid := int(equip.get(slot, 0))
		_equip_ids[slot] = iid
		_equip_counts[slot] = int(counts.get(slot, 0))
		var cap := _caption(slot)
		var cl: Label = b.get_meta("count_lab")
		var ghost: Texture2D = UiAssets.icon("dan_icon") if slot == "Ammo" else null   # ô đạn trống: icon mờ
		if iid > 0:
			var nm := TibiaUI.name_of(iid)
			var n := int(counts.get(slot, 0))
			var tex := UiAssets.icon("item_%d" % iid)
			b.icon = tex
			b.text = "" if tex != null else nm.left(7)
			cl.text = str(n) if n > 1 else ""
			b.tooltip_text = "%s: %s%s (click: xem · chuột phải: ném bỏ)" % [cap, nm, " x%d" % n if n > 1 else ""]
			b.add_theme_color_override("icon_normal_color", Color.WHITE)
			_style_slot(b, true, slot == sel_slot)
		else:
			b.icon = ghost
			b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.5))
			b.text = ""
			cl.text = ""
			b.tooltip_text = "%s (trống)" % cap
			_style_slot(b, false)
	if sel_slot != "" and int(_equip_ids.get(sel_slot, 0)) <= 0:
		sel_slot = ""
	if detail != null:
		_refresh_detail()


func _select_slot(slot: String) -> void:
	if int(_equip_ids.get(slot, 0)) <= 0:
		return
	sel_slot = slot
	selected = 0
	_restyle_slots()
	_rebuild()


func _restyle_slots() -> void:
	for sl in equip_btns:
		_style_slot(equip_btns[sl], int(_equip_ids.get(sl, 0)) > 0, sl == sel_slot)


func set_inst(list: Array) -> void:
	insts = list
	if sel_uid > 0 and _inst_of(sel_uid).is_empty():
		sel_uid = 0


func _inst_of(u: int) -> Dictionary:
	for k in insts:
		if int(str(k.get("uid", "0"))) == u:
			return k
	return {}


func set_items(p_items: Dictionary) -> void:
	items = p_items
	if selected > 0 and not items.has(selected):
		selected = 0
	if not is_visible_in_tree():
		_items_dirty = true   # đang ẩn: khỏi dựng lưới túi đồ mỗi lần nhặt loot, đợi lúc mở panel mới dựng
		if not visibility_changed.is_connected(_flush_items):
			visibility_changed.connect(_flush_items)
		return
	_rebuild()


var _items_dirty := false

func _flush_items() -> void:
	if _items_dirty and is_visible_in_tree():
		_items_dirty = false
		_rebuild()


# ------------------------------------------------------------------ nội bộ

func _caption(slot: String) -> String:
	for d in LEFT_SLOTS + RIGHT_SLOTS + BOTTOM_SLOTS:
		if d[0] == slot:
			return d[1]
	return slot


func _set_cat(c: String) -> void:
	cat = c
	page_pager.page = 0
	for k in cat_btns:
		cat_btns[k].button_pressed = (k == c)
	_rebuild()


func _entries() -> Array:
	var out: Array = []
	if cat == "all" or cat == "others":
		for k in insts:   # container (backpack...) mỗi cái 1 ô, hiện trước đồ thường
			var knm := str(k.get("name", TibiaUI.name_of(int(k.get("id", 0)))))
			if query != "" and not knm.to_lower().contains(query):
				continue
			out.append([int(k.get("id", 0)), 1, "container", knm, int(str(k.get("uid", "0")))])
	for iid in items:
		var e = items[iid]
		var n := int(e["n"]) if e is Dictionary else int(e)
		var ct := str(e["cat"]) if e is Dictionary else "others"
		if cat != "all" and ct != cat:
			continue
		var nm := TibiaUI.name_of(int(iid))
		if query != "" and not nm.to_lower().contains(query):
			continue
		# mỗi slot server gửi = 1 ô: trang bị (không stackable) mỗi cái 1 ô, đồ stackable <= 100/ô (gold 250 -> 100+100+50)
		var slots: Array = e["slots"] if e is Dictionary and e.get("slots") is Array and not (e["slots"] as Array).is_empty() else [n]
		for sn in slots:
			out.append([int(iid), int(sn), ct, nm])
	if sort_mode == 1:
		out.sort_custom(func(a, b): return str(a[3]).naturalnocasecmp_to(str(b[3])) < 0)
	elif sort_mode == 2:
		out.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	return out


func _rebuild() -> void:
	if grid == null:
		return
	for c in grid.get_children():
		grid.remove_child(c)   # gỡ ngay để min-size không cộng dồn thẻ cũ
		c.queue_free()
	var entries := _entries()
	page_pager.set_total(entries.size(), PER_PAGE)
	var slice := Pager.slice(entries, page_pager.page, PER_PAGE)
	for en in slice:
		grid.add_child(_item_cell(en))
	for i in range(PER_PAGE - slice.size()):   # ô trống để lưới luôn đủ 6x6
		grid.add_child(_empty_cell())
	count_lab.text = "%d loại" % (items.size() + insts.size())
	sort_btn.text = "Sắp xếp: " + ["mặc định", "tên", "số lượng"][sort_mode]
	_refresh_detail()


func _empty_cell() -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(CELL, CELL)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _box(UiTheme.s(Color("#e6d9b8")), UiTheme.s(Color("#d4c59c")), 2, 10))
	return p


func _item_cell(en: Array) -> Control:
	var iid: int = en[0]
	var n: int = en[1]
	var nm: String = en[3]
	var b := Button.new()
	b.custom_minimum_size = Vector2(CELL, CELL)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.expand_icon = true
	b.add_theme_font_size_override("font_size", 11)
	var uid := int(en[4]) if en.size() > 4 else 0
	var sel := (uid == sel_uid) if uid > 0 else (iid == selected and sel_uid == 0)
	var bg := UiTheme.accent_light() if sel else UiTheme.s(Color("#fbf3dc"))
	var bd := UiTheme.accent() if sel else Color("#bfae82")
	b.add_theme_stylebox_override("normal", _box(bg, bd, 3 if sel else 2, 10))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.2), UiTheme.accent(), 2, 10))
	b.add_theme_stylebox_override("pressed", _box(bg, UiTheme.accent_dark(), 3, 10))
	b.add_theme_stylebox_override("hover_pressed", _box(bg, UiTheme.accent_dark(), 3, 10))
	var tex := UiAssets.icon("item_%d" % iid)
	if tex != null:
		b.icon = tex
	else:
		b.text = nm.left(9)
	if uid > 0:
		b.tooltip_text = "%s (click: xem · nhấp đúp: mở)" % nm
		b.pressed.connect(func():
			selected = 0
			sel_slot = ""
			sel_uid = uid
			open_root(uid)
			_restyle_slots()
			_rebuild())
		b.set_drag_forwarding(func(_pos): return _drag_of(b, {"t": "main_cont", "uid": uid}, iid, 1),
			func(_pos, d): return _can_drop_into(uid, d), func(_pos, d): _drop_into(uid, d))
		var ik := _inst_of(uid)
		if ik.has("volume"):
			var cl2 := UiKit.lab_raw("%d/%d" % [int(ik.get("used", 0)), int(ik["volume"])], 10, Color.WHITE)
			cl2.add_theme_font_override("font", UiKit.bold_font())
			cl2.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
			cl2.add_theme_constant_override("outline_size", 4)
			cl2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cl2.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			b.add_child(cl2)
			cl2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cl2.offset_right = -5
			cl2.offset_bottom = -2
		return b
	b.tooltip_text = "%s x%s (click: xem · nhấp đúp: dùng)" % [nm, n]
	b.pressed.connect(func():
		selected = iid
		sel_uid = 0
		sel_slot = ""
		_restyle_slots()
		_rebuild())
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
			use_item.emit(iid))
	b.set_drag_forwarding(func(_pos): return _drag_of(b, {"t": "main_item", "id": iid, "n": n}, iid, n), Callable(), Callable())   # kéo sang lưới container để cất
	if n > 1:
		var cl := UiKit.lab_raw(str(n), 11, Color.WHITE)
		cl.add_theme_font_override("font", UiKit.bold_font())
		cl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		cl.add_theme_constant_override("outline_size", 4)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		b.add_child(cl)
		cl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cl.offset_right = -5
		cl.offset_bottom = -2
	return b


func _refresh_equip_detail() -> void:
	var iid := int(_equip_ids.get(sel_slot, 0))
	var n := int(_equip_counts.get(sel_slot, 0))
	for w in [d_icon, d_cat, d_info, d_use, d_throw]:
		(w as CanvasItem).modulate.a = 1.0
	d_use.disabled = false
	d_throw.disabled = false
	d_qty.visible = false
	d_qty.modulate.a = 0.0
	d_name.text = TibiaUI.name_of(iid)
	(d_icon as ItemIcon).set_item(iid, d_name.text)
	d_cat.text = " Đang mặc "
	var chip := _box(UiTheme.accent(), UiTheme.accent_dark(), 2, 8)
	chip.content_margin_top = 0
	chip.content_margin_bottom = 0
	d_cat.add_theme_stylebox_override("normal", chip)
	var st = _equip_stats.get(str(iid), {})
	var hands := int(st.get("hands", 0)) if st is Dictionary else 0
	var loai := "Trang bị" + (" (%d tay)" % hands if hands > 0 else "")
	d_info.text = "Ô: %s\nLoại: %s%s" % [_caption(sel_slot), loai, "\nSố lượng: %d" % n if n > 1 else ""]
	d_use.text = "Gỡ"
	_fill_stats(st if st is Dictionary else {})


func _refresh_detail() -> void:
	detail.visible = visible
	d_row.visible = true
	d_card.visible = true
	cont_box.visible = false
	d_use.visible = true
	if sel_slot != "" and int(_equip_ids.get(sel_slot, 0)) > 0:
		_refresh_equip_detail()
		return
	if sel_uid > 0 and not _inst_of(sel_uid).is_empty():
		_refresh_inst_detail()
		return
	var has_sel := selected > 0 and items.has(selected)
	for w in [d_icon, d_cat, d_info, d_use, d_throw, d_qty]:
		(w as CanvasItem).modulate.a = 1.0 if has_sel else 0.0
	d_use.disabled = not has_sel
	d_throw.disabled = not has_sel
	d_qty.editable = has_sel
	if not has_sel:
		d_name.text = "Chi tiết"
		_fill_stats({})
		if d_stats.get_child_count() > 0:
			d_stats.get_child(0).queue_free()   # bỏ dòng "(Server chưa gửi...)" khi chưa chọn gì
		return
	var e = items[selected]
	var n := int(e["n"]) if e is Dictionary else int(e)
	var ct := str(e["cat"]) if e is Dictionary else "others"
	d_name.text = TibiaUI.name_of(selected)
	(d_icon as ItemIcon).set_item(selected, d_name.text)
	var cname := "Khác"
	for c in CATS:
		if c[0] == ct:
			cname = str(c[1])
	d_cat.text = " %s " % cname
	var chip := _box(UiTheme.accent(), UiTheme.accent_dark(), 2, 8)
	chip.content_margin_top = 0
	chip.content_margin_bottom = 0
	d_cat.add_theme_stylebox_override("normal", chip)
	var hands := 0
	if e is Dictionary and e.get("stats") is Dictionary:
		hands = int(e["stats"].get("hands", 0))
	if hands > 0:
		cname += " (%d tay)" % hands
	d_info.text = "Số lượng: %d\nLoại: %s" % [n, cname]
	var stackable: bool = bool(e["stackable"]) if e is Dictionary and e.has("stackable") else true
	d_qty.visible = n > 1 and stackable         # chỉ đồ xếp chồng mới cần chọn số lượng ném (trang bị: ném từng cái)
	d_qty.max_value = maxi(n, 1) if stackable else 1
	if not stackable:
		d_qty.value = 1
	elif _qty_item != selected:                   # chọn món mới: mặc định ném TOÀN BỘ (chốt với server); sau đó giữ số người chơi gõ
		_qty_item = selected
		d_qty.value = float(maxi(n, 1))
	else:
		d_qty.value = clampf(d_qty.value, 1.0, float(maxi(n, 1)))
	d_use.text = "Trang bị" if ct == "equip" else "Dùng"
	var st: Dictionary = e["stats"] if e is Dictionary and e.get("stats") is Dictionary else {}
	if st.is_empty() and captions.has(selected):   # dự phòng: tách caption server "Atk 38 Def 12 · Level 8 · Knight · 40.00 oz"
		st = _parse_caption(str(captions[selected]))
	_fill_stats(st)


func _refresh_inst_detail() -> void:
	var k := _inst_of(sel_uid)
	if cont_stack.is_empty() or int(cont_stack[0]) != sel_uid:
		cont_stack = [sel_uid]
	d_row.visible = true      # giữ icon container + nhãn ở đầu cột chi tiết
	d_card.visible = false
	cont_box.visible = true
	for w in [d_icon, d_cat]:
		(w as CanvasItem).modulate.a = 1.0
	(d_icon as ItemIcon).set_item(int(k.get("id", 0)), str(k.get("name", "")))
	d_cat.text = " Container "
	var chip := _box(UiTheme.accent(), UiTheme.accent_dark(), 2, 8)
	chip.content_margin_top = 0
	chip.content_margin_bottom = 0
	d_cat.add_theme_stylebox_override("normal", chip)
	d_qty.visible = false
	d_qty.modulate.a = 0.0
	d_throw.modulate.a = 1.0
	d_throw.disabled = false
	d_use.modulate.a = 1.0
	d_use.disabled = false
	d_use.text = "◀ Quay lại"
	d_use.visible = cont_stack.size() > 1   # chỉ hiện khi đang ở container lồng bên trong
	var top := _cont_top()
	var nm := str(cont_data.get("name", k.get("name", ""))) if int(str(cont_data.get("uid", "0"))) == top else str(k.get("name", ""))
	d_name.text = nm.capitalize()
	_rebuild_cont_grid()


# ------------------------------------------------------------------ container: lưới trong cột chi tiết + kéo thả

func _cont_top() -> int:
	return int(cont_stack.back()) if not cont_stack.is_empty() else 0


func open_root(uid: int) -> void:
	cont_stack = [uid]
	cont_data = {}
	open_container.emit(uid)


func open_child(uid: int) -> void:
	cont_stack.append(uid)
	cont_data = {}
	open_container.emit(uid)
	_refresh_detail()


func go_back() -> void:
	if cont_stack.size() > 1:
		cont_stack.pop_back()
		cont_data = {}
		open_container.emit(_cont_top())
		_refresh_detail()


## Server gửi gói `container` (sau cont_open / mỗi thao tác). Chỉ nhận gói của container đang hiện (đỉnh).
func set_container(msg: Dictionary) -> void:
	if int(str(msg.get("uid", "0"))) != _cont_top():
		return
	cont_data = msg
	if sel_uid > 0 and visible:
		_refresh_detail()


func _rebuild_cont_grid() -> void:
	for c in cont_grid.get_children():
		cont_grid.remove_child(c)
		c.queue_free()
	var top := _cont_top()
	var ready := int(str(cont_data.get("uid", "0"))) == top
	var vol := int(cont_data.get("volume", 0)) if ready else int(_inst_of(top).get("volume", 20))
	var cells: Array = []
	if ready:
		for kd in cont_data.get("kids", []):
			cells.append({"k": "c", "uid": int(str(kd.get("uid", "0"))), "id": int(kd.get("id", 0)), "name": str(kd.get("name", "")),
				"used": int(kd.get("used", 0)), "vol": int(kd.get("volume", 0))})
		for it in cont_data.get("items", []):
			var sl = it.get("slots", [])
			if not (sl is Array) or (sl as Array).is_empty():
				sl = [int(it.get("n", 1))]
			for sn in sl:
				cells.append({"k": "i", "id": int(it.get("id", 0)), "n": int(sn), "name": str(it.get("name", ""))})
	for i in range(maxi(vol, cells.size())):
		cont_grid.add_child(_cont_cell(cells[i]) if i < cells.size() else _slot_empty())


func _slot_empty() -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(52, 52)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _box(UiTheme.s(Color("#e6d9b8")), UiTheme.s(Color("#d4c59c")), 2, 10))
	return p


func _corner(b: Control, t: String) -> void:
	var cl := UiKit.lab_raw(t, 11, Color.WHITE)
	cl.add_theme_font_override("font", UiKit.bold_font())
	cl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cl.add_theme_constant_override("outline_size", 4)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	b.add_child(cl)
	cl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.offset_right = -5
	cl.offset_bottom = -2


func _cont_cell(c: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(52, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.expand_icon = true
	b.add_theme_font_size_override("font_size", 11)
	var bg := UiTheme.s(Color("#fbf3dc"))
	b.add_theme_stylebox_override("normal", _box(bg, Color("#bfae82"), 2, 10))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.2), UiTheme.accent(), 2, 10))
	b.add_theme_stylebox_override("pressed", _box(bg, UiTheme.accent_dark(), 3, 10))
	var iid := int(c["id"])
	var nm := str(c.get("name", ""))
	var tex := UiAssets.icon("item_%d" % iid)
	if tex != null:
		b.icon = tex
	else:
		b.text = nm.left(7)
	var top := _cont_top()
	if str(c["k"]) == "c":
		var ku := int(c["uid"])
		b.tooltip_text = "%s (click: mở · kéo: chuyển)" % nm
		_corner(b, "%d/%d" % [int(c["used"]), int(c["vol"])])
		b.pressed.connect(func(): open_child(ku))
		b.set_drag_forwarding(func(_pos): return _drag_of(b, {"t": "c_cont", "uid": ku, "cuid": top}, iid, 1),
			func(_pos, d): return _can_drop_into(ku, d), func(_pos, d): _drop_into(ku, d))
	else:
		var n := int(c["n"])
		b.tooltip_text = "%s x%d (kéo ra túi · nhấp đúp: lấy ra)" % [nm, n]
		if n > 1:
			_corner(b, str(n))
		b.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
				cont_take.emit(top, iid, n))
		b.set_drag_forwarding(func(_pos): return _drag_of(b, {"t": "c_item", "id": iid, "n": n, "cuid": top}, iid, n), Callable(), Callable())
	return b


## Dữ liệu kéo + hình xem trước (icon nhỏ đi theo chuột).
func _drag_of(src: Control, data: Dictionary, iid: int, n: int) -> Dictionary:
	var pv := TextureRect.new()
	var tex := UiAssets.icon("item_%d" % iid)
	pv.texture = tex
	pv.custom_minimum_size = Vector2(44, 44)
	pv.size = Vector2(44, 44)
	pv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pv.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pv.modulate.a = 0.85
	pv.position = Vector2(-22, -22)
	var holder := Control.new()
	holder.add_child(pv)
	src.set_drag_preview(holder)
	return data


## Có thể thả `d` vào container `target` không (kéo vào chính nó / đồ vốn đã ở trong nó thì không).
func _can_drop_into(target: int, d) -> bool:
	if not (d is Dictionary):
		return false
	match str(d.get("t", "")):
		"main_item":
			return true
		"main_cont", "c_cont":
			return int(d.get("uid", 0)) != target
		"c_item":
			return int(d.get("cuid", 0)) != target
	return false


## Thực hiện thả `d` vào container `target`; sau đó nạp lại container đang mở (server chỉ gửi lại container đích).
func _drop_into(target: int, d: Dictionary) -> void:
	match str(d.get("t", "")):
		"main_item":
			cont_put.emit(target, int(d["id"]), int(d["n"]))
		"main_cont":
			cont_move.emit(int(d["uid"]), target)
		"c_item":                                   # container này -> container kia: qua túi chính rồi bỏ vào
			cont_take.emit(int(d["cuid"]), int(d["id"]), int(d["n"]))
			cont_put.emit(target, int(d["id"]), int(d["n"]))
		"c_cont":
			cont_move.emit(int(d["uid"]), 0)
			cont_move.emit(int(d["uid"]), target)
	_reopen_top()


## Nút "Lấy hết ra": mỗi chồng đồ (cont_take) và mỗi túi con (cont_move -> 0) là một lệnh; món nào server từ chối (quá cân...) ở lại.
func _take_all_out() -> void:
	var top := _cont_top()
	if top <= 0 or int(str(cont_data.get("uid", "0"))) != top:
		return
	for kd in cont_data.get("kids", []):
		cont_move.emit(int(str(kd.get("uid", "0"))), 0)
	for it in cont_data.get("items", []):
		cont_take.emit(top, int(it.get("id", 0)), int(it.get("n", 0)))
	_reopen_top()


func _reopen_top() -> void:
	if _cont_top() > 0:
		open_container.emit(_cont_top())


func _can_drop_cont(_pos: Vector2, d) -> bool:   # thả lên nền lưới: chỉ nhận đồ/túi từ túi chính
	return d is Dictionary and (str(d.get("t", "")) == "main_item" or (str(d.get("t", "")) == "main_cont" and int(d.get("uid", 0)) != _cont_top()))


func _drop_cont(_pos: Vector2, d) -> void:
	_drop_into(_cont_top(), d)


func _can_drop_main(_pos: Vector2, d) -> bool:   # thả lên lưới túi chính: nhận đồ/túi từ container đang mở
	return d is Dictionary and (str(d.get("t", "")) == "c_item" or str(d.get("t", "")) == "c_cont")


func _drop_main(_pos: Vector2, d) -> void:
	if str(d.get("t", "")) == "c_item":
		cont_take.emit(int(d["cuid"]), int(d["id"]), int(d["n"]))
	else:
		cont_move.emit(int(d["uid"]), 0)
	_reopen_top()


func _parse_caption(cap: String) -> Dictionary:
	var out := {}
	var rx := RegEx.new()
	rx.compile("(Atk|Def|Arm|Range|Level)\\s+([^\\s]+)")
	for part in cap.split(" · "):
		var ms := rx.search_all(part)
		if not ms.is_empty():
			for m in ms:
				var key: String = {"Atk": "atk", "Def": "def", "Arm": "arm", "Range": "range", "Level": "req_lv"}[m.get_string(1)]
				out[key] = m.get_string(2)
		elif part.ends_with(" oz"):
			out["weight"] = part
		elif part in ["Knight", "Paladin", "Druid", "Sorcerer", "Monk"] or part.contains("/"):
			out["vocs"] = part
		else:
			out["desc"] = part
	return out


## Bảng "Chỉ số | Giá trị" (sọc xen kẽ như ảnh mẫu). Giá trị mảng [a, b] hiện "a–b".
func _fill_stats(st: Dictionary) -> void:
	for c in d_stats.get_children():
		d_stats.remove_child(c)   # gỡ ngay để min-size không cộng dồn thẻ cũ
		c.queue_free()
	if st.is_empty():
		var l := UiKit.lab("(Server chưa gửi chỉ số vật phẩm này)", 12, Color(0.4, 0.4, 0.45))
		l.add_theme_color_override("font_color", UiTheme.muted())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_stats.add_child(l)
		return
	var head := _stat_row("Chỉ số", "Giá trị", true, false)
	d_stats.add_child(head)
	var i := 0
	var desc := ""
	for k in st:
		var v = st[k]
		if str(k) == "hands":
			continue   # đã hiện ở dòng "Loại: Trang bị (n tay)"
		if str(k) == "desc":
			desc = str(v)   # mô tả: 1 dòng riêng đặt cuối bảng, không chia 2 cột
			continue
		var vt := "%d–%d" % [int(v[0]), int(v[1])] if v is Array and v.size() >= 2 else str(v)
		d_stats.add_child(_stat_row(str(STAT_LABELS.get(str(k), str(k))), vt, false, i % 2 == 1))
		i += 1
	if desc != "":
		var dl := UiKit.lab(desc, 12, Color(0.25, 0.25, 0.3))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 0
		var dp := PanelContainer.new()
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = UiTheme.s(Color("#f9f1da")) if i % 2 == 0 else UiTheme.s(Color("#efe3c3"))
		dsb.content_margin_left = 6
		dsb.content_margin_right = 6
		dsb.content_margin_top = 3
		dsb.content_margin_bottom = 3
		dp.add_theme_stylebox_override("panel", dsb)
		dp.add_child(dl)
		d_stats.add_child(dp)


func _stat_row(a: String, b: String, header: bool, odd: bool) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.s(Color("#e3d6b4")) if header else (UiTheme.s(Color("#efe3c3")) if odd else UiTheme.s(Color("#f9f1da")))
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	p.add_child(h)
	var la := UiKit.lab(a, 13, Color(0.1, 0.1, 0.15))
	la.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	la.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	la.custom_minimum_size.x = 0
	h.add_child(la)
	var lb := UiKit.lab(b, 13, Color(0.1, 0.1, 0.15))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.custom_minimum_size.x = 0
	h.add_child(lb)
	return p


func visibility_changed_hook() -> void:
	if detail != null:
		detail.visible = visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and detail != null:
		_refresh_detail()


static func _oz(v: float) -> String:
	return "%d" % roundi(v) if absf(v - roundf(v)) < 0.005 else "%.1f" % v


static func _box(bg: Color, border: Color, bw := 2, radius := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(4)
	return sb


static func _card_box() -> StyleBoxFlat:
	var sb := _box((UiTheme.field_bg().lightened(0.08) if UiTheme.DARK_GLASS else UiTheme.body().lightened(0.35)), UiTheme.body().darkened(0.18), 2, 12)
	sb.set_content_margin_all(6)
	return sb


func _tab(text: String, on: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _box(UiTheme.s(Color("#e8dcc0")), UiTheme.s(Color("#c9b98f")), 2, 10))
	b.add_theme_stylebox_override("hover", _box(UiTheme.s(Color("#f1e7cc")), UiTheme.accent(), 2, 10))
	b.add_theme_stylebox_override("pressed", _box(UiTheme.accent(), UiTheme.accent_dark(), 2, 10))
	b.add_theme_stylebox_override("hover_pressed", _box(UiTheme.accent(), UiTheme.accent_dark(), 2, 10))
	b.add_theme_stylebox_override("disabled", _box(UiTheme.s(Color("#e8dcc0")), UiTheme.s(Color("#c9b98f")), 2, 10))
	b.add_theme_color_override("font_disabled_color", UiTheme.muted())
	return b


func _chip_lab(t: String) -> Label:
	var l := UiKit.lab(t, 13, Color(0.1, 0.1, 0.15))
	l.add_theme_stylebox_override("normal", _box(UiTheme.field_bg(), UiTheme.accent_dark(), 2, 10))
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


func _blue_btn(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _box(UiTheme.accent().lightened(0.1), UiTheme.accent_dark(), 2, 10))
	b.add_theme_stylebox_override("hover", _box(UiTheme.accent().lightened(0.25), UiTheme.accent_dark(), 2, 10))
	b.add_theme_stylebox_override("pressed", _box(UiTheme.accent().darkened(0.1), UiTheme.accent_dark(), 2, 10))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(cn, Color.WHITE)
	return b


# ------------------------------------------------------------------ control phụ

## Hero đứng giữa panel: ảnh <nghề>_class.png (nếu có) + bóng đổ dưới chân; chưa có ảnh thì dùng hình vẽ tạm.
class HeroStage extends Control:
	var tex: Texture2D = null
	var fallback: Portrait = null
	const HERO_FILL := 0.6   # 1.0 = vừa khít khung; nhỏ hơn = nhân vật nhỏ lại
	var voc := -1       # >=0 và có sprite v2: vẽ ANIMATION idle từ sprite (VocSprite) thay ảnh tĩnh
	var t := 0.0

	func set_voc(voc_name: String) -> void:
		voc = VocSprite.voc_of_name(voc_name)
		if voc >= 0 and not (VocSprite.has(voc) and VocSprite.is_v2(voc)):
			voc = -1
		tex = UiAssets.class_tex(voc_name, "class")
		if voc < 0 and tex == null and fallback == null:
			fallback = Portrait.new()
			fallback.bare = true
			fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
			fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(fallback)
		if fallback != null:
			fallback.visible = tex == null and voc < 0
		set_process(voc >= 0)
		queue_redraw()

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			t += dt
			queue_redraw()

	func _draw() -> void:
		if voc >= 0:
			var zoom := clampf((size.y - 46.0) / VocSprite.body_height(voc) * HERO_FILL, 0.4, 6.0)   # HERO_FILL: chỉnh độ lớn nhân vật trong panel
			var feet := Vector2(size.x * 0.5, size.y - 30.0)
			VocSprite.draw(self, voc, feet - Vector2(16.0, 31.0), 32.0, VocSprite.State.IDLE, VocSprite.Dir.S, t,
				Color.WHITE, 0, false, -1.0, -1.0, zoom)
			return
		var c := Vector2(size.x * 0.5, size.y - 40.0)
		var pts := PackedVector2Array()
		for i in 32:
			var a := i * TAU / 32.0
			pts.append(c + Vector2(cos(a) * size.x * 0.4, sin(a) * 11.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.16))   # bóng dưới chân
		if tex != null:
			var ts := tex.get_size()
			var k := minf((size.x - 4.0) / ts.x, (size.y - 26.0) / ts.y)
			var sz := ts * k
			draw_texture_rect(tex, Rect2(Vector2((size.x - sz.x) * 0.5, size.y - 32.0 - sz.y), sz), false)


## Tab loại túi đồ: icon vector phía trên + chữ; chọn = nền xanh.
class CatTab extends Button:
	var glyph := ""
	var label := ""
	var tex_name := ""

	func setup(id: String, p_label: String, p_glyph: String, p_tex := "") -> void:
		glyph = p_glyph
		tex_name = p_tex
		label = p_label
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 52)
		tooltip_text = p_label
		var on := UiTheme.accent()
		add_theme_stylebox_override("normal", CharPanel._box(UiTheme.s(Color("#e8dcc0")), UiTheme.s(Color("#c9b98f")), 2, 10))
		add_theme_stylebox_override("hover", CharPanel._box(UiTheme.s(Color("#f1e7cc")), UiTheme.accent(), 2, 10))
		add_theme_stylebox_override("pressed", CharPanel._box(on, UiTheme.accent_dark(), 2, 10))
		add_theme_stylebox_override("hover_pressed", CharPanel._box(on, UiTheme.accent_dark(), 2, 10))

	func _draw() -> void:
		var tex: Texture2D = UiAssets.icon(tex_name) if tex_name != "" else null
		if tex != null:   # icon_*.png nếu có (assets/icons/buttons/), không thì icon vector
			draw_texture_rect(tex, Rect2(Vector2(size.x * 0.5 - 15.0, 3.0), Vector2(30, 30)), false)
		else:
			DockIcons.draw(self, glyph, Vector2(size.x * 0.5, 19.0), 12.0)
		var font := get_theme_default_font()
		var col := Color.WHITE if button_pressed else UiTheme.ink_color()
		draw_string(font, Vector2(0, size.y - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, col)


## Icon vật phẩm lớn (ô chi tiết): ảnh item_<id>.png nếu có, không thì chữ cái đầu.
class ItemIcon extends Control:
	var tex: Texture2D = null
	var letter := "?"

	func set_item(iid: int, nm: String) -> void:
		tex = UiAssets.icon("item_%d" % iid)
		letter = nm.left(1).to_upper()
		queue_redraw()

	func _draw() -> void:
		if tex != null:
			var e := minf(size.x, size.y)
			draw_texture_rect(tex, Rect2((size - Vector2(e, e)) * 0.5, Vector2(e, e)), false)
		else:
			var font := get_theme_default_font()
			draw_string(font, Vector2(0, size.y * 0.5 + 14.0), letter, HORIZONTAL_ALIGNMENT_CENTER, size.x, 44, UiTheme.muted())


## Ô Cap / Soul ở hàng cuối: nền giống ô slot, icon (cap_icon.png / soul_icon.png) + con số góc phải-dưới như ô Túi đồ.
class StatTile extends Control:
	var tex_name := ""
	var glyph := ""
	var value := "--"

	func setup(p_tex: String, p_glyph: String, tip: String) -> void:
		tex_name = p_tex
		glyph = p_glyph
		tooltip_text = tip
		custom_minimum_size = Vector2(54, 54)

	func set_value(v: String, tip: String) -> void:
		value = v
		tooltip_text = tip
		queue_redraw()

	func _draw() -> void:
		var box := CharPanel._box(UiTheme.s(Color("#ece0c0")), UiTheme.s(Color("#c9b98f")), 2, 10)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var tex: Texture2D = UiAssets.icon(tex_name)
		if tex != null:
			var e := minf(size.x, size.y) - 8.0
			draw_texture_rect(tex, Rect2((size - Vector2(e, e)) * 0.5, Vector2(e, e)), false)
		else:
			DockIcons.draw(self, glyph, size * 0.5 - Vector2(0, 3), 13.0)
		var font := UiKit.bold_font()
		var pos := Vector2(0, size.y - 5.0)
		draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5.0, 11, 4, Color(0, 0, 0, 0.85))
		draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5.0, 11, Color.WHITE)