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
const CHEST_STATIC := "pile_chest_static.png"   # hòm tĩnh 100x100 (nội dung ~52x48 px); lúc lắc làm bằng code
const ST_SCALE := 0.62
const ST_PIVOT := Vector2(49, 74)                 # chân hòm (giữa đáy) trong ảnh gốc
const SHAKE_PERIOD := 2.6                         # cứ chừng này giây lắc một lần
const SHAKE_LEN := 0.6                            # mỗi đợt lắc kéo dài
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
	return (_tex_of(CHEST[0]) != null or _tex_of(CHEST_STATIC) != null) and _tex_of(COIN[0]) != null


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
	var tex := _tex_of(CHEST_STATIC)
	if tex == null:
		_draw_sheet(ci, CHEST, tl, tile, t, seed, 1.0)   # chưa có ảnh hòm tĩnh: dùng sprite-sheet cũ
		return
	# nhịp lắc: lệch pha theo seed để nhiều hòm không lắc cùng lúc
	var ph := fposmod(t + float(seed % 17) * 0.37, SHAKE_PERIOD)
	var rot := 0.0
	var hop := 0.0
	if ph < SHAKE_LEN:
		var k := 1.0 - ph / SHAKE_LEN                   # tắt dần
		rot = sin(ph * 46.0) * 0.26 * k
		hop = absf(sin(ph * 23.0)) * 2.5 * k
	var sc := ST_SCALE * tile / 32.0
	var foot := tl + Vector2(tile * 0.5, tile * 0.82 - hop)   # chân hòm đặt gần đáy ô
	# bóng mờ dưới hòm (đứng yên khi hòm lắc; nhỏ và nhạt hơn một chút lúc hòm nảy lên)
	var sh_c := tl + Vector2(tile * 0.5, tile * 0.82 + 1.0)
	var sh_k := 1.0 - hop * 0.06
	var sh := PackedVector2Array()
	for i in 20:
		var an := TAU * float(i) / 20.0
		sh.append(sh_c + Vector2(cos(an) * tile * 0.40 * sh_k, sin(an) * tile * 0.12 * sh_k))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.30 - hop * 0.02))
	var sz := Vector2(100, 100)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var local: Vector2 = (c * sz - ST_PIVOT) * sc
		pts.append(foot + local.rotated(rot))
		uvs.append(c)
	ci.draw_colored_polygon(pts, Color.WHITE, uvs, tex)


## fade: 1 = rõ hẳn, 0 = biến mất.
static func draw_coin(ci: CanvasItem, tl: Vector2, tile: float, t: float, seed: int, fade: float) -> void:
	if fade > 0.0:
		_draw_sheet(ci, COIN, tl, tile, t, seed, clampf(fade, 0.0, 1.0))
