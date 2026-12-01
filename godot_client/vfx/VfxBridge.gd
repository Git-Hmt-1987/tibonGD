class_name VfxBridge
extends Node
## CẦU NỐI giao thức server -> hiệu ứng vfx_kit. Đây là chỗ DUY NHẤT biết cả gói tin của server lẫn WorldView.
## Main.gd chỉ gọi vài hàm on_* bên dưới (các dòng đánh dấu `# [VFX]`); logic nằm hết ở đây.
##
## Cách hoạt động
##  - Tạo 1 lớp `VfxLayer` (Node2D) làm con của WorldView. Mỗi khung hình lớp này được đặt vị trí/scale để khớp phép
##    biến đổi trong WorldView._draw (camera bám hero + zoom). Hiệu ứng nằm trong lớp này nên TỰ cuộn và zoom theo thế giới.
##  - Tọa độ trong lớp = "px thiết kế" của vfx_kit: 1 ô = CELL (64) px, tâm ô (x,y) = Vector2(x,y) * CELL.
##  - Thứ tự ưu tiên hiển thị: PNG skin (assets/fx, FxLib) > vfx_kit (file này) > khối màu tạm cũ của WorldView.
##    Có PNG skin cho spell/đạn/hit nào thì cầu nối tự nhường cho skin đó.
##
## Gói tin xử lý (xem PROTOCOL.md):
##  - effect{kind:hit, from}  -> on_hit: hiệu ứng đánh thường (trúng đòn). Hoãn DEFER_S giây để biết có phải đòn của spell không.
##  - fx{me, ani, tiles}      -> on_fx: 1 ô = spell ĐƠN MỤC TIÊU (đạn/tia + nổ); nhiều ô = spell VÙNG (AOE): hiệu ứng nhẹ trên từng ô,
##                               lan dần ra (sóng/chùm tia/vòng quanh người) hoặc nổ từ tâm (quả cầu, rune). 0 ô (tự buff): trả false.
##  - area_fx{effect, tiles}  -> on_area_fx: vùng của chiêu quái / rune (chỉ khi hằng nằm trong VfxMap.ME_KIND); luôn loại trùng với on_hit.
##  - creature_dead           -> on_creature_dead: quái chết bốc hơi.
## Pack VFX 2: heal/buff bản thân (on_fx -> _self_fx), icon trạng thái (on_status), field (on_field), lên cấp (on_level_up), vòng rune lúc cast.
## + đạn wand/rod (on_wand_shot), cổng (on_gates). Chưa làm: đạn của chiêu quái (shoot_fx), mana shield, đồng vàng, hòm rơi, triệu hồi.

const CELL := 64.0                 # px thiết kế mỗi ô của vfx_kit
const DEFER_S := 0.06              # chờ trước khi vẽ hiệu ứng đánh thường (để spell kịp "nhận" đòn đó)
const IMPACT_DEDUPE_S := 1.0       # bỏ hiệu ứng trúng thứ 2 trên cùng ô trong khoảng này (rune gửi 2 gói fx)
const Manager := preload("res://vfx_kit/vfx_manager.gd")
const VfxDefs := preload("res://vfx_kit/vfx_defs.gd")
const BALL_MARGIN := 1.0           # vùng là "quả cầu rơi xa người cast" khi tâm vùng cách người cast > bán kính vùng + chừng này ô
const SELF_FX_PREFIX := "ho_"      # tiền tố id VFX được phép vẽ tại người cast khi gói fx không có ô (hồi máu / buff)
const RUNE_MIN_MS := 1500          # chỉ spell cast lâu (>= chừng này ms) mới có vòng rune dưới chân
const RUNE_KIND := {"fire": "ar_rune_circle_fire", "ice": "ar_rune_circle_ice", "earth": "ar_rune_circle_earth",
	"holy": "ar_rune_circle_holy", "physical": "ar_rune_circle_physical", "energy": "ar_rune_circle", "death": "ar_rune_circle"}
## Trạng thái (server gửi gói status_fx): điều kiện -> [kind sheet, độ lệch so với tâm ô (px thiết kế; đầu = -34, thân = 0)]
const STATUS_KIND := {
	"bleeding": ["st_bleeding", Vector2(0, -4)], "drunk": ["st_confused", Vector2(0, -36)], "paralyze": ["st_slowed", Vector2(0, -36)],
	"feared": ["st_stunned", Vector2(0, -36)], "rooted": ["st_stunned", Vector2(0, -36)],
}
## Field trên đất (gói field/fields/field_rm): loại field -> [kind, chu kỳ phát lại (giây; 0 = kind tự lặp)]
const FIELD_KIND := {"fire": ["na_quake", 3.0], "energy": ["li_thunderclap", 1.8], "poison": ["na_toxic_puddle", 0.0]}
const PORTAL_SCALE := 2.0          # phóng cổng ar_portal (1.0 = cỡ gốc, nhỏ hơn người chơi); cổng dungeon giữa map do WorldView vẽ (GateRift) nên bỏ qua ở đây
const PORTAL_ON := true            # vẽ ar_portal lặp trên mỗi ô cổng warp (tắt = WorldView vẽ ô xanh như cũ)
const WAND_SHOT := {"fire": "pj_plasma_shot_fire", "ice": "pj_plasma_shot_ice", "energy": "pj_plasma_shot_energy",
	"earth": "pj_plasma_shot_earth", "death": "pj_plasma_shot_death", "holy": "pj_plasma_shot_holy", "physical": "pj_plasma_shot_physical"}
const AREA_CENTER_MAX_CELLS := 9   # area_fx của quái: chỉ vẽ hiệu ứng tâm lớn khi vùng nhỏ hơn chừng này ô

var world: WorldView
var layer: Node2D                  # lớp hiệu ứng (con của world)
var fx: Node                       # vfx_manager
var enabled := true                # tắt = mọi hàm on_* không làm gì (Main quay về hiệu ứng cũ)

var _pending := {}                 # "src>dst" -> {src, dst, cell, pos, dir, kind}: đòn đánh thường đang chờ vẽ
const SPAWN_KIND := "sp_summon_burst"   # hiệu ứng quái xuất hiện (vfx_defs.gd KINDS)
const SPAWN_QUIET_S := 2.5          # sau khi vào map / đổi map: bỏ qua loạt gói spawn ban đầu (quái có sẵn)
const SPAWN_COOLDOWN_S := 30.0      # cùng 1 quái: không phát lại trong khoảng này (đi ra/vào tầm nhìn)
var _spawn_quiet_until := 0.0
var _spawn_last := {}              # id quái -> giây phát gần nhất
var _recent_impact := {}           # Vector2i -> giây: ô vừa có hiệu ứng trúng
var _status := {}                  # id -> {kind: {"sp": AnimatedSprite2D, "off": Vector2}}: icon trạng thái đang bám thực thể
var _gates: Array = []             # node cổng (ar_portal)
var _origin_at := {}               # "kind@vị trí" -> giây: lần cuối chạy lớp origin (chống chạy 2 lần)
var _fields := {}                  # Vector2i -> Node2D: hiệu ứng field đang có trên đất
var _casts := {}                   # id người cast -> Array[VfxCast]: thanh cast + vòng tích lực + ô cảnh báo đang chạy


func _init(w: WorldView = null) -> void:
	world = w


func _ready() -> void:
	if world == null:
		return
	layer = Node2D.new()
	layer.name = "VfxLayer"
	world.add_child(layer)
	fx = Manager.new()
	add_child(fx)
	world.skip_field_blocks = true   # field có hiệu ứng vfx_kit: WorldView bỏ khối màu tạm
	world.skip_gate_overlay = PORTAL_ON
	_sync_layer()


func _process(_dt: float) -> void:
	_sync_layer()
	_follow_status()


## Khớp lớp hiệu ứng với phép biến đổi của WorldView._draw: zoom quanh center(), camera = anchor + cam_off.
func _sync_layer() -> void:
	if world == null or layer == null:
		return
	var z := world.zoom
	layer.scale = Vector2.ONE * (WorldView.TILE / CELL) * z
	layer.position = world.center() - z * (Vector2(world.anchor) + world.cam_off) * WorldView.TILE


# ====================================================================== API cho Main.gd

## effect{kind:hit}: đòn đánh thường (hoặc đòn của quái). Main chỉ gọi khi có `from` hợp lệ (cùng điều kiện với world.swing).
## dmg <= 0 (trượt / bị chặn hết) -> không có hiệu ứng trúng.
func on_hit(target_id: String, src_id: String, dmg: int, elem := "") -> void:
	if not _ok():
		return
	if dmg > 0 and elem == "" and not FxLib.for_hit("hit").is_empty():
		return   # đã có PNG skin assets/fx/hit/hit.png -> Main._hit_fx lo
	if not world.tiles.has(target_id) or not world.tiles.has(src_id):
		return
	var cell: Vector2i = world.tiles[target_id]
	var dirv := Vector2(cell - Vector2i(world.tiles[src_id]))
	var key := src_id + ">" + target_id
	# trượt / bị chặn hết (dmg <= 0) -> khói; trúng -> theo thuộc tính vũ khí (hoặc va chạm trắng nếu vũ khí thường)
	var kind: String = VfxMap.BASIC_MISS_KIND if dmg <= 0 else VfxMap.basic_kind(
		str(world.kinds.get(src_id, "")), int(world.vocations.get(src_id, 0)), elem)
	_pending[key] = {
		"src": src_id, "dst": target_id, "cell": cell, "pos": _pos_of(target_id), "dir": dirv.normalized(),
		"kind": kind,
	}
	get_tree().create_timer(DEFER_S).timeout.connect(_flush_hit.bind(key))


## fx{id,from,me?,ani?,tiles?}: spell/rune của `id`. element/spell chỉ có khi là spell do CHÍNH MÌNH vừa cast.
## Trả true = đã vẽ (Main bỏ qua world.add_fx); false = không xử lý (Main vẽ như cũ: skin hoặc khối màu).
func on_fx(msg: Dictionary, element := "", spell := "") -> bool:
	if not _ok():
		return false
	var caster := str(msg.get("id", ""))
	if spell == "":
		spell = str(msg.get("spell", ""))   # server gửi kèm id spell trong gói fx -> đúng cho cả spell của người khác và spell cast lâu
	var cells := _cells(msg.get("tiles", []))
	_consume_pending(caster, cells)   # đòn này là của spell, không vẽ thêm hiệu ứng đánh thường
	if cells.is_empty():
		return _self_fx(caster, spell)   # không có ô: hồi máu / buff bản thân -> hiệu ứng tại người cast nếu spell đã chọn VFX (spell_vfx.tsv)
	var ani := str(msg.get("ani", ""))
	var me := str(msg.get("me", ""))
	if not FxLib.for_cell(me, spell, element).is_empty() or not FxLib.for_shot(ani, spell, element).is_empty():
		return false                  # đã có PNG skin cho spell này
	var kind := VfxMap.kind_for(spell, element, ani, me)
	if kind == "":
		return false
	if VfxMap.has_spell_kind(spell):
		if not VfxDefs.KINDS.has(kind) and not VfxDefs.AREAS.has(kind):
			push_warning("VFX: spell '%s' trỏ tới id '%s' không có trong vfx_kit/vfx_defs.gd (KINDS/AREAS); dùng hiệu ứng cũ" % [spell, kind])
			return false
	else:   # spell chưa chọn đích danh: đổi sang hiệu ứng đã chọn (đơn / vùng)
		kind = VfxMap.remap_spell_kind(kind, cells.size() > 1)
	if cells.size() > 1:
		var from_a := _caster_pos(caster, msg)
		if _area(kind, from_a, cells, ani):
			return true
		if VfxDefs.KINDS.has(kind):
			# id này chỉ có công thức spell ĐƠN (chưa có AREAS): đặt MỘT hiệu ứng tại tâm vùng, hướng từ người cast
			var cen := _centroid(cells) * CELL
			for c in cells:
				_mark_impact(c, 0.0)
			fx.impact_at(kind, cen, {"parent": layer, "dir": (cen - from_a).normalized()})
			return true
		return false
	var cell: Vector2i = cells[0]
	var tpos := cell_pos(cell)
	var from_pos := _caster_pos(caster, msg)
	if ani == "":
		# chỉ có hiệu ứng ô (vd rune gửi `me` ở gói thứ 2 sau gói đạn): bỏ nếu vừa có hiệu ứng trúng ở ô này
		if _now() - float(_recent_impact.get(cell, -99.0)) < IMPACT_DEDUPE_S:
			return true
		_mark_impact(cell, 0.0)
		fx.impact_at(kind, tpos, {"parent": layer, "dir": (tpos - from_pos).normalized()})
		return true
	var target: Variant = tpos
	var tid := _creature_at(cell)
	if tid != "":
		target = _follow.bind(tid, tpos)   # đạn bám theo quái đang di chuyển
	_mark_impact(cell, 0.4)
	fx.cast_single(kind, from_pos, target, {"parent": layer})
	return true


## Hồi máu / buff bản thân: gói fx không có ô. Chỉ vẽ khi spell được chọn đích danh trong spell_vfx.tsv (id nằm trong KINDS).
func _self_fx(caster: String, spell: String) -> bool:
	if spell == "" or not VfxMap.has_spell_kind(spell) or not world.tiles.has(caster):
		return false
	var kind := VfxMap.spell_kind(spell)
	# chỉ hồi máu / buff (kind ho_*): spell tấn công có gói fx không ô ở chỗ người cast sẽ KHÔNG bị vẽ hiệu ứng trúng lên người cast
	if not kind.begins_with(SELF_FX_PREFIX):
		return false   # spell tấn công (ml_*, mv_*, fi_*...): bỏ qua êm, không phải lỗi
	if not VfxDefs.KINDS.has(kind):
		push_warning("VFX: spell '%s' trỏ tới id '%s' không có trong vfx_defs.gd KINDS" % [spell, kind])
		return false
	fx.impact_at(kind, _pos_of(caster), {"parent": layer})
	return true


## status_fx{id,t:[bleeding|drunk|paralyze|feared|rooted]}: bật/tắt icon trạng thái bám trên thực thể.
func on_status(id: String, types: Array) -> void:
	if not _ok():
		return
	var want := {}
	if world.tiles.has(id) and not bool(world.invisible.get(id, false)):
		for t in types:
			if STATUS_KIND.has(str(t)):
				want[str(STATUS_KIND[str(t)][0])] = STATUS_KIND[str(t)][1]
	var cur: Dictionary = _status.get(id, {})
	for k in cur.keys():
		if not want.has(k):
			fx.stop_loop(cur[k]["sp"])
			cur.erase(k)
	for k in want:
		if cur.has(k):
			continue
		var sp: AnimatedSprite2D = fx.start_loop(k, layer, _pos_of(id) + want[k])
		if sp != null:
			cur[k] = {"sp": sp, "off": want[k]}
	if cur.is_empty():
		_status.erase(id)
	else:
		_status[id] = cur


func _follow_status() -> void:
	if _status.is_empty() or world == null:
		return
	for id in _status.keys():
		if not world.tiles.has(id):
			_forget_status(str(id))
			continue
		for k in _status[id]:
			var e: Dictionary = _status[id][k]
			if is_instance_valid(e["sp"]):
				(e["sp"] as Node2D).position = _pos_of(str(id)) + (e["off"] as Vector2)


func _forget_status(id: String) -> void:
	for k in _status.get(id, {}):
		fx.stop_loop(_status[id][k]["sp"], 0.1)
	_status.erase(id)


## Thực thể rời map / bị xóa: dọn icon trạng thái của nó (Main gọi khi leave).
func forget(id: String) -> void:
	if _ok():
		_forget_status(id)


## Đòn đánh thường của wand/rod (Sorcerer, Druid): đạn plasma theo loại sát thương (gói effect.dtype). Trả true = đã vẽ
## (Main bỏ world.basic_shot). Đạn tự nổ tại đích nên bỏ hiệu ứng trúng hoãn của on_hit.
func on_wand_shot(src_id: String, dst_id: String, dtype: String) -> bool:
	if not _ok() or not world.tiles.has(src_id) or not world.tiles.has(dst_id):
		return false
	var kind: String = WAND_SHOT.get(dtype, WAND_SHOT["physical"])
	if not VfxDefs.KINDS.has(kind):
		return false
	_pending.erase(src_id + ">" + dst_id)
	_mark_impact(world.tiles[dst_id], 0.4)
	fx.cast_single(kind, _pos_of(src_id), _follow.bind(dst_id, _pos_of(dst_id)), {"parent": layer, "unscaled": true})
	return true


## Cổng warp của map (gói map.gates [{x,y,to}]): ar_portal lặp trên từng ô. Gọi SAU clear().
func on_gates(gates: Array) -> void:
	_gates.clear()
	if not _ok() or not PORTAL_ON or not VfxDefs.KINDS.has("ar_portal") or GateSprite.available():   # có sprite cổng thì WorldView tự vẽ
		return
	for g in gates:
		if g is Dictionary and not world.is_rift(Vector2i(int(g.get("x", 0)), int(g.get("y", 0)))):
			var holder := Node2D.new()
			holder.position = cell_pos(Vector2i(int(g.get("x", 0)), int(g.get("y", 0))))
			holder.z_index = -1
			layer.add_child(holder)
			fx.start_loop("ar_portal", holder, Vector2.ZERO, {"scale": PORTAL_SCALE})
			_gates.append(holder)


## Lên cấp: hiệu ứng tại chân nhân vật.
func on_level_up(id: String) -> void:
	if _ok() and world.tiles.has(id) and VfxDefs.KINDS.has("ui_level_up"):
		fx.impact_at("ui_level_up", _pos_of(id), {"parent": layer, "unscaled": true})


## field trên đất (gói `field` / `fields` / `field_rm`). Field lặp sẵn thì start_loop; clip 1 lần thì phát lại theo chu kỳ.
func on_field(x: int, y: int, kind: String) -> void:
	if not _ok():
		return
	var cell := Vector2i(x, y)
	on_field_rm(x, y)
	if FieldFx.has(kind):
		return          # fire / energy / poison đã có sprite riêng (WorldView vẽ bằng FieldFx): không chồng hiệu ứng vfx_kit lên
	if not FIELD_KIND.has(kind) or not VfxDefs.KINDS.has(str(FIELD_KIND[kind][0])):
		return
	var k: String = FIELD_KIND[kind][0]
	var every: float = FIELD_KIND[kind][1]
	var holder := Node2D.new()
	holder.position = cell_pos(cell)
	layer.add_child(holder)
	_fields[cell] = holder
	if every <= 0.0:
		fx.start_loop(k, holder, Vector2.ZERO)
		return
	var tm := Timer.new()
	holder.add_child(tm)
	tm.timeout.connect(_field_tick.bind(k, holder))
	tm.start(every)
	_field_tick(k, holder)


func _field_tick(k: String, holder: Node2D) -> void:
	if _ok() and is_instance_valid(holder):
		fx.impact_at(k, holder.position, {"parent": layer, "unscaled": true})


func on_field_rm(x: int, y: int) -> void:
	var cell := Vector2i(x, y)
	if _fields.has(cell):
		if is_instance_valid(_fields[cell]):
			_fields[cell].queue_free()
		_fields.erase(cell)


## area_fx{effect,tiles}: hiệu ứng vùng của chiêu quái / rune. Luôn loại đòn đánh thường trùng vùng.
## Trả true = đã vẽ (Main bỏ qua world.add_area_fx); false = Main vẽ khối màu / PNG skin như cũ.
## Chỉ vẽ khi hằng nằm trong VfxMap.ME_KIND (hằng buff/hồi máu/teleport vẫn do Main vẽ).
func on_area_fx(msg: Dictionary) -> bool:
	if not _ok():
		return false
	var cells := _cells(msg.get("tiles", []))
	_consume_pending("", cells)
	if cells.is_empty():
		return false
	var me := str(msg.get("effect", ""))
	if not FxLib.for_cell(me, "", "").is_empty():
		return false                  # đã có PNG skin
	var kind := VfxMap.kind_for_me(me)
	if kind == "":
		return false
	kind = VfxMap.remap_spell_kind(kind, cells.size() > 1)
	if cells.size() == 1:
		var c: Vector2i = cells[0]
		if _now() - float(_recent_impact.get(c, -99.0)) >= IMPACT_DEDUPE_S:
			_mark_impact(c, 0.0)
			fx.impact_at(kind, cell_pos(c), {"parent": layer})
		return true
	# không biết người cast: coi như nổ từ tâm vùng (vùng lớn thì bỏ hiệu ứng tâm cho nhẹ)
	var cen := _centroid(cells)
	return _area(kind, cen * CELL, cells, "", true, cells.size() > AREA_CENTER_MAX_CELLS)


## cast_start{id,spell,ms,el,from,tiles}: người chơi bắt đầu cast spell có thời gian cast. Vẽ vòng tích lực + thanh tiến độ trên người cast
## và (nếu có) ô cảnh báo vùng. Hiệu ứng spell thật phát khi nhận gói fx lúc cast xong.
func on_cast_start(msg: Dictionary) -> void:
	if not _ok():
		return
	var id := str(msg.get("id", ""))
	if not world.tiles.has(id):
		return
	_end_cast(id, false)
	var ms := int(msg.get("ms", 1000))
	var col := VfxCast.color_for(str(msg.get("el", "")))
	var nodes: Array = []
	var cells := _cells(msg.get("tiles", []))
	if cells.size() > 1:
		var area := VfxCast.new()
		var centers: Array = []
		for c in cells:
			centers.append(cell_pos(c))
		area.setup("tiles", id, ms, col, self, centers)
		layer.add_child(area)
		nodes.append(area)
	var who := VfxCast.new()
	who.setup("caster", id, ms, col, self, [])
	layer.add_child(who)
	who.position = _pos_of(id)
	nodes.append(who)
	# vòng rune dưới chân (pack VFX 2): lặp suốt thời gian cast, là con của `who` nên tự bám người cast và biến mất khi cast xong / hủy
	if ms >= RUNE_MIN_MS:
		var rk: String = RUNE_KIND.get(str(msg.get("el", "")), "ar_rune_circle")
		if VfxDefs.KINDS.has(rk) and fx.start_loop(rk, who, Vector2.ZERO, {"scale": VfxDefs.SIZE_MUL}) != null:
			who.has_rune = true
	_casts[id] = nodes


## cast_end{id,spell,ok,why?}: cast xong (ok) hoặc bị hủy.
func on_cast_end(msg: Dictionary) -> void:
	if not _ok():
		return
	_end_cast(str(msg.get("id", "")), bool(msg.get("ok", false)))


## Vị trí hiện tại của người cast (VfxCast gọi mỗi khung hình).
func caster_pos(id: String, fallback: Vector2) -> Vector2:
	return _pos_of(id) if world != null and world.tiles.has(id) else fallback


func _end_cast(id: String, ok: bool) -> void:
	if not _casts.has(id):
		return
	for n in _casts[id]:
		if is_instance_valid(n):
			n.finish(ok)
	_casts.erase(id)


## Quái MỚI xuất hiện trên map (gói spawn kind=creature, gọi SAU Main._place): vòng ma thuật + nổ tại ô của nó.
## Bỏ qua: loạt spawn lúc vừa vào/đổi map, quái tàng hình, quái vừa phát hiệu ứng (SPAWN_COOLDOWN_S).
func on_creature_spawn(pid: String) -> void:
	if not _ok() or not VfxDefs.KINDS.has(SPAWN_KIND):
		return
	var now := _now()
	if now < _spawn_quiet_until:
		return
	if str(world.kinds.get(pid, "")) != "creature" or not world.tiles.has(pid):
		return
	if bool(world.invisible.get(pid, false)):
		return
	if now - float(_spawn_last.get(pid, -999.0)) < SPAWN_COOLDOWN_S:
		return
	_spawn_last[pid] = now
	if _spawn_last.size() > 400:
		_spawn_last.clear()
	fx.impact_at(SPAWN_KIND, _pos_of(pid), {"parent": layer})


## creature_dead (gọi TRƯỚC Main._remove, khi tiles/looks/hps còn nguyên): quái chết bốc hơi.
func on_creature_dead(pid: String) -> void:
	if not _ok():
		return
	if str(world.kinds.get(pid, "")) != "creature" or not world.tiles.has(pid):
		return
	if bool(world.invisible.get(pid, false)):
		return
	var ghost := _make_ghost(pid)
	if ghost == null:
		return
	layer.add_child(ghost)
	ghost.position = _pos_of(pid)
	fx.evaporate_ghost(ghost)


## Đổi map / đăng xuất: dọn hiệu ứng đang chạy.
func clear() -> void:
	_spawn_quiet_until = _now() + SPAWN_QUIET_S
	_pending.clear()
	_recent_impact.clear()
	_casts.clear()
	_status.clear()
	_origin_at.clear()
	_fields.clear()
	_gates.clear()
	if layer != null:
		for c in layer.get_children():
			c.queue_free()


## Dùng khi cần gọi tay (debug, hotbar sau này): bắn `kind` từ thực thể from_id tới to_id.
func play(kind: String, from_id: String, to_id: String) -> void:
	if not _ok() or not world.tiles.has(from_id) or not world.tiles.has(to_id):
		return
	fx.cast_single(kind, _pos_of(from_id), _follow.bind(to_id, _pos_of(to_id)), {"parent": layer})


# ====================================================================== nội bộ

func _ok() -> bool:
	return enabled and world != null and layer != null and fx != null


static func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Tâm hiển thị (đã gồm phần trượt mượt) của thực thể, tọa độ lớp hiệu ứng.
func _pos_of(id: String) -> Vector2:
	var cell: Vector2i = world.tiles.get(id, Vector2i.ZERO)
	return Vector2(world.vis.get(id, Vector2(cell))) * CELL


## Callable cho vfx_manager: vị trí hiện tại của thực thể `id` (đã chết/rời đi thì dùng `fallback`).
func _follow(id: String, fallback: Vector2) -> Vector2:
	if world.tiles.has(id):
		return _pos_of(id)
	return fallback


func _caster_pos(caster: String, msg: Dictionary) -> Vector2:
	if world.tiles.has(caster):
		return _pos_of(caster)
	var fr: Variant = msg.get("from", [])
	if fr is Array and fr.size() >= 2:
		return cell_pos(Vector2i(int(fr[0]), int(fr[1])))
	return Vector2.ZERO


func _creature_at(cell: Vector2i) -> String:
	for id in world.tiles:
		if world.tiles[id] == cell and str(world.kinds.get(id, "")) == "creature":
			return str(id)
	return ""


func _cells(tiles_in: Variant) -> Array:
	var out: Array = []
	if tiles_in is Array:
		for t in tiles_in:
			if t is Array and t.size() >= 2:
				out.append(Vector2i(int(t[0]), int(t[1])))
	return out


func _consume_pending(caster: String, cells: Array) -> void:
	if _pending.is_empty() or cells.is_empty():
		return
	for key in _pending.keys():
		var e: Dictionary = _pending[key]
		if (caster == "" or e["src"] == caster) and cells.has(e["cell"]):
			_pending.erase(key)


func _centroid(cells: Array) -> Vector2:
	var sum := Vector2.ZERO
	for c in cells:
		sum += Vector2(c)
	return sum / float(cells.size())


## Spell VÙNG (từ >= 2 ô). origin: điểm lan ra (người cast, tọa độ lớp). Trả true khi kiểu có công thức AREAS.
##  - Vùng nằm sát người cast (sóng, chùm tia, vòng quanh người): lan từ người cast ra ngoài ("wave").
##  - Vùng là quả cầu rơi xa người cast (rune, spell cầu): nổ lan từ tâm ("ball"); nếu gói có đạn thì đạn bay tới trước.
##  - Ô vừa có hiệu ứng (vd rune gửi đạn + nổ tâm ở gói trước) được bỏ qua để không chồng hai lần.
func _area(kind: String, origin: Vector2, cells: Array, ani: String, force_ball := false, skip_center := false) -> bool:
	if not VfxDefs.AREAS.has(kind):
		return false
	var now := _now()
	var positions: Array = []
	var skip: Array = []
	for c in cells:
		var cp := cell_pos(c)
		positions.append(cp)
		if now - float(_recent_impact.get(c, -99.0)) < IMPACT_DEDUPE_S:
			skip.append(cp)
	var cen := _centroid(cells)
	var radius := 0.0
	for c in cells:
		radius = maxf(radius, cen.distance_to(Vector2(c)))
	var ball := force_ball or cen.distance_to(origin / CELL) > radius + BALL_MARGIN
	var cen_cell := Vector2i(roundi(cen.x), roundi(cen.y))
	# spell nhiều vùng (vd Sweeping Takedown gửi 2 gói fx liền nhau): lớp "origin" quanh người cast chỉ chạy một lần
	var okey := "%s@%s" % [kind, origin]
	var skip_origin: bool = now - float(_origin_at.get(okey, -99.0)) < 0.3
	_origin_at[okey] = now
	var opts := {
		"parent": layer, "mode": "ball" if ball else "wave", "skip": skip, "skip_origin": skip_origin,
		"skip_center": skip_center or skip.has(cell_pos(cen_cell)),
	}
	for c in cells:
		_mark_impact(c, 0.0)
	if ball and ani != "":
		fx.cast_single(kind, origin, cen * CELL, {"parent": layer, "no_impact": true,
			"on_hit": _land_area.bind(kind, origin, positions, opts)})
	else:
		fx.cast_area(kind, origin, positions, opts)
	return true


func _land_area(kind: String, origin: Vector2, positions: Array, opts: Dictionary) -> void:
	if _ok():
		fx.cast_area(kind, origin, positions, opts)


func _flush_hit(key: String) -> void:
	if not _pending.has(key) or not _ok():
		return
	var e: Dictionary = _pending[key]
	_pending.erase(key)
	_mark_impact(e["cell"], 0.0)
	fx.impact_at(str(e["kind"]), e["pos"], {"parent": layer, "dir": e["dir"], "unscaled": true})   # đòn đánh thường: không nhân SIZE_MUL


func _mark_impact(cell: Vector2i, ahead_s: float) -> void:
	if _recent_impact.size() > 32:
		var now := _now()
		for k in _recent_impact.keys():
			if now - float(_recent_impact[k]) > 5.0:
				_recent_impact.erase(k)
	_recent_impact[cell] = _now() + ahead_s


## Dựng "bóng" cho quái chết. KHI CÓ SPRITE QUÁI THẬT: đổi hàm này để trả Sprite2D/AnimatedSprite2D (xem VfxGhost.gd).
func _make_ghost(pid: String) -> Node2D:
	var g := VfxGhost.new()
	g.setup(world.creature_look(pid))
	var nm := str(world.names.get(pid, ""))
	if CreepSprite.has(nm):
		g.creep = nm
		g.queue_redraw()
	return g