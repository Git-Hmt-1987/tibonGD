class_name DungeonHud
extends PanelContainer
## HUD trong dungeon (server tibia_py/dungeons.py, xem DUNGEONS.md): khung nhỏ giữa-trên màn hình, chỉ hiện khi đang trong một lượt.
## Đồng hồ đếm ngược (deadline_s), tiến độ các map, quái còn lại ở map hiện tại, sau khi hạ boss: đếm ngược nhận thưởng; nút Rời.
## Nguồn: gói `dungeon_run` (toàn bộ) + `dungeon_stage` (cập nhật từng map) + `dungeon_end`; map hiện tại lấy từ gói `map` (Main gọi set_map).
## Bo góc nhỏ (5px), viền mảnh (2px).

signal request(msg: Dictionary)     # Main gửi nguyên dict qua _send

const R := 5
const MAP_PREFIX := "dgr_"        # id map dungeon theo lượt (dungeon_maps.py)

var run: Dictionary = {}          # gói dungeon_run mới nhất
var map_id := ""                  # map mình đang đứng
var _t0 := 0.0                    # giây engine lúc nhận `run`
var title_lab: Label
var timer_lab: Label
var chips_box: HBoxContainer
var info_lab: Label
var banner_lab: Label
var leave_btn: Button
const EDGE_MARGIN := 8.0          # lề tối thiểu với mép màn hình trái/phải


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	UiKit.block_world(self)
	set_anchors_preset(Control.PRESET_TOP_LEFT)   # vị trí giữa-trên như cũ, nhưng tự căn bằng _fit() để không bao giờ tràn mép trái
	offset_top = 8
	resized.connect(_fit)
	visibility_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	z_index = 60
	set_process(false)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	title_lab = UiKit.lab("", 14, Color(0.1, 0.1, 0.15))
	title_lab.add_theme_font_override("font", UiKit.bold_font())
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title_lab)
	timer_lab = UiKit.lab("0:00", 16, Color(0.1, 0.1, 0.15))
	timer_lab.add_theme_font_override("font", UiKit.bold_font())
	timer_lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(timer_lab)
	leave_btn = RowKit.act_btn("Rời", true, 48, "plain", 24)
	leave_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	leave_btn.tooltip_text = "Rời dungeon (không vào lại được lượt này)"
	leave_btn.pressed.connect(_ask_leave)
	top.add_child(leave_btn)
	chips_box = HBoxContainer.new()
	chips_box.add_theme_constant_override("separation", 5)
	chips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(chips_box)
	info_lab = UiKit.lab("", 12, Color(0.35, 0.35, 0.4))
	info_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info_lab)
	banner_lab = UiKit.lab("", 14, Color(0.7, 0.2, 0.15))
	banner_lab.add_theme_font_override("font", UiKit.bold_font())
	banner_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lab.visible = false
	v.add_child(banner_lab)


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
	title_lab.text = "%s — %s" % [str(run.get("name", "Dungeon")), _diff_name(str(run.get("diff", "")))]
	for ch in chips_box.get_children():
		chips_box.remove_child(ch)
		ch.queue_free()
	var cur := _stage_idx()
	var i := 0
	var stages: Array = run.get("stages", [])
	for s in stages:
		var last := bool(s.get("last", false))
		var done := bool(s.get("cleared", false))
		var here := i == cur
		var chip := PanelContainer.new()
		var bg := Color("#e8dcc0")
		var bd := Color("#c9b98f")
		if done:
			bg = Color("#d9efd3")
			bd = Color("#7bb36f")
		if here:
			bg = UiTheme.accent().lightened(0.25)
			bd = UiTheme.accent_dark()
		chip.add_theme_stylebox_override("panel", CharPanel._box(bg, bd, 2, R))
		chip.tooltip_text = "%s%s" % [str(s.get("name", "")), " — đã dọn" if done else ""]
		var l := UiKit.lab_raw("B" if last else str(i + 1), 13, Color.WHITE if here else Color(0.15, 0.15, 0.2))
		l.add_theme_font_override("font", UiKit.bold_font())
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(20, 0)
		chip.add_child(l)
		chips_box.add_child(chip)
		i += 1
	_update_info(cur)


func _update_info(cur: int) -> void:
	var boss_dead := bool(run.get("boss_dead", false))
	banner_lab.visible = boss_dead
	if boss_dead:
		info_lab.text = "Mở hòm thưởng ở giữa map rồi bước vào cổng warp để ra."
		return
	var stages: Array = run.get("stages", [])
	if cur < 0 or cur >= stages.size():
		info_lab.text = ""
		return
	var s: Dictionary = stages[cur]
	if bool(s.get("last", false)):
		info_lab.text = "Hạ boss!" if int(s.get("alive", 0)) <= 0 else "Hạ boss! Còn %d quân lính." % int(s.get("alive", 0))
	elif bool(s.get("cleared", false)):
		info_lab.text = "Cổng sang map sau đã mở."
	else:
		info_lab.text = "Còn %d quái. Dọn sạch để mở cổng." % int(s.get("alive", 0))


func _diff_name(id: String) -> String:
	match id:
		"normal":
			return "Thường"
		"hard":
			return "Khó"
		"torment":
			return "Hành Hạ"
	return id


## Căn giữa theo chiều ngang; nếu HUD rộng hơn khoảng trống thì kẹp vào trong màn hình (hiện đủ nội dung).
func _fit() -> void:
	if not is_inside_tree() or not visible:
		return
	var vw := get_viewport_rect().size.x
	var w := size.x
	var x := clampf((vw - w) * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, vw - w - EDGE_MARGIN))
	if absf(position.x - x) > 0.5:
		position.x = x


func _process(_dt: float) -> void:
	_fit()
	if not visible or run.is_empty():
		set_process(false)
		return
	var el := Time.get_ticks_msec() / 1000.0 - _t0
	if bool(run.get("boss_dead", false)):
		var left := maxf(0.0, float(run.get("end_s", 0)) - el)
		timer_lab.text = ""
		banner_lab.text = "Boss đã bị hạ! Còn %s để nhận thưởng" % _clock(int(ceil(left)))
		return
	var dl := maxf(0.0, float(run.get("deadline_s", 0)) - el)
	timer_lab.text = _clock(int(ceil(dl)))
	timer_lab.add_theme_color_override("font_color", UiTheme.ink(Color(0.8, 0.15, 0.1) if dl <= 60.0 else Color(0.1, 0.1, 0.15)))


static func _clock(s: int) -> String:
	return "%d:%02d" % [s / 60, s % 60]


const CONFIRM_NAME := "DungeonLeaveConfirm"
const CONFIRM_W := 380.0


## Hộp xác nhận rời dungeon: cùng phong cách khung Hướng dẫn (HelpPopup): nền mờ, header + nút X, thẻ sáng, nút cuối khung.
func _ask_leave() -> void:
	var parent: Node = get_parent() if get_parent() != null else get_tree().root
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