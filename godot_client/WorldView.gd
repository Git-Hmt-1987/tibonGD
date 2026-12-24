class_name WorldView
extends Node2D
## Vẽ thế giới: lưới, tường demo, actors procedural (hero/quái) + flash khi trúng đòn.
## Tọa độ tuyệt đối neo ở anchor (follow player), W = lên trên (y-1) giống Tibia.
## Khi có sprite thật (Tibia.spr -> PNG): thay _draw_creature_placeholder bằng AnimatedSprite2D,
## dùng sprite_ids từ tibia_py.items.load_sprites() (lookType Rat=21, Rotworm=26...).
## D2: quái là KHỐI MÀU TẠM suy ra từ thông số (max_hp), không còn vẽ riêng theo tên quái.

const TILE := 32.0   # 1 ô = 32px (asset 64px vẽ tỉ lệ 0.5; sprite hero cao ≈ 1 ô)
const GRID_R := 13
const TREE_FADE_ALPHA := 0.45   # độ mờ của cây khi có nhân vật/quái đứng dưới tán
const DROP_TILES := 2.0   # hero đứng thấp hơn tâm màn hình 2 ô (cân đối hơn, thấy nhiều phía trên hơn)
const ZOOM_LEVELS := [1.0, 1.3, 1.6]   # nấc phóng to (cuộn chuột đổi nấc)

var tiles := {}    # id -> Vector2i
var kinds := {}    # id -> String
var names := {}    # id -> String
var hps := {}      # id -> [hp, max_hp]
var anchor := Vector2i(20, 20)
var follow := true  # camera bám theo player
var target := ""
var dest := Vector2i(-1, -1)  # điểm đến của goto (vẽ dấu X)
var player_id := "local"
var walls: Array = []
var gates: Array = []  # [{x, y}] cổng warp
var gate_fx := {}      # Vector2i -> "rift:<kit>" | "exit" (server gates[i].fx): cổng dungeon vẽ bằng GateRift (vết nứt / cột sáng)
var levers: Array = []  # cần gạt boss [{id,boss,name,x,y,platforms:[[x,y]],min_players,level}] (gói map.levers)
var bg := Color(0.16, 0.28, 0.16)
## Tầm nhìn kiểu Tibia: số ô NGANG tối đa nhìn thấy khi zoom nấc đầu. Màn hình rộng hơn thì tự phóng to (base_zoom) cho vừa số ô này, nên
## số quái/ô phải vẽ không phình theo độ phân giải (1920px ngang: 60 ô -> 30 ô, ~4 lần ít quái hơn). 0 = tắt (zoom như cũ). Màn nhỏ (điện thoại) không đổi.
const VIEW_TILES_W := 30
const BASE_ZOOM_STEP := 0.25   # base_zoom làm tròn theo bậc này (kéo giãn cửa sổ không bắt nướng lại nền liên tục)
const BAKE_MAX_SCALE := 1.5    # độ phân giải tối đa của nền nướng (zoom cao hơn thì phóng ảnh nướng lên: giữ VRAM + không vượt BAKE_MAX_PIXELS)
var base_zoom := 1.0
var full_size := Vector2(1280, 720):   # TOÀN màn hình: vùng vẽ + vùng nhận click (Main._layout gán). view_size chỉ để canh tâm camera
	set(v):
		full_size = v
		_update_base_zoom()
var view_size := Vector2(1048, 552)  # vùng game = cửa sổ - sidebar - chat

var zoom := 1.0           # hệ số phóng to hiện tại (một trong ZOOM_LEVELS)
var zoom_idx := 0
var _in_draw := false     # đang trong _draw (đã áp transform zoom) -> tile_to_screen trả tọa độ chưa zoom
var map_id := ""
var map_theme := "grass"       # giao diện map (MapArt.theme_def): grass / mine / hell / desert
var map_w := 0
var map_h := 0
var wall_set := {}          # Vector2i -> true (tra cứu nhanh khi vẽ tường đá)
var decor: Array = []       # MapArt.gen_decor: cây + props (chỉ hình, không va chạm)
var tree_alpha := {}        # index cây -> alpha hiện tại (mờ dần mượt)
var _dt := 0.016
var anim := 0.0
var moved_at := {}  # pid -> anim time lúc đổi ô (đi bộ thì quẫy chân)
var flash := {}     # pid -> tới khi nào còn trắng (trúng đòn)
var slashes: Array = []  # {a, b, until} gạch chém giữa 2 ô
var skip_field_blocks := false     # [VFX] true: field không chặn (fire/poison/energy) do VfxBridge vẽ -> không vẽ khối màu tạm
var skip_gate_overlay := false     # [VFX] true: cổng warp do VfxBridge vẽ (ar_portal) -> bỏ ô phủ xanh + viền trắng
var map_fields: Dictionary = {}   # Vector2i -> {kind, blocking}: field/tường trên map (gói fields/field/field_rm, làn F8)
var aim_active := false           # đang ngắm rune lên ô đất (server gửi `aim`): vẽ ô dưới con trỏ
var fx_cells: Array = []    # {cells: Array[Vector2i], t0, until, color} hiệu ứng ma thuật trên ô (gói fx.tiles)
var fx_shots: Array = []    # {a, b, t0, until, color} đạn bay (gói fx.ani)
var npc_sprites := {}       # id NPC -> id sprite (npc_01..npc_16, NpcSprite): có thì vẽ nhân vật 4 hướng thay hình khối
var npc_titles := {}        # id NPC -> chức danh hiện dưới tên (spawn.title)
var npc_types := {}         # id NPC -> npc_type ("spell"/"shop"/"teleport"/"depot"/"house"); "depot" vẽ rương, "house" vẽ ngôi nhà nhỏ (Main điền khi spawn)
var _roof_a := {}             # house_id -> độ đục mái (1 = đóng mái, 0 = trong suốt khi hero ở trong nhà)
var houses: Array = []      # gói `map.houses` (server houses.public + status khi qua house_pub): nhà của map hiện tại, vẽ ở _draw_houses
var party_of := {}           # id người chơi -> id party (spawn.party): vẽ cờ party trên đầu
var party_leader := {}       # id -> true nếu là leader
var emblem := {}            # id người chơi -> {e:1..5, guild, nick}: huy hiệu guild NHƯ MÌNH THẤY (gói `guild_emblem`): 1 đồng minh · 2 kẻ địch · 3 trung lập · 4 cùng guild · 5 guild khác
var skull := {}             # id người chơi -> skull NHƯ MÌNH THẤY (gói `skull`): 0 không · 1 vàng · 2 xanh lá · 3 trắng · 4 đỏ · 5 đen · 6 cam
var prot := {}              # id người chơi -> thời điểm (giây, Time) hết bảo vệ PvP (gói `pvp_prot`): vẽ vòng khiên dưới chân
const SKULL_ICONS := ["", "skull_yellow", "skull_green", "skull_white", "skull_red", "skull_black", "skull_orange"]
var _skull_tex := {}
var sleeping := {}          # id -> true: đang ngủ trên giường (gói `sleep`, spawn.sleeping) -> vẽ Zzz + phủ xanh tối
var my_name := ""           # tên nhân vật mình: so với house.owner để biết nhà của mình (cửa mở)
var looks := {}             # id -> {color: Color, size: float(ô)} — tùy chọn do server gửi (spawn.color / spawn.size)
# --- Animation vocation (VocSprite.gd) ---
var vocations := {}   # pid -> vocation id (1..4 có sprite trong VocSprite.SPECS; Main.gd điền khi hello/spawn)
var facing := {}      # pid -> VocSprite.Dir (4 hướng; quái/NPC dùng)
var facing8 := {}     # pid -> VocSprite.Dir 8 hướng (người chơi: có thêm 4 hướng chéo; vocation spec cũ tự rút về 4 hướng)
const SLOW_STEP_S := 0.55   # bước chậm hơn mức này (bị chậm / paralyze) -> dùng clip đi chậm thay vì chạy
var harmony := {}     # pid -> số linh cầu Harmony (Monk, 0..5): vẽ cầu sáng xoay trên đầu
var virtue := {}      # pid -> Virtue đang bật (0 không, 1 Harmony, 2 Justice, 3 Sustain): đổi màu cầu
const ORB_SLOTS := 5
const ORB_COLORS := [Color(1.0, 0.86, 0.38), Color(0.45, 0.82, 1.0), Color(1.0, 0.5, 0.32), Color(0.5, 1.0, 0.58)]
var swing_at := {}    # pid -> anim time bắt đầu đánh thường
var swing_n := {}     # pid -> số lần đánh thường (chọn biến thể clip bắn: VocSprite spec v2 xoay vòng)
var cast_n := {}      # pid -> số lần thi pháp (chọn biến thể clip cast)
var cheer_at := {}    # pid -> anim time bắt đầu ăn mừng (lên cấp)
var cast_at := {}     # pid -> anim time bắt đầu thi pháp
var dead_until := {}  # pid -> tới khi nào còn nằm gục
var dead_at := {}     # pid -> anim time lúc chết (để chạy animation ngã + mờ dần)
var walk_start := {}  # pid -> anim time bắt đầu 1 chuỗi đi liên tục (chu kỳ chân chạy liên tục, không reset mỗi bước)
var invisible := {}   # pid -> true: đang tàng hình (server gửi spawn.invisible / gói invisible). Người khác/quái: không vẽ; chính mình: vẽ kèm nhãn
var auto_origin := Vector2i(-1, -1)   # điểm xuất phát của Auto (server gửi); x<0 = chưa bật -> vẽ thử quanh hero
var auto_range := 0.0   # >0: bán kính (ô) vòng tròn nét đứt quanh hero khi AUTO bật (Main đặt mỗi frame)
var vis := {}         # pid -> vị trí hiển thị (ô, số thực) trượt mượt tới tiles[pid]
var step_dur := {}      # pid -> thời gian 1 bước (s) dùng để trượt = max(nhịp thực đo được, nhịp danh nghĩa server gửi)
var step_nominal := {}  # pid -> nhịp danh nghĩa (s) do server gửi (`ms`), nạp qua set_step_ms(). step_dur KHÔNG BAO GIỜ thấp hơn mức này -> hết "tăng tốc"
var step_ema := {}      # pid -> nhịp thực đo từ khoảng cách giữa 2 gói `move` (làm mượt). Giữ phím: lệnh đến trễ 0-50ms nên nhịp thực > danh nghĩa -> trượt chậm lại theo, hết khựng
## Main đặt true khi người chơi đang GIỮ phím đi: nhân vật của mình trượt theo bộ điều khiển "bám sau" (xem _glide) để không đứng
## chờ gói `move` trễ do ping/jitter giữa 2 bước (đó là cảnh khựng khi giữ phím). Quái / người khác / click đất / auto không dùng.
var smooth_hold := false
const HOLD_LAG := 1.15           # giữ phím: nhân vật hiển thị chậm hơn ô thật trung bình chừng này ô (đệm hấp thụ jitter ~ 0.15 bước)
const HOLD_MIN_SPEED := 0.7      # tốc độ trượt tối thiểu (x tốc độ bước) để không bò chậm khi sắp tới
var step_from_ms := {}  # (không còn dùng; giữ để bản Main.gd cũ gán vào vẫn chạy)
var _guild_i := 0      # chỉ số đồ đạc Guild House đã vẽ trong lượt _draw (vẽ xen với nhân vật theo hàng)
var walk_dist := {}   # pid -> quãng đường đã trượt (ô): pha animation đi tính theo quãng đường -> chân bám đất
var cam_off := Vector2.ZERO  # lệch camera (ô) = vis của mình - ô của mình -> cuộn nền mượt
var last_tile := {}   # pid -> ô trước đó (suy ra hướng đi; Main truyền cùng 1 Dictionary nên không so với `tiles` được)

# ---------- trượt + nhịp animation đi (chỉnh ở đây) ----------
const GLIDE_OVERSPEED := 1.02    # trượt nhanh hơn nhịp server 2% (trước là 1.1: tới sớm rồi đứng chờ ~27ms mỗi ô)
const WALK_END_EXTRA := 0.05     # đệm sau "lúc đáng lẽ đã tới ô": bù jitter mạng giữa 2 bước (không nháy về tư thế đứng),
								 # dừng lại thì chỉ còn bước tại chỗ ~0.05s (trước là 0.45s = 1.5 bước)

func _process(dt):
	_dt = dt
	anim += dt
	_glide(dt)
	_bake_update()
	queue_redraw()

## Trượt vis[pid] tới ô thật với vận tốc = 1 ô / step_dur (nhanh hơn server 2% để luôn kịp bước kế tiếp).
## Quãng đường trượt được cộng vào `walk_dist` -> pha animation đi bám đúng quãng đường (chân không trượt).
func _glide(dt: float) -> void:
	for id in tiles:
		var tgt := Vector2(tiles[id])
		if not vis.has(id):
			vis[id] = tgt
			walk_dist[id] = 0.0
			continue
		var cur: Vector2 = vis[id]
		var dist := cur.distance_to(tgt)
		if dist > 2.5:
			vis[id] = tgt   # dịch chuyển xa (warp/respawn): không trượt
			walk_dist[id] = 0.0
		elif dist > 0.0:
			var spd := GLIDE_OVERSPEED / clampf(float(step_dur.get(id, 0.3)), 0.06, 0.8)   # ô/giây
			if smooth_hold and id == player_id:
				# giữ phím: vận tốc tỉ lệ với khoảng cách còn lại -> luôn chạy liên tục, lệch đều quanh HOLD_LAG ô sau ô thật,
				# gói trễ vài chục ms không làm nhân vật/camera dừng; tốc độ trung bình vẫn đúng 1 ô / step_dur.
				spd = clampf(dist / HOLD_LAG, HOLD_MIN_SPEED, 3.0) / clampf(float(step_dur.get(id, 0.3)), 0.06, 0.8)
			elif dist > 1.2:
				spd *= dist   # tụt lại sau: đuổi nhanh dần
			var moved := minf(dist, spd * dt)
			vis[id] = cur.move_toward(tgt, spd * dt)
			# giữ quãng đường trong khoảng nhỏ (bội số của stride -> pha không nhảy) để không mất độ chính xác float
			walk_dist[id] = fposmod(float(walk_dist.get(id, 0.0)) + moved, SpriteFx.WALK_STRIDE * 8.0)
	for id in vis.keys():
		if not tiles.has(id):
			vis.erase(id)
			step_dur.erase(id)
			step_nominal.erase(id)
			step_ema.erase(id)
			step_from_ms.erase(id)
			walk_dist.erase(id)
	cam_off = Vector2.ZERO
	if follow and tiles.has(player_id) and vis.has(player_id) and anchor == tiles[player_id]:
		cam_off = vis[player_id] - Vector2(tiles[player_id])

## Vị trí vẽ (góc trái-trên) của 1 thực thể: ô thật + phần trượt.
func actor_screen(pid: String) -> Vector2:
	var z := 1.0 if _in_draw else zoom
	var off: Vector2 = (vis.get(pid, Vector2(tiles[pid])) - Vector2(tiles[pid]))
	return tile_to_screen(tiles[pid]) + off * TILE * z

## Nhịp bước danh nghĩa (giây) server gửi trong gói move/creature_move (`ms`). Gói không có `ms` (dịch chuyển: giường, hồi sinh...) thì KHÔNG gọi hàm này.
func set_step_ms(id: String, sec: float) -> void:
	var nom := clampf(sec, 0.06, 1.5)
	step_nominal[id] = nom
	if not step_dur.has(id):
		step_dur[id] = nom
	elif float(step_dur[id]) < nom:
		step_dur[id] = nom   # đổi tốc độ (haste/slow) -> áp ngay, không đợi gói sau

func set_data(t: Dictionary, k: Dictionary, n: Dictionary, h: Dictionary, pid: String):
	for id in t:
		var cur: Vector2i = t[id]
		if last_tile.has(id) and last_tile[id] != cur:
			var dtm := anim - float(moved_at.get(id, -9.0))
			if dtm < 1.0:
				var nom: float = float(step_nominal.get(id, 0.0))                      # nhịp server gửi (0 = chưa có)
				var meas: float = dtm if nom <= 0.0 else minf(dtm, nom * 1.35)          # gói trễ do mạng không kéo nhịp trượt chậm quá
				var ema: float = lerpf(float(step_ema.get(id, meas)), meas, 0.5)         # làm mượt nhịp bước
				step_ema[id] = ema
				step_dur[id] = maxf(ema, nom)   # không nhanh hơn nhịp server (hết tăng tốc khi 2 gói dồn), chậm theo nhịp thực khi giữ phím (hết khựng)
			if dtm >= _walk_gap(id):
				walk_start[id] = anim   # chuỗi đi mới (đã đứng yên đủ lâu) -> chu kỳ chân bắt đầu từ khung đầu
			moved_at[id] = anim
			var d: Vector2i = cur - last_tile[id]
			if absi(d.x) <= 1 and absi(d.y) <= 1:
				facing[id] = VocSprite.dir_from_delta(d.x, d.y, facing.get(id, VocSprite.Dir.S))
				facing8[id] = VocSprite.dir8_from_delta(d.x, d.y, facing8.get(id, facing[id]))
		last_tile[id] = cur
	for id in last_tile.keys():
		if not t.has(id):
			last_tile.erase(id)
	tiles = t
	kinds = k
	names = n
	hps = h
	player_id = pid

func hit(pid: String):
	flash[pid] = anim + 0.25

## Gói `fx` của server: `tiles` = các ô bị hiệu ứng ma thuật; `ani` + `from` = đạn bay tới ô xa nhất.
## CONST_ME_*/CONST_ANI_* chưa có sprite nên chỉ vẽ khối màu tạm (thông số đúng, hình thay sau).
func add_fx(from_t: Vector2i, cells_in: Array, has_ani: bool, has_me: bool, col := Color(1.0, 0.55, 0.15), defs := {}):
	var cells: Array = []
	for c in cells_in:
		cells.append(Vector2i(int(c[0]), int(c[1])))
	if has_ani and not cells.is_empty():
		var far: Vector2i = cells[0]
		for c in cells:
			if maxi(absi(c.x - from_t.x), absi(c.y - from_t.y)) > maxi(absi(far.x - from_t.x), absi(far.y - from_t.y)):
				far = c
		fx_shots.append({"a": from_t, "b": far, "t0": anim, "until": anim + 0.25, "color": col, "def": defs.get("shot", {})})
	if has_me and not cells.is_empty():
		var cdef: Dictionary = defs.get("cell", {})   # [SKIN] sprite thật (FxLib) nếu có, rỗng = khối màu tạm
		fx_cells.append({"cells": cells, "t0": anim, "until": anim + (FxLib.duration(cdef) if not cdef.is_empty() else 0.45), "color": col, "def": cdef})

## Gói `area_fx` (B4/A6): `tiles` = [[x,y],...] tuyệt đối. Mỗi lần gửi = một nhịp hiệu ứng ~0.45s. Giới hạn 400 ô/gói để gói xấu
## (hoặc vùng khổng lồ) không làm tràn bộ nhớ vẽ.
func add_area_fx(tiles_in: Array, col: Color, def := {}) -> void:
	var cells: Array = []
	for c in tiles_in:
		if c is Array and c.size() >= 2:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		if cells.size() >= 400:
			break
	if not cells.is_empty():
		fx_cells.append({"cells": cells, "t0": anim, "until": anim + (FxLib.duration(def) if not def.is_empty() else 0.45), "color": col, "def": def})

## [SKIN] Hiệu ứng 1 lần trên đúng 1 ô (trúng đòn / hồi máu / chết / mana shield...). def lấy từ FxLib.for_hit(...).
func add_tile_fx(cell: Vector2i, def: Dictionary) -> void:
	if def.is_empty():
		return
	fx_cells.append({"cells": [cell], "t0": anim, "until": anim + FxLib.duration(def), "color": Color(1, 1, 1), "def": def})

## Gói `shoot_fx` (B4/A6): đạn bay từ ô `a` tới ô `b`; thời gian bay tỉ lệ khoảng cách (tối thiểu 0.12s, tối đa 0.5s).
func add_shoot_fx(a: Vector2i, b: Vector2i, col: Color, def := {}) -> void:
	var dist := float(maxi(absi(b.x - a.x), absi(b.y - a.y)))
	var dur := clampf(0.06 * dist, 0.12, 0.5)
	fx_shots.append({"a": a, "b": b, "t0": anim, "until": anim + dur, "color": col, "def": def})

## Đạn ĐÁNH THƯỜNG XA theo vocation (hình tạm, thay sprite thật sau): 1 Sorcerer = sét, 2 Druid = đá, 3 Paladin = mũi tên.
## Knight (4) và quái không có đạn -> không làm gì. Thời gian bay tỉ lệ khoảng cách (0.15 – 0.4s).
const SHOT_VOC_STYLE := {1: "bolt", 2: "stone", 3: "arrow"}

func basic_shot(a: Vector2i, b: Vector2i, voc: int) -> void:
	var st: String = SHOT_VOC_STYLE.get(voc, "")
	if st == "":
		return
	var dist := float(maxi(absi(b.x - a.x), absi(b.y - a.y)))
	var dur := clampf(0.05 * dist, 0.15, 0.4)
	fx_shots.append({"a": a, "b": b, "t0": anim, "until": anim + dur, "style": st, "def": FxLib.for_basic(st)})   # [SKIN] fx/basic/<style>.png

## [SKIN] Vẽ đạn bằng sprite FxLib, xoay theo hướng bay (ảnh vẽ hướng →). Phải ghép với phép zoom đang dùng trong _draw().
func _draw_fx_shot_tex(d: Dictionary, pa: Vector2, pb: Vector2, u: float, age: float) -> void:
	var head := pa.lerp(pb, clampf(u, 0.0, 1.0))
	var ang := (pb - pa).angle() if pb.distance_to(pa) > 0.01 else 0.0
	var base := Transform2D(0.0, Vector2(zoom, zoom), 0.0, center() * (1.0 - zoom))   # đúng phép đặt ở đầu _draw()
	draw_set_transform_matrix(base * Transform2D(ang, head))
	FxLib.draw_at(self, d, Vector2.ZERO, TILE, age)
	draw_set_transform_matrix(base)

func _draw_shot_style(st: String, pa: Vector2, pb: Vector2, u: float) -> void:
	var k := clampf(u, 0.0, 1.0)
	var head := pa.lerp(pb, k)
	var dir := (pb - pa).normalized() if pb.distance_to(pa) > 0.01 else Vector2.RIGHT
	var perp := dir.orthogonal()
	match st:
		"stone":
			# viên đá xoay: đa giác 6 cạnh méo + vệt bụi
			var radii := [1.0, 0.75, 1.0, 0.8, 0.95, 0.7]
			var pts := PackedVector2Array()
			for i in 6:
				var ang := anim * 14.0 + TAU * float(i) / 6.0
				pts.append(head + Vector2(cos(ang), sin(ang)) * 5.5 * float(radii[i]))
			draw_colored_polygon(pts, Color(0.58, 0.52, 0.45))
			var ol := pts.duplicate()
			ol.append(pts[0])
			draw_polyline(ol, Color(0.25, 0.2, 0.15), 1.5)
			draw_circle(head - dir * 8.0, 2.0, Color(0.6, 0.55, 0.45, 0.5))
			draw_circle(head - dir * 13.0, 1.5, Color(0.6, 0.55, 0.45, 0.3))
		"bolt":
			# tia sét ngoằn ngoèo từ người bắn tới đầu đạn, nhấp nháy mỗi ~1/40s
			var n := maxi(2, int(pa.distance_to(head) / 7.0))
			var seed_i := int(anim * 40.0)
			var pts := PackedVector2Array()
			for i in n + 1:
				var base := pa.lerp(head, float(i) / float(n))
				if i > 0 and i < n:
					var r := fposmod(sin(float(i * 127 + seed_i * 311)) * 43758.5453, 1.0) - 0.5
					base += perp * r * 10.0
				pts.append(base)
			draw_polyline(pts, Color(0.35, 0.55, 1.0, 0.5), 5.0)
			draw_polyline(pts, Color(0.7, 0.88, 1.0), 2.5)
			draw_polyline(pts, Color.WHITE, 1.0)
			draw_circle(head, 4.0, Color(0.8, 0.92, 1.0, 0.8))
		"arrow":
			# mũi tên: thân nâu + đầu thép + 2 cánh lông ở đuôi, quay theo hướng bay
			var tail := head - dir * 14.0
			draw_line(tail, head, Color(0.55, 0.38, 0.2), 2.0)
			var base_pt := head - dir * 3.0
			draw_colored_polygon(PackedVector2Array([head + dir * 4.0, base_pt + perp * 3.5, base_pt - perp * 3.5]), Color(0.85, 0.87, 0.92))
			draw_line(tail, tail - dir * 3.0 + perp * 3.0, Color(0.92, 0.92, 0.92), 1.5)
			draw_line(tail, tail - dir * 3.0 - perp * 3.0, Color(0.92, 0.92, 0.92), 1.5)

## Look tùy chọn từ server (D2): col = [r,g,b] 0..1, sz = kích thước theo ô. Thiếu field thì tự suy ra từ max_hp.
func set_look(pid: String, col, sz) -> void:
	var d := {}
	if col is Array and col.size() >= 3:
		d["color"] = Color(float(col[0]), float(col[1]), float(col[2]))
	if sz != null:
		d["size"] = clampf(float(sz), 0.5, 1.0)
	looks[pid] = d

## Nhân vật `pid` vung kiếm về ô `target_tile` (Main gọi khi nhận effect `hit` có `from`).
func swing(pid: String, target_tile: Vector2i):
	swing_at[pid] = anim
	swing_n[pid] = int(swing_n.get(pid, 0)) + 1
	if tiles.has(pid):
		var d: Vector2i = target_tile - tiles[pid]
		facing[pid] = VocSprite.dir_from_delta(d.x, d.y, facing.get(pid, VocSprite.Dir.S))
		facing8[pid] = VocSprite.dir8_from_delta(d.x, d.y, facing8.get(pid, facing[pid]))

## Nhân vật `pid` thi pháp (Main gọi khi mình cast / nhận gói `fx`).
func cast(pid: String):
	if anim - float(cast_at.get(pid, -9.0)) > 0.9:   # gói fx tới ngay sau lệnh cast của chính mình: cùng 1 lần cast, không đổi biến thể giữa chừng
		cast_n[pid] = int(cast_n.get(pid, 0)) + 1
	cast_at[pid] = anim

## Ăn mừng (lên cấp): Main gọi khi nhận stats có level tăng. Chỉ vocation có clip cheer (VocSprite spec v2) mới hiện.
func cheer(pid: String):
	cheer_at[pid] = anim

## ---- Chữ "Loot of Rat: ..." nổi trên xác quái (giống Tibia): chữ trắng nhỏ, trôi nhẹ lên và mờ dần.
const LOOT_TEXT_S := 4.0       # tổng thời gian hiện
const LOOT_FADE_S := 1.5       # nửa cuối thời gian này mờ dần (giây cuối cùng)
const LOOT_RISE_PX := 14.0     # quãng trôi lên suốt thời gian hiện
var _glyphs_warm := false
var loot_texts: Array = []     # {tile: Vector2i, text: String, t0: float}

const LOOT_TEXT_ENABLED := true   # công tắc: false = tắt hẳn chữ "Loots: ..." nổi trên xác (không tạo, không vẽ)

func add_loot_text(tile: Vector2i, text: String) -> void:
	if not LOOT_TEXT_ENABLED:
		return
	for lt in loot_texts:   # nhiều xác cùng ô: đẩy dòng cũ lên để không chồng chữ
		if lt.tile == tile:
			lt["stack"] = int(lt.get("stack", 0)) + 1
	var tl := TextLine.new()   # định hình chữ MỘT lần (vẽ mỗi khung hình bằng draw_string rất tốn, nhất là trên web)
	tl.add_string(text, UiSkin.font("world"), 10)
	loot_texts.append({"tile": tile, "text": text, "t0": anim, "stack": 0, "tl": tl})
	if loot_texts.size() > 12:
		loot_texts.pop_front()

func _draw_loot_texts(font: Font) -> void:
	if not _glyphs_warm:   # vẽ thử một lần ngoài màn hình để font sinh sẵn glyph (chữ + viền) -> lần Loots đầu không giật
		_glyphs_warm = true
		PileSprite.prewarm()
		var wt := TextLine.new()
		wt.add_string("Loots: 0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz ,.'-()", font, 10)
		wt.draw_outline(get_canvas_item(), Vector2(-5000, -5000), 3, Color(0, 0, 0, 0.01))
		wt.draw(get_canvas_item(), Vector2(-5000, -5000), Color(1, 1, 1, 0.01))
	var keep: Array = []
	for lt in loot_texts:
		var age: float = anim - float(lt.t0)
		if age >= LOOT_TEXT_S:
			continue
		keep.append(lt)
		var a := 1.0 if age < LOOT_TEXT_S - LOOT_FADE_S else clampf((LOOT_TEXT_S - age) / LOOT_FADE_S, 0.0, 1.0)
		var p: Vector2 = tile_to_screen(lt.tile) + Vector2(0, -6 - LOOT_RISE_PX * clampf(age / LOOT_TEXT_S, 0.0, 1.0) - 12.0 * int(lt.get("stack", 0)))
		if not _on_screen(p):
			continue
		var tl: TextLine = lt.tl
		var pos := p + Vector2((TILE - tl.get_size().x) / 2.0, -tl.get_line_ascent())   # TextLine vẽ từ mép trên; chữ cũ canh theo đường cơ sở
		tl.draw_outline(get_canvas_item(), pos, 3, Color(0, 0, 0, 0.8 * a))
		tl.draw(get_canvas_item(), pos, Color(1, 1, 1, a))
	loot_texts = keep

func mark_dead(pid: String, seconds := 1.5):
	dead_until[pid] = anim + seconds
	dead_at[pid] = anim

## Dọn trạng thái animation của một thực thể khi bị xóa.
func set_invisible(pid: String, on: bool) -> void:
	if on:
		invisible[pid] = true
	else:
		invisible.erase(pid)
	queue_redraw()

func forget(pid: String):
	party_of.erase(pid)
	party_leader.erase(pid)
	skull.erase(pid)
	emblem.erase(pid)
	prot.erase(pid)
	sleeping.erase(pid)
	npc_types.erase(pid)
	npc_sprites.erase(pid)
	npc_titles.erase(pid)
	invisible.erase(pid)
	vocations.erase(pid)
	harmony.erase(pid)
	virtue.erase(pid)
	facing.erase(pid)
	facing8.erase(pid)
	swing_at.erase(pid)
	swing_n.erase(pid)
	cast_n.erase(pid)
	cheer_at.erase(pid)
	cast_at.erase(pid)
	dead_until.erase(pid)
	dead_at.erase(pid)
	walk_start.erase(pid)
	last_tile.erase(pid)
	moved_at.erase(pid)   # dọn nốt trạng thái animation (trước đây rò -> id dùng lại thừa hưởng nhịp đi/nháy cũ)
	flash.erase(pid)
	step_dur.erase(pid)
	step_nominal.erase(pid)
	step_ema.erase(pid)
	step_from_ms.erase(pid)
	vis.erase(pid)
	walk_dist.erase(pid)

func slash(a: Vector2i, b: Vector2i):
	slashes.append({"a": a, "b": b, "until": anim + 0.18})

func set_levers(list: Array) -> void:
	levers = list
	queue_redraw()


## ---- Dungeon (server dungeons.py): hòm thưởng giữa map boss + cổng warp ra (gói dungeon_chest / dungeon_portal; Main lưu và áp lại khi đổi map).
var dg_chest: Dictionary = {}    # {x, y, name, end_at(giây engine)}; rỗng = không có hòm (hoặc mình không nhận được)
var dg_portal: Dictionary = {}   # {x, y, end_at}


func set_dungeon_chest(d: Dictionary) -> void:
	dg_chest = d
	queue_redraw()


func set_dungeon_portal(d: Dictionary) -> void:
	dg_portal = d
	queue_redraw()


func dungeon_chest_at(t: Vector2i) -> bool:
	return not dg_chest.is_empty() and int(dg_chest.get("x", -1)) == t.x and int(dg_chest.get("y", -1)) == t.y


func _clock_txt(end_at: float) -> String:
	var left := maxi(0, int(ceil(end_at - Time.get_ticks_msec() / 1000.0)))
	return "%d:%02d" % [left / 60, left % 60]


func _draw_dungeon_objects() -> void:
	var font = UiSkin.font("world")
	if not dg_portal.is_empty():   # cổng warp: vòng xoáy tím-xanh quay
		var pp := tile_to_screen(Vector2i(int(dg_portal.get("x", 0)), int(dg_portal.get("y", 0))))
		var pc := pp + Vector2(TILE, TILE) * 0.5
		draw_circle(pc, TILE * 0.62, Color(0.25, 0.1, 0.45, 0.55))
		for k in 3:
			var r := TILE * (0.18 + 0.15 * k) + sin(anim * 3.0 + k) * 1.5
			draw_arc(pc, r, anim * (2.0 + k) + k, anim * (2.0 + k) + k + TAU * 0.72, 18, Color(0.55 + 0.1 * k, 0.45, 1.0, 0.95), 2.5)
		draw_circle(pc, TILE * 0.1, Color(0.9, 0.85, 1.0))
		var ptxt := "Cổng ra  %s" % _clock_txt(float(dg_portal.get("end_at", 0.0)))
		draw_string_outline(font, pp + Vector2(-30, -6), ptxt, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 11, 3, Color(0, 0, 0, 0.85))
		draw_string(font, pp + Vector2(-30, -6), ptxt, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 11, Color(0.85, 0.8, 1.0))
	if not dg_chest.is_empty():   # hòm thưởng: sprite hòm có sẵn (PileSprite) + vầng sáng vàng nhấp nháy
		var cp := tile_to_screen(Vector2i(int(dg_chest.get("x", 0)), int(dg_chest.get("y", 0))))
		var cc := cp + Vector2(TILE, TILE) * 0.5
		var glow := 0.35 + 0.2 * sin(anim * 4.0)
		draw_circle(cc, TILE * 0.78, Color(1.0, 0.85, 0.3, glow * 0.5))
		if PileSprite.available():
			PileSprite.draw_chest(self, cp, TILE, anim, 7)
		else:
			var br := Rect2(cp + Vector2(5, 10), Vector2(TILE - 10, TILE - 16))
			draw_rect(br, Color(0.55, 0.36, 0.16))
			draw_rect(br, Color(0.2, 0.12, 0.05), false, 2.0)
			draw_rect(Rect2(br.position + Vector2(0, 6), Vector2(br.size.x, 4)), Color(0.95, 0.8, 0.3))
		var ctxt := "Hòm thưởng  %s" % _clock_txt(float(dg_chest.get("end_at", 0.0)))
		draw_string_outline(font, cp + Vector2(-30, -6), ctxt, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 11, 3, Color(0, 0, 0, 0.85))
		draw_string(font, cp + Vector2(-30, -6), ctxt, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 11, Color(1.0, 0.92, 0.55))


## ---- Khu tập đánh bù nhìn (server training.py): map.posts [{id,x,y}] + map.zone [x0,y0,x1,y1] (vùng trống: không rải cây/bụi)
var posts: Array = []
var train_zone := Rect2i(0, 0, 0, 0)
var training_post := ""          # bù nhìn mình đang tập (server train_state)
var train_props: Array = []        # decor đạo cụ luyện tập (server map.props [{x,y,f}])
var _post_hit := {}              # id -> anim lúc bị đánh (rung)
const POST_KEY := "pc/cp_scarecrow"
const POST_SHAKE_S := 0.22
const DUMMY_DIR := "res://assets/anim/dummy/"
const DUMMY_SCALE := 0.52       # sprite 98x128 -> ~41x54 px (cao ~1.7 ô)
var _dummy_cache := {}

func _dummy_tex(type: String) -> Texture2D:
	if type == "":
		return null
	if _dummy_cache.has(type):
		return _dummy_cache[type]
	var path := DUMMY_DIR + "dummy_" + type + ".png"
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_dummy_cache[type] = t
	return t

## Gọi TRƯỚC set_map (set_map lọc decor theo train_zone).
func set_training(list_in: Array, zone_in: Array, props_in: Array = []) -> void:
	posts = []
	for q in list_in:
		if q is Dictionary:
			posts.append(q)
	train_zone = Rect2i(0, 0, 0, 0)
	if zone_in.size() == 4:
		train_zone = Rect2i(int(zone_in[0]), int(zone_in[1]), int(zone_in[2]) - int(zone_in[0]) + 1, int(zone_in[3]) - int(zone_in[1]) + 1)
	MapArtPC.dirt_zone = train_zone   # nền đất nâu cho vùng tập (MapArtPC.build_ground đọc khi set_map sinh nền)
	train_props = []
	for q in props_in:
		if q is Dictionary and q.has("f"):
			train_props.append({"k": "prop", "x": int(q.get("x", 0)), "y": int(q.get("y", 0)), "f": str(q["f"]), "ph": 0})
	training_post = ""
	_post_hit.clear()
	queue_redraw()


func post_hit(id: String) -> void:
	_post_hit[id] = anim


## Bù nhìn dưới con trỏ: ô của nó hoặc ô ngay phía trên (thân sprite cao ~1.7 ô). {} nếu không có.
func post_at(px: Vector2) -> Dictionary:
	if posts.is_empty():
		return {}
	var t := screen_to_tile(px)
	for q in posts:
		var qx := int(q.get("x", -99))
		var qy := int(q.get("y", -99))
		if qx == t.x and (qy == t.y or qy == t.y + 1):
			return q
	return {}


func _draw_posts() -> void:
	if posts.is_empty() or not MapArt.ready():
		return
	var tint: Color = MapArt.theme_def(map_theme)["prop_tint"]
	var font = UiSkin.font("world")
	for q in posts:
		var cell := Vector2i(int(q.get("x", 0)), int(q.get("y", 0)))
		var pos := tile_to_screen(cell)
		if not _on_screen(pos):
			continue
		var id := str(q.get("id", ""))
		var shake := 0.0
		if _post_hit.has(id):
			var k: float = (anim - float(_post_hit[id])) / POST_SHAKE_S
			if k < 1.0:
				shake = sin(k * TAU * 2.0) * (1.0 - k) * 3.0
			else:
				_post_hit.erase(id)
		if id == training_post:
			draw_arc(pos + Vector2(TILE, TILE) * 0.5 + Vector2(0, 4), TILE * 0.62, 0.0, TAU, 28, Color(1.0, 0.85, 0.3, 0.9), 2.0)   # đang tập ở đây
		var dtex := _dummy_tex(str(q.get("type", "")))
		if dtex != null:   # sprite người gỗ theo loại (assets/anim/dummy/dummy_<type>.png), chân đế ở giữa đáy ô
			var dsz := dtex.get_size() * DUMMY_SCALE
			draw_texture_rect(dtex, Rect2(pos + Vector2(shake, 0) + Vector2(TILE / 2.0 - dsz.x * 0.5, TILE - 1.0 - dsz.y), dsz), false)
			var nm := str(q.get("name", ""))
			if nm != "":   # tên bù nhìn phía trên đầu (không rung theo shake)
				var lp := pos + Vector2(-30.0, TILE - dsz.y - 3.0)
				draw_string_outline(font, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 10, 3, Color(0, 0, 0, 0.85))
				draw_string(font, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, TILE + 60.0, 10, Color(0.95, 0.85, 0.6))
		else:
			MapArt.draw_sprite(self, POST_KEY, pos + Vector2(shake, 0), float(TILE), tint)


## Cần gạt boss ở ô t (hoặc {} nếu không có).
func lever_at(t: Vector2i) -> Dictionary:
	for l in levers:
		if int(l.get("x", -1)) == t.x and int(l.get("y", -1)) == t.y:
			return l
	return {}


func _draw_levers() -> void:
	for l in levers:
		for pf in l.get("platforms", []):
			var pp := tile_to_screen(Vector2i(int(pf[0]), int(pf[1])))
			var r := Rect2(pp + Vector2(4, 4), Vector2(TILE - 8, TILE - 8))
			draw_rect(r, Color(0.55, 0.52, 0.48))
			draw_rect(r, Color(0.25, 0.22, 0.2), false, 2.0)
			draw_rect(Rect2(r.position + Vector2(5, 5), r.size - Vector2(10, 10)), Color(0.72, 0.68, 0.6), false, 1.5)
		var lp := tile_to_screen(Vector2i(int(l.get("x", 0)), int(l.get("y", 0))))
		var c := lp + Vector2(TILE, TILE) * 0.5
		draw_rect(Rect2(lp + Vector2(6, TILE * 0.55), Vector2(TILE - 12, TILE * 0.4)), Color(0.4, 0.34, 0.3))   # đế
		draw_rect(Rect2(lp + Vector2(6, TILE * 0.55), Vector2(TILE - 12, TILE * 0.4)), Color(0.15, 0.12, 0.1), false, 2.0)
		draw_line(c + Vector2(0, 2), c + Vector2(8, -TILE * 0.4), Color(0.85, 0.85, 0.9), 3.0)   # cần
		draw_circle(c + Vector2(8, -TILE * 0.4), 4.0, Color(0.85, 0.2, 0.2))


func set_map(walls_in: Array, gates_in: Array, bg_in: Array, temple: Vector2i):
	_bake_rev += 1
	walls = []
	for w in walls_in:
		walls.append(Vector2i(int(w[0]), int(w[1])))
	gates = []
	gate_fx = {}
	for g in gates_in:
		var gc := Vector2i(int(g["x"]), int(g["y"]))
		gates.append(gc)
		if str(g.get("fx", "")) != "":
			gate_fx[gc] = str(g["fx"])
	bg = Color(float(bg_in[0]), float(bg_in[1]), float(bg_in[2]))
	anchor = temple
	dest = Vector2i(-1, -1)
	wall_set = {}
	for wc in walls:
		wall_set[wc] = true
	decor = MapArt.gen_decor(map_id, map_w, map_h, wall_set, gates, temple, map_theme) if map_w > 0 else []
	decor = _thin_decor(decor)
	if MapArtGuild.active:   # Guild House (bố cục riêng): bỏ cây/props/đường lát nằm trong vùng tòa nhà
		decor = decor.filter(func(d): return not MapArtGuild.in_guild(Vector2i(int(d["x"]), int(d["y"]))))
	if train_zone.size.x > 0:   # khu tập bù nhìn: bỏ cây/bụi/đá tự sinh trong vùng trống
		decor = decor.filter(func(d): return not train_zone.has_point(Vector2i(int(d["x"]), int(d["y"]))))
		decor.append_array(train_props)   # đạo cụ luyện tập đặt tay từ server
	_guild_i = 0
	tree_alpha = {}
	queue_redraw()

## Main gọi TRƯỚC set_map: kích thước + id map (để sinh nền/decor theo map).
## Nhà của map (gói `map.houses`). Gọi SAU set_map: bỏ cây/props sinh ngẫu nhiên nằm trong chân nhà.
func set_houses(list_in: Array) -> void:
	_bake_rev += 1
	houses = list_in.duplicate()
	# Bỏ cây/props sinh ngẫu nhiên nằm trong chân nhà / trên đường cuội trước cửa / trong Guild House
	# (guild chạy cả ở thành phố không có nhà, vd Necropolis/Cursed Haven -> không phụ thuộc houses rỗng).
	if not houses.is_empty() or MapArtGuild.active:
		decor = decor.filter(func(d):
			var c := Vector2i(int(d["x"]), int(d["y"]))
			if MapArtGuild.in_guild(c):
				return false
			return str(d.get("k", "")) == "path" or (not _in_any_house(c) and not MapArtPC.in_apron(houses, c)))
	queue_redraw()

## Cập nhật chủ/trạng thái các nhà đã biết theo gói `house_pub` (mua/trả nhà xong vẽ lại bảng hiệu + cửa).
func update_houses(list_in: Array) -> void:
	for u in list_in:
		for i in houses.size():
			if str(houses[i].get("id", "")) == str(u.get("id", "?")):
				houses[i] = u
	queue_redraw()

## Nhà có giường nằm ở ô t (đầu hoặc chân giường); {} nếu t không phải giường. Main dùng để chuột phải giường -> ngủ.
func bed_house_at(t: Vector2i) -> Dictionary:
	for h in houses:
		for b in h.get("beds", []):
			for key in ["head", "foot"]:
				var c: Array = b.get(key, [])
				if c.size() >= 2 and int(c[0]) == t.x and int(c[1]) == t.y:
					return h
	return {}

## Guild House: sàn + tường + thảm (tầng nền). Chỉ vẽ khi map thành phố có guild house (MapArtGuild.active).
func _draw_guild() -> void:
	_guild_i = 0
	if not MapArtGuild.active or not MapArt.ready():
		return
	if not _visible_tiles().intersects(MapArtGuild.rect_i()):
		return   # guild ở ngoài màn hình: bỏ phần lớn lệnh vẽ mỗi frame
	var r: Array = MapArtGuildData.RECT
	MapArtGuild.draw_base(self, tile_to_screen(Vector2i(int(r[0]), int(r[1]))), float(TILE), anim)

## Vẽ đồ đạc chặn đường của Guild House có hàng đáy <= max_row (còn lại để lần sau): nhân vật đứng sau quầy/kệ/lò rèn bị che, đứng trước thì đè lên.
func _flush_guild(max_row: int) -> void:
	if not MapArtGuild.active or not MapArt.ready():
		return
	var items: Array = MapArtGuild.solid_items()
	if _guild_i >= items.size():
		return
	var r: Array = MapArtGuildData.RECT
	var org := tile_to_screen(Vector2i(int(r[0]), int(r[1])))
	while _guild_i < items.size() and int(items[_guild_i]["y"]) <= max_row:
		MapArtGuild.draw_item(self, org, float(TILE), anim, items[_guild_i])
		_guild_i += 1

func _draw_house_roofs() -> void:
	if houses.is_empty() or not MapArt.ready():
		return
	var hero_t := Vector2i(-99, -99)
	if tiles.has(player_id):
		hero_t = tiles[player_id]
	var vr := _visible_tiles()
	for h in houses:
		var rc: Array = h.get("rect", [])
		if rc.size() < 4:
			continue
		var x0 := int(rc[0]); var y0 := int(rc[1]); var x1 := int(rc[2]); var y1 := int(rc[3])
		if x1 < vr.position.x or x0 >= vr.end.x or y1 < vr.position.y or y0 >= vr.end.y:
			continue
		var hid := str(h.get("id", ""))
		var inside := (hero_t.x >= x0 and hero_t.x <= x1 and hero_t.y >= y0 and hero_t.y <= y1) or MapArtPC.near_window(h, hero_t)   # trong nhà HOẶC đứng sát cửa sổ => mở mái
		var a: float = _roof_a.get(hid, 1.0)
		a = move_toward(a, 0.0 if inside else 1.0, _dt * 5.0)
		_roof_a[hid] = a
		var ext_e := true
		for o in houses:   # có nhà kề bên phải dùng chung cột tường -> nhà kề tự phủ cột đó
			var orc: Array = o.get("rect", [])
			if orc.size() >= 4 and int(orc[0]) == x1 and int(orc[1]) <= y1 and int(orc[3]) >= y0 and o != h:
				ext_e = false
		MapArtPC.draw_roof(self, h, tile_to_screen(Vector2i(x0, y0)), float(TILE), a, ext_e)

func _in_any_house(c: Vector2i) -> bool:
	for h in houses:
		var rc: Array = h.get("rect", [])
		if rc.size() >= 4 and c.x >= int(rc[0]) and c.x <= int(rc[2]) and c.y >= int(rc[1]) and c.y <= int(rc[3]):
			return true
	return false

func set_map_size(id: String, w: int, h: int) -> void:
	_bake_rev += 1
	if id != map_id:
		_portal_start = anim   # đổi map (hoặc vào game lần đầu): phát hiệu ứng cổng thay màn hình chờ
		_trans_pending = _portal_texture() != null
		_open_start = -100.0
		_snap_take(map_id != "")   # chụp khung hình map cũ (có nhân vật) để giữ nguyên trên màn hình trong lúc phát hiệu ứng
	map_id = id
	map_w = w
	map_h = h

func center() -> Vector2:
	var drop := minf(DROP_TILES * TILE * zoom, view_size.y * 0.3)   # hạ hero xuống (không quá 30% chiều cao khung)
	return Vector2(view_size.x / 2.0, view_size.y / 2.0 + drop)

## Tính base_zoom từ độ rộng màn hình (xem VIEW_TILES_W) rồi áp lại zoom theo nấc hiện tại.
func _update_base_zoom() -> void:
	var b := 1.0
	if VIEW_TILES_W > 0 and full_size.x > 0.0:
		b = maxf(1.0, floorf(full_size.x / (float(VIEW_TILES_W) * TILE) / BASE_ZOOM_STEP) * BASE_ZOOM_STEP)
	base_zoom = b
	zoom = b * float(ZOOM_LEVELS[zoom_idx])
	queue_redraw()

## Đổi nấc zoom (+1 = phóng to, -1 = thu nhỏ), kẹp trong ZOOM_LEVELS. Phóng to quanh tâm màn hình (= nhân vật khi camera bám).
func zoom_step(d: int) -> void:
	zoom_idx = clampi(zoom_idx + d, 0, ZOOM_LEVELS.size() - 1)
	zoom = base_zoom * float(ZOOM_LEVELS[zoom_idx])
	queue_redraw()

## Tọa độ màn hình (đã tính zoom) của góc trái-trên ô t. Bên trong _draw (đã set transform) trả tọa độ gốc chưa zoom.
func tile_to_screen(t: Vector2i) -> Vector2:
	var z := 1.0 if _in_draw else zoom
	return center() + (Vector2(t) - Vector2(anchor) - cam_off) * TILE * z - Vector2(TILE, TILE) / 2.0 * z

## ---- Hòm xác quái / đồ ném trên đất (server ground.py): khối màu tạm (chưa có sprite xác). Click hòm -> Main mở GroundPanel.
var piles := {}   # id -> {id,x,y,kind:"corpse"|"drop",corpse,name,slots,lock}

func clear_piles() -> void:
	piles.clear()
	queue_redraw()

func set_piles(list_in: Array) -> void:
	piles.clear()
	for d in list_in:
		if d is Dictionary:
			_stamp_pile(d)
			piles[str(d.get("id", ""))] = d
	queue_redraw()

func add_pile(d: Dictionary) -> void:
	_stamp_pile(d)
	piles[str(d.get("id", ""))] = d
	queue_redraw()

## Ghi thời điểm hòm hết hạn (theo đồng hồ `anim`) từ `ttl` server gửi, để đồng xu mờ dần.
func _stamp_pile(d: Dictionary) -> void:
	var ttl := float(d.get("ttl", 0))
	d["_t_end"] = anim + ttl
	d["_ttl0"] = maxf(ttl, 1.0)

func remove_pile(id: String) -> void:
	if piles.erase(id):
		queue_redraw()

## id hòm ở ô dưới con trỏ ("" nếu không có).
func pile_at(px: Vector2) -> String:
	var t := screen_to_tile(px)
	for id in piles:
		var d: Dictionary = piles[id]
		if int(d.get("x", -9999)) == t.x and int(d.get("y", -9999)) == t.y:
			return str(id)
	return ""

const CHEST_NAME_FMT := "Chest of %s"   # nhãn hòm xác; đổi thành "%s's Chest" nếu thích kiểu sở hữu cách

## Container đang bị kéo (Main đặt drag_icon > 0 và drag_pos = vị trí chuột): vẽ icon mờ theo con trỏ.
var drag_icon := 0
var drag_pos := Vector2.ZERO

func _draw_pile_icon(iid: int, tl: Vector2, alpha: float) -> void:
	var tex := UiAssets.icon("item_%d" % iid)
	var r := Rect2(tl + Vector2(TILE, TILE) * 0.08, Vector2(TILE, TILE) * 0.84)
	if tex != null:
		draw_texture_rect(tex, r, false, Color(1, 1, 1, alpha))
	else:
		draw_rect(r.grow(-4.0), Color(0.5, 0.33, 0.16, alpha))   # chưa có ảnh item: khối nâu

func _draw_piles() -> void:
	if drag_icon > 0:
		_draw_pile_icon(drag_icon, drag_pos - Vector2(TILE, TILE) / 2.0, 0.75)
	if piles.is_empty():
		return
	var font = UiSkin.font("world")
	var vis := _visible_tiles()
	for id in piles:
		var d: Dictionary = piles[id]
		var tl := Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))
		if not vis.has_point(tl):
			continue
		var p := tile_to_screen(tl)
		var has_loot := int(d.get("slots", 0)) > 0
		if int(d.get("icon", 0)) > 0 and has_loot:   # container nằm đất (đống perm): icon chính container, không phải hòm
			_draw_pile_icon(int(d["icon"]), p, 1.0)
			continue
		var is_corpse := str(d.get("kind", "corpse")) == "corpse"
		if PileSprite.available() and (is_corpse or (has_loot and PileSprite.USE_NEW_CHEST)):   # hòm / đồng xu; đồ ném (drop) còn đồ cũng dùng hòm
			var sd: int = int(d.get("x", 0)) * 7 + int(d.get("y", 0)) * 13
			if has_loot:
				PileSprite.draw_chest(self, p, TILE, anim, sd)
				if not PileSprite.USE_NEW_CHEST:   # hòm cũ: nhãn như trước
					draw_string(font, p + Vector2(-8, 40), str(d.get("name", "")), HORIZONTAL_ALIGNMENT_CENTER, TILE + 16, 10, Color(0.95, 0.85, 0.7))
				else:
					if not d.has("_tl"):   # nhãn chỉ định hình một lần (vẽ/đo chữ mỗi khung hình rất tốn)
						var pn := str(d.get("name", ""))
						if pn.to_lower().begins_with("dead "):
							pn = CHEST_NAME_FMT % pn.substr(5).capitalize()   # "dead cave rat" -> "Chest of Cave Rat" (đổi mẫu ở CHEST_NAME_FMT)
						var ptl := TextLine.new()
						ptl.add_string(pn, font, 10)
						d["_tl"] = ptl
					var ptl2: TextLine = d["_tl"]
					ptl2.draw(get_canvas_item(), p + Vector2((TILE - ptl2.get_size().x) / 2.0, 40 - ptl2.get_line_ascent()), Color(0.95, 0.85, 0.7))
			elif is_corpse and d.has("_t_end"):
				PileSprite.draw_coin(self, p, TILE, anim, sd, (float(d["_t_end"]) - anim) / float(d.get("_ttl0", 10.0)))
			continue
		var col := Color(0.45, 0.13, 0.13) if str(d.get("kind", "corpse")) == "corpse" else Color(0.5, 0.38, 0.2)
		if not has_loot:
			col = col.darkened(0.35)
		draw_rect(Rect2(p + Vector2(4, 14), Vector2(24, 11)), col)            # gò xác / túi đồ
		draw_rect(Rect2(p + Vector2(9, 9), Vector2(14, 8)), col.lightened(0.18))
		draw_rect(Rect2(p + Vector2(4, 14), Vector2(24, 11)), col.darkened(0.6), false, 1.0)
		if has_loot:
			draw_circle(p + Vector2(16, 6), 3.0, Color(1.0, 0.85, 0.2))      # chấm vàng = còn đồ để nhặt
			draw_string(font, p + Vector2(-8, 36), str(d.get("name", "")), HORIZONTAL_ALIGNMENT_CENTER, TILE + 16, 10, Color(0.95, 0.85, 0.7))

## ---- Field / tường trên map (rune Fire/Poison/Energy field, Magic Wall, Wild Growth) — khối màu tạm theo loại
func clear_fields() -> void:
	map_fields.clear()
	queue_redraw()

func set_fields(list_in: Array) -> void:
	map_fields.clear()
	for e in list_in:
		if e is Array and e.size() >= 5:
			map_fields[Vector2i(int(e[0]), int(e[1]))] = {"kind": str(e[2]), "blocking": bool(e[4])}
	queue_redraw()

func set_field(x: int, y: int, kind: String, blocking: bool) -> void:
	map_fields[Vector2i(x, y)] = {"kind": kind, "blocking": blocking}
	queue_redraw()

func remove_field(x: int, y: int) -> void:
	map_fields.erase(Vector2i(x, y))
	queue_redraw()

func _field_color(kind: String) -> Color:
	match kind:
		"fire": return Color(1.0, 0.45, 0.1)
		"poison": return Color(0.35, 0.85, 0.2)
		"energy": return Color(0.45, 0.65, 1.0)
		"magicwall": return Color(0.75, 0.55, 0.98)
		"wildgrowth": return Color(0.2, 0.55, 0.15)
	return Color(1, 1, 1)

func _draw_fields() -> void:
	if map_fields.is_empty() and not aim_active:
		return
	var pulse := 0.5 + 0.5 * sin(anim * 5.0)
	var any_sprite := false
	for cell in map_fields.keys():
		var f: Dictionary = map_fields[cell]
		var fkind := str(f.get("kind", ""))
		if not bool(f.get("blocking", false)) and FieldFx.has(fkind):   # fire / energy / poison: sprite sheet động (FieldFx)
			FieldFx.draw(self, fkind, tile_to_screen(cell) + Vector2(TILE, TILE) / 2.0, TILE, anim, cell)
			any_sprite = true
			continue
		if skip_field_blocks and not bool(f.get("blocking", false)) and str(f.get("kind", "")) in ["fire", "poison", "energy"]:
			continue
		var col := _field_color(str(f.get("kind", "")))
		var rect := Rect2(tile_to_screen(cell), Vector2(TILE, TILE))
		if bool(f.get("blocking", false)):
			draw_rect(rect, Color(col.r, col.g, col.b, 0.85))
			draw_rect(rect.grow(-3.0), Color(col.r, col.g, col.b, 0.35 + 0.3 * pulse))
			draw_rect(rect, Color(1, 1, 1, 0.9), false, 2.0)
		else:
			draw_rect(rect, Color(col.r, col.g, col.b, 0.35 + 0.25 * pulse))
			draw_rect(rect.grow(-6.0), Color(col.r, col.g, col.b, 0.55))
	if any_sprite:
		queue_redraw()   # sprite field chạy liên tục: vẽ lại mỗi khung hình khi còn field
	if aim_active:
		var ht := screen_to_tile(get_local_mouse_position())
		var hr := Rect2(tile_to_screen(ht), Vector2(TILE, TILE))
		draw_rect(hr, Color(1, 1, 0.3, 0.25))
		draw_rect(hr, Color(1, 1, 0.3, 0.95), false, 2.0)
		draw_line(hr.position + Vector2(TILE, TILE) / 2 - Vector2(8, 0), hr.position + Vector2(TILE, TILE) / 2 + Vector2(8, 0), Color(1, 1, 0.3), 2.0)
		draw_line(hr.position + Vector2(TILE, TILE) / 2 - Vector2(0, 8), hr.position + Vector2(TILE, TILE) / 2 + Vector2(0, 8), Color(1, 1, 0.3), 2.0)
		queue_redraw()

func screen_to_tile(px: Vector2) -> Vector2i:
	var d = ((px - center()) / zoom + Vector2(TILE, TILE) / 2.0) / TILE
	var dd: Vector2 = d + cam_off
	return anchor + Vector2i(floori(dd.x), floori(dd.y))

## ---- Vùng click quái / NPC / người chơi ------------------------------------------------------------------------------------------------
## Trước đây chỉ trúng khi chuột nằm ĐÚNG ô thật của server (tiles). Quái chạy: tiles nhảy sang ô kế ngay, còn hình vẽ (vis) trượt theo sau
## ~0.3s nên click vào HÌNH quái hay rơi vào ô cũ -> trượt; thân quái cao hơn 1 ô cũng không tính.
## Giờ: hộp click bám theo thân sprite thật (rộng/cao theo CreepSprite.body_height), đặt ở CẢ vị trí đang vẽ lẫn ô thật (quái đang chạy thì phủ cả đoạn giữa),
## cộng thêm đệm CLICK_PAD. Nhiều thực thể chồng nhau thì chọn con nằm gần tâm hộp nhất. Hộp luôn phủ trọn ô thật nên không bao giờ hẹp hơn cũ.
const CLICK_PAD := 0.35          # đệm quanh thân sprite (đơn vị ô). TĂNG số này để dễ click hơn, giảm nếu hay chọn nhầm con bên cạnh
const CLICK_MIN_HALF_W := 0.75   # nửa bề rộng tối thiểu của hộp (ô): quái/người nhỏ vẫn có hộp rộng 1.5 ô
const CLICK_MIN_TOP := 0.5       # hộp luôn vươn lên trên mép trên ô đứng ít nhất chừng này ô (đầu nhân vật/quái thấp)
const DEBUG_CLICK_BOXES := false # true = vẽ hộp click: vàng = theo hình đang vẽ, xanh dương = theo ô thật của server

## Nửa bề rộng + số ô vươn lên phía trên của hộp click (đơn vị ô).
func _click_dims(pid: String) -> Vector2:
	var hw := CLICK_MIN_HALF_W
	var top := CLICK_MIN_TOP
	if kinds.get(pid) == "creature":
		var nm: String = str(names.get(pid, ""))
		if CreepSprite.has(nm):
			var bh := CreepSprite.body_height(nm) / TILE   # chiều cao thân thật (ô)
			hw = maxf(hw, bh * 0.5 + CLICK_PAD)
			top = maxf(top, bh - 1.0 + CLICK_PAD)
	return Vector2(hw, top)

## Các hộp click (px màn hình) của 1 thực thể: [theo hình đang vẽ, theo ô thật] (gộp lại khi đang đứng yên). Dùng đúng hệ toạ độ của actor_screen (có zoom).
func _click_rects(pid: String) -> Array:
	var z := 1.0 if _in_draw else zoom
	var ts := TILE * z
	var d := _click_dims(pid)
	var box := Vector2(2.0 * d.x * ts, (d.y + 1.0 + CLICK_PAD) * ts)
	var off := Vector2((0.5 - d.x) * ts, -d.y * ts)
	var seen := actor_screen(pid)
	var out: Array = [Rect2(seen + off, box)]
	var logical := tile_to_screen(tiles[pid])
	if logical.distance_to(seen) > 0.5:
		out.append(Rect2(logical + off, box))
	return out

func entity_at(px: Vector2) -> String:
	var best := ""
	var best_d := INF
	for pid in tiles:
		if pid == player_id or invisible.get(pid, false):
			continue
		for r in _click_rects(pid):
			if not r.has_point(px):
				continue
			var c: Vector2 = r.get_center()
			var nd := Vector2((px.x - c.x) / (r.size.x * 0.5), (px.y - c.y) / (r.size.y * 0.5)).length()   # 0 = tâm hộp, 1 = mép
			if nd < best_d:
				best_d = nd
				best = pid
	return best

func _draw_click_boxes() -> void:
	for pid in tiles:
		if pid == player_id or invisible.get(pid, false):
			continue
		var rs := _click_rects(pid)
		for i in rs.size():
			draw_rect(rs[i], Color(1.0, 0.9, 0.2, 0.9) if i == 0 else Color(0.3, 0.7, 1.0, 0.9), false, 1.0)

## Khoảng nghỉ (s) sau lần đổi ô cuối mà vẫn tính là 1 CHUỖI đi liền (chỉ dùng để biết lúc nào reset pha animation
## theo thời gian). Không còn dùng để quyết định "đang đi" — xem _walking.
func _walk_gap(pid: String) -> float:
	return maxf(0.45, float(step_dur.get(pid, 0.3)) * 1.4)

## Còn đang trượt tới ô thật (vis chưa tới tiles) -> vẫn vẽ tư thế đi.
func _gliding(pid: String) -> bool:
	if not vis.has(pid) or not tiles.has(pid):
		return false
	return Vector2(tiles[pid]).distance_to(vis[pid]) > 0.02

## Đang đi = còn đang trượt tới ô thật, HOẶC chưa quá "lúc đáng lẽ đã tới ô" (+đệm bù jitter).
## Trước đây: max(0.45, 1.4*step_dur) -> dừng lại vẫn "bước tại chỗ" thêm ~1.5 bước.
func _walking(pid: String) -> bool:
	if _gliding(pid):
		return true
	var lim: float = float(step_dur.get(pid, 0.3)) * GLIDE_OVERSPEED + WALK_END_EXTRA
	return anim - float(moved_at.get(pid, -9.0)) < lim

## Cổng dungeon nằm GIỮA map (cách rìa >= 2 ô) thì vẽ vết nứt/cột sáng; cổng ở rìa vẫn dùng cổng ánh sáng (ar_portal).
func is_rift(cell: Vector2i) -> bool:
	return gate_fx.has(cell) and cell.x >= 2 and cell.y >= 2 and cell.x <= map_w - 3 and cell.y <= map_h - 3

## Đo hiệu năng: Main bật/tắt từng lớp vẽ (Ctrl+Shift+F1..F3) để xem lớp nào ngốn FPS. Rỗng = vẽ bình thường.
var dbg_off := {}   # "ground" | "deco" | "actors"
## Cài đặt đồ họa của người chơi (SettingsPanel): khoá có trong dict = TẮT lớp đó. "trees" | "props"
var gfx_off := {}

func _draw():
	_draw_world()
	_draw_open_blinds()

func _draw_world():
	var c = center()
	var font = UiSkin.font("world")
	draw_rect(Rect2(Vector2.ZERO, full_size), bg)   # nền vẽ trước, chưa zoom (phủ cả dải đáy màn hình)
	draw_set_transform(c * (1.0 - zoom), 0.0, Vector2(zoom, zoom))   # zoom quanh tâm màn hình
	_in_draw = true
	if map_loading():
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_transition(font)
		return
	_snap = null   # xong: bỏ ảnh chụp map cũ
	if _trans_pending:   # map mới đã nướng xong: bắt đầu "mở" rèm
		_trans_pending = false
		_open_start = anim
	var baked := _bake_ok()
	if not dbg_off.has("ground"):
		if baked:
			_draw_ground_baked()
		else:
			_draw_ground(c)
	MapWater.draw_surface(self, map_id, anim, tile_to_screen(Vector2i.ZERO), TILE, _visible_tiles())
	_draw_piles()
	for g in gates:
		var gp = tile_to_screen(g)
		if MapArt.ready():
			MapArt.draw_floor(self, MapArt.theme_def(map_theme), gp, Vector2(TILE, TILE), g)
		if GateSprite.available():   # sprite-sheet cổng (assets/anim/gate); thiếu file thì rơi về cách vẽ cũ bên dưới
			GateSprite.draw(self, gp, TILE, str(gate_fx.get(g, "")), anim, g.x * 7 + g.y * 13)
		elif is_rift(g):
			GateRift.draw(self, gp, TILE, str(gate_fx[g]), anim, g.x * 73 + g.y * 131)
		elif not skip_gate_overlay:
			draw_rect(Rect2(gp, Vector2(TILE, TILE)), Color(0.2, 0.8, 0.9, 0.35))   # cổng warp: phủ xanh nhạt
			draw_rect(Rect2(gp, Vector2(TILE, TILE)), Color(1, 1, 1, 0.9), false, 2.0)
	if dest.x >= 0:
		var dp = tile_to_screen(dest)
		var mt := _mark_tex("mark_move_icon")
		if mt != null:
			draw_texture_rect(mt, Rect2(dp, Vector2(TILE, TILE)), false)   # icon điểm đến (thay dấu X vàng)
		else:
			draw_line(dp, dp + Vector2(TILE, TILE), Color(1, 1, 0), 2.0)
			draw_line(dp + Vector2(TILE, 0), dp + Vector2(0, TILE), Color(1, 1, 0), 2.0)
	_draw_levers()
	_draw_dungeon_objects()
	_draw_guild()
	_draw_houses()
	_draw_auto_range()
	slashes.clear()   # gạch trắng khi hit đã bỏ (hàm slash() còn nhưng không vẽ)
	if not baked and not dbg_off.has("deco") and not gfx_off.has("props"):
		_draw_props()
	_draw_posts()
	_draw_fields()
	fx_cells = fx_cells.filter(func(f): return anim < f["until"])
	for f in fx_cells:
		var cdef: Dictionary = f.get("def", {})
		if not cdef.is_empty():   # [SKIN] có sprite thật: vẽ khung hiện tại trên từng ô, bỏ khối màu tạm
			for cell in f["cells"]:
				FxLib.draw_at(self, cdef, tile_to_screen(cell) + Vector2(TILE, TILE) / 2, TILE, anim - f["t0"])
			continue
		var k = 1.0 - (anim - f["t0"]) / (f["until"] - f["t0"])
		var fc: Color = f.get("color", Color(1.0, 0.55, 0.15))
		for cell in f["cells"]:
			draw_rect(Rect2(tile_to_screen(cell), Vector2(TILE, TILE)), Color(fc.r, fc.g, fc.b, 0.55 * k))
	fx_shots = fx_shots.filter(func(f): return anim < f["until"])
	for f in fx_shots:
		var u = (anim - f["t0"]) / (f["until"] - f["t0"])
		var pa = tile_to_screen(f["a"]) + Vector2(TILE, TILE) / 2
		var pb = tile_to_screen(f["b"]) + Vector2(TILE, TILE) / 2
		var sc: Color = f.get("color", Color(1, 0.95, 0.5))
		var sdef: Dictionary = f.get("def", {})
		if not sdef.is_empty():   # [SKIN] đạn có sprite thật (xoay theo hướng bay)
			_draw_fx_shot_tex(sdef, pa, pb, u, anim - f["t0"])
			continue
		var st: String = f.get("style", "")
		if st != "":
			_draw_shot_style(st, pa, pb, u)   # đạn đánh thường theo vocation
			continue
		var head := pa.lerp(pb, clampf(u, 0.0, 1.0))
		var tail := pa.lerp(pb, clampf(u - 0.25, 0.0, 1.0))
		draw_line(tail, head, Color(sc.r, sc.g, sc.b, 0.6), 2.0)   # vệt đuôi
		draw_circle(head, 3.5, sc.lightened(0.35))
	if show_mobs and not dbg_off.has("actors"):
		_draw_mob_hitboxes()
	# Thứ tự vẽ: ground/props -> quái -> CÂY (mờ nếu có ai đứng dưới tán) -> người chơi khác -> hero của mình.
	# Hero luôn trên cùng; trong cùng nhóm ô phía dưới (y lớn) vẽ sau.
	# Chỉ lọc ra thực thể ĐANG TRONG KHUNG NHÌN rồi mới sắp xếp: map đông quái (vài chục - 110 con) thì phần lớn nằm ngoài màn hình, trước đây
	# khung nào cũng sắp xếp CẢ map bằng hàm so sánh GDScript (~N·log N lần gọi _layer_key) rồi mới bỏ những con ngoài màn hình. Thứ tự vẽ
	# giữa các thực thể nhìn thấy không đổi (cùng khóa _layer_key).
	# Riêng map Guild House (MapArtGuild.active) giữ cách cũ (sắp xếp cả thực thể ngoài màn hình) vì đồ đạc được "xả" theo hàng của từng thực thể.
	var order: Array = []
	var scr := {}   # pid -> toạ độ màn hình (tính 1 lần/khung, dùng lại khi vẽ)
	if not dbg_off.has("actors"):
		var keep_all: bool = MapArtGuild.active
		for pid in tiles:
			var ap0 := actor_screen(pid)
			if keep_all or _on_screen(ap0):
				order.append(pid)
				scr[pid] = ap0
		order.sort_custom(func(a, b): return _layer_key(a) < _layer_key(b))
	var trees_done := baked   # cây đã nướng: vẽ MỘT lần ngay đây (dưới mọi quái/người) -> không che ai, khỏi cần mờ/lắc
	if baked and not gfx_off.has("trees") and not dbg_off.has("deco"):
		var tvr := _visible_tiles()
		_bake_t.draw_visible(self, tile_to_screen(Vector2i.ZERO), Rect2i(tvr.position, Vector2i(tvr.size.x, tvr.size.y + DEC_MARGIN_BOT)))
	for pid in order:
		if not trees_done and kinds.get(pid) != "creature":
			if not dbg_off.has("deco") and not gfx_off.has("trees"):
				_draw_trees()
			trees_done = true
		_flush_guild(1000000 if pid == player_id else int(tiles[pid].y))   # đồ đạc Guild House ở hàng <= hàng nhân vật vẽ trước (hero luôn trên cùng)
		var ap: Vector2 = scr[pid]
		if _on_screen(ap):
			var wet_cell := Vector2i(((ap - tile_to_screen(Vector2i.ZERO)) / TILE).round())
			var wading: bool = kinds.get(pid) != "npc" and MapWater.cells(map_id).has(wet_cell) and not (invisible.get(pid, false) and pid != player_id)
			_draw_actor(pid, ap + Vector2(0, 6) if wading else ap)
			if wading:
				MapWater.draw_over(self, ap, TILE, anim, _walking(pid))
			if sleeping.get(pid, false):
				_draw_sleep_overlay(ap)
			if party_of.has(pid):
				_draw_party_flag(pid, ap)
			if not prot.is_empty() and prot.has(pid):
				_draw_pvp_prot(pid, ap)
	if not trees_done and not dbg_off.has("deco") and not gfx_off.has("trees"):
		_draw_trees()
	_flush_guild(1000000)
	_draw_house_roofs()
	_draw_loot_texts(font)
	if DEBUG_CLICK_BOXES:
		_draw_click_boxes()
	_in_draw = false
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if zoom > base_zoom + 0.01:
		draw_string(font, Vector2(8, view_size.y - 8), "Zoom x%d (cuộn chuột để đổi)" % int(round(zoom / base_zoom)),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))

## Arena AUTO: vòng tròn xám (nét liền + nền mờ) nội tiếp vùng vuông bán kính `auto_range` ô quanh điểm xuất phát + dấu X ở điểm xuất phát.
## Chưa bật Auto (auto_origin.x < 0) thì vẽ thử quanh hero để chỉnh kích thước. Vẽ dưới nhân vật/quái.
func _draw_auto_range() -> void:
	if auto_range <= 0.0:
		return
	var o := auto_origin
	var live := o.x >= 0
	if not live:
		if not tiles.has(player_id):
			return
		o = tiles[player_id]
	var r := int(auto_range)
	var side := float(2 * r + 1) * TILE
	var ctr := tile_to_screen(o) + Vector2(TILE, TILE) * 0.5   # tâm ô xuất phát
	var rad := side * 0.5                                       # đường tròn nội tiếp vùng vuông (2r+1) ô
	var col := Color(0.62, 0.62, 0.64, 0.9 if live else 0.5)    # xám, liền nét
	draw_circle(ctr, rad, Color(0.62, 0.62, 0.64, 0.06 if live else 0.03))
	draw_arc(ctr, rad, 0.0, TAU, 96, col, 2.0, true)
	if live:
		var p := tile_to_screen(o)
		var at := _mark_tex("mark_auto_icon")
		if at != null:
			draw_texture_rect(at, Rect2(p, Vector2(TILE, TILE)), false, Color(1, 1, 1, 1.0 if live else 0.6))   # icon tâm auto (thay dấu X xanh)
		else:
			draw_line(p + Vector2(6, 6), p + Vector2(TILE - 6, TILE - 6), col, 2.0)
			draw_line(p + Vector2(TILE - 6, 6), p + Vector2(6, TILE - 6), col, 2.0)

## Icon dấu di chuyển / auto: mark_move_icon.png, mark_auto_icon.png (thả vào assets/icons/<nhóm>/ hoặc assets/icons/marks/). Thiếu = null (vẽ dấu X cũ).
func _mark_tex(icon_id: String) -> Texture2D:
	var t: Texture2D = UiAssets.icon(icon_id)
	if t == null:
		t = UiAssets.tex("icons/marks/" + icon_id + ".png")
	return t

## Khoá sắp xếp lớp vẽ: nhóm (quái 0 < người chơi khác 1 < mình 2) rồi theo y của ô.
func _layer_key(pid: String) -> float:
	var grp := 0
	if kinds.get(pid) != "creature":
		grp = 2 if pid == player_id else 1
	return grp * 100000.0 + float(tiles[pid].y) * 10.0 + float(tiles[pid].x) * 0.001

## Ô (tọa độ gốc chưa zoom, góc trái-trên) có nằm trong vùng nhìn thấy sau khi zoom không (chừa 1 ô lề cho sprite cao/nhãn tên).
func _on_screen(local_pos: Vector2) -> bool:
	var c := center()
	var s := c + (local_pos - c) * zoom
	var m := TILE * zoom * 2.0
	return s.x > -m and s.y > -m and s.x < full_size.x + m and s.y < full_size.y + m

## Y (so với góc trên ô) của thanh HP quái: mặc định -10 như cũ, quái cao hơn ô thì nâng lên vừa trên đỉnh đầu (CreepSprite.body_height).
func _creep_bar_y(nm: String) -> float:
	if not CreepSprite.has(nm):
		return -10.0
	return minf(-10.0, float(TILE) - 1.0 - CreepSprite.body_height(nm) - 12.0)

const NAME_PAD := 4.0
var _name_cache := {}   # tên quái -> {vp, w, asc, ready}: ảnh tên (viền đen + chữ vàng) render 1 lần bằng SubViewport

func _name_entry(nm: String, font: Font) -> Dictionary:
	var e = _name_cache.get(nm)
	if e != null:
		return e
	var lb := Label.new()
	lb.text = nm
	lb.add_theme_font_override("font", font)
	lb.add_theme_font_size_override("font_size", 16)
	lb.add_theme_color_override("font_color", CREEP_NAME_COL)
	lb.add_theme_color_override("font_outline_color", CREEP_NAME_OUTLINE)
	lb.add_theme_constant_override("outline_size", CREEP_NAME_OUTLINE_PX)
	var sz := lb.get_minimum_size()
	lb.position = Vector2(NAME_PAD, NAME_PAD)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(ceil(sz.x + NAME_PAD * 2.0)), int(ceil(sz.y + NAME_PAD * 2.0)))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(lb)
	add_child(vp)
	e = {"vp": vp, "w": sz.x, "asc": font.get_ascent(16), "ready": Engine.get_frames_drawn() + 3}
	_name_cache[nm] = e
	return e

func _draw_actor(pid: String, p: Vector2):
	var font = UiSkin.font("world")
	var is_me = pid == player_id
	if invisible.get(pid, false) and not is_me:
		return   # tàng hình: người khác/quái không thấy
	var nm: String = str(names.get(pid, pid))
	var flash_on = anim < float(flash.get(pid, -9.0))
	if invisible.get(pid, false) and is_me:
		_draw_invisible_tag(p)
	var step = 1 if _walking(pid) else 0
	var leg = sin(anim * 14.0) * 4.0 * step
	if kinds.get(pid) == "creature":
		if CreepSprite.has(nm):
			_draw_creep(pid, nm, p, flash_on)
		else:
			_draw_creature_placeholder(pid, nm, p, flash_on, leg)
		if hps.has(pid):
			var hp: int = hps[pid][0]
			var mx: int = maxi(1, hps[pid][1])
			var frac = clampf(float(hp) / float(mx), 0.0, 1.0)
			var bw := TILE * 1.5          # thanh HP + tên quái to hơn 50%, căn giữa ô
			var bx := (TILE - bw) * 0.5
			var by := _creep_bar_y(nm)     # thanh HP + tên nằm TRÊN đỉnh đầu thật của quái (quái cao thì cao lên, không đè lên hình)
			draw_rect(Rect2(p + Vector2(bx, by), Vector2(bw * frac, 6)), Color(0.2, 0.8, 0.2))
			draw_rect(Rect2(p + Vector2(bx, by), Vector2(bw, 6)), Color(0, 0, 0, 0.7), false, 1.5)
			var ne: Dictionary = _name_entry(nm, font)   # tên quái đã "nướng" thành ảnh (viền + chữ) 1 lần/tên -> mỗi quái chỉ 1 lệnh vẽ ảnh
			var nw: float = float(ne.w)
			var npos := p + Vector2((TILE - nw) * 0.5, by - 3)
			if Engine.get_frames_drawn() >= int(ne.ready):
				draw_texture((ne.vp as SubViewport).get_texture(), npos - Vector2(NAME_PAD, NAME_PAD + float(ne.asc)))
			else:   # ảnh tên chưa render xong (vài khung đầu của tên mới): vẽ chữ trực tiếp như cũ
				draw_string_outline(font, npos, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CREEP_NAME_OUTLINE_PX, CREEP_NAME_OUTLINE)
				draw_string(font, npos, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CREEP_NAME_COL)
	elif kinds.get(pid) == "npc":
		_draw_npc(pid, nm, p)
	elif VocSprite.has(int(vocations.get(pid, 0))):
		_draw_harmony_orbs(pid, p, false)   # cầu phía sau đầu (vẽ trước sprite)
		_draw_knight(pid, p, is_me, flash_on, font)
		_draw_harmony_orbs(pid, p, true)    # cầu phía trước đầu (vẽ sau sprite)
	else:
		var shirt = Color(0.15, 0.3, 0.85) if is_me else Color(0.15, 0.65, 0.3)
		draw_line(p + Vector2(9, 16), p + Vector2(9 + leg, 23), Color(0.3, 0.2, 0.15), 3.0)  # chân
		draw_line(p + Vector2(15, 16), p + Vector2(15 - leg, 23), Color(0.3, 0.2, 0.15), 3.0)
		draw_rect(Rect2(p + Vector2(7, 8), Vector2(10, 9)), shirt)  # áo
		draw_circle(p + Vector2(12, 5), 4.0, Color(0.95, 0.8, 0.65))  # đầu
		if flash_on:
			draw_rect(Rect2(p, Vector2(TILE, TILE)), Color(1, 1, 1, 0.6))
		if is_me:
			draw_rect(Rect2(p, Vector2(TILE, TILE)), Color.WHITE, false, 2.0)
		_draw_head_tags(p, pid, str(names.get(pid, pid)), -4.0)
	if pid == target and not is_me:   # mũi tên vàng nhấp nhô trên đầu mục tiêu (thay khung trắng)
		_draw_target_marker(p, (-72.0 if emblem.has(pid) else -52.0) if kinds.get(pid) != "creature" else minf(-36.0, _creep_bar_y(nm) - 26.0))

## Tam giác vàng chỉ xuống mục tiêu (sprites/ui/target_icon.png), nhấp nhô lên xuống nhẹ.
## Tên quái trên đầu: vàng đúng màu số sát thương/spell điện (Main.DMG_COL["energy"]), viền đen.
const CREEP_NAME_COL := Color(1.0, 0.88, 0.15)
const CREEP_NAME_OUTLINE := Color(0, 0, 0, 0.95)
const CREEP_NAME_OUTLINE_PX := 3
const TARGET_ICON_PATH := "res://sprites/ui/target_icon.png"
const TARGET_ICON_W := 18.0     # rộng trên màn hình (px)
const TARGET_BOB_AMP := 3.0     # biên độ nhấp nhô (px)
const TARGET_BOB_SPEED := 5.0   # tốc độ (rad/s)
var _target_tex: Texture2D = null
var _target_tex_tried := false

func _draw_target_marker(p: Vector2, y_off: float) -> void:
	if not _target_tex_tried:
		_target_tex_tried = true
		if ResourceLoader.exists(TARGET_ICON_PATH):
			_target_tex = load(TARGET_ICON_PATH)
	if _target_tex == null:
		draw_rect(Rect2(p, Vector2(TILE, TILE)), Color.WHITE, false, 1.0)   # chưa có icon -> khung trắng như cũ
		return
	var h := TARGET_ICON_W * float(_target_tex.get_height()) / float(_target_tex.get_width())
	var tip := p + Vector2(TILE * 0.5, y_off + sin(anim * TARGET_BOB_SPEED) * TARGET_BOB_AMP)   # mũi nhọn của tam giác
	draw_texture_rect(_target_tex, Rect2(tip - Vector2(TARGET_ICON_W * 0.5, h), Vector2(TARGET_ICON_W, h)), false)

func set_harmony(pid: String, n: int, v: int) -> void:
	harmony[pid] = clampi(n, 0, ORB_SLOTS)
	virtue[pid] = clampi(v, 0, 3)
	queue_redraw()

## Monk: tối đa 5 linh cầu sáng nhỏ xoay quanh đầu (như Champion Ragnarok). Mỗi điểm Harmony = 1 cầu, cầu giữ nguyên vị trí
## khi tích thêm. `front` = nửa quỹ đạo gần người xem (lớn, sáng, vẽ SAU sprite); nửa xa vẽ TRƯỚC sprite (nhỏ, mờ).
func _draw_harmony_orbs(pid: String, p: Vector2, front: bool) -> void:
	var n: int = int(harmony.get(pid, 0))
	if n <= 0:
		return   # (người tàng hình đã bị loại ở _draw_entity trước khi tới đây)
	var col: Color = ORB_COLORS[clampi(int(virtue.get(pid, 0)), 0, 3)]
	var center := p + Vector2(TILE * 0.5, TILE * 0.02)
	var rx := TILE * 0.52
	var ry := TILE * 0.14
	for i in n:
		var a := anim * 2.4 + float(i) * TAU / float(ORB_SLOTS)
		var depth := sin(a)   # > 0: nửa gần người xem
		if (depth > 0.0) != front:
			continue
		var pos := center + Vector2(cos(a) * rx, depth * ry)
		var pulse := 1.0 + 0.12 * sin(anim * 5.0 + float(i) * 1.7)
		var r := (2.1 + 0.7 * depth) * pulse
		var alpha := 0.7 + 0.3 * depth
		draw_circle(pos, r + 3.2, Color(col.r, col.g, col.b, 0.14 * alpha))   # quầng sáng
		draw_circle(pos, r + 1.4, Color(col.r, col.g, col.b, 0.32 * alpha))
		draw_circle(pos, r, Color(col.r, col.g, col.b, alpha))                # lõi
		draw_circle(pos + Vector2(-0.5, -0.6) * r, r * 0.45, Color(1, 1, 1, 0.85 * alpha))   # điểm sáng

func _draw_invisible_tag(p: Vector2) -> void:
	draw_arc(p + Vector2(TILE * 0.5, TILE * 0.5), TILE * 0.55, 0.0, TAU, 20, Color(0.7, 0.85, 1.0, 0.8), 1.5)
	draw_string(UiSkin.font("world"), p + Vector2(0, TILE + 10), "invisible", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 0.85, 1.0))

## Tên / chức danh NPC: cùng font "world" với tên quái, to hơn (tên 14, chức danh 12), màu đỏ gạch (cùng màu tên mục tiêu/quái ở thanh target),
## viền kem cho dễ đọc trên nền cỏ. `base` = (x góc trái ô, y đường chữ); chữ căn giữa ô.
const NPC_NAME_SIZE := 14
const NPC_TITLE_SIZE := 12
var NPC_NAME_COL: Color = UiTheme.ink(Color(1, 0.6, 0.4))
func _draw_npc_text(font: Font, t: String, base: Vector2, sz: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var pos := Vector2(base.x + (TILE - w) * 0.5, base.y)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(1, 0.96, 0.85, 0.9))
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_npc_name(font: Font, nm: String, p: Vector2) -> void:
	_draw_npc_text(font, nm, p + Vector2(0, -6), NPC_NAME_SIZE, NPC_NAME_COL)

## NPC (làn E): hình người đứng yên, màu áo theo `looks[pid].color` (Main gán theo tên NPC), tên màu xanh ngọc phía trên.
## Chỗ để thay bằng sprite thật: giữ chữ ký hàm.
func _draw_npc(pid: String, nm: String, p: Vector2) -> void:
	var font = UiSkin.font("world")
	var spr := str(npc_sprites.get(pid, ""))
	if spr != "" and NpcSprite.has(spr):
		_draw_npc_sprite(pid, nm, p, spr)
		return
	# Chưa có sprite (server cũ / NPC chưa gán sprite): giữ hình cũ cho Hòm đồ (rương) và Nhà (ngôi nhà).
	if str(npc_types.get(pid, "")) == "depot":
		_draw_chest(nm, p)
		return
	if str(npc_types.get(pid, "")) == "house":
		_draw_house_npc(nm, p)
		return
	var look: Dictionary = looks.get(pid, {})
	var col: Color = look.get("color", Color(0.6, 0.6, 0.7))
	draw_rect(Rect2(p + Vector2(5, 9), Vector2(14, 13)), col)
	draw_rect(Rect2(p + Vector2(5, 9), Vector2(14, 13)), col.darkened(0.5), false, 1.0)
	draw_circle(p + Vector2(12, 6), 4.5, Color(0.95, 0.8, 0.65))
	draw_rect(Rect2(p + Vector2(7, 1), Vector2(10, 3)), col.darkened(0.3))
	_draw_npc_name(font, nm, p)

## NPC có sprite: nhân vật 4 hướng (hướng = hướng bước cuối, lấy từ `facing` như người chơi), quẫy chân khi đang đi (_walking),
## đứng yên thì khung đứng. Tên ở trên đầu, chức danh (nếu có) ngay dưới tên.
func _draw_npc_sprite(pid: String, nm: String, p: Vector2, spr: String) -> void:
	var font = UiSkin.font("world")
	var dir: int = facing.get(pid, VocSprite.Dir.S)
	# đi = đang trượt giữa 2 ô (+ nhịp đệm sau bước cuối); dừng thì về khung đứng ngay, không quẫy chân tại chỗ
	var walking: bool = _walking(pid)
	var t := anim - float(walk_start.get(pid, moved_at.get(pid, 0.0)))
	NpcSprite.draw(self, spr, p, TILE, dir, walking, t, Color.WHITE, anim, float(walk_dist.get(pid, -1.0)))
	var head_y := p.y + TILE - 1.0 - NpcSprite.height(spr)   # đỉnh đầu
	var title := str(npc_titles.get(pid, ""))
	var ny := head_y - 4.0
	if title != "":
		_draw_npc_text(font, title, Vector2(p.x, ny), NPC_TITLE_SIZE, NPC_NAME_COL.lightened(0.12))
		ny -= NPC_TITLE_SIZE + 3.0
	_draw_npc_text(font, nm, Vector2(p.x, ny), NPC_NAME_SIZE, NPC_NAME_COL)

## Hòm đồ (NPC type depot): cái rương gỗ có đai + khóa vàng. Chỗ để thay bằng sprite thật: giữ chữ ký hàm.
func _draw_chest(nm: String, p: Vector2) -> void:
	var font = UiSkin.font("world")
	var wood := Color(0.55, 0.36, 0.16)
	draw_rect(Rect2(p + Vector2(3, 10), Vector2(18, 12)), wood)
	draw_rect(Rect2(p + Vector2(3, 6), Vector2(18, 6)), wood.lightened(0.15))
	draw_rect(Rect2(p + Vector2(3, 6), Vector2(18, 16)), wood.darkened(0.55), false, 1.0)
	draw_rect(Rect2(p + Vector2(3, 12), Vector2(18, 2)), Color(0.85, 0.7, 0.2))
	draw_rect(Rect2(p + Vector2(10, 12), Vector2(4, 5)), Color(0.95, 0.82, 0.3))
	_draw_npc_name(font, nm, p)

const _EMB_COL := {1: Color(0.3, 0.6, 1.0), 2: Color(1.0, 0.3, 0.3), 3: Color(0.7, 0.7, 0.7), 4: Color(0.3, 0.9, 0.4), 5: Color(0.85, 0.85, 0.9)}

const GUILD_FONT := 12      # cỡ chữ tên guild (dòng 1 trên đầu)
const GUILD_ICON := 18      # cạnh icon guild (px)
const TAG_GREEN := Color(0.4, 0.85, 0.2)   # = Main.DMG_COL["earth"] (số damage độc)

## Hai dòng trên đầu người chơi. Dòng 1: icon guild + tên guild. Dòng 2: skull PvP (nếu có) + tên nhân vật.
## Cả hai chữ xanh lá + viền đen cho rõ; căn giữa theo ô. `base_y` = baseline dòng tên so với góc trên ô.
func _draw_head_tags(p: Vector2, pid: String, text: String, base_y: float) -> void:
	var font = UiSkin.font("world")
	var cx := p.x + TILE * 0.5
	var sk := int(skull.get(pid, 0))
	if show_names and text != "":
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var sw := 14.0 if sk > 0 else 0.0
		var x0 := cx - (w + sw) * 0.5
		if sk > 0:
			_draw_skull(sk, Vector2(x0, p.y + base_y - 11.0))
		var pos := Vector2(x0 + sw, p.y + base_y)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TAG_GREEN)
	elif sk > 0:
		_draw_skull(sk, Vector2(cx - 6.0, p.y + base_y - 11.0))   # tắt tên: skull vẫn hiện
	if show_names and emblem.has(pid) and str(emblem[pid].get("guild", "")) != "":
		var gname := str(emblem[pid].guild)
		var gw := font.get_string_size(gname, HORIZONTAL_ALIGNMENT_LEFT, -1, GUILD_FONT).x
		var x1 := cx - (gw + GUILD_ICON + 3.0) * 0.5
		var y1 := p.y + base_y - 14.0
		var tex: Texture2D = UiAssets.tex("icons/guild/guild_%d.png" % int(emblem[pid].get("icon", 0)))
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2(x1, y1 - GUILD_ICON + 3.0), Vector2(GUILD_ICON, GUILD_ICON)), false)
		else:
			_draw_emblem(emblem[pid], Vector2(x1, y1 - GUILD_ICON + 3.0))
		var gp := Vector2(x1 + GUILD_ICON + 3.0, y1)
		draw_string_outline(font, gp, gname, HORIZONTAL_ALIGNMENT_LEFT, -1, GUILD_FONT, 3, Color(0, 0, 0, 0.9))
		draw_string(font, gp, gname, HORIZONTAL_ALIGNMENT_LEFT, -1, GUILD_FONT, TAG_GREEN)

## Huy hiệu guild (khiên nhỏ 11px, vẽ bằng code - thả PNG riêng nếu muốn): xanh lá cùng guild · xanh dương đồng minh · đỏ kẻ địch · xám trung lập · trắng guild khác.
func _draw_emblem(em: Dictionary, at: Vector2) -> void:
	var col: Color = _EMB_COL.get(int(em.get("e", 5)), Color.WHITE)
	var pts := PackedVector2Array([at + Vector2(0, 1), at + Vector2(11, 1), at + Vector2(11, 6), at + Vector2(5.5, 12), at + Vector2(0, 6)])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0, 0.75), 1.0)

## Biểu tượng skull PvP (12px). Thiếu file icon thì vẽ chấm tròn đúng màu.
func _draw_skull(sk: int, at: Vector2) -> void:
	if sk <= 0 or sk >= SKULL_ICONS.size():
		return
	if not _skull_tex.has(sk):
		_skull_tex[sk] = IconBtn.load_icon(SKULL_ICONS[sk])
	var t: Texture2D = _skull_tex[sk]
	if t != null:
		draw_texture_rect(t, Rect2(at, Vector2(12, 12)), false)
	else:
		var cols := [Color.WHITE, Color(1, 0.85, 0.1), Color(0.3, 0.9, 0.3), Color.WHITE, Color(0.9, 0.15, 0.15), Color(0.2, 0.2, 0.2), Color(1, 0.55, 0.1)]
		draw_circle(at + Vector2(6, 6), 5.0, cols[sk])

## Bảo vệ PvP (vừa đăng nhập / vừa qua cổng): vòng xanh dương nhấp nháy dưới chân tới khi hết `secs`.
func _draw_pvp_prot(pid: String, p: Vector2) -> void:
	var left := float(prot[pid]) - Time.get_ticks_msec() / 1000.0
	if left <= 0.0:
		prot.erase(pid)
		return
	var a := 0.45 + 0.25 * sin(anim * 6.0)
	if left < 2.0:
		a *= 0.5 + 0.5 * sin(anim * 18.0)   # sắp hết: nhấp nháy nhanh
	draw_arc(p + Vector2(TILE * 0.5, TILE - 3.0), TILE * 0.5, 0.0, TAU, 24, Color(0.4, 0.75, 1.0, a), 2.0)

## Cờ party: tấm khiên nhỏ trên đầu — vàng = leader, xanh lá = thành viên; kèm vòng sáng dưới chân người cùng party với mình.
func _draw_party_flag(pid: String, p: Vector2) -> void:
	var lead: bool = bool(party_leader.get(pid, false))
	var col := Color(1.0, 0.85, 0.2) if lead else Color(0.35, 0.9, 0.45)
	var c := p + Vector2(TILE * 0.5, -34.0)
	var pts := PackedVector2Array([c + Vector2(-5, -5), c + Vector2(5, -5), c + Vector2(5, 1), c + Vector2(0, 6), c + Vector2(-5, 1)])
	draw_colored_polygon(pts, col)
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	draw_polyline(outline, Color(0, 0, 0, 0.8), 1.0)
	draw_arc(p + Vector2(TILE * 0.5, TILE - 3.0), TILE * 0.42, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.55), 1.5)

## Đang ngủ: phủ xanh tối lên ô + chữ Z bay lên (chỗ để thay bằng sprite nằm: giữ chữ ký hàm).
func _draw_sleep_overlay(p: Vector2) -> void:
	var font = UiSkin.font("world")
	draw_rect(Rect2(p, Vector2(TILE, TILE)), Color(0.1, 0.15, 0.4, 0.4))
	for i in 3:
		var t := fmod(anim * 0.6 + float(i) / 3.0, 1.0)   # 0..1: mỗi chữ Z bay lên rồi mờ dần
		draw_string(font, p + Vector2(14 + i * 5, -2 - t * 16.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 9 + i * 2, Color(0.85, 0.9, 1.0, 1.0 - t))

## NPC Nhà (type house): ngôi nhà nhỏ mái đỏ. Chỗ để thay bằng sprite thật: giữ chữ ký hàm.
func _draw_house_npc(nm: String, p: Vector2) -> void:
	var font = UiSkin.font("world")
	draw_rect(Rect2(p + Vector2(4, 12), Vector2(16, 10)), Color(0.9, 0.82, 0.62))
	draw_rect(Rect2(p + Vector2(4, 12), Vector2(16, 10)), Color(0.3, 0.2, 0.1), false, 1.0)
	draw_colored_polygon(PackedVector2Array([p + Vector2(1, 12), p + Vector2(12, 3), p + Vector2(23, 12)]), Color(0.75, 0.2, 0.18))
	draw_rect(Rect2(p + Vector2(10, 16), Vector2(5, 6)), Color(0.4, 0.25, 0.1))
	_draw_npc_name(font, nm, p)

## Nhà (Bước 3D): vẽ chồng lên nền (tường nhà đã nằm trong `walls` nên nền vẽ như đá): sàn gỗ, tường gạch đỏ, cửa, giường, bảng hiệu.
## Chỉ là hình; ai vào được do server quyết định (cửa chỉ mở cho chủ nhà). Nhà của mình: cửa vẽ mở + bảng hiệu vàng.
func _draw_houses() -> void:
	if houses.is_empty():
		return
	var font = UiSkin.font("world")
	var ts := Vector2(TILE, TILE)
	var vr := _visible_tiles()
	if MapArt.ready():
		MapArtPC.draw_streets(self, houses, tile_to_screen(Vector2i(0, 0)), float(TILE), vr)   # đường phố cuội + đại lộ giữa 2 dãy nhà
	for h in houses:
		var rc: Array = h.get("rect", [])
		var dr: Array = h.get("door", [])
		if rc.size() < 4 or dr.size() < 2:
			continue
		var x0 := int(rc[0])
		var y0 := int(rc[1])
		var x1 := int(rc[2])
		var y1 := int(rc[3])
		if x1 < vr.position.x or x0 >= vr.end.x or y1 < vr.position.y or y0 >= vr.end.y:
			continue
		var door := Vector2i(int(dr[0]), int(dr[1]))
		var ow = h.get("owner")
		var taken: bool = ow != null
		var mine: bool = taken and my_name != "" and str(ow) == my_name
		var pc_style: bool = MapArt.ready()   # mọi theme -> nhà Pixel Crawler theo MapArtPC.house_theme (MapArtPC.draw_house)
		if pc_style:
			MapArtPC.draw_house(self, h, tile_to_screen(Vector2i(x0, y0)), float(TILE), mine, taken)
		else:
			var wall_col := Color(0.62, 0.3, 0.24) if not taken else (Color(0.5, 0.36, 0.2) if mine else Color(0.42, 0.34, 0.3))
			var floor_col := Color(0.66, 0.5, 0.3)
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					var cell := Vector2i(tx, ty)
					var pos := tile_to_screen(cell)
					if not _on_screen(pos):
						continue
					var edge := tx == x0 or tx == x1 or ty == y0 or ty == y1
					if cell == door:
						draw_rect(Rect2(pos, ts), floor_col)
						var is_open := mine
						var dw := 8.0 if is_open else 20.0
						draw_rect(Rect2(pos + Vector2((TILE - dw) / 2.0, 3), Vector2(dw, TILE - 6)), Color(0.3, 0.18, 0.08) if not is_open else Color(0.45, 0.3, 0.14))
						draw_rect(Rect2(pos + Vector2(3, 1), Vector2(TILE - 6, TILE - 2)), Color(0.2, 0.12, 0.05), false, 2.0)
						if not is_open:
							draw_circle(pos + Vector2(TILE / 2.0 + 5, TILE / 2.0), 1.8, Color(0.95, 0.82, 0.3))
					elif edge:
						draw_rect(Rect2(pos, ts), wall_col)
						draw_rect(Rect2(pos, Vector2(TILE, 4)), wall_col.lightened(0.18))   # mép trên sáng
						draw_rect(Rect2(pos + Vector2(0, TILE - 5), Vector2(TILE, 5)), wall_col.darkened(0.3))   # chân tối
						draw_line(pos + Vector2(0, TILE / 2.0), pos + Vector2(TILE, TILE / 2.0), wall_col.darkened(0.2), 1.0)   # mạch gạch
					else:
						draw_rect(Rect2(pos, ts), floor_col if (tx + ty) % 2 == 0 else floor_col.darkened(0.06))
						draw_line(pos + Vector2(0, TILE / 2.0), pos + Vector2(TILE, TILE / 2.0), floor_col.darkened(0.2), 1.0)   # ván gỗ
			for b in h.get("beds", []):
				var hd: Array = b.get("head", [])
				var ft: Array = b.get("foot", [])
				if hd.size() < 2 or ft.size() < 2:
					continue
				var ph := tile_to_screen(Vector2i(int(hd[0]), int(hd[1])))
				var pf := tile_to_screen(Vector2i(int(ft[0]), int(ft[1])))
				var tl := Vector2(minf(ph.x, pf.x), minf(ph.y, pf.y)) + Vector2(3, 3)
				var sz := Vector2(absf(ph.x - pf.x) + TILE, absf(ph.y - pf.y) + TILE) - Vector2(6, 6)
				draw_rect(Rect2(tl, sz), Color(0.78, 0.2, 0.22))                       # chăn
				draw_rect(Rect2(tl, sz), Color(0.3, 0.08, 0.08), false, 1.0)
				draw_rect(Rect2(ph + Vector2(6, 6), Vector2(TILE - 12, TILE - 12)), Color(0.95, 0.95, 0.9))   # gối ở ô đầu giường
		var top_left := tile_to_screen(Vector2i(x0, y0))
		var label := str(h.get("name", ""))
		var lcol := Color(0.6, 0.95, 0.6)
		if mine:
			label += " · Nhà của bạn"
			lcol = Color(1.0, 0.85, 0.4)
		elif taken:
			label += " · " + str(ow)
			lcol = Color(0.75, 0.75, 0.78)
		else:
			label += " · %s gp" % UiKit.fmt_int(int(h.get("price", 0)))
		var wpx := float(x1 - x0 + 1) * TILE
		if _on_screen(top_left) or _on_screen(top_left + Vector2(wpx, 0)):
			draw_string(font, top_left + Vector2(0, -3), label, HORIZONTAL_ALIGNMENT_CENTER, wpx, 10, lcol)

## D2 — hình tạm của quái, suy ra từ THÔNG SỐ chứ không theo tên:
##  - kích thước: theo log10(max_hp)  (≈10 máu -> nhỏ 55% ô, ≥10.000 máu -> kín ô)
##  - màu: theo bậc max_hp (xanh lá -> vàng -> đỏ), lệch nhẹ theo hash tên để phân biệt quái cùng bậc máu
##  - bậc cao (>= 0.65) thêm sừng
## Server có gửi `spawn.color` / `spawn.size` (xem PROTOCOL §Làn D) thì dùng đúng giá trị đó.
## Chỗ để thay bằng sprite thật: giữ nguyên chữ ký hàm, vẽ AnimatedSprite2D thay cho các lệnh draw_* bên dưới.
## [VFX] Thông số hình tạm của quái (màu / tỉ lệ cỡ / bậc máu). Dùng chung cho _draw_creature_placeholder và
## VfxGhost (bóng quái chết bốc hơi) để hai nơi luôn vẽ giống nhau. Trả {col: Color, frac: float, tier: float}.
var _look_cache := {}   # pid -> {nm, mx, res}: creature_look tính 1 lần (trước đây log/hash/HSV + tạo Dictionary mỗi khung cho từng quái)

func creature_look(pid: String, nm := "") -> Dictionary:
	if nm == "":
		nm = str(names.get(pid, pid))
	var mx := 1
	if hps.has(pid):
		mx = maxi(1, int(hps[pid][1]))
	var has_look := looks.has(pid)
	if not has_look:
		var ce = _look_cache.get(pid)
		if ce != null and ce.nm == nm and ce.mx == mx:
			return ce.res
	var tier := clampf(log(float(mx)) / log(10.0) / 4.0, 0.0, 1.0)
	var look: Dictionary = looks.get(pid, {})
	var frac: float = float(look.get("size", 0.55 + 0.45 * tier))
	var col: Color
	if look.has("color"):
		col = look["color"]
	else:
		var hue := fposmod(lerpf(0.33, 0.0, tier) + (float(nm.hash() % 1000) / 1000.0 - 0.5) * 0.12, 1.0)
		col = Color.from_hsv(hue, 0.65, 0.85)
	var res := {"col": col, "frac": frac, "tier": tier}
	if not has_look:
		_look_cache[pid] = {"nm": nm, "mx": mx, "res": res}
	return res

## Hình tạm của quái (thân tròn + viền + mắt + sừng) dựng sẵn thành ảnh 1 lần cho mỗi (màu, có sừng): mỗi quái chỉ 1 lệnh vẽ ảnh
## (trước đây ~6 lệnh draw_circle/draw_arc/draw_colored_polygon mỗi quái mỗi khung, mỗi lệnh phải chia lại tam giác).
var _blob_tex := {}
const BLOB_N := 104
const BLOB_SPAN := 2.6   # ảnh phủ [-1.3, 1.3] x bán kính thân (chừa chỗ cho sừng)

func _blob_texture(col: Color, horns: bool) -> Texture2D:
	var key := "%s|%d" % [col.to_html(false), 1 if horns else 0]
	var t = _blob_tex.get(key)
	if t != null:
		return t
	var img := Image.create(BLOB_N, BLOB_N, false, Image.FORMAT_RGBA8)
	var ppu := float(BLOB_N) / BLOB_SPAN          # điểm ảnh / đơn vị bán kính
	var ring := col.darkened(0.5)
	var horn_c := col.darkened(0.35)
	for y in BLOB_N:
		for x in BLOB_N:
			var u := (float(x) + 0.5) / ppu - BLOB_SPAN * 0.5
			var v := (float(y) + 0.5) / ppu - BLOB_SPAN * 0.5
			var px := Color(0, 0, 0, 0)
			if horns:
				for sgn: float in [-1.0, 1.0]:
					if _in_tri(Vector2(u, v), Vector2(sgn * 0.7, -0.4), Vector2(sgn * 0.4, -1.2), Vector2(sgn * 0.05, -0.8)):
						px = horn_c
			var d := sqrt(u * u + v * v)
			var cov := clampf((1.0 - d) * ppu + 0.5, 0.0, 1.0)
			if cov > 0.0:
				var body := col.lerp(ring, clampf((d - 0.9) / 0.08, 0.0, 1.0))
				px = px.lerp(body, cov) if px.a > 0.0 else Color(body.r, body.g, body.b, cov)
				for sgn: float in [-1.0, 1.0]:
					var ex: float = u - sgn * 0.38
					var ey: float = v + 0.15
					if ex * ex + ey * ey <= 0.04:
						px = Color.WHITE
					var pxx: float = ex - 0.03
					var pyy: float = ey - 0.03
					if pxx * pxx + pyy * pyy <= 0.01:
						px = Color.BLACK
			img.set_pixel(x, y, px)
	var tex := ImageTexture.create_from_image(img)
	_blob_tex[key] = tex
	return tex

static func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))

func _draw_creature_placeholder(pid: String, nm: String, p: Vector2, flash_on: bool, leg: float) -> void:
	var lk := creature_look(pid, nm)   # [VFX] tách ra để VfxGhost dùng chung
	var tier: float = lk["tier"]
	var frac: float = lk["frac"]
	var col: Color = lk["col"]
	var r := TILE * frac * 0.5
	var c := p + Vector2(TILE / 2.0, TILE - r - absf(leg) * 0.4)  # đáy chạm đáy ô, nảy nhẹ khi đi
	CreepSprite.shadow_fast(self, p + Vector2(TILE / 2.0, TILE - 1.0), r * 0.95, r * 0.30, 0.20)   # bóng đổ cho khớp sprite thật (ảnh dựng sẵn)
	var half := r * BLOB_SPAN * 0.5
	draw_texture_rect(_blob_texture(col, tier >= 0.65), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false,
		Color(2.0, 2.0, 2.0) if flash_on else Color.WHITE)

## Quái có atlas (CreepSprite). Ưu tiên: gục > đánh > đi > đứng.
func _draw_creep(pid: String, nm: String, p: Vector2, flash_on: bool) -> void:
	var dir: int = facing.get(pid, VocSprite.Dir.S)
	var state := VocSprite.State.IDLE
	var t := anim
	var dead_left := float(dead_until.get(pid, -9.0)) - anim
	var since_swing := anim - float(swing_at.get(pid, -9.0))
	if dead_left > 0.0:
		state = VocSprite.State.DEAD
		t = anim - float(dead_at.get(pid, anim))   # giây kể từ lúc chết -> animation ngã + mờ dần
	elif since_swing < CreepSprite.attack_time(nm):
		state = VocSprite.State.ATTACK
		t = since_swing
	elif anim - float(cast_at.get(pid, -9.0)) < CreepSprite.cast_time(nm):
		state = VocSprite.State.CAST
		t = anim - float(cast_at.get(pid, -9.0))
	elif _walking(pid):
		state = VocSprite.State.WALK
		t = anim - float(walk_start.get(pid, moved_at.get(pid, 0.0)))
	var tint := Color(2.2, 2.2, 2.2) if flash_on else Color.WHITE
	CreepSprite.draw(self, nm, p, TILE, state, dir, t, tint, flash_on, dead_left, float(walk_dist.get(pid, -1.0)))

## Nhân vật có sprite (VocSprite.SPECS). Ưu tiên trạng thái: gục > đánh > thi pháp > đi > ăn mừng > đứng.
## Hướng 8 (facing8) cho vocation spec v2; `variant` = biến thể clip (bắn/cast xoay vòng, đi: 0 chạy / 1 đi chậm).
func _draw_knight(pid: String, p: Vector2, is_me: bool, flash_on: bool, font: Font) -> void:
	var voc := int(vocations.get(pid, 4))
	var dir: int = int(facing8.get(pid, facing.get(pid, VocSprite.Dir.S)))
	var state := VocSprite.State.IDLE
	var t := anim
	var variant := 0
	var dead_left := float(dead_until.get(pid, -9.0)) - anim
	var since_swing := anim - float(swing_at.get(pid, -9.0))
	var since_cast := anim - float(cast_at.get(pid, -9.0))
	var swing_v := maxi(int(swing_n.get(pid, 1)) - 1, 0)
	var cast_v := maxi(int(cast_n.get(pid, 1)) - 1, 0)
	if dead_left > 0.0:
		state = VocSprite.State.DEAD
		t = anim - float(dead_at.get(pid, anim))   # giây kể từ lúc chết
	elif since_swing < VocSprite.attack_time(voc, swing_v):
		state = VocSprite.State.ATTACK
		t = since_swing
		variant = swing_v
	elif since_cast < VocSprite.cast_time(voc, cast_v):
		state = VocSprite.State.CAST
		t = since_cast
		variant = cast_v
	elif _walking(pid):
		state = VocSprite.State.WALK
		t = anim - float(walk_start.get(pid, moved_at.get(pid, 0.0)))
		variant = 1 if float(step_dur.get(pid, 0.3)) > SLOW_STEP_S else 0
	elif anim - float(cheer_at.get(pid, -9.0)) < VocSprite.cheer_time(voc):
		state = VocSprite.State.CHEER
		t = anim - float(cheer_at.get(pid, -9.0))
	var tint := Color(2.2, 2.2, 2.2) if flash_on else Color.WHITE   # trúng đòn: sáng lên
	VocSprite.draw(self, voc, p, TILE, state, dir, t, tint, variant, flash_on, dead_left, float(walk_dist.get(pid, -1.0)))
	_draw_head_tags(p, pid, str(names.get(pid, "")), -38.0)

# ---------- nền / tường đá / nước / cây / props (MapArt.gd) ----------

## Dải ô nhìn thấy (bao gồm lề 2 ô) theo anchor + view + zoom.
func _visible_tiles() -> Rect2i:
	var c := center()
	var up := int(ceil(c.y / zoom / TILE)) + 2                    # số ô phía trên hero
	var down := int(ceil((full_size.y - c.y) / zoom / TILE)) + 2   # số ô phía dưới hero (đến tận đáy màn hình, dưới cả khung chat)
	var side := int(ceil(full_size.x / zoom / TILE / 2.0)) + 2
	return Rect2i(anchor.x - side, anchor.y - up, side * 2 + 1, up + down + 1)

## ── NƯỚNG nền (ground + tường + đường lát + props) thành ảnh khối một lần lúc vào map ──
## Máy yếu tụt FPS vì số lệnh vẽ mỗi khung (nhà, deco, tường dungeon). Nướng xong mỗi khung chỉ vẽ ~vài chục ảnh khối.
## Lúc đang nướng (hoặc zoom/map vừa đổi) tự vẽ kiểu cũ nên không bao giờ trống màn hình. Nước/dung nham trong ảnh nướng đứng yên (t=0).
const bake_on := true   # luôn nướng nền mỗi lần vào map (quy tắc cố định, không có công tắc)
var show_names := true   # tên (+ guild) trên đầu người chơi (Settings)
var show_mobs := true   # viền cam quanh ô click-trúng của quái (Settings)
var show_obst := true   # viền cam quanh vật cản (tường/cây/đá server chặn) vẽ vào ảnh nướng; bật/tắt ở Settings
var _bake: MapBake = null
var _bake_t: MapBake = null   # lớp CÂY nướng riêng (vẽ trước quái/người để không che ai)
const BAKE_MARGIN := 3        # ô lề quanh map được nướng; ngoài lề vẫn vẽ trực tiếp (dải hẹp)
const BAKE_MAX_CHUNKS := 160  # map quá lớn (tốn VRAM) thì không nướng
const BAKE_MAX_PIXELS := 40_000_000   # ~160 MB VRAM (RGBA8) cho lớp nền; máy rất yếu: hạ 24_000_000. Mỗi khối nặng theo zoom².
const BAKE_TIMEOUT_FRAMES := 600      # ~10 s ở 60 FPS. Đếm theo KHUNG (tab bị ẩn thì không có khung nên không bị tính nhầm)
var _bake_failed_sig := ""
var _bake_frames := 0

var _bake_rev := 0              # tăng mỗi khi dữ liệu map đổi (set_map_size / set_map / set_houses / ...)
var _bake_pending := ""
var _bake_wait := 0
var _loaded_map_sig := ""       # map đã nướng xong lần gần nhất
var _bake_chunks := 0
var _bake_skip := false         # map quá lớn: không nướng

## Vùng click trúng target = ô logic của quái (entity_at). Vẽ viền cam + nền mờ để người chơi biết bấm vào đâu.
func _draw_mob_hitboxes() -> void:
	var T := float(TILE)
	for pid in tiles:
		if str(kinds.get(pid, "")) != "creature" or invisible.get(pid, false):
			continue
		if float(dead_until.get(pid, -9.0)) > anim:
			continue
		var p := tile_to_screen(tiles[pid])
		if not _on_screen(p):
			continue
		var r := Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2))
		draw_rect(r, Color(1.0, 0.55, 0.1, 0.13))
		draw_rect(r, Color(1.0, 0.55, 0.1, 0.95), false, 2.0)

func deco_count() -> int:
	var n := 0
	for d in decor:
		var k := str(d.get("k", ""))
		if k == "tree" or k == "prop":
			n += 1
	return n

## >>> GIẢM DECOR: tỉ lệ GIỮ LẠI cây / props (1.0 = giữ hết). 0.7 = bỏ 30% cây, 0.6 = bỏ 40% props. Chọn ngẫu nhiên nhưng CỐ ĐỊNH theo (map, ô)
## nên mọi máy thấy cùng một map. Decor chỉ để trang trí (vật cản thật do server gửi qua `walls`), đường lát (path) giữ nguyên.
const DECOR_KEEP_TREE := 0.7
const DECOR_KEEP_PROP := 0.6

func _thin_decor(list: Array) -> Array:
	var seed_m := hash(map_id)
	var out: Array = []
	for d in list:
		var k := str(d.get("k", ""))
		var keep := 1.0
		if k == "tree":
			keep = DECOR_KEEP_TREE
		elif k == "prop":
			keep = DECOR_KEEP_PROP
		if keep < 1.0:
			var h := (int(d["x"]) * 73856093) ^ (int(d["y"]) * 19349663) ^ seed_m
			if float(h & 0xFFFF) / 65536.0 >= keep:
				continue
		out.append(d)
	return out

var bake_info := ""   # hiện cạnh FPS: kích thước map, số khối nướng, thời gian nướng
var _bake_t0 := 0

func _bake_map_sig() -> String:
	return "%s|%d|%d|%d|%d|%d|%s|%s|%d|%d|%s|%s" % [map_id, map_w, map_h, decor.size(), wall_set.size(), _bake_rev, map_theme, MapArt.wall_kit,
		MapFloor.cells.size(), houses.size(), str(gfx_off.has("props")) + str(show_obst) + str(gfx_off.has("trees")), MapArt.ready()]

## Độ phân giải nền nướng: bám zoom nhưng không quá BAKE_MAX_SCALE (zoom cao: ảnh nướng được phóng lên, nền hơi mềm hơn một chút).
func _bake_zoom() -> float:
	return minf(zoom, BAKE_MAX_SCALE)

func _bake_sig() -> String:
	return _bake_map_sig() + "|%.2f" % _bake_zoom()

func _bake_ok() -> bool:
	return bake_on and _bake != null and _bake_t != null and MapArt.ready() and _bake.is_ready(_bake_sig()) and _bake_t.is_ready(_bake_sig())

## true = đang tải/nướng MAP MỚI: màn hình chỉ hiện "Đang tải bản đồ..." và Main chặn thao tác. (Đổi zoom thì nướng lại ngầm, không chặn.)
func map_loading() -> bool:
	if not bake_on or _bake_skip or map_w <= 0 or not MapArt.ready() or dbg_off.has("ground"):
		return false
	if _close_active():
		return true   # cổng + rèm đóng chưa xong: chưa vào map (kể cả khi nướng xong sớm)
	return _loaded_map_sig != _bake_map_sig()

## ── HIỆU ỨNG CỔNG KHI ĐỔI MAP (thay màn hình chờ) ── sheet spawn_portal: 115 khung 208x150, 10 cột, 30 fps; từ khung ~100 trở đi đã trống.
const PORTAL_PATH := "res://vfx_kit/sheets/spawn_portal.png"
const PORTAL_FRAMES := 115
const PORTAL_SHOW_FRAMES := 100   # chỉ phát tới khung này (phần sau trống)
const PORTAL_SPEED := 1.3         # 1.0 = đúng tốc độ gốc (3,3 s); 1.3 = ~2,6 s. Tăng để nhanh hơn
const PORTAL_SCALE := 1        # x zoom; ~1,5 ô bề ngang quanh chân nhân vật
const PORTAL_Y_ADJ := 0.0           # px (chưa nhân zoom): + = hạ cổng xuống, - = nâng lên, nếu thấy cổng lệch khỏi chân nhân vật
const TRANS_CLOSE := 0.35        # giây: rèm đóng lại sau khi cổng phát xong
const TRANS_OPEN := 0.4          # giây: rèm mở ra để lộ map mới
const TRANS_STRIPS := 10
var _trans_pending := false
var _open_start := -100.0
static var _portal_tex: Texture2D = null
static var _portal_tried := false
var _portal_start := -100.0

func _portal_texture() -> Texture2D:
	if not _portal_tried:
		_portal_tried = true
		if ResourceLoader.exists(PORTAL_PATH):
			_portal_tex = load(PORTAL_PATH)
	return _portal_tex

func _portal_total() -> float:
	return float(PORTAL_SHOW_FRAMES) / (30.0 * PORTAL_SPEED)

## Hiệu ứng thăng cấp: như lúc đổi map (chụp khung hình, rung, cổng, rèm đóng rồi mở) nhưng KHÔNG đổi map.
func promotion_fx() -> void:
	_portal_start = anim
	_trans_pending = _portal_texture() != null
	_open_start = -100.0
	_snap_take(true)

## Tổng thời gian của promotion_fx (giây) — để Main hẹn phát animation lên cấp sau khi rèm mở.
func promotion_fx_time() -> float:
	return _portal_total() + TRANS_CLOSE + TRANS_OPEN if _portal_texture() != null else 0.0

func _close_active() -> bool:
	if _portal_texture() == null:
		return false
	return anim - _portal_start < _portal_total() + TRANS_CLOSE

func _portal_active() -> bool:
	if _portal_texture() == null:
		return false
	return anim - _portal_start < float(PORTAL_SHOW_FRAMES) / (30.0 * PORTAL_SPEED)

func _draw_portal() -> void:
	var tex := _portal_texture()
	var i := clampi(int((anim - _portal_start) * 30.0 * PORTAL_SPEED), 0, PORTAL_FRAMES - 1)
	var src := Rect2(float((i % 10) * 208), float((i / 10) * 150), 208.0, 150.0)
	var sc := PORTAL_SCALE * zoom
	var pos := _snap_feet - Vector2(104.0, 122.0) * sc   # điểm chân cổng (pivot 104,122) đặt đúng chân nhân vật lúc chụp
	draw_texture_rect_region(tex, Rect2(pos, Vector2(208.0, 150.0) * sc), src)

## Rèm dọc (kiểu trình chiếu): f = 0 mở hết, 1 đóng kín. Các dải lệch pha nhau từ trái sang phải.
func _draw_blinds(f: float, col: Color) -> void:
	var w := full_size.x / float(TRANS_STRIPS)
	for i in TRANS_STRIPS:
		var l := clampf(f * 1.6 - float(i) / float(TRANS_STRIPS) * 0.6, 0.0, 1.0)
		if l > 0.0:
			draw_rect(Rect2(w * i + w * (1.0 - l) * 0.5 - 0.5, 0.0, w * l + 1.0, full_size.y), col)

func _draw_open_blinds() -> void:
	var t := anim - _open_start
	if t < 0.0 or t >= TRANS_OPEN or map_loading():
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_blinds(1.0 - t / TRANS_OPEN, Color(0.035, 0.03, 0.07))

## Ảnh chụp khung hình map CŨ: giữ nguyên trên màn hình (nhân vật đứng im) trong lúc phát cổng; xong + map mới nướng xong mới chuyển.
const SHAKE_MAX := 3.0   # biên độ rung tối đa (px), tăng dần theo tiến độ hiệu ứng
var _snap: Texture2D = null
var _snap_feet := Vector2.ZERO   # chân nhân vật trên màn hình lúc chụp (có thể lệch tâm vì đang bước vào cổng)

func _snap_take(has_old: bool) -> void:
	_snap = null
	_snap_feet = center() + Vector2(0.0, TILE * 0.5 - 1.0 + PORTAL_Y_ADJ) * zoom   # camera bám hero nên hero luôn ở tâm; chân = đáy ô hero
	if not has_old or _portal_texture() == null or not is_inside_tree():
		return
	var vp := get_viewport()
	var img := vp.get_texture().get_image()   # khung hình đã vẽ xong gần nhất = map cũ
	if img == null or img.is_empty():
		return
	var vr := vp.get_visible_rect().size
	var k := float(img.get_width()) / maxf(vr.x, 1.0)
	var gp: Vector2 = get_global_transform_with_canvas().origin * k
	var rc := Rect2i(Vector2i(gp), Vector2i(full_size * k)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if rc.size.x < 8 or rc.size.y < 8:
		return
	_snap = ImageTexture.create_from_image(img.get_region(rc))

func _draw_transition(font: Font) -> void:
	var t := anim - _portal_start
	var total := _portal_total()
	var dark := Color(0.035, 0.03, 0.07)
	var active := t < total
	var off := Vector2.ZERO
	if active and _snap != null:   # rung dần lên như chuẩn bị dịch chuyển
		var amp := SHAKE_MAX * clampf(t / (total * 0.7), 0.0, 1.0)
		off = Vector2(sin(t * 71.0), cos(t * 89.0)) * amp
	draw_rect(Rect2(Vector2.ZERO, full_size), dark)
	if _snap != null:
		draw_texture_rect(_snap, Rect2(off - Vector2(6, 6), full_size + Vector2(12, 12)), false)
	if active and _portal_texture() != null:
		_draw_portal()
		return
	if _portal_texture() != null and t < total + TRANS_CLOSE:   # rèm đóng lại
		_draw_blinds((t - total) / TRANS_CLOSE, dark)
		return
	draw_rect(Rect2(Vector2.ZERO, full_size), dark)   # rèm đã đóng kín, map mới chưa nướng xong
	var msg := "Đang tải bản đồ..."
	var tw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((view_size.x - tw) * 0.5, view_size.y * 0.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.85))

func _bake_update() -> void:
	if not bake_on or map_w <= 0 or not MapArt.ready() or dbg_off.has("ground"):
		if _bake != null and _bake.sig != "":
			_bake.clear()
		if _bake_t != null:
			_bake_t.clear()
		_loaded_map_sig = ""
		_bake_pending = ""
		return
	var sg := _bake_sig()
	if sg == _bake_failed_sig:
		return   # lần nướng này đã quá hạn: vẽ kiểu cũ cho tới khi dữ liệu/zoom đổi
	if _bake != null and _bake.sig == sg:
		if _bake.done and _bake_t.done:
			if _loaded_map_sig != _bake_map_sig():
				bake_info = "map %dx%d, %d khối, nướng %d ms" % [map_w, map_h, _bake_chunks, Time.get_ticks_msec() - _bake_t0]
			_loaded_map_sig = _bake_map_sig()
		else:
			_bake_frames += 1
			if _bake_frames > BAKE_TIMEOUT_FRAMES:   # nướng không xong: mở khóa thao tác, vẽ kiểu cũ (không kẹt màn hình tải)
				_bake.clear()
				_bake_t.clear()
				_bake_failed_sig = sg
				_loaded_map_sig = _bake_map_sig()
				bake_info = "nướng quá lâu: vẽ kiểu cũ"
		return
	if sg != _bake_pending:
		# dữ liệu map vừa đổi: bỏ ngay ảnh cũ (không bao giờ trộn hình map cũ/mới), chờ vài khung cho dữ liệu ổn định rồi mới nướng
		_bake_pending = sg
		_bake_wait = 4
		_bake_skip = false
		_bake_frames = 0
		if _bake != null:
			_bake.clear()
		if _bake_t != null:
			_bake_t.clear()
		if _bake_map_sig() != _loaded_map_sig:
			_loaded_map_sig = ""
		return
	_bake_wait -= 1
	if _bake_wait > 0:
		return
	var tiles := Rect2i(-BAKE_MARGIN, -BAKE_MARGIN, map_w + BAKE_MARGIN * 2, map_h + BAKE_MARGIN * 2)
	var chunks := int(ceil(float(tiles.size.x) / MapBake.CH + 1)) * int(ceil(float(tiles.size.y) / MapBake.CH + 1))
	var px := int(ceil(MapBake.CH * float(TILE) * _bake_zoom()))
	_bake_skip = chunks > BAKE_MAX_CHUNKS or chunks * px * px > BAKE_MAX_PIXELS
	_bake_chunks = chunks
	_bake_t0 = Time.get_ticks_msec()
	if _bake_skip:
		bake_info = "map %dx%d, %d khối: QUÁ LỚN, không nướng" % [map_w, map_h, chunks]
		return
	if _bake == null:
		_bake = MapBake.new()
		add_child(_bake)
		_bake_t = MapBake.new()
		add_child(_bake_t)
	var flt := Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_bake.begin(sg, tiles, Callable(self, "_bake_paint"), float(TILE), _bake_zoom(), flt)
	_bake_t.begin(sg, tiles, Callable(self, "_bake_paint_trees"), float(TILE), _bake_zoom(), flt, Callable(self, "_bake_tree_need"))

## Khối có cây (kể cả cây ở khối lân cận có tán tràn sang) thì mới tạo ảnh.
func _bake_tree_need(rect: Rect2i) -> bool:
	if gfx_off.has("trees"):
		return false
	for d in decor:
		if str(d["k"]) != "tree":
			continue
		var cx := int(d["x"])
		var cy := int(d["y"])
		if cx >= rect.position.x - DEC_MARGIN_X and cx < rect.end.x + DEC_MARGIN_X and cy >= rect.position.y - DEC_MARGIN_TOP and cy < rect.end.y + DEC_MARGIN_BOT:
			return true
	return false

func _bake_paint_trees(ci: CanvasItem, rect: Rect2i) -> void:
	var org := -Vector2(rect.position) * float(TILE)
	var dmul := _deco_mul()
	for d in decor:
		if str(d["k"]) != "tree":
			continue
		var cx := int(d["x"])
		var cy := int(d["y"])
		if cx < rect.position.x - DEC_MARGIN_X or cx >= rect.end.x + DEC_MARGIN_X or cy < rect.position.y - DEC_MARGIN_TOP or cy >= rect.end.y + DEC_MARGIN_BOT:
			continue
		_draw_deco(str(d["f"]), org + Vector2(cx, cy) * float(TILE), Color.WHITE, 1.0, dmul, ci)

## Vẽ các ô thuộc khối `rect` lên `ci` (ô (x,y) nằm ở ((x-rect.x)*TILE, (y-rect.y)*TILE)).
func _bake_paint(ci: CanvasItem, rect: Rect2i) -> void:
	var org := -Vector2(rect.position) * float(TILE)
	var vr := Rect2i(rect.position - Vector2i(1, 1), rect.size + Vector2i(2, 2))
	var th := MapArt.theme_def(map_theme)
	MapArt.draw_ground(ci, vr, org, float(TILE), map_w, map_h, wall_set, th, 0.0)
	MapArtPC.draw_paths(ci, decor, org, float(TILE), vr)
	if not gfx_off.has("props"):
		_bake_props(ci, rect, org, th)
	if show_obst:
		_bake_obstacles(ci, rect, org)

## Viền cam quanh các cụm ô vật cản (chỉ vẽ cạnh giữa ô chặn và ô thông), để vẫn thấy địa hình khi tắt cây/props.
func _bake_obstacles(ci: CanvasItem, rect: Rect2i, org: Vector2) -> void:
	var col := Color(1.0, 0.55, 0.1, 0.9)
	var T := float(TILE)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if x < 0 or y < 0 or x >= map_w or y >= map_h or not wall_set.has(Vector2i(x, y)):
				continue
			var p := org + Vector2(x, y) * T
			if x > 0 and not wall_set.has(Vector2i(x - 1, y)):
				ci.draw_line(p, p + Vector2(0, T), col, 2.0)
			if x < map_w - 1 and not wall_set.has(Vector2i(x + 1, y)):
				ci.draw_line(p + Vector2(T, 0), p + Vector2(T, T), col, 2.0)
			if y > 0 and not wall_set.has(Vector2i(x, y - 1)):
				ci.draw_line(p, p + Vector2(T, 0), col, 2.0)
			if y < map_h - 1 and not wall_set.has(Vector2i(x, y + 1)):
				ci.draw_line(p + Vector2(0, T), p + Vector2(T, T), col, 2.0)

func _bake_props(ci: CanvasItem, rect: Rect2i, org: Vector2, th: Dictionary) -> void:
	var tint: Color = th["prop_tint"]
	var dmul := _deco_mul()
	for d in decor:
		if str(d["k"]) != "prop":
			continue
		var cx := int(d["x"])
		var cy := int(d["y"])
		if cx < rect.position.x - DEC_MARGIN_X or cx >= rect.end.x + DEC_MARGIN_X or cy < rect.position.y - DEC_MARGIN_TOP or cy >= rect.end.y + DEC_MARGIN_BOT:
			continue
		_draw_deco(str(d["f"]), org + Vector2(cx, cy) * float(TILE), tint, 1.0, dmul, ci)

func _draw_ground_baked() -> void:
	var vr := _visible_tiles()
	var base := tile_to_screen(Vector2i.ZERO)
	_bake.draw_visible(self, base, vr)
	# Phần màn hình nằm ngoài vùng đã nướng (quá lề map) là vùng "hư không": KHÔNG vẽ gì thêm (chỉ có màu nền) -> rìa map không còn tốn FPS.

func _draw_ground(c: Vector2) -> void:
	if not MapArt.ready():   # chưa có asset -> nền màu phẳng như cũ
		draw_rect(Rect2(Vector2.ZERO, full_size), bg)
		for wc in walls:
			if _on_screen(tile_to_screen(wc)):
				draw_rect(Rect2(tile_to_screen(wc), Vector2(TILE, TILE)), Color(0.32, 0.32, 0.37))
		return
	# nền / tường / ngoài map theo theme (MapArt.draw_ground; base = góc trái-trên ô (0,0) trên màn hình)
	MapArt.draw_ground(self, _visible_tiles(), tile_to_screen(Vector2i.ZERO), float(TILE), map_w, map_h,
		wall_set, MapArt.theme_def(map_theme), anim)
	MapArtPC.draw_paths(self, decor, tile_to_screen(Vector2i.ZERO), float(TILE), _visible_tiles())   # đường lát do MapEditor vẽ (decor k="path")

## >>> CHỈNH ĐỘ TO DECOR (cây / props) Ở ĐÂY: 1.0 = như cũ; 1.3 = to hơn 30%. Map dungeon (dgr_*) giữ 1.0 vì decor đã to sẵn.
const DECO_MUL := 1.3


func _deco_mul() -> float:
	return 1.0 if map_id.begins_with("dgr_") else DECO_MUL


## Vẽ sprite decor phóng `mul` lần quanh gốc (điểm chạm đất). mul = 1.0 -> MapArt.draw_sprite như cũ.
## Tự vẽ ở đây (chỉ dùng MapArt.tex / meta có sẵn) nên KHÔNG phụ thuộc phiên bản MapArt.gd.
func _draw_deco(key: String, pos: Vector2, tint: Color, sy: float, mul: float, ci: CanvasItem = null) -> void:
	var cv: CanvasItem = ci if ci != null else self
	if is_equal_approx(mul, 1.0):
		MapArt.draw_sprite(cv, key, pos, float(TILE), tint, sy)
		return
	var t := MapArt.tex(key)
	if t == null:
		return
	var m: Array = MapArt.meta(key)
	var sz := Vector2(float(m[0]), float(m[1])) * MapArt.SCALE * mul
	var feet := Vector2(float(m[2]), float(m[3])) * MapArt.SCALE * mul
	sz.y *= sy
	feet.y *= sy
	var ground := pos + Vector2(float(TILE) / 2.0, float(TILE) - 1.0)
	if MapArt._casts_shadow(MapKeys.canon(key)):   # bóng đổ mềm dưới gốc (giống MapArt.draw_sprite)
		var sh := MapArt.tex("pixelcrawler/misc/shadow")
		if sh != null:
			var sw := clampf(sz.x * 0.8, 16.0, 120.0)
			var shs := Vector2(sw, sw * 0.3)
			cv.draw_texture_rect(sh, Rect2(ground - Vector2(shs.x * 0.5, shs.y * 0.65), shs), false, Color(1, 1, 1, tint.a))
	cv.draw_texture_rect(t, Rect2(ground - feet, sz), false, tint)


## ── Chia khối decor (tối ưu web): mỗi khung chỉ duyệt props/cây nằm gần khung nhìn thay vì cả map ──
const DEC_CHUNK := 8
const DEC_MARGIN_X := 3      # dư hai bên (ô) cho sprite rộng
const DEC_MARGIN_TOP := 2
const DEC_MARGIN_BOT := 10   # cây/props vẽ LÊN TRÊN gốc -> gốc nằm dưới màn hình vẫn có thể lộ tán
var _dec_sig := ""
var _dec_ch := {"prop": {}, "tree": {}}   # loại -> {Vector2i khối -> Array[int] chỉ số decor (tăng dần)}
var _dec_vis := {"prop": [], "tree": []}
var _dec_vis_key := Rect2i()

func _dec_build() -> void:
	_dec_sig = "%s|%d" % [map_id, decor.size()]
	_dec_ch = {"prop": {}, "tree": {}}
	_dec_vis_key = Rect2i()
	for i in decor.size():
		var d: Dictionary = decor[i]
		var k: String = d["k"]
		if not _dec_ch.has(k):
			continue
		var ck := Vector2i(int(d["x"]) >> 3, int(d["y"]) >> 3)
		var m: Dictionary = _dec_ch[k]
		if not m.has(ck):
			m[ck] = []
		m[ck].append(i)

## Danh sách chỉ số decor loại `kind` trong khung nhìn (đã sắp tăng dần = giữ đúng thứ tự vẽ cũ). Cache theo khối đang thấy.
func _dec_visible(kind: String) -> Array:
	if _dec_sig != "%s|%d" % [map_id, decor.size()]:
		_dec_build()
	var vr := _visible_tiles()
	var c0 := Vector2i((vr.position.x - DEC_MARGIN_X) >> 3, (vr.position.y - DEC_MARGIN_TOP) >> 3)
	var c1 := Vector2i((vr.end.x + DEC_MARGIN_X) >> 3, (vr.end.y + DEC_MARGIN_BOT) >> 3)
	var key := Rect2i(c0, c1 - c0)
	if key != _dec_vis_key:
		_dec_vis_key = key
		for kd in ["prop", "tree"]:
			var out: Array = []
			var m: Dictionary = _dec_ch[kd]
			for cy in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var lst = m.get(Vector2i(cx, cy))
					if lst != null:
						out.append_array(lst)
			out.sort()
			_dec_vis[kd] = out
	return _dec_vis[kind]


func _draw_props() -> void:
	if not MapArt.ready():
		return
	var tint: Color = MapArt.theme_def(map_theme)["prop_tint"]
	var dmul := _deco_mul()
	for i in _dec_visible("prop"):
		var d: Dictionary = decor[i]
		var pos := tile_to_screen(Vector2i(int(d["x"]), int(d["y"])))
		if not _on_screen(pos):
			continue
		_draw_deco(str(d["f"]), pos, tint, 1.0, dmul)

## Cây vẽ SAU quái, TRƯỚC hero. Có thực thể nào (hero hay quái) đứng trong vùng tán (rộng theo sprite, cao ~80% sprite phía trên gốc)
## thì cây mờ dần xuống TREE_FADE_ALPHA, rời đi thì rõ lại.
func _draw_trees() -> void:
	if not MapArt.ready():
		return
	var occupied := {}
	var dmul := _deco_mul()
	for pid in tiles:
		occupied[tiles[pid]] = true
	for i in _dec_visible("tree"):
		var d: Dictionary = decor[i]
		var key := str(d["f"])
		var m: Array = MapArt.meta(key)
		var cell := Vector2i(int(d["x"]), int(d["y"]))
		var pos := tile_to_screen(cell)
		var sprite_h: float = float(m[1]) * MapArt.SCALE * dmul
		if not _on_screen(pos - Vector2(0, sprite_h)):
			continue
		var half_w := maxi(1, int(ceil(float(m[0]) * MapArt.SCALE * dmul / TILE / 2.0 - 0.01)))   # nửa bề ngang tán (ô)
		var up := clampi(int(ceil(sprite_h * 0.8 / TILE)), 2, 4)                            # chiều cao tán (ô)
		var under := false
		for oy in range(-up, 1):
			for ox in range(-half_w, half_w + 1):
				if occupied.has(cell + Vector2i(ox, oy)):
					under = true
		var a: float = tree_alpha.get(i, 1.0)
		a = move_toward(a, TREE_FADE_ALPHA if under else 1.0, _dt * 5.0)
		tree_alpha[i] = a
		var sway := 1.0 + 0.012 * sin(anim * 1.3 + float(d["ph"]))   # lắc nhẹ (co giãn dọc ~1%) vì sprite cây mới là ảnh tĩnh
		_draw_deco(key, pos, Color(1, 1, 1, a), sway, dmul)
