class_name PileSprite
extends RefCounted
## Hòm xác quái bằng sprite-sheet (assets/anim/pile/). Thiếu file -> available()=false -> WorldView vẽ khối màu cũ.
##   pile_chest : xác còn đồ  -> hòm đóng (đoạn đầu của chest-open, khung 0..CHEST_LOOP-1, lặp)
##   pile_coin  : xác hết đồ  -> đồng xu xoay, mờ dần theo thời gian xác còn tồn tại
const DIR := "res://assets/anim/pile/"
const FRAME_SEC := 0.033
const CHEST_LOOP := 24                       # số khung đầu dùng làm hòm (hòm đóng, chưa mở nắp)
## [file, cột, khung rộng, khung cao, số khung, scale, tâm vật thể trong khung (px)]
const CHEST := ["pile_chest.png", 10, 176, 112, CHEST_LOOP, 1.0, Vector2(88, 84)]
const COIN := ["pile_coin.png", 7, 56, 56, 48, 0.8, Vector2(28, 31)]
static var _tex := {}


static func _tex_of(f: String) -> Texture2D:
	if _tex.has(f):
		return _tex[f]
	var t: Texture2D = null
	if ResourceLoader.exists(DIR + f):
		t = load(DIR + f) as Texture2D
	_tex[f] = t
	return t


static func available() -> bool:
	return _tex_of(CHEST[0]) != null and _tex_of(COIN[0]) != null


static func _draw_sheet(ci: CanvasItem, d: Array, tl: Vector2, tile: float, t: float, seed: int, alpha: float) -> void:
	var tex := _tex_of(d[0])
	if tex == null:
		return
	var fw: int = d[2]
	var fh: int = d[3]
	var i: int = (int(t / FRAME_SEC) + seed) % int(d[4])
	var src := Rect2((i % int(d[1])) * fw, (i / int(d[1])) * fh, fw, fh)
	var sc: float = d[5]
	var c: Vector2 = tl + Vector2(tile, tile) * 0.5
	var origin: Vector2 = c - (d[6] as Vector2) * sc
	ci.draw_texture_rect_region(tex, Rect2(origin, Vector2(fw, fh) * sc), src, Color(1, 1, 1, alpha))


static func draw_chest(ci: CanvasItem, tl: Vector2, tile: float, t: float, seed: int) -> void:
	_draw_sheet(ci, CHEST, tl, tile, t, seed, 1.0)


## fade: 1 = rõ hẳn, 0 = biến mất.
static func draw_coin(ci: CanvasItem, tl: Vector2, tile: float, t: float, seed: int, fade: float) -> void:
	if fade > 0.0:
		_draw_sheet(ci, COIN, tl, tile, t, seed, clampf(fade, 0.0, 1.0))
