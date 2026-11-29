class_name GateSprite
extends RefCounted
## Cổng dịch chuyển bằng sprite-sheet (assets/anim/gate/). Thiếu file -> available()=false -> WorldView/VfxBridge dùng cách vẽ cũ.
##   land_to_dungeon : mặt đất -> dungeon (gate có fx "rift:<kit>")      black-hole
##   dungeon_to_land : dungeon -> mặt đất (gate có fx "exit")            teleporter-pad
##   land_to_land    : mặt đất -> mặt đất (gate không có fx)             void-orb
## Mọi sheet: 33 ms/khung, lặp. Chỉnh cỡ ở SCALE, vị trí ở ANCHOR (px màn hình, 0,0 = tâm ô cổng; tâm khung đặt ở đó).

const DIR := "res://assets/anim/gate/"
const FRAME_SEC := 0.033
## kind -> [file, cột, hàng, số khung, rộng khung, cao khung, scale, offset y]
const KINDS := {
	"land_to_dungeon": ["gate_land_to_dungeon.png", 10, 12, 120, 184, 132, 0.8, 0.0],
	"dungeon_to_land": ["gate_dungeon_to_land.png", 9, 8, 72, 96, 104, 0.9, -14.0],
	"land_to_land":    ["gate_land_to_land.png", 10, 10, 96, 168, 160, 0.8, -8.0],
}
static var _tex := {}


static func kind_of(fx: String) -> String:
	if fx.begins_with("rift:"):
		return "land_to_dungeon"
	if fx == "exit":
		return "dungeon_to_land"
	return "land_to_land"


static func _tex_of(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var t: Texture2D = null
	var path: String = DIR + str(KINDS[kind][0])
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex[kind] = t
	return t


## true khi đủ cả 3 sheet (đủ mới bật, để không lẫn 2 kiểu cổng trên cùng map)
static func available() -> bool:
	for k in KINDS:
		if _tex_of(k) == null:
			return false
	return true


## ci: CanvasItem đang vẽ; tl: góc trên-trái ô cổng; fx: gate_fx của ô ("" nếu không có); t: giây; seed: lệch pha theo ô.
static func draw(ci: CanvasItem, tl: Vector2, tile: float, fx: String, t: float, seed: int) -> void:
	var kind := kind_of(fx)
	var d: Array = KINDS[kind]
	var tex := _tex_of(kind)
	if tex == null:
		return
	var n: int = d[3]
	var i: int = (int(t / FRAME_SEC) + seed) % n
	var fw: int = d[4]
	var fh: int = d[5]
	var src := Rect2((i % int(d[1])) * fw, (i / int(d[1])) * fh, fw, fh)
	var sz := Vector2(fw, fh) * float(d[6])
	var c := tl + Vector2(tile, tile) * 0.5 + Vector2(0, float(d[7]))
	ci.draw_texture_rect_region(tex, Rect2(c - sz * 0.5, sz), src)
