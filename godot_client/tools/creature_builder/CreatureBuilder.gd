class_name CreatureBuilder
extends Control
## CREATURE BUILDER (11/2026): dựng quái từ bộ phận rời, kiểu "cấy xương" 2D.
## Nạp bộ mảnh (parts.json + atlas.png do tools/part_extract.py tạo) -> đặt mảnh vào từng hướng (S/N/E/W), cha-con, điểm xoay, góc, tỉ lệ, lật,
## lớp, đổi màu -> tạo dáng cho từng clip (idle/walk/attack/cast/dead) -> lưu rig .json -> BAKE ra atlas đúng định dạng CreepSprite
## (sprites/creeps/<slug>/<slug>_atlas.png + .json) bằng tools/rig_bake.py (Python).
## Panel chỉ CHỈNH dữ liệu rig và xem trước; bản dựng cuối (xoay phóng mảnh -> ép pixel-art 1 phong cách) do rig_bake.py làm để kết quả luôn giống nhau.
## Chạy: mở CreatureBuilder.tscn rồi F6 (Run Current Scene). Định dạng rig: xem đầu tools/rig_bake.py.
## Phím tắt: chuột trái chọn/kéo mảnh · chuột giữa kéo để dịch canvas · lăn chuột = zoom · Q/E xoay -1/+1° (Shift: 5°) · phím mũi tên dịch 1 px (Shift: 5)
##           Delete xóa nút · Ctrl+D nhân bản · Ctrl+Z / Ctrl+Y hoàn tác / làm lại · Ctrl+S lưu rig · Space phát/dừng.

const DIRS := ["down", "up", "right", "left"]
const DIR_LABEL := {"down": "S · xuống", "up": "N · lên", "right": "E · phải", "left": "W · trái"}
const CLIPS := ["idle", "walk", "attack", "cast", "dead"]
const GROUND_MARGIN := 12.0
const CFG_PATH := "user://creature_builder.cfg"
const UNDO_MAX := 80

const TINT_SHADER := """
shader_type canvas_item;
uniform bool enabled = false;
uniform float hue_shift = 0.0;
uniform float sat_mul = 1.0;
uniform float val_mul = 1.0;
uniform float range_lo = 0.0;
uniform float range_hi = 360.0;
uniform float min_sat = 40.0;
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	vec4 col = texture(TEXTURE, UV);
	if (enabled) {
		vec3 hsv = rgb2hsv(col.rgb);
		float deg = hsv.x * 360.0;
		bool inr = range_lo <= range_hi ? (deg >= range_lo && deg <= range_hi) : (deg >= range_lo || deg <= range_hi);
		if (inr && hsv.y * 255.0 > min_sat) {
			hsv.x = fract(hsv.x + hue_shift / 360.0);
			hsv.y = clamp(hsv.y * sat_mul, 0.0, 1.0);
			hsv.z = clamp(hsv.z * val_mul, 0.0, 1.0);
			col.rgb = hsv2rgb(hsv);
		}
	}
	COLOR = col;
}
"""

# ------------------------------------------------------------------ dữ liệu
var rig: Dictionary = {}
var parts: Dictionary = {}          # tên mảnh -> {img: Image, tex: ImageTexture, w, h}
var part_names: Array = []
var parts_dir := ""
var rig_path := ""
var _dir := "down"
var _clip := "walk"
var _frame := 0
var _mode := 0                      # 0 = lắp ráp (sửa gốc), 1 = tạo dáng (sửa độ lệch từng khung)
var _variant := ""
var _sel := ""
var _playing := false
var _play_t := 0.0
var _syncing := false
var _tree_sync := false
var _undo: Array = []
var _redo: Array = []
var _undo_key := ""
var _undo_time := 0.0
var _zoom := 1.0
var _pan := Vector2.ZERO
var _panning := false
var _pan_last := Vector2.ZERO
var _dragging := false
var _drag_id := ""
var _drag_off := Vector2.ZERO
var _user_view := false            # true = người dùng đã tự zoom/dịch canvas: không tự "vừa khung" nữa
var _tint_shader: Shader
var _holders: Dictionary = {}       # id -> Node2D (điểm xoay của nút)
var _sprites: Dictionary = {}       # id -> Sprite2D
var _cfg := ConfigFile.new()

# ------------------------------------------------------------------ giao diện
var _canvas: Control
var _world: Node2D
var _grid: RigGrid
var _rig_root: Node2D
var _marker: SelMarker
var _status: Label
var _palette_box: GridContainer
var _palette_btns: Dictionary = {}
var _search: LineEdit
var _tree: Tree
var _name_edit: LineEdit
var _dir_btns: Dictionary = {}
var _mirror_opt: OptionButton
var _clip_opt: OptionButton
var _frames_spin: SpinBox
var _frame_slider: HSlider
var _frame_lab: Label
var _play_btn: Button
var _mode_opt: OptionButton
var _variant_opt: OptionButton
var _zoom_lab: Label
var _fd: FileDialog
var _fd_action := ""
var _tabs: TabContainer
# inspector nút
var _in_id: LineEdit
var _in_part: OptionButton
var _in_parent: OptionButton
var _in_spin: Dictionary = {}       # khóa -> SpinBox
var _in_flip: CheckBox
var _in_lock: CheckBox
var _in_tint_on: CheckBox
var _in_box: VBoxContainer
var _pose_lab: Label
# tab xuất
var _ex_spin: Dictionary = {}
var _py_edit: LineEdit
var _tools_edit: LineEdit
var _out_edit: LineEdit
var _slug_edit: LineEdit
var _out_custom := false
var _log: TextEdit
var _atlas_view: TextureRect
var _var_opt: OptionButton
var _var_spin: Dictionary = {}
var _var_name: LineEdit


const BUILDER_VERSION := "2026-11-10d"          # in ra Output khi chạy: thấy đúng số này là đang chạy bản mới nhất


func _ready() -> void:
	print("CreatureBuilder bản ", BUILDER_VERSION)
	_tint_shader = Shader.new()
	_tint_shader.code = TINT_SHADER
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_cfg.load(CFG_PATH)
	rig = _blank_rig()
	_build_ui()
	_refresh_all()
	var last_parts: String = str(_cfg.get_value("paths", "parts", ""))
	if last_parts != "" and FileAccess.file_exists(last_parts):
		if _load_parts(last_parts):
			var last_rig: String = str(_cfg.get_value("paths", "rig", ""))
			if last_rig != "" and FileAccess.file_exists(last_rig):
				_load_rig(last_rig)
	_status_msg("Sẵn sàng. Bấm 'Mở bộ mảnh' (parts.json) rồi bấm mảnh ở cột trái để thêm vào hướng đang chọn.")


# ------------------------------------------------------------------ rig: tạo/di chuyển/mặc định
func _blank_rig() -> Dictionary:
	return {
		"name": "creature", "canvas": [640, 480],
		"export": {"cell": 96, "base": 6, "fit": 0, "quant": "color", "colors": 16, "accent": 3, "qweight": "area", "scale": 0.5,
			"fps": {"idle": 2, "walk": 8, "attack": 10}, "attack_time": 0.5, "hit_center": [0, -0.4], "bake_scale": 0.5},
		"dirs": {"down": {"nodes": []}, "up": {"nodes": []}, "right": {"nodes": []}, "left": {"mirror": "right"}},
		"clips": {"idle": {"frames": 2, "nodes": {}}, "walk": {"frames": 5, "nodes": {}}, "attack": {"frames": 4, "nodes": {}},
			"dead": {"frames": 1, "dir": "down", "nodes": {}}},
		"variants": {},
	}


func _normalize(r: Dictionary) -> Dictionary:
	## Đưa rig bất kỳ (kể cả v1: không có clips, animation nằm trong node.anim) về dạng v2 đầy đủ khóa.
	var out := _blank_rig()
	for k in r.keys():
		out[k] = r[k]
	var base_ex: Dictionary = _blank_rig()["export"]
	var ex: Dictionary = out.get("export", {})
	for k in base_ex.keys():
		if not ex.has(k):
			ex[k] = base_ex[k]
	out["export"] = ex
	if not r.has("clips"):
		var walk := {"frames": int(r.get("frames", 5)), "nodes": {}}
		for dname in out["dirs"].keys():
			var d: Dictionary = out["dirs"][dname]
			for n in d.get("nodes", []):
				if n.has("anim"):
					walk["nodes"][str(n["id"])] = n["anim"]
					n.erase("anim")
		out["clips"] = {"idle": {"frames": 1, "nodes": {}}, "walk": walk, "attack": {"frames": 4, "nodes": {}},
			"dead": {"frames": 1, "dir": "down", "nodes": {}}}
		out.erase("frames")
	var dirs: Dictionary = out["dirs"]
	for dk in DIRS:
		if not dirs.has(dk):
			dirs[dk] = {"nodes": []} if dk != "left" else {"mirror": "right"}
		var dd: Dictionary = dirs[dk]
		if not dd.has("mirror") and not dd.has("nodes"):
			dd["nodes"] = []
	if not out.has("variants") or not (out["variants"] is Dictionary):
		out["variants"] = {}
	return out


func _clip_data(cname: String, create: bool) -> Dictionary:
	var clips: Dictionary = rig["clips"]
	if not clips.has(cname):
		if not create:
			return {}
		var defaults := {"idle": 2, "walk": 5, "attack": 4, "cast": 4, "dead": 1}
		var frames: int = int(defaults.get(cname, 1))
		clips[cname] = {"frames": frames, "nodes": {}}
		if cname == "dead":
			clips[cname]["dir"] = "down"
	var c: Dictionary = clips[cname]
	if not c.has("nodes"):
		c["nodes"] = {}
	return c


func _clip_frames() -> int:
	var c := _clip_data(_clip, false)
	return maxi(1, int(c.get("frames", 1)))


func _clip_fps() -> float:
	var fps: Dictionary = rig["export"].get("fps", {})
	return maxf(1.0, float(fps.get(_clip, 6.0)))


# ------------------------------------------------------------------ truy cập nút theo hướng đang xem
func _view_dir_key() -> String:
	var dirs: Dictionary = rig["dirs"]
	var d: Dictionary = dirs.get(_dir, {})
	var k := str(d.get("mirror", _dir)) if d.has("mirror") else _dir
	return k if dirs.has(k) else "down"


func _is_mirror() -> bool:
	var d: Dictionary = rig["dirs"].get(_dir, {})
	return d.has("mirror")


func _view_nodes() -> Array:
	var d: Dictionary = rig["dirs"].get(_view_dir_key(), {})
	return d.get("nodes", [])


func _node(id: String) -> Dictionary:
	for n in _view_nodes():
		if str(n.get("id", "")) == id:
			return n
	return {}


func _sel_node() -> Dictionary:
	return _node(_sel) if _sel != "" else {}


func _editable() -> bool:
	return not _is_mirror()


func _vec2(v, d := Vector2.ZERO) -> Vector2:
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	if v is float or v is int:
		return Vector2(float(v), float(v))
	return d


func _part_size(pname: String) -> Vector2:
	if parts.has(pname):
		return Vector2(float(parts[pname]["w"]), float(parts[pname]["h"]))
	return Vector2(64, 64)


func _chan_val(id: String, ch: String, f: int, dflt: float) -> float:
	var c := _clip_data(_clip, false)
	if c.is_empty():
		return dflt
	var nd: Dictionary = c.get("nodes", {})
	if not nd.has(id):
		return dflt
	var arr = nd[id].get(ch)
	if arr == null:
		return dflt
	if arr is Array:
		if arr.is_empty():
			return dflt
		return float(arr[mini(f, arr.size() - 1)])
	return float(arr)


func _set_chan(id: String, ch: String, f: int, v: float) -> void:
	var c := _clip_data(_clip, true)
	var nodes: Dictionary = c["nodes"]
	if not nodes.has(id):
		nodes[id] = {}
	var d: Dictionary = nodes[id]
	var n := maxi(1, int(c.get("frames", 1)))
	var dflt := 1.0 if ch == "scale" else 0.0
	var arr: Array = []
	for i in n:
		arr.append(_chan_val(id, ch, i, dflt))
	arr[clampi(f, 0, n - 1)] = v
	d[ch] = arr
	var all_def := true
	for x in arr:
		if absf(float(x) - dflt) > 0.0001:
			all_def = false
	if all_def:
		d.erase(ch)
	if d.is_empty():
		nodes.erase(id)


func _would_cycle(id: String, new_parent: String) -> bool:
	## đặt cha của `id` là `new_parent` có tạo vòng lặp không (new_parent là chính nó hoặc con cháu của nó)
	var cur := new_parent
	var guard := 0
	while cur != "" and guard < 200:
		if cur == id:
			return true
		cur = str(_node(cur).get("parent", ""))
		guard += 1
	return false


# ------------------------------------------------------------------ hoàn tác
func _snap() -> String:
	return JSON.stringify(rig)


func _push_undo(key := "") -> void:
	## key != "": gộp các thay đổi liên tiếp cùng khóa trong 1 giây thành 1 bước hoàn tác (kéo chuột, gõ số).
	var now := Time.get_ticks_msec() / 1000.0
	if key != "" and key == _undo_key and now - _undo_time < 1.0:
		_undo_time = now
		return
	_undo_key = key
	_undo_time = now
	_undo.append(_snap())
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_redo.clear()


func _restore(txt: String) -> void:
	var data = JSON.parse_string(txt)
	if data is Dictionary:
		rig = _normalize(data)
		if _sel != "" and _node(_sel).is_empty():
			_sel = ""
		_refresh_all()


func _do_undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(_snap())
	_restore(_undo.pop_back())
	_undo_key = ""


func _do_redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(_snap())
	_restore(_redo.pop_back())
	_undo_key = ""


# ------------------------------------------------------------------ xây giao diện
func _lab(text: String, font_size := 12, col := Color(0.85, 0.9, 1.0)) -> Label:
	return UiKit.lab(text, font_size, col)


func _btn(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _spin(lo: float, hi: float, step: float, suffix := "") -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.allow_greater = false
	s.allow_lesser = false
	s.suffix = suffix
	s.custom_minimum_size = Vector2(58, 0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func _row(parent: Control, text: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	parent.add_child(r)
	var l := _lab(text, 11)
	l.custom_minimum_size = Vector2(68, 0)
	r.add_child(l)
	return r


func _panel(parent: Control, w: float) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.panel_style())
	pc.custom_minimum_size = Vector2(w, 0)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	return v


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)
	# --- thanh trên
	var top := HFlowContainer.new()                  # tự xuống dòng khi cửa sổ hẹp (không còn bị cắt)
	top.add_theme_constant_override("h_separation", 6)
	top.add_theme_constant_override("v_separation", 4)
	root.add_child(top)
	top.add_child(UiKit.title("CREATURE BUILDER", 14))
	top.add_child(_btn("Mới", _on_new, "Rig trống (giữ bộ mảnh đang mở)"))
	top.add_child(_btn("Mở bộ mảnh…", func(): _pick_file("open_parts", FileDialog.FILE_MODE_OPEN_FILE, ["*.json ; parts.json"]), "Chọn parts.json do part_extract.py tạo"))
	top.add_child(_btn("Mở rig…", func(): _pick_file("open_rig", FileDialog.FILE_MODE_OPEN_FILE, ["*.json ; rig .json"])))
	top.add_child(_btn("Lưu", _on_save, "Ctrl+S"))
	top.add_child(_btn("Lưu thành…", func(): _pick_file("save_rig", FileDialog.FILE_MODE_SAVE_FILE, ["*.json ; rig .json"])))
	top.add_child(_lab("Tên quái:", 12))
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(160, 0)
	_name_edit.text_changed.connect(_on_name_changed)
	top.add_child(_name_edit)
	top.add_child(_btn("BAKE ra game", _go_export_tab, "Mở tab 'Xuất game'"))
	# --- thân: trái | canvas | phải
	## Hai thanh kéo lồng nhau: [mảnh] | [canvas + thanh dưới] | [nút / xuất game]. Kéo vạch giữa các cột để đổi độ rộng.
	var split_a := HSplitContainer.new()
	split_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_a.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split_a)
	_build_palette(split_a)
	var split_b := HSplitContainer.new()
	split_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_a.add_child(split_b)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 4)
	split_b.add_child(mid)
	_build_canvas(mid)
	_build_timeline(mid)
	_build_right(split_b)
	split_b.split_offset = -60                         # cột phải rộng hơn mặc định một chút; kéo vạch để chỉnh tiếp
	_status = _lab("", 11, Color(0.75, 0.85, 0.95))
	_status.clip_text = true
	root.add_child(_status)
	# hộp thoại chọn file
	_fd = FileDialog.new()
	_fd.access = FileDialog.ACCESS_FILESYSTEM
	_fd.file_selected.connect(_on_fd_file)
	_fd.dir_selected.connect(_on_fd_dir)
	add_child(_fd)


func _build_palette(parent: Control) -> void:
	var v := _panel(parent, 236)
	v.add_child(UiKit.title("MẢNH", 13))
	_search = LineEdit.new()
	_search.placeholder_text = "Tìm mảnh..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): _filter_palette())
	v.add_child(_search)
	v.add_child(_lab("Bấm 1 mảnh để thêm vào hướng đang chọn (làm con của nút đang chọn nếu bật ô dưới).", 10, Color(0.6, 0.7, 0.8)))
	var chk := CheckBox.new()
	chk.text = "Thêm làm con của nút đang chọn"
	chk.name = "AddAsChild"
	chk.button_pressed = true
	v.add_child(chk)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_palette_box = GridContainer.new()
	_palette_box.columns = 3
	_palette_box.add_theme_constant_override("h_separation", 4)
	_palette_box.add_theme_constant_override("v_separation", 4)
	sc.add_child(_palette_box)


func _build_canvas(parent: Control) -> void:
	_canvas = Control.new()
	_canvas.clip_contents = true
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(260, 220)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.resized.connect(_on_canvas_resized)
	var bg := ColorRect.new()
	bg.color = Color(0.17, 0.18, 0.22)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(bg)
	_world = Node2D.new()
	_canvas.add_child(_world)
	_grid = RigGrid.new()
	_world.add_child(_grid)
	_rig_root = Node2D.new()
	_world.add_child(_rig_root)
	_marker = SelMarker.new()
	parent.add_child(_canvas)


func _build_timeline(parent: Control) -> void:
	var v := _panel(parent, 0)
	parent.move_child(v.get_parent(), parent.get_child_count() - 1)
	var r1 := HFlowContainer.new()
	r1.add_theme_constant_override("h_separation", 6)
	r1.add_theme_constant_override("v_separation", 4)
	v.add_child(r1)
	r1.add_child(_lab("Hướng:", 12))
	var grp := ButtonGroup.new()
	for dk in DIRS:
		var b := Button.new()
		b.text = DIR_LABEL[dk]
		b.toggle_mode = true
		b.button_group = grp
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _set_dir(dk))
		r1.add_child(b)
		_dir_btns[dk] = b
	r1.add_child(_lab("Hướng này:", 12))
	_mirror_opt = OptionButton.new()
	_mirror_opt.item_selected.connect(_on_mirror_selected)
	r1.add_child(_mirror_opt)
	r1.add_child(_lab("Chế độ:", 12))
	_mode_opt = OptionButton.new()
	_mode_opt.add_item("Lắp ráp (sửa gốc)")
	_mode_opt.add_item("Tạo dáng (sửa khung)")
	_mode_opt.item_selected.connect(_on_mode_selected)
	r1.add_child(_mode_opt)
	r1.add_child(_lab("Màu:", 12))
	_variant_opt = OptionButton.new()
	_variant_opt.item_selected.connect(_on_variant_selected)
	r1.add_child(_variant_opt)
	var r2 := HFlowContainer.new()
	r2.add_theme_constant_override("h_separation", 6)
	r2.add_theme_constant_override("v_separation", 4)
	v.add_child(r2)
	r2.add_child(_lab("Clip:", 12))
	_clip_opt = OptionButton.new()
	for c in CLIPS:
		_clip_opt.add_item(c)
	_clip_opt.item_selected.connect(func(i): _set_clip(CLIPS[i]))
	r2.add_child(_clip_opt)
	r2.add_child(_lab("Số khung:", 12))
	_frames_spin = _spin(1, 12, 1)
	_frames_spin.custom_minimum_size = Vector2(70, 0)
	_frames_spin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_frames_spin.value_changed.connect(_on_frames_changed)
	r2.add_child(_frames_spin)
	r2.add_child(_btn("◀", func(): _goto_frame(_frame - 1), "Khung trước"))
	_frame_slider = HSlider.new()
	_frame_slider.min_value = 0
	_frame_slider.max_value = 4
	_frame_slider.step = 1
	_frame_slider.custom_minimum_size = Vector2(160, 0)
	_frame_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame_slider.value_changed.connect(_on_slider_changed)
	r2.add_child(_frame_slider)
	r2.add_child(_btn("▶", func(): _goto_frame(_frame + 1), "Khung sau"))
	_frame_lab = _lab("Khung 1/5", 12)
	_frame_lab.custom_minimum_size = Vector2(86, 0)
	r2.add_child(_frame_lab)
	_play_btn = _btn("Phát", _toggle_play, "Space")
	r2.add_child(_play_btn)
	r2.add_child(_lab("Zoom:", 12))
	_zoom_lab = _lab("100%", 12)
	r2.add_child(_zoom_lab)
	r2.add_child(_btn("Vừa", _on_fit_pressed, "Zoom vừa khung dựng"))


func _build_right(parent: Control) -> void:
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(330, 0)
	_tabs.size_flags_horizontal = Control.SIZE_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(_tabs)
	var t1 := _scroll_tab("Nút")
	_build_node_tab(t1)
	var t2 := _scroll_tab("Xuất game")
	_build_export_tab(t2)


func _scroll_tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	sc.add_child(v)
	return v


func _build_node_tab(v: VBoxContainer) -> void:
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.custom_minimum_size = Vector2(0, 170)
	_tree.item_selected.connect(_on_tree_selected)
	v.add_child(_tree)
	var br := HFlowContainer.new()
	v.add_child(br)
	br.add_child(_btn("Xóa", _on_delete, "Delete"))
	br.add_child(_btn("Nhân bản", _on_duplicate, "Ctrl+D"))
	br.add_child(_btn("Lên lớp", func(): _bump_z(1), "z + 1: vẽ sau (trên)"))
	br.add_child(_btn("Xuống lớp", func(): _bump_z(-1), "z - 1: vẽ trước (dưới)"))
	_in_box = VBoxContainer.new()
	_in_box.add_theme_constant_override("separation", 4)
	v.add_child(_in_box)
	var r := _row(_in_box, "id")
	_in_id = LineEdit.new()
	_in_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_in_id.text_submitted.connect(_on_id_submitted)
	r.add_child(_in_id)
	r = _row(_in_box, "Mảnh")
	_in_part = OptionButton.new()
	_in_part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_in_part.item_selected.connect(_on_part_selected)
	r.add_child(_in_part)
	r = _row(_in_box, "Nút cha")
	_in_parent = OptionButton.new()
	_in_parent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_in_parent.item_selected.connect(_on_parent_selected)
	r.add_child(_in_parent)
	_in_box.add_child(_lab("GỐC (lắp ráp) · pos tính từ điểm xoay của cha (không cha: từ chân giữa-đáy)", 10, Color(0.6, 0.7, 0.8)))
	r = _row(_in_box, "Vị trí x, y")
	r.add_child(_make_spin("pos_x", -3000, 3000, 0.5))
	r.add_child(_make_spin("pos_y", -3000, 3000, 0.5))
	r = _row(_in_box, "Điểm xoay")
	r.add_child(_make_spin("pv_x", 0, 1, 0.01))
	r.add_child(_make_spin("pv_y", 0, 1, 0.01))
	var pr := HFlowContainer.new()
	_in_box.add_child(pr)
	pr.add_child(_btn("Giữa", func(): _set_pivot(0.5, 0.5)))
	pr.add_child(_btn("Đáy", func(): _set_pivot(0.5, 1.0)))
	pr.add_child(_btn("Đỉnh", func(): _set_pivot(0.5, 0.0)))
	pr.add_child(_btn("Trái", func(): _set_pivot(0.0, 0.5)))
	pr.add_child(_btn("Phải", func(): _set_pivot(1.0, 0.5)))
	r = _row(_in_box, "Xoay (độ)")
	r.add_child(_make_spin("rot", -720, 720, 0.5))
	r = _row(_in_box, "Tỉ lệ x, y")
	r.add_child(_make_spin("sc_x", 0.05, 6, 0.01))
	r.add_child(_make_spin("sc_y", 0.05, 6, 0.01))
	_in_lock = CheckBox.new()
	_in_lock.text = "Khóa tỉ lệ x = y"
	_in_lock.button_pressed = true
	_in_box.add_child(_in_lock)
	r = _row(_in_box, "Lớp z")
	r.add_child(_make_spin("z", -40, 40, 1))
	_in_flip = CheckBox.new()
	_in_flip.text = "Lật ngang"
	_in_flip.toggled.connect(func(on): _on_node_flag("flip", on))
	r.add_child(_in_flip)
	_in_tint_on = CheckBox.new()
	_in_tint_on.text = "Đổi màu riêng cho mảnh này (HSV)"
	_in_tint_on.toggled.connect(func(on): _on_node_flag("tint", on))
	_in_box.add_child(_in_tint_on)
	r = _row(_in_box, "Hue · Sat · Val")
	r.add_child(_make_spin("t_hue", -180, 180, 1))
	r.add_child(_make_spin("t_sat", 0, 3, 0.05))
	r.add_child(_make_spin("t_val", 0, 3, 0.05))
	r = _row(_in_box, "Dải·Sat min")
	r.add_child(_make_spin("t_lo", 0, 360, 1))
	r.add_child(_make_spin("t_hi", 0, 360, 1))
	r.add_child(_make_spin("t_min", 0, 255, 1))
	var sep := HSeparator.new()
	_in_box.add_child(sep)
	_pose_lab = _lab("DÁNG khung 1 của clip walk (độ lệch cộng thêm vào gốc)", 11, Color(1.0, 0.9, 0.6))
	_in_box.add_child(_pose_lab)
	r = _row(_in_box, "Dịch dx, dy")
	r.add_child(_make_spin("dx", -1500, 1500, 0.5))
	r.add_child(_make_spin("dy", -1500, 1500, 0.5))
	r = _row(_in_box, "Xoay · nhân")
	r.add_child(_make_spin("drot", -720, 720, 0.5))
	r.add_child(_make_spin("dsc", 0.05, 6, 0.01))
	var pb := HFlowContainer.new()
	_in_box.add_child(pb)
	pb.add_child(_btn("Xóa dáng khung này", _pose_clear, "Đưa nút về gốc ở khung hiện tại"))
	pb.add_child(_btn("Chép từ khung trước", _pose_copy_prev, "Sao chép độ lệch của khung trước sang khung này (cho nút đang chọn)"))
	pb.add_child(_btn("Chép sang mọi khung", _pose_copy_all, "Đặt mọi khung của clip bằng khung này (cho nút đang chọn)"))


func _make_spin(key: String, lo: float, hi: float, step: float) -> SpinBox:
	var s := _spin(lo, hi, step)
	s.value_changed.connect(func(v): _on_spin(key, v))
	_in_spin[key] = s
	return s


func _build_export_tab(v: VBoxContainer) -> void:
	v.add_child(UiKit.title("CANVAS DỰNG", 13))
	var r := _row(v, "Canvas W, H")
	r.add_child(_make_ex_spin("cw", 128, 2048, 1))
	r.add_child(_make_ex_spin("ch", 128, 2048, 1))
	v.add_child(_lab("Ô dựng (px nguồn). Chân giữa-đáy; con vật phải nằm trọn trong ô ở mọi khung.", 10, Color(0.6, 0.7, 0.8)))
	v.add_child(UiKit.title("ATLAS GAME", 13))
	r = _row(v, "Ô (cell) px")
	r.add_child(_make_ex_spin("cell", 32, 256, 1))
	r.add_child(_lab("Chân cách đáy", 11))
	r.add_child(_make_ex_spin("base", 0, 40, 1))
	r = _row(v, "Số màu · nhấn")
	r.add_child(_make_ex_spin("colors", 4, 32, 1))
	r.add_child(_make_ex_spin("accent", 0, 8, 1))
	r = _row(v, "Dựng ở (x)")
	r.add_child(_make_ex_spin("bake_scale", 0.25, 1.0, 0.05))
	r.add_child(_lab("Scale game", 11))
	r.add_child(_make_ex_spin("scale", 0.1, 3.0, 0.05))
	r = _row(v, "FPS i/w/a")
	r.add_child(_make_ex_spin("fps_idle", 1, 30, 1))
	r.add_child(_make_ex_spin("fps_walk", 1, 30, 1))
	r.add_child(_make_ex_spin("fps_attack", 1, 30, 1))
	r = _row(v, "Đánh (giây)")
	r.add_child(_make_ex_spin("attack_time", 0.1, 3.0, 0.05))
	r.add_child(_lab("Tâm trúng y", 11))
	r.add_child(_make_ex_spin("hit_y", -2, 1, 0.05))
	v.add_child(UiKit.title("BIẾN THỂ MÀU", 13))
	r = _row(v, "Biến thể")
	_var_opt = OptionButton.new()
	_var_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_var_opt.item_selected.connect(func(_i): _sync_variant_fields())
	r.add_child(_var_opt)
	r.add_child(_btn("Xóa", _var_delete))
	r = _row(v, "Hue · Sat · Val")
	r.add_child(_make_var_spin("hue", -180, 180, 1))
	r.add_child(_make_var_spin("sat", 0, 3, 0.05))
	r.add_child(_make_var_spin("val", 0, 3, 0.05))
	r = _row(v, "Dải·Sat min")
	r.add_child(_make_var_spin("lo", 0, 360, 1))
	r.add_child(_make_var_spin("hi", 0, 360, 1))
	r.add_child(_make_var_spin("min_sat", 0, 255, 1))
	r = _row(v, "Thêm mới")
	_var_name = LineEdit.new()
	_var_name.placeholder_text = "tên (fire, ice...)"
	_var_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(_var_name)
	r.add_child(_btn("Thêm", _var_add))
	v.add_child(UiKit.title("CHẠY BAKE (Python)", 13))
	r = _row(v, "Python")
	_py_edit = LineEdit.new()
	_py_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_py_edit.text = str(_cfg.get_value("paths", "python", "python" if OS.get_name() == "Windows" else "python3"))
	r.add_child(_py_edit)
	r = _row(v, "Thư mục tools")
	_tools_edit = LineEdit.new()
	_tools_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools_edit.text = str(_cfg.get_value("paths", "tools", ProjectSettings.globalize_path("res://tools/creature_kit/tools")))
	r.add_child(_tools_edit)
	r.add_child(_btn("…", func(): _pick_dir("pick_tools")))
	r = _row(v, "Slug (tên file)")
	_slug_edit = LineEdit.new()
	_slug_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slug_edit.tooltip_text = "Trùng tên quái viết thường, '_' thay khoảng trắng (CreepSprite.slug). Biến thể màu: đặt slug riêng, vd fire_dragon"
	_slug_edit.text_changed.connect(_on_slug_changed)
	r.add_child(_slug_edit)
	r = _row(v, "Thư mục xuất")
	_out_edit = LineEdit.new()
	_out_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_out_edit.text_changed.connect(_on_out_changed)
	r.add_child(_out_edit)
	r.add_child(_btn("…", func(): _pick_dir("pick_out")))
	var bb := HFlowContainer.new()
	v.add_child(bb)
	bb.add_child(_btn("BAKE ra game", func(): _bake(), "Lưu rig rồi chạy tools/rig_bake.py --game-out. Màu = biến thể đang chọn ở thanh dưới canvas"))
	bb.add_child(_btn("Mở thư mục xuất", func(): OS.shell_open(_out_edit.text), ""))
	bb.add_child(_btn("Xem atlas", func(): _show_atlas()))
	_log = TextEdit.new()
	_log.editable = false
	_log.custom_minimum_size = Vector2(0, 150)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_log)
	_atlas_view = TextureRect.new()
	_atlas_view.custom_minimum_size = Vector2(0, 220)
	_atlas_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_atlas_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_atlas_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(_atlas_view)


func _make_ex_spin(key: String, lo: float, hi: float, step: float) -> SpinBox:
	var s := _spin(lo, hi, step)
	s.value_changed.connect(func(val): _on_ex_spin(key, val))
	_ex_spin[key] = s
	return s


func _make_var_spin(key: String, lo: float, hi: float, step: float) -> SpinBox:
	var s := _spin(lo, hi, step)
	s.value_changed.connect(func(val): _on_var_spin(key, val))
	_var_spin[key] = s
	return s


# ------------------------------------------------------------------ làm mới toàn bộ
func _refresh_all() -> void:
	_syncing = true
	_name_edit.text = str(rig.get("name", ""))
	if _slug_edit != null and _slug_edit.text == "":
		_slug_edit.text = _slugify(str(rig.get("name", "creature")))
	for dk in DIRS:
		(_dir_btns[dk] as Button).button_pressed = dk == _dir
	_clip_opt.select(maxi(0, CLIPS.find(_clip)))
	_mode_opt.select(_mode)
	_syncing = false
	_refresh_mirror_opt()
	_refresh_variant_opts()
	_refresh_part_opts()
	_sync_export_fields()
	_sync_clip_fields()
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()
	if _canvas != null and _canvas.size.x > 10 and not _user_view:
		_fit_view()
	_auto_out()


func _slugify(s: String) -> String:
	return s.strip_edges().to_lower().replace(" ", "_")


func _auto_out() -> void:
	if _out_edit != null and not _out_custom:
		_out_edit.text = ProjectSettings.globalize_path("res://sprites/creeps/" + _slugify(_slug_edit.text))


func _status_msg(t: String) -> void:
	if _status != null:
		_status.text = t


# ------------------------------------------------------------------ palette mảnh
func _refresh_palette() -> void:
	for c in _palette_box.get_children():
		c.queue_free()
	_palette_btns.clear()
	for pname in part_names:
		var b := Button.new()
		b.custom_minimum_size = Vector2(66, 66)
		b.icon = parts[pname]["tex"]
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = "%s (%dx%d)" % [pname, int(parts[pname]["w"]), int(parts[pname]["h"])]
		b.focus_mode = Control.FOCUS_NONE
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.pressed.connect(func(): _add_node(pname))
		_palette_box.add_child(b)
		_palette_btns[pname] = b
	_filter_palette()


func _filter_palette() -> void:
	var q := _search.text.strip_edges().to_lower() if _search != null else ""
	for pname in _palette_btns.keys():
		(_palette_btns[pname] as Button).visible = q == "" or str(pname).to_lower().contains(q)


func _refresh_part_opts() -> void:
	_in_part.clear()
	for pname in part_names:
		_in_part.add_item(str(pname))


# ------------------------------------------------------------------ thêm/xóa/sửa nút
func _unique_id(base: String) -> String:
	var ids := {}
	for n in _nodes_all():
		ids[str(n.get("id", ""))] = true
	var id := base
	var i := 2
	while ids.has(id):
		id = "%s_%d" % [base, i]
		i += 1
	return id


func _nodes_all() -> Array:
	return _view_nodes()


func _add_node(pname: String) -> void:
	if not _editable():
		_status_msg("Hướng %s đang lật từ hướng khác: chọn 'Dựng riêng' ở ô 'Hướng này' hoặc chuyển sang hướng gốc để thêm mảnh." % DIR_LABEL[_dir])
		return
	_push_undo()
	var nodes: Array = _view_nodes()
	var as_child := true
	var chk := find_child("AddAsChild", true, false) as CheckBox
	if chk != null:
		as_child = chk.button_pressed
	var n := {"id": _unique_id(pname), "part": pname, "pos": [0, -8], "pivot": [0.5, 1.0], "rot": 0, "scale": 1, "flip": false, "z": 0}
	if as_child and _sel != "":
		n["parent"] = _sel
		n["pos"] = [0, 0]
		n["pivot"] = [0.5, 0.5]
		n["z"] = int(_sel_node().get("z", 0)) + 1
	nodes.append(n)
	_sel = str(n["id"])
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()
	_status_msg("Đã thêm '%s'. Kéo trên canvas để đặt vị trí, chỉnh điểm xoay ở cột phải." % _sel)


func _on_delete() -> void:
	if _sel == "" or not _editable():
		return
	_push_undo()
	var nodes: Array = _view_nodes()
	var gone := {}
	gone[_sel] = true
	var changed := true
	while changed:                                   # xóa luôn con cháu
		changed = false
		for n in nodes:
			if not gone.has(str(n["id"])) and gone.has(str(n.get("parent", ""))):
				gone[str(n["id"])] = true
				changed = true
	var keep: Array = []
	for n in nodes:
		if not gone.has(str(n["id"])):
			keep.append(n)
	var d: Dictionary = rig["dirs"][_view_dir_key()]
	d["nodes"] = keep
	_sel = ""
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _on_duplicate() -> void:
	if _sel == "" or not _editable():
		return
	_push_undo()
	var src := _sel_node()
	if src.is_empty():
		return
	var n: Dictionary = src.duplicate(true)
	n["id"] = _unique_id(str(src["id"]))
	var p := _vec2(src.get("pos", [0, 0]))
	n["pos"] = [p.x + 10, p.y + 10]
	(_view_nodes() as Array).append(n)
	_sel = str(n["id"])
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _bump_z(d: int) -> void:
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo("z")
	n["z"] = int(n.get("z", 0)) + d
	_rebuild_scene()
	_sync_inspector()


func _set_pivot(x: float, y: float) -> void:
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo()
	# giữ nguyên vị trí hình: dời pos bù theo thay đổi điểm xoay (chỉ đúng khi nút chưa xoay/phóng; khi đó người dùng chỉnh lại pos)
	n["pivot"] = [x, y]
	_apply_frame()
	_sync_inspector()


func _on_id_submitted(txt: String) -> void:
	var n := _sel_node()
	var nid := txt.strip_edges()
	if n.is_empty() or nid == "" or not _editable():
		return
	var old := str(n["id"])
	if nid == old:
		return
	for o in _view_nodes():
		if str(o.get("id", "")) == nid:
			_status_msg("id '%s' đã tồn tại trong hướng này." % nid)
			_sync_inspector()
			return
	_push_undo()
	n["id"] = nid
	for o in _view_nodes():
		if str(o.get("parent", "")) == old:
			o["parent"] = nid
	var clips: Dictionary = rig["clips"]
	var other_uses := false
	for dk in rig["dirs"].keys():
		if dk == _view_dir_key():
			continue
		for o in (rig["dirs"][dk] as Dictionary).get("nodes", []):
			if str(o.get("id", "")) == old:
				other_uses = true
	for cn in clips.keys():
		var nd: Dictionary = clips[cn].get("nodes", {})
		if nd.has(old):
			nd[nid] = (nd[old] as Dictionary).duplicate(true)
			if not other_uses:
				nd.erase(old)
	_sel = nid
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _on_part_selected(i: int) -> void:
	if _syncing:
		return
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo()
	n["part"] = _in_part.get_item_text(i)
	_rebuild_scene()
	_sync_inspector()


func _on_parent_selected(i: int) -> void:
	if _syncing:
		return
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	var np := "" if i == 0 else _in_parent.get_item_text(i)
	if np != "" and _would_cycle(str(n["id"]), np):
		_status_msg("Không thể đặt con cháu làm cha (tạo vòng lặp).")
		_sync_inspector()
		return
	_push_undo()
	if np == "":
		n.erase("parent")
	else:
		n["parent"] = np
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _on_node_flag(key: String, on: bool) -> void:
	if _syncing:
		return
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo()
	if key == "flip":
		n["flip"] = on
	elif key == "tint":
		if on:
			n["tint"] = {"hue": 0, "sat": 1.0, "val": 1.0, "range": [0, 360], "min_sat": 40}
		else:
			n.erase("tint")
		_rebuild_scene()
	_apply_frame()
	_sync_inspector()


func _on_spin(key: String, v: float) -> void:
	if _syncing:
		return
	var n := _sel_node()
	if n.is_empty():
		return
	if key in ["dx", "dy", "drot", "dsc"]:
		_push_undo("pose:" + key)
		var ch := {"dx": "dx", "dy": "dy", "drot": "rot", "dsc": "scale"}[key] as String
		_set_chan(_sel, ch, _frame, v)
		_apply_frame()
		return
	if not _editable():
		return
	_push_undo("spin:" + key)
	match key:
		"pos_x":
			n["pos"] = [v, _vec2(n.get("pos", [0, 0])).y]
		"pos_y":
			n["pos"] = [_vec2(n.get("pos", [0, 0])).x, v]
		"pv_x":
			n["pivot"] = [v, _vec2(n.get("pivot", [0.5, 0.5])).y]
		"pv_y":
			n["pivot"] = [_vec2(n.get("pivot", [0.5, 0.5])).x, v]
		"rot":
			n["rot"] = v
		"sc_x", "sc_y":
			var sc := _vec2(n.get("scale", 1), Vector2.ONE)
			if key == "sc_x":
				sc.x = v
				if _in_lock.button_pressed:
					sc.y = v
			else:
				sc.y = v
				if _in_lock.button_pressed:
					sc.x = v
			n["scale"] = [sc.x, sc.y]
			_syncing = true
			(_in_spin["sc_x"] as SpinBox).value = sc.x
			(_in_spin["sc_y"] as SpinBox).value = sc.y
			_syncing = false
		"z":
			n["z"] = int(v)
			_rebuild_scene()
		"t_hue", "t_sat", "t_val", "t_lo", "t_hi", "t_min":
			var t: Dictionary = n.get("tint", {})
			if t.is_empty():
				return
			var rg: Array = t.get("range", [0, 360])
			match key:
				"t_hue":
					t["hue"] = v
				"t_sat":
					t["sat"] = v
				"t_val":
					t["val"] = v
				"t_lo":
					t["range"] = [v, float(rg[1])]
				"t_hi":
					t["range"] = [float(rg[0]), v]
				"t_min":
					t["min_sat"] = v
			n["tint"] = t
			_rebuild_scene()
	_apply_frame()


# ------------------------------------------------------------------ dáng (độ lệch theo khung)
func _pose_clear() -> void:
	if _sel == "":
		return
	_push_undo()
	for ch in ["dx", "dy", "rot", "scale"]:
		_set_chan(_sel, ch, _frame, 1.0 if ch == "scale" else 0.0)
	_apply_frame()
	_sync_inspector()


func _pose_copy_prev() -> void:
	if _sel == "" or _frame <= 0:
		return
	_push_undo()
	for ch in ["dx", "dy", "rot", "scale"]:
		_set_chan(_sel, ch, _frame, _chan_val(_sel, ch, _frame - 1, 1.0 if ch == "scale" else 0.0))
	_apply_frame()
	_sync_inspector()


func _pose_copy_all() -> void:
	if _sel == "":
		return
	_push_undo()
	var vals := {}
	for ch in ["dx", "dy", "rot", "scale"]:
		vals[ch] = _chan_val(_sel, ch, _frame, 1.0 if ch == "scale" else 0.0)
	for f in _clip_frames():
		for ch in vals.keys():
			_set_chan(_sel, ch, f, float(vals[ch]))
	_apply_frame()
	_sync_inspector()


# ------------------------------------------------------------------ hướng / clip / khung
func _set_dir(dk: String) -> void:
	_dir = dk
	if _clip == "dead":
		var dead_clip := _clip_data("dead", true)
		dead_clip["dir"] = dk
	if _sel != "" and _node(_sel).is_empty():
		_sel = ""
	_refresh_mirror_opt()
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _refresh_mirror_opt() -> void:
	_syncing = true
	_mirror_opt.clear()
	_mirror_opt.add_item("Dựng riêng")
	var srcs: Array = []
	for dk in DIRS:
		if dk != _dir and not (rig["dirs"][dk] as Dictionary).has("mirror"):
			srcs.append(dk)
			_mirror_opt.add_item("Lật ngang từ " + DIR_LABEL[dk])
	var cur: Dictionary = rig["dirs"][_dir]
	var idx := 0
	if cur.has("mirror"):
		var k := srcs.find(str(cur["mirror"]))
		idx = k + 1 if k >= 0 else 0
	_mirror_opt.select(idx)
	_mirror_opt.set_meta("srcs", srcs)
	_syncing = false


func _on_mirror_selected(i: int) -> void:
	if _syncing:
		return
	var srcs: Array = _mirror_opt.get_meta("srcs", [])
	var cur: Dictionary = rig["dirs"][_dir]
	_push_undo()
	if i == 0:
		if cur.has("mirror"):
			var src_dir: Dictionary = rig["dirs"].get(str(cur["mirror"]), {"nodes": []})
			rig["dirs"][_dir] = {"nodes": (src_dir.get("nodes", []) as Array).duplicate(true)}   # bắt đầu từ bản sao của hướng gốc
	else:
		rig["dirs"][_dir] = {"mirror": srcs[i - 1]}
	_sel = ""
	_refresh_mirror_opt()
	_rebuild_scene()
	_refresh_tree()
	_sync_inspector()


func _set_clip(cname: String) -> void:
	_clip = cname
	_clip_data(cname, true)
	if cname == "dead":
		var dd := str(_clip_data("dead", true).get("dir", "down"))
		if dd != _dir:
			_dir = dd
			for dk in DIRS:
				(_dir_btns[dk] as Button).button_pressed = dk == _dir
			_refresh_mirror_opt()
			_rebuild_scene()
			_refresh_tree()
	_frame = clampi(_frame, 0, _clip_frames() - 1)
	_playing = false
	_play_btn.text = "Phát"
	_sync_clip_fields()
	_apply_frame()
	_sync_inspector()


func _sync_clip_fields() -> void:
	_syncing = true
	var n := _clip_frames()
	_frames_spin.value = n
	_frame_slider.max_value = maxi(0, n - 1)
	_frame_slider.value = _frame
	_frame_lab.text = "Khung %d/%d" % [_frame + 1, n]
	_syncing = false


func _on_frames_changed(v: float) -> void:
	if _syncing:
		return
	_push_undo("frames")
	var c := _clip_data(_clip, true)
	c["frames"] = int(v)
	_frame = clampi(_frame, 0, int(v) - 1)
	_sync_clip_fields()
	_apply_frame()


func _on_mode_selected(i: int) -> void:
	_mode = i
	_apply_frame()
	_sync_inspector()


func _on_slider_changed(v: float) -> void:
	if not _syncing:
		_goto_frame(int(v))


func _on_slug_changed(_t: String) -> void:
	if not _out_custom:
		_auto_out()


func _on_out_changed(_t: String) -> void:
	_out_custom = true


func _goto_frame(f: int) -> void:
	var n := _clip_frames()
	_frame = posmod(f, n)
	_sync_clip_fields()
	_apply_frame()
	_sync_inspector()


func _toggle_play() -> void:
	_playing = not _playing
	_play_t = float(_frame) / _clip_fps()
	_play_btn.text = "Dừng" if _playing else "Phát"
	_apply_frame()


func _process(delta: float) -> void:
	if not _playing:
		return
	_play_t += delta
	var n := _clip_frames()
	var f := int(floor(_play_t * _clip_fps())) % n
	if f != _frame:
		_frame = f
		_sync_clip_fields()
		_apply_frame()


# ------------------------------------------------------------------ biến thể màu (xem trước + sửa)
func _refresh_variant_opts() -> void:
	var names: Array = (rig["variants"] as Dictionary).keys()
	_syncing = true
	_variant_opt.clear()
	_variant_opt.add_item("(gốc)")
	_var_opt.clear()
	for nm in names:
		_variant_opt.add_item(str(nm))
		_var_opt.add_item(str(nm))
	var k := names.find(_variant)
	_variant_opt.select(k + 1 if k >= 0 else 0)
	if k < 0:
		_variant = ""
	_syncing = false
	_sync_variant_fields()


func _on_variant_selected(i: int) -> void:
	if _syncing:
		return
	_variant = "" if i == 0 else _variant_opt.get_item_text(i)
	_rebuild_scene()


func _cur_var_name() -> String:
	return _var_opt.get_item_text(_var_opt.selected) if _var_opt.item_count > 0 and _var_opt.selected >= 0 else ""


func _sync_variant_fields() -> void:
	_syncing = true
	var nm := _cur_var_name()
	var d: Dictionary = (rig["variants"] as Dictionary).get(nm, {})
	var rg: Array = d.get("range", [0, 360])
	(_var_spin["hue"] as SpinBox).value = float(d.get("hue", 0))
	(_var_spin["sat"] as SpinBox).value = float(d.get("sat", 1))
	(_var_spin["val"] as SpinBox).value = float(d.get("val", 1))
	(_var_spin["lo"] as SpinBox).value = float(rg[0])
	(_var_spin["hi"] as SpinBox).value = float(rg[1])
	(_var_spin["min_sat"] as SpinBox).value = float(d.get("min_sat", 40))
	_syncing = false


func _on_var_spin(key: String, v: float) -> void:
	if _syncing:
		return
	var nm := _cur_var_name()
	if nm == "":
		return
	_push_undo("var:" + key)
	var d: Dictionary = rig["variants"][nm]
	var rg: Array = d.get("range", [0, 360])
	match key:
		"lo":
			d["range"] = [v, float(rg[1])]
		"hi":
			d["range"] = [float(rg[0]), v]
		_:
			d[key] = v
	if _variant == nm:
		_rebuild_scene()


func _var_add() -> void:
	var nm := _slugify(_var_name.text)
	if nm == "" or (rig["variants"] as Dictionary).has(nm):
		return
	_push_undo()
	rig["variants"][nm] = {"hue": 0, "sat": 1.0, "val": 1.0, "range": [230, 330], "min_sat": 40}
	_var_name.text = ""
	_refresh_variant_opts()
	_var_opt.select((rig["variants"] as Dictionary).keys().find(nm))
	_sync_variant_fields()


func _var_delete() -> void:
	var nm := _cur_var_name()
	if nm == "":
		return
	_push_undo()
	(rig["variants"] as Dictionary).erase(nm)
	if _variant == nm:
		_variant = ""
	_refresh_variant_opts()
	_rebuild_scene()


# ------------------------------------------------------------------ tab xuất: đồng bộ giá trị <-> rig
func _sync_export_fields() -> void:
	if _ex_spin.is_empty():
		return
	_syncing = true
	var ex: Dictionary = rig["export"]
	var cv: Array = rig.get("canvas", [640, 480])
	var fps: Dictionary = ex.get("fps", {})
	var hc: Array = ex.get("hit_center", [0, -0.4])
	(_ex_spin["cw"] as SpinBox).value = float(cv[0])
	(_ex_spin["ch"] as SpinBox).value = float(cv[1])
	for k in ["cell", "base", "colors", "accent", "bake_scale", "scale", "attack_time"]:
		(_ex_spin[k] as SpinBox).value = float(ex.get(k, 0))
	(_ex_spin["fps_idle"] as SpinBox).value = float(fps.get("idle", 2))
	(_ex_spin["fps_walk"] as SpinBox).value = float(fps.get("walk", 8))
	(_ex_spin["fps_attack"] as SpinBox).value = float(fps.get("attack", 10))
	(_ex_spin["hit_y"] as SpinBox).value = float(hc[1])
	_syncing = false


func _on_ex_spin(key: String, v: float) -> void:
	if _syncing:
		return
	_push_undo("ex:" + key)
	var ex: Dictionary = rig["export"]
	match key:
		"cw", "ch":
			var cv: Array = rig.get("canvas", [640, 480])
			rig["canvas"] = [int(v) if key == "cw" else int(cv[0]), int(v) if key == "ch" else int(cv[1])]
			_grid.setup(float((rig["canvas"] as Array)[0]), float((rig["canvas"] as Array)[1]), GROUND_MARGIN)
			_update_world_xf()
		"cell", "base", "colors", "accent":
			ex[key] = int(v)
		"fps_idle", "fps_walk", "fps_attack":
			var fps: Dictionary = ex.get("fps", {})
			fps[key.trim_prefix("fps_")] = int(v)
			ex["fps"] = fps
		"hit_y":
			var hc: Array = ex.get("hit_center", [0, -0.4])
			ex["hit_center"] = [float(hc[0]), v]
		_:
			ex[key] = v


func _on_name_changed(t: String) -> void:
	var old_slug := _slugify(str(rig.get("name", "")))
	rig["name"] = t
	if _slug_edit != null and (_slug_edit.text == "" or _slug_edit.text == old_slug):
		_slug_edit.text = _slugify(t)               # slug đang bám theo tên thì đổi theo; đã sửa tay thì giữ nguyên
	_auto_out()


# ------------------------------------------------------------------ dựng cảnh xem trước
func _rebuild_scene() -> void:
	if _marker.get_parent() != null:
		_marker.get_parent().remove_child(_marker)
	for c in _rig_root.get_children():
		_rig_root.remove_child(c)
		c.queue_free()
	_holders.clear()
	_sprites.clear()
	_rig_root.scale = Vector2(-1, 1) if _is_mirror() else Vector2.ONE
	var cv: Array = rig.get("canvas", [640, 480])
	_grid.setup(float(cv[0]), float(cv[1]), GROUND_MARGIN)
	var nodes := _view_nodes()
	var idx := 0
	for n in nodes:
		var h := Node2D.new()
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		h.add_child(sp)
		var pname := str(n.get("part", ""))
		if parts.has(pname):
			sp.texture = parts[pname]["tex"]
		h.z_as_relative = false
		h.z_index = clampi(int(float(n.get("z", 0)) * 100.0) + idx, -4000, 4000)
		_apply_tint(sp, n)
		_holders[str(n["id"])] = h
		_sprites[str(n["id"])] = sp
		idx += 1
	for n in nodes:
		var id := str(n["id"])
		var par := str(n.get("parent", ""))
		var h: Node2D = _holders[id]
		if par != "" and _holders.has(par) and not _would_cycle(id, par):
			(_holders[par] as Node2D).add_child(h)
		else:
			_rig_root.add_child(h)
	_apply_frame()
	_place_marker()


func _variant_tint() -> Dictionary:
	if _variant != "" and (rig["variants"] as Dictionary).has(_variant):
		return rig["variants"][_variant]
	return {}


func _apply_tint(sp: Sprite2D, n: Dictionary) -> void:
	var t: Dictionary = n.get("tint", {}) if n.get("tint") is Dictionary else {}
	if t.is_empty():
		t = _variant_tint()
	if t.is_empty():
		sp.material = null
		return
	var m := ShaderMaterial.new()
	m.shader = _tint_shader
	var rg: Array = t.get("range", [0, 360])
	m.set_shader_parameter("enabled", true)
	m.set_shader_parameter("hue_shift", float(t.get("hue", 0.0)))
	m.set_shader_parameter("sat_mul", float(t.get("sat", 1.0)))
	m.set_shader_parameter("val_mul", float(t.get("val", 1.0)))
	m.set_shader_parameter("range_lo", float(rg[0]))
	m.set_shader_parameter("range_hi", float(rg[1]))
	m.set_shader_parameter("min_sat", float(t.get("min_sat", 40.0)))
	sp.material = m


func _apply_frame() -> void:
	var use_anim := _mode == 1 or _playing
	for n in _view_nodes():
		var id := str(n["id"])
		if not _holders.has(id):
			continue
		var h: Node2D = _holders[id]
		var sp: Sprite2D = _sprites[id]
		var pos := _vec2(n.get("pos", [0, 0]))
		var sc := _vec2(n.get("scale", 1), Vector2.ONE)
		var dx := 0.0
		var dy := 0.0
		var dr := 0.0
		var ds := 1.0
		if use_anim:
			dx = _chan_val(id, "dx", _frame, 0.0)
			dy = _chan_val(id, "dy", _frame, 0.0)
			dr = _chan_val(id, "rot", _frame, 0.0)
			ds = _chan_val(id, "scale", _frame, 1.0)
		var flip := -1.0 if bool(n.get("flip", false)) else 1.0
		h.position = pos + Vector2(dx, dy)
		h.rotation_degrees = float(n.get("rot", 0)) + dr
		h.scale = Vector2(sc.x * ds * flip, sc.y * ds)
		var pv := _vec2(n.get("pivot", [0.5, 0.5]), Vector2(0.5, 0.5))
		var sz := _part_size(str(n.get("part", "")))
		sp.offset = -Vector2(pv.x * sz.x, pv.y * sz.y)
	_place_marker()


func _place_marker() -> void:
	if _marker.get_parent() != null:
		_marker.get_parent().remove_child(_marker)
	if _sel != "" and _holders.has(_sel):
		var n := _node(_sel)
		var sz := _part_size(str(n.get("part", "")))
		var pv := _vec2(n.get("pivot", [0.5, 0.5]), Vector2(0.5, 0.5))
		_marker.rect = Rect2(-Vector2(pv.x * sz.x, pv.y * sz.y), sz)
		(_holders[_sel] as Node2D).add_child(_marker)
		_marker.queue_redraw()


# ------------------------------------------------------------------ cây nút
func _refresh_tree() -> void:
	_tree_sync = true
	_tree.clear()
	var root := _tree.create_item()
	var nodes := _view_nodes()
	var items := {}
	var pending: Array = nodes.duplicate()
	var guard := 0
	while not pending.is_empty() and guard < 500:
		var rest: Array = []
		for n in pending:
			var par := str(n.get("parent", ""))
			if par == "" or items.has(par):
				var it := _tree.create_item(items[par] if par != "" else root)
				it.set_text(0, "%s  [%s]" % [str(n["id"]), str(n.get("part", ""))])
				it.set_metadata(0, str(n["id"]))
				items[str(n["id"])] = it
				if str(n["id"]) == _sel:
					it.select(0)
			else:
				rest.append(n)
		if rest.size() == pending.size():                  # cha không tồn tại: đưa lên gốc
			for n in rest:
				var it2 := _tree.create_item(root)
				it2.set_text(0, "%s  [%s]" % [str(n["id"]), str(n.get("part", ""))])
				it2.set_metadata(0, str(n["id"]))
				items[str(n["id"])] = it2
			rest.clear()
		pending = rest
		guard += 1
	_tree_sync = false


func _on_tree_selected() -> void:
	if _tree_sync:
		return
	var it := _tree.get_selected()
	if it == null:
		return
	_select(str(it.get_metadata(0)))


func _select(id: String) -> void:
	_sel = id
	_place_marker()
	_sync_inspector()
	# đồng bộ cây mà không phát tín hiệu
	_tree_sync = true
	var stack: Array = [_tree.get_root()]
	while not stack.is_empty():
		var cur: TreeItem = stack.pop_back()
		if cur != null and cur.get_metadata(0) != null and str(cur.get_metadata(0)) == id:
			cur.select(0)
		var ch: TreeItem = cur.get_first_child() if cur != null else null
		while ch != null:
			stack.append(ch)
			ch = ch.get_next()
	_tree_sync = false


# ------------------------------------------------------------------ inspector: đổ giá trị từ nút đang chọn
func _sync_inspector() -> void:
	if _in_box == null:
		return
	var n := _sel_node()
	_in_box.visible = not n.is_empty()
	_pose_lab.text = "DÁNG khung %d của clip %s (độ lệch cộng thêm vào gốc)" % [_frame + 1, _clip]
	if n.is_empty():
		return
	_syncing = true
	_in_id.text = str(n["id"])
	_in_id.editable = _editable()
	var pi := part_names.find(str(n.get("part", "")))
	_in_part.select(pi if pi >= 0 else -1)
	_in_parent.clear()
	_in_parent.add_item("(gốc)")
	var sel_i := 0
	for o in _view_nodes():
		var oid := str(o["id"])
		if oid != str(n["id"]) and not _would_cycle(str(n["id"]), oid):
			_in_parent.add_item(oid)
			if oid == str(n.get("parent", "")):
				sel_i = _in_parent.item_count - 1
	_in_parent.select(sel_i)
	var pos := _vec2(n.get("pos", [0, 0]))
	var pv := _vec2(n.get("pivot", [0.5, 0.5]), Vector2(0.5, 0.5))
	var sc := _vec2(n.get("scale", 1), Vector2.ONE)
	_set_spin("pos_x", pos.x)
	_set_spin("pos_y", pos.y)
	_set_spin("pv_x", pv.x)
	_set_spin("pv_y", pv.y)
	_set_spin("rot", float(n.get("rot", 0)))
	_set_spin("sc_x", sc.x)
	_set_spin("sc_y", sc.y)
	_set_spin("z", float(n.get("z", 0)))
	_in_flip.button_pressed = bool(n.get("flip", false))
	var t: Dictionary = n.get("tint", {}) if n.get("tint") is Dictionary else {}
	_in_tint_on.button_pressed = not t.is_empty()
	var rg: Array = t.get("range", [0, 360])
	_set_spin("t_hue", float(t.get("hue", 0)))
	_set_spin("t_sat", float(t.get("sat", 1)))
	_set_spin("t_val", float(t.get("val", 1)))
	_set_spin("t_lo", float(rg[0]))
	_set_spin("t_hi", float(rg[1]))
	_set_spin("t_min", float(t.get("min_sat", 40)))
	_set_spin("dx", _chan_val(str(n["id"]), "dx", _frame, 0.0))
	_set_spin("dy", _chan_val(str(n["id"]), "dy", _frame, 0.0))
	_set_spin("drot", _chan_val(str(n["id"]), "rot", _frame, 0.0))
	_set_spin("dsc", _chan_val(str(n["id"]), "scale", _frame, 1.0))
	_syncing = false


func _set_spin(key: String, v: float) -> void:
	(_in_spin[key] as SpinBox).value = v


# ------------------------------------------------------------------ canvas: zoom, kéo, chọn
func _on_fit_pressed() -> void:
	_user_view = false
	_fit_view()


func _on_canvas_resized() -> void:
	## tín hiệu này có thể bắn NGAY lúc đang dựng giao diện (khi canvas mới được add_child), lúc đó nhiều control chưa tồn tại.
	if _world == null or _rig_root == null or rig.is_empty():
		return
	if not _user_view and _canvas.size.x > 10:
		_fit_view()
	else:
		_update_world_xf()


func _fit_view() -> void:
	if _canvas == null:
		return
	var cv: Array = rig.get("canvas", [640, 480])
	_zoom = clampf(minf((_canvas.size.x - 20.0) / float(cv[0]), (_canvas.size.y - 20.0) / float(cv[1])), 0.1, 6.0)
	_pan = Vector2.ZERO
	_update_world_xf()


func _update_world_xf() -> void:
	if _world == null or _canvas == null:
		return
	var cv: Array = rig.get("canvas", [640, 480])
	# gốc (chân giữa-đáy) nằm ở giữa-đáy ô dựng; ô dựng cao H nên đặt giữa canvas theo chiều dọc
	var ground := Vector2(_canvas.size.x * 0.5, _canvas.size.y * 0.5 + (float(cv[1]) * 0.5 - GROUND_MARGIN) * _zoom)
	_world.position = ground + _pan
	_world.scale = Vector2(_zoom, _zoom)
	if _zoom_lab != null:
		_zoom_lab.text = "%d%%" % int(round(_zoom * 100.0))


func _zoom_at(pos: Vector2, factor: float) -> void:
	_user_view = true
	var before := (pos - _world.position) / _zoom
	_zoom = clampf(_zoom * factor, 0.1, 8.0)
	_update_world_xf()
	_pan += pos - (_world.position + before * _zoom)
	_update_world_xf()


func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_zoom_at(mb.position, 1.1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_zoom_at(mb.position, 1.0 / 1.1)
			MOUSE_BUTTON_MIDDLE:
				_user_view = true
				_panning = mb.pressed
				_pan_last = mb.position
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_begin_drag(mb.position)
				else:
					_dragging = false
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _panning:
			if (mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE) == 0:
				_panning = false
				return
			_pan += mm.position - _pan_last
			_pan_last = mm.position
			_update_world_xf()
		elif _dragging:
			if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_dragging = false                         # nhả chuột ngoài canvas
			else:
				_do_drag(mm.position)


func _global_of(pos: Vector2) -> Vector2:
	return _canvas.get_global_transform() * pos


func _pick(pos: Vector2) -> String:
	var gp := _global_of(pos)
	var ids: Array = _holders.keys()
	ids.sort_custom(func(a, b): return (_holders[a] as Node2D).z_index > (_holders[b] as Node2D).z_index)   # vẽ sau (trên) kiểm tra trước
	for id in ids:
		var sp: Sprite2D = _sprites[id]
		var pname := str(_node(str(id)).get("part", ""))
		if not parts.has(pname):
			continue
		var q := sp.to_local(gp) - sp.offset
		var img: Image = parts[pname]["img"]
		var x := int(floor(q.x))
		var y := int(floor(q.y))
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.15:
			return str(id)
	return ""


func _begin_drag(pos: Vector2) -> void:
	var id := _pick(pos)
	if id == "":
		return
	_select(id)
	if not _editable():
		_status_msg("Hướng này đang lật từ hướng khác nên không sửa được; đổi ô 'Hướng này' thành 'Dựng riêng'.")
		return
	_push_undo()
	_dragging = true
	_drag_id = id
	var h: Node2D = _holders[id]
	var par := h.get_parent() as Node2D
	_drag_off = par.to_local(_global_of(pos)) - h.position


func _do_drag(pos: Vector2) -> void:
	if not _holders.has(_drag_id):
		_dragging = false
		return
	var h: Node2D = _holders[_drag_id]
	var par := h.get_parent() as Node2D
	var want := par.to_local(_global_of(pos)) - _drag_off
	var n := _node(_drag_id)
	if n.is_empty():
		return
	if _mode == 0:
		n["pos"] = [snappedf(want.x, 0.5), snappedf(want.y, 0.5)]
	else:
		var base := _vec2(n.get("pos", [0, 0]))
		_set_chan(_drag_id, "dx", _frame, snappedf(want.x - base.x, 0.5))
		_set_chan(_drag_id, "dy", _frame, snappedf(want.y - base.y, 0.5))
	_apply_frame()
	_sync_inspector()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.is_pressed():
		return
	var k := ev as InputEventKey
	var step := 5.0 if k.shift_pressed else 1.0
	if k.ctrl_pressed:
		match k.keycode:
			KEY_Z:
				_do_undo()
			KEY_Y:
				_do_redo()
			KEY_S:
				_on_save()
			KEY_D:
				_on_duplicate()
		return
	match k.keycode:
		KEY_DELETE:
			_on_delete()
		KEY_SPACE:
			_toggle_play()
		KEY_Q:
			_nudge_rot(-step)
		KEY_E:
			_nudge_rot(step)
		KEY_LEFT:
			_nudge(Vector2(-step, 0))
		KEY_RIGHT:
			_nudge(Vector2(step, 0))
		KEY_UP:
			_nudge(Vector2(0, -step))
		KEY_DOWN:
			_nudge(Vector2(0, step))


func _nudge(d: Vector2) -> void:
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo("nudge")
	if _mode == 0:
		var p := _vec2(n.get("pos", [0, 0]))
		n["pos"] = [p.x + d.x, p.y + d.y]
	else:
		_set_chan(_sel, "dx", _frame, _chan_val(_sel, "dx", _frame, 0.0) + d.x)
		_set_chan(_sel, "dy", _frame, _chan_val(_sel, "dy", _frame, 0.0) + d.y)
	_apply_frame()
	_sync_inspector()


func _nudge_rot(d: float) -> void:
	var n := _sel_node()
	if n.is_empty() or not _editable():
		return
	_push_undo("nudgerot")
	if _mode == 0:
		n["rot"] = float(n.get("rot", 0)) + d
	else:
		_set_chan(_sel, "rot", _frame, _chan_val(_sel, "rot", _frame, 0.0) + d)
	_apply_frame()
	_sync_inspector()


# ------------------------------------------------------------------ file: mở/lưu
func _pick_file(action: String, mode: int, filters: Array) -> void:
	_fd_action = action
	_fd.file_mode = mode as FileDialog.FileMode
	_fd.filters = PackedStringArray(filters)
	_fd.title = "Chọn file"
	_fd.popup_centered_ratio(0.7)


func _pick_dir(action: String) -> void:
	_fd_action = action
	_fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_fd.title = "Chọn thư mục"
	_fd.popup_centered_ratio(0.7)


func _on_fd_file(path: String) -> void:
	match _fd_action:
		"open_parts":
			_load_parts(path)
		"open_rig":
			_load_rig(path)
		"save_rig":
			_save_rig(path)


func _on_fd_dir(path: String) -> void:
	match _fd_action:
		"pick_tools":
			_tools_edit.text = path
			_cfg.set_value("paths", "tools", path)
			_cfg.save(CFG_PATH)
		"pick_out":
			_out_edit.text = path
			_out_custom = true


func _load_parts(path: String) -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not data.has("parts"):
		_status_msg("Không đọc được parts.json: " + path)
		return false
	var dir := path.get_base_dir()
	var at: Dictionary = data.get("atlas", {})
	var ap := dir.path_join(str(at.get("file", "atlas.png")))
	var img := Image.load_from_file(ap)
	if img == null or img.is_empty():
		_status_msg("Không đọc được atlas: " + ap)
		return false
	parts.clear()
	part_names.clear()
	for p in data["parts"]:
		var rc: Array = p["rect"]
		var region := img.get_region(Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3])))
		parts[str(p["name"])] = {"img": region, "tex": ImageTexture.create_from_image(region), "w": int(rc[2]), "h": int(rc[3])}
		part_names.append(str(p["name"]))
	parts_dir = dir
	_cfg.set_value("paths", "parts", path)
	_cfg.save(CFG_PATH)
	_refresh_palette()
	_refresh_part_opts()
	_rebuild_scene()
	_sync_inspector()
	_status_msg("Đã nạp %d mảnh từ %s" % [part_names.size(), dir])
	return true


func _load_rig(path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		_status_msg("Không đọc được rig: " + path)
		return
	rig = _normalize(data)
	rig_path = path
	_sel = ""
	_undo.clear()
	_redo.clear()
	_clip = "walk" if (rig["clips"] as Dictionary).has("walk") else str((rig["clips"] as Dictionary).keys()[0])
	_frame = 0
	_dir = "down"
	if _slug_edit != null:
		_slug_edit.text = _slugify(str(rig.get("name", "creature")))
		_out_custom = false
	_cfg.set_value("paths", "rig", path)
	_cfg.save(CFG_PATH)
	_user_view = false
	_refresh_all()
	var missing: Array = []
	for dk in DIRS:
		for n in (rig["dirs"][dk] as Dictionary).get("nodes", []):
			if not parts.has(str(n.get("part", ""))):
				missing.append(str(n.get("part", "")))
	_status_msg("Đã mở rig %s%s" % [path, ("  ·  THIẾU mảnh: " + ", ".join(missing)) if not missing.is_empty() else ""])


func _on_new() -> void:
	_push_undo()
	rig = _blank_rig()
	rig_path = ""
	_sel = ""
	_clip = "walk"
	_frame = 0
	_dir = "down"
	_refresh_all()


func _on_save() -> void:
	if rig_path == "":
		_pick_file("save_rig", FileDialog.FILE_MODE_SAVE_FILE, ["*.json ; rig .json"])
		return
	_save_rig(rig_path)


func _save_rig(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_status_msg("Không ghi được: " + path)
		return false
	f.store_string(JSON.stringify(rig, "  "))
	f.close()
	rig_path = path
	_cfg.set_value("paths", "rig", path)
	_cfg.save(CFG_PATH)
	_status_msg("Đã lưu rig: " + path)
	return true


# ------------------------------------------------------------------ xuất / bake
func _go_export_tab() -> void:
	_tabs.current_tab = 1


func _log_line(t: String) -> void:
	_log.text += t + "\n"
	_log.scroll_vertical = _log.get_line_count()


func _bake() -> void:
	if parts_dir == "":
		_log_line("Chưa mở bộ mảnh (parts.json).")
		return
	var py := _py_edit.text.strip_edges()
	var tools := _tools_edit.text.strip_edges()
	var script := tools.path_join("rig_bake.py")
	if not FileAccess.file_exists(script):
		_log_line("Không thấy %s. Chỉnh 'Thư mục tools' trỏ tới thư mục có rig_bake.py, creature_sheet.py." % script)
		return
	var slug := _slugify(_slug_edit.text)
	if slug == "":
		_log_line("Slug trống.")
		return
	if rig_path == "":
		rig_path = parts_dir.get_base_dir().path_join("rig_%s.json" % slug)
	if not _save_rig(rig_path):
		return
	_cfg.set_value("paths", "python", py)
	_cfg.set_value("paths", "tools", tools)
	_cfg.save(CFG_PATH)
	var args := PackedStringArray([script, "--parts", parts_dir, "--rig", rig_path, "--game-out", _out_edit.text.strip_edges(), "--slug", slug])
	if _variant != "":
		args.append("--variant")
		args.append(_variant)
	_log_line("Chạy: %s %s" % [py, " ".join(args)])
	_status_msg("Đang bake... (vài chục giây, giao diện tạm đứng)")
	await get_tree().process_frame
	await get_tree().process_frame
	var output: Array = []
	var code := OS.execute(py, args, output, true)
	for s in output:
		_log_line(str(s).strip_edges())
	_log_line("Mã thoát: %d%s" % [code, "  (OK)" if code == 0 else "  (LỖI: xem log phía trên)"])
	_status_msg("Bake xong." if code == 0 else "Bake lỗi, xem log ở tab 'Xuất game'.")
	if code == 0:
		_show_atlas()


func _show_atlas() -> void:
	var p := _out_edit.text.strip_edges().path_join(_slugify(_slug_edit.text) + "_atlas.png")
	if not FileAccess.file_exists(p):
		_log_line("Chưa có " + p)
		return
	var img := Image.load_from_file(p)
	if img != null and not img.is_empty():
		_atlas_view.texture = ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ lớp vẽ phụ
class RigGrid extends Node2D:
	var cw := 640.0
	var ch := 480.0
	var margin := 12.0

	func _init() -> void:
		z_as_relative = false
		z_index = -4090                                    # luôn nằm dưới mọi mảnh (kể cả z âm)

	func setup(w: float, h: float, m: float) -> void:
		cw = w
		ch = h
		margin = m
		queue_redraw()

	func _draw() -> void:
		var top := -(ch - margin)
		var left := -cw * 0.5
		draw_rect(Rect2(left, top, cw, ch), Color(0.24, 0.25, 0.30), true)
		var step := 50.0
		var x := ceilf(left / step) * step
		while x <= cw * 0.5:
			draw_line(Vector2(x, top), Vector2(x, margin), Color(1, 1, 1, 0.05), 1.0)
			x += step
		var y := ceilf(top / step) * step
		while y <= margin:
			draw_line(Vector2(left, y), Vector2(cw * 0.5, y), Color(1, 1, 1, 0.05), 1.0)
			y += step
		draw_rect(Rect2(left, top, cw, ch), Color(1, 1, 1, 0.25), false, 1.0)
		draw_line(Vector2(left, 0), Vector2(cw * 0.5, 0), Color(0.3, 1.0, 0.4, 0.9), 2.0)     # mặt đất (chân)
		draw_line(Vector2(0, top), Vector2(0, margin), Color(1.0, 0.4, 0.4, 0.5), 1.0)           # trục giữa


class SelMarker extends Node2D:
	var rect := Rect2(0, 0, 10, 10)

	func _init() -> void:
		z_as_relative = false
		z_index = 4090

	func _draw() -> void:
		draw_rect(rect, Color(1.0, 0.85, 0.2, 0.9), false, 1.5)
		draw_line(Vector2(-8, 0), Vector2(8, 0), Color(1.0, 0.3, 0.3), 2.0)
		draw_line(Vector2(0, -8), Vector2(0, 8), Color(1.0, 0.3, 0.3), 2.0)
		draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.3, 0.3))
