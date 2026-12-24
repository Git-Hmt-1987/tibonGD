class_name SettingsPanel
extends PanelContainer
## Panel CÀI ĐẶT ĐỒ HỌA: chọn mức đồ họa theo sức máy (Cao / Vừa / Thấp) và bật/tắt từng lớp vẽ cho nhẹ máy yếu.
## Mở bằng phím Z hoặc icon btn_setting trong Panel nút (ActionDock). Cài đặt tự lưu (user://gfx.cfg) và nạp lại lần sau.
## Cùng phong cách các panel khác: header xanh + nút X, thân là thẻ sáng, bo góc nhỏ (5px), viền mảnh (2px).

signal changed(cfg: Dictionary)   # phát mỗi khi người chơi đổi; Main áp lên WorldView / VFX / nhãn FPS

const PANEL_W := 460.0
const PANEL_H := 400.0
const SAVE_PATH := "user://gfx.cfg"

## Mức đồ họa dựng sẵn. Chỉnh ở đây nếu muốn đổi cái gì tắt ở mức nào.
const PRESETS := {
	"high": {"trees": true, "props": true, "vfx": true},    # Cao: vẽ đầy đủ
	"mid": {"trees": true, "props": false, "vfx": true},    # Vừa: bỏ vật trang trí nhỏ (bụi, đá, ...)
	"low": {"trees": false, "props": false, "vfx": false},  # Thấp: bỏ cây, vật trang trí và hiệu ứng kỹ năng (máy yếu)
}
const PRESET_LABELS := {"high": "Cao", "mid": "Vừa", "low": "Thấp"}

var cfg := {"trees": true, "props": true, "vfx": true, "fps": true, "obst": true, "mobs": true, "exp_bar": true, "st_bar": true, "names": true}
var _tabs := {}      # preset -> Button
var _checks := {}    # khoá -> CheckButton
var _syncing := false


func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_center)
	UiKit.block_world(self)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	UiKit.head_sep(head)
	var t := UiKit.title("Cài đặt đồ họa", 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cb := Button.new()
	cb.text = "X"
	cb.pressed.connect(hide_panel)
	head.add_child(cb)
	var card := RowKit.card_box()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	body.add_child(UiKit.lab("Mức đồ họa", 14, Color(0.2, 0.2, 0.25)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	for p in ["high", "mid", "low"]:
		var b := RowKit.tab(PRESET_LABELS[p], false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_preset.bind(p))
		row.add_child(b)
		_tabs[p] = b
	var hint := UiKit.lab("Máy giật / FPS thấp: chọn Thấp. Máy mạnh: chọn Cao.", 12, Color(0.4, 0.4, 0.45))
	hint.add_theme_color_override("font_color", UiTheme.muted())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)

	body.add_child(HSeparator.new())
	body.add_child(UiKit.lab("Các lớp hiển thị", 14, Color(0.2, 0.2, 0.25)))
	var cols := HBoxContainer.new()   # 2 cột: [lớp vẽ trong map] | [thanh / chỉ số trên màn hình]
	cols.add_theme_constant_override("separation", 14)
	body.add_child(cols)
	var c1 := VBoxContainer.new()
	c1.add_theme_constant_override("separation", 6)
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c1)
	cols.add_child(VSeparator.new())
	var c2 := VBoxContainer.new()
	c2.add_theme_constant_override("separation", 6)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c2)
	_add_check(c1, "trees", "Cây")
	_add_check(c1, "props", "Trang trí")
	_add_check(c1, "vfx", "Kỹ năng")
	_add_check(c1, "obst", "Viền vật cản")
	_add_check(c1, "mobs", "Viền quái")
	_add_check(c2, "exp_bar", "Thanh Level")
	_add_check(c2, "st_bar", "Thanh Stamina")
	_add_check(c2, "fps", "Hiện FPS")
	_add_check(c2, "names", "Tên người chơi")
	var tip := UiKit.lab("Viền cam vật cản: thấy địa hình khi tắt cây / trang trí. Viền cam quái: vùng click trúng target.", 12, Color(0.4, 0.4, 0.45))
	tip.add_theme_color_override("font_color", UiTheme.muted())
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(tip)

	var foot := HBoxContainer.new()
	root.add_child(foot)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var close := RowKit.act_btn("Đóng", true, 80, "plain", 34)
	close.pressed.connect(hide_panel)
	foot.add_child(close)
	_load()
	_refresh_ui()


func _add_check(parent: Control, key: String, text: String) -> void:
	var c := CheckButton.new()
	c.text = text
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 14)
	c.add_theme_color_override("font_color", Color("#2b2a33"))
	c.add_theme_color_override("font_hover_color", Color("#2b2a33"))
	c.add_theme_color_override("font_pressed_color", Color("#2b2a33"))
	c.toggled.connect(_on_check.bind(key))
	parent.add_child(c)
	_checks[key] = c


func _on_preset(p: String) -> void:
	var pr: Dictionary = PRESETS[p]
	for k in pr:
		cfg[k] = pr[k]
	_commit()


func _on_check(on: bool, key: String) -> void:
	if _syncing:
		return
	cfg[key] = on
	_commit()


func _commit() -> void:
	_refresh_ui()
	_save()
	changed.emit(cfg)


## Mức đang khớp: nếu 3 lớp (cây / props / vfx) trùng một preset thì sáng nút đó, không thì không nút nào sáng (tùy chỉnh).
func current_preset() -> String:
	for p in PRESETS:
		var pr: Dictionary = PRESETS[p]
		var same := true
		for k in pr:
			if bool(cfg.get(k, true)) != bool(pr[k]):
				same = false
		if same:
			return p
	return ""


func _refresh_ui() -> void:
	_syncing = true
	var cur := current_preset()
	for p in _tabs:
		(_tabs[p] as Button).set_pressed_no_signal(p == cur)
	for k in _checks:
		(_checks[k] as CheckButton).set_pressed_no_signal(bool(cfg.get(k, true)))
	_syncing = false


func _save() -> void:
	var f := ConfigFile.new()
	for k in cfg:
		f.set_value("gfx", k, cfg[k])
	f.save(SAVE_PATH)


func _load() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE_PATH) != OK:
		if Mobile.is_mobile():   # lần đầu trên điện thoại: mặc định mức "Vừa" cho nhẹ máy
			for k in PRESETS["mid"]:
				cfg[k] = PRESETS["mid"][k]
		return
	for k in cfg.keys():
		cfg[k] = bool(f.get_value("gfx", k, cfg[k]))


func toggle() -> void:
	if visible:
		hide_panel()
	else:
		open_panel()


func open_panel() -> void:
	visible = true
	_center()
	call_deferred("_center")


func hide_panel() -> void:
	visible = false


func hide_silent() -> void:
	visible = false


func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)
