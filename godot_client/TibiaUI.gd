class_name TibiaUI
extends Control
## Layout: map phải-trên, bar giữa-trên = máu QUÁI target, khối HP/Mana/Stamina + Attack/Balance/Defense
## trên cùng bên trái (VitalsBlock) rồi tới panel Trạng thái / Skills, hàng ô hotbar F1..F12 giữa-dưới (Hotbar),
## icon gọn 2 hàng phải-dưới (IconBtn), EXP tím đáy, chat gọn trái-dưới. Minimap có hàng [giờ | tên map] bên dưới.
## D1 (đang chia dần): VitalsBlock / Hotbar / HotSlot / IconBtn / SpellPanel / UiKit đã ở file riêng.

signal centre_pressed
signal fight_pressed(mode: String)
signal auto_toggled(on: bool)
signal secure_toggled(on: bool)   # biểu tượng Secure mode (map PvP mở) -> Main gửi op pvp_secure
signal chase_toggled(on: bool)   # nút "Đuổi theo" (bật = đuổi target đã chọn, tắt = đứng im, chỉ đánh khi trong tầm)
signal auto_cfg_changed(cfg: Dictionary)   # panel Auto đổi cấu hình -> Main gửi op auto_cfg
signal logout_pressed
signal vip_pressed
signal wboss_pressed      # ô N trong ActionDock: Main mở/đóng panel Mini Boss ngoài map
signal highscores_pressed   # ô R trong ActionDock: Main mở/đóng panel Highscores
signal bestiary_pressed   # ô L trong ActionDock: Main mở/đóng panel Bestiary
signal guild_pressed   # ô Q: Main mở/đóng panel Guild
signal friends_pressed   # ô J trong ActionDock: Main mở/đóng panel Bạn bè
signal hunt_pressed   # ô H trong ActionDock: Main mở/đóng panel Hunting
signal dungeon_pressed   # ô G trong ActionDock: Main mở/đóng panel Dungeon
signal learn_pressed(spell_id: String)
signal summon_list_needed
signal cast_pressed(spell_id: String)
signal use_pressed(item_id: int)
signal unequip_pressed(slot: String)
signal throw_pressed(item_id: int, n: int)   # nút Ném bỏ trong panel Character
signal target_selected(cid: String)
signal chat_sent(text: String)
signal party_action(op: String, args: Dictionary)   # Panel Party -> Main gửi op party_* (kèm args)

# Tên item do server gửi (gói có field "names": {id: tên}); ITEM_NAMES dưới đây chỉ là dự phòng offline.
static var server_names := {}
var has_premium := false:  # server gửi trong hello / spells (config.FREE_PREMIUM)
	set(v):
		has_premium = v
		if vitals != null:
			vitals.set_premium(v)  # icon Pre cạnh Attack/Balance/Defense
		if spell_panel != null:
			spell_panel.set_premium(v)
		if auto_panel != null:
			auto_panel.set_premium(v)

static func merge_names(names: Dictionary) -> void:
	for k in names:
		server_names[int(k)] = str(names[k])

static func name_of(iid: int) -> String:
	if server_names.has(iid):
		return server_names[iid]
	return str(ITEM_NAMES.get(iid, "item #%d" % iid))

const ITEM_NAMES := {
	3031: "gold coin", 3035: "platinum coin", 3030: "small ruby",
	3032: "small emerald", 3033: "small amethyst", 9057: "small topaz",
	3039: "red gem", 6499: "demonic essence", 3034: "talon",
	238: "great mana potion", 7643: "ultimate health potion", 7642: "great spirit potion",
	2848: "purple tome", 5954: "demon horn", 3731: "fire mushroom",
	7368: "assassin star", 3048: "might ring", 3049: "stealth ring",
	3425: "dwarven shield", 7773: "steel axe", 3359: "brass armor", 3354: "brass helmet",
	3372: "brass legs", 7774: "jagged sword", 3327: "daramian mace", 3003: "rope",
	5710: "light shovel", 266: "health potion", 268: "mana potion",
	3277: "spear", 3571: "ranger's cloak", 8095: "ranger legs",
	3350: "bow", 3447: "arrow", 3059: "spellbook",
	3074: "wand of vortex", 3066: "snakebite rod",
	7991: "magician's robe", 7992: "mage hat", 3362: "studded legs",
	3264: "sword", 3286: "mace", 3577: "meat", 3582: "ham", 3492: "worm",
	9692: "lump of dirt", 3374: "legion helmet", 3607: "cheese",
	3412: "wooden shield", 3361: "leather armor", 3355: "leather helmet",
	3559: "leather legs", 3552: "leather boots",
}
const INV_SLOTS := ["Head", "Neck", "Pack", "Armor", "L-Hand",
	"R-Hand", "Legs", "Boots", "Ring", "Ammo"]
const CATS := [["all", "Tất cả"], ["equip", "Equipment"], ["food", "Food"],
	["valuables", "Valuables"], ["others", "Others"]]
const SKILL_NAMES := {"m": "Magic", "0": "Fist", "1": "Club", "2": "Sword",
	"3": "Axe", "4": "Dist", "5": "Shield", "6": "Fish"}
# >>> CHỈNH CỠ ICON TRẠNG THÁI Ở ĐÂY (px, vuông): No / Cap / condition / PvP. 24 = bằng icon Premium (24).
const STATUS_ICON := 30
const CHAT_FONT := 12    # cỡ chữ khung Chat (log + ô nhập); chỉnh ở đây
const BATTLE_FONT := 14  # cỡ chữ tên quái trong Battle
const VOC_NAMES := {1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}

var minimap: Minimap
var tgt_name: Label
var tgt_hp: ProgressBar
var tgt_hp_text: Label
signal map_pressed   # ô M trong ActionDock: Main mở/đóng bản đồ thế giới
var map_lab: Label    # tên map (hàng dưới minimap, bên phải)
var clock_text: Label # tọa độ nhân vật (hàng dưới minimap, bên trái)
var vitals: VitalsBlock  # chân dung + HP/Mana/Stamina + icon Attack/Balance/Defense (trên cùng bên trái)
var hotbar: Hotbar       # hàng ô F1..F12 giữa-dưới
var auto_btn: AutoPill   # nhãn "Auto ● ⚙" cạnh hotbar (API giống Button: button_pressed / toggled / set_pressed_no_signal)
var auto_cluster: VBoxContainer   # cụm: [Attack Balance Defense Đuổi] trên, nhãn Auto dưới — nằm bên phải hotbar
var guild_invites := 0
var guild_unread := false
var party_unread := false
var side_cells := {}              # nút Bạn bè (J) / VIP (V) dọc bên phải khung chat
var gold_pill: PanelContainer
var dock: ActionDock     # Panel icon góc phải-dưới
var chase_btn: RunPill
var skill_labs := {}
var skill_bars := {}
var skill_rows := {}   # key -> HBox dòng skill (ẩn/hiện theo _bar_on)
const SKILL_BAR_COL := Color(0.8, 0.55, 0.1)   # vàng đậm (cùng màu số gold)
var battle_rows: VBoxContainer
var battle_pager: Pager       # Battle theo trang (5 quái/trang), thay cho thanh cuộn
var _battle_cache: Array = []
var _battle_target := ""
const BATTLE_PER_PAGE := 4   # 4 quái/bảng
const BATTLE_ROW_H := 26    # chiều cao mỗi dòng quái
const BATTLE_MAX := 12       # chỉ lấy 12 quái gần nhất = 3 trang
var vip_pager: Pager
var _vip_cache: Array = []
const VIP_PER_PAGE := 8
var battle_panel: PanelContainer
var skills_panel: PanelContainer
var combat_lab: Label   # dòng "Chiến đấu": chí mạng / hút máu / hút mana / phản
var vip_panel: PanelContainer
var vip_rows: VBoxContainer
var vip_title: Label
var status_panel: PanelContainer
var party_panel: PartyPanel     # Panel Party (cột trái, vị trí cũ của Trạng thái); Trạng thái nay nằm cột phải trên Battle
var dungeon_hud: DungeonHud     # HUD dungeon (server dungeons.py): cột trái, ngay dưới HP/Mana, trên Party; chỉ hiện khi đang chạy dungeon
var status_box: VBoxContainer
var status_exp_bar: ProgressBar  # thanh % EXP trong card Trạng thái (chữ "Cấp độ: N (x%)" nằm ngoài thanh, bên trái)
var train_bar: ProgressBar          # thanh Training (quỹ tập bù nhìn, trắng) dưới thanh Stamina
var train_time: Label
var _train_pool := 0.0           # giây còn lại tại _train_t
var _train_max := 43200.0
var _train_on := false
var _train_t := 0.0
var st_bar: ProgressBar          # thanh Stamina (chuyển từ khối trên-trái sang card Trạng thái)
var st_lab: Label
var st_time: Label
var status_exp_pct: Label
var pvp_map_icon: StatusIcon
var pvp_fight_icon: StatusIcon
var skull_icon: StatusIcon      # skull của MÌNH (đỏ/đen/trắng/vàng/cam): ẩn khi không có; tooltip = điểm kill trái luật
var secure_icon: StatusIcon     # Secure mode: chỉ hiện ở map PvP MỞ; bấm để bật/tắt
var _secure_on := true
var _pvp_mode := "off"
var _secure_enforced := true
var _my_skull := 0
var _unj := {}
const SKULL_NAMES := ["", "vàng", "xanh lá", "trắng", "đỏ", "đen", "cam"]
var bar_cfg_pop: PanelContainer
var _bar_on := {"m": true, "5": true, "0": true, "1": true, "2": true, "3": true, "4": true, "6": true}   # true = dòng skill hiện trong panel Skills
var _last_run := []
var status_exp_lv: Label
var run_box: VBoxContainer
var _run_rows := {}
var _level := 0
var _exp_pct := 0.0
var _cap_known := false
var cond_box: HFlowContainer  # chip condition (haste/poison...) trong panel Trạng thái
var spell_panel: SpellPanel
var auto_panel: AutoPanel
var char_panel: CharPanel   # Character + Túi đồ + Chi tiết vật phẩm (CharPanel.gd)
var pack_items := {}
var status_tab_btn: Button
var bag_tab_btn: Button
var bag_page: Control
var status_page: Control
var chat_log: RichTextLabel
var chat_input: LineEdit
var chat_panel: PanelContainer
var chat_fold_btn: Button
var chat_collapsed := false
var channel := "local"
var lines: Array = []
var chan_btns := {}

func _panel() -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.panel_style())   # [SKIN] nền panel chung (ảnh nếu có, không thì style tạm cũ)
	UiKit.block_world(p)   # chuột trên panel không lọt xuống bản đồ
	return p

func _bar(fill: Color, h := 14.0, skin := "") -> ProgressBar:
	return UiKit.bar(fill, h, skin)   # [SKIN] skin = "exp" | "target" (assets/ui/bars/)

func _lab(t: String, sz := 12, col := Color(0.9, 0.9, 0.9)) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", UiTheme.fs(sz))
	l.add_theme_color_override("font_color", UiTheme.ink(col))   # nền sáng: màu sáng tự đổi sang màu tối tương ứng
	return l

func build():
	mouse_filter = MOUSE_FILTER_IGNORE
	var left = VBoxContainer.new()
	left.anchor_left = 0.0
	left.anchor_right = 0.0
	left.offset_left = 8
	left.offset_right = 248
	left.offset_top = 22   # chừa dải trên cùng cho dòng FPS / Map / deco (Main)
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(left)
	var right = VBoxContainer.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -228
	right.offset_right = -8
	right.offset_top = 8
	right.add_theme_constant_override("separation", 6)
	right.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(right)
	_build_top_right(right)
	_build_top_center()
	_build_vitals(left)  # TRÊN CÙNG, trước panel Trạng thái / Skills
	_build_dungeon_hud(left)        # HUD dungeon: cột trái, ngay dưới HP/Mana (ẩn khi không ở trong dungeon)
	_build_top_left_status(right)   # Trạng thái: cột phải, ngay dưới minimap và trên Battle
	_build_party_panel(left)        # Party: cột trái, ngay dưới HP/Mana (vị trí cũ của Trạng thái)
	_build_hotbar()
	_build_bottom_right_icons()
	_build_chat()
	_build_chat_side()
	_build_side_popups(left, right)
	_build_spell_panel()
	_build_auto_panel()
	_build_char_panel()

# ---------- phải-trên: minimap + (giờ | tên map) ----------

func _build_top_right(col: VBoxContainer):
	var mp = _panel()
	col.add_child(mp)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	mp.add_child(v)
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(0, 120)
	v.add_child(minimap)
	var h = HBoxContainer.new()
	v.add_child(h)
	clock_text = _lab("X:- Y:-", 12, Color(0.7, 0.8, 0.9))  # tọa độ nhân vật (thay giờ)
	h.add_child(clock_text)
	map_lab = _lab("", 12, Color(0.8, 0.9, 1.0))  # tên map: thay chỗ nút "Centre"
	map_lab.size_flags_horizontal = SIZE_EXPAND_FILL
	map_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	map_lab.clip_text = true
	h.add_child(map_lab)

# ---------- giữa-trên: tên + máu QUÁI target ----------

func _build_top_center():
	var tc = VBoxContainer.new()
	tc.anchor_left = 0.5
	tc.anchor_right = 0.5
	tc.offset_left = -180
	tc.offset_right = 180
	tc.offset_top = 8
	tc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tc)
	tgt_name = _lab("—", 14, TARGET_TEXT_COL)
	_target_text_style(tgt_name)
	tgt_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tgt_name.mouse_filter = MOUSE_FILTER_IGNORE
	tc.add_child(tgt_name)
	var hh = HBoxContainer.new()
	hh.mouse_filter = MOUSE_FILTER_IGNORE
	tc.add_child(hh)
	tgt_hp = _bar(Color(0.8, 0.12, 0.12), 18.0, "target")
	tgt_hp.size_flags_horizontal = SIZE_EXPAND_FILL
	tgt_hp.mouse_filter = MOUSE_FILTER_IGNORE
	hh.add_child(tgt_hp)
	tgt_hp_text = _lab("", 12)
	_target_text_style(tgt_hp_text)
	tgt_hp_text.mouse_filter = MOUSE_FILTER_IGNORE
	hh.add_child(tgt_hp_text)

# ---------- Panel Party (cột trái) ----------

func _build_dungeon_hud(left: VBoxContainer):
	dungeon_hud = DungeonHud.new()
	left.add_child(dungeon_hud)
	dungeon_hud.build()


func _build_party_panel(left: VBoxContainer):
	party_panel = PartyPanel.new()
	left.add_child(party_panel)
	party_panel.build()
	party_panel.action.connect(func(op: String, args: Dictionary): party_action.emit(op, args))

## Gói `party` từ server. Lần đầu vào party thì tự mở panel; rời hết thì giữ nguyên trạng thái mở/đóng.
func set_party(msg: Dictionary):
	var was: bool = party_panel.in_party()
	party_panel.set_state(msg)
	set_party_chat_enabled(party_panel.in_party())
	if party_panel.in_party() and not was:
		party_panel.show_panel()

# ---------- Thanh EXP + Stamina mỏng ở ĐÁY màn hình + icon trạng thái dưới panel nhân vật ----------

const BOTTOM_H := 14           # chiều cao dải thanh đáy (px); chat / hotbar / dock nằm trên dải này
const EXP_GOLD := Color("#e0b02f")

func _slim_bar(fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 8)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.06, 0.92)
	bg.border_color = Color("#6f5a38")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b

var _st_title: Label

## Cài đặt đồ họa: bật/tắt thanh Level (EXP) và thanh Stamina ở đáy màn hình.
func set_status_bars(exp_on: bool, stamina_on: bool) -> void:
	if status_exp_lv == null or _st_title == null:
		return
	status_exp_lv.visible = exp_on
	status_exp_bar.visible = exp_on
	_st_title.visible = stamina_on
	st_bar.visible = stamina_on

func _build_top_left_status(_col: VBoxContainer):
	# dải đáy: [BASE LV. n · x%] [thanh EXP vàng — dài] [thanh Stamina xanh — ngắn]; dock "Trạng thái" bật/tắt cả dải
	status_panel = PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	status_panel.mouse_filter = MOUSE_FILTER_IGNORE
	status_panel.anchor_left = 0.0
	status_panel.anchor_right = 1.0
	status_panel.anchor_top = 1.0
	status_panel.anchor_bottom = 1.0
	status_panel.offset_top = -BOTTOM_H
	status_panel.offset_bottom = 0
	status_panel.offset_left = 8
	status_panel.offset_right = -8
	add_child(status_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	status_panel.add_child(h)
	status_exp_lv = UiKit.lab_raw("BASE LV. 0", 10, Color("#efe4cc"))
	status_exp_lv.add_theme_font_override("font", UiKit.bold_font())
	status_exp_lv.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	status_exp_lv.add_theme_constant_override("outline_size", 3)
	status_exp_lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_exp_lv.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(status_exp_lv)
	status_exp_bar = _slim_bar(EXP_GOLD)
	status_exp_bar.max_value = 100
	status_exp_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	status_exp_bar.size_flags_stretch_ratio = 1.0   # 2 thanh dài bằng nhau
	status_exp_bar.mouse_filter = MOUSE_FILTER_STOP
	h.add_child(status_exp_bar)
	_st_title = UiKit.lab_raw("Stamina", 10, Color("#efe4cc"))
	_st_title.add_theme_font_override("font", UiKit.bold_font())
	_st_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_st_title.add_theme_constant_override("outline_size", 3)
	_st_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_st_title.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(_st_title)
	st_bar = _slim_bar(VitalsBlock.ST_GREEN)
	st_bar.max_value = VitalsBlock.STAMINA_MAX
	st_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	st_bar.size_flags_stretch_ratio = 1.0
	st_bar.mouse_filter = MOUSE_FILTER_STOP
	h.add_child(st_bar)
	status_exp_pct = Label.new()   # giữ biến cũ (không hiện): % nằm trong nhãn BASE LV
	st_time = Label.new()
	st_lab = Label.new()
	# thanh Training nằm trong VitalsBlock (dưới MP)
	train_bar = vitals.train_bar
	train_time = vitals.train_time
	train_bar.max_value = _train_max
	# icon trạng thái: dùng chung hàng với chế độ đánh / Premium của VitalsBlock (ngay dưới panel nhân vật)
	cond_box = vitals.icons
	_build_info_pills()
	# icon PvP: chỉ hiện khi đang ở map PvP / đang giao tranh (server: gói map.pvp, pvp_fight)
	pvp_map_icon = StatusIcon.new()
	pvp_map_icon.setup(["status_pvp_map_icon", "map_pvp_icon"], "PvP", Color(0.8, 0.25, 0.2))
	pvp_map_icon.set_state(true, "Khu vực PvP: người chơi có thể đánh nhau ở đây.")
	pvp_map_icon.visible = false
	cond_box.add_child(pvp_map_icon)
	pvp_fight_icon = StatusIcon.new()
	pvp_fight_icon.setup(["status_pvp_fight_icon", "battle_pvp_icon"], "⚔", Color(0.8, 0.25, 0.2))
	pvp_fight_icon.set_state(true, "Đang giao tranh PvP: không vào được vùng an toàn, thoát game giữa trận nhân vật vẫn đứng lại.")
	pvp_fight_icon.visible = false
	cond_box.add_child(pvp_fight_icon)
	skull_icon = StatusIcon.new()
	skull_icon.setup(["skull_white"], "☠", Color(0.8, 0.8, 0.8))
	skull_icon.visible = false
	cond_box.add_child(skull_icon)
	secure_icon = StatusIcon.new()
	secure_icon.setup(["status_secure_icon"], "SM", Color(0.25, 0.55, 0.9))
	secure_icon.visible = false
	secure_icon.clicked.connect(func(): secure_toggled.emit(not _secure_on))
	cond_box.add_child(secure_icon)
	status_box = VBoxContainer.new()   # không còn dòng chữ: giữ node rỗng cho tương thích
	status_box.visible = false

func set_pvp_map(on: bool, mode := "") -> void:
	if pvp_map_icon != null:
		pvp_map_icon.visible = on
		if on:
			pvp_map_icon.tooltip_text = "Khu vực PvP: người chơi đánh nhau được. Giết người không có skull là kill trái luật (skull trắng, giết nhiều thành đỏ/đen). Đang war guild thì kẻ địch đánh nhau được ở mọi map (trừ PZ) và không bị skull."
	_pvp_mode = mode if on else "off"
	_refresh_secure()

## (pvp_mode của gói map: "pvp" = map PvP chỉ định, "off" = không)
## hello.skull: secure mode hiện tại + server có ép secure không.
func set_secure_cfg(on: bool, enforced: bool) -> void:
	_secure_on = on
	_secure_enforced = enforced
	_refresh_secure()

func set_secure(on: bool) -> void:
	_secure_on = on
	_refresh_secure()

func _refresh_secure() -> void:
	if secure_icon == null:
		return
	secure_icon.visible = _pvp_mode == "pvp" and _secure_enforced
	secure_icon.set_state(_secure_on, "Secure mode: %s. Bật = không đánh được người chơi không có skull (tránh kill trái luật). Bấm để %s." % [("BẬT" if _secure_on else "TẮT"), ("tắt" if _secure_on else "bật")])

## skull của chính mình (gói `skull` có id = mình) + điểm kill trái luật (gói `unjustified`).
func set_my_skull(sk: int) -> void:
	_my_skull = sk
	_refresh_skull()

func set_unjustified(m: Dictionary) -> void:
	_unj = m
	_my_skull = int(m.get("skull", _my_skull))   # gói này mang skull THẬT của mình (đỏ/đen)
	_refresh_skull()

func _refresh_skull() -> void:
	if skull_icon == null:
		return
	var has_cnt := not _unj.is_empty() and (int(_unj.get("day", 0)) > 0 or int(_unj.get("week", 0)) > 0 or int(_unj.get("month", 0)) > 0)
	skull_icon.visible = _my_skull > 0 or has_cnt
	if _my_skull > 0 and _my_skull < SKULL_NAMES.size():
		var t := IconBtn.load_icon("skull_" + ["", "yellow", "green", "white", "red", "black", "orange"][_my_skull])
		if t != null:
			skull_icon.tex = t
	var tip := "Skull của bạn: %s." % (SKULL_NAMES[_my_skull] if _my_skull > 0 else "không")
	if not _unj.is_empty():
		var need: Dictionary = _unj.get("need", {})
		tip += "\nKill trái luật: %d/%s trong ngày · %d/%s trong tuần · %d/%s trong tháng (đủ ngưỡng thì skull đỏ, gấp đôi thì skull đen)." % [
			int(_unj.get("day", 0)), str(need.get("day", "?")), int(_unj.get("week", 0)), str(need.get("week", "?")), int(_unj.get("month", 0)), str(need.get("month", "?"))]
		if int(_unj.get("skull_days", 0)) > 0:
			tip += "\nSkull còn khoảng %d ngày." % int(_unj.get("skull_days", 0))
	skull_icon.tooltip_text = tip
	skull_icon.queue_redraw()

func set_pvp_fight(on: bool, secs := 0.0) -> void:
	if pvp_fight_icon != null:
		pvp_fight_icon.visible = on
		if on:
			pvp_fight_icon.tooltip_text = "Đang giao tranh PvP (còn khoảng %d giây): không vào được vùng an toàn, thoát game giữa trận nhân vật vẫn đứng lại." % ceili(secs)

# ---------- trên cùng bên trái: HP / Mana / Stamina + Attack/Balance/Defense ----------

func _build_vitals(left: VBoxContainer):
	vitals = VitalsBlock.new()
	vitals.build()
	vitals.fight_selected.connect(_on_fight_btn)
	vitals.set_premium(has_premium)
	left.add_child(vitals)
	left.add_child(vitals.icons)   # hàng icon trạng thái ngay dưới panel nhân vật

# ---------- giữa-dưới: hàng ô chọn nhanh (item / pot / rune / spell) ----------

const CHAT_RIGHT := 380.0   # mép phải Chat Panel (xem _build_chat)
const CHAT_SIDE_W := 52.0   # chỗ cho 3 nút Party / Bạn bè / VIP bên phải khung chat


## Căn hotbar vào chính giữa khoảng trống giữa Chat Panel (trái) và ActionDock (phải); kẹp để không chồng lên hai bên.
func _place_hotbar() -> void:
	if hotbar == null or dock == null:
		return
	var w := float(Hotbar.total_width())
	var cw := 0.0
	if auto_cluster != null:
		cw = maxf(auto_cluster.size.x, auto_cluster.get_combined_minimum_size().x) + 10.0   # cụm Auto nằm bên phải hotbar
	var left_edge := CHAT_RIGHT + CHAT_SIDE_W
	var right_edge := dock.global_position.x if dock.size.x > 0.0 else size.x
	var x := (left_edge + right_edge) * 0.5 - (w + cw) * 0.5   # căn cả nhóm [hotbar + cụm Auto] vào giữa
	x = clampf(x, left_edge, maxf(left_edge, right_edge - w - cw - 6.0))
	if absf(hotbar.offset_left - x) > 0.5:
		hotbar.offset_left = x
		hotbar.offset_right = x + w
	if top_row != null:
		var tw := maxf(w, top_row.get_combined_minimum_size().x)
		var tb := hotbar.offset_top - 4.0
		var tr := x + w
		if absf(top_row.offset_right - tr) > 0.5 or absf(top_row.offset_bottom - tb) > 0.5 or absf(top_row.offset_left - (tr - tw)) > 0.5:
			top_row.offset_left = tr - tw
			top_row.offset_right = tr
			top_row.offset_bottom = tb
			top_row.offset_top = tb - float(ActionDock.TOP_H)
	if auto_cluster != null:
		var cx := x + w + 10.0
		if absf(auto_cluster.offset_left - cx) > 0.5:
			auto_cluster.offset_left = cx
			auto_cluster.offset_right = cx + auto_cluster.get_combined_minimum_size().x


## Food/Capacity bám mép trên THỰC TẾ của khung chat (khi thu gọn khung chat co lại thì hàng này tụt xuống theo).
func _place_info_row() -> void:
	if info_row == null or chat_panel == null:
		return
	var tb := chat_panel.position.y - size.y - 2.0
	if absf(info_row.offset_bottom - tb) > 0.5:
		info_row.offset_bottom = tb
		info_row.offset_top = tb - float(ActionDock.TOP_H)

func _build_hotbar():
	hotbar = Hotbar.new()
	hotbar.name_fn = func(iid: int) -> String: return name_of(iid)
	hotbar.anchor_left = 0.0   # vị trí X đặt trong _process: căn giữa khoảng giữa Chat Panel và khối icon phải-dưới
	hotbar.anchor_right = 0.0
	hotbar.anchor_top = 1.0
	hotbar.anchor_bottom = 1.0
	hotbar.offset_left = 400
	hotbar.offset_right = 400 + Hotbar.total_width()
	hotbar.offset_top = -(hotbar.total_height() + 8 + BOTTOM_H)
	hotbar.offset_bottom = -(8 + BOTTOM_H)
	add_child(hotbar)
	hotbar.build()
	hotbar.use_item.connect(func(iid: int): use_pressed.emit(iid))
	hotbar.cast_spell.connect(func(sid: String): cast_pressed.emit(sid))

# ---------- phải-dưới: Panel icon (ActionDock: header AUTO/Discord/Gold + lưới 5x3 có phím tắt) ----------

func _build_bottom_right_icons():
	dock = ActionDock.new()
	add_child(dock)
	dock.build()
	dock.offset_top -= BOTTOM_H      # nâng lên trên dải thanh EXP/Stamina đáy
	dock.offset_bottom -= BOTTOM_H
	chase_btn = dock.chase_btn   # nút Đuổi theo (Main dùng ui.chase_btn cho phím F) — nằm trong cụm Auto
	dock.chase_toggled.connect(func(on: bool): chase_toggled.emit(on))
	dock.action.connect(_on_fun)
	# Gold: góc trên cùng, ngay bên trái minimap
	gold_pill = dock.gold_pill
	gold_pill.anchor_left = 1.0
	gold_pill.anchor_right = 1.0
	gold_pill.anchor_top = 0.0
	gold_pill.anchor_bottom = 0.0
	gold_pill.offset_right = -(228 + 8 + 6)
	gold_pill.offset_left = gold_pill.offset_right - 140
	gold_pill.offset_top = 8
	gold_pill.offset_bottom = 8 + ActionDock.TOP_H
	gold_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(gold_pill)
	UiKit.block_world(gold_pill)
	# Cụm Auto bên phải hotbar: hàng trên = Attack / Balance / Defense + Đuổi theo; hàng dưới = nhãn Auto (bật/tắt) + bánh răng (cấu hình)
	# Hàng trên hotbar: Food + Capacity căn trái, khối Auto căn sát phải
	top_row = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_row.mouse_filter = MOUSE_FILTER_IGNORE
	top_row.anchor_top = 1.0
	top_row.anchor_bottom = 1.0
	add_child(top_row)
	top_row.add_child(chase_btn)   # nhãn Run (đuổi theo) căn trái, trên hotbar
	# Food + Capacity: hàng trên khung chat, sát lề trái
	info_row = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 6)
	info_row.mouse_filter = MOUSE_FILTER_IGNORE
	info_row.anchor_top = 1.0
	info_row.anchor_bottom = 1.0
	info_row.offset_left = 8
	info_row.offset_right = 380
	info_row.offset_bottom = -(168 + BOTTOM_H) - 4
	info_row.offset_top = info_row.offset_bottom - ActionDock.TOP_H
	add_child(info_row)
	info_row.add_child(food_pill)
	info_row.add_child(cap_pill)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	top_row.add_child(spacer)
	top_row.add_child(vitals.fight_pill)   # nhãn Atk Bal Def: bên trái khối Auto
	auto_btn = AutoPill.new()
	auto_btn.size_flags_horizontal = SIZE_SHRINK_END
	auto_btn.toggled.connect(_on_auto_btn)   # logic AUTO của user: giữ nguyên (toggled -> _on_auto_btn)
	auto_btn.settings_pressed.connect(toggle_auto_panel)
	auto_btn.set_pressed_no_signal(false)
	top_row.add_child(auto_btn)

## 2 nút dọc (Bạn bè J, VIP V) bên PHẢI khung chat.
func _build_chat_side() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = CHAT_RIGHT + 6.0
	col.offset_right = CHAT_RIGHT + 6.0 + 40.0
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_bottom = -(8 + BOTTOM_H)
	col.offset_top = col.offset_bottom
	col.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(col)
	for d in [["friends", "friend_icon", "J", "Bạn bè & tin nhắn (J)"], ["vip", "btn_vip", "V", "Online / VIP (V)"]]:
		var cell := DockCell.new()
		cell.setup(str(d[0]), str(d[1]), str(d[2]), str(d[3]), Vector2(40, 40))
		var cid := str(d[0])
		cell.pressed.connect(func(): _on_fun(cid))
		col.add_child(cell)
		side_cells[cid] = cell

## Viền vàng cho ô đang mở (panel đang hiện / đuổi theo đang bật).
func _process(_dt: float) -> void:
	_tick_train()
	_refresh_food()
	if dock == null or char_panel == null or auto_panel == null:
		return
	_place_hotbar()
	_place_info_row()
	dock.set_lit("char", char_panel.visible)
	dock.set_lit("skills", skills_panel.visible)
	dock.set_lit("battle", battle_panel.visible)
	dock.set_lit("status", status_panel.visible)
	if side_cells.has("vip"):
		(side_cells["vip"] as DockCell).lit = vip_panel.visible
	dock.set_lit("party", party_panel.visible)
	dock.set_lit("spell", spell_panel.visible)
	dock.set_lit("autocfg", auto_panel.visible)

## Server xác nhận / báo trạng thái "đuổi theo" (hello + gói chase): chỉ cập nhật nút, không phát lại tín hiệu.
func set_chase(on: bool):
	chase_btn.set_pressed_no_signal(on)
	chase_btn._apply_tex_tint()   # icon PNG: set_pressed_no_signal không phát toggled nên tự cập nhật độ sáng

func _on_fun(which: String):
	match which:
		"char", "bag": toggle_char()   # túi đồ nằm chung panel Character
		"map": map_pressed.emit()
		"chase": chase_btn.button_pressed = not chase_btn.button_pressed
		"skills": toggle_popup("skills")
		"battle": toggle_popup("battle")
		"vip": toggle_popup("vip")
		"status": toggle_popup("status")
		"party": party_panel.toggle()
		"spell": toggle_spell()
		"autocfg": toggle_auto_panel()
		"hunt": hunt_pressed.emit()
		"dungeon": dungeon_pressed.emit()
		"friends": friends_pressed.emit()
		"guild": guild_pressed.emit()
		"bestiary": bestiary_pressed.emit()
		"highscores": highscores_pressed.emit()
		"wboss": wboss_pressed.emit()
		"logout": logout_pressed.emit()

## Số lời mời guild đang chờ: ô Guild nháy viền sáng để người chơi để ý.
func set_guild_invites(n: int) -> void:
	guild_invites = n
	if dock != null and dock.cells.has("guild"):
		(dock.cells["guild"] as DockCell).tooltip_text = "Guild (Q)" + (" - %d lời mời" % n if n > 0 else "")

## Tab chat Guild: xám (không bấm được) khi chưa ở guild; có tin mới ở tab khác thì thêm dấu •.
func set_guild_enabled(on: bool) -> void:
	var b: Button = chan_btns.get("guild")
	if b == null:
		return
	b.disabled = not on
	b.tooltip_text = "" if on else "Chưa ở guild nào"
	if not on:
		guild_unread = false
		b.text = "Guild"
		if channel == "guild":
			_set_channel("local")

## Tab chat Party: xám khi chưa ở party; rời party thì tự về tab Chat.
func set_party_chat_enabled(on: bool) -> void:
	var b: Button = chan_btns.get("party")
	if b == null:
		return
	b.disabled = not on
	b.tooltip_text = "" if on else "Chưa ở party nào"
	if not on:
		party_unread = false
		b.text = "Party"
		if channel == "party":
			_set_channel("local")

func party_line(bbcode: String) -> void:
	add_log("party", bbcode)
	if channel != "party" and chan_btns.has("party"):
		party_unread = true
		(chan_btns["party"] as Button).text = "Party •"

func guild_line(bbcode: String) -> void:
	add_log("guild", bbcode)
	if channel != "guild" and chan_btns.has("guild"):
		guild_unread = true
		(chan_btns["guild"] as Button).text = "Guild •"

func toggle_spell():
	spell_panel.visible = not spell_panel.visible

func toggle_popup(which: String):
	match which:
		"skills": skills_panel.visible = not skills_panel.visible
		"battle":
			if not ActionDock.HIDDEN.has("battle"):
				battle_panel.visible = not battle_panel.visible
		"status": status_panel.visible = not status_panel.visible
		"vip":
			vip_panel.visible = not vip_panel.visible
			if vip_panel.visible:
				vip_pressed.emit()

# ---------- chat gọn góc trái-dưới ----------

func _build_chat():
	var bot = _panel()
	chat_panel = bot
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN   # thu gọn: khung co theo nội dung, mép dưới giữ nguyên
	bot.anchor_top = 1.0
	bot.anchor_bottom = 1.0
	bot.offset_left = 8
	bot.offset_right = 380
	bot.offset_top = -(168 + BOTTOM_H)
	bot.offset_bottom = -(8 + BOTTOM_H)
	add_child(bot)
	var v = VBoxContainer.new()
	bot.add_child(v)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	UiKit.head_sep(tabs)
	for t in [["local", "Chat"], ["server", "Log"], ["battle", "Battle"], ["guild", "Guild"], ["party", "Party"]]:
		var b = Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.button_pressed = (t[0] == "local")
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiKit.bold_font())  # title tab: đậm, cỡ 12 như dòng Speed
		b.add_theme_font_size_override("font_size", 14)
		chan_btns[t[0]] = b
		b.pressed.connect(_set_channel.bind(t[0]))
		if t[0] == "guild" or t[0] == "party":
			b.disabled = true   # bật khi vào guild / party
		tabs.add_child(b)
	var tsp := Control.new()
	tsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tsp)
	chat_fold_btn = Button.new()   # thu gọn / mở rộng khung chat
	chat_fold_btn.text = "▾"
	chat_fold_btn.tooltip_text = "Thu gọn khung chat (chỉ còn 2 dòng, ẩn ô nhập)"
	chat_fold_btn.focus_mode = Control.FOCUS_NONE
	chat_fold_btn.custom_minimum_size = Vector2(28, 0)
	chat_fold_btn.pressed.connect(func(): set_chat_collapsed(not chat_collapsed))
	tabs.add_child(chat_fold_btn)
	chat_log = RichTextLabel.new()
	chat_log.bbcode_enabled = true
	chat_log.scroll_following = true
	for fs in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		chat_log.add_theme_font_size_override(fs, CHAT_FONT)  # chữ khung chat nhỏ lại
	chat_log.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(chat_log)
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "Enter: chat"
	chat_input.add_theme_font_size_override("font_size", CHAT_FONT)
	chat_input.text_submitted.connect(_on_chat_submit)
	chat_input.keep_editing_on_text_submit = true   # gõ xong Enter vẫn giữ con trỏ trong ô chat (Enter trống / Esc / bấm ra map mới thoát)
	chat_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			chat_input.release_focus()
			chat_input.accept_event())
	v.add_child(chat_input)

## Thu gọn: ẩn ô nhập, khung log chỉ cao 2 dòng; mở rộng: như cũ.
func set_chat_collapsed(on: bool) -> void:
	chat_collapsed = on
	chat_input.visible = not on
	chat_fold_btn.text = "▴" if on else "▾"
	chat_fold_btn.tooltip_text = "Mở rộng khung chat" if on else "Thu gọn khung chat (chỉ còn 2 dòng, ẩn ô nhập)"
	if on:
		chat_log.custom_minimum_size = Vector2(0, 2 * (CHAT_FONT + 6))
		chat_panel.offset_top = chat_panel.offset_bottom - 1.0   # nhỏ nhất có thể; Godot nới ra đúng bằng nội dung
	else:
		chat_log.custom_minimum_size = Vector2.ZERO
		chat_panel.offset_top = -(168 + BOTTOM_H)

func _on_chat_submit(t: String):
	if channel == "guild" and t.strip_edges() != "" and not t.strip_edges().begins_with("/"):
		t = "/g " + t.strip_edges()   # đang ở tab Guild: mọi câu gõ vào là chat guild
	elif channel == "party" and t.strip_edges() != "" and not t.strip_edges().begins_with("/"):
		t = "/ps " + t.strip_edges()   # tab Party: chat party
	chat_sent.emit(t)
	chat_input.clear()

func _set_channel(c: String):
	channel = c
	if c == "guild":
		guild_unread = false
		(chan_btns["guild"] as Button).text = "Guild"
	if c == "party":
		party_unread = false
		(chan_btns["party"] as Button).text = "Party"
	chat_input.placeholder_text = "Enter: chat guild" if c == "guild" else ("Enter: chat party" if c == "party" else "Enter: chat")
	for k in chan_btns:
		chan_btns[k].button_pressed = (k == c)
	refresh_chat()

# ---------- popup phải: battle / skills / vip ----------

func _build_side_popups(left: VBoxContainer, right: VBoxContainer):
	battle_panel = _panel()
	right.add_child(battle_panel)
	battle_panel.visible = not ActionDock.HIDDEN.has("battle")   # icon B đang ẩn -> bảng Battle không tự bật
	var bv = VBoxContainer.new()
	battle_panel.add_child(bv)
	var bt_head := HBoxContainer.new()
	bv.add_child(bt_head)
	UiKit.head_sep(bt_head)
	var bt_h := UiKit.title("Battle", 12)
	bt_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bt_head.add_child(bt_h)
	var bt_x := Button.new()
	bt_x.text = "X"
	bt_x.pressed.connect(func(): battle_panel.visible = false)
	bt_head.add_child(bt_x)
	var battle_area = VBoxContainer.new()   # không cuộn: danh sách chia trang, cuộn chuột trên vùng này = đổi trang
	battle_area.custom_minimum_size = Vector2(0, BATTLE_PER_PAGE * (BATTLE_ROW_H + 3))   # vừa đủ 4 dòng, không thừa trắng
	battle_area.clip_contents = true
	bv.add_child(battle_area)
	battle_rows = VBoxContainer.new()
	battle_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	battle_area.add_child(battle_rows)
	battle_pager = Pager.new()
	battle_pager.page_changed.connect(func(_p): refresh_battle(_battle_cache, _battle_target))
	bv.add_child(battle_pager)
	battle_pager.attach_wheel(battle_area)

	skills_panel = _panel()
	left.add_child(skills_panel)
	skills_panel.visible = false
	var sv = VBoxContainer.new()
	skills_panel.add_child(sv)
	var sk_head := HBoxContainer.new()
	sv.add_child(sk_head)
	UiKit.head_sep(sk_head)
	var sk_h := UiKit.title("Skills")
	sk_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sk_head.add_child(sk_h)
	var cfg_btn := GearBtn.new()   # chọn dòng skill hiển thị: cùng kiểu bánh răng tròn như cạnh nhãn Auto
	cfg_btn.custom_minimum_size = Vector2(24, 24)
	cfg_btn.tooltip_text = "Chọn thanh skill hiển thị"
	cfg_btn.pressed.connect(_toggle_bar_cfg)
	sk_head.add_child(cfg_btn)
	var sk_x := Button.new()
	sk_x.text = "X"
	sk_x.pressed.connect(func(): skills_panel.visible = false)
	sk_head.add_child(sk_x)
	_load_bar_cfg()
	for k in SKILL_NAMES:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		sv.add_child(row)
		var l = _lab(SKILL_NAMES[k], 11)
		l.custom_minimum_size = Vector2(48, 0)
		row.add_child(l)
		var bar = _bar(SKILL_BAR_COL, 5.0)  # thấp còn 1/2 (10 -> 5); vàng đậm của game
		bar.max_value = 100
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.size_flags_vertical = SIZE_SHRINK_CENTER  # không bị kéo cao theo hàng chữ
		row.add_child(bar)
		var lv2 = _lab("0" if k == "m" else "10", 11)
		lv2.custom_minimum_size = Vector2(24, 0)
		row.add_child(lv2)
		skill_labs[k] = [l, lv2]
		skill_bars[k] = bar
		skill_rows[k] = row
	_apply_skill_rows()
	combat_lab = _lab("", 11)   # chỉ số chiến đấu từ trang bị (server gói combat_stats); ẩn khi toàn 0
	combat_lab.add_theme_color_override("font_color", UiTheme.muted())
	combat_lab.visible = false
	sv.add_child(combat_lab)

	vip_panel = _panel()
	right.add_child(vip_panel)
	vip_panel.visible = false
	var vv = VBoxContainer.new()
	vv.add_theme_constant_override("separation", 6)
	vip_panel.add_child(vv)
	var vip_head := HBoxContainer.new()   # header xanh + tiêu đề giữa, giống Skills / Trạng thái / Battle
	vv.add_child(vip_head)
	UiKit.head_sep(vip_head)
	vip_title = UiKit.title("VIP · Online")
	vip_title.size_flags_horizontal = SIZE_EXPAND_FILL
	vip_head.add_child(vip_title)
	vip_rows = VBoxContainer.new()
	vip_rows.add_theme_constant_override("separation", 3)
	vv.add_child(vip_rows)
	vip_pager = Pager.new()
	vip_pager.page_changed.connect(func(_p): refresh_vip(_vip_cache))
	vv.add_child(vip_pager)
	vip_pager.attach_wheel(vip_rows)

# ---------- Character panel 2 cột (bỏ tab Trạng thái, ra panel riêng) ----------

func _build_spell_panel():
	spell_panel = SpellPanel.new()
	spell_panel.anchor_left = 0.5
	spell_panel.anchor_right = 0.5
	spell_panel.anchor_top = 0.5
	spell_panel.anchor_bottom = 0.5
	spell_panel.offset_left = -390
	spell_panel.offset_right = 390
	spell_panel.offset_top = -255   # cao 510px (trước 570): vừa màn điện thoại ngang
	spell_panel.offset_bottom = 255
	spell_panel.visible = false
	add_child(spell_panel)
	spell_panel.build()
	spell_panel.has_premium = has_premium
	spell_panel.learn_pressed.connect(func(sid: String): learn_pressed.emit(sid))
	spell_panel.cast_pressed.connect(func(sid: String): cast_pressed.emit(sid))
	spell_panel.summon_list_needed.connect(func(): summon_list_needed.emit())

func _build_auto_panel():
	auto_panel = AutoPanel.new()
	auto_panel.anchor_left = 0.5   # giữa màn hình
	auto_panel.anchor_right = 0.5
	auto_panel.anchor_top = 0.5
	auto_panel.anchor_bottom = 0.5
	auto_panel.offset_left = -AutoPanel.FULL_W / 2.0
	auto_panel.offset_right = AutoPanel.FULL_W / 2.0
	auto_panel.offset_top = -AutoPanel.FULL_H / 2.0
	auto_panel.offset_bottom = AutoPanel.FULL_H / 2.0
	auto_panel.visible = false
	add_child(auto_panel)
	auto_panel.build()
	auto_panel.cfg_changed.connect(func(c: Dictionary): auto_cfg_changed.emit(c))
	auto_panel.toggled.connect(func(on: bool): auto_toggled.emit(on))

func toggle_auto_panel():
	auto_panel.visible = not auto_panel.visible

## hello.auto: nạp potion + cấu hình đã lưu vào panel.
func set_auto_info(info: Dictionary):
	auto_panel.set_info(info)

## auto_state từ server: đồng bộ nút AU và panel (không phát lại tín hiệu bật/tắt).
func apply_auto_state(msg: Dictionary):
	var on := bool(msg.get("on", false))
	auto_btn.set_pressed_no_signal(on)
	auto_btn._apply_tex_tint()   # sáng khi bật, xám khi tắt
	auto_panel.apply_state(msg)

func refresh_spells(spells: Array, voc := 4):
	spell_panel.set_data(spells, voc)
	auto_panel.set_spells(spells, voc)
	hotbar.set_spells(spells, voc)

func _build_char_panel():
	char_panel = CharPanel.new()
	add_child(char_panel)
	char_panel.build()
	char_panel.unequip.connect(_on_inv_click)
	char_panel.use_item.connect(_on_pack_click)
	char_panel.throw_item.connect(func(iid: int, n: int): throw_pressed.emit(iid, n))
	char_panel.closed.connect(toggle_char)

func toggle_char():
	char_panel.visible = not char_panel.visible

func _on_auto_btn(on: bool):
	auto_toggled.emit(on)

func _on_fight_btn(mode: String):
	fight_pressed.emit(mode)  # VitalsBlock đã tự bật icon tương ứng

func set_fight(mode: String):
	vitals.set_fight(mode)

func _on_inv_click(slot: String):
	unequip_pressed.emit(slot)

func _on_pack_click(iid: int):
	use_pressed.emit(iid)

# ---------- API cho Main.gd ----------

## Màu chữ thanh mục tiêu (tên quái + số HP) = đúng màu hiệu ứng Spell Fire (Main.FX_KEYWORD_COLORS: "FIRE"). Thanh nằm trên map tối nên
## KHÔNG qua UiTheme.ink (ink làm tối màu sáng cho nền sáng -> chữ bị nâu/xanh đen). Có viền tối mảnh cho dễ đọc trên mọi nền map.
const TARGET_TEXT_COL := Color(1.0, 0.45, 0.1)

func _target_text_style(l: Label) -> void:
	l.add_theme_color_override("font_color", TARGET_TEXT_COL)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.0, 0.95))
	l.add_theme_constant_override("outline_size", 3)

func set_target_bar(name: String, hp: int, mx: int):
	if name == "":
		tgt_name.text = "—"
		tgt_hp.value = 0
		tgt_hp_text.text = ""
	else:
		tgt_name.text = name
		tgt_hp.max_value = maxi(1, mx)
		tgt_hp.value = hp
		tgt_hp_text.text = "%d/%d" % [hp, maxi(1, mx)]

func set_hp(hp: int, mx: int):
	vitals.set_hp(hp, mx)

func set_mana(mp: int, mx: int):
	vitals.set_mana(mp, mx)

## Quỹ tập bù nhìn (giây). Server gửi trong gói stats (train_pool/train_max/train_on) và train_state (pool/on); giữa 2 gói client tự đếm.
func set_train(pool: float, mx: float, on: bool) -> void:
	_train_pool = pool
	if mx > 0.0:
		_train_max = mx
	_train_on = on
	_train_t = Time.get_ticks_msec() / 1000.0
	_tick_train(true)

var _train_shown := -1

func _tick_train(force := false) -> void:
	if train_bar == null:
		return
	var dt := Time.get_ticks_msec() / 1000.0 - _train_t
	var cur := _train_pool + (-dt if _train_on else dt)
	cur = clampf(cur, 0.0, _train_max)
	var mins := int(cur) / 60   # chỉ hiện giờ:phút -> chỉ cập nhật khi đổi phút
	if mins == _train_shown and not force:
		return
	_train_shown = mins
	train_bar.max_value = _train_max
	train_bar.value = cur
	train_time.text = "%d:%02d" % [mins / 60, mins % 60]

func show_status_help() -> void:
	HelpPopup.open(status_panel, StatusHelp.TITLE, StatusHelp.BB, self)   # status_panel nằm trong VBox cột trái -> gắn khung vào TibiaUI (full-screen)

func set_stamina(minutes: int):
	minutes = clampi(minutes, 0, VitalsBlock.STAMINA_MAX)
	st_bar.max_value = VitalsBlock.STAMINA_MAX
	st_bar.value = minutes
	st_time.text = "%d:%02d" % [floori(minutes / 60.0), minutes % 60]
	var col := VitalsBlock.ST_GREEN if minutes > 2340 else (VitalsBlock.ST_ORANGE if minutes > 840 else VitalsBlock.ST_RED)
	UiSkin.tint_bar_fill(st_bar, col)   # [SKIN] hỗ trợ cả style phẳng lẫn ảnh
	var tip := "Stamina %d:%02d / 42:00\nXanh (>39:00): exp x1.5 (Premium) · Cam: x1.0 · Đỏ (<=14:00): x0.5" % [floori(minutes / 60.0), minutes % 60]
	st_bar.tooltip_text = tip

# tên + level + vocation cho khối trên-trái; đồng thời chọn bộ hotbar theo tên nhân vật
func set_identity(nm: String, level: int, voc_name: String):
	vitals.set_identity(nm, level, voc_name)
	if char_panel != null:
		char_panel.set_identity(nm, level, voc_name)
	hotbar.set_character_owner(nm)

## Gold trong túi + số dư Bank (server gửi trong gói stats).
func set_money(gold: int, bank: int):
	if char_panel != null:
		char_panel.set_money(gold, bank)
	if dock != null:
		dock.set_gold(gold)

func _oz(v: float) -> String:
	return "%d" % roundi(v) if absf(v - roundf(v)) < 0.005 else "%.1f" % v

func set_soul_cap(soul: int, max_soul: int, free_cap: float, max_cap: float):
	_free_cap = free_cap
	_max_cap = max_cap
	_cap_known = true
	_update_cap_icon()
	if char_panel != null:
		char_panel.set_soul_cap(soul, max_soul, free_cap, max_cap)

func set_exp(exp: int, level: int, percent: float):
	status_exp_bar.max_value = 100
	status_exp_bar.value = percent
	status_exp_bar.tooltip_text = "EXP: %.1f%% tới cấp sau" % percent
	_level = level
	_exp_pct = percent
	_refresh_exp_text()
	spell_panel.set_level(level)
	if auto_panel != null:
		auto_panel.set_level(level)

func _bar_left_label(b: ProgressBar, t: String, sz := 11) -> Label:
	var l := UiKit.lab_raw(t, sz, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 6
	return l

## Thanh skill đang chạy: tên + level (trái), % (giữa). Chỉ hiện skill có % > 0.
func _update_running(items: Array) -> void:
	# items: [[key, "Magic 12", pct], ...]
	var keep := {}
	for it in items:
		var k: String = it[0]
		keep[k] = true
		if not _run_rows.has(k):
			var b := _bar(Color(0.55, 0.25, 0.85), 16.0, "exp")
			b.max_value = 100
			var pc := UiKit.bar_overlay(b, 11)
			var lf := _bar_left_label(b, "")
			run_box.add_child(b)
			_run_rows[k] = [b, lf, pc]
		var r = _run_rows[k]
		r[0].value = it[2]
		r[1].text = it[1]
		r[2].text = "%.1f%%" % it[2]
	for k in _run_rows.keys():
		if not keep.has(k):
			var b = _run_rows[k][0]
			run_box.remove_child(b)
			b.queue_free()
			_run_rows.erase(k)
	# giữ thứ tự theo items
	for i in items.size():
		run_box.move_child(_run_rows[items[i][0]][0], i)

func _refresh_exp_text() -> void:
	status_exp_lv.text = "BASE LV. %d · %.1f%%" % [_level, _exp_pct]
	status_exp_pct.text = "%.1f%%" % _exp_pct

func set_coord(p: Vector2i):
	var t := "X:%d Y:%d" % [p.x, p.y]
	if clock_text.text != t:
		clock_text.text = t

func set_map_name(n: String):
	map_lab.text = n
	map_lab.tooltip_text = n

# loại condition server gửi (gói `conditions`) -> [chữ ngắn, màu]; loại lạ hiện chữ 3 ký tự đầu, màu xám
# (chip chữ chỉ dùng khi CHƯA có icon cond_<loại>.png trong assets/icons/status/)
const COND_CHIP := {
	"haste": ["HST", Color(0.2, 0.75, 0.3)], "paralyze": ["PAR", Color(0.75, 0.2, 0.2)],
	"manashield": ["MS", Color(0.25, 0.45, 0.9)], "regeneration": ["REG", Color(0.3, 0.8, 0.6)],
	"invisible": ["INV", Color(0.5, 0.5, 0.6)], "light": ["LGT", Color(0.9, 0.85, 0.3)],
	"attributes": ["BUF", Color(0.7, 0.5, 0.9)], "pacified": ["PAC", Color(0.8, 0.8, 0.8)],
	"fire": ["FIR", Color(0.95, 0.4, 0.1)], "energy": ["ENG", Color(0.6, 0.4, 0.95)],
	"poison": ["PSN", Color(0.3, 0.7, 0.2)], "bleeding": ["BLD", Color(0.8, 0.1, 0.15)],
	"cursed": ["CRS", Color(0.4, 0.3, 0.4)], "dazzled": ["DZL", Color(0.95, 0.9, 0.6)],
	"freezing": ["FRZ", Color(0.4, 0.8, 0.95)], "drown": ["DRN", Color(0.2, 0.4, 0.8)],
	"feared": ["FEA", Color(0.6, 0.35, 0.6)], "drunk": ["DRK", Color(0.75, 0.6, 0.3)],
	"outfit": ["OUT", Color(0.55, 0.55, 0.55)], "infight": ["FGT", Color(0.7, 0.3, 0.3)],
	"rooted": ["ROT", Color(0.5, 0.4, 0.25)],
}
# tên tiếng Việt hiện trong tooltip icon
const COND_VI := {
	"haste": "Tăng tốc", "paralyze": "Tê liệt (chậm)", "regeneration": "Hồi phục", "manashield": "Khiên mana",
	"invisible": "Tàng hình", "light": "Phát sáng", "attributes": "Tăng chỉ số", "outfit": "Đổi ngoại hình",
	"pacified": "Hòa bình (không đánh được)", "infight": "Đang chiến đấu", "feared": "Sợ hãi", "rooted": "Bị trói chân",
	"drunk": "Choáng / say", "fire": "Đang cháy", "energy": "Bị điện giật", "poison": "Trúng độc", "bleeding": "Chảy máu",
	"cursed": "Bị nguyền", "dazzled": "Chói mắt", "freezing": "Bị đóng băng", "drown": "Đang chết đuối",
}
# Tên file icon theo loại condition. Chuẩn: cond_<loại>.png trong assets/icons/status/ (loại = khóa server gửi).
# Các tên cũ bạn đã đặt (cond_burning, blood, electric, slownstt, status_confused_icon) vẫn nhận làm dự phòng.
const COND_ICON_NAMES := {
	"fire": ["cond_fire", "cond_burning"], "bleeding": ["cond_bleeding", "blood"], "energy": ["cond_energy", "electric"],
	"freezing": ["cond_freezing", "slownstt"], "drunk": ["cond_drunk", "status_confused_icon"],
}

func _cond_icon_names(t: String) -> Array:
	return COND_ICON_NAMES.get(t, ["cond_" + t])

func set_conditions(list: Array):
	for c in _cond_nodes:   # chỉ xóa icon condition cũ (chế độ đánh / Premium / No / Cap / PvP giữ nguyên trong hàng)
		if is_instance_valid(c):
			cond_box.remove_child(c)
			c.queue_free()
	_cond_nodes.clear()
	# server có thể gửi NHIỀU condition cùng loại (vd poison/fire chồng nhiều DoT) -> gộp thành 1 icon mỗi loại, lấy thời gian còn lại lớn nhất
	var merged := {}
	var order: Array = []
	for it in list:
		var tt := str(it.get("t", "?"))
		var lm := int(it.get("left", -1))
		if not merged.has(tt):
			merged[tt] = lm
			order.append(tt)
		elif lm < 0 or int(merged[tt]) < 0:
			merged[tt] = -1
		else:
			merged[tt] = maxi(int(merged[tt]), lm)
	for t in order:
		var left_ms := int(merged[t])
		var nm := str(COND_VI.get(t, t))
		var tip := nm if left_ms < 0 else "%s · còn %d giây" % [nm, ceili(left_ms / 1000.0)]
		var ic := StatusIcon.new()
		var info: Array = COND_CHIP.get(t, [t.left(3).to_upper(), Color(0.5, 0.5, 0.5)])
		ic.setup(_cond_icon_names(t), str(info[0]), info[1])   # có icon PNG thì vẽ icon, chưa có thì ô chữ màu
		ic.set_state(true, tip)
		cond_box.add_child(ic)
		_cond_nodes.append(ic)

var _cond_nodes: Array = []
var food_pill: PanelContainer
var food_lab: Label
var cap_pill: PanelContainer
var cap_lab: Label
var info_row: HBoxContainer   # Food + Capacity: dính sát mép trên khung chat (theo khi chat thu gọn)
var top_row: HBoxContainer   # hàng phía trên hotbar: [Food] [Capacity] ..... [Auto ● ON ⚙] (Auto căn sát phải)
var _food_secs := 0
var _food_t0 := 0
var _food_shown := -1

func _info_pill(txt: String) -> Array:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.105, 0.085, 0.94)
	sb.set_corner_radius_all(15)
	sb.set_border_width_all(2)
	sb.border_color = Color("#a98650")
	sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = SIZE_SHRINK_END   # vừa nội dung, không kéo cao theo hàng
	UiKit.block_world(p)
	var l := UiKit.lab_raw(txt, 11, Color("#efe4cc"))
	l.add_theme_font_override("font", UiKit.bold_font())
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	return [p, l]

func _build_info_pills() -> void:
	var f := _info_pill("Food: 0s")
	food_pill = f[0]
	food_lab = f[1]
	var c := _info_pill("Capacity: --")
	cap_pill = c[0]
	cap_lab = c[1]


var _status_lines: Array = []
var _free_cap := -1.0
var _max_cap := 0.0

func set_status(lines: Array):
	_status_lines = lines
	for ln in lines:
		var t := str(ln)
		if t.begins_with("Cấp độ"):
			_level = int(t.get_slice(":", 1).strip_edges())
			_refresh_exp_text()
		elif t.begins_with("No"):
			# "No: m:ss (food)" -> số giây còn no; 0 = đói
			var rest := t.get_slice(":", 1).strip_edges()
			var mm := int(rest.get_slice(":", 0))
			var ss := int(rest.get_slice(":", 1).get_slice(" ", 0))
			_set_food(mm * 60 + ss)

func _set_food(secs: int) -> void:
	_food_secs = secs
	_food_t0 = Time.get_ticks_msec()
	_refresh_food()

## Food còn lại tính theo giây; client tự đếm lùi giữa 2 lần server báo.
func _refresh_food() -> void:
	if food_lab == null:
		return
	var left_s := maxi(0, _food_secs - int((Time.get_ticks_msec() - _food_t0) / 1000)) if _food_secs > 0 else 0
	if left_s == _food_shown:
		return
	_food_shown = left_s
	food_lab.text = "Food: %ds" % left_s
	food_lab.add_theme_color_override("font_color", Color("#efe4cc") if left_s > 0 else Color("#e0705a"))
	food_pill.tooltip_text = ("No: còn %d:%02d\nĂn thêm food để giữ hồi phục HP/mana." % [left_s / 60, left_s % 60]) if left_s > 0 else "Đói: hết no.\nĂn food để hồi phục HP/mana tự nhiên."

func _update_cap_icon() -> void:
	if not _cap_known:
		return
	cap_lab.text = "Capacity: %.1fz" % maxf(_free_cap, 0.0)
	cap_lab.add_theme_color_override("font_color", Color("#efe4cc") if _free_cap > 0.0 else Color("#e0705a"))
	cap_pill.tooltip_text = "Sức chứa còn: %s oz / %s oz" % [_oz(_free_cap), _oz(_max_cap)] if _free_cap > 0.0 else "Quá tải: hết sức chứa (%s oz).\nVứt bớt đồ hoặc gửi vào Hòm đồ." % _oz(_max_cap)

func set_skills(skills: Dictionary, pcts := {}, maglv := -1, magpct := 0.0):
	_skill_cache = [skills, pcts, maglv, magpct]
	_rebuild_run_bars()
	_set_skills_panel(skills, pcts, maglv, magpct)

func _apply_skill_rows() -> void:
	for k in skill_rows:
		(skill_rows[k] as Control).visible = bool(_bar_on.get(k, true))

func _rebuild_run_bars() -> void:
	if run_box == null or _skill_cache.is_empty():
		return
	var skills: Dictionary = _skill_cache[0]
	var pcts: Dictionary = _skill_cache[1]
	var run := []
	if _bar_on.get("m", false) and int(_skill_cache[2]) >= 0:
		run.append(["m", "Magic %d" % int(_skill_cache[2]), float(_skill_cache[3])])
	for k in ["5", "0", "1", "2", "3", "4"]:
		if _bar_on.get(k, false):
			run.append([k, "%s %d" % [SKILL_NAMES[k], int(skills.get(k, skills.get(int(k), 10)))],
				float(pcts.get(k, pcts.get(int(k), 0.0)))])
	_update_running(run)

const BAR_CFG := "user://skill_rows.cfg"

func _load_bar_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(BAR_CFG) == OK:
		for k in _bar_on.keys():
			_bar_on[k] = bool(c.get_value("bars", k, _bar_on[k]))

func _save_bar_cfg() -> void:
	var c := ConfigFile.new()
	for k in _bar_on.keys():
		c.set_value("bars", k, _bar_on[k])
	c.save(BAR_CFG)

func _toggle_bar_cfg() -> void:
	if bar_cfg_pop != null:
		bar_cfg_pop.visible = not bar_cfg_pop.visible
		if bar_cfg_pop.visible:
			_place_bar_cfg()
		return
	bar_cfg_pop = _panel()   # cùng khung/bo góc với panel Skills
	bar_cfg_pop.z_index = 30
	add_child(bar_cfg_pop)
	var vb := VBoxContainer.new()
	bar_cfg_pop.add_child(vb)
	var hd := HBoxContainer.new()   # header xanh đồng bộ panel Skills
	vb.add_child(hd)
	UiKit.head_sep(hd)
	var ht := UiKit.title("Hiện thanh skill")
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hd.add_child(ht)
	var mc := MarginContainer.new()
	for m in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + m, 6)
	vb.add_child(mc)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	mc.add_child(body)
	var grid := GridContainer.new()   # 2 cột x 4 ô
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	body.add_child(grid)
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	flat.set_corner_radius_all(4)
	flat.content_margin_left = 4
	flat.content_margin_right = 6
	flat.content_margin_top = 3
	flat.content_margin_bottom = 3
	var hov := flat.duplicate() as StyleBoxFlat
	hov.bg_color = UiTheme.accent().lerp(UiTheme.body(), 0.8)
	for k in ["m", "3", "0", "4", "1", "5", "2", "6"]:   # cột trái: Magic Fist Club Sword · cột phải: Axe Dist Shield Fish
		var cb := CheckBox.new()
		cb.text = SKILL_NAMES[k]
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = bool(_bar_on[k])
		cb.custom_minimum_size = Vector2(84, 0)
		for sn in ["normal", "pressed", "focus", "hover_pressed"]:
			cb.add_theme_stylebox_override(sn, flat)
		cb.add_theme_stylebox_override("hover", hov)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			cb.add_theme_color_override(cn, Color("#2a3354"))
		cb.add_theme_font_size_override("font_size", 13)
		cb.toggled.connect(func(on: bool):
			_bar_on[k] = on
			_save_bar_cfg()
			_apply_skill_rows())
		grid.add_child(cb)
	var ok := RowKit.act_btn("Đóng", true, 90, "primary", 26)
	ok.pressed.connect(func(): bar_cfg_pop.visible = false)
	body.add_child(ok)
	_place_bar_cfg()

func _place_bar_cfg() -> void:
	await get_tree().process_frame
	if bar_cfg_pop == null or skills_panel == null:
		return
	var r := skills_panel.get_global_rect()
	bar_cfg_pop.reset_size()
	bar_cfg_pop.global_position = Vector2(r.end.x + 6, r.position.y)

var _skill_cache := []

func _set_skills_panel(skills: Dictionary, pcts := {}, maglv := -1, magpct := 0.0):
	for k in SKILL_NAMES:
		if k == "m":
			if maglv < 0:
				continue
			skill_labs[k][0].text = "Magic"
			skill_labs[k][1].text = str(maglv)
			skill_bars[k].value = magpct
			continue
		var lv = int(skills.get(k, skills.get(int(k), 10)))
		skill_labs[k][0].text = SKILL_NAMES[k]
		skill_labs[k][1].text = str(lv)
		skill_bars[k].value = float(pcts.get(k, pcts.get(int(k), 0.0)))

func set_equip(equip: Dictionary, counts := {}):
	if char_panel != null:
		char_panel.set_equip(equip, counts)

func set_online(on: bool):
	dock.set_online(on)

func set_auto(on: bool):
	auto_btn.set_pressed_no_signal(on)
	auto_btn._apply_tex_tint()

func refresh_battle(creatures: Array, target: String):
	creatures = creatures.slice(0, BATTLE_MAX)   # Main đã sắp gần -> xa
	_battle_cache = creatures
	_battle_target = target
	for c in battle_rows.get_children():
		c.queue_free()
	battle_pager.set_total(creatures.size(), BATTLE_PER_PAGE)
	var page_items := Pager.slice(creatures, battle_pager.page, BATTLE_PER_PAGE)
	for i in page_items.size():
		var e: Dictionary = page_items[i]
		var b := Button.new()
		b.text = "%s [%d]" % [e.get("name", e.get("id", "?")), e.get("hp", 0)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", BATTLE_FONT)
		b.custom_minimum_size = Vector2(0, BATTLE_ROW_H)
		# không viền: nền trong suốt; hover nhẹ; mục tiêu đang chọn = nền xanh nhạt
		var none := StyleBoxEmpty.new()
		none.content_margin_left = 4
		none.content_margin_right = 4
		var hov := StyleBoxFlat.new()
		hov.bg_color = UiTheme.accent_light()
		hov.bg_color.a = 0.6
		hov.set_corner_radius_all(6)
		hov.content_margin_left = 4
		var sel := hov.duplicate() as StyleBoxFlat
		sel.bg_color = UiTheme.accent_mid()
		var is_t: bool = e.get("id") == target
		for st in ["normal", "disabled"]:
			b.add_theme_stylebox_override(st, sel if is_t else none)
		b.add_theme_stylebox_override("hover", sel if is_t else hov)
		b.add_theme_stylebox_override("pressed", sel)
		b.add_theme_stylebox_override("hover_pressed", sel)
		var cid = e.get("id", "")
		b.pressed.connect(target_selected.emit.bind(cid))
		battle_rows.add_child(b)
		if i < page_items.size() - 1:
			battle_rows.add_child(DashLine.new())   # kẻ đứt mờ ngăn cách các quái

func refresh_vip(players: Array):
	_vip_cache = players
	for c in vip_rows.get_children():
		c.queue_free()
	vip_title.text = "VIP · Online (%d)" % players.size()
	vip_pager.set_total(players.size(), VIP_PER_PAGE)
	if players.is_empty():
		var none := UiKit.lab("Chưa có ai online.", 11, UiTheme.muted())
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vip_rows.add_child(none)
		return
	var page_items := Pager.slice(players, vip_pager.page, VIP_PER_PAGE)
	for i in page_items.size():
		var p: Dictionary = page_items[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var nm := UiKit.lab(str(p.get("name", p.get("id", "?"))), 12)
		nm.add_theme_font_override("font", UiKit.bold_font())
		nm.size_flags_horizontal = SIZE_EXPAND_FILL
		nm.clip_text = true
		row.add_child(nm)
		var lv := UiKit.lab("Lv %s" % str(p.get("level", "?")), 11, UiTheme.muted())
		row.add_child(lv)
		vip_rows.add_child(row)
		if i < page_items.size() - 1:
			vip_rows.add_child(DashLine.new())   # kẻ đứt mờ ngăn cách, như danh sách Battle

## Gói `combat_stats`: chí mạng, hút máu/mana, phản của trang bị -> vài dòng dưới các thanh skill (không có chỉ số nào thì ẩn).
func set_combat_stats(m: Dictionary) -> void:
	if combat_lab == null:
		return
	var lines: Array[String] = []
	if float(m.get("crit_chance", 0)) > 0 or float(m.get("crit_damage", 0)) > 0:
		lines.append("Chí mạng: %s%% · +%s%% sát thương" % [_pct(m.get("crit_chance", 0)), _pct(m.get("crit_damage", 0))])
	if float(m.get("life_leech", 0)) > 0:
		lines.append("Hút máu: %s%% sát thương (%s%% khả năng)" % [_pct(m.get("life_leech", 0)), _pct(m.get("life_leech_chance", 0))])
	if float(m.get("mana_leech", 0)) > 0:
		lines.append("Hút mana: %s%% sát thương (%s%% khả năng)" % [_pct(m.get("mana_leech", 0)), _pct(m.get("mana_leech_chance", 0))])
	if float(m.get("reflect_pct", 0)) > 0 or float(m.get("reflect_flat", 0)) > 0:
		var r := ""
		if float(m.get("reflect_pct", 0)) > 0:
			r += "%s%%" % _pct(m.get("reflect_pct", 0))
		if float(m.get("reflect_flat", 0)) > 0:
			r += (" + " if r != "" else "") + "%s (vật lý, đánh gần)" % _pct(m.get("reflect_flat", 0))
		lines.append("Phản sát thương: " + r)
	combat_lab.text = "\n".join(lines)
	combat_lab.visible = not lines.is_empty()


static func _pct(v) -> String:
	var f := float(v)
	return str(int(f)) if is_equal_approx(f, round(f)) else "%.1f" % f


## Gói `blessings` của server: icon Blessing cạnh icon Premium.
func set_events(msg: Dictionary) -> void:
	if vitals != null:
		vitals.set_events(msg.get("rows", []))

func set_blessings(msg: Dictionary) -> void:
	if vitals != null:
		vitals.set_blessings(int(msg.get("count", 0)), str(msg.get("names", "")))

func refresh_backpack(items: Dictionary, inst: Array = []):
	if char_panel != null:
		char_panel.set_inst(inst)   # container trong túi (phải đặt trước set_items: lưới dựng lại ngay)
	if auto_panel != null:
		auto_panel.set_backpack(items)
	if char_panel != null:
		char_panel.set_items(items)   # lưới túi đồ 5x5 + ô chi tiết
	if hotbar != null:
		hotbar.set_backpack(items)  # cập nhật số lượng pot/rune trên các ô hotbar

const LOG_KEEP := 200
const LOG_SLACK := 40   # cho phép dôi 40 dòng rồi mới cắt một lần (cắt = dựng lại cả khung chat)

func add_log(ch: String, bbcode: String):
	lines.append([ch, bbcode])
	if lines.size() > LOG_KEEP + LOG_SLACK:
		while lines.size() > LOG_KEEP:
			lines.pop_front()
		refresh_chat()   # thi thoảng mới dựng lại toàn bộ
		return
	# thường ngày: chỉ nối thêm đúng dòng mới (trước đây mỗi dòng log là xoá + dựng lại 200 dòng BBCode -> giật khi quái chết)
	if ch == channel:
		chat_log.append_text(UiTheme.ink_bbcode(bbcode) + "\n")

func refresh_chat():
	chat_log.clear()
	for ln in lines:
		if ln[0] == channel:
			chat_log.append_text(UiTheme.ink_bbcode(ln[1]) + "\n")


## Icon trạng thái 28x28 (No / Cap): sáng = ổn, tối = đói / quá tải. Có assets/icons/status/<tên>.png thì dùng, chưa có thì ô chữ tạm.
class StatusIcon extends Control:
	signal clicked
	var tex: Texture2D = null
	var glyph := ""
	var accent := Color(0.5, 0.5, 0.5)
	var lit := true

	## icon_name: tên 1 icon, hoặc danh sách tên (thử lần lượt, lấy cái đầu tiên có file).
	func setup(icon_name, p_glyph: String, p_accent: Color) -> void:
		var names: Array = icon_name if icon_name is Array else [icon_name]
		for n in names:
			tex = IconBtn.load_icon(str(n))
			if tex != null:
				break
		glyph = p_glyph
		accent = p_accent
		custom_minimum_size = Vector2(STATUS_ICON, STATUS_ICON)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()

	func set_state(on: bool, tip: String) -> void:
		lit = on
		tooltip_text = tip
		modulate = Color.WHITE if on else Color(0.38, 0.38, 0.4, 1.0)
		queue_redraw()

	func _draw() -> void:
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = accent.darkened(0.2)
		sb.border_color = accent.darkened(0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		draw_string(f, Vector2(0, size.y * 0.5 + 5), glyph, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color.WHITE)
