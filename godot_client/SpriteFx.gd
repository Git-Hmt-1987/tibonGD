class_name SpriteFx
extends RefCounted
## Hiệu ứng "juice" dùng chung cho CreepSprite / VocSprite / NpcSprite.
##
## QUAN TRỌNG: KHÔNG dùng draw_set_transform ở đây. WorldView._draw() đã đặt transform
## `draw_set_transform(c * (1 - zoom), 0, Vector2(zoom, zoom))` cho cả frame; ghi đè sẽ làm
## mất zoom toàn màn hình. Mọi biến dạng được làm bằng số học trên Rect2 của
## draw_texture_rect_region (squash/stretch + dịch chuyển, neo ở điểm chân).

## Vẽ 1 khung atlas neo ở chân.
## tex/src      : texture + vùng khung trong atlas
## feet_screen  : điểm chân trên màn hình (giữa-đáy ô)
## feet_off     : vị trí pixel chân trong khung, ĐÃ nhân scale (feet * sc)
## size         : kích thước khung ĐÃ nhân scale (src.size * sc)
## kx, ky       : squash/stretch (1.0 = giữ nguyên), neo ở chân
## off          : dịch chuyển thêm (px), âm y = nhảy lên
## flip         : lật ngang quanh trục dọc qua chân
static func blit(ci: CanvasItem, tex: Texture2D, src: Rect2, feet_screen: Vector2,
		feet_off: Vector2, size: Vector2, kx: float, ky: float, off: Vector2,
		flip: bool, tint: Color) -> void:
	var w: float = size.x * kx
	var h: float = size.y * ky
	var ax: float = feet_off.x * kx
	var ay: float = feet_off.y * ky
	var f: Vector2 = feet_screen + off
	if flip:
		# lật quanh trục dọc qua chân (không phải giữa khung) để chân không bị lệch
		ci.draw_texture_rect_region(tex, Rect2(Vector2(f.x - (w - ax), f.y - ay), Vector2(-w, h)), src, tint)
	else:
		ci.draw_texture_rect_region(tex, Rect2(Vector2(f.x - ax, f.y - ay), Vector2(w, h)), src, tint)

## Bóng đổ ellipse mờ dưới chân. Vẽ TRƯỚC sprite để nằm dưới.
static func shadow(ci: CanvasItem, feet: Vector2, rx: float, ry: float, a := 0.20) -> void:
	if rx <= 0.5 or ry <= 0.2 or a <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * float(i) / 16.0
		pts.append(feet + Vector2(cos(ang) * rx, sin(ang) * ry))
	ci.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, a))

## Vector đơn vị theo hướng, khớp thứ tự VocSprite.Dir (0=S, 1=N, 2=W, 3=E, 4=SW, 5=SE, 6=NW, 7=NE).
## (Không tham chiếu VocSprite ở đây để tránh phụ thuộc vòng giữa các class_name.)
static func dir_vec(dir: int) -> Vector2:
	match dir:
		1:
			return Vector2(0, -1)
		2:
			return Vector2(-1, 0)
		3:
			return Vector2(1, 0)
		4:
			return Vector2(-0.7071, 0.7071)    # SW
		5:
			return Vector2(0.7071, 0.7071)     # SE
		6:
			return Vector2(-0.7071, -0.7071)   # NW
		7:
			return Vector2(0.7071, -0.7071)    # NE
	return Vector2(0, 1)

## Pha dao động riêng cho từng tên/nhân vật (radian): mỗi con "thở" lệch nhau, không nhấp nhô đồng loạt.
static func phase_of(key: String) -> float:
	return float(key.hash() % 628) / 100.0

## Số ô đi được cho 1 CHU KỲ animation đi (mọi sprite: quái 4 khung, hero 9 khung, NPC 4 khung đều = 2 bước).
## Pha animation tính theo QUÃNG ĐƯỜNG đã trượt (không theo thời gian) -> chân bám đất, tự đúng khi bị haste/paralyze
## hay bước chéo (chậm hơn 1.5x) vì quãng đường mỗi bước khác nhau. Tăng lên = chân quẩy chậm lại, giảm = nhanh hơn.
const WALK_STRIDE := 2.0
