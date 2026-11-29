class_name MapCustom
extends RefCounted
## Tài nguyên map do người dùng tự thêm trong MapEditor (decor / ô nền). Client và editor cùng đọc. Theme tự thêm cũ vẫn chạy (chỉ đọc, editor không còn tạo mới).
## Sổ đăng ký: res://map/assets/custom/registry.json. Ảnh: res://map/assets/custom/<tên>.png (khoá sprite = "custom/<tên>").
## {"meta":{"custom/x":[w,h,fx,fy,0]}, "deco":[{id,name,group,kind,keys}], "grounds":[{id,name,group,key}], "themes":[{id,name,group,floor,wall,out}]}
##  kind: tree|prop. "grounds" = ô nền để lát (khoá ảnh vuông). "themes" chỉ còn để đọc các theme đã tạo từ trước.

const REG := "res://map/assets/custom/registry.json"
const DIR := "res://map/assets/custom/"

static var _reg := {}
static var _loaded := false


static func reg() -> Dictionary:
	if not _loaded:
		reload()
	return _reg


static func reload() -> void:
	_loaded = true
	_reg = {"meta": {}, "deco": [], "grounds": [], "themes": []}   # (trước đây thiếu "grounds": ô nền tự thêm bị mất sau khi mở lại editor)
	if FileAccess.file_exists(REG):
		var d = JSON.parse_string(FileAccess.get_file_as_string(REG))
		if d is Dictionary:
			for k in _reg.keys():
				if d.has(k):
					_reg[k] = d[k]


static func save() -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var f := FileAccess.open(REG, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(reg(), "\t"))
	f.close()
	return true


## meta của sprite tự thêm (MapArt.meta gọi khi khoá bắt đầu bằng "custom/")
static func meta(key: String) -> Array:
	return reg()["meta"].get(key, [64, 64, 32, 63, 0])


static func has_theme(id: String) -> bool:
	for t in reg()["themes"]:
		if str(t["id"]) == id:
			return true
	return false


## Theme tự thêm = theme kiểu cũ (lát ô nền/tường/ngoài map), dùng chung đường vẽ của MapArt.draw_ground.
static func theme_def(id: String) -> Dictionary:
	for t in reg()["themes"]:
		if str(t["id"]) == id:
			var fl: String = str(t["floor"])
			var wl: String = str(t.get("wall", "")) if str(t.get("wall", "")) != "" else fl
			var ou: String = str(t.get("out", "")) if str(t.get("out", "")) != "" else "classic/water/outdoor_water"
			return {"floor": [fl], "wall": [wl], "out": [ou], "floor_tint": Color.WHITE, "wall_tint": Color.WHITE,
				"out_tint": Color(0.6, 0.85, 1.0) if str(t.get("out", "")) == "" else Color.WHITE,
				"out_pulse": true, "trees": [], "tree_density": 0.0, "props": [], "prop_density": 0.0,
				"prop_tint": Color.WHITE, "floor_wash": Color(0, 0, 0, 0)}
	return {}


# ------------------------------------------------------------------ nhập ảnh (chỉ dùng trong editor)
static func slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower().strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif out != "" and not out.ends_with("_"):
			out += "_"
	out = out.rstrip("_")
	return out if out != "" else "x"


static func _unique_key(base: String) -> String:
	var k := "custom/" + base
	var n := 2
	while FileAccess.file_exists(ProjectSettings.globalize_path(DIR + k.trim_prefix("custom/") + ".png")) or reg()["meta"].has(k):
		k = "custom/%s_%d" % [base, n]
		n += 1
	return k


static func _save_png(img: Image, key: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	return img.save_png(DIR + key.trim_prefix("custom/") + ".png") == OK


## Ô lát 32x32 (hiển thị) -> lưu 64x64 (meta mặc định). Trả khoá "custom/..." hoặc "" nếu lỗi.
static func import_tile(path: String, base: String) -> String:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return ""
	img.convert(Image.FORMAT_RGBA8)
	img.resize(64, 64, Image.INTERPOLATE_NEAREST if img.get_width() <= 32 else Image.INTERPOLATE_LANCZOS)
	var key := _unique_key(base)
	if not _save_png(img, key):
		return ""
	reg()["meta"][key] = [64, 64, 32, 63, 0]
	return key


## Sprite rời: cắt sát viền trong suốt, phóng `scale` lần (pixel art 16px: 2 = vừa khớp lưới 32px), gốc = giữa đáy.
static func import_sprite(path: String, base: String, scale: int) -> String:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return ""
	img.convert(Image.FORMAT_RGBA8)
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return ""
	img = img.get_region(used)
	img.resize(img.get_width() * scale * 2, img.get_height() * scale * 2, Image.INTERPOLATE_NEAREST)   # *2 vì MapArt.SCALE = 0.5
	var key := _unique_key(base)
	if not _save_png(img, key):
		return ""
	var w := img.get_width()
	var h := img.get_height()
	reg()["meta"][key] = [w, h, w / 2, h - 1, 0]
	return key
