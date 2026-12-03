class_name MapBake
extends Node2D
## "NƯỚNG" lớp nền tĩnh của map (nền + tường + nhà + vật trang trí) thành các ảnh khối CH x CH ô MỘT LẦN lúc vào map,
## rồi mỗi khung chỉ vẽ vài chục khối thay vì hàng nghìn lệnh vẽ từng ô/sprite. Máy yếu (CPU 1 nhân chậm, card cũ) tụt FPS
## chủ yếu vì SỐ LỆNH VẼ mỗi khung, nên đây là chỗ cắt nặng nhất. Đổi lại: vào map lâu hơn chút (nướng nền lần đầu).
##
## Không biết gì về game: người dùng truyền `paint(ci, rect)` = hàm vẽ các ô thuộc `rect` (ô (x,y) nằm ở ((x-rect.x)*tile, (y-rect.y)*tile)).
## Cách dùng: begin(...) khi map/nội dung nền đổi -> mỗi khung gọi is_ready(); sẵn sàng thì draw_visible(); chưa sẵn sàng thì vẽ kiểu cũ.

const CH := 16          # cạnh khối (ô). 16 ô x 32px = 512px
const PER_FRAME := 6    # số khối tạo mỗi khung (rải ra để không đóng băng cả giây)
const SETTLE_FRAMES := 3

var sig := ""
var area := Rect2i()    # vùng ô đã nướng (căn theo khối)
var done := false
var _tile := 32.0
var _scale := 1.0
var _paint: Callable
var _filter := Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
var _vps := {}          # Vector2i (khối) -> SubViewport
var _todo: Array = []
var _wait := 0


class Painter extends Node2D:
	var cb: Callable
	var rect := Rect2i()
	func _draw() -> void:
		cb.call(self, rect)


## tiles: vùng ô cần phủ (map + lề). scale: = zoom hiện tại (nướng đúng độ phân giải đang hiển thị -> sắc nét như vẽ trực tiếp).
func begin(new_sig: String, tiles: Rect2i, paint_cb: Callable, tile: float, scale_px: float, filter: int, need_cb: Callable = Callable()) -> void:
	clear()
	sig = new_sig
	_paint = paint_cb
	_tile = tile
	_scale = scale_px
	_filter = filter
	var c0 := Vector2i(floori(float(tiles.position.x) / CH), floori(float(tiles.position.y) / CH))
	var c1 := Vector2i(ceili(float(tiles.end.x) / CH), ceili(float(tiles.end.y) / CH))
	area = Rect2i(c0 * CH, (c1 - c0) * CH)
	for cy in range(c0.y, c1.y):
		for cx in range(c0.x, c1.x):
			# need_cb(rect) = false -> khối trống, khỏi tạo (tiết kiệm VRAM cho lớp thưa như cây)
			if need_cb.is_valid() and not need_cb.call(Rect2i(cx * CH, cy * CH, CH, CH)):
				continue
			_todo.append(Vector2i(cx, cy))
	set_process(true)


func clear() -> void:
	for k in _vps:
		(_vps[k] as SubViewport).queue_free()
	_vps.clear()
	_todo.clear()
	done = false
	_wait = 0
	sig = ""


func _process(_dt: float) -> void:
	if done:
		return
	var n := 0
	while n < PER_FRAME and not _todo.is_empty():
		_spawn(_todo.pop_back())
		n += 1
	if _todo.is_empty():
		_wait += 1
		if _wait >= SETTLE_FRAMES:
			done = true
			set_process(false)


func _spawn(ck: Vector2i) -> void:
	var px := int(ceil(CH * _tile * _scale))
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.canvas_item_default_texture_filter = _filter
	var p := Painter.new()
	p.cb = _paint
	p.rect = Rect2i(ck * CH, Vector2i(CH, CH))
	p.scale = Vector2(float(px) / (CH * _tile), float(px) / (CH * _tile))
	vp.add_child(p)
	add_child(vp)
	_vps[ck] = vp


func is_ready(for_sig: String) -> bool:
	return done and sig == for_sig


## Vẽ các khối giao với vr. base = vị trí (toạ độ vẽ của `ci`) của góc trái-trên ô (0,0).
func draw_visible(ci: CanvasItem, base: Vector2, vr: Rect2i) -> void:
	var c0 := Vector2i(floori(float(vr.position.x) / CH), floori(float(vr.position.y) / CH))
	var c1 := Vector2i(floori(float(vr.end.x - 1) / CH), floori(float(vr.end.y - 1) / CH))
	var side := CH * _tile
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var vp = _vps.get(Vector2i(cx, cy))
			if vp == null:
				continue
			var pos := base + Vector2(cx, cy) * side
			# +1px phải/dưới: phủ khe hở khi toạ độ lẻ (camera trượt mượt)
			ci.draw_texture_rect((vp as SubViewport).get_texture(), Rect2(pos, Vector2(side + 1.0, side + 1.0)), false)
