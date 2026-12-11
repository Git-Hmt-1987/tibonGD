class_name MarketPanel
extends PanelContainer
## Panel CHỢ (server tibia_py/market.py, xem MARKET.md). Mở từ Hòm đồ (nút "Chợ", op market_open) hoặc từ NPC Chợ (npc_open) -> `market_pub`.
## Bố cục như Tibia: trái = danh mục + danh sách món + ô tìm; phải = Lệnh bán / Lệnh mua (chọn dòng -> chọn số lượng -> Chấp nhận)
## + form Đăng lệnh (phí tính sẵn); chân panel = tiền + các nút Lệnh / Chi tiết / Lệnh của tôi / Đóng.
## Panel chỉ gửi yêu cầu (signal `request`) và vẽ lại theo gói server gửi về; server kiểm tầm / tiền / đồ / premium / giới hạn.
## Bo góc nhỏ (5px), viền mảnh (2px) như các panel khác.

signal request(msg: Dictionary)      # Main gửi nguyên dict qua _send (đã kèm op + id)
signal closed(npc_id: String)

const PANEL_W := 1040.0
const PANEL_H := 645.0
const ITEMS_PER_PAGE := 8
const KIND_BUY := "buy"
const KIND_SELL := "sell"
const MAX_DIGITS := 12

var npc_id := ""
var pub := {}
var cat_id := 0
var query := ""
var items: Array = []
var sel_item := 0
var offers := {}
var my := {}
var hist: Array = []
var view := "offers"      # offers | details | my
var my_tab := "offers"    # offers | history
var create_kind := KIND_SELL

var title_lab: Label
var cat_list: ItemList
var item_list: ItemList
var item_pager: Pager
var locker_chk: CheckBox
var search: LineEdit
var search_timer: Timer
var status_lab: Label
var gold_lab: Label
var bank_lab: Label
var view_btns := {}
var views := {}
var sell_table: OfferTable
var buy_table: OfferTable
var sell_bar: AcceptBar
var buy_bar: AcceptBar
var item_head: Label
var kind_btns := {}
var c_spin: SpinBox
var c_slider: HSlider
var c_price: LineEdit
var c_gross: Label
var c_fee: Label
var c_total: Label
var c_total_name: Label
var c_anon: CheckBox
var c_btn: Button
var c_note: Label
var det_box: VBoxContainer
var my_sell_table: OfferTable
var my_buy_table: OfferTable
var hist_table: OfferTable
var my_cancel_sell: Button
var my_cancel_buy: Button
var my_box: VBoxContainer
var hist_box: VBoxContainer
var my_tab_btns := {}
var _cat_ids: Array = []
var _item_ids: Array = []
var _syncing := false
var _err_until := 0.0


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	minimum_size_changed.connect(func(): call_deferred("_center"))
	UiKit.block_world(self)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("Chợ", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	_build_left(body)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	_build_offers_view(right)
	_build_details_view(right)
	_build_my_view(right)
	status_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	status_lab.clip_text = true
	root.add_child(status_lab)
	_build_footer(root)
	_set_view("offers")


# ---------------------------------------------------------------- dựng giao diện

func _card(parent: Control, grow := false) -> VBoxContainer:
	var pc := RowKit.card_box()
	parent.add_child(pc)
	var v := VBoxContainer.new()
	if grow:   # thẻ chứa bảng: ăn phần chiều cao còn dư (bảng dài ra thay vì để trống dưới panel)
		pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.add_child(v)
	return v


func _bold(t: String, sz := 13) -> Label:
	var l := UiKit.lab(t, sz, Color(0.1, 0.1, 0.15))
	l.add_theme_font_override("font", UiKit.bold_font())
	return l


func _build_left(body: Control) -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(285, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)
	body.add_child(left)
	left.add_child(_bold("Danh mục:"))
	cat_list = ItemList.new()
	cat_list.custom_minimum_size = Vector2(0, 130)
	cat_list.item_selected.connect(_on_cat_selected)
	left.add_child(cat_list)
	locker_chk = CheckBox.new()
	locker_chk.text = "Chỉ món có trong Hòm đồ"
	locker_chk.toggled.connect(_on_locker_toggled)
	left.add_child(locker_chk)
	left.add_child(_bold("Món:"))
	item_list = ItemList.new()
	item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list.auto_height = true
	item_list.fixed_icon_size = Vector2i(28, 28)
	item_list.icon_mode = ItemList.ICON_MODE_LEFT
	item_list.item_selected.connect(_on_item_selected)
	left.add_child(item_list)
	item_pager = Pager.new()   # chân trang danh sách món (thay thanh cuộn, khỏi tràn panel)
	item_pager.page_changed.connect(func(_p): _fill_items(false))
	left.add_child(item_pager)
	item_pager.attach_wheel(item_list)
	search = LineEdit.new()
	search.placeholder_text = "Gõ để tìm món..."
	search.clear_button_enabled = true
	search.max_length = 40
	search.text_changed.connect(_on_search_changed)
	left.add_child(search)
	search_timer = Timer.new()
	search_timer.one_shot = true
	search_timer.wait_time = 0.35
	search_timer.timeout.connect(_browse)
	add_child(search_timer)


func _build_offers_view(right: Control) -> void:
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	right.add_child(v)
	views["offers"] = v
	item_head = _bold("(Chọn một món ở danh sách bên trái)", 14)
	v.add_child(item_head)
	# --- lệnh bán ---
	var cs := _card(v, true)
	cs.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL   # dư chỗ thì bảng lệnh giãn ra, không để trống đáy
	cs.add_child(_bold("Lệnh bán (người khác muốn bán — bạn mua):"))
	sell_table = OfferTable.new()
	sell_table.setup(_offer_cols(), 56)
	sell_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_table.picked.connect(_on_sell_picked)
	cs.add_child(sell_table)
	sell_bar = AcceptBar.new()
	sell_bar.build("Mua")
	sell_bar.accept.connect(_on_accept_sell)
	cs.add_child(sell_bar)
	# --- lệnh mua ---
	var cb := _card(v)
	cb.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	cb.add_child(_bold("Lệnh mua (người khác muốn mua — bạn bán):"))
	buy_table = OfferTable.new()
	buy_table.setup(_offer_cols(), 56)
	buy_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_table.picked.connect(_on_buy_picked)
	cb.add_child(buy_table)
	buy_bar = AcceptBar.new()
	buy_bar.build("Bán")
	buy_bar.accept.connect(_on_accept_buy)
	cb.add_child(buy_bar)
	# --- đăng lệnh ---
	var cc := _card(v)
	cc.add_child(_bold("Đăng lệnh:"))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	cc.add_child(r1)
	for k in [[KIND_SELL, "Bán"], [KIND_BUY, "Mua"]]:
		var key: String = k[0]
		var b := RowKit.tab(str(k[1]), key == create_kind)
		b.custom_minimum_size = Vector2(80, 30)
		b.pressed.connect(_on_kind.bind(key))
		r1.add_child(b)
		kind_btns[key] = b
	r1.add_child(UiKit.lab("Số lượng:", 12, Color(0.1, 0.1, 0.15)))
	c_slider = HSlider.new()
	c_slider.min_value = 1
	c_slider.max_value = 1
	c_slider.step = 1
	c_slider.value = 1
	c_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c_slider.custom_minimum_size = Vector2(80, 18)
	c_slider.value_changed.connect(_on_c_slider)
	r1.add_child(c_slider)
	c_spin = RowKit.right_spin(SpinBox.new())
	c_spin.min_value = 1
	c_spin.max_value = 1
	c_spin.step = 1
	c_spin.value = 1
	c_spin.custom_minimum_size = Vector2(90, 30)
	c_spin.value_changed.connect(_on_c_spin)
	r1.add_child(c_spin)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	cc.add_child(r2)
	r2.add_child(UiKit.lab("Giá mỗi món (gold):", 12, Color(0.1, 0.1, 0.15)))
	c_price = LineEdit.new()
	c_price.placeholder_text = "0"
	c_price.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c_price.custom_minimum_size = Vector2(150, 30)
	c_price.max_length = MAX_DIGITS
	c_price.text_changed.connect(_on_price_changed)
	r2.add_child(c_price)
	c_anon = CheckBox.new()
	c_anon.text = "Ẩn danh"
	r2.add_child(c_anon)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(sp)
	var calc := VBoxContainer.new()
	calc.add_theme_constant_override("separation", 0)
	r2.add_child(calc)
	c_gross = _calc_row(calc, "Tổng giá:")
	c_fee = _calc_row(calc, "Phí:")
	c_total = _calc_row(calc, "Thu về:")
	c_total_name = c_total.get_meta("name_lab")
	c_btn = RowKit.act_btn("Đăng", false, 90)
	c_btn.pressed.connect(_on_create)
	r2.add_child(c_btn)
	c_note = UiKit.lab("", 11, Color(0.75, 0.3, 0.2))
	c_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_note.custom_minimum_size = Vector2(300, 0)   # bề rộng tối thiểu: nhãn xuống dòng không bị tính cao hàng nghìn px lúc dựng
	cc.add_child(c_note)


func _calc_row(parent: Control, name_text: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var n := UiKit.lab(name_text, 12, Color(0.1, 0.1, 0.15))
	n.custom_minimum_size = Vector2(70, 0)
	h.add_child(n)
	var l := UiKit.lab_raw("0", 13, Color("#b06a00"))
	l.add_theme_font_override("font", UiKit.bold_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	l.set_meta("name_lab", n)
	return l


func _offer_cols() -> Array:
	return [
		{"t": "Người đăng", "w": 0},
		{"t": "Số lượng", "w": 70, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Giá / món", "w": 100, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Tổng giá", "w": 120, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Hết hạn", "w": 125, "a": HORIZONTAL_ALIGNMENT_CENTER},
	]


func _build_details_view(right: Control) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	views["details"] = sc
	det_box = VBoxContainer.new()
	det_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_box.add_theme_constant_override("separation", 6)
	sc.add_child(det_box)


func _build_my_view(right: Control) -> void:
	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	right.add_child(v)
	views["my"] = v
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for t in [["offers", "Lệnh đang đăng"], ["history", "Lịch sử"]]:
		var key: String = t[0]
		var b := RowKit.tab(str(t[1]), key == my_tab)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_my_tab.bind(key))
		tabs.add_child(b)
		my_tab_btns[key] = b
	my_box = VBoxContainer.new()
	my_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	my_box.add_theme_constant_override("separation", 6)
	v.add_child(my_box)
	var c1 := _card(my_box)
	c1.add_child(_bold("Lệnh bán của tôi:"))
	my_sell_table = OfferTable.new()
	my_sell_table.setup(_my_cols(), 90)
	c1.add_child(my_sell_table)
	my_cancel_sell = RowKit.act_btn("Hủy lệnh đã chọn", false, 140, "danger")
	my_cancel_sell.pressed.connect(_on_cancel.bind(KIND_SELL))
	c1.add_child(my_cancel_sell)
	var c2 := _card(my_box)
	c2.add_child(_bold("Lệnh mua của tôi:"))
	my_buy_table = OfferTable.new()
	my_buy_table.setup(_my_cols(), 90)
	c2.add_child(my_buy_table)
	my_cancel_buy = RowKit.act_btn("Hủy lệnh đã chọn", false, 140, "danger")
	my_cancel_buy.pressed.connect(_on_cancel.bind(KIND_BUY))
	c2.add_child(my_cancel_buy)
	my_sell_table.picked.connect(_on_my_picked)
	my_buy_table.picked.connect(_on_my_picked)
	hist_box = VBoxContainer.new()
	hist_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(hist_box)
	var c3 := _card(hist_box)
	c3.add_child(_bold("Lịch sử giao dịch gần đây:"))
	hist_table = OfferTable.new()
	hist_table.setup([
		{"t": "Thời gian", "w": 125, "a": HORIZONTAL_ALIGNMENT_CENTER},
		{"t": "Loại", "w": 50},
		{"t": "Món", "w": 0},
		{"t": "SL", "w": 60, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Giá / món", "w": 100, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Kết quả", "w": 190},
	], 420)
	c3.add_child(hist_table)


func _my_cols() -> Array:
	return [
		{"t": "Món", "w": 0},
		{"t": "Còn / Gốc", "w": 90, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Giá / món", "w": 100, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Tổng giá", "w": 110, "a": HORIZONTAL_ALIGNMENT_RIGHT},
		{"t": "Thành phố", "w": 110},
		{"t": "Hết hạn", "w": 125, "a": HORIZONTAL_ALIGNMENT_CENTER},
	]


func _build_footer(root: Control) -> void:
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 10)
	root.add_child(f)
	gold_lab = _money_chip(f, "Gold trong túi")
	bank_lab = _money_chip(f, "Bank")
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(sp)
	for t in [["offers", "Lệnh"], ["details", "Chi tiết"], ["my", "Lệnh của tôi"]]:
		var key: String = t[0]
		var b := RowKit.tab(str(t[1]), key == view)
		b.custom_minimum_size = Vector2(110, 34)
		b.pressed.connect(_set_view.bind(key))
		f.add_child(b)
		view_btns[key] = b
	var cb := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	cb.pressed.connect(hide_panel)
	f.add_child(cb)


func _money_chip(parent: Control, label: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	h.add_child(UiKit.lab(label + ":", 12, Color(0.1, 0.1, 0.15)))
	var coin := ActionDock.DockGlyph.new()
	coin.glyph = "coin"
	coin.custom_minimum_size = Vector2(18, 18)
	h.add_child(coin)
	var l := UiKit.lab_raw("0", 14, Color("#b06a00"))
	l.add_theme_font_override("font", UiKit.bold_font())
	h.add_child(l)
	return l


# ---------------------------------------------------------------- mở / đóng

## Server gửi `market_pub` (mở panel từ NPC Chợ hoặc từ Hòm đồ).
func show_panel(msg: Dictionary) -> void:
	var fresh := str(msg.get("id", "")) != npc_id or not visible
	npc_id = str(msg.get("id", ""))
	pub = msg
	visible = true
	title_lab.text = "Chợ — %s" % str(msg.get("city_name", ""))
	set_money(int(msg.get("gold", 0)), int(msg.get("bank", 0)))
	if fresh:
		reset()
		_fill_cats()
		_browse()
	_refresh_create()
	_center()
	call_deferred("_center")


## Xóa toàn bộ dữ liệu cũ (đổi tài khoản / nhân vật / mở lại): danh sách, lệnh, tìm kiếm, form đăng lệnh.
func reset() -> void:
	sel_item = 0
	cat_id = 0
	query = ""
	offers = {}
	my = {}
	hist = []
	items = []
	my_tab = "offers"
	create_kind = KIND_SELL
	if search == null:
		return
	search.text = ""
	locker_chk.set_pressed_no_signal(false)
	item_list.clear()
	_item_ids.clear()
	item_pager.set_total(0, ITEMS_PER_PAGE, true)
	c_price.text = ""
	c_anon.button_pressed = false
	c_spin.value = 1
	_clear_status()
	_refresh_offers()
	my_sell_table.set_rows([])
	my_buy_table.set_rows([])
	hist_table.set_rows([])
	_sync_my_tabs()
	_set_view("offers")


func hide_panel() -> void:
	if visible:
		visible = false
		closed.emit(npc_id)


## Ẩn không gửi đóng lên server (panel khác đang thay thế).
func hide_silent() -> void:
	visible = false

func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)
	if visible:
		# nội dung đòi to hơn khung thiết kế (lần mở đầu): thu lại về đúng cỡ khung + căn giữa theo cỡ thật
		var mn := get_combined_minimum_size()
		if mn.x > size.x + 1.0 or mn.y > size.y + 1.0:
			push_warning("MarketPanel: nội dung %s lớn hơn khung %s" % [mn, size])
			var vp := get_viewport_rect().size
			global_position = Vector2(maxf(0.0, floorf((vp.x - maxf(size.x, mn.x)) / 2.0)), maxf(0.0, floorf((vp.y - maxf(size.y, mn.y)) / 2.0)))


func set_money(gold: int, bank: int) -> void:
	if gold_lab != null:
		gold_lab.text = UiKit.fmt_int(gold)
		bank_lab.text = UiKit.fmt_int(bank)
	pub["gold"] = gold
	pub["bank"] = bank


func _req(op: String, extra := {}) -> void:
	var d := {"op": op, "id": npc_id}
	for k in extra:
		d[k] = extra[k]
	request.emit(d)


# ---------------------------------------------------------------- danh mục / món

func _fill_cats() -> void:
	cat_list.clear()
	_cat_ids.clear()
	cat_list.add_item("Tất cả")
	_cat_ids.append(0)
	for c in pub.get("cats", []):
		var nm := str(c.get("vi", c.get("name", "")))
		if nm == "" or nm == str(c.get("id", "")):
			nm = str(c.get("name", c.get("id", "")))
		cat_list.add_item("%s  (%d)" % [nm, int(c.get("n", 0))])
		_cat_ids.append(int(c.get("id", 0)))
	cat_id = 0
	cat_list.select(0)


func _on_cat_selected(i: int) -> void:
	cat_id = int(_cat_ids[i]) if i >= 0 and i < _cat_ids.size() else 0
	_browse()


func _on_locker_toggled(_on: bool) -> void:
	_fill_items()


func _on_search_changed(t: String) -> void:
	query = t.strip_edges()
	search_timer.start()


func _browse() -> void:
	if npc_id == "":
		return
	_req("market_browse", {"cat": cat_id, "q": query})


## `market_items`: {cat,q,items:[{id,name,cat,lvl,have,buy,sell,nb,ns}]}
func set_items(msg: Dictionary) -> void:
	if int(msg.get("cat", 0)) != cat_id or str(msg.get("q", "")) != query:
		return   # gói của lần duyệt cũ
	items = msg.get("items", [])
	_fill_items()
	call_deferred("_center")


func _fill_items(reset_page := true) -> void:
	item_list.clear()
	_item_ids.clear()
	var shown: Array = []
	for it in items:
		if locker_chk.button_pressed and int(it.get("have", 0)) <= 0:
			continue
		shown.append(it)
	item_pager.set_total(shown.size(), ITEMS_PER_PAGE, reset_page)
	var keep := -1
	for it in Pager.slice(shown, item_pager.page, ITEMS_PER_PAGE):
		var have := int(it.get("have", 0))
		var iid := int(it.get("id", 0))
		var nm := str(it.get("name", ""))
		if nm == "":
			nm = TibiaUI.name_of(iid)
		var txt := nm if have <= 0 else "%s  [%s]" % [nm, UiKit.fmt_int(have)]
		var ic: Texture2D = IconBtn.load_icon("item_%d" % iid)
		var idx := item_list.add_item(txt, ic)
		var tip := "%s\nCấp tối thiểu: %d\nBán rẻ nhất: %s (%d lệnh)\nMua cao nhất: %s (%d lệnh)" % [nm, int(it.get("lvl", 0)),
			UiKit.fmt_int(int(it.get("sell", 0))), int(it.get("ns", 0)), UiKit.fmt_int(int(it.get("buy", 0))), int(it.get("nb", 0))]
		item_list.set_item_tooltip(idx, tip)
		_item_ids.append(iid)
		if iid == sel_item:
			keep = idx
	if keep >= 0:
		item_list.select(keep)


func _on_item_selected(i: int) -> void:
	if i < 0 or i >= _item_ids.size():
		return
	sel_item = int(_item_ids[i])
	offers = {}
	_refresh_offers()
	_req("market_offers", {"item": sel_item})


# ---------------------------------------------------------------- lệnh của món đang chọn

## `market_offers`: {item,name,cat,lvl,caption,stats,have,max_n,buy:[…],sell:[…],price_stats}
func set_offers(msg: Dictionary) -> void:
	if int(msg.get("item", 0)) != sel_item:
		return
	offers = msg
	_refresh_offers()


func _fmt_time(ts: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(ts + bias)
	return "%02d/%02d/%04d %02d:%02d" % [int(d["day"]), int(d["month"]), int(d["year"]), int(d["hour"]), int(d["minute"])]


func _who(o: Dictionary) -> String:
	if bool(o.get("mine", false)):
		return "(bạn)"
	var w = o.get("who")
	return "Ẩn danh" if w == null or str(w) == "" else str(w)


func _offer_rows(list: Array) -> Array:
	var rows: Array = []
	for o in list:
		var n := int(o.get("n", 0))
		var pr := int(o.get("price", 0))
		rows.append({
			"cells": [_who(o), UiKit.fmt_int(n), UiKit.fmt_int(pr), UiKit.fmt_int(n * pr), _fmt_time(int(o.get("exp", 0)))],
			"mine": bool(o.get("mine", false)),
			"tip": "Thành phố đăng: %s" % str(o.get("city", "")),
		})
	return rows


func _refresh_offers() -> void:
	if sell_table == null:
		return
	if sel_item <= 0 or offers.is_empty():
		item_head.text = "(Chọn một món ở danh sách bên trái)" if sel_item <= 0 else "Đang tải..."
		sell_table.set_rows([])
		buy_table.set_rows([])
		sell_bar.configure(0, 0, "")
		buy_bar.configure(0, 0, "")
		_refresh_create()
		_refresh_details()
		return
	var nm := str(offers.get("name", ""))
	item_head.text = "%s   ·   cấp %d   ·   trong Hòm đồ: %s" % [nm, int(offers.get("lvl", 0)), UiKit.fmt_int(int(offers.get("have", 0)))]
	sell_table.set_rows(_offer_rows(offers.get("sell", [])))
	buy_table.set_rows(_offer_rows(offers.get("buy", [])))
	sell_bar.configure(0, 0, "")
	buy_bar.configure(0, 0, "")
	_refresh_create()
	_refresh_details()


func _on_sell_picked(i: int) -> void:
	var list: Array = offers.get("sell", [])
	if i < 0 or i >= list.size():
		return
	var o: Dictionary = list[i]
	var note := "" if not bool(o.get("mine", false)) else "Đây là lệnh của bạn (hủy ở \"Lệnh của tôi\")"
	sell_bar.configure(0 if bool(o.get("mine", false)) else int(o.get("n", 0)), int(o.get("price", 0)), note, int(o.get("id", 0)))


func _on_buy_picked(i: int) -> void:
	var list: Array = offers.get("buy", [])
	if i < 0 or i >= list.size():
		return
	var o: Dictionary = list[i]
	var have := int(offers.get("have", 0))
	var note := ""
	var mx := int(o.get("n", 0))
	if bool(o.get("mine", false)):
		mx = 0
		note = "Đây là lệnh của bạn (hủy ở \"Lệnh của tôi\")"
	elif have <= 0:
		mx = 0
		note = "Hòm đồ thành phố này không có món này để bán"
	else:
		mx = mini(mx, have)
	buy_bar.configure(mx, int(o.get("price", 0)), note, int(o.get("id", 0)))


func _on_accept_sell(offer_id: int, n: int) -> void:
	_req("market_accept", {"offer": offer_id, "n": n})


func _on_accept_buy(offer_id: int, n: int) -> void:
	_req("market_accept", {"offer": offer_id, "n": n})


# ---------------------------------------------------------------- đăng lệnh

func _on_kind(key: String) -> void:
	create_kind = key
	_refresh_create()


func _price_value() -> int:
	var t := c_price.text.strip_edges()
	if t == "" or not t.is_valid_int():
		return 0
	return int(t)


func _create_max() -> int:
	if sel_item <= 0 or offers.is_empty():
		return 1
	if create_kind == KIND_SELL:
		return maxi(1, mini(int(offers.get("have", 0)), int(offers.get("max_n", 2000))))
	return maxi(1, int(offers.get("max_n", 2000)))


func _on_price_changed(t: String) -> void:
	var clean := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			clean += ch
	if clean != t:
		var pos := c_price.caret_column
		c_price.text = clean
		c_price.caret_column = mini(pos, clean.length())
	_refresh_create()


func _on_c_slider(v: float) -> void:
	if _syncing:
		return
	c_spin.set_value_no_signal(v)
	_refresh_create()


func _on_c_spin(v: float) -> void:
	if _syncing:
		return
	c_slider.set_value_no_signal(v)
	_refresh_create()


func _refresh_create() -> void:
	if c_btn == null:
		return
	_syncing = true
	for k in kind_btns:
		(kind_btns[k] as Button).set_pressed_no_signal(k == create_kind)
	var mx := _create_max()
	c_slider.max_value = mx
	c_spin.max_value = mx
	var n := clampi(int(c_spin.value), 1, mx)
	c_slider.set_value_no_signal(n)
	c_spin.set_value_no_signal(n)
	_syncing = false
	var price := _price_value()
	var gross := float(n) * float(price)
	var fee_d: Dictionary = pub.get("fee", {"pct": 2.0, "min": 20, "max": 1000000})
	var fee := 0.0
	if price > 0:
		fee = clampf(floorf(gross * float(fee_d.get("pct", 2.0)) / 100.0), float(fee_d.get("min", 20)), float(fee_d.get("max", 1000000)))
	c_gross.text = UiKit.fmt_int(int(gross))
	c_fee.text = UiKit.fmt_int(int(fee))
	if create_kind == KIND_SELL:
		c_total_name.text = "Thu về:"
		c_total.text = UiKit.fmt_int(int(gross - fee))
	else:
		c_total_name.text = "Chi phí:"
		c_total.text = UiKit.fmt_int(int(gross + fee))
	var note := ""
	var ok := sel_item > 0 and not offers.is_empty() and price > 0
	if sel_item <= 0:
		note = "Chọn một món ở danh sách bên trái."
	elif not bool(pub.get("premium", true)):
		note = "Chỉ tài khoản Premium mới đăng được lệnh (chấp nhận lệnh người khác thì không cần)."
		ok = false
	elif int(pub.get("count", 0)) >= int(pub.get("limit", 100)):
		note = "Bạn đã đăng tối đa %d lệnh." % int(pub.get("limit", 100))
		ok = false
	elif create_kind == KIND_SELL and not offers.is_empty() and int(offers.get("have", 0)) <= 0:
		note = "Hòm đồ thành phố này không có món này để bán (gửi đồ vào Hòm trước)."
		ok = false
	elif price > int(pub.get("max_price", 999999999999)):
		note = "Giá tối đa %s gold." % UiKit.fmt_int(int(pub.get("max_price", 0)))
		ok = false
	else:
		note = "Phí đăng lệnh %.0f%% (tối thiểu %s, tối đa %s) — không hoàn khi hủy hoặc hết hạn. Lệnh hết hạn sau %d ngày." % [
			float(fee_d.get("pct", 2.0)), UiKit.fmt_int(int(fee_d.get("min", 20))), UiKit.fmt_int(int(fee_d.get("max", 0))), int(pub.get("days", 30))]
	c_note.text = note
	c_btn.disabled = not ok


func _on_create() -> void:
	var price := _price_value()
	if sel_item <= 0 or price <= 0:
		return
	c_spin.apply()
	_req("market_create", {"kind": create_kind, "item": sel_item, "n": int(c_spin.value), "price": price, "anon": c_anon.button_pressed})


# ---------------------------------------------------------------- chi tiết món

func _refresh_details() -> void:
	if det_box == null:
		return
	for c in det_box.get_children():
		det_box.remove_child(c)
		c.queue_free()
	if sel_item <= 0 or offers.is_empty():
		det_box.add_child(UiKit.lab("(Chọn một món ở danh sách bên trái)", 13, Color(0.4, 0.4, 0.45)))
		return
	var nm := str(offers.get("name", ""))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	det_box.add_child(top)
	top.add_child(RowKit.item_icon(sel_item, nm, 56))
	top.add_child(RowKit.name_box(nm, "Cấp tối thiểu %d  ·  trong Hòm đồ: %s" % [int(offers.get("lvl", 0)), UiKit.fmt_int(int(offers.get("have", 0)))]))
	var cap := str(offers.get("caption", ""))
	if cap != "":
		var cc := _card(det_box)
		var l := UiKit.lab(cap, 13, Color(0.1, 0.1, 0.15))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		cc.add_child(l)
	var st = offers.get("stats", {})
	if st is Dictionary and not (st as Dictionary).is_empty():
		var sc := _card(det_box)
		sc.add_child(_bold("Chỉ số:"))
		for k in st:
			sc.add_child(UiKit.lab("%s: %s" % [str(k), str(st[k])], 13, Color(0.1, 0.1, 0.15)))
	var ps: Dictionary = offers.get("price_stats", {})
	var pc := _card(det_box)
	pc.add_child(_bold("Giá giao dịch %d ngày gần nhất:" % int(pub.get("stats_days", 30))))
	pc.add_child(_stat_line("Lệnh bán được chấp nhận (người mua trả)", ps.get("sell", {})))
	pc.add_child(_stat_line("Lệnh mua được chấp nhận (người bán nhận)", ps.get("buy", {})))


func _stat_line(label: String, d: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiKit.lab(label, 12, Color(0.1, 0.1, 0.15)))
	var txt := "Chưa có giao dịch"
	if int(d.get("n", 0)) > 0:
		txt = "%d giao dịch · %s món · thấp nhất %s · cao nhất %s · trung bình %s" % [int(d.get("n", 0)), UiKit.fmt_int(int(d.get("qty", 0))),
			UiKit.fmt_int(int(d.get("min", 0))), UiKit.fmt_int(int(d.get("max", 0))), UiKit.fmt_int(int(d.get("avg", 0)))]
	var l := UiKit.lab(txt, 12, Color(0.4, 0.4, 0.45))
	l.add_theme_color_override("font_color", UiTheme.muted())
	v.add_child(l)
	return v


# ---------------------------------------------------------------- Lệnh của tôi / Lịch sử

func _on_my_tab(key: String) -> void:
	my_tab = key
	_sync_my_tabs()
	if key == "history":
		_req("market_history")
	else:
		_req("market_my")


func _sync_my_tabs() -> void:
	for k in my_tab_btns:
		(my_tab_btns[k] as Button).set_pressed_no_signal(k == my_tab)
	my_box.visible = my_tab == "offers"
	hist_box.visible = my_tab == "history"


## `market_my`: {buy:[…],sell:[…],limit}; mỗi lệnh {id,kind,item,name,n,initial,price,anon,city,created,exp}
func set_my(msg: Dictionary) -> void:
	my = msg
	pub["count"] = (msg.get("buy", []) as Array).size() + (msg.get("sell", []) as Array).size()
	_fill_my(my_sell_table, my.get("sell", []))
	_fill_my(my_buy_table, my.get("buy", []))
	my_cancel_sell.disabled = true
	my_cancel_buy.disabled = true
	_refresh_create()


func _fill_my(t: OfferTable, list: Array) -> void:
	var rows: Array = []
	for o in list:
		var n := int(o.get("n", 0))
		var pr := int(o.get("price", 0))
		var city := str(o.get("city", ""))
		rows.append({"cells": [str(o.get("name", "")), "%s / %s" % [UiKit.fmt_int(n), UiKit.fmt_int(int(o.get("initial", n)))],
			UiKit.fmt_int(pr), UiKit.fmt_int(n * pr), city, _fmt_time(int(o.get("exp", 0)))], "tip": "Đăng: %s" % _fmt_time(int(o.get("created", 0)))})
	t.set_rows(rows)


func _on_my_picked(_i: int) -> void:
	my_cancel_sell.disabled = my_sell_table.sel < 0
	my_cancel_buy.disabled = my_buy_table.sel < 0


func _on_cancel(kind: String) -> void:
	var t := my_sell_table if kind == KIND_SELL else my_buy_table
	var list: Array = my.get("sell" if kind == KIND_SELL else "buy", [])
	if t.sel < 0 or t.sel >= list.size():
		return
	_req("market_cancel", {"offer": int(list[t.sel].get("id", 0))})


const STATE_TEXT := {
	"accepted": "Lệnh của bạn được chấp nhận",
	"acceptedex": "Bạn chấp nhận lệnh người khác",
	"cancelled": "Đã hủy",
	"expired": "Hết hạn",
}


## `market_history`: {rows:[{kind,item,name,n,price,state,ts}]}
func set_history(msg: Dictionary) -> void:
	hist = msg.get("rows", [])
	var rows: Array = []
	for r in hist:
		rows.append({"cells": [_fmt_time(int(r.get("ts", 0))), "Mua" if str(r.get("kind", "")) == KIND_BUY else "Bán", str(r.get("name", "")),
			UiKit.fmt_int(int(r.get("n", 0))), UiKit.fmt_int(int(r.get("price", 0))), str(STATE_TEXT.get(str(r.get("state", "")), str(r.get("state", ""))))]})
	hist_table.set_rows(rows)


## `market_done`: {action:"create"|"accept"|"cancel", ...} — server đã gửi kèm market_offers / market_my / backpack / stats.
func on_done(msg: Dictionary) -> void:
	match str(msg.get("action", "")):
		"create":
			_set_status("Đã đăng lệnh (phí %s gold)." % UiKit.fmt_int(int(msg.get("fee", 0))), false)
			c_price.text = ""
			_refresh_create()
		"accept":
			_set_status("Giao dịch xong: %s món, %s gold." % [UiKit.fmt_int(int(msg.get("n", 0))), UiKit.fmt_int(int(msg.get("total", 0)))], false)
			sell_bar.configure(0, 0, "")
			buy_bar.configure(0, 0, "")
		"cancel":
			_set_status("Đã hủy lệnh.", false)


## Lỗi server (op msg có `code`) — Main chuyển vào đây khi panel đang mở.
func show_error(text: String) -> void:
	_set_status(text, true)


func _set_status(t: String, is_err: bool) -> void:
	status_lab.text = t
	status_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.75, 0.25, 0.2) if is_err else Color(0.1, 0.45, 0.2)))


func _clear_status() -> void:
	status_lab.text = ""


# ---------------------------------------------------------------- chuyển màn

func _set_view(key: String) -> void:
	view = key
	for k in views:
		(views[k] as Control).visible = (k == key)
	for k in view_btns:
		(view_btns[k] as Button).set_pressed_no_signal(k == key)
	if key == "my" and npc_id != "":
		_sync_my_tabs()
		_req("market_my")
		if my_tab == "history":
			_req("market_history")
	if key == "details":
		_refresh_details()


# ====================================================================== bảng + thanh chấp nhận

## Bảng chọn dòng: tiêu đề + danh sách dòng cuộn. rows = [{cells:[...], mine?:bool, tip?:String}].
class OfferTable extends VBoxContainer:
	signal picked(idx: int)
	var cols: Array = []
	var box: VBoxContainer
	var sel := -1
	var _btns: Array = []

	func setup(p_cols: Array, h: int) -> void:
		cols = p_cols
		add_theme_constant_override("separation", 0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := PanelContainer.new()
		head.add_theme_stylebox_override("panel", CharPanel._box(UiTheme.s(Color("#e6d9b6")), Color("#b9ac85"), 2, 4))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		head.add_child(hb)
		for c in cols:
			hb.add_child(_cell(str(c["t"]), c, true))
		add_child(head)
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(0, h)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(sc)
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 1)
		sc.add_child(box)

	func _cell(t: String, c: Dictionary, bold: bool) -> Label:
		var l := UiKit.lab(t, 12, Color(0.1, 0.1, 0.15))
		if bold:
			l.add_theme_font_override("font", UiKit.bold_font())
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.horizontal_alignment = int(c.get("a", HORIZONTAL_ALIGNMENT_LEFT))
		var w := int(c.get("w", 0))
		if w > 0:
			l.custom_minimum_size = Vector2(w, 0)
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.custom_minimum_size = Vector2(40, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return l

	func set_rows(rows: Array) -> void:
		for b in _btns:
			box.remove_child(b)
			b.queue_free()
		_btns.clear()
		sel = -1
		if rows.is_empty():
			var e := UiKit.lab("(trống)", 12, Color(0.4, 0.4, 0.45))
			e.add_theme_color_override("font_color", UiTheme.muted())
			box.add_child(e)
			_btns.append(e)
			return
		for i in rows.size():
			var r: Dictionary = rows[i]
			var b := Button.new()
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(0, 26)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var alt := Color("#fffdf6") if i % 2 == 0 else Color("#f6eed6")
			b.add_theme_stylebox_override("normal", CharPanel._box(alt, alt, 0, 3))
			b.add_theme_stylebox_override("hover", CharPanel._box(alt.lightened(0.05), UiTheme.accent(), 1, 3))
			b.add_theme_stylebox_override("pressed", CharPanel._box(UiTheme.accent().lightened(0.55), UiTheme.accent_dark(), 2, 3))
			b.add_theme_stylebox_override("hover_pressed", CharPanel._box(UiTheme.accent().lightened(0.55), UiTheme.accent_dark(), 2, 3))
			if str(r.get("tip", "")) != "":
				b.tooltip_text = str(r["tip"])
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 6)
			hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hb.offset_left = 6
			hb.offset_right = -6
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(hb)
			var cells: Array = r.get("cells", [])
			for k in cols.size():
				var lab := _cell(str(cells[k]) if k < cells.size() else "", cols[k], false)
				if bool(r.get("mine", false)):
					lab.add_theme_color_override("font_color", Color("#1f6b34"))
				hb.add_child(lab)
			b.pressed.connect(_on_row.bind(i))
			box.add_child(b)
			_btns.append(b)

	func _on_row(i: int) -> void:
		sel = i
		for k in _btns.size():
			if _btns[k] is Button:
				(_btns[k] as Button).set_pressed_no_signal(k == i)
		picked.emit(i)


## Chọn số lượng + Chấp nhận cho 1 dòng lệnh. configure(max_n = 0 -> khóa nút).
class AcceptBar extends HBoxContainer:
	signal accept(offer_id: int, n: int)
	var slider: HSlider
	var spin: SpinBox
	var total_lab: Label
	var btn: Button
	var note: Label
	var price := 0
	var offer_id := 0
	var _sync := false

	func build(verb: String) -> void:
		add_theme_constant_override("separation", 8)
		add_child(UiKit.lab("Số lượng:", 12, Color(0.1, 0.1, 0.15)))
		slider = HSlider.new()
		slider.min_value = 1
		slider.max_value = 1
		slider.step = 1
		slider.value = 1
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size = Vector2(80, 18)
		slider.value_changed.connect(_on_slider)
		add_child(slider)
		spin = RowKit.right_spin(SpinBox.new())
		spin.min_value = 1
		spin.max_value = 1
		spin.step = 1
		spin.value = 1
		spin.custom_minimum_size = Vector2(90, 30)
		spin.value_changed.connect(_on_spin)
		add_child(spin)
		add_child(UiKit.lab("Tổng:", 12, Color(0.1, 0.1, 0.15)))
		total_lab = UiKit.lab_raw("0", 13, Color("#b06a00"))
		total_lab.add_theme_font_override("font", UiKit.bold_font())
		total_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		total_lab.custom_minimum_size = Vector2(100, 0)
		add_child(total_lab)
		btn = RowKit.act_btn(verb, false, 86)
		btn.pressed.connect(_on_btn)
		add_child(btn)
		note = UiKit.lab("", 11, Color(0.75, 0.3, 0.2))
		note.clip_text = true
		note.custom_minimum_size = Vector2(0, 0)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(note)

	func configure(max_n: int, p_price: int, p_note: String, p_offer := 0) -> void:
		price = p_price
		offer_id = p_offer
		_sync = true
		var mx := maxi(1, max_n)
		slider.max_value = mx
		spin.max_value = mx
		slider.set_value_no_signal(1)
		spin.set_value_no_signal(1)
		_sync = false
		btn.disabled = max_n <= 0
		note.text = p_note
		_total()

	func _total() -> void:
		total_lab.text = UiKit.fmt_int(int(spin.value) * price)

	func _on_slider(v: float) -> void:
		if _sync:
			return
		spin.set_value_no_signal(v)
		_total()

	func _on_spin(v: float) -> void:
		if _sync:
			return
		slider.set_value_no_signal(v)
		_total()

	func _on_btn() -> void:
		spin.apply()
		if offer_id > 0:
			accept.emit(offer_id, int(spin.value))
