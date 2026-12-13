class_name UiTheme
extends RefCounted
## BẢNG MÀU / CỠ CHỮ TOÀN CỤC của giao diện sáng (nền trắng kem + header xanh).
##
##   >>> ĐỔI MÀU XANH CHỦ ĐẠO Ở ĐÂY: sửa hằng ACCENT (hoặc `accent=` trong assets/skin.cfg mục [colors], cfg thắng). <<<
##
## Mọi thứ xanh (thanh header, viền panel, nút, chip tab...) đều suy ra từ ACCENT nên chỉ cần đổi 1 chỗ.
## Màu nền thân panel / màu chữ cũng đổi được tại đây (hoặc skin.cfg: body=, ink=).

## DARK_GLASS = true: giao diện KÍNH TỐI viền đồng (theo panel Party mẫu). false = quay về giao diện sáng kem/xanh cũ.
const DARK_GLASS := true
const ACCENT := Color("#b08a54") if DARK_GLASS else Color("#2f58a8")   # <<< màu chủ đạo (đồng / xanh)
const BODY := Color("#2c2723") if DARK_GLASS else Color("#f3e7c8")     # nền thân panel
const INK := Color("#efe4cc") if DARK_GLASS else Color("#27304d")      # chữ chính
const FONT_BUMP := 1               # cộng thêm vào mọi cỡ chữ đặt bằng UiKit.lab / TibiaUI._lab / title

static func accent() -> Color:
	return UiSkin.color("accent", ACCENT)

static func body() -> Color:
	return UiSkin.color("body", BODY)

static func ink_color() -> Color:
	return UiSkin.color("ink", INK)

static func accent_dark() -> Color:    # viền panel, viền nút
	return accent().darkened(0.38)

static func accent_light() -> Color:   # nền chip/nút nhạt (kính tối: chip tối)
	if DARK_GLASS:
		return Color("#3a332d")
	return accent().lerp(Color.WHITE, 0.82)

static func accent_mid() -> Color:     # hover
	if DARK_GLASS:
		return Color("#4d4238")
	return accent().lerp(Color.WHITE, 0.62)

## Nền dải tiêu đề (head_sep) và ô nhập chữ.
static func header_bg() -> Color:
	return Color(0.12, 0.10, 0.09, 0.9) if DARK_GLASS else accent()

static func field_bg() -> Color:
	return Color("#1b1815") if DARK_GLASS else body().lightened(0.55)

static func muted() -> Color:          # chữ phụ
	return ink_color().lerp(body(), 0.45)

## Màu NỀN/VIỀN viết cho giao diện sáng (kem, trắng) -> màu tối tương ứng khi DARK_GLASS (giữ sắc độ, đảo độ sáng). Màu tối/đậm giữ nguyên.
static func s(c: Color) -> Color:
	if not DARK_GLASS or c.v < 0.75 or c.s > 0.55:
		return c
	return Color.from_hsv(c.h, c.s * 0.7, 0.1 + (1.0 - c.v) * 0.9, c.a)

## Cỡ chữ theo thiết kế mới (to hơn một chút).
static func fs(sz: int) -> int:
	return sz + FONT_BUMP

## Đổi màu chữ "sáng" (viết cho nền tối) thành màu tương ứng đọc được trên nền sáng.
## Màu đã tối/đậm giữ nguyên. Trắng/xám nhạt -> INK; vàng -> nâu cam; xanh nhạt -> xanh đậm; ...
static func ink(col: Color) -> Color:
	if DARK_GLASS:   # nền TỐI: màu viết cho nền sáng (chữ đen/xám/nâu đậm) đổi sang màu sáng đọc được; màu sáng giữ nguyên
		if col.v > 0.72:
			return col
		if col.s < 0.2:
			return ink_color() if col.v < 0.3 else ink_color().lerp(body(), 0.3)
		return Color.from_hsv(col.h, minf(1.0, col.s * 0.85), 0.93)
	var v := col.v
	if v < 0.62:
		return col
	if col.s < 0.18:
		return ink_color() if v > 0.8 else ink_color().lerp(body(), 0.35)
	return Color.from_hsv(col.h, minf(1.0, col.s * 1.15 + 0.15), 0.42 if col.h > 0.08 and col.h < 0.18 else 0.5)

## Đổi các thẻ [color=...] trong BBCode (viết cho nền tối) sang màu đọc được trên nền sáng.
static func ink_bbcode(t: String) -> String:
	if DARK_GLASS:
		return t
	var re := RegEx.new()
	re.compile("\\[color=([^\\]]+)\\]")
	var out := ""
	var pos := 0
	for m in re.search_all(t):
		out += t.substr(pos, m.get_start() - pos)
		var c := Color.from_string(m.get_string(1), Color(-1, 0, 0))
		out += "[color=#%s]" % ink(c).to_html(false) if c.r >= 0.0 else m.get_string()
		pos = m.get_end()
	return out + t.substr(pos)


# ---------------------------------------------------------------- tự đổi màu node viết cho nền sáng (chỉ khi DARK_GLASS)
const _FONT_COLORS := ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color",
	"font_focus_color", "default_color", "font_selected_color", "font_uneditable_color"]
const _BOXES := ["panel", "normal", "hover", "pressed", "hover_pressed", "disabled", "focus", "background", "fill", "read_only",
	"tab_selected", "tab_unselected", "tab_hovered", "grabber", "grabber_highlight", "slider", "grabber_area", "bg"]

## Gọi 1 lần (UiSkin.apply): mọi Control mới vào cây được đổi màu chữ đậm / nền kem đặt tay trong code sang màu tối-sáng tương ứng.
static func watch(tree: SceneTree) -> void:
	if not DARK_GLASS or tree == null or tree.node_added.is_connected(_on_added):
		return
	tree.node_added.connect(_on_added)

static func _on_added(n: Node) -> void:
	if n is Control:
		_fix_by_id.bind(n.get_instance_id()).call_deferred()   # sau khi nơi tạo đã đặt xong màu / style

## Đổi một node (không đệ quy). An toàn khi gọi lặp lại (đã tối/sáng rồi thì giữ nguyên).
## Lệnh deferred giữ id (không giữ tham chiếu): node bị giải phóng trước khi chạy thì bỏ qua êm, không báo lỗi.
static func _fix_by_id(id: int) -> void:
	var o := instance_from_id(id)
	if o != null:
		_fix_node(o)

static func _fix_node(node: Object) -> void:   # nhận Object: node có thể đã bị giải phóng khi lệnh deferred chạy
	if not is_instance_valid(node) or not DARK_GLASS or not (node is Control):
		return
	var n := node as Control
	for cn in _FONT_COLORS:
		if n.has_theme_color_override(cn):
			var c := n.get_theme_color(cn)
			var d := ink(c)
			if d != c:
				n.add_theme_color_override(cn, d)
	for bn in _BOXES:
		if n.has_theme_stylebox_override(bn):
			var sb := n.get_theme_stylebox(bn)
			if sb is StyleBoxFlat:
				var f := sb as StyleBoxFlat
				if f.bg_color.a >= 0.6 and f.bg_color != s(f.bg_color):
					f.bg_color = s(f.bg_color)
				if f.border_color.a >= 0.6 and f.border_color != s(f.border_color):
					f.border_color = s(f.border_color)

## Đổi cả cây node đã có sẵn (đệ quy).
static func fix_tree(n: Node) -> void:
	if n is Control:
		_fix_node(n as Control)
	for c in n.get_children():
		fix_tree(c)
