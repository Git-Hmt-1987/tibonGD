class_name NpcSprite
extends RefCounted
## Sprite NPC có animation đi 4 hướng (16 nhân vật: res://sprites/npc/npc_01.png .. npc_16.png).
## Mỗi PNG = 3 cột x 4 hàng, ô 48x72: hàng 0 xuống (S), 1 trái (W), 2 phải (E), 3 lên (N); cột 1 = đứng, cột 0 và 2 = hai bước chân.
## Đi bộ lặp 1-0-1-2. Chân nằm đáy ô (giữa ngang). NPC gán sprite bằng trường `sprite` trong tibia_py/npc_data/npcs.json.
## WorldView._draw_npc gọi NpcSprite.draw; hướng/đang đi lấy từ WorldView.facing / _walking (cùng nguồn với nhân vật người chơi).

const PATH := "res://sprites/npc/%s.png"
const CELL := Vector2(48, 72)
const FEET := Vector2(24, 72)        # neo chân trong ô
const SCALE := 1.0                   # 1 px sprite = 1 px thế giới (nhân vật cao ~57px, cùng cỡ nhân vật người chơi)
const WALK_SEQ := [1, 0, 1, 2]
const WALK_FPS := 8.0                # 4 khung / 0.5s = 1 chu kỳ bước mỗi ô ở tốc độ NPC (0.45s/ô)
const ROW := [0, 3, 1, 2]            # theo VocSprite.Dir (S, N, W, E) -> hàng trong sheet (xuống, lên, trái, phải)

# ---------- "juice" (chỉnh ở đây) ----------
const JUICE_SHADOW_A := 0.18
const JUICE_SHADOW_W := 0.78     # bán trục ngang / nửa ô
const JUICE_SHADOW_H := 0.045    # bán trục dọc / chiều cao khung
const JUICE_BREATH := 0.010      # nhịp thở khi đứng
const JUICE_WALK_BOB := 0.018    # nhún khi đi
const JUICE_WALK_SQUASH := 0.010

## top = hàng pixel đỉnh đầu trong ô (để đặt tên phía trên đầu). Thêm nhân vật mới: thêm PNG cùng quy cách + 1 dòng ở đây.
const SPECS := {
	"npc_01": {"top": 13},   # Nữ tu xám
	"npc_02": {"top": 13},   # Nữ tu xanh đen
	"npc_03": {"top": 15},   # Người đàn ông mũ kem, áo vest nâu
	"npc_04": {"top": 14},   # Người đàn ông tóc vàng, râu
	"npc_05": {"top": 15},   # Cô gái mũ trùm tím
	"npc_06": {"top": 14},   # Cô gái mũ nâu cắm lông
	"npc_07": {"top": 13},   # Cung thủ mũ xanh lá cắm lông
	"npc_08": {"top": 14},   # Người đàn ông mũ xanh dương
	"npc_09": {"top": 16},   # Ông lão mũ xám
	"npc_10": {"top": 17},   # Người mũ trùm vàng nhạt
	"npc_11": {"top": 17},   # Người đàn ông tóc đen, áo xám
	"npc_12": {"top": 16},   # Người đàn ông tóc nâu, áo xanh lá
	"npc_13": {"top": 24},   # Cậu bé mũ kem
	"npc_14": {"top": 25},   # Cậu bé tóc nâu
	"npc_15": {"top": 24},   # Cô bé khăn trắng
	"npc_16": {"top": 25},   # Cô bé tóc tết
}

static var _tex := {}
static var _tried := {}


static func has(id: String) -> bool:
	return SPECS.has(id) and texture(id) != null


static func texture(id: String) -> Texture2D:
	if not _tex.has(id) and not _tried.get(id, false):
		_tried[id] = true
		var path := PATH % id
		if ResourceLoader.exists(path):
			_tex[id] = load(path)
		else:
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img:
				_tex[id] = ImageTexture.create_from_image(img)
	return _tex.get(id, null)


## Chiều cao từ chân tới đỉnh đầu (px thế giới): đặt tên/chức danh phía trên.
static func height(id: String) -> float:
	return (CELL.y - float(SPECS[id]["top"])) * SCALE


## Vẽ lên CanvasItem `ci` (trong _draw): chân ở giữa-đáy ô `tile_pos` (góc trái-trên ô, cạnh `tile`).
## dir = VocSprite.Dir; walking: đang đi; t = giây kể từ lúc bắt đầu chuỗi đi (chu kỳ chân).
## clock = đồng hồ toàn cục (WorldView.anim) để NPC "thở" khi đứng yên; <0 thì dùng t.
## wdist = quãng đường đã trượt (ô) khi đi: >= 0 thì chọn khung + nhún theo quãng đường (chân bám đất).
static func draw(ci: CanvasItem, id: String, tile_pos: Vector2, tile: float, dir: int, walking: bool, t: float,
		tint := Color.WHITE, clock := -1.0, wdist := -1.0) -> void:
	var tex := texture(id)
	if tex == null:
		return
	var col := 1
	var ph := 0.0
	if walking:
		if wdist >= 0.0:
			ph = fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0)
			col = int(WALK_SEQ[int(ph * float(WALK_SEQ.size())) % WALK_SEQ.size()])
		else:
			col = int(WALK_SEQ[int(maxf(t, 0.0) * WALK_FPS) % WALK_SEQ.size()])
	var src := Rect2(float(col) * CELL.x, float(ROW[clampi(dir, 0, 3)]) * CELL.y, CELL.x, CELL.y)
	var feet_screen := tile_pos + Vector2(tile / 2.0, tile - 1.0)
	var size := CELL * SCALE
	var feet_off := FEET * SCALE
	var kx := 1.0
	var ky := 1.0
	var off := Vector2.ZERO
	if walking:
		# nhún nhẹ theo nhịp chân (pha = 0..1 trong 1 chu kỳ = 2 bước)
		if wdist < 0.0:
			ph = fposmod(maxf(t, 0.0) * WALK_FPS / float(WALK_SEQ.size()), 1.0)
		off.y = -absf(sin(ph * TAU)) * feet_off.y * JUICE_WALK_BOB
		ky = 1.0 + JUICE_WALK_SQUASH * sin(ph * TAU)
	else:
		var br := sin((clock if clock >= 0.0 else t) * 1.7 + SpriteFx.phase_of(id))
		ky = 1.0 + JUICE_BREATH * br
	SpriteFx.shadow(ci, feet_screen + Vector2(0, -1), feet_off.x * JUICE_SHADOW_W,
		feet_off.y * JUICE_SHADOW_H, JUICE_SHADOW_A)
	SpriteFx.blit(ci, tex, src, feet_screen, feet_off, size, kx, ky, off, false, tint)
