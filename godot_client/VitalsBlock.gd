class_name VitalsBlock
extends PanelContainer
## Khối trên-trái (D1 tách từ TibiaUI): chân dung + level, tên, thanh HP / Mana / Stamina,
## và 3 icon chế độ chiến đấu Attack / Balance / Defense (bật = sáng, tắt = xám).
## Logic stamina/màu giữ nguyên bản cũ (player.hpp staminaMinutes, getFinalBonusStamina).

signal fight_selected(mode: String)

const STAMINA_MAX := 2520  # phút (42h)
# Ngưỡng theo server: >2340 (39h) xanh = exp x1.5 nếu Premium · 841..2340 cam = x1.0 · <=840 (14h) đỏ = x0.5
const ST_GREEN := Color(0.3, 0.78, 0.3)
const ST_ORANGE := Color(0.95, 0.6, 0.15)
const ST_RED := Color(0.85, 0.15, 0.15)
const FIGHT_MODES := [
	["attack", "At", "Attack (dmg 100%, def 50%)", Color(0.85, 0.25, 0.2)],
	["balanced", "Ba", "Balance (dmg 75%, def 75%)", Color(0.9, 0.7, 0.2)],
	["defense", "De", "Defense (dmg 50%, def 100%)", Color(0.25, 0.5, 0.9)],
]

var hp: ProgressBar
var hp_text: Label
var mp: ProgressBar
var mp_text: Label
var name_lab: Label
var lvl_lab: Label
var job_lab: Label
var portrait: Portrait
var fight_btns := {}
var prem_btn: IconBtn  # icon Premium (chỉ hiển thị: sáng = có Premium, xám = không), căn phải cùng hàng fight
var bless_btn: IconBtn  # icon Blessing (cạnh trái icon Premium): sáng = có ít nhất 1 mảnh, tooltip x/7 + tên
var _prem := false
var _bless_count := 0
var event_btn: IconBtn  # icon SỰ KIỆN server (x2 EXP / x2 Loot ...): cạnh trái icon Blessing, chỉ hiện khi có event; tooltip = danh sách + thời gian còn
var _event_lab: Label   # chữ nhỏ góc dưới icon: "x2" (1 event) hoặc số event
var _events: Array = [] # [{key,label,value,ends_ms}] (ends_ms = Time.get_ticks_msec() lúc hết hạn)
var _ev_tick := 0.0

const ICON_SZ := 20   # cỡ icon trạng thái (hàng dưới panel nhân vật)

var train_bar: ProgressBar   # thanh Training (quỹ tập bù nhìn) nằm ngay dưới MP
var train_time: Label
var fight_pill: FightPill   # nhãn "Atk Bal Def" có đèn: TibiaUI đặt cạnh trái khối Auto
var icons: HFlowContainer    # hàng icon trạng thái đặt NGAY DƯỚI panel nhân vật (TibiaUI add_child sau vitals)

func build() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	# cột trái: avatar tròn + huy hiệu "Lv N" (pill) đè lên mép dưới avatar
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", -9)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # avatar nằm GIỮA chiều cao panel nhân vật
	top.add_child(left)
	var av := Portrait.new()
	portrait = av
	av.circle = true
	av.custom_minimum_size = Vector2(58, 58)
	left.add_child(av)
	lvl_lab = UiKit.lab_raw("Lv.1", 11, Color("#efe4cc"))
	lvl_lab.add_theme_font_override("font", UiKit.bold_font())
	lvl_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.1, 0.085, 0.07, 0.95)
	lsb.set_corner_radius_all(9)
	lsb.set_border_width_all(1)
	lsb.border_color = Color("#a98650")
	lsb.content_margin_left = 8
	lsb.content_margin_right = 8
	lsb.content_margin_top = 0
	lsb.content_margin_bottom = 0
	lvl_lab.add_theme_stylebox_override("normal", lsb)
	lvl_lab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(lvl_lab)
	# vocation nằm DƯỚI ô tròn avatar (dưới huy hiệu Lv)
	job_lab = UiKit.lab("", 11, Color(0.8, 0.74, 0.62))
	job_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	job_lab.custom_minimum_size = Vector2(58, 0)
	var jsb := StyleBoxEmpty.new()
	jsb.content_margin_top = 10   # bù khoảng chồng -9 của cột avatar
	job_lab.add_theme_stylebox_override("normal", jsb)
	left.add_child(job_lab)
	# cột phải: tên (đậm) + job (nhỏ) rồi các thanh HP / MP / Training
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	top.add_child(col)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	col.add_child(nr)
	name_lab = UiKit.lab("—", 15, Color(1, 1, 1))
	name_lab.add_theme_font_override("font", UiKit.bold_font())
	nr.add_child(name_lab)
	hp = UiKit.bar(Color(0.8, 0.12, 0.12), 16.0, "hp")
	col.add_child(hp)
	_bar_tag(hp, "HP")
	hp_text = UiKit.bar_overlay(hp)
	mp = UiKit.bar(Color(0.15, 0.3, 0.85), 16.0, "mana")
	col.add_child(mp)
	_bar_tag(mp, "MP")
	mp_text = UiKit.bar_overlay(mp)
	# thanh Training (quỹ tập bù nhìn) ngay dưới MP — nền tối, phần đầy trắng
	train_bar = UiKit.bar(Color.WHITE, 14.0, "stamina")
	col.add_child(train_bar)
	UiSkin.tint_bar_fill(train_bar, Color(0.92, 0.9, 0.84))
	train_time = UiKit.bar_overlay(train_bar, 10)
	train_time.text = "0:00"
	_bar_tag(train_bar, "Training")
	train_bar.tooltip_text = "Training: quỹ thời gian tập bù nhìn (tối đa 12:00, chỉ Premium).\nĐang tập: giảm 1 giây/giây. Không tập: hồi 1 giây/giây."
	# HÀNG ICON TRẠNG THÁI (nằm ngay dưới panel nhân vật, không nằm trong panel): chế độ đánh + Premium; TibiaUI thêm No / Cap / PvP / condition vào cùng hàng
	icons = HFlowContainer.new()
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icons.add_theme_constant_override("h_separation", 5)
	icons.add_theme_constant_override("v_separation", 5)
	fight_pill = FightPill.new()
	fight_pill.selected.connect(_on_fight)
	prem_btn = IconBtn.new()
	prem_btn.toggle_mode = true
	prem_btn.track_lit = true
	prem_btn.setup("status_premium", "Pre", "Premium: không", Vector2(ICON_SZ, ICON_SZ), Color(0.95, 0.75, 0.2))
	prem_btn.pressed.connect(func(): prem_btn.button_pressed = _prem)
	_no_bg(prem_btn)
	# Premium: góc TRÊN-PHẢI panel nhân vật (lớp phủ, không chiếm chỗ trong bố cục)
	var ov := Control.new()
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov)
	prem_btn.anchor_left = 1.0
	prem_btn.anchor_right = 1.0
	prem_btn.offset_left = -ICON_SZ - 2
	prem_btn.offset_right = -2
	prem_btn.offset_top = -2
	prem_btn.offset_bottom = ICON_SZ - 2
	ov.add_child(prem_btn)
	bless_btn = IconBtn.new()
	bless_btn.toggle_mode = true
	bless_btn.track_lit = true
	bless_btn.setup("status_blessing", "Bl", "Blessing: chưa có", Vector2(ICON_SZ, ICON_SZ), Color(0.95, 0.85, 0.4))
	bless_btn.pressed.connect(func(): bless_btn.button_pressed = _bless_count > 0)
	_no_bg(bless_btn)
	bless_btn.anchor_left = 1.0
	bless_btn.anchor_right = 1.0
	bless_btn.offset_left = -2 * ICON_SZ - 6
	bless_btn.offset_right = -ICON_SZ - 6
	bless_btn.offset_top = -2
	bless_btn.offset_bottom = ICON_SZ - 2
	ov.add_child(bless_btn)
	event_btn = IconBtn.new()
	event_btn.toggle_mode = true
	event_btn.track_lit = true
	event_btn.setup("status_event", "Ev", "Sự kiện", Vector2(ICON_SZ, ICON_SZ), Color(1.0, 0.8, 0.2))
	event_btn.pressed.connect(func(): event_btn.button_pressed = true)
	_no_bg(event_btn)
	event_btn.anchor_left = 1.0
	event_btn.anchor_right = 1.0
	event_btn.offset_left = -3 * ICON_SZ - 10
	event_btn.offset_right = -2 * ICON_SZ - 10
	event_btn.offset_top = -2
	event_btn.offset_bottom = ICON_SZ - 2
	event_btn.visible = false
	ov.add_child(event_btn)
	_event_lab = Label.new()
	_event_lab.add_theme_font_size_override("font_size", 10)
	_event_lab.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	_event_lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_event_lab.add_theme_constant_override("outline_size", 4)
	_event_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_event_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_lab.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	event_btn.add_child(_event_lab)
	set_process(true)
	set_fight("attack")
	set_premium(_prem)
	set_blessings(0, "")

func _on_fight(mode: String) -> void:
	set_fight(mode)
	fight_selected.emit(mode)

## Nền trong suốt cho nút icon (chỉ còn icon; tắt = xám mờ do modulate).
func _no_bg(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())

func set_fight(mode: String) -> void:
	if fight_pill != null:
		fight_pill.set_mode(mode)

func set_premium(on: bool) -> void:
	_prem = on
	if prem_btn != null:
		prem_btn.button_pressed = on
		prem_btn.tooltip_text = "Premium: có" if on else "Premium: không"

## Server gửi {"op":"events","rows":[{key,label,value,left}]}: left = giây còn lại. Rỗng = ẩn icon.
func set_events(rows: Array) -> void:
	_events.clear()
	var now := Time.get_ticks_msec()
	for r in rows:
		if r is Dictionary:
			_events.append({"label": str(r.get("label", r.get("key", "?"))), "value": r.get("value"), "ends_ms": now + int(float(r.get("left", 0)) * 1000.0)})
	if event_btn != null:
		event_btn.visible = not _events.is_empty()
		event_btn.button_pressed = not _events.is_empty()
	_ev_tick = 0.0
	_refresh_events()

static func _fmt_left(ms: int) -> String:
	var s := maxi(0, ms / 1000)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]

func _refresh_events() -> void:
	if event_btn == null or _events.is_empty():
		return
	var now := Time.get_ticks_msec()
	var lines: Array[String] = ["Sự kiện server đang diễn ra:"]
	for e in _events:
		var v = e["value"]
		var vs := ("x%s" % ("%g" % float(v))) if (v is float or v is int) else str(v)
		lines.append("• %s %s — còn %s" % [e["label"], vs, _fmt_left(int(e["ends_ms"]) - now)])
	event_btn.tooltip_text = "\n".join(lines)
	var first = _events[0]["value"]
	if _events.size() == 1 and (first is float or first is int):
		_event_lab.text = "x%s" % ("%g" % float(first))
	else:
		_event_lab.text = str(_events.size())

func _process(dt: float) -> void:
	if _events.is_empty():
		return
	_ev_tick += dt
	if _ev_tick >= 1.0:
		_ev_tick = 0.0
		var now := Time.get_ticks_msec()
		_events = _events.filter(func(e): return int(e["ends_ms"]) > now)   # hết hạn thì tự bỏ (server cũng gửi lại gói khi event kết thúc)
		if _events.is_empty():
			event_btn.visible = false
		else:
			_refresh_events()

## Server gửi {"op":"blessings"}: `count` = số mảnh 2..8 đang có (0..7), `names` = tên các mảnh (đã nối sẵn).
func set_blessings(count: int, names: String) -> void:
	_bless_count = count
	if bless_btn != null:
		bless_btn.button_pressed = count > 0
		bless_btn.tooltip_text = ("Blessing: %d/7\n%s" % [count, names]) if count > 0 else "Blessing: chưa có (mua ở các thầy tế trong 7 thành phố)"

func set_identity(nm: String, level: int, voc_name: String) -> void:
	name_lab.text = nm
	job_lab.text = voc_name
	if portrait != null:
		portrait.voc = VocSprite.voc_of_name(voc_name)   # avatar cắt từ sprite nhân vật
		portrait.icon_tex = UiAssets.class_tex(voc_name, "icon")   # icon nghề nếu có (assets/icons/classes/)
		portrait.queue_redraw()
	lvl_lab.text = "Lv.%d" % level

## Nhãn nhỏ đậm (HP / MP / ST) nằm sát mép trái trong thanh.
func _bar_tag(b: ProgressBar, t: String) -> void:
	var l := UiKit.lab_raw(t, 11, Color.WHITE)
	l.add_theme_font_override("font", UiKit.bold_font())
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	l.offset_left = 8

func set_hp(v: int, mx: int) -> void:
	hp.max_value = maxi(1, mx)
	hp.value = v
	hp_text.text = "%d/%d" % [v, maxi(1, mx)]

func set_mana(v: int, mx: int) -> void:
	mp.max_value = maxi(1, mx)
	mp.value = v
	mp_text.text = "%d/%d" % [v, maxi(1, mx)]

