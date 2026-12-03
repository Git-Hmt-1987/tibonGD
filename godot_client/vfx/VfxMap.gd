class_name VfxMap
extends RefCounted
## BẢNG ÁNH XẠ (chỉ dữ liệu + vài hàm tra cứu) từ thông tin server gửi -> tên kiểu hiệu ứng trong vfx_kit/vfx_defs.gd.
## Đây là NƠI DUY NHẤT cần sửa khi muốn đổi "spell nào dùng hiệu ứng nào".
##
## Kiểu hiệu ứng hợp lệ = khóa của VfxDefs.KINDS: fire energy ice death earth holy physical slash (+ lightning_strike, ice_crystal).
## Thêm kiểu mới: thêm vào vfx_kit/vfx_defs.gd rồi trỏ tới nó ở các bảng dưới.
##
## Thứ tự ưu tiên khi chọn kiểu (kind_for): SPELL_KIND > ANI_KIND > ME_KIND > ELEMENT_KIND > từ khóa trong tên hằng.
## (area_fx dùng kind_for_me: chỉ ME_KIND, không đoán từ khóa.)
## Không tra ra -> "" (VfxBridge trả false, Main quay về hiệu ứng cũ: sprite skin hoặc khối màu tạm).

## Ghi đè theo id spell = trường `id` trong gói `spells`, dạng snake_case (vd "energy_wave", "death_strike", "brutal"),
## KHÔNG phải câu thần chú. Tra id: python tools/vfx_check.py --spell "tên spell". Để trống = chỉ dựa vào hằng/element.
## Ví dụ: "brutal": "slash",
## Bảng CẤU HÌNH NGƯỜI CHƠI sửa: file vfx/spell_vfx.tsv (mỗi spell một dòng, dán id VFX vào cột vfx_id). Dòng nào có vfx_id thì GHI ĐÈ SPELL_KIND bên dưới.
## Mở bằng Excel / Google Sheets / Notepad đều được (cột ngăn bằng Tab). Hướng dẫn + danh sách id VFX: vfx/VFX_GUIDE.md.
const SPELL_VFX_FILE := "res://vfx/spell_vfx.tsv"
const SPELL_VFX_COL := 7          # cột vfx_id trong spell_vfx.tsv (đếm từ 0)
static var _tsv: Dictionary = {}
static var _tsv_loaded := false


static func _load_tsv() -> void:
	_tsv_loaded = true
	if not FileAccess.file_exists(SPELL_VFX_FILE):
		return
	var f := FileAccess.open(SPELL_VFX_FILE, FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "" or line.begins_with("#") or line.begins_with("id\t"):
			continue
		var cols := line.split("\t")
		if cols.size() <= SPELL_VFX_COL:
			continue
		var sid := cols[0].strip_edges()
		var vid := cols[SPELL_VFX_COL].strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
		if sid != "" and vid != "":
			_tsv[sid] = vid


## true khi spell đã được chọn đích danh (trong spell_vfx.tsv hoặc SPELL_KIND).
static func has_spell_kind(spell: String) -> bool:
	if not _tsv_loaded:
		_load_tsv()
	return spell != "" and (_tsv.has(spell) or SPELL_KIND.has(spell))


static func spell_kind(spell: String) -> String:
	if not _tsv_loaded:
		_load_tsv()
	if _tsv.has(spell):
		return str(_tsv[spell])
	return str(SPELL_KIND.get(spell, ""))


const SPELL_KIND := {
	# Monk: khoá cứng theo id spell để KHÔNG phụ thuộc hằng hiệu ứng server gửi (server chọn me theo elementalbond của vũ khí:
	# vũ khí bond "energy" -> CONST_ME_ENERGYHIT -> sẽ ra hiệu ứng điện nếu không khoá ở đây).
	"tiger_clash": "ml_dagger_flurry",
	"greater_tiger_clash": "ml_dagger_flurry",
	"swift_jab": "physical",
	"double_jab": "physical",
	"forceful_uppercut": "physical",
	"mystic_repulse": "physical",
	"devastating_knockout": "physical",
	"flurry_of_blows": "physical",
	"greater_flurry_of_blows": "physical",
	"sweeping_takedown": "physical",
	"chained_penance": "physical",
	"spiritual_outburst": "physical",
}

## Đạn bay (gói fx.ani / shoot_fx.effect). Dữ liệu thật của 50 spell đơn mục tiêu chỉ dùng các hằng dưới đây.
const ANI_KIND := {
	"CONST_ANI_FIRE": "fire",
	"CONST_ANI_EXPLOSION": "fire",
	"CONST_ANI_ENERGY": "energy",
	"CONST_ANI_ENERGYBALL": "energy",
	"CONST_ANI_ICE": "ice",
	"CONST_ANI_SMALLICE": "ice",
	"CONST_ANI_DEATH": "death",
	"CONST_ANI_SUDDENDEATH": "death",
	"CONST_ANI_EARTH": "earth",
	"CONST_ANI_SMALLEARTH": "earth",
	"CONST_ANI_POISON": "earth",
	"CONST_ANI_HOLY": "holy",
	"CONST_ANI_SMALLHOLY": "holy",
	"CONST_ANI_WEAPONTYPE": "slash",       # spell đánh bằng vũ khí (Brutal Strike...): vệt chém tại mục tiêu
	"CONST_ANI_ETHEREALSPEAR": "physical",
}

## Hiệu ứng trên ô (gói fx.me / area_fx.effect), dùng khi spell không có đạn hoặc đạn lạ.
const ME_KIND := {
	"CONST_ME_FIREATTACK": "fire", "CONST_ME_HITBYFIRE": "fire", "CONST_ME_FIREAREA": "fire", "CONST_ME_EXPLOSIONAREA": "fire",
	"CONST_ME_ENERGYAREA": "energy", "CONST_ME_ENERGYHIT": "energy",
	"CONST_ME_ICEATTACK": "ice", "CONST_ME_ICEAREA": "ice",
	"CONST_ME_MORTAREA": "death", "CONST_ME_SMALLCLOUDS": "death",
	"CONST_ME_CARNIPHILA": "earth", "CONST_ME_SMALLPLANTS": "earth", "CONST_ME_GREEN_RINGS": "earth", "CONST_ME_STONES": "earth",
	"CONST_ME_HOLYDAMAGE": "holy", "CONST_ME_HOLYAREA": "holy",
	"CONST_ME_HITAREA": "physical", "CONST_ME_DRAWBLOOD": "physical", "CONST_ME_GROUNDSHAKER": "physical",
	"CONST_ME_ICETORNADO": "ice", "CONST_ME_BIGCLOUDS": "death",
	"CONST_ME_GIANTICE": "ice",          # Ice Witch/Golem: vùng băng (9 ô) - trước đây hiện khối xanh tạm
	"CONST_ME_MAGIC_RED": "ho_feather_burst", "CONST_ME_MAGIC_BLUE": "ho_feather_burst",   # chiêu quái: BUFF = chùm lông (nhiều ô -> ho_heal_aoe)
	"CONST_ME_MAGIC_GREEN": "ho_blessing",                                                 # chiêu quái: HỒI MÁU = chòm sáng heal (vùng nhiều ô -> ho_heal_aoe, xem AREA_REMAP)
	"CONST_ME_POFF": "physical",         # vùng khói/va chạm lớn của quái (57 ô) - trước đây hiện khối cam/đỏ tạm
}

## Element của spell (trường `element` trong gói `spells`; chỉ biết với spell do CHÍNH MÌNH cast).
const ELEMENT_KIND := {
	"COMBAT_FIREDAMAGE": "fire",
	"COMBAT_ENERGYDAMAGE": "energy",
	"COMBAT_ICEDAMAGE": "ice",
	"COMBAT_DEATHDAMAGE": "death",
	"COMBAT_EARTHDAMAGE": "earth",
	"COMBAT_HOLYDAMAGE": "holy",
	"COMBAT_PHYSICALDAMAGE": "physical",
}

## Dự phòng theo từ khóa trong tên hằng lạ (giống Main._const_fx_color). Thứ tự quan trọng (khớp đầu tiên thắng).
const KEYWORD_KIND := [
	[["ICE", "FREEZ", "SNOW"], "ice"],
	[["ENERGY", "ELECTR", "THUNDER"], "energy"],
	[["HOLY", "DIVINE"], "holy"],
	[["DEATH", "MORT"], "death"],
	[["EARTH", "POISON", "PLANT", "GREEN"], "earth"],
	[["FIRE", "FLAM", "EXPLOSION"], "fire"],
]

## Đánh thường (effect hit có `from`):
##   - vũ khí có thuộc tính -> hiệu ứng đơn của thuộc tính đó (WEAPON_ELEM_KIND: ice/điện/lửa/độc...)
##   - vũ khí thường        -> "basic_hit" (chỉ va chạm trắng impact_white)
##   - trượt / bị chặn hết  -> "basic_miss" (khói smoke_03)
## Thuộc tính vũ khí do server gửi trong gói equip (`weapon_elem`: ice|fire|energy|earth|death|holy|"") hoặc effect hit (`elem`).
const KNIGHT_VOC := 4
const BASIC_HIT_KIND := "basic_hit"
const BASIC_MISS_KIND := "basic_miss"
const WEAPON_ELEM_KIND := {
	"ice": "ice_crystal", "energy": "energy", "fire": "fire", "earth": "poison",
	"death": "death_skull", "holy": "holy",
}

## Spell (kiểu suy ra từ đạn / hằng / element) -> hiệu ứng ĐÃ CHỌN. Spell đơn mục tiêu (1 ô) và spell vùng (>= 2 ô) tách riêng.
## Không áp cho SPELL_KIND (đã chọn đích danh).
const SINGLE_REMAP := {"energy": "energy", "fire": "fire_px", "ice": "ice_px", "earth": "poison_px", "death": "death_skull"}
const AREA_REMAP := {"fire": "fire_px", "ice": "wave_ice", "earth": "wave_terra", "death": "wave_death", "energy": "wave_energy", "ho_blessing": "ho_heal_aoe", "ho_feather_burst": "ho_heal_aoe"}   # AOE không có id riêng trong tsv (quái, rune...): bộ wave mới, khớp wave_fire. Về cũ: ice_px / na_root_snare / sh_shadow_tendrils / li_thunderclap


static func remap_spell_kind(kind: String, is_area: bool) -> String:
	var m: Dictionary = AREA_REMAP if is_area else SINGLE_REMAP
	return str(m.get(kind, kind))


## attacker_kind: "player" | "creature"; elem: thuộc tính vũ khí ("" = thường)
const SLASH_ELEMS := {"fire": "fire", "ice": "ice", "energy": "energy", "earth": "poison", "poison": "poison", "death": "death", "holy": "holy"}


static func basic_kind(attacker_kind: String, voc: int, elem := "") -> String:
	if attacker_kind == "player" and voc == KNIGHT_VOC:
		# knight chém thường: vệt chém pixel, đổi màu theo thuộc tính vũ khí (kiếm lửa -> chém lửa)
		if SLASH_ELEMS.has(elem):
			return "ml_sword_slash_" + str(SLASH_ELEMS[elem])
		return "ml_sword_slash"
	if attacker_kind == "player" and WEAPON_ELEM_KIND.has(elem):
		return str(WEAPON_ELEM_KIND[elem])
	return BASIC_HIT_KIND


static func kind_for(spell: String, element: String, ani: String, me: String) -> String:
	if has_spell_kind(spell):
		return spell_kind(spell)
	if ani != "" and ANI_KIND.has(ani):
		return str(ANI_KIND[ani])
	if me != "" and ME_KIND.has(me):
		return str(ME_KIND[me])
	if element != "" and ELEMENT_KIND.has(element):
		return str(ELEMENT_KIND[element])
	var names := [ani.to_upper(), me.to_upper()]
	for nm in names:
		if nm == "" or nm.ends_with("_NONE"):
			continue
		for kv in KEYWORD_KIND:
			for kw in kv[0]:
				if nm.contains(kw):
					return str(kv[1])
	return ""


## Tra CHẶT cho gói area_fx (chiêu quái, rune): chỉ khớp bảng ME_KIND, KHÔNG đoán theo từ khóa, vì area_fx còn chở cả
## hiệu ứng không phải đòn đánh (CONST_ME_MAGIC_GREEN hồi máu, TELEPORT...) mà không được vẽ thành đòn tấn công.
static func kind_for_me(me: String) -> String:
	return str(ME_KIND.get(me, ""))