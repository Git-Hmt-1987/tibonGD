extends Node2D
## BẢNG XEM TẤT CẢ HIỆU ỨNG: mở demo/vfx_gallery.tscn rồi F6.
## Cột trái liệt kê mọi hiệu ứng (lấy tự động từ vfx_defs.gd, thêm hiệu ứng mới là tự hiện):
##   1) Spell đơn (KINDS)   2) Spell vùng dạng sóng / dạng cầu (AREAS)
##   3) Sprite sheet lẻ (SHEETS)   4) Texture lẻ (tex/)   5) Chết bốc hơi
## Bấm tên = bắn ngay. Bấm chuột vào khu bên phải = bắn lại hiệu ứng đang chọn.
## Phím: Lên/Xuống = đổi mục, Space/Enter = bắn, P = tự chạy tuần tự tất cả, R = hồi sinh quái.
## Tên mục chính là khoá trong vfx_defs.gd -> ghi lại tên bạn chọn rồi gán cho spell ở vfx/VfxMap.gd.

const Mgr := preload("res://vfx_kit/vfx_manager.gd")
const Defs := preload("res://vfx_kit/vfx_defs.gd")
const LIST_W := 300.0

var fx: Node
var caster: Sprite2D
var monster: Sprite2D
var alive := true
var t := 0.0
var items: Array = []          # [{group, id, label}]
var btns: Array = []
var cur := 0
var info: Label
var autoplay := false
var _cx := 640.0


func _ready() -> void:
	fx = Mgr.new()
	add_child(fx)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.16, 0.13)
	bg.size = Vector2(3000, 2000)
	bg.z_index = -10
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	caster = _blob(Color(0.3, 0.5, 1.0))
	add_child(caster)
	_spawn_monster()
	_build_items()
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_select(0, false)
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest()


func _build_items() -> void:
	for k in Defs.KINDS.keys():
		items.append({"group": "single", "id": k, "label": "Đơn: " + k})
	for k in Defs.AREAS.keys():
		items.append({"group": "wave", "id": k, "label": "Vùng sóng: " + k})
	for k in Defs.AREAS.keys():
		items.append({"group": "ball", "id": k, "label": "Vùng cầu: " + k})
	for k in Defs.SHEETS.keys():
		items.append({"group": "sheet", "id": k, "label": "Sheet: " + k})
	var d := DirAccess.open(Defs.ROOT + "tex")
	var names: Array = []
	if d != null:
		for f in d.get_files():
			if f.ends_with(".png") or f.ends_with(".png.import"):
				var n := f.replace(".import", "").get_basename()
				if not names.has(n):
					names.append(n)
	names.sort()
	for n in names:
		items.append({"group": "tex", "id": n, "label": "Tex: " + n})
	items.append({"group": "death", "id": "death", "label": "Chết bốc hơi"})
	items.append({"group": "blood", "id": "blood", "label": "Máu văng"})


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var panel := PanelContainer.new()
	panel.position = Vector2.ZERO
	panel.custom_minimum_size = Vector2(LIST_W, 0)
	panel.size = Vector2(LIST_W, 720)
	panel.name = "ListPanel"
	cl.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	info = Label.new()
	info.text = ""
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(LIST_W - 20, 60)
	vb.add_child(info)
	var play := Button.new()
	play.text = "▶ Tự chạy tất cả (P)"
	play.pressed.connect(_toggle_auto)
	vb.add_child(play)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(LIST_W - 10, 560)
	vb.add_child(sc)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lv)
	var last := ""
	for i in items.size():
		var g: String = items[i]["group"]
		if g != last:
			last = g
			var h := Label.new()
			h.text = {"single": "— SPELL ĐƠN (bắn vào quái) —", "wave": "— SPELL VÙNG: SÓNG —",
				"ball": "— SPELL VÙNG: CẦU NỔ —", "sheet": "— SPRITE SHEET LẺ —",
				"tex": "— TEXTURE LẺ —", "death": "— KHÁC —"}.get(g, "")
			h.add_theme_color_override("font_color", Color(0.4, 0.55, 0.9))
			lv.add_child(h)
		var b := Button.new()
		b.text = items[i]["label"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select.bind(i, true))
		lv.add_child(b)
		btns.append(b)


func _layout() -> void:
	var vs := get_viewport_rect().size
	var panel := get_node_or_null("CanvasLayer/ListPanel")
	for c in get_children():
		if c is CanvasLayer and c.has_node("ListPanel"):
			c.get_node("ListPanel").size = Vector2(LIST_W, vs.y)
	var w := vs.x - LIST_W
	_cx = LIST_W + w * 0.5
	caster.position = Vector2(LIST_W + w * 0.2, vs.y * 0.5)
	if alive and is_instance_valid(monster):
		monster.position = Vector2(LIST_W + w * 0.75, vs.y * 0.5)


func _blob(c: Color) -> Sprite2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := x - 32.0
			var dy := y - 34.0
			if dx * dx / 900.0 + dy * dy / 760.0 < 1.0:
				img.set_pixel(x, y, c)
	for ex in [24, 40]:
		for oy in 3:
			for ox in 3:
				img.set_pixel(ex + ox, 27 + oy, Color.WHITE)
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	return s


func _spawn_monster() -> void:
	monster = _blob(Color(0.35, 0.75, 0.3))
	add_child(monster)
	alive = true
	_layout()


func _process(delta: float) -> void:
	t += delta
	if alive and is_instance_valid(monster):
		var vs := get_viewport_rect().size
		var w := vs.x - LIST_W
		monster.position = Vector2(LIST_W + w * 0.75 + sin(t * 1.3) * 60.0, vs.y * 0.5 + cos(t * 0.9) * 40.0)


func _select(i: int, fire: bool) -> void:
	cur = clampi(i, 0, items.size() - 1)
	for j in btns.size():
		btns[j].modulate = Color(1, 1, 0.5) if j == cur else Color.WHITE
	var it: Dictionary = items[cur]
	info.text = "Đang chọn: %s\nKhoá: \"%s\"  (nhóm %s)" % [it["label"], it["id"], it["group"]]
	if btns.size() > cur:
		btns[cur].grab_focus() if false else null
	if fire:
		_fire()


func _fire() -> void:
	if not alive and items[cur]["group"] != "death":
		_spawn_monster()
	var it: Dictionary = items[cur]
	var id: String = it["id"]
	var pos: Vector2 = monster.position if is_instance_valid(monster) else Vector2(_cx + 200, 360)
	var vs := get_viewport_rect().size
	match it["group"]:
		"single":
			fx.cast_single(id, caster.global_position + Vector2(26, -6), monster, {})
		"wave", "ball":
			var pts: Array = []
			var c := pos
			for ix in range(-2, 3):
				for iy in range(-2, 3):
					pts.append(c + Vector2(ix, iy) * 64.0)
			fx.cast_area(id, caster.position, pts, {"mode": "ball" if it["group"] == "ball" else "wave"})
		"sheet":
			fx._spawn_layer({"sheet": id, "size": 128.0, "additive": true}, fx, Vector2(_cx, vs.y * 0.5), Vector2.RIGHT)
			fx._spawn_layer({"sheet": id, "size": 128.0}, fx, Vector2(_cx + 220, vs.y * 0.5), Vector2.RIGHT)
		"tex":
			fx._spawn_layer({"tex": id, "size": 128.0, "additive": true, "life": 0.6}, fx, Vector2(_cx, vs.y * 0.5), Vector2.RIGHT)
			fx._spawn_layer({"tex": id, "size": 128.0, "life": 0.6}, fx, Vector2(_cx + 220, vs.y * 0.5), Vector2.RIGHT)
		"death":
			if alive:
				fx.death_evaporate(monster, {"free_original": true})
				alive = false
		"blood":
			fx._spawn_layer({"sheet": "blood_impact", "size": 64.0, "rot_rand": true}, fx, pos, Vector2.RIGHT)


func _toggle_auto() -> void:
	autoplay = not autoplay
	if autoplay:
		_run_all()


func _run_all() -> void:
	for i in items.size():
		if not autoplay:
			return
		_select(i, true)
		await get_tree().create_timer(1.4).timeout
	autoplay = false


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match (ev as InputEventKey).keycode:
			KEY_DOWN: _select(cur + 1, false)
			KEY_UP: _select(cur - 1, false)
			KEY_SPACE, KEY_ENTER: _fire()
			KEY_P: _toggle_auto()
			KEY_R:
				if not alive:
					_spawn_monster()
	elif ev is InputEventMouseButton and ev.pressed and ev.position.x > LIST_W:
		_fire()


func _autotest() -> void:
	await get_tree().create_timer(0.3).timeout
	for i in items.size():
		_select(i, true)
		await get_tree().create_timer(0.35).timeout
	print("GALLERY ITEMS: ", items.size())
	print("AUTOTEST DONE")
	get_tree().quit()
