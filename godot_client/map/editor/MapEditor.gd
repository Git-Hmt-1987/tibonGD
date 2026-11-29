extends Control
## Trình thiết kế map tích hợp. Mở MapEditor.tscn rồi bấm F6 (Run Current Scene).
## File map: res://map/levels/<id>.json (định dạng: map/LEVEL_FORMAT.md). Hình vẽ dùng đúng MapArt của game.
## Hướng dẫn dùng: map/EDITOR_GUIDE.md. Mở scene này (res://map/editor/MapEditor.tscn) rồi bấm F6.
## THEME (nền + decor tự sinh như game) / KIỂU TƯỜNG (theo theme hoặc tường nổi) ghép chéo tuỳ ý. File chỉ lưu: tường, cổng, đền, ô lát, chi tiết bạn thêm/xoá.
## Chuột trái = vẽ, chuột phải = xoá, giữa/Space+kéo = di chuyển, lăn chuột = thu phóng.
## Phím: 1-5 đổi công cụ, G lưới, P xem thử, Ctrl+Z / Ctrl+Y, Ctrl+S.

const TILE := 32.0
const TOOLS := ["Tường", "Nền", "Decor", "Cổng", "Đền"]
const T_WALL := 0
const T_FLOOR := 1
const T_DECOR := 2
const T_GATE := 3
const T_TEMPLE := 4
const LEGACY_KEEP := 400   # file cũ có <= ngần này decor kiểu cũ: giữ làm chi tiết thêm; nhiều hơn: coi là tự rải, bỏ
const ACCENT := Color(0.22, 0.5, 0.9)
const NONE_ID := "none"
const LEVEL_DIR := "res://map/levels"

var map_id := "map_moi"
var map_name := "Map mới"
var map_theme := "grass"
var wall_id := "forest_oak"
var mw := 60
var mh := 45
var walls := {}              # Vector2i -> true
var gates: Array = []        # [{x, y, to, tg, ...}]
var temple := Vector2i(5, 5)
var decor: Array = []        # [{k, x, y, f, ph, wl?}]   wl = 1: hình của tường (do kiểu tường sinh ra)
var extra := {}              # field khác trong file (bg, kind, ...) giữ nguyên khi lưu
var _loaded_id := ""         # id của file đang mở (đổi id rồi lưu = tạo map MỚI từ bản sao)
var houses_ov: Array = []    # nhà của server (chỉ để làm mốc)
var _decor_sorted: Array = []
var _decor_dirty := true

var cam := Vector2(0, 0)
var zoom := 1.0
var tool := 0
var brush := 1
var show_grid := true
var preview := false
var dirty := false

var _undo: Array = []
var _redo: Array = []
var _stroke: Array = []
var _drag := false
var _drag_btn := 0
var _last_cell := Vector2i(-9999, -9999)
var _rect_a := Vector2i.ZERO
var _pan := false
var _pan_last := Vector2.ZERO
var _space := false
var _mouse := Vector2.ZERO
var _decor_key := ""
var _ground_dirty := true
var _ground_t := 0.0
var wall_mode := 0           # công cụ Tường: 0 cọ liền nét, 1 hình chữ nhật, 2 đổ vùng
var _wall_mode_opt: OptionButton

var _top: PanelContainer
var _side: PanelContainer
var _bar: PanelContainer
var _status: Label
var _tool_btns: Array = []
var _palette: ItemList
var _pal_cat: OptionButton
var _pal_pack: OptionButton
var _pal_keys: Array = []
var _pal_title: Label
var _theme_opt: OptionButton
var _wall_opt: OptionButton
var _brush_spin: SpinBox
var _id_edit: LineEdit
var _new_dlg: ConfirmationDialog
var _nw: SpinBox
var _nh: SpinBox
var _nid: LineEdit
var _nname: LineEdit
var _open_dlg: FileDialog
var _msg_dlg: AcceptDialog
var _gate_dlg: ConfirmationDialog
var _gto: LineEdit
var _gauto: CheckBox
var _nkind: OptionButton
var _nrec0: SpinBox
var _nrec1: SpinBox
var _nhint: Label
var _gtx: SpinBox
var _gty: SpinBox
var _gate_cell := Vector2i.ZERO
var _gate_ref: Dictionary = {}
# hộp thoại "thêm"
var _add_dlg: ConfirmationDialog
var _add_mode := "deco"
var _add_name: LineEdit
var _add_kind: OptionButton
var _add_scale: OptionButton
var _add_files := PackedStringArray()   # ảnh đã chọn
var _add_label: Label
var _add_pick: FileDialog
var _add_rows: Dictionary = {}     # tên hàng -> Control (ẩn/hiện theo chế độ)
# ô nền của riêng bạn (công cụ Lát đường): "path" = đường cuội tự nối có sẵn, id khác = ô nền trong registry.json (reg["grounds"])
var ground_id := "path"
## Decor hiện trong editor = ĐÚNG thuật toán của game (MapArt.gen_decor); file chỉ lưu ô lát + chi tiết bạn thêm (xtree/xprop) + ô bạn xoá (xdel).
var _base_cells := {}                 # ô có decor do GAME sinh ở lần rải gần nhất (cell -> khoá sprite): để biết ô nào bạn đã xoá
var _game_regen_pending := false      # tường vừa đổi: rải lại decor như game khi kết thúc nét vẽ
var _ground_opt: OptionButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_ui()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LEVEL_DIR))
	_fill_pickers()
	_apply_game_decor(false)
	_center_view()
	_refresh_palette()
	_update_status()
	call_deferred("_layout_side")


func _process(delta: float) -> void:
	if _ground_dirty:
		_ground_t += delta
		if _ground_t > 0.3 and not _drag:
			_rebuild_ground()


# ---------------------------------------------------------------- UI
func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _btn(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _lab(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	return l


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 4)
	return f


func _group_box(title: String, ctl: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	if title != "":
		h.add_child(_lab(title))
	for c in ctl:
		h.add_child(c)
	return h


func _picker(title: String, tip: String, on_sel: Callable, on_add: Callable) -> Array:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(on_sel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.add_child(o)
	if on_add.is_valid():   # Callable() rỗng = không có nút "+"
		var b := _btn("+", on_add, tip)
		b.custom_minimum_size.x = 30
		h.add_child(b)
	return [o, h]


# ---- khu chức năng (zone): mỗi khu có tiêu đề + màu riêng; khu đang dùng sáng viền + nút công cụ đang chọn đổi màu
const ZONE_COLORS := {"nen": Color(0.3, 0.6, 1.0), "tuong": Color(0.95, 0.6, 0.25), "deco": Color(0.4, 0.8, 0.45), "cong": Color(0.75, 0.45, 1.0)}
const ZONE_OF_TOOL := ["tuong", "nen", "deco", "cong", "cong"]
const DOCK_W := 276.0
const BAR_BOTTOM := 42.0
var _zones := {}             # id -> {"panel": PanelContainer, "title": Label, "name": String}
var _scroll_vbox: VBoxContainer


func _zone_style(c: Color, active: bool) -> StyleBoxFlat:
	var st := _flat(Color(0.12, 0.14, 0.19, 0.97), c if active else Color(c.r, c.g, c.b, 0.3))
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 6
	st.content_margin_bottom = 8
	return st


func _zone(id: String, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _zone_style(ZONE_COLORS[id], false))
	_scroll_vbox.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", ZONE_COLORS[id])
	v.add_child(t)
	_zones[id] = {"panel": p, "title": t, "name": title}
	return v


func _tool_btn(i: int, label: String, tip := "") -> Button:
	var b := Button.new()
	b.text = "%d  %s" % [i + 1, label]
	b.tooltip_text = tip
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c: Color = ZONE_COLORS[ZONE_OF_TOOL[i]]
	var on := _flat(Color(c.r * 0.55, c.g * 0.55, c.b * 0.55), c)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.pressed.connect(_set_tool.bind(i))
	_tool_btns[i] = b
	return b


func _row(ctrls: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	for c in ctrls:
		h.add_child(c)
	return h


func _build_ui() -> void:
	_tool_btns.resize(TOOLS.size())
	# ---- thanh trên: tệp / hoàn tác / hiển thị
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", _flat(Color(0.1, 0.12, 0.16, 0.95), ACCENT))
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.offset_left = 6
	_top.offset_right = -6
	_top.offset_top = 6
	_top.resized.connect(_layout_side)
	add_child(_top)
	var r1 := _flow()
	_top.add_child(r1)
	r1.add_child(_btn("Map mới", _on_new))
	r1.add_child(_btn("Mở", func(): _open_dlg.popup_centered_ratio(0.6)))
	r1.add_child(_btn("Lưu (Ctrl+S)", _on_save))
	_id_edit = LineEdit.new()
	_id_edit.custom_minimum_size.x = 140
	_id_edit.text = map_id
	_id_edit.tooltip_text = "id map: phải trùng key trong maps.py (vd city, rat, mix_e)"
	_id_edit.text_changed.connect(func(t): map_id = t.strip_edges())
	r1.add_child(_group_box("id", [_id_edit]))
	r1.add_child(VSeparator.new())
	r1.add_child(_btn("Hoàn tác", _do_undo))
	r1.add_child(_btn("Làm lại", _do_redo))
	r1.add_child(VSeparator.new())
	var cg := CheckBox.new()
	cg.text = "Lưới (G)"
	cg.button_pressed = true
	cg.focus_mode = Control.FOCUS_NONE
	cg.toggled.connect(func(v): show_grid = v; queue_redraw())
	r1.add_child(cg)
	var cp := CheckBox.new()
	cp.text = "Xem thử (P)"
	cp.name = "PreviewCheck"
	cp.focus_mode = Control.FOCUS_NONE
	cp.toggled.connect(func(v): preview = v; queue_redraw())
	r1.add_child(cp)
	r1.add_child(_btn("Căn giữa (C)", _center_view, "Đưa map về giữa vùng vẽ và thu phóng vừa khít (phím C hoặc Home)"))

	# ---- thanh trạng thái dưới đáy
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _flat(Color(0.1, 0.12, 0.16, 0.95), ACCENT))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 6
	bar.offset_right = -6
	bar.offset_bottom = -6
	bar.offset_top = -34
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_bar = bar
	_status = Label.new()
	bar.add_child(_status)

	# ---- dock trái: 4 khu (Nền / Tường / Deco / Cổng & Đền)
	_side = PanelContainer.new()
	_side.add_theme_stylebox_override("panel", _flat(Color(0.08, 0.1, 0.13, 0.95), Color(0.25, 0.3, 0.4)))
	_side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_side.offset_left = 6
	_side.offset_right = DOCK_W
	_side.offset_top = 60
	_side.offset_bottom = -BAR_BOTTOM
	add_child(_side)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side.add_child(sc)
	_scroll_vbox = VBoxContainer.new()
	_scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_vbox.add_theme_constant_override("separation", 8)
	sc.add_child(_scroll_vbox)

	# khu NỀN
	var z1 := _zone("nen", "NỀN  (theme)")
	var p1 := _picker("Theme", "", _on_theme_sel, Callable())
	_theme_opt = p1[0]
	z1.add_child(p1[1])
	var pg := _picker("Ô lát", "Thêm ô nền của bạn (ảnh PNG vuông, lặp kín) để lát bằng công cụ Nền", _on_ground_sel, func(): _open_add("ground"))
	_ground_opt = pg[0]
	z1.add_child(pg[1])
	z1.add_child(_tool_btn(T_FLOOR, "Nền / lát đường", "Lát bằng loại chọn ở mục Ô lát (đường cuội tự nối hoặc ô nền của bạn): trái = lát, phải = gỡ. Kéo liền nét, dùng Cỡ cọ như Tường"))

	# khu TƯỜNG
	var z2 := _zone("tuong", "TƯỜNG  (vật cản)")
	z2.add_child(_tool_btn(T_WALL, "Tường", "Trái = vẽ tường, phải = xoá. Kiểu vẽ ở dưới: cọ liền nét / hình chữ nhật (kéo khung rồi thả) / đổ vùng liền kề"))
	_wall_mode_opt = OptionButton.new()
	_wall_mode_opt.focus_mode = Control.FOCUS_NONE
	_wall_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wall_mode_opt.add_item("Cọ (kéo liền nét)")
	_wall_mode_opt.add_item("Hình chữ nhật")
	_wall_mode_opt.add_item("Đổ vùng")
	_wall_mode_opt.item_selected.connect(func(i):
		wall_mode = i
		_set_tool(T_WALL))
	z2.add_child(_row([_lab("Kiểu vẽ"), _wall_mode_opt]))
	_brush_spin = SpinBox.new()
	_brush_spin.min_value = 1
	_brush_spin.max_value = 12
	_brush_spin.value = 1
	_brush_spin.value_changed.connect(func(v): brush = int(v))
	_brush_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z2.add_child(_row([_lab("Cỡ cọ"), _brush_spin]))
	var p3 := _picker("Tường", "", _on_wall_sel, Callable())
	_wall_opt = p3[0]
	z2.add_child(_lab("Kiểu tường"))
	z2.add_child(p3[1])
	z2.add_child(_btn("Viền tường", _add_border, "Thêm tường quanh rìa map"))

	# khu DECO
	var z3 := _zone("deco", "DECO  (trang trí)")
	z3.add_child(_tool_btn(T_DECOR, "Decor", "Trái = đặt vật đang chọn, phải = xoá (kéo để xoá nhiều). Chọn 1 ảnh ở bảng dưới cũng tự chuyển sang công cụ này"))
	z3.add_child(_btn("Làm mới decor", func(): _apply_game_decor(true), "Rải lại cây/vật đúng thuật toán của game (giữ ô lát và chi tiết bạn thêm; các ô bạn đã xoá sẽ hiện lại). Hoàn tác được."))
	_pal_title = _lab("Chọn decor")
	z3.add_child(_pal_title)
	z3.add_child(_btn("+ Thêm ảnh decor", func(): _open_add("deco"), "Thêm cây / vật trang trí của bạn (PNG) vào bảng dưới"))
	_pal_cat = OptionButton.new()
	_pal_cat.focus_mode = Control.FOCUS_NONE
	_pal_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in MapCatalog.palette_cats():
		_pal_cat.add_item(String(c[1]))
	_pal_cat.item_selected.connect(func(_i): _refresh_palette())
	_pal_cat.select(1)   # mặc định hiện nhóm "Cây" (đỡ nặng hơn "Tất cả")
	_pal_pack = OptionButton.new()
	_pal_pack.focus_mode = Control.FOCUS_NONE
	_pal_pack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for pk in MapCatalog.palette_packs():
		_pal_pack.add_item(String(pk[1]))
	_pal_pack.item_selected.connect(func(_i): _refresh_palette())
	z3.add_child(_row([_lab("Loại"), _pal_cat, _lab("Gói"), _pal_pack]))
	_palette = ItemList.new()
	_palette.custom_minimum_size = Vector2(0, 250)
	_palette.max_columns = 4
	_palette.fixed_icon_size = Vector2i(40, 40)
	_palette.icon_mode = ItemList.ICON_MODE_TOP
	_palette.same_column_width = true
	_palette.item_selected.connect(func(i):
		_decor_key = _pal_keys[i]
		_set_tool(T_DECOR))
	z3.add_child(_palette)

	# khu CỔNG & ĐỀN
	var z4 := _zone("cong", "CỔNG & ĐỀN")
	z4.add_child(_tool_btn(T_GATE, "Cổng", "Trái vào ô trống = tạo cổng (hỏi map đích); trái vào cổng = sửa; phải = xoá"))
	z4.add_child(_tool_btn(T_TEMPLE, "Đền hồi sinh", "Trái = đặt đền (1 ô)"))
	var hint := _lab("Cổng: bấm ô để đặt/sửa.\nĐền: bấm ô để đặt.")
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
	z4.add_child(hint)

	_scroll_vbox.move_child(_zones["cong"]["panel"], 2)   # Cổng & Đền (ngắn) lên trước Deco (dài) để khỏi phải cuộn
	_build_dialogs()
	_refresh_active()


func _layout_side() -> void:
	if _side != null and _top != null:
		_side.offset_top = _top.position.y + _top.size.y + 6


## Điểm giữa vùng vẽ (bên phải dock, dưới thanh trên, trên thanh trạng thái)
func _view_center() -> Vector2:
	var top_h := (_top.position.y + _top.size.y + 6.0) if _top != null else 60.0
	var x0 := DOCK_W + 6.0
	return Vector2(x0 + (size.x - x0) * 0.5, top_h + (size.y - top_h - BAR_BOTTOM) * 0.5)


## Khu của công cụ đang chọn: viền sáng + tiêu đề có chấm; khu khác mờ. Nút công cụ đang chọn đã tô màu theo khu (toggle).
func _refresh_active() -> void:
	var act: String = ZONE_OF_TOOL[tool]
	for id in _zones.keys():
		var z: Dictionary = _zones[id]
		(z["panel"] as PanelContainer).add_theme_stylebox_override("panel", _zone_style(ZONE_COLORS[id], id == act))
		(z["title"] as Label).text = ("● " if id == act else "") + String(z["name"])


func _build_dialogs() -> void:
	_new_dlg = ConfirmationDialog.new()
	_new_dlg.title = "Map mới"
	var g := GridContainer.new()
	g.columns = 2
	_new_dlg.add_child(g)
	g.add_child(_lab("id"))
	_nid = LineEdit.new()
	_nid.text = "map_moi"
	g.add_child(_nid)
	g.add_child(_lab("Tên"))
	_nname = LineEdit.new()
	_nname.text = "Map mới"
	g.add_child(_nname)
	g.add_child(_lab("Rộng"))
	_nw = SpinBox.new()
	_nw.min_value = 8
	_nw.max_value = 1000
	_nw.value = 80
	g.add_child(_nw)
	g.add_child(_lab("Cao"))
	_nh = SpinBox.new()
	_nh.min_value = 8
	_nh.max_value = 1000
	_nh.value = 60
	g.add_child(_nh)
	g.add_child(_lab("Loại"))
	_nkind = OptionButton.new()
	_nkind.add_item("Map săn (hunt)")
	_nkind.add_item("Thành phố (city, vùng an toàn)")
	_nkind.item_selected.connect(func(i):
		if i == 1:
			_nw.value = 64
			_nh.value = 64
		_nhint.text = "Thành phố nên 64x64, đền ở (32,32): NPC và nhà dùng mẫu chung của các thành phố." if i == 1 else "Quái: khai báo trong custom_spawns.json.")
	g.add_child(_nkind)
	g.add_child(_lab("Level gợi ý"))
	var rr := HBoxContainer.new()
	_nrec0 = SpinBox.new()
	_nrec0.min_value = 1
	_nrec0.max_value = 999
	_nrec0.value = 1
	_nrec1 = SpinBox.new()
	_nrec1.min_value = 1
	_nrec1.max_value = 999
	_nrec1.value = 20
	rr.add_child(_nrec0)
	rr.add_child(_lab("đến"))
	rr.add_child(_nrec1)
	g.add_child(rr)
	g.add_child(_lab(""))
	_nhint = _lab("Quái: khai báo trong custom_spawns.json.")
	g.add_child(_nhint)
	_new_dlg.confirmed.connect(_create_new)
	add_child(_new_dlg)

	_open_dlg = FileDialog.new()
	_open_dlg.access = FileDialog.ACCESS_RESOURCES
	_open_dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_dlg.current_dir = LEVEL_DIR
	_open_dlg.filters = PackedStringArray(["*.json ; Map JSON"])
	_open_dlg.file_selected.connect(_load_file)
	add_child(_open_dlg)

	_msg_dlg = AcceptDialog.new()
	add_child(_msg_dlg)

	_gate_dlg = ConfirmationDialog.new()
	_gate_dlg.title = "Cổng dịch chuyển"
	var gg := GridContainer.new()
	gg.columns = 2
	var gv := VBoxContainer.new()
	_gate_dlg.add_child(gv)
	gv.add_child(gg)
	gg.add_child(_lab("Tới map (id)"))
	_gto = LineEdit.new()
	_gto.custom_minimum_size.x = 160
	gg.add_child(_gto)
	gg.add_child(_lab("Ô đến x"))
	_gtx = SpinBox.new()
	_gtx.max_value = 1000
	gg.add_child(_gtx)
	gg.add_child(_lab("Ô đến y"))
	_gty = SpinBox.new()
	_gty.max_value = 1000
	gg.add_child(_gty)
	_gauto = CheckBox.new()
	_gauto.text = "Tự tính ô đến (theo cổng quay về của map đích)"
	_gauto.focus_mode = Control.FOCUS_NONE
	_gauto.toggled.connect(func(v): _gtx.editable = not v; _gty.editable = not v)
	gv.add_child(_gauto)
	_gate_dlg.confirmed.connect(_gate_ok)
	add_child(_gate_dlg)

	# --- hộp thoại thêm ảnh (decor / ô nền)
	_add_dlg = ConfirmationDialog.new()
	_add_dlg.min_size = Vector2i(460, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_add_dlg.add_child(v)
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 6)
	v.add_child(gr)
	gr.add_child(_lab("Tên"))
	_add_name = LineEdit.new()
	_add_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.add_child(_add_name)
	_add_rows["kind_l"] = _lab("Loại")
	gr.add_child(_add_rows["kind_l"])
	_add_kind = OptionButton.new()
	_add_kind.focus_mode = Control.FOCUS_NONE
	gr.add_child(_add_kind)
	_add_rows["scale_l"] = _lab("Phóng ảnh")
	gr.add_child(_add_rows["scale_l"])
	_add_scale = OptionButton.new()
	_add_scale.focus_mode = Control.FOCUS_NONE
	for sc in ["x1 (giữ nguyên px)", "x2 (pixel art 16px)", "x3", "x4"]:
		_add_scale.add_item(sc)
	_add_scale.select(1)
	gr.add_child(_add_scale)
	gr.add_child(_lab("Ảnh PNG (chọn nhiều)"))
	var hb := HBoxContainer.new()
	hb.add_child(_btn("Chọn…", _pick_files))
	_add_label = Label.new()
	_add_label.text = "(chưa chọn)"
	_add_label.clip_text = true
	_add_label.custom_minimum_size.x = 220
	hb.add_child(_add_label)
	gr.add_child(hb)
	var hint := Label.new()
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size.x = 440
	hint.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))
	v.add_child(hint)
	_add_dlg.confirmed.connect(_add_ok)
	add_child(_add_dlg)
	_add_pick = FileDialog.new()
	_add_pick.access = FileDialog.ACCESS_FILESYSTEM
	_add_pick.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_add_pick.filters = PackedStringArray(["*.png ; Ảnh PNG"])
	_add_pick.title = "Chọn ảnh PNG"
	_add_pick.files_selected.connect(_on_files_picked)
	_add_pick.file_selected.connect(func(p): _on_files_picked(PackedStringArray([p])))
	add_child(_add_pick)


# ---------------------------------------------------------------- danh sách chọn (theme / ô lát / kiểu tường)
func _fill_opt(o: OptionButton, entries: Array, sel: String, none_item := false) -> void:
	o.clear()
	var idx_sel := -1
	if none_item:
		o.add_item("Theo theme (mặc định)")
		o.set_item_metadata(0, NONE_ID)
		if sel == NONE_ID:
			idx_sel = 0
	for g in MapCatalog.grouped(entries):
		o.add_separator(String(g["group"]))
		for e in g["items"]:
			o.add_item(String(e["name"]))
			var i := o.item_count - 1
			o.set_item_metadata(i, e["id"])
			if e["id"] == sel:
				idx_sel = i
	if idx_sel >= 0:
		o.select(idx_sel)


func _theme_entries() -> Array:
	var e := MapCatalog.themes()
	var found := false
	for t in e:
		if t["id"] == map_theme:
			found = true
	if not found:
		e.append({"id": map_theme, "name": map_theme + " (ngoài danh mục)", "group": "Khác"})
	return e


func _fill_pickers() -> void:
	_fill_opt(_theme_opt, _theme_entries(), map_theme)
	_fill_opt(_wall_opt, MapCatalog.wall_styles(), wall_id, true)
	_fill_opt(_ground_opt, _ground_entries(), ground_id)


## Danh sách ô nền cho mục "Ô lát": đường cuội có sẵn + ô nền tự thêm (registry.json -> grounds).
func _ground_entries() -> Array:
	var e: Array = [{"id": "path", "name": "Đường cuội (tự nối)", "group": "Có sẵn"}]
	for g in _custom_grounds():
		e.append({"id": str(g["id"]), "name": str(g["name"]), "group": str(g.get("group", "Tự thêm"))})
	return e


func _custom_grounds() -> Array:
	var reg: Dictionary = MapCustom.reg()
	var a = reg.get("grounds", [])
	return a if a is Array else []


## Khoá ảnh của ô nền `id` ("" nếu là đường cuội hoặc không tìm thấy).
func _ground_key(id: String) -> String:
	for g in _custom_grounds():
		if str(g["id"]) == id:
			return str(g.get("key", ""))
	return ""


func _on_ground_sel(i: int) -> void:
	ground_id = str(_ground_opt.get_item_metadata(i))
	if tool != T_FLOOR:
		_set_tool(T_FLOOR)


func _on_theme_sel(i: int) -> void:
	map_theme = str(_theme_opt.get_item_metadata(i))
	_ground_dirty = true
	_ground_t = 0.0
	dirty = true
	queue_redraw()
	_update_status()


## Kit tường nổi đang chọn ở "Kiểu tường" ("" nếu là kiểu tường decor cũ / không vẽ).
func _wall_kit() -> String:
	return wall_id.substr(4) if wall_id.begins_with("kit_") else ""


func _on_wall_sel(i: int) -> void:
	wall_id = str(_wall_opt.get_item_metadata(i))
	dirty = true
	_apply_game_decor(true)   # kiểu tường đổi -> decor quanh tường rải lại như game


func _set_tool(i: int) -> void:
	tool = i
	for k in _tool_btns.size():
		(_tool_btns[k] as Button).button_pressed = k == i
	_refresh_active()
	_update_status()
	queue_redraw()


func _refresh_palette() -> void:
	_palette.clear()
	_pal_keys.clear()
	var cat := String(MapCatalog.palette_cats()[maxi(_pal_cat.selected, 0)][0])
	var pack := String(MapCatalog.palette_packs()[maxi(_pal_pack.selected, 0)][0])
	for k in MapCatalog.palette_keys(cat, pack):   # quét thẳng từ ảnh có sẵn + ảnh tự thêm
		_pal_keys.append(k)
		_palette.add_item("", MapArt.tex(String(k)))
		_palette.set_item_tooltip(_palette.item_count - 1, String(k))
	if _decor_key == "" or not (_decor_key in _pal_keys):
		_decor_key = _pal_keys[0] if not _pal_keys.is_empty() else ""


func _msg(t: String) -> void:
	_msg_dlg.dialog_text = t
	_msg_dlg.popup_centered()


# ---------------------------------------------------------------- toạ độ
func _to_world(p: Vector2) -> Vector2:
	return (p - _view_center()) / zoom + cam


func _to_cell(p: Vector2) -> Vector2i:
	var w := _to_world(p)
	return Vector2i(int(floor(w.x / TILE)), int(floor(w.y / TILE)))


func _in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < mw and c.y < mh


func _center_view() -> void:
	cam = Vector2(mw, mh) * TILE * 0.5
	var avail := Vector2(size.x - DOCK_W - 12.0, size.y - 110.0)
	zoom = clampf(minf(avail.x / (mw * TILE + 100.0), avail.y / (mh * TILE + 100.0)), 0.15, 2.0)
	queue_redraw()


func _update_status() -> void:
	var c := _to_cell(_mouse)
	var st := "tường" if walls.has(c) else "trống"
	_status.text = "%s%s  |  Công cụ: %s  |  %dx%d  |  ô (%d,%d) %s  |  zoom %d%%  |  tường %d · cổng %d · decor %d" % [
		"* " if dirty else "", map_id, TOOLS[tool], mw, mh, c.x, c.y, st, int(zoom * 100), walls.size(), gates.size(), decor.size()]


# ---------------------------------------------------------------- vẽ
func _rebuild_ground() -> void:
	_ground_dirty = false
	_ground_t = 0.0
	var _thd := MapArt.theme_def(map_theme)
	if _thd.has("cave"):
		var cv: Array = []
		for g in gates:
			cv.append(Vector2i(int(g["x"]), int(g["y"])))
		MapArtCave.build_ground(map_id, map_theme, mw, mh, walls, cv, temple)
		MapArtCave._active = map_id
	elif _thd.get("pc", false):
		var gv: Array = []
		for g in gates:
			gv.append(Vector2i(int(g["x"]), int(g["y"])))
		MapArtPC.build_ground(map_id, mw, mh, walls, gv, temple)
		MapArtPC._active = map_id
	queue_redraw()


func _draw() -> void:
	MapArt.wall_kit = _wall_kit()   # tường nổi: MapArt.draw_ground vẽ nền theme + tường kit
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.08))
	var tl := _to_world(Vector2.ZERO)
	var br := _to_world(size)
	var vr := Rect2i(int(floor(tl.x / TILE)) - 1, int(floor(tl.y / TILE)) - 1,
		int(ceil((br.x - tl.x) / TILE)) + 3, int(ceil((br.y - tl.y) / TILE)) + 3)
	draw_set_transform(_view_center() - cam * zoom, 0.0, Vector2(zoom, zoom))
	var th := MapArt.theme_def(map_theme)
	MapArt.draw_ground(self, vr, Vector2.ZERO, TILE, mw, mh, walls, th, 0.0)
	if _decor_dirty:
		_decor_sorted = decor.duplicate()
		_decor_sorted.sort_custom(func(a, b): return int(a["y"]) < int(b["y"]) or (int(a["y"]) == int(b["y"]) and int(a["x"]) < int(b["x"])))
		_decor_dirty = false
	var tint: Color = th["prop_tint"]
	for pass_i in 2:   # như game: vật (prop) vẽ trước, cây vẽ sau
		for d in _decor_sorted:
			if (str(d["k"]) == "tree") != (pass_i == 1):
				continue
			var x := int(d["x"])
			var y := int(d["y"])
			if x < vr.position.x - 4 or x > vr.end.x + 4 or y < vr.position.y - 2 or y > vr.end.y + 8:
				continue
			MapArt.draw_sprite(self, String(d["f"]), Vector2(x, y) * TILE, TILE, tint)
	if not preview:
		_draw_overlay(vr)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_overlay(vr: Rect2i) -> void:
	var lc := Color(1, 1, 1, 0.13)
	var x0 := maxi(vr.position.x, 0)
	var x1 := mini(vr.end.x, mw)
	var y0 := maxi(vr.position.y, 0)
	var y1 := mini(vr.end.y, mh)
	if show_grid and zoom >= 0.5:
		for x in range(x0, x1 + 1):
			draw_line(Vector2(x, y0) * TILE, Vector2(x, y1) * TILE, lc, 1.0 / zoom)
		for y in range(y0, y1 + 1):
			draw_line(Vector2(x0, y) * TILE, Vector2(x1, y) * TILE, lc, 1.0 / zoom)
	draw_rect(Rect2(Vector2.ZERO, Vector2(mw, mh) * TILE), ACCENT, false, 3.0 / zoom)
	var font := ThemeDB.fallback_font
	for hs in _houses_view():
		var rc: Array = hs["rect"]
		var hr := Rect2(Vector2(int(rc[0]), int(rc[1])) * TILE, Vector2(int(rc[2]) - int(rc[0]) + 1, int(rc[3]) - int(rc[1]) + 1) * TILE)
		draw_rect(hr, Color(1.0, 0.55, 0.15, 0.22))
		draw_rect(hr, Color(1.0, 0.6, 0.2, 0.9), false, 2.0 / zoom)
		var dr: Array = hs["door"]
		draw_rect(Rect2(Vector2(int(dr[0]), int(dr[1])) * TILE, Vector2(TILE, TILE)), Color(1.0, 0.9, 0.3, 0.8))
	if _is_city():
		for n in _template().get("npcs", []):
			var nr := Rect2(Vector2(int(n["x"]), int(n["y"])) * TILE, Vector2(TILE, TILE))
			draw_rect(nr, Color(0.3, 0.9, 0.9, 0.35))
			draw_rect(nr, Color(0.4, 1.0, 1.0), false, 2.0 / zoom)
			draw_string(font, nr.position + Vector2(2, -3), str(n["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13.0 / zoom), Color(0.7, 1, 1))
	for g in gates:
		var r := Rect2(Vector2(int(g["x"]), int(g["y"])) * TILE, Vector2(TILE, TILE))
		draw_rect(r, Color(0.7, 0.3, 1.0, 0.45))
		draw_rect(r, Color(0.85, 0.55, 1.0), false, 2.0 / zoom)
		draw_string(font, r.position + Vector2(2, -3), str(g.get("to", "?")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14.0 / zoom), Color(1, 0.9, 1))
	var tr := Rect2(Vector2(temple) * TILE, Vector2(TILE, TILE))
	draw_rect(tr, Color(1.0, 0.85, 0.2, 0.45))
	draw_rect(tr, Color(1.0, 0.9, 0.4), false, 2.0 / zoom)
	# xem trước thao tác
	var c := _to_cell(_mouse)
	if _drag and tool == T_WALL and wall_mode == 1:
		var a := Vector2i(mini(_rect_a.x, c.x), mini(_rect_a.y, c.y))
		var b := Vector2i(maxi(_rect_a.x, c.x), maxi(_rect_a.y, c.y))
		draw_rect(Rect2(Vector2(a) * TILE, Vector2(b - a + Vector2i.ONE) * TILE), Color(1, 1, 1, 0.2))
		draw_rect(Rect2(Vector2(a) * TILE, Vector2(b - a + Vector2i.ONE) * TILE), Color(1, 1, 1, 0.9), false, 2.0 / zoom)
	elif (tool == T_WALL and wall_mode == 0) or tool == T_FLOOR:
		var o := Vector2i(brush / 2, brush / 2)
		draw_rect(Rect2(Vector2(c - o) * TILE, Vector2(brush, brush) * TILE), Color(1, 1, 1, 0.9), false, 2.0 / zoom)
	elif tool == T_DECOR and _decor_key != "" and _in_map(c):
		MapArt.draw_sprite(self, _decor_key, Vector2(c) * TILE, TILE, Color(1, 1, 1, 0.65))
	else:
		draw_rect(Rect2(Vector2(c) * TILE, Vector2(TILE, TILE)), Color(1, 1, 1, 0.9), false, 2.0 / zoom)


# ---------------------------------------------------------------- nhập liệu
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and _over_ui(e.position):
		return   # cuộn/bấm trên dock, thanh trên, thanh dưới: không được thành zoom/vẽ trên map
	if e is InputEventMouseMotion:
		_mouse = e.position
		if _pan:
			cam -= (e.position - _pan_last) / zoom
			_pan_last = e.position
		elif _drag:
			_stroke_move(_to_cell(e.position))
		_update_status()
		queue_redraw()
	elif e is InputEventMouseButton:
		_mouse = e.position
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				var before := _to_world(e.position)
				zoom = clampf(zoom * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.15, 4.0)
				cam += before - _to_world(e.position)
				queue_redraw()
			return
		if e.button_index == MOUSE_BUTTON_MIDDLE or (e.button_index == MOUSE_BUTTON_LEFT and _space):
			_pan = e.pressed
			_pan_last = e.position
			return
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			if e.pressed:
				_drag = true
				_drag_btn = e.button_index
				_stroke_begin(_to_cell(e.position))
			elif _drag and e.button_index == _drag_btn:
				_stroke_end(_to_cell(e.position))
				_drag = false
			queue_redraw()


## Điểm p (toạ độ editor) đang nằm trên panel giao diện (dock trái, thanh trên, thanh trạng thái)?
func _over_ui(p: Vector2) -> bool:
	for c in [_top, _side, _bar]:
		if c != null and c.visible and c.get_global_rect().has_point(p + global_position):
			return true
	return false


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey):
		return
	if e.keycode == KEY_SPACE:
		_space = e.pressed
		return
	if not e.pressed:
		return
	if e.ctrl_pressed:
		if e.keycode == KEY_Z:
			if e.shift_pressed:
				_do_redo()
			else:
				_do_undo()
		elif e.keycode == KEY_Y:
			_do_redo()
		elif e.keycode == KEY_S:
			_on_save()
		return
	if e.keycode >= KEY_1 and e.keycode <= KEY_5:
		_set_tool(e.keycode - KEY_1)
	elif e.keycode == KEY_C or e.keycode == KEY_HOME:
		_center_view()
	elif e.keycode == KEY_G:
		show_grid = not show_grid
		queue_redraw()
	elif e.keycode == KEY_P:
		preview = not preview
		(find_child("PreviewCheck", true, false) as CheckBox).set_pressed_no_signal(preview)
		queue_redraw()


func _stroke_begin(c: Vector2i) -> void:
	_stroke = []
	_last_cell = c
	var add := _drag_btn == MOUSE_BUTTON_LEFT
	match tool:
		T_WALL:
			match wall_mode:
				0:
					_paint_brush(c, add)
				1:
					_rect_a = c
				2:
					_flood(c, add)
		T_FLOOR:
			_paint_floor(c, add)
		T_DECOR:
			if add:
				_decor_add(c)
			else:
				_decor_del(c)
		T_GATE:
			_gate_at(c, add)
		T_TEMPLE:
			if add and _in_map(c):
				_stroke.append({"t": "tp", "old": temple, "new": c})
				temple = c
				_ground_dirty = true
				_ground_t = 0.0


func _stroke_move(c: Vector2i) -> void:
	if c == _last_cell:
		return
	var add := _drag_btn == MOUSE_BUTTON_LEFT
	if tool == T_WALL and wall_mode == 0:
		for p in _line(_last_cell, c):
			_paint_brush(p, add)
	elif tool == T_FLOOR:
		for p in _line(_last_cell, c):
			_paint_floor(p, add)
	elif tool == T_DECOR and not add:
		_decor_del(c)   # kéo chuột phải = xoá liên tục
	_last_cell = c


func _stroke_end(c: Vector2i) -> void:
	if tool == T_WALL and wall_mode == 1:
		var add := _drag_btn == MOUSE_BUTTON_LEFT
		var a := Vector2i(mini(_rect_a.x, c.x), mini(_rect_a.y, c.y))
		var b := Vector2i(maxi(_rect_a.x, c.x), maxi(_rect_a.y, c.y))
		for y in range(maxi(a.y, 0), mini(b.y, mh - 1) + 1):
			for x in range(maxi(a.x, 0), mini(b.x, mw - 1) + 1):
				_set_wall(Vector2i(x, y), add)
	_commit_stroke()


func _commit_stroke() -> void:
	if _game_regen_pending:
		_game_regen_pending = false
		var old_d := decor.duplicate()
		_apply_game_decor(false)
		_stroke.append({"t": "dall", "old": old_d, "new": decor.duplicate()})
	if not _stroke.is_empty():
		_undo.append(_stroke)
		if _undo.size() > 200:
			_undo.pop_front()
		_redo.clear()
		dirty = true
	_stroke = []
	_update_status()


func _line(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(n + 1):
		var t := 0.0 if n == 0 else float(i) / float(n)
		out.append(Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t))))
	return out


# ---------------------------------------------------------------- thao tác (đều ghi vào _stroke để hoàn tác)
func _paint_brush(c: Vector2i, add: bool) -> void:
	var o := brush / 2
	for dy in range(brush):
		for dx in range(brush):
			_set_wall(Vector2i(c.x - o + dx, c.y - o + dy), add)


func _set_wall(c: Vector2i, add: bool) -> void:
	if not _in_map(c) or walls.has(c) == add:
		return
	_stroke.append({"t": "w", "c": c, "old": not add, "new": add})
	if add:
		walls[c] = true
		if MapFloor.cells.has(c):   # tường đè lên ô lát: gỡ ô lát (hoàn tác được)
			_stroke.append({"t": "fl", "c": c, "old": MapFloor.cells[c], "new": ""})
			MapFloor.cells.erase(c)
			MapFloor.touch()
	else:
		walls.erase(c)
	_game_regen_pending = true   # tường đổi: hết nét vẽ thì rải lại decor như game (_commit_stroke)
	_ground_dirty = true
	_ground_t = 0.0


func _flood(c: Vector2i, add: bool) -> void:
	if not _in_map(c) or walls.has(c) == add:
		return
	var src := walls.has(c)
	var stack: Array = [c]
	var seen := {c: true}
	var guard := 0
	while not stack.is_empty() and guard < 400000:
		guard += 1
		var p: Vector2i = stack.pop_back()
		_set_wall(p, add)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if _in_map(q) and not seen.has(q) and walls.has(q) == src:
				seen[q] = true
				stack.append(q)


func _gate_at(c: Vector2i, add: bool) -> void:
	for i in gates.size():
		if int(gates[i]["x"]) == c.x and int(gates[i]["y"]) == c.y:
			if add:
				_gate_open(c, gates[i])
			else:
				_stroke.append({"t": "gd", "g": gates[i], "i": i})
				gates.remove_at(i)
				_ground_dirty = true
			return
	if add and _in_map(c):
		_gate_open(c, {})


func _gate_open(c: Vector2i, g: Dictionary) -> void:
	_gate_cell = c
	_gate_ref = g
	_gto.text = str(g.get("to", ""))
	var tg: Array = g.get("tg", [1, 1])
	_gtx.value = int(tg[0])
	_gty.value = int(tg[1])
	_gauto.button_pressed = not g.has("tg")   # cổng mới / cổng không ghi tg: để server tự tính
	_gtx.editable = not _gauto.button_pressed
	_gty.editable = not _gauto.button_pressed
	_drag = false
	_gate_dlg.popup_centered()


func _gate_ok() -> void:
	var to := _gto.text.strip_edges()
	if to == "":
		_msg("Cổng cần id map đích (vd rat, mix_e).")
		return
	if _gate_ref.is_empty():
		var g := {"x": _gate_cell.x, "y": _gate_cell.y, "to": to}
		if not _gauto.button_pressed:
			g["tg"] = [int(_gtx.value), int(_gty.value)]
		gates.append(g)
		_undo.append([{"t": "ga", "g": g}])
		_redo.clear()
	else:
		_gate_ref["to"] = to
		if _gauto.button_pressed:
			_gate_ref.erase("tg")
		else:
			_gate_ref["tg"] = [int(_gtx.value), int(_gty.value)]
	_ground_dirty = true
	_ground_t = 0.0
	dirty = true
	queue_redraw()
	_update_status()


## Decor đúng như GAME: MapArt.gen_decor (cùng tham số WorldView.set_map) rồi lọc nhà như WorldView.set_houses (trong nhà + đường cuội cũ trước cửa).
func _game_decor() -> Array:
	MapArt.wall_kit = _wall_kit()
	if mw <= 4 or mh <= 4:
		return []
	var gv: Array = []
	for g in gates:
		gv.append(Vector2i(int(g["x"]), int(g["y"])))
	var base: Array = MapArt.gen_decor(map_id, mw, mh, walls, gv, temple, map_theme)
	var hs: Array = _houses_view()
	var out: Array = []
	for d in base:
		var c := Vector2i(int(d["x"]), int(d["y"]))
		if not hs.is_empty():
			var inside := false
			for h in hs:
				var rc: Array = h.get("rect", [])
				if rc.size() >= 4 and c.x >= int(rc[0]) and c.x <= int(rc[2]) and c.y >= int(rc[1]) and c.y <= int(rc[3]):
					inside = true
					break
			if inside or MapArtPC.in_apron(hs, c):
				continue
		var e: Dictionary = d.duplicate()
		e["gen"] = 1
		out.append(e)
	return out


## Rải decor như game: bỏ mọi decor tự sinh cũ, giữ ô lát + chi tiết bạn thêm (ex), thêm decor game sinh (trừ ô trong `dels` và ô đã lát).
func _apply_game_decor(record: bool, dels: Dictionary = {}) -> void:
	var old := decor.duplicate()
	var keep: Array = []
	for d in decor:   # giữ chi tiết bạn thêm (ex), bỏ decor game tự sinh cũ
		if int(d.get("ex", 0)) == 1 and not walls.has(Vector2i(int(d["x"]), int(d["y"]))):
			keep.append(d)
	_base_cells = {}
	var gen: Array = []
	for d in _game_decor():
		var c := Vector2i(int(d["x"]), int(d["y"]))
		if MapFloor.cells.has(c):
			continue
		_base_cells[c] = str(d["f"])
		if dels.has(c):
			continue
		gen.append(d)
	decor = gen + keep
	_decor_dirty = true
	if record:
		_undo.append([{"t": "dall", "old": old, "new": decor.duplicate()}])
		_redo.clear()
		dirty = true
	queue_redraw()
	_update_status()


func _decor_add(c: Vector2i) -> void:
	if _decor_key == "" or not _in_map(c):
		return
	var is_tree: bool = MapCatalog.is_tree(_decor_key)
	var d := {"k": "tree" if is_tree else "prop", "x": c.x, "y": c.y, "f": _decor_key, "ph": randi() % 8, "ex": 1}   # ex = chi tiết do bạn thêm (được lưu ở chế độ gọn)
	decor.append(d)
	_decor_dirty = true
	_stroke.append({"t": "da", "d": d})


## Công cụ Nền: sửa thẳng lớp nền MapFloor.cells (ô -> loại lát). Cuội ("cobble") tự nối viền; loại khác = khoá sprite ô nền của bạn.
func _floor_type() -> String:
	var gk := _ground_key(ground_id) if ground_id != "path" else ""
	return gk if gk != "" else MapFloor.COBBLE


func _paint_floor(c: Vector2i, add: bool) -> void:
	var o := brush / 2
	for dy in range(brush):
		for dx in range(brush):
			_set_floor(Vector2i(c.x - o + dx, c.y - o + dy), add)


func _set_floor(c: Vector2i, add: bool) -> void:
	if not _in_map(c):
		return
	var old: String = MapFloor.cells.get(c, "")
	var t := ""
	if add:
		if walls.has(c):
			return
		t = _floor_type()
	if old == t:
		return
	_stroke.append({"t": "fl", "c": c, "old": old, "new": t})
	if t == "":
		MapFloor.cells.erase(c)
	else:
		MapFloor.cells[c] = t
		for j in range(decor.size() - 1, -1, -1):   # lát lên cây/vật game sinh thì gỡ chúng (game cũng bỏ chúng trên ô lát)
			var o2: Dictionary = decor[j]
			if int(o2.get("gen", 0)) == 1 and int(o2["x"]) == c.x and int(o2["y"]) == c.y:
				_stroke.append({"t": "dr", "d": o2})
				decor.remove_at(j)
				_decor_dirty = true
	MapFloor.touch()


func _decor_del(c: Vector2i) -> void:
	var best := -1
	var bd := 99999
	for i in decor.size():
		var dd := absi(int(decor[i]["x"]) - c.x) + absi(int(decor[i]["y"]) - c.y)
		if dd <= 1 and dd < bd:
			bd = dd
			best = i
	if best >= 0:
		_stroke.append({"t": "dr", "d": decor[best]})
		decor.remove_at(best)
		_decor_dirty = true


func _apply(o: Dictionary, undo: bool) -> void:
	match o["t"]:
		"w":
			var v: bool = o["old"] if undo else o["new"]
			if v:
				walls[o["c"]] = true
			else:
				walls.erase(o["c"])
		"tp":
			temple = o["old"] if undo else o["new"]
		"ga":
			if undo:
				gates.erase(o["g"])
			else:
				gates.append(o["g"])
		"gd":
			if undo:
				gates.insert(mini(int(o["i"]), gates.size()), o["g"])
			else:
				gates.erase(o["g"])
		"da":
			if undo:
				decor.erase(o["d"])
			else:
				decor.append(o["d"])
			_decor_dirty = true
		"dr":
			if undo:
				decor.append(o["d"])
			else:
				decor.erase(o["d"])
			_decor_dirty = true
		"dall":
			decor = (o["old"] if undo else o["new"]).duplicate()
			_decor_dirty = true
		"fl":
			var v: String = o["old"] if undo else o["new"]
			if v == "":
				MapFloor.cells.erase(o["c"])
			else:
				MapFloor.cells[o["c"]] = v
			MapFloor.touch()


func _do_undo() -> void:
	if _undo.is_empty():
		return
	var s: Array = _undo.pop_back()
	for i in range(s.size() - 1, -1, -1):
		_apply(s[i], true)
	_redo.append(s)
	dirty = true
	_ground_dirty = true
	_update_status()
	queue_redraw()


func _do_redo() -> void:
	if _redo.is_empty():
		return
	var s: Array = _redo.pop_back()
	for o in s:
		_apply(o, false)
	_undo.append(s)
	dirty = true
	_ground_dirty = true
	_update_status()
	queue_redraw()


const TEMPLATE_PATH := "res://map/data/city_template.json"
static var _tpl := {}


func _is_city() -> bool:
	return str(extra.get("kind", "")) == "city"


## Mẫu chung của thành phố (NPC + nhà cố định của server): chỉ để chừa chỗ, KHÔNG lưu vào file level.
func _template() -> Dictionary:
	if _tpl.is_empty() and FileAccess.file_exists(TEMPLATE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE_PATH))
		if d is Dictionary:
			_tpl = d
	return _tpl


func _houses_view() -> Array:
	if not houses_ov.is_empty():
		return houses_ov
	if _is_city():
		return _template().get("houses", [])
	return []


func _add_border() -> void:
	_stroke = []
	for x in range(mw):
		_set_wall(Vector2i(x, 0), true)
		_set_wall(Vector2i(x, mh - 1), true)
	for y in range(mh):
		_set_wall(Vector2i(0, y), true)
		_set_wall(Vector2i(mw - 1, y), true)
	_commit_stroke()
	queue_redraw()


# ---------------------------------------------------------------- thêm ảnh của riêng bạn (decor / ô nền)
func _open_add(mode: String) -> void:
	_add_mode = mode
	_add_files = PackedStringArray()
	_add_label.text = "(chưa chọn)"
	_add_name.text = ""
	_add_kind.clear()
	var hint := ""
	if mode == "deco":
		_add_dlg.title = "Thêm decor (cây / vật trang trí)"
		_add_kind.add_item("Vật nhỏ (bụi, hoa, đá…)")
		_add_kind.add_item("Cây (mờ khi nhân vật đứng sau)")
		hint = "Chọn 1 hoặc nhiều ảnh PNG nền trong suốt. Ảnh được cắt sát viền, gốc = giữa đáy. Pixel art 16px nên phóng x2. Ảnh xuất hiện trong bảng decor, gói \"Của bạn\"."
	else:
		_add_dlg.title = "Thêm ô nền (để lát bằng công cụ Nền)"
		hint = "Chọn 1 hoặc nhiều ảnh PNG VUÔNG, lặp kín (mỗi ảnh = 1 loại ô nền, co về đúng 1 ô). Chọn nhiều ảnh thì mỗi ảnh thành một ô nền riêng, tên = Tên + số thứ tự. Thêm xong tự chọn ở mục Ô lát."
	(_add_dlg.find_child("Hint", true, false) as Label).text = hint + "\nẢnh lưu vào res://map/assets/custom/ cùng sổ đăng ký registry.json (nhớ chép cả hai vào bản client)."
	for k in ["kind_l", "scale_l"]:
		(_add_rows[k] as Control).visible = mode == "deco"
	_add_kind.visible = mode == "deco"
	_add_scale.visible = mode == "deco"
	_add_dlg.popup_centered()


func _pick_files() -> void:
	_add_pick.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_add_pick.popup_centered_ratio(0.6)


func _on_files_picked(paths: PackedStringArray) -> void:
	_add_files = paths
	var names: Array = []
	for p in paths:
		names.append(p.get_file())
	_add_label.text = ", ".join(names)


func _add_ok() -> void:
	var nm := _add_name.text.strip_edges()
	if nm == "":
		_msg("Cần đặt tên.")
		_add_dlg.popup_centered()
		return
	if _add_files.is_empty():
		_msg("Cần chọn ít nhất 1 ảnh PNG.")
		_add_dlg.popup_centered()
		return
	var base := MapCustom.slug(nm)
	var reg := MapCustom.reg()
	if _add_mode == "ground":
		var first_id := ""
		var gi := 0
		for p in _add_files:
			gi += 1
			var gb := base if _add_files.size() == 1 else "%s_%d" % [base, gi]
			var gk := MapCustom.import_tile(p, gb + "_o")
			if gk == "":
				continue
			var gid := "cu_g_" + gb
			var gname := nm if _add_files.size() == 1 else "%s %d" % [nm, gi]
			reg["grounds"] = (reg["grounds"] as Array).filter(func(t): return str(t["id"]) != gid)
			reg["grounds"].append({"id": gid, "name": gname, "group": "Của bạn", "key": gk})
			if first_id == "":
				first_id = gid
		if first_id == "":
			_msg("Không đọc/ghi được ảnh (cần chạy từ Godot editor để ghi vào project).")
			return
		ground_id = first_id
		_set_tool(T_FLOOR)
	else:
		var keys: Array = []
		var i := 0
		for p in _add_files:
			i += 1
			var k := MapCustom.import_sprite(p, "%s_%d" % [base, i], _add_scale.selected + 1)
			if k != "":
				keys.append(k)
		if keys.is_empty():
			_msg("Không đọc/ghi được ảnh (cần chạy từ Godot editor để ghi vào project).")
			return
		var id := "cu_" + base
		reg["deco"] = (reg["deco"] as Array).filter(func(t): return str(t["id"]) != id)
		reg["deco"].append({"id": id, "name": nm, "group": "Tự thêm", "kind": "tree" if _add_kind.selected == 1 else "prop", "keys": keys})
		_pal_pack.select(MapCatalog.palette_packs().size() - 1)   # nhảy tới gói "Của bạn" để thấy ảnh vừa thêm
		_pal_cat.select(0)
	if not MapCustom.save():
		_msg("Không ghi được res://map/assets/custom/registry.json (cần chạy từ Godot editor).")
		return
	MapArt.clear_cache()
	_fill_pickers()
	_refresh_palette()
	_ground_dirty = true
	dirty = true
	queue_redraw()
	_update_status()


# ---------------------------------------------------------------- file
func _on_new() -> void:
	_new_dlg.popup_centered()


func _create_new() -> void:
	map_id = _nid.text.strip_edges()
	map_name = _nname.text
	mw = int(_nw.value)
	mh = int(_nh.value)
	walls = {}
	gates = []
	var city := _nkind.selected == 1
	extra = {"new": true, "kind": "city" if city else "hunt", "rec": [int(_nrec0.value), maxi(int(_nrec0.value), int(_nrec1.value))]}
	houses_ov = []
	temple = Vector2i(mw / 2, mh / 2)
	decor = []
	MapFloor.clear()
	_undo.clear()
	_redo.clear()
	_loaded_id = ""
	_id_edit.text = map_id
	_fill_pickers()
	_refresh_palette()
	_add_border()
	_rebuild_ground()
	_apply_game_decor(false)
	_undo.clear()
	_redo.clear()
	dirty = false
	_center_view()
	_update_status()


## Cổng nằm trên rìa map -> "links": thêm cổng QUAY VỀ ở cạnh đối diện của map đích (server bỏ qua nếu map đích đã có cổng về).
## Giữ các links tự ghi tay cho map đích khác.
func _make_links() -> Array:
	var out: Array = []
	var have := {}
	for g in gates:
		var to := str(g.get("to", ""))
		var x := int(g["x"])
		var y := int(g["y"])
		var side := ""
		if y == 0:
			side = "S"
		elif y == mh - 1:
			side = "N"
		elif x == 0:
			side = "E"
		elif x == mw - 1:
			side = "W"
		if to != "" and side != "" and not have.has(to):
			have[to] = true
			out.append({"to": to, "side": side})
	for l in extra.get("links", []):
		if l is Dictionary and not have.has(str(l.get("to", ""))):
			out.append(l)
	return out


## Tường lưu dạng bitmap: w*h bit (bit i = ô cột i % w, hàng i / w; bit thấp trước) rồi mã hoá base64. Map 72x64 chỉ ~770 ký tự (danh sách [x,y] ~25 KB).
func _encode_walls() -> String:
	var b := PackedByteArray()
	b.resize((mw * mh + 7) >> 3)
	for c in walls:
		var i: int = c.y * mw + c.x
		b[i >> 3] = b[i >> 3] | (1 << (i & 7))
	return Marshalls.raw_to_base64(b)


@warning_ignore("integer_division")
func _decode_walls(s: String, w: int, h: int) -> Dictionary:
	var out := {}
	var b := Marshalls.base64_to_raw(s)
	for i in range(mini(b.size() * 8, w * h)):
		if ((b[i >> 3] >> (i & 7)) & 1) == 1:
			out[Vector2i(i % w, i / w)] = true
	return out


func _on_save() -> void:
	if map_id == "":
		_msg("Chưa có id map.")
		return
	var sorted: Array = decor.duplicate()
	sorted.sort_custom(func(a, b): return int(a["y"]) < int(b["y"]) or (int(a["y"]) == int(b["y"]) and int(a["x"]) < int(b["x"])))
	var dl: Array = MapFloor.encode()   # lớp nền (đường cuội / ô nền), gộp theo đoạn
	var cur_gen := {}
	for d in sorted:
		if int(d.get("gen", 0)) == 1:
			cur_gen[Vector2i(int(d["x"]), int(d["y"]))] = true
	for d in sorted:
		var kk := str(d["k"])
		if int(d.get("ex", 0)) == 1 and (kk == "tree" or kk == "prop"):
			kk = "x" + kk   # chi tiết bạn thêm (game cộng vào decor tự sinh)
		else:
			continue   # decor game tự sinh: không lưu
		dl.append({"k": kk, "x": int(d["x"]), "y": int(d["y"]), "f": MapArt.canon(str(d["f"])), "ph": int(d.get("ph", 0))})
	if wall_id.begins_with("kit_"):   # server chỉ chuyển tiếp decor -> báo kiểu tường nổi qua 1 ô đánh dấu (không vẽ)
		dl.append({"k": "xwall", "x": 0, "y": 0, "f": wall_id.substr(4), "ph": 0})
	for c in _base_cells.keys():   # ô game sinh decor mà bạn đã xoá -> ghi xdel để game bỏ đúng ô đó
		if not cur_gen.has(c) and not MapFloor.cells.has(c):
			dl.append({"k": "xdel", "x": c.x, "y": c.y, "f": str(_base_cells[c]), "ph": 0})
	var data := extra.duplicate()
	var lk := _make_links()
	if not lk.is_empty():
		data["links"] = lk
	data.merge({
		"format": 1, "id": map_id, "name": map_name, "theme": map_theme, "w": mw, "h": mh,
		"temple": [temple.x, temple.y], "gates": gates, "wb": _encode_walls(), "decor": dl,
		"wall_style": wall_id,
	}, true)
	if _loaded_id != "" and map_id != _loaded_id:
		data["new"] = true   # đổi id so với file đã mở: coi là map MỚI (bản sao)
	if not houses_ov.is_empty():
		data["houses"] = houses_ov
	var path := "%s/%s.json" % [LEVEL_DIR, map_id]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_msg("Không ghi được %s (lỗi %d). Chạy từ Godot editor (F6) để ghi vào project." % [path, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data))
	f.close()
	dirty = false
	_update_status()
	var warn := ""
	if str(data.get("kind", "")) == "city" and (mw != 64 or mh != 64 or temple != Vector2i(32, 32)):
		warn = "\n\nLưu ý: thành phố nên 64x64 và đền ở (32,32) vì NPC/nhà dùng mẫu chung."
	if gates.is_empty():
		warn += "\n\nMap chưa có cổng nào: người chơi không vào/ra được."
	_msg("Đã lưu %s\n(%d tường, %d mục decor, %d cổng)%s" % [path, walls.size(), dl.size(), gates.size(), warn])


func _load_file(path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.has("wb") or data.has("walls")):
		_msg("File map không hợp lệ.")
		return
	map_id = str(data.get("id", path.get_file().get_basename()))
	_loaded_id = map_id
	map_name = str(data.get("name", map_id))
	extra = {}
	for k in data.keys():
		if not (k in ["format", "id", "name", "theme", "w", "h", "temple", "gates", "walls", "wb", "decor", "houses", "deco_set", "wall_style"]):
			extra[k] = data[k]
	houses_ov = data.get("houses", [])
	map_theme = str(data.get("theme", "grass"))
	wall_id = str(data.get("wall_style", MapCatalog.default_wall(map_theme)))
	if not wall_id.begins_with("kit_"):
		wall_id = NONE_ID   # kiểu tường decor cũ (rừng, tảng đá...) đã bỏ: dùng tường theo theme
	mw = int(data.get("w", 60))
	mh = int(data.get("h", 45))
	walls = {}
	if data.has("wb"):
		walls = _decode_walls(str(data["wb"]), mw, mh)
	else:   # định dạng cũ: danh sách [x, y]
		for w in data["walls"]:
			walls[Vector2i(int(w[0]), int(w[1]))] = true
	gates = data.get("gates", [])
	var t: Array = data.get("temple", [mw / 2, mh / 2])
	temple = Vector2i(int(t[0]), int(t[1]))
	decor = data.get("decor", [])
	for d in decor:
		d["x"] = int(d["x"])
		d["y"] = int(d["y"])
		d["f"] = MapArt.canon(str(d["f"]))   # khoá cũ (pc/..., bt_1...) -> khoá mới
	_undo.clear()
	_redo.clear()
	_id_edit.text = map_id
	_fill_pickers()
	_refresh_palette()
	_rebuild_ground()
	MapFloor.clear()
	decor = MapFloor.load_entries(decor)   # bóc lớp nền (cả định dạng cũ path/ground) khỏi decor
	var dels := {}
	var kept: Array = []
	var legacy: Array = []   # decor kiểu cũ (tree/prop không có tiền tố x)
	for d in decor:
		var dk := str(d.get("k", ""))
		if dk == "xdel":
			dels[Vector2i(int(d["x"]), int(d["y"]))] = true
		elif dk == "xwall":
			pass   # ô đánh dấu tường nổi: editor đọc từ wall_style, không giữ trong decor
		elif dk == "xtree" or dk == "xprop":
			d["k"] = dk.substr(1)
			d["ex"] = 1
			kept.append(d)
		elif int(d.get("wl", 0)) != 1:   # wl = 1: hình tường kiểu cũ -> bỏ
			legacy.append(d)
	var note := ""
	if not legacy.is_empty():
		if legacy.size() <= LEGACY_KEEP:
			for d in legacy:
				d["ex"] = 1
				d.erase("wl")
				kept.append(d)
			note = "File có %d decor kiểu cũ: giữ lại làm chi tiết thêm của bạn." % legacy.size()
		else:
			note = "File có %d decor kiểu cũ (coi là tự rải): đã thay bằng decor của game. Bấm Lưu để áp dụng; chưa lưu thì file gốc không đổi." % legacy.size()
	decor = kept
	_apply_game_decor(false, dels)   # decor = game sinh (trừ ô đã xoá) + ô lát + chi tiết thêm
	_decor_dirty = true
	dirty = false
	_center_view()
	_update_status()
	if note != "":
		_msg(note)
