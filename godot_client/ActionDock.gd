class_name ActionDock
extends PanelContainer
## Panel icon góc phải-dưới (thiết kế lại): 1 hàng [Gold | nút tròn bật/tắt AUTO nhỏ],
## lưới 6x2 ô icon có chữ phím tắt. Chỉ lo giao diện: bấm ô -> phát `action(id)`, TibiaUI/Main xử lý.
## Thay hình: thả PNG vào assets/icons/buttons/ (btn_char.png ...) — thiếu thì dùng icon vector (DockIcons.gd).

signal action(id: String)
signal chase_toggled(on: bool)   # nút Đuổi theo: bật = đuổi target đã chọn, tắt = đứng im (vẫn đánh khi trong tầm)

const CELL := Vector2(36, 36)
const TOP_H := 28   # chiều cao hàng Gold = đường kính nút AUTO
const GAP := 4
const COLS := 4
const GRID_W := COLS * 36 + (COLS - 1) * 4   # bề ngang lưới icon
## [id, tên icon PNG, phím tắt hiển thị, tooltip]. id rỗng = ô trống dự phòng.
const LAYOUT := [
	["char", "btn_char", "C", "Nhân vật & trang bị (C)"],
	["skills", "btn_skills", "K", "Skills (K)"],
	["battle", "btn_battle", "B", "Battle list (B)"],
	["spell", "btn_spell", "O", "Spells (O)"],
	["hunt", "btn_hunt", "H", "Hunting Task (H)"],
	["bestiary", "btn_bestiary", "L", "Bestiary & Charm (L)"],
	["wboss", "btn_wboss", "N", "Mini Boss ngoài map (N)"],
	["dungeon", "btn_dungeon", "G", "Dungeon (G)"],
]
## Các ô đặt ra NGOÀI lưới (TibiaUI gắn vào chỗ khác): cột Cài đặt / Bản đồ / Thoát cạnh minimap, nút Party cạnh khung chat.
const SIDE_MAP := [
	["map", "btn_map", "M", "Bản đồ thế giới (M)"],
	["setting", "btn_setting", "Z", "Cài đặt đồ họa (Z)"],
	["logout", "btn_logout", "", "Logout"],
]
const PARTY_DEF := ["party", "btn_party", "P", "Party (P)"]

var chase_btn: IconBtn      # nút Đuổi theo — TibiaUI đặt vào cụm Auto (cạnh 3 icon Attack/Balance/Defense), KHÔNG nằm trong dock nữa
var gold_pill: PanelContainer   # ô Gold — TibiaUI đặt lên góc trên cạnh minimap, KHÔNG nằm trong dock nữa
var logout_cell: DockCell
var map_col: VBoxContainer   # cột [Bản đồ, Cài đặt, Thoát] — TibiaUI đặt cạnh trái minimap
var party_cell: DockCell     # nút Party — TibiaUI đặt trên nút Bạn bè (cạnh khung chat)
var cells := {}             # id -> DockCell
var gold_lab: Label


func _init() -> void:
	add_theme_stylebox_override("panel", UiSkin.panel("dock"))   # nền sáng + viền xanh theo UiTheme (đổi ở UiTheme.ACCENT)
	UiKit.block_world(self)   # chuột trên panel không lọt xuống bản đồ
	# neo góc phải-dưới, phình lên/sang trái theo kích thước nội dung
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_right = -8
	offset_left = -9
	offset_bottom = -8
	offset_top = -9
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func build() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	# Gold + nút Đuổi theo được tạo ở đây nhưng TibiaUI đặt ra ngoài dock (gold: góc trên cạnh minimap; chase: cụm Auto)
	gold_pill = _gold_pill()
	gold_pill.custom_minimum_size = Vector2(140, TOP_H)
	chase_btn = _toggle_btn("btn_chase", "Đ", "Đuổi theo target: BẬT = đuổi + đánh · TẮT = đứng im, chỉ đánh khi trong tầm (F)", Color(0.85, 0.55, 0.25))
	chase_btn.set_pressed_no_signal(true)   # mặc định BẬT, khớp server
	chase_btn._apply_tex_tint()
	chase_btn.toggled.connect(func(on: bool): chase_toggled.emit(on))

	# --- lưới 5x2
	var g := GridContainer.new()
	g.columns = COLS
	g.add_theme_constant_override("h_separation", GAP)
	g.add_theme_constant_override("v_separation", GAP)
	v.add_child(g)
	for d in LAYOUT:
		var cell := DockCell.new()
		cell.empty_slot = (d[0] == "")
		cell.setup(str(d[0]), str(d[1]), str(d[2]), str(d[3]), CELL)
		var cid := str(d[0])
		if cid != "":
			cell.pressed.connect(func(): action.emit(cid))
			cells[cid] = cell
		g.add_child(cell)
	map_col = VBoxContainer.new()
	map_col.add_theme_constant_override("separation", GAP)
	map_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for d in SIDE_MAP:
		var c := DockCell.new()
		c.setup(str(d[0]), str(d[1]), str(d[2]), str(d[3]), CELL)
		var cid2 := str(d[0])
		c.pressed.connect(func(): action.emit(cid2))
		cells[cid2] = c
		map_col.add_child(c)
	logout_cell = cells["logout"]
	party_cell = DockCell.new()
	party_cell.setup(str(PARTY_DEF[0]), str(PARTY_DEF[1]), str(PARTY_DEF[2]), str(PARTY_DEF[3]), Vector2(40, 40))
	party_cell.pressed.connect(func(): action.emit("party"))
	cells["party"] = party_cell


func _toggle_btn(icon_name: String, glyph: String, tip: String, accent: Color) -> IconBtn:
	var b := IconBtn.new()
	b.toggle_mode = true
	b.track_lit = true
	b.setup(icon_name, glyph, tip, Vector2(TOP_H, TOP_H), accent)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


func _gold_pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, TOP_H)
	var sb := DockCell._box(UiTheme.field_bg(), UiTheme.accent_dark(), 2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 4
	sb.content_margin_right = 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.tooltip_text = "Gold trong túi"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	var coin := DockGlyph.new()
	coin.glyph = "coin"
	coin.custom_minimum_size = Vector2(20, 20)
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(coin)
	gold_lab = Label.new()
	gold_lab.text = "0"
	gold_lab.size_flags_horizontal = SIZE_EXPAND_FILL
	gold_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_lab.add_theme_font_size_override("font_size", 13)
	gold_lab.add_theme_font_override("font", UiKit.bold_font())
	gold_lab.add_theme_color_override("font_color", (Color(0.98, 0.8, 0.3) if UiTheme.DARK_GLASS else Color(0.72, 0.45, 0.05)))
	h.add_child(gold_lab)
	return p


func set_gold(g: int) -> void:
	if gold_lab != null:
		gold_lab.text = UiKit.fmt_int(g)


## Bật/tắt viền vàng cho một ô (ô "đang mở"). id lạ = bỏ qua.
func set_lit(id: String, on: bool) -> void:
	if cells.has(id):
		(cells[id] as DockCell).lit = on


func set_online(on: bool) -> void:
	logout_cell.icon_id = "logout" if on else "login"
	logout_cell.tooltip_text = "Logout" if on else "Login"
	logout_cell.queue_redraw()


## Control nhỏ chỉ vẽ một icon vector (coin cho pill Gold).
class DockGlyph extends Control:
	var glyph := ""

	func _draw() -> void:
		DockIcons.draw(self, glyph, size / 2.0, minf(size.x, size.y) * 0.45)
