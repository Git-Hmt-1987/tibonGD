class_name DungeonHud
extends PanelContainer
## HUD trong dungeon (server tibia_py/dungeons.py, xem DUNGEONS.md): khung nhỏ nằm CỘT TRÁI, ngay dưới khung nhân vật (cùng chỗ với panel Party / Skills),
## chỉ hiện khi đang trong một lượt. TibiaUI dựng và gắn vào cột trái (`ui.dungeon_hud`); Main chỉ nối tín hiệu `request`.
## 4 dòng:  1) Tên dungeon — độ khó + nút Close (X = Rời)   2) Các điểm sáng tiến độ: vàng (map thường), ĐỎ to hơn (map boss)
##          3) Đồng hồ (căn giữa)   4) Thông báo (số quái còn lại / cổng đã mở / nhận thưởng...).
## Nguồn: gói `dungeon_run` (toàn bộ) + `dungeon_stage` (cập nhật từng map) + `dungeon_end`; map hiện tại lấy từ gói `map` (Main gọi set_map).
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)     # Main gửi nguyên dict qua _send

const R := 5
const MAP_PREFIX := "dgr_"        # id map dungeon theo lượt (dungeon_maps.py)
const INFO_W := 196.0             # bề rộng tối thiểu để dòng thông báo tự xuống dòng (cột trái rộng 240)

var run: Dictionary = {}          # gói dungeon_run mới nhất
var map_id := ""                  # map mình đang đứng
var _t0 := 0.0                    # giây engine lúc nhận `run`
var title_lab: Label
var leave_btn: Button
var dots: StageDots
var timer_lab: Label
var info_lab: Label


## Dòng 2: hàng điểm sáng tiến độ. Map thường = chấm VÀNG tỏa sáng; map boss (cuối) = chấm ĐỎ to hơn.
## Sáng rõ = đã dọn hoặc đang đứng (có vòng nhấn + nhấp nháy nhẹ); mờ = chưa tới. Tên map + trạng thái nằm trong tooltip (rê chuột vào chấm).
class StageDots extends Control:
	const GOLD := Color(1.0, 0.82, 0.25)
	const RED := Color(1.0, 0.22, 0.16)
	var stages: Array = []
	var cur := -1
	var boss_dead := false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_data(st: Array, c: int, bd: bool) -> void:
		stages = st
		cur = c
		boss_dead = bd
		queue_redraw()

	func _process(_dt: float) -> void:
		if cur >= 0 and is_visible_in_tree():   # nhấp nháy nhẹ ở điểm đang đứng
			queue_redraw()

	func _slot_x(i: int, n: int) -> float:
		var pad := 18.0
		if n <= 1:
			return size.x * 0.5
		return pad + (size.x - 2.0 * pad) * float(i) / float(n - 1)

	func _draw() -> void:
		var n := stages.size()
		if n == 0:
			return
		var cy := size.y * 0.5
		draw_line(Vector2(_slot_x(0, n), cy), Vector2(_slot_x(n - 1, n), cy), Color(1, 1, 1, 0.10), 2.0)   # đường nối mờ
		var t := Time.get_ticks_msec() / 1000.0
		for i in n:
			var s: Dictionary = stages[i]
			var boss := bool(s.get("last", false))
			var done := bool(s.get("cleared", false)) or (boss and boss_dead)
			var here := i == cur
			var col := RED if boss else GOLD
			var core := 7.5 if boss else 4.5
			var halo := 13.0 if boss else 9.0
			var a := 1.0 if (done or here) else 0.28
			var p := Vector2(_slot_x(i, n), cy)
			if here:
				halo *= 1.0 + 0.12 * sin(t * 4.0)
			for k in 5:   # vầng sáng: các vòng đồng tâm mờ dần ra ngoài
				var f := float(k) / 4.0
				draw_circle(p, lerpf(halo, core, f), Color(col.r, col.g, col.b, a * (0.05 + 0.10 * f)))
			draw_circle(p, core, Color(col.r, col.g, col.b, a))
			draw_circle(p, core * 0.45, Color(1.0, 1.0, 0.92, a))   # lõi sáng
			if here:
				draw_arc(p, core + 3.0, 0.0, TAU, 20, Color(1, 1, 1, 0.85), 1.5)   # vòng nhấn: đang ở map này

	func _get_tooltip(at_position: Vector2) -> String:
		var n := stages.size()
		for i in n:
			if absf(at_position.x - _slot_x(i, n)) <= 14.0:
				var s: Dictionary = stages[i]
				var boss := bool(s.get("last", false))
				var name_txt := ("Boss" if boss else "Map %d" % (i + 1)) + ": " + str(s.get("name", ""))
				if bool(s.get("cleared", false)) or (boss and boss_dead):
					return name_txt + " — đã dọn"
				return name_txt + (" — đang ở đây" if i == cur else "")
		return ""


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	UiKit.block_world(self)
	set_process(false)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	# --- dòng 1: tên dungeon + độ khó | nút Close (X = Rời), header xanh như Party/Skills
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("", 14)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lab.custom_minimum_size = Vector2(40, 0)
	title_lab.clip_text = true
	title_lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title_lab)
	leave_btn = Button.new()
	leave_btn.text = "X"
	leave_btn.focus_mode = Control.FOCUS_NONE
	leave_btn.tooltip_text = "Rời dungeon (không vào lại được lượt này)"
	leave_btn.pressed.connect(_ask_leave)
	head.add_child(leave_btn)
	# --- dòng 2: điểm sáng tiến độ (nền tối để vầng sáng nổi bật)
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", CharPanel._box(Color("#14172a"), Color("#2c3047"), 2, R))
	dots = StageDots.new()
	strip.add_child(dots)
	v.add_child(strip)
	# --- dòng 3: đồng hồ, căn giữa
	timer_lab = UiKit.lab("0:00", 20, Color(0.1, 0.1, 0.15))
	timer_lab.add_theme_font_override("font", UiKit.bold_font())
	timer_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(timer_lab)
	# --- dòng 4: thông báo (số quái còn lại / cổng đã mở / hạ boss / nhận thưởng)
	info_lab = UiKit.lab("", 12, Color(0.35, 0.35, 0.4))
	info_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lab.custom_minimum_size = Vector2(INFO_W, 0)   # label tự xuống dòng PHẢI có bề rộng tối thiểu
	v.add_child(info_lab)


# ---------------------------------------------------------------- nhận gói

## `dungeon_run`: bắt đầu lượt / gửi lại trạng thái (dungeon_status) / boss chết.
func set_run(msg: Dictionary) -> void:
	run = msg.duplicate(true)
	_t0 = Time.get_ticks_msec() / 1000.0
	if map_id != "" and not map_id.begins_with(MAP_PREFIX):
		return   # gói tới khi mình đã ở ngoài dungeon (đã chết/rời): đừng hiện
	visible = true
	set_process(true)
	_rebuild()


## `dungeon_stage`: {stage, cleared:true, ...} dọn xong map · {stage, cleared:false, alive:n} hạ thêm 1 quái · {stage, entered:true} vừa vào map mới.
func on_stage(msg: Dictionary) -> void:
	if run.is_empty():
		return
	var sid := str(msg.get("stage", ""))
	for s in run.get("stages", []):
		if str(s.get("id", "")) != sid:
			continue
		if msg.has("alive"):
			s["alive"] = int(msg["alive"])
		if msg.has("cleared"):
			s["cleared"] = bool(msg["cleared"])
			if bool(msg["cleared"]):
				s["alive"] = 0
		if bool(msg.get("entered", false)):
			s["spawned"] = true
	_rebuild()


## Gói `map`: đang ở map nào. Ra khỏi map dungeon (chết, rời, hết giờ, cổng warp) thì ẩn HUD.
func set_map(id: String) -> void:
	map_id = id
	if visible and not id.begins_with(MAP_PREFIX):
		hide_hud()
		return
	if not visible and not run.is_empty() and id.begins_with(MAP_PREFIX):   # `dungeon_run` tới trước gói `map`: hiện bây giờ
		visible = true
		set_process(true)
	if visible:
		_rebuild()


## `dungeon_end` hoặc đổi nhân vật.
func hide_hud() -> void:
	visible = false
	run = {}
	set_process(false)


func reset() -> void:
	hide_hud()
	map_id = ""


# ---------------------------------------------------------------- hiển thị

func _stage_idx() -> int:
	var i := 0
	for s in run.get("stages", []):
		if str(s.get("map", "")) == map_id:
			return i
		i += 1
	return -1


func _rebuild() -> void:
	if title_lab == null or run.is_empty():
		return
	var ttl := "%s — %s" % [str(run.get("name", "Dungeon")), _diff_name(str(run.get("diff", "")))]
	title_lab.text = ttl
	title_lab.tooltip_text = ttl
	var cur := _stage_idx()
	dots.set_data(run.get("stages", []), cur, bool(run.get("boss_dead", false)))
	_update_info(cur)
	_update_timer()


func _update_info(cur: int) -> void:
	var boss_dead := bool(run.get("boss_dead", false))
	var col := Color(0.35, 0.35, 0.4)
	var txt := ""
	if boss_dead:
		txt = "Boss đã bị hạ! Mở hòm thưởng ở giữa map rồi bước vào cổng warp để ra."
		col = Color(0.7, 0.2, 0.15)
	else:
		var stages: Array = run.get("stages", [])
		if cur >= 0 and cur < stages.size():
			var s: Dictionary = stages[cur]
			if bool(s.get("last", false)):
				txt = "Hạ boss!" if int(s.get("alive", 0)) <= 0 else "Hạ boss! Còn %d quân lính." % int(s.get("alive", 0))
			elif bool(s.get("cleared", false)):
				txt = "Cổng sang map sau đã mở."
			else:
				txt = "Còn %d quái. Dọn sạch để mở cổng." % int(s.get("alive", 0))
	info_lab.text = txt
	info_lab.add_theme_color_override("font_color", UiTheme.ink(col))


func _diff_name(id: String) -> String:
	match id:
		"normal":
			return "Thường"
		"hard":
			return "Khó"
		"torment":
			return "Hành Hạ"
	return id


## Dòng 3: đếm ngược tới hết giờ; sau khi hạ boss đổi thành đếm ngược nhận thưởng (màu vàng cam).
func _update_timer() -> void:
	if run.is_empty() or timer_lab == null:
		return
	var el := Time.get_ticks_msec() / 1000.0 - _t0
	if bool(run.get("boss_dead", false)):
		var left := maxf(0.0, float(run.get("end_s", 0)) - el)
		timer_lab.text = "Nhận thưởng  " + _clock(int(ceil(left)))
		timer_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.75, 0.45, 0.05)))
		return
	var dl := maxf(0.0, float(run.get("deadline_s", 0)) - el)
	timer_lab.text = _clock(int(ceil(dl)))
	timer_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.8, 0.15, 0.1) if dl <= 60.0 else Color(0.1, 0.1, 0.15)))


func _process(_dt: float) -> void:
	if not visible or run.is_empty():
		set_process(false)
		return
	_update_timer()


static func _clock(s: int) -> String:
	return "%d:%02d" % [s / 60, s % 60]


## HUD nằm trong cột trái (VBoxContainer): lớp phủ xác nhận phải gắn vào Control phủ cả màn hình, nên đi lên tới Control đầu tiên không phải Container (TibiaUI).
func _overlay_parent() -> Node:
	var n := get_parent()
	while n != null and n is Container and n.get_parent() != null:
		n = n.get_parent()
	return n if n != null else get_tree().root


const CONFIRM_NAME := "DungeonLeaveConfirm"
const CONFIRM_W := 380.0


## Hộp xác nhận rời dungeon (giữ nguyên thiết kế của bạn, chỉ đổi nơi gắn lớp phủ sang _overlay_parent): cùng phong cách khung Hướng dẫn (HelpPopup): nền mờ, header + nút X, thẻ sáng, nút cuối khung.
func _ask_leave() -> void:
	var parent: Node = _overlay_parent()
	var old := parent.get_node_or_null(CONFIRM_NAME)
	if old != null:
		old.queue_free()
	var layer := Control.new()
	layer.name = CONFIRM_NAME
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 200
	UiKit.block_world(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var close := func(): layer.queue_free()
	layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			var box: Control = layer.get_node("Box")
			if not box.get_global_rect().has_point(ev.global_position):
				close.call())
	var pc := UiKit.panel()
	pc.name = "Box"
	layer.add_child(pc)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	pc.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	var t := UiKit.title("Rời dungeon", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(close)
	head.add_child(cb)
	var card := RowKit.card_box()
	root.add_child(card)
	var msg := UiKit.lab("Rời dungeon? Bạn sẽ không vào lại được lượt này.", 14, HelpPopup.TEXT_COL)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.custom_minimum_size = Vector2(CONFIRM_W - 60.0, 44)
	card.add_child(msg)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	root.add_child(foot)
	var leave := RowKit.act_btn("Rời", true, 110, "danger", 34)
	leave.pressed.connect(func():
		request.emit({"op": "dungeon_leave"})
		close.call())
	foot.add_child(leave)
	var stay := RowKit.act_btn("Ở lại", true, 110, "primary", 34)
	stay.pressed.connect(close)
	foot.add_child(stay)
	parent.add_child(layer)
	var fit := func():
		var vp := layer.size if layer.size.x > 0.0 else layer.get_viewport_rect().size
		pc.custom_minimum_size = Vector2(minf(CONFIRM_W, vp.x - 16.0), 0)
		pc.size = Vector2(pc.custom_minimum_size.x, pc.get_combined_minimum_size().y)
		pc.position = ((vp - pc.size) / 2.0).floor()
	layer.resized.connect(fit)
	fit.call()
	fit.call_deferred()