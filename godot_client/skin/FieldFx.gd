class_name FieldFx
extends RefCounted
## Field trên mặt đất (fire / energy / poison — rune field, bomb, field của quái) vẽ bằng sprite sheet 12 khung lặp.
## Ảnh: res://assets/fx/field/<kind>.png = lưới 4 cột x 3 hàng, mỗi ô cw x ch px (làm ở 2x: mảnh đá rộng ~64px = 1 ô 32px).
## (cx, cy) = tâm mảnh đá trong ô khung. Phase theo toạ độ ô để các ô cạnh nhau không nhấp nháy cùng nhịp.
## Thiếu file ảnh -> has() = false, nơi gọi dùng lại hiệu ứng/khối màu cũ.
const DIR := "res://assets/fx/field/"
const COLS := 4
const FRAMES := 12
const FPS := 10.0
const SPEC := {
	"energy": {"cw": 67, "ch": 68, "cx": 33.1, "cy": 33.5},
	"fire": {"cw": 75, "ch": 74, "cx": 37.4, "cy": 39.8},
	"poison": {"cw": 68, "ch": 68, "cx": 33.8, "cy": 33.5}
}
static var _tex := {}


static func _texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var t: Texture2D = null
	var p := DIR + kind + ".png"
	if SPEC.has(kind) and ResourceLoader.exists(p):
		t = load(p) as Texture2D
	_tex[kind] = t
	return t


static func has(kind: String) -> bool:
	return _texture(kind) != null


## Vẽ 1 ô field. center = tâm ô trên màn hình, tile = cạnh ô (WorldView.TILE), t = giây (WorldView.anim), cell = toạ độ ô.
static func draw(ci: CanvasItem, kind: String, center: Vector2, tile: float, t: float, cell: Vector2i) -> void:
	var tex := _texture(kind)
	if tex == null:
		return
	var s: Dictionary = SPEC[kind]
	var k := tile / 64.0
	var f := (int(floor(t * FPS)) + (cell.x * 7 + cell.y * 13)) % FRAMES
	if f < 0:
		f += FRAMES
	var cw := float(s["cw"])
	var ch := float(s["ch"])
	var src := Rect2(float(f % COLS) * cw, float(f / COLS) * ch, cw, ch)
	var dst := Rect2(center - Vector2(float(s["cx"]), float(s["cy"])) * k, Vector2(cw, ch) * k)
	ci.draw_texture_rect_region(tex, dst, src)
