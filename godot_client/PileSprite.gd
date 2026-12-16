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
## Công tắc: true = hòm mới (lắc + bóng + nhãn "Chest of ..."), false = hòm sprite-sheet cũ như trước.
const USE_NEW_CHEST := true
const CHEST_STATIC := "pile_chest_static.png"   # hòm tĩnh 100x100 (nội dung ~52x48 px); lúc lắc làm bằng code
const ST_SCALE := 0.62
const ST_PIVOT := Vector2(49, 74)                 # chân hòm (giữa đáy) trong ảnh gốc
const SHAKE_PERIOD := 2.6                         # cứ chừng này giây lắc một lần
const SHAKE_LEN := 0.6                            # mỗi đợt lắc kéo dài
const _CORNERS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
const _UVS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
static var _tex := {}
static var _sh_tex: Texture2D = null


## Bóng elip mờ viền (dựng một lần).
static func _shadow_tex() -> Texture2D:
	if _sh_tex == null:
		var w := 32
		var h := 12
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var dx := (x + 0.5 - w * 0.5) / (w * 0.5)
				var dy := (y + 0.5 - h * 0.5) / (h * 0.5)
				var d := sqrt(dx * dx + dy * dy)
				img.set_pixel(x, y, Color(0, 0, 0, clampf((1.0 - d) * 2.2, 0.0, 1.0) * 0.32))
		_sh_tex = ImageTexture.create_from_image(img)
	return _sh_tex


static func _tex_of(f: String) -> Texture2D:
	if _tex.has(f):
		return _tex[f]
	var t: Texture2D = null
	if ResourceLoader.exists(DIR + f):
		t = load(DIR + f) as Texture2D
	_tex[f] = t
	return t


## Nạp sẵn ảnh hòm / xu / bóng (gọi lúc vào map) để lần quái chết đầu tiên không bị khựng vì nạp texture.
static func prewarm() -> void:
	if USE_NEW_CHEST:
		_tex_of(CHEST_STATIC)
		_shadow_tex()
	_tex_of(CHEST[0])
	_tex_of(COIN[0])


static func available() -> bool:
	return (_tex_of(CHEST[0]) != null or (USE_NEW_CHEST and _tex_of(CHEST_STATIC) != null)) and _tex_of(COIN[0]) != null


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
	var tex := _tex_of(CHEST_STATIC) if USE_NEW_CHEST else null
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
	# bóng mờ dưới hòm: texture elip dựng sẵn 1 lần (rẻ hơn dựng + chia tam giác đa giác mỗi khung hình)
	var sh_tex := _shadow_tex()
	var sh_k := 1.0 - hop * 0.06
	var sh_sz := Vector2(tile * 0.80 * sh_k, tile * 0.24 * sh_k)
	var sh_c := tl + Vector2(tile * 0.5, tile * 0.82 + 1.0)
	ci.draw_texture_rect(sh_tex, Rect2(sh_c - sh_sz * 0.5, sh_sz), false, Color(1, 1, 1, 1.0 - hop * 0.07))
	# hòm: 1 quad có xoay (draw_primitive 4 đỉnh, không phải chia tam giác)
	var foot := tl + Vector2(tile * 0.5, tile * 0.82 - hop)
	var cs: Array = _CORNERS
	var p0: Vector2 = foot + ((cs[0] * 100.0 - ST_PIVOT) * sc).rotated(rot)
	var p1: Vector2 = foot + ((cs[1] * 100.0 - ST_PIVOT) * sc).rotated(rot)
	var p2: Vector2 = foot + ((cs[2] * 100.0 - ST_PIVOT) * sc).rotated(rot)
	var p3: Vector2 = foot + ((cs[3] * 100.0 - ST_PIVOT) * sc).rotated(rot)
	ci.draw_primitive(PackedVector2Array([p0, p1, p2, p3]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array(_UVS), tex)


## fade: 1 = rõ hẳn, 0 = biến mất.
static func draw_coin(ci: CanvasItem, tl: Vector2, tile: float, t: float, seed: int, fade: float) -> void:
	if fade > 0.0:
		_draw_sheet(ci, COIN, tl, tile, t, seed, clampf(fade, 0.0, 1.0))
