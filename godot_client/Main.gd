extends Control
## Main: network + state + nối UI. Quy ước Tibia: x+ = đông (phải), y+ = nam (xuống).

const SERVER_CFG := "user://server.cfg"   # nhớ địa chỉ server lần trước
var server_url := "ws://127.0.0.1:7172"

var ws := WebSocketPeer.new()
var connected := false
var connecting := false          # đã gọi connect_to_url, chưa mở xong
var pending_out: Array = []      # gói chờ gửi khi kết nối mở (đăng nhập/đăng ký...)
var ctx_menu: PopupMenu              # menu chuột phải lên người chơi khác (mời party)
var ctx_target := ""
var party_state: Dictionary = {}   # gói `party` mới nhất từ server (P1)
var auto_login: Array = []       # sau register_ok: tự gửi login với [account, password]
var login_screen: LoginScreen
var player_id := "local"
var my_name := "Hero"
var tiles := {}
var kinds := {}
var names := {}
var hps := {}
var stats := {"level": 8, "exp": 4200, "hp": 150}
var backpack := {}
var target := ""
var aim_item := 0              # rune đang ngắm lên ô đất (server gửi `aim`); click trái -> use_on, phải/ESC -> hủy
var auto_mode := false         # trạng thái Auto do SERVER xác nhận (gói auto_state)
var auto_origin := Vector2i(-1, -1)
var clock_acc := 0.0

var world: WorldView
var ui: TibiaUI
var vfx: VfxBridge             # [VFX] cầu nối gói tin -> hiệu ứng vfx_kit (vfx/VfxBridge.gd)
var map_id := "city"
var map_name := "Dream Land"
var my_voc := 4
var my_speed := 0  # tốc độ bước từ gói stats (hiện ở panel Trạng thái)
var death_label: Label
var spell_info := {}          # id spell -> dict (từ gói `spells`), để tô màu hiệu ứng theo element khi cast
var last_cast_element := ""   # element của spell mình vừa cast (D5: màu fx theo element)
var last_cast_t := -99.0
var own_weapon_elem := ""   # [VFX] thuộc tính vũ khí đang cầm (server gửi trong gói equip: ice|fire|energy|earth|death|holy|"")
var last_cast_spell := ""   # [SKIN] id spell mình vừa cast (chọn sprite fx/spell/<id>)
const VOC_NAMES := {1: "Sorcerer", 2: "Druid", 3: "Paladin", 4: "Knight", 5: "Master Sorcerer", 6: "Elder Druid", 7: "Royal Paladin", 8: "Elite Knight", 9: "Monk", 10: "Exalted Monk"}
const VOC_ROOT := {5: 1, 6: 2, 7: 3, 8: 4, 10: 9}   # nghề thăng cấp -> nghề gốc (vocations.xml fromvoc): sprite + lọc spell theo nghề gốc
const NPC_RANGE := 4          # mirror server npc.RANGE (npc.cpp canInteract range 4)
const NPC_COLORS := {"Spell": [0.7, 0.45, 1.0], "Trang bị": [0.85, 0.55, 0.2], "Vật dụng": [0.3, 0.75, 0.4],
	"Potion": [0.9, 0.3, 0.35], "Dịch Chuyển": [0.25, 0.8, 0.95], "Nhà": [0.85, 0.35, 0.3]}   # màu áo NPC theo tên (chỉ để phân biệt, chưa có sprite)
var npc_panel: NpcPanel
var depot_panel: DepotPanel          # Hòm đồ + Bank (click NPC type depot)
var boss_lever_panel: BossLeverPanel   # cần gạt boss + đồng hồ phòng boss (server boss_rooms.py)
var settings_panel: SettingsPanel   # Cài đặt đồ họa (mức Cao/Vừa/Thấp, bật/tắt lớp): phím Z hoặc icon btn_setting trong ActionDock
var miniboss_panel: MiniBossPanel   # Mini boss ngoài map kiểu Ragnarok (server world_bosses.py): icon N trong ActionDock / phím N
var admin_panel: AdminPanel
var admin_btn: Button
var admin_group := 0
var highscore_panel: HighscorePanel   # bảng xếp hạng: icon R trong ActionDock / phím R
var bestiary_panel: BestiaryPanel    # Bestiary + Charm (server bestiary.py): icon L trong ActionDock / phím L
var guild_panel: GuildPanel         # Guild (server guilds.py): phím Q
var friends_panel: FriendsPanel     # Bạn bè + tin nhắn riêng (server social.py): phím J
var hunting_panel: HuntingPanel      # Hunting Task (server hunting.py): icon H trong ActionDock / phím H
var dungeon_panel: DungeonPanel     # Dungeon (server dungeons.py): icon G trong ActionDock / phím G
var dungeon_hud: DungeonHud         # HUD dungeon (do TibiaUI dựng ở cột trái, dưới khung nhân vật)
var dg_chest := {}                  # gói dungeon_chest mới nhất (+ end_at): áp lại lên world mỗi khi vào map boss
var dg_portal := {}                 # gói dungeon_portal mới nhất (+ end_at)
var pending_dchest := false         # click hòm dungeon khi còn xa: tới gần sẽ tự mở
var _dg_status_sent := false        # đã xin dungeon_status sau khi vào game chưa
const DCHEST_RANGE := 2             # mirror config.DUNGEON_CHEST_RANGE
var market_panel: MarketPanel        # Chợ (server market.py): mở từ nút "Chợ" của Hòm đồ hoặc NPC Chợ
var pointshop_panel: PointShopPanel   # NPC Cửa hàng điểm: đổi Hunting Task points / Boss Points (click NPC type pointshop, server points_shop.py)
var house_panel: HousePanel          # NPC Nhà: mua / trả nhà (click NPC type house, server house_npc.py)
var world_map_panel: WorldMapPanel   # bản đồ thế giới (phím M)
var _fx_seen := {}   # [DEBUG] các hằng area_fx đã in
var backpack_inst: Array = []   # container trong túi chính (backpack.inst)
var ground_panel: GroundPanel        # Mở hòm xác / đồ trên đất (server ground.py)
var pending_pile := ""         # hòm vừa click khi còn xa: tới sát sẽ tự mở
const PILE_RANGE := 1          # mirror config.GROUND_PICKUP_RANGE
var train_saver: TrainSaver       # nút + màn tối "tiết kiệm pin" khi tập bù nhìn (TrainSaver.gd)
var pending_post := ""         # bù nhìn tập đánh vừa click khi còn xa: tới sát sẽ tự bắt đầu tập
var pending_npc := ""         # NPC vừa click khi còn xa: tới gần sẽ tự mở shop

func _ready():
	UiSkin.apply(get_tree().root)   # [SKIN] theme toàn cục (font/nút/panel từ assets/); chưa có asset thì không đổi gì
	if OS.is_debug_build():
		UiAssets.print_report()   # [SKIN] báo asset đã nhận trong Output
	world = $World
	ui = $UI
	vfx = VfxBridge.new(world)   # [VFX] lớp hiệu ứng nằm trong WorldView, tự cuộn/zoom theo thế giới
	add_child(vfx)
	ui.build()
	_build_fps_label()
	train_saver = TrainSaver.new()
	add_child(train_saver)
	train_saver.setup(world, ui)
	train_saver.saver_requested.connect(func(): _send({"op": "train_saver", "on": true}))
	train_saver.stop_requested.connect(func(): _send({"op": "train_stop"}))
	npc_panel = NpcPanel.new()
	ui.add_child(npc_panel)
	npc_panel.build()
	npc_panel.buy_item.connect(func(nid, iid, n): _send({"op": "npc_buy", "id": nid, "item": iid, "n": n}))
	npc_panel.buy_spell.connect(func(nid, sp): _send({"op": "npc_buy", "id": nid, "spell": sp}))
	npc_panel.sell_item.connect(func(nid, iid, n): _send({"op": "npc_sell", "id": nid, "item": iid, "n": n}))
	npc_panel.sell_inst.connect(func(nid, u): _send({"op": "npc_sell_inst", "id": nid, "uid": u}))
	world_map_panel = WorldMapPanel.new()
	ui.add_child(world_map_panel)
	world_map_panel.build()
	world_map_panel.need_data.connect(func(): _send({"op": "world_map"}))
	ui.secure_toggled.connect(func(on: bool): _send({"op": "pvp_secure", "on": on}))   # Secure mode (map PvP mở)
	ui.map_pressed.connect(func(): world_map_panel.toggle())   # ô M trong ActionDock
	npc_panel.promote.connect(func(nid): _send({"op": "npc_promote", "id": nid}))
	npc_panel.bless.connect(func(nid): _send({"op": "npc_bless", "id": nid}))   # NPC Blessing: mua mảnh của NPC này   # NPC Promotion
	npc_panel.travel.connect(func(nid, mp): _send({"op": "npc_travel", "id": nid, "map": mp}))   # NPC Dịch Chuyển
	npc_panel.closed.connect(func(nid): _send({"op": "npc_close", "id": nid}))
	depot_panel = DepotPanel.new()   # Hòm đồ kiêm Bank: gửi/lấy đồ + gửi/rút tiền (server depot.py)
	ui.add_child(depot_panel)
	depot_panel.build()
	depot_panel.put_item.connect(func(nid, iid, n): _send({"op": "depot_put", "id": nid, "item": iid, "n": n}))
	depot_panel.take_item.connect(func(nid, iid, n): _send({"op": "depot_take", "id": nid, "item": iid, "n": n}))
	depot_panel.put_gold.connect(func(nid, n): _send({"op": "depot_gold_put", "id": nid, "n": n}))
	depot_panel.take_gold.connect(func(nid, n): _send({"op": "depot_gold_take", "id": nid, "n": n}))
	depot_panel.closed.connect(func(nid): _send({"op": "depot_close", "id": nid}))
	depot_panel.put_inst.connect(func(nid, u): _send({"op": "depot_put_inst", "id": nid, "uid": u}))
	depot_panel.take_inst.connect(func(nid, idx): _send({"op": "depot_take_inst", "id": nid, "idx": idx}))
	depot_panel.market_requested.connect(func(nid): _send({"op": "market_open", "id": nid}))
	market_panel = MarketPanel.new()
	ui.add_child(market_panel)
	market_panel.build()
	market_panel.request.connect(func(m): _send(m))
	market_panel.closed.connect(func(nid): _send({"op": "npc_close", "id": nid}))
	pointshop_panel = PointShopPanel.new()
	ui.add_child(pointshop_panel)
	pointshop_panel.build()
	pointshop_panel.buy.connect(func(nid, iid, n): _send({"op": "pshop_buy", "id": nid, "item": iid, "n": n}))
	pointshop_panel.closed.connect(func(nid): _send({"op": "npc_close", "id": nid}))
	hunting_panel = HuntingPanel.new()
	ui.add_child(hunting_panel)
	hunting_panel.build()
	hunting_panel.request.connect(func(m): _send(m))
	ui.hunt_pressed.connect(func(): hunting_panel.toggle())
	dungeon_panel = DungeonPanel.new()
	ui.add_child(dungeon_panel)
	dungeon_panel.build()
	dungeon_panel.request.connect(func(m): _send(m))
	ui.dungeon_pressed.connect(func(): dungeon_panel.toggle())
	dungeon_hud = ui.dungeon_hud   # HUD do TibiaUI dựng trong cột trái (ngay dưới khung nhân vật)
	dungeon_hud.request.connect(func(m): _send(m))
	friends_panel = FriendsPanel.new()
	ui.add_child(friends_panel)
	friends_panel.build()
	friends_panel.request.connect(func(m): _send(m))
	guild_panel = GuildPanel.new()
	ui.add_child(guild_panel)
	guild_panel.build()
	guild_panel.request.connect(func(m): _send(m))
	guild_panel.invites_changed.connect(func(n): ui.set_guild_invites(n))
	guild_panel.membership_changed.connect(func(on): ui.set_guild_enabled(on))
	ui.guild_pressed.connect(func(): guild_panel.toggle())
	ui.friends_pressed.connect(func(): friends_panel.toggle())   # ô J trong ActionDock (trước đây thiếu nối -> bấm icon không mở panel)
	highscore_panel = HighscorePanel.new()
	ui.add_child(highscore_panel)
	highscore_panel.build()
	highscore_panel.request.connect(func(m): _send(m))
	ui.highscores_pressed.connect(func(): highscore_panel.toggle())
	admin_panel = AdminPanel.new()
	ui.add_child(admin_panel)
	admin_panel.build()
	admin_panel.request.connect(func(m): _send(m))
	admin_btn = Button.new()
	admin_btn.text = "ADMIN"
	admin_btn.visible = false
	admin_btn.focus_mode = Control.FOCUS_NONE
	admin_btn.position = Vector2(8, 70)
	admin_btn.size = Vector2(64, 26)
	admin_btn.add_theme_font_size_override("font_size", 12)
	admin_btn.pressed.connect(func(): admin_panel.toggle())
	ui.add_child(admin_btn)
	bestiary_panel = BestiaryPanel.new()
	ui.add_child(bestiary_panel)
	bestiary_panel.build()
	bestiary_panel.request.connect(func(m): _send(m))
	ui.bestiary_pressed.connect(func(): bestiary_panel.toggle())
	settings_panel = SettingsPanel.new()
	ui.add_child(settings_panel)
	settings_panel.build()
	settings_panel.changed.connect(_apply_gfx)
	ui.dock.action.connect(func(id: String): if id == "setting": settings_panel.toggle())   # icon btn_setting trong Panel nút (ActionDock)
	_apply_gfx(settings_panel.cfg)   # nạp cài đặt đồ họa đã lưu
	miniboss_panel = MiniBossPanel.new()
	ui.add_child(miniboss_panel)
	miniboss_panel.build()
	miniboss_panel.request.connect(func(m): _send(m))
	ui.wboss_pressed.connect(func(): miniboss_panel.toggle())
	ui.battle_panel.visibility_changed.connect(func(): if ui.battle_panel.visible: _push_battle())
	boss_lever_panel = BossLeverPanel.new()
	ui.add_child(boss_lever_panel)
	boss_lever_panel.build()
	boss_lever_panel.request.connect(func(m): _send(m))
	ui.char_panel.cont_put.connect(func(u, iid, n): _send({"op": "cont_put", "uid": u, "item": iid, "n": n}))
	ui.char_panel.cont_take.connect(func(u, iid, n): _send({"op": "cont_take", "uid": u, "item": iid, "n": n}))
	ui.char_panel.cont_move.connect(func(u, to): _send({"op": "cont_move", "uid": u, "to": to}))
	ui.char_panel.open_container.connect(func(u): _send({"op": "cont_open", "uid": u}))
	ui.char_panel.throw_container.connect(func(u): _send({"op": "ground_throw", "from": "container", "uid": u}))
	ground_panel = GroundPanel.new()   # hòm xác quái: nhặt từng slot / nhặt hết
	ui.add_child(ground_panel)
	ground_panel.build()
	ground_panel.take.connect(func(pid, slot, iid): _send({"op": "ground_take", "id": pid, "slot": slot, "item": iid}))
	ground_panel.take_all.connect(func(pid): _send({"op": "ground_take_all", "id": pid}))
	ground_panel.closed.connect(func(pid): _send({"op": "ground_close", "id": pid}))
	ground_panel.take_pack.connect(func(pid, idx): _send({"op": "ground_take_pack", "id": pid, "idx": idx}))
	house_panel = HousePanel.new()   # NPC Nhà: danh sách nhà của thành phố + Mua / Trả nhà (server house_npc.py)
	ui.add_child(house_panel)
	house_panel.build()
	house_panel.buy_house.connect(func(nid, hid): _send({"op": "house_buy", "id": nid, "house": hid}))
	house_panel.leave_house.connect(func(nid, hid): _send({"op": "house_leave", "id": nid, "house": hid}))
	house_panel.guest_add.connect(func(nid, hid, nm): _send({"op": "house_guest_add", "id": nid, "house": hid, "name": nm}))
	house_panel.guest_del.connect(func(nid, hid, nm): _send({"op": "house_guest_del", "id": nid, "house": hid, "name": nm}))
	house_panel.closed.connect(func(nid): _send({"op": "house_close", "id": nid}))
	_register_ui_blockers()
	ui.centre_pressed.connect(_on_centre)
	ui.logout_pressed.connect(_on_logout)
	ui.fight_pressed.connect(func(mode): _send({"op": "fight", "mode": mode}))
	ui.vip_pressed.connect(_on_vip)
	ui.target_selected.connect(set_target)
	ui.use_pressed.connect(func(iid): _send({"op": "use", "item": iid, "aim": Input.is_key_pressed(KEY_SHIFT)}))   # Shift+rune hồi máu: ngắm để hồi summon
	ui.unequip_pressed.connect(func(slot): _send({"op": "unequip", "slot": slot}))
	ui.throw_pressed.connect(func(iid, n): _send({"op": "ground_throw", "from": "backpack", "item": iid, "n": n}))   # Ném bỏ xuống ô dưới chân
	ui.char_panel.throw_equip.connect(func(slot, n): _send({"op": "ground_throw", "from": "equip", "slot": slot, "n": n}))   # chuột phải ô trang bị -> Ném bỏ
	ui.chat_sent.connect(_on_chat)
	ui.party_action.connect(func(op: String, args: Dictionary):
		var m := {"op": op}
		m.merge(args)
		_send(m))
	ctx_menu = PopupMenu.new()
	add_child(ctx_menu)
	ctx_menu.id_pressed.connect(func(mid: int):
		if mid == 0 and ctx_target != "":
			_send({"op": "party_invite", "name": str(names.get(ctx_target, ""))}))
	ui.learn_pressed.connect(func(sid): _send({"op": "learn", "spell": sid}))
	ui.cast_pressed.connect(_on_cast_spell)
	ui.summon_list_needed.connect(func(): _send({"op": "summon_list"}))
	ui.auto_toggled.connect(_on_auto)
	ui.chase_toggled.connect(_on_chase_toggled)   # đuổi theo / đứng im
	ui.auto_cfg_changed.connect(func(c: Dictionary): _send({"op": "auto_cfg", "cfg": c}))
	ui.auto_panel.loot_cfg_changed.connect(func(c: Dictionary): _send({"op": "loot_cfg", "cfg": c}))   # Auto Loot (server autoloot.py)
	ui.auto_panel.loot_catalog_requested.connect(func(t: String): _send({"op": "loot_catalog", "tab": t}))
	login_screen = LoginScreen.new()
	add_child(login_screen)   # vẽ trên cùng (node cuối cùng), chặn chuột tới game bên dưới
	var from_link := LoginScreen.server_from_url()   # ?server=... trên link web ưu tiên hơn địa chỉ đã nhớ
	login_screen.set_server(from_link if from_link != "" else _load_server_text())
	login_screen.login_requested.connect(func(a, p): _queue({"op": "login", "account": a, "password": p}))
	login_screen.register_requested.connect(func(a, p):
		auto_login = [a, p]
		_queue({"op": "register", "account": a, "password": p}))
	login_screen.create_requested.connect(func(slot, n, v): _queue({"op": "create_char", "slot": slot, "name": n, "vocation": v}))
	login_screen.delete_requested.connect(func(slot, p): _queue({"op": "delete_char", "slot": slot, "password": p}))
	login_screen.enter_requested.connect(func(slot): _queue({"op": "enter", "slot": slot}))
	get_viewport().size_changed.connect(_layout)
	_layout()
	if Mobile.is_mobile():
		_setup_mobile()
	_place(player_id, Vector2i(20, 20), "player")
	_push_top()
	ui.add_log("server", "Đăng nhập tài khoản và chọn nhân vật để vào game.")

## Gửi gói tới server; chưa kết nối thì xếp hàng rồi mở kết nối (cờ `connecting` tránh mở 2 lần).
func _queue(msg: Dictionary) -> void:
	if connected and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(msg))
		return
	pending_out.append(msg)
	if not connecting and ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_connect()

## Bản web trên điện thoại / máy tính bảng: cần điều khiển ảo + nút zoom + phóng giao diện (xem MobileLayer.gd).
var touch_dir := Vector2i.ZERO   # hướng đi từ cần điều khiển ảo (0,0 = thả)
var mobile_layer: MobileLayer

func _setup_mobile() -> void:
	mobile_layer = MobileLayer.new()
	add_child(mobile_layer)
	mobile_layer.setup(self)
	Mobile.install_text_assist(get_tree())   # bàn phím ảo + nút Dán trên Safari (iPad/iPhone)

func _layout():
	var vp = get_viewport_rect().size
	# view_size (trừ 190 đáy) chỉ để canh tâm camera; world VẼ và NHẬN CLICK trên toàn màn hình (full_size) —
	# trước đây click bị chặn ở dải đáy (vy >= view_size.y) dù map vẫn vẽ ở đó. Panel UI tự chặn click của chính nó.
	world.view_size = Vector2(vp.x, vp.y - 190)
	world.full_size = vp
	world.queue_redraw()

func _load_server_text() -> String:
	var f := FileAccess.open(SERVER_CFG, FileAccess.READ)
	if f == null:
		return ""
	return f.get_line().strip_edges()

func _save_server_text(t: String) -> void:
	var f := FileAccess.open(SERVER_CFG, FileAccess.WRITE)
	if f != null:
		f.store_line(t)

func _connect():
	connecting = true
	server_url = login_screen.get_server_url()
	_save_server_text(server_url.trim_prefix("ws://").trim_prefix("wss://"))
	# Gói map có decor lớn (cây, đường lát...) có thể > 64KB (mặc định) -> nâng bộ đệm
	ws.inbound_buffer_size = 4 * 1024 * 1024
	ws.outbound_buffer_size = 1024 * 1024
	ws.max_queued_packets = 4096
	if ws.connect_to_url(server_url) != OK:
		connecting = false
		pending_out.clear()
		login_screen.show_login("Không kết nối được máy chủ (%s)." % server_url)

func _process(dt):
	_update_fps(dt)
	_held_move(dt)   # giữ phím đi = đi liên tục
	ui.dock.set_lit("hunt", hunting_panel.visible)
	ui.dock.set_lit("dungeon", dungeon_panel.visible)
	ui.dock.set_lit("bestiary", bestiary_panel.visible)
	ui.dock.set_lit("highscores", highscore_panel.visible)
	ui.dock.set_lit("setting", settings_panel.visible)
	ui.dock.set_lit("wboss", miniboss_panel.visible)   # ô L sáng viền khi panel Bestiary đang mở
	# arena AUTO: hiện khi Auto bật hoặc khi đang mở panel cấu hình (xem trước kích thước).
	# Chase TẮT (đi tay): vùng săn bám theo người chơi (server neo lại mỗi tick); chase BẬT: neo ở điểm xuất phát server gửi.
	var arena_o := auto_origin
	if auto_mode and not ui.chase_btn.button_pressed and tiles.has(player_id):
		arena_o = tiles[player_id]
	world.auto_origin = arena_o if auto_mode else Vector2i(-1, -1)
	world.auto_range = float(ui.auto_panel.cfg["radius"]) if (auto_mode or ui.auto_panel.visible) else 0.0
	ws.poll()
	ui.set_coord(tiles.get(player_id, Vector2i.ZERO))   # tọa độ nhân vật (thay giờ) dưới minimap
	var state = ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not connected:
			connected = true
			connecting = false
			ui.set_online(true)
			ui.add_log("server", "Connected!")
		while not pending_out.is_empty():
			ws.send_text(JSON.stringify(pending_out.pop_front()))
		while ws.get_available_packet_count() > 0:
			var msg = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if msg is Dictionary:
				_handle(msg)
	elif state == WebSocketPeer.STATE_CLOSED:
		if connected:
			connected = false
			train_saver.force_off()
			ui.set_online(false)
			ui.add_log("server", "[i]Mất kết nối với máy chủ.[/i]")
			pending_out.clear()
			login_screen.show_login("Mất kết nối với máy chủ.")
		elif connecting:
			connecting = false   # mở kết nối thất bại
			pending_out.clear()
			login_screen.show_login("Không kết nối được máy chủ (%s)." % server_url)
		elif not pending_out.is_empty():
			_connect()           # đang chờ gửi gói sau khi đóng kết nối cũ

# ---------- exp (port player.cpp:4207) ----------

static func exp_for_level(lv: int) -> int:
	return (((lv - 6) * lv + 17) * lv - 12) / 6 * 100

static func exp_percent(exp: int, lv: int) -> float:
	var cur = exp_for_level(lv)
	var nxt = exp_for_level(lv + 1)
	if nxt <= cur:
		return 0.0
	return clampf(float(exp - cur) / float(nxt - cur) * 100.0, 0.0, 100.0)

static func max_hp_for(lv: int) -> int:
	return 150 + 15 * maxi(0, lv - 8)

# ---------- network ----------

func _send(msg: Dictionary):
	if connected:
		ws.send_text(JSON.stringify(msg))

var _dead_tile := {}   # id quái vừa chết -> ô (cho chữ Loot nổi)
var _loot_tile := Vector2i.ZERO
var _loot_tile_t := -100.0

func _handle(msg: Dictionary):
	if msg.get("names") is Dictionary:
		TibiaUI.merge_names(msg["names"])  # tên item từ server, nạp trước khi vẽ túi/đồ mặc/loot
	match msg.get("op", ""):
		"register_ok":
			if auto_login.size() == 2:   # tài khoản vừa tạo -> đăng nhập luôn
				_queue({"op": "login", "account": auto_login[0], "password": auto_login[1]})
				auto_login = []
		"login_err":
			auto_login = []
			login_screen.show_error(str(msg.get("text", "Đăng nhập thất bại.")))
		"char_err":
			login_screen.show_error(str(msg.get("text", "Lỗi.")))
		"chars":
			market_panel.hide_silent()   # về màn chọn nhân vật / đổi tài khoản: bỏ dữ liệu Chợ cũ
			market_panel.reset()
			hunting_panel.hide_silent()
			hunting_panel.reset()
			dungeon_panel.hide_silent()
			dungeon_panel.reset()
			dungeon_hud.reset()
			_dg_reset()
			friends_panel.hide_silent()
			friends_panel.reset()
			guild_panel.hide_silent()
			guild_panel.reset()
			world.emblem.clear()
			ui.set_guild_enabled(false)
			ui.set_party_chat_enabled(false)
			bestiary_panel.hide_silent()
			bestiary_panel.reset()
			highscore_panel.hide_silent()
			highscore_panel.reset()
			admin_panel.hide_silent()
			admin_panel.reset()
			boss_lever_panel.hide_silent()
			miniboss_panel.hide_silent()
			miniboss_panel.reset()
			login_screen.show_chars(int(msg.get("slots", 5)), msg.get("chars", []))
		"hello":
			admin_group = int(msg.get("admin", 0))
			admin_btn.visible = admin_group >= 4
			friends_panel.set_friends(msg.get("friends", {}))
			var hg = msg.get("guild", {})
			if hg is Dictionary:
				guild_panel.set_hello(hg)
			market_panel.hide_silent()
			ui.set_pvp_fight(false)
			world.skull.clear()
			world.prot.clear()
			ui.set_my_skull(0)
			ui.set_unjustified({})
			var hsk = msg.get("skull", {})
			if hsk is Dictionary:
				ui.set_secure_cfg(bool(hsk.get("secure", true)), bool(hsk.get("secure_enforced", true)))
			market_panel.reset()
			hunting_panel.hide_silent()
			hunting_panel.reset()
			dungeon_panel.hide_silent()
			dungeon_panel.reset()
			dungeon_hud.reset()
			_dg_reset()
			friends_panel.hide_silent()
			friends_panel.reset()
			guild_panel.hide_silent()
			guild_panel.reset()
			world.emblem.clear()
			ui.set_guild_enabled(false)
			ui.set_party_chat_enabled(false)
			bestiary_panel.hide_silent()
			bestiary_panel.reset()
			highscore_panel.hide_silent()
			highscore_panel.reset()
			admin_panel.hide_silent()
			admin_panel.reset()
			boss_lever_panel.hide_silent()
			miniboss_panel.hide_silent()
			miniboss_panel.reset()
			login_screen.hide_screen()
			var new_id = str(msg["id"])
			# xóa marker demo "local" + các player cũ (tránh ma xanh đứng yên,
			# server sẽ gửi lại spawn cho player còn online ngay sau hello)
			for pid in tiles.keys():
				if kinds.get(pid) == "player":
					_remove(pid)
			player_id = new_id
			my_name = str(msg.get("name", new_id))
			ui.party_panel.my_id = new_id
			dungeon_panel.my_id = new_id
			ui.party_panel.invites.clear()
			ui.set_party({"id": null, "members": [], "invites": []})   # vào game mới: chưa ở party
			my_voc = int(msg.get("vocation", 4))
			world.vocations[new_id] = int(VOC_ROOT.get(my_voc, my_voc))   # animation theo vocation (VocSprite.SPECS)
			target = ""
			stats = {"level": msg.get("level", 8), "exp": msg.get("exp", 0), "hp": msg.get("hp", 150),
				"max_hp": msg.get("max_hp", max_hp_for(int(msg.get("level", 8))))}
			_place(player_id, Vector2i(int(msg.get("x", 100)), int(msg.get("y", 100))), "player")
			ui.has_premium = bool(msg.get("premium", false))
			_push_stats()
			_push_top()
			_push_status(msg)
			ui.set_mana(int(msg.get("mana", 0)), int(msg.get("max_mana", 1)))
			ui.set_skills(msg.get("skills", {}), msg.get("skill_pct", {}),
				int(msg.get("maglevel", 0)), float(msg.get("mag_pct", 0.0)))
			ui.set_equip(msg.get("equip", {}))
			ui.set_fight(str(msg.get("fight", "attack")))
			ui.set_chase(bool(msg.get("chase", true)))
			ui.add_log("server", "You are " + player_id)
			ui.set_conditions([])
			auto_mode = false
			auto_origin = Vector2i(-1, -1)
			if msg.get("auto") is Dictionary:
				ui.set_auto_info(msg["auto"])   # potion, giới hạn, cấu hình Auto đã lưu
			ui.apply_auto_state({"on": false})
			if msg.get("loot") is Dictionary:   # cấu hình Auto Loot đã lưu
				if msg["loot"].get("names") is Dictionary:
					TibiaUI.merge_names(msg["loot"]["names"])
				ui.auto_panel.set_loot_info(msg["loot"])
		"loot_state":
			ui.auto_panel.set_loot_state(msg.get("cfg", {}))   # `names` ở gói này đã được nạp ở đầu _handle
		"loot_catalog":
			ui.auto_panel.set_loot_catalog(str(msg.get("tab", "")), msg.get("items", []))
		"chase":
			ui.set_chase(bool(msg.get("on", true)))
			if bool(msg.get("on", true)):
				world.dest = Vector2i(-1, -1)   # đuổi theo bật: bỏ dấu move cũ
		"guild":
			guild_panel.me = my_name
			guild_panel.set_guild(msg)
		"guild_invite":
			ui.add_log("local", "[color=#5fe0d0][Guild] %s mời bạn vào guild %s.[/color] Mở bảng Guild (Q) để vào hoặc từ chối." % [_esc(str(msg.get("from", "?"))), _esc(str(msg.get("guild", "?")))])
			guild_panel.request.emit({"op": "guild_info"})
		"guild_say":
			guild_panel.add_say(msg)
			ui.guild_line("[color=#5fe0d0]%s:[/color] %s" % [_esc(str(msg.get("from", "?"))), _esc(str(msg.get("text", "")))])
		"guild_member":
			guild_panel.set_member_online(int(msg.get("char_id", -1)), bool(msg.get("online", false)))
		"guild_emblem":
			var eid := str(msg.get("id", ""))
			var em := int(msg.get("emblem", 0))
			if em > 0:
				world.emblem[eid] = {"e": em, "guild": str(msg.get("guild", "")), "nick": str(msg.get("nick", "")), "icon": int(msg.get("icon", 0))}
			else:
				world.emblem.erase(eid)
		"skull":
			# skull của `id` NHƯ MÌNH THẤY (server skulls.py): vẽ cạnh tên; id = mình thì cập nhật icon trong hàng trạng thái
			var sid := str(msg.get("id", ""))
			var sk := int(msg.get("skull", 0))
			if sk > 0:
				world.skull[sid] = sk
			else:
				world.skull.erase(sid)
			if sid == player_id:
				ui.set_my_skull(sk)
			world.queue_redraw()
		"unjustified":
			ui.set_unjustified(msg)   # điểm kill trái luật ngày/tuần/tháng + skull thật + số ngày còn lại
		"pvp_secure":
			ui.set_secure(bool(msg.get("on", true)))
		"pvp_prot":
			var psecs := float(msg.get("secs", 0.0))
			var pid2 := str(msg.get("id", ""))
			if psecs > 0.0:
				world.prot[pid2] = Time.get_ticks_msec() / 1000.0 + psecs
			else:
				world.prot.erase(pid2)
			world.queue_redraw()
		"pvp_kill":
			var kid := str(msg.get("killer", ""))
			var vid := str(msg.get("victim", ""))
			if kid != player_id and vid != player_id:   # liên quan tới mình thì server đã gửi msg riêng ("You killed X")
				var ass: Array = msg.get("assists", [])
				ui.add_log("server", "[color=#ff8a70]%s đã hạ gục %s%s.[/color]" % [_cname(kid), _cname(vid), (" (cùng với " + ", ".join(ass) + ")") if not ass.is_empty() else ""])
		"pvp_fight":
			ui.set_pvp_fight(bool(msg.get("on", false)), float(msg.get("secs", 0.0)))   # đang giao tranh PvP: icon trong panel Trạng thái
		"auto_target":
			# server (Auto) tự chọn/bỏ target: cập nhật thanh target + viền chọn, KHÔNG gửi lại lệnh attack
			target = str(msg.get("id", ""))
			_push_world()
			_push_battle()
			_push_target()
		"auto_state":
			var on_now := bool(msg.get("on", false))
			if on_now != auto_mode:
				ui.add_log("server", "[i]AUTO %s.[/i]" % ("BẬT" if on_now else "TẮT"))
			auto_mode = on_now
			var ao = msg.get("origin")
			auto_origin = Vector2i(int(ao[0]), int(ao[1])) if (ao is Array and ao.size() >= 2) else Vector2i(-1, -1)
			ui.apply_auto_state(msg)
		"spawn":
			world.set_invisible(str(msg["id"]), bool(msg.get("invisible", false)))
			if msg.has("vocation"):
				world.vocations[str(msg["id"])] = int(VOC_ROOT.get(int(msg["vocation"]), int(msg["vocation"])))   # net.pub gửi vocation cho người chơi khác (14/10/2026)
			_place(str(msg["id"]), Vector2i(int(msg["x"]), int(msg["y"])),
				str(msg.get("kind", "player")), str(msg.get("name", "")),
				int(msg.get("hp", 1)), int(msg.get("max_hp", 1)))
			world.sleeping[str(msg["id"])] = bool(msg.get("sleeping", false))   # người đang ngủ trên giường (server beds.py)
			if str(msg.get("kind", "player")) == "creature":
				vfx.on_creature_spawn(str(msg["id"]))   # [VFX] quái xuất hiện: vòng ma thuật + nổ (bỏ qua loạt spawn lúc vừa vào map)
			if msg.has("harmony"):   # Monk: linh cầu Harmony có sẵn lúc spawn
				world.set_harmony(str(msg["id"]), int(msg["harmony"]), int(msg.get("virtue", 0)))
			if msg.has("party"):
				world.party_of[str(msg["id"])] = int(msg["party"])               # cờ party (server party.py)
				world.party_leader[str(msg["id"])] = bool(msg.get("party_leader", false))
			else:
				world.party_of.erase(str(msg["id"]))
				world.party_leader.erase(str(msg["id"]))
			if str(msg.get("kind", "")) == "npc":
				world.set_look(str(msg["id"]), NPC_COLORS.get(str(msg.get("name", "")), [0.6, 0.6, 0.7]), null)
				world.npc_types[str(msg["id"])] = str(msg.get("npc_type", ""))   # "depot" -> WorldView vẽ rương
				world.npc_sprites[str(msg["id"])] = str(msg.get("sprite", ""))   # id sprite NPC (npc_01..npc_16); rỗng = hình khối cũ
				world.npc_titles[str(msg["id"])] = str(msg.get("title", ""))     # chức danh hiện dưới tên
			if msg.has("color") or msg.has("size"):  # tùy chọn (PROTOCOL §Làn D, đề xuất cho làn B)
				world.set_look(str(msg["id"]), msg.get("color", null), msg.get("size", null))
		"harmony":
			# Monk: số linh cầu Harmony (0..5) + Virtue (màu cầu) của 1 người chơi; WorldView vẽ cầu xoay trên đầu
			world.set_harmony(str(msg.get("id", "")), int(msg.get("n", 0)), int(msg.get("virtue", 0)))
		"sleep":
			# người chơi lên/xuống giường (server beds.py): vẽ Zzz; chính mình ngủ thì nhắc cách thức dậy
			var sid := str(msg.get("id", ""))
			var son := bool(msg.get("on", false))
			world.sleeping[sid] = son
			world.queue_redraw()
			if sid == player_id:
				ui.add_log("server", "Bạn đang ngủ: hồi HP/mana nhanh, cộng Soul. Bấm di chuyển để thức dậy." if son else "Bạn đã thức dậy.")
		"invisible":
			# condition tàng hình (utana vid, chiêu `invisible` của quái): ẩn/hiện sprite + bỏ/khôi phục khỏi Battle
			world.set_invisible(str(msg.get("id", "")), bool(msg.get("on", false)))
			_push_battle()
		"move", "creature_move":
			var mid := str(msg["id"])
			if msg.has("ms"):
				# MỌI thực thể (người chơi / quái / NPC): thời lượng 1 bước do server gửi -> WorldView trượt + quẫy chân đúng nhịp, KHÔNG tự đo
				# lại từ khoảng cách giữa 2 gói (nhạy jitter mạng -> lúc nhanh lúc chậm). Gói dịch chuyển (giường, hồi sinh, bị đuổi khỏi nhà...)
				# không có `ms` -> giữ nguyên step_dur cũ.
				world.set_step_ms(mid, float(msg["ms"]) / 1000.0)
			_move_mark(mid, Vector2i(int(msg["x"]), int(msg["y"])))
		"say":
			ui.add_log("local", "[color=#5fb0ff]%s:[/color] %s" % [msg.get("name", msg.get("id", "?")), _esc(str(msg.get("text", "")))])
		"party":
			party_state = msg
			ui.set_party(msg)
		"party_invite":
			ui.party_panel.add_invite(int(msg.get("party", 0)), str(msg.get("from", "?")), int(msg.get("ttl", 120)))
			ui.add_log("server", "[color=#ffd060]%s mời bạn vào party. Gõ /p accept để vào, /p decline để từ chối (hết hạn sau %d giây).[/color]" % [_esc(str(msg.get("from", "?"))), int(msg.get("ttl", 0))])
		"party_invite_end":
			ui.party_panel.end_invite(int(msg.get("party", 0)))
		"party_say":
			ui.party_line("[color=#7fe08a]%s:[/color] %s" % [_esc(str(msg.get("from", "?"))), _esc(str(msg.get("text", "")))])
		"effect":
			var eid = str(msg.get("id", "?"))
			var dmg = int(msg.get("dmg", 0))
			var ek = str(msg.get("kind", "hit"))
			var efrom := _id_str(msg.get("from", ""))   # hút máu: `from` có thể rỗng/null (không có "người chữa")
			var crit := bool(msg.get("crit", false))
			var leech := bool(msg.get("leech", false))      # hồi máu do hút máu: số nhỏ
			var reflect := bool(msg.get("reflect", false))  # đòn phản sát thương      # đòn chí mạng (gói thứ hai của đòn có nguyên tố cũng mang crit)
			if ek == "death":
				world.mark_dead(eid)   # animation nằm gục
				_hit_fx(eid, "death")
				# chỉ báo chết, không có số sát thương (server đã gửi `move` về đền + `stats` ngay sau)
				if eid == player_id:
					ui.add_log("server", "[color=red]You are dead.[/color]")
					_show_death()
			elif ek == "mana_leech":
				# hút mana (chỉ gửi cho người hút): số xanh NHỎ, không log, không nháy
				if tiles.has(eid):
					_float_dmg(eid, dmg, "mana_leech")
			elif ek == "mana":
				_battle_log("mana", eid, efrom, dmg, "manadrain")
				# mana shield nuốt sát thương: số xanh, không nháy trắng (A5)
				if tiles.has(eid):
					_float_dmg(eid, dmg, "mana")
					_hit_fx(eid, "mana")
			else:
				_battle_log(ek, eid, efrom, dmg, str(msg.get("dtype", "physical")), crit, reflect)   # tab Battle: tên quái cụ thể
				if tiles.has(eid) and bool(msg.get("extra", false)):
					# số phụ của cùng một đòn (phần nguyên tố đi sau phần vật lý): chỉ hiện số (chí mạng thì số to/vàng), không lặp nháy/animation/VFX
					_float_dmg(eid, dmg, ek, str(msg.get("dtype", "physical")), crit, leech, reflect)
				elif tiles.has(eid):
					world.hit(eid)
					_float_dmg(eid, dmg, ek, str(msg.get("dtype", "physical")), crit, leech, reflect)
					_hit_fx(eid, ek)
					var src = efrom
					if src != "" and tiles.has(src) and src != eid and ek == "hit":
						world.swing(src, tiles[eid])   # animation đánh thường
						vfx.on_hit(eid, src, dmg, str(msg.get("elem", own_weapon_elem if src == player_id else "")))      # [VFX] hiệu ứng trúng/trượt (hoãn nhẹ để loại đòn của spell); elem = thuộc tính vũ khí
						var svoc := int(world.vocations.get(src, 0))
						if not (dmg > 0 and (svoc == 1 or svoc == 2) and vfx.on_wand_shot(src, eid, str(msg.get("dtype", "physical")))):   # [VFX] wand/rod: đạn plasma theo thuộc tính
							world.basic_shot(tiles[src], tiles[eid], svoc)  # đạn đánh thường xa (Druid đá / Sorc sét / Paladin tên)
		"fx":
			# hiệu ứng spell/đạn (làn F): tiles = ô bị ảnh hưởng, ani = đạn bay từ `from`
			var fid = str(msg.get("id", ""))
			if tiles.has(fid):
				world.cast(fid)   # animation thi pháp
			var fr = msg.get("from", [])
			# [VFX] ưu tiên: PNG skin (FxLib) > vfx_kit (spell đơn mục tiêu) > khối màu tạm cũ. on_fx = true thì đã vẽ xong.
			var fx_own := fid == player_id and Time.get_ticks_msec() / 1000.0 - last_cast_t <= 1.5
			var fx_done := vfx.on_fx(msg, last_cast_element if fx_own else "", last_cast_spell if fx_own else "")
			if not fx_done and fr is Array and fr.size() >= 2:
				world.add_fx(Vector2i(int(fr[0]), int(fr[1])), msg.get("tiles", []),
					msg.has("ani"), msg.has("me") or not msg.has("ani"), _fx_color(msg), _fx_defs(msg))
		"cast_start":
			# spell có thời gian cast (server spellcast.py): thanh cast + vòng tích lực + ô cảnh báo; hiệu ứng spell thật phát ở gói fx lúc cast xong
			var cid := str(msg.get("id", ""))
			if tiles.has(cid):
				world.cast(cid)   # animation thi pháp
			vfx.on_cast_start(msg)   # [VFX]
		"cast_end":
			vfx.on_cast_end(msg)   # [VFX] ok=false: bị hủy (đi chuyển, chết, hết mana...)
		"aim":
			# rune vùng/field/tường cần ô đất: vào chế độ ngắm, click trái chọn ô (use_on), chuột phải / ESC hủy
			aim_item = int(msg.get("item", 0))
			world.aim_active = aim_item != 0
			ui.add_log("server", "Chọn ô để dùng rune (chuột phải hoặc ESC để hủy).")
			world.queue_redraw()
		"fields":
			world.set_fields(msg.get("list", []))
			for fd in msg.get("list", []):
				if fd is Array and fd.size() >= 3:
					vfx.on_field(int(fd[0]), int(fd[1]), str(fd[2]))   # [VFX] [x, y, kind, item, blocking]
		"field":
			world.set_field(int(msg.get("x", 0)), int(msg.get("y", 0)), str(msg.get("kind", "")), bool(msg.get("blocking", false)))
			vfx.on_field(int(msg.get("x", 0)), int(msg.get("y", 0)), str(msg.get("kind", "")))   # [VFX]
		"field_rm":
			world.remove_field(int(msg.get("x", 0)), int(msg.get("y", 0)))
			vfx.on_field_rm(int(msg.get("x", 0)), int(msg.get("y", 0)))   # [VFX]
		"status_fx":
			vfx.on_status(str(msg.get("id", "")), msg.get("t", []))   # [VFX] icon trạng thái (bleeding/drunk/paralyze/feared/rooted)
		"area_fx":
			# B4/A6: hiệu ứng CONST_ME_* trên từng ô của vùng (chiêu quái, rune, spell vùng). Khối màu tạm theo tên hằng.
			if not vfx.on_area_fx(msg):   # [VFX] true = vfx_kit đã vẽ vùng (và loại đòn đánh thường trùng); false = vẽ như cũ
				var _e := str(msg.get("effect", ""))                       # [DEBUG] thêm 4 dòng này
				if not _fx_seen.has(_e):
					_fx_seen[_e] = true
					print("[VFX-FALLBACK] area_fx effect=", _e, " | ô: ", msg.get("tiles", []).size())
				var acol = _const_fx_color(str(msg.get("effect", "")))
				var adef := FxLib.for_cell(str(msg.get("effect", "")), "", "")   # [SKIN] sprite fx/me/<tên>.png nếu có
				if acol.a > 0.0 or not adef.is_empty():
					world.add_area_fx(msg.get("tiles", []), acol, adef)
		"shoot_fx":
			# đạn bay CONST_ANI_* từ `from` tới `to` (2 ô [x,y]); khối tròn nhỏ + vệt, màu theo tên hằng.
			var sa = msg.get("from", [])
			var sb = msg.get("to", [])
			if sa is Array and sb is Array and sa.size() >= 2 and sb.size() >= 2:
				world.add_shoot_fx(Vector2i(int(sa[0]), int(sa[1])), Vector2i(int(sb[0]), int(sb[1])),
					_const_fx_color(str(msg.get("effect", ""))), FxLib.for_shot(str(msg.get("effect", "")), "", ""))   # [SKIN] fx/shoot/<tên>.png
		"conditions":
			if str(msg.get("id", player_id)) == player_id:
				ui.set_conditions(msg.get("list", []))
		"stats":
			if str(msg.get("id", player_id)) == player_id:
				var old_lv := int(stats.get("level", 0))
				if msg.has("level") and old_lv > 0 and int(msg["level"]) > old_lv:
					vfx.on_level_up(player_id)   # [VFX] lên cấp
					world.cheer(player_id)       # nhân vật ăn mừng (clip cheer của VocSprite spec v2, nếu có)
				stats = {"level": msg.get("level", 0), "exp": msg.get("exp", 0), "hp": msg.get("hp", 0),
					"max_hp": msg.get("max_hp", stats.get("max_hp", max_hp_for(int(msg.get("level", 8)))))}
				_push_stats()
				_push_top()
				if msg.has("mana"):
					ui.set_mana(int(msg["mana"]), int(msg.get("max_mana", 1)))
					_push_status(msg)
				if msg.has("skills"):
					ui.set_skills(msg["skills"], msg.get("skill_pct", {}),
						int(msg.get("maglevel", 0)), float(msg.get("mag_pct", 0.0)))
				if msg.has("speed"):
					my_speed = int(msg["speed"])
					_push_status(msg)
				if msg.has("stamina"):
					ui.set_stamina(int(msg["stamina"]))
				if msg.has("train_pool"):
					ui.set_train(float(msg["train_pool"]), float(msg.get("train_max", 0)), bool(msg.get("train_on", false)))   # bar Training
				if msg.has("soul"):
					ui.set_soul_cap(int(msg["soul"]), int(msg.get("max_soul", 100)),
						float(msg.get("free_cap", 0.0)), float(msg.get("cap", 0.0)))
				if msg.has("gold"):
					ui.set_money(int(msg["gold"]), int(msg.get("bank", 0)))   # Gold / Bank trong panel Character
					market_panel.set_money(int(msg["gold"]), int(msg.get("bank", 0)))
		"who":
			ui.refresh_vip(msg.get("players", []))
		"fight":
			ui.set_fight(str(msg.get("mode", "attack")))
		"map":
			ui.auto_panel.reset_loot_catalog()   # Auto Loot: danh sách món theo quái của map mới
			world.clear_fields()
			vfx.clear()   # [VFX] dọn hiệu ứng map cũ
			VocSprite.preload_all()   # nạp sẵn atlas vocation: load lâu lúc vào map, trong map không khựng
			_cancel_aim()
			map_id = str(msg.get("id", "city"))
			pending_dchest = false
			dungeon_hud.set_map(map_id)   # ra khỏi map dungeon (chết/rời/hết giờ/cổng warp) thì HUD tự ẩn
			_dg_apply_objects()           # hòm/cổng warp của map boss (gói tới trước khi vào map vẫn được áp lại)
			if map_id.begins_with("dgr_") or not _dg_status_sent:
				_dg_status_sent = true
				_send({"op": "dungeon_status"})   # server gửi lại lượt đang chạy + hòm + tổ đội (vào lại giữa dungeon / đổi map trong dungeon)
			ui.set_pvp_map(bool(msg.get("pvp", false)), str(msg.get("pvp_mode", "pvp" if bool(msg.get("pvp", false)) else "off")))   # icon PvP trong panel Trạng thái (pvp_mode: off|pvp)
			map_name = str(msg.get("name", map_id))
			var rec = msg.get("rec", [])
			if rec is Array and rec.size() == 2:
				map_name += "  Lv %d-%d" % [int(rec[0]), int(rec[1])]   # mức level khuyến nghị hiện cạnh tên map
			if world_map_panel.visible:
				_send({"op": "world_map"})   # đang mở sơ đồ: làm mới (vừa khám phá map mới)
			MapArt.wall_kit = ""   # kiểu tường nổi do MapEditor lưu (decor k="xwall"); đặt TRƯỚC set_map vì set_map sinh decor
			MapFloor.clear()   # lớp nền (đường cuội / ô nền) của map này
			var dec_in: Array = msg["decor"] if msg.get("decor") is Array else []
			var dec_rest: Array = MapFloor.load_entries(dec_in)   # bóc ô lát khỏi decor (cả định dạng cũ path/ground lẫn xfloor)
			for d0 in dec_rest:
				if str(d0.get("k", "")) == "xwall":
					MapArt.wall_kit = str(d0.get("f", ""))
			world.map_theme = str(msg.get("theme", "grass"))   # giao diện map (set_map sinh decor theo theme)
			world.clear_piles()   # hòm map cũ; server gửi `ground_list` ngay sau khi vào map
			pending_pile = ""
			ground_panel.hide_silent()
			pending_post = ""
			world.set_training(msg.get("posts", []), msg.get("zone", []), msg.get("props", []))   # khu tập bù nhìn (phải gọi trước set_map: lọc decor theo vùng)
			world.set_map_size(map_id, int(msg.get("w", 0)), int(msg.get("h", 0)))   # nền/tường/decor theo kích thước map
			world.set_map(_walls_of(msg), msg.get("gates", []),
				msg.get("bg", [0.16, 0.28, 0.16]),
				Vector2i(int(msg.get("temple", [20, 20])[0]), int(msg.get("temple", [20, 20])[1])))
			if not dec_in.is_empty():   # decor do MapEditor lưu (server gửi kèm)
				var full_list: Array = []  # file có decor đầy đủ kiểu cũ (tree/prop)
				var extra: Array = []      # chi tiết bạn thêm (xtree/xprop)
				var drop_cells := {}       # ô game phải bỏ decor tự sinh: xdel + ô đã lát
				var has_obj := false
				for c in MapFloor.cells:
					drop_cells[c] = true
				for d in dec_rest:
					var dk := str(d.get("k", "prop"))
					var cell := Vector2i(int(d["x"]), int(d["y"]))
					if dk == "xwall":
						continue   # ô đánh dấu kiểu tường nổi, đã xử lý ở trên
					if dk == "xdel":
						drop_cells[cell] = true
						continue
					var e := {"k": dk, "x": cell.x, "y": cell.y, "f": str(d.get("f", "")), "ph": int(d.get("ph", 0))}
					if dk == "xtree" or dk == "xprop":
						e["k"] = dk.substr(1)
						extra.append(e)
					else:
						full_list.append(e)
						has_obj = true
				if has_obj:
					world.decor = full_list   # file cũ có decor đầy đủ: dùng nguyên
				elif not extra.is_empty() or not drop_cells.is_empty():
					# giữ decor game tự sinh (set_map), bỏ ô đã xoá/đã lát, rồi thêm chi tiết của bạn
					world.decor = world.decor.filter(func(g): return not drop_cells.has(Vector2i(int(g["x"]), int(g["y"]))))
					world.decor.append_array(extra)
				if not MapFloor.cells.is_empty():
					ui.add_log("server", "Map %s: nhận %d ô lát (đường cuội / ô nền)." % [map_id, MapFloor.cells.size()])
			world.my_name = my_name
			vfx.on_gates(msg.get("gates", []))   # [VFX] cổng dịch chuyển (vfx.clear() đã chạy ở đầu case này)
			world.sleeping.clear()
			world.set_levers(msg.get("levers", []))   # cần gạt boss + bệ của map
			boss_lever_panel.hide_panel()
			world.set_houses(msg.get("houses", []))   # nhà của map (Bước 3A gửi, 3D vẽ)
			house_panel.hide_panel()
			pointshop_panel.hide_silent()
			for pid in tiles.keys():
				if pid != player_id:
					_remove(pid)
			target = ""
			pending_npc = ""
			npc_panel.hide_shop()
			world.anchor = tiles.get(player_id, Vector2i(20, 20))
			_push_world()
			_push_battle()
			_push_target()
			_push_minimap()
			_push_status(msg)
		"spells":
			ui.has_premium = bool(msg.get("premium", ui.has_premium))
			spell_info = {}
			for sp in msg.get("spells", []):
				spell_info[str(sp.get("id", ""))] = sp
			ui.refresh_spells(msg.get("spells", []), int(VOC_ROOT.get(my_voc, my_voc)))
		"summon_list":
			ui.spell_panel.set_summons(msg.get("list", []), str(msg.get("default", "")))
		"backpack":
			backpack = {}
			for k in msg.get("items", {}):
				var e = msg["items"][k]
				backpack[int(k)] = {"n": int(e["n"]), "cat": str(e.get("cat", "others")), "stats": e.get("stats", {}),
						"slots": e.get("slots", []), "stackable": bool(e.get("stackable", true))}   # stats (atk/def/arm...) nếu server gửi
			backpack_inst = msg.get("inst", [])
			ui.refresh_backpack(backpack, backpack_inst)
		"combat_stats":
			ui.set_combat_stats(msg)   # dòng Chiến đấu trong bảng Skills
		"blessings":
			ui.set_blessings(msg)   # icon Blessing cạnh Premium
		"events":
			ui.set_events(msg)   # icon Sự kiện server (x2 EXP / Loot...) cạnh Blessing
		"container":
			ui.char_panel.set_container(msg)   # lưới container nằm trong cột chi tiết của panel Túi đồ
		"equip":
			ui.char_panel.set_equip_stats(msg.get("stats", {}))
			ui.set_equip(msg.get("slots", {}), msg.get("counts", {}))
			own_weapon_elem = str(msg.get("weapon_elem", ""))
		"npc_shop":
			market_panel.hide_silent()
			pointshop_panel.hide_silent()
			depot_panel.hide_panel()
			house_panel.hide_panel()
			npc_panel.show_shop(msg)
			ui.char_panel.add_captions(msg.get("buy", []))
			ui.char_panel.add_captions(msg.get("sell", []))
		"depot_pub":
			market_panel.hide_silent()
			pointshop_panel.hide_silent()
			npc_panel.hide_shop()
			house_panel.hide_panel()
			depot_panel.show_panel(msg)
		"ground_list":
			world.set_piles(msg.get("list", []))
		"train_state":
			world.training_post = str(msg.get("id", "")) if bool(msg.get("on", false)) else ""
			train_saver.on_state(msg)   # nút / màn tối tiết kiệm pin
			ui.set_train(float(msg.get("pool", 0)), 0.0, bool(msg.get("on", false)))   # bar Training
			world.queue_redraw()
		"train_hit":
			world.post_hit(str(msg.get("id", "")))
		"ground_add", "ground_update":
			world.add_pile(msg)
		"ground_remove":
			world.remove_pile(str(msg.get("id", "")))
			ground_panel.hide_silent(str(msg.get("id", "")))
		"ground_container":
			ground_panel.show_panel(msg)
		"ground_close":
			ground_panel.hide_silent(str(msg.get("id", "")))
		"house_pub":
			market_panel.hide_silent()
			pointshop_panel.hide_silent()
			npc_panel.hide_shop()
			depot_panel.hide_panel()
			world.my_name = my_name
			world.update_houses(msg.get("houses", []))   # mua/trả nhà xong: bảng hiệu + cửa trên map đổi theo
			house_panel.show_panel(msg)
		"guide_pub":   # NPC hướng dẫn (server npc type "guide"): bảng hướng dẫn thao tác cơ bản, dùng khung HelpPopup chung
			market_panel.hide_silent()
			pointshop_panel.hide_silent()
			npc_panel.hide_shop()
			depot_panel.hide_panel()
			house_panel.hide_panel()
			HelpPopup.open(npc_panel, GuideText.TITLE, GuideText.BB)
		"friends":
			friends_panel.set_friends(msg)
		"friend":
			friends_panel.upsert(msg.get("entry", {}))
		"friend_removed":
			friends_panel.remove_friend(str(msg.get("name", "")))
		"pm":
			friends_panel.add_pm(msg)
		"dungeon_list":
			dungeon_panel.set_list(msg)
		"dungeon_team":
			dungeon_panel.set_team(msg)
		"dungeon_teams":
			dungeon_panel.set_teams(msg)
		"dungeon_run":
			dungeon_panel.hide_silent()   # đã vào dungeon: đóng sảnh
			dungeon_hud.set_run(msg)
		"dungeon_stage":
			dungeon_hud.on_stage(msg)
		"dungeon_chest":
			_dg_set_chest(msg)
		"dungeon_portal":
			_dg_set_portal(msg)
		"dungeon_reward":
			pending_dchest = false   # nhận xong (danh sách đồ đã có trong msg "You received: ..." + túi đồ tự cập nhật)
		"dungeon_end":
			dungeon_hud.hide_hud()
			_dg_clear_objects()
		"hunt_data":
			hunting_panel.set_data(msg)
		"hunt_slot":
			hunting_panel.set_slot(msg)
		"highscores":
			highscore_panel.set_data(msg)
		"admin_open": admin_panel.on_open(msg)
		"admin_players": admin_panel.set_players(msg)
		"admin_info": admin_panel.set_info(msg)
		"admin_log": admin_panel.set_log(msg)
		"admin_cfg": admin_panel.set_cfg(msg)
		"admin_ips": admin_panel.set_ips(msg)
		"admin_inv": admin_panel.set_inv(msg)
		"admin_trades": admin_panel.set_trades(msg)
		"admin_events": admin_panel.set_events(msg)
		"admin_pvp": admin_panel.set_pvp(msg)
		"map_pvp":   # admin vừa bật/tắt PvP của map đang đứng: icon PvP / Secure đổi ngay
			if str(msg.get("id", "")) == map_id:
				ui.set_pvp_map(bool(msg.get("pvp", false)), str(msg.get("pvp_mode", "off")))
		"admin_res": admin_panel.on_result(msg)
		"vocation":   # server: nhân vật vừa thăng cấp (NPC Promotion) — đổi tên nghề, sprite vẫn theo nghề gốc
			var vid := int(msg.get("vocation", 4))
			world.vocations[str(msg.get("id", ""))] = int(VOC_ROOT.get(vid, vid))
			if str(msg.get("id", "")) == player_id:
				my_voc = vid
				_push_status()
				_promotion_celebrate()
		"bestiary_classes":
			bestiary_panel.set_classes(msg)
		"bestiary_races":
			bestiary_panel.set_races(msg)
		"bestiary_race":
			bestiary_panel.set_race(msg)
		"bestiary_charms":
			bestiary_panel.set_charms(msg)
		"bestiary_entry":
			bestiary_panel.on_entry(msg)
		"boss_lever_info":
			boss_lever_panel.set_info(msg)
		"boss_room":
			boss_lever_panel.on_room(msg)
		"boss_room_end":
			boss_lever_panel.on_room_end(msg)
		"world_bosses":
			miniboss_panel.set_data(msg)
		"world_boss":
			miniboss_panel.on_event(msg)
		"bosstiary_data":
			bestiary_panel.set_boss_data(msg)
		"bosstiary_bosses":
			bestiary_panel.set_boss_list(msg)
		"bosstiary_entry":
			bestiary_panel.on_boss_entry(msg)
		"pointshop_pub":
			market_panel.hide_silent()
			npc_panel.hide_shop()
			depot_panel.hide_silent()
			house_panel.hide_panel()
			pointshop_panel.show_panel(msg)
		"market_pub":
			pointshop_panel.hide_silent()
			npc_panel.hide_shop()
			house_panel.hide_panel()
			depot_panel.hide_silent()   # Chợ thay Hòm đồ (cùng NPC; không gửi depot_close để server giữ phiên)
			market_panel.show_panel(msg)
		"market_items":
			market_panel.set_items(msg)
		"market_offers":
			market_panel.set_offers(msg)
		"market_my":
			market_panel.set_my(msg)
		"market_history":
			market_panel.set_history(msg)
		"market_done":
			market_panel.on_done(msg)
		"world_map":
			world_map_panel.set_data(msg)
		"npc_close":
			pointshop_panel.hide_silent()
			npc_panel.hide_shop()
			depot_panel.hide_panel()
			house_panel.hide_panel()
			market_panel.hide_silent()
		"msg":
			var dgcode := str(msg.get("code", ""))
			if dgcode.begins_with("dungeon_"):
				msg["text"] = _dungeon_text(dgcode, str(msg.get("text", "")))   # Việt hoá thông báo dungeon
				if dungeon_panel.visible:
					if DUNGEON_INFO_CODES.has(dgcode):
						dungeon_panel.show_info(str(msg["text"]))
					else:
						dungeon_panel.show_error(str(msg["text"]))
			ui.add_log("server", _esc(str(msg.get("text", ""))))
			var ltxt := str(msg.get("text", ""))
			if ltxt.begins_with("Loot of "):   # hiện nổi trên xác như Tibia (gói `loot` luôn đến ngay trước tin này)
				var lt_tile: Vector2i = _loot_tile if Time.get_ticks_msec() / 1000.0 - _loot_tile_t < 2.0 else Vector2i(world.tiles.get(player_id, Vector2i.ZERO))
				var lcol := ltxt.find(": ")
				world.add_loot_text(lt_tile, "Loots: " + (ltxt.substr(lcol + 2) if lcol >= 0 else ltxt))   # gọn: bỏ tên quái
			if market_panel.visible and str(msg.get("code", "")) != "":
				market_panel.show_error(str(msg.get("text", "")))
			if pointshop_panel.visible:
				if str(msg.get("code", "")).begins_with("pshop_"):
					pointshop_panel.show_error(str(msg.get("text", "")))
				elif str(msg.get("text", "")).begins_with("Đã mua"):
					pointshop_panel.show_ok(str(msg.get("text", "")))
			if boss_lever_panel.visible and str(msg.get("code", "")).begins_with("bossroom_"):
				boss_lever_panel.show_error(str(msg.get("text", "")))
			if bestiary_panel.visible:
				var btxt := str(msg.get("text", ""))
				if str(msg.get("code", "")).begins_with("bestiary_") or str(msg.get("code", "")).begins_with("bosstiary_"):
					bestiary_panel.show_error(btxt)
				elif btxt.contains("charm") or btxt.contains("Charm") or btxt.contains("Bosstiary") or btxt.contains("boss"):
					bestiary_panel.show_info(btxt)
			if hunting_panel.visible:
				var htxt := str(msg.get("text", ""))
				if str(msg.get("code", "")).begins_with("hunt_"):
					hunting_panel.show_error(htxt)
				elif htxt.begins_with("Task ") or htxt.begins_with("Congratulations") or htxt.begins_with("Reward ") or htxt.begins_with("You can now") or htxt.begins_with("You succesfully"):
					hunting_panel.show_info(htxt)
		"creature_hp":
			var cid = str(msg["id"])
			if hps.has(cid):
				hps[cid][0] = int(msg["hp"])
				_push_world()
				if cid == target:
					_push_target()
		"creature_dead":
			if world.tiles.has(str(msg["id"])):
				_dead_tile[str(msg["id"])] = world.tiles[str(msg["id"])]   # để chữ "Loot of ..." hiện đúng chỗ xác
			vfx.on_creature_dead(str(msg["id"]))   # [VFX] quái bốc hơi (phải gọi trước _remove: cần tiles/looks/hps)
			ui.add_log("server", "%s died." % _cname(str(msg["id"])))
			if target == str(msg["id"]):
				target = ""
			_remove(str(msg["id"]))
		"loot":
			if str(msg.get("to", "")) == player_id and _dead_tile.has(str(msg.get("id", ""))):
				_loot_tile = _dead_tile[str(msg.get("id", ""))]
				_loot_tile_t = Time.get_ticks_msec() / 1000.0
			_dead_tile.erase(str(msg.get("id", "")))
			var parts := []
			for it in msg.get("items", []):
				parts.append("%dx %s" % [it[1], TibiaUI.name_of(int(it[0]))])
			ui.refresh_backpack(backpack, backpack_inst)
			ui.add_log("server", "[color=yellow]Loot:[/color] " + ", ".join(parts))
		"leave":
			vfx.forget(str(msg.get("id", "")))   # [VFX] dọn icon trạng thái
			if target == str(msg.get("id", "")):
				target = ""
			_remove(str(msg.get("id", "")))

# [SKIN] Sprite hiệu ứng cho gói `fx`: chỉ spell do CHÍNH MÌNH vừa cast (<=1.5s) mới biết id spell + hệ (gói fx chưa gửi),
# còn lại tra theo tên CONST_ME_* / CONST_ANI_* trong gói. Rỗng = không có PNG -> WorldView vẽ khối màu tạm.
func _fx_defs(msg: Dictionary) -> Dictionary:
	var own := str(msg.get("id", "")) == player_id and Time.get_ticks_msec() / 1000.0 - last_cast_t <= 1.5
	var sp := last_cast_spell if own else ""
	var el := last_cast_element if own else ""
	return {"cell": FxLib.for_cell(str(msg.get("me", "")), sp, el), "shot": FxLib.for_shot(str(msg.get("ani", "")), sp, el)}

# [SKIN] Hiệu ứng trên người/quái bị trúng: kind = hit | heal | death | mana (assets/fx/hit/<kind>.png)
func _hit_fx(pid: String, kind: String) -> void:
	if not tiles.has(pid):
		return
	var d := FxLib.for_hit(kind)
	if not d.is_empty():
		world.add_tile_fx(tiles[pid], d)

# Màu hiệu ứng ma thuật (CONST_ME_* chưa có sprite nên tô khối màu tạm): fx do CHÍNH MÌNH vừa cast (<=1.5s)
# thì theo element spell (trường `element` trong gói spells); còn lại giữ màu cam mặc định.
func _fx_color(msg: Dictionary) -> Color:
	var base := Color(1.0, 0.55, 0.15)
	if str(msg.get("id", "")) != player_id:
		return base
	if Time.get_ticks_msec() / 1000.0 - last_cast_t > 1.5:
		return base
	match last_cast_element:
		"COMBAT_FIREDAMAGE": return Color(1.0, 0.45, 0.1)
		"COMBAT_ICEDAMAGE": return Color(0.45, 0.8, 1.0)
		"COMBAT_ENERGYDAMAGE": return Color(0.7, 0.45, 1.0)
		"COMBAT_EARTHDAMAGE": return Color(0.35, 0.8, 0.3)
		"COMBAT_HOLYDAMAGE": return Color(1.0, 0.95, 0.55)
		"COMBAT_DEATHDAMAGE": return Color(0.4, 0.3, 0.45)
		"COMBAT_HEALING": return Color(0.4, 1.0, 0.5)
		"COMBAT_PHYSICALDAMAGE": return Color(0.85, 0.85, 0.85)
	return base

# Màu tạm cho CONST_ME_* / CONST_ANI_* của `area_fx` / `shoot_fx` (chưa có sprite): đoán theo từ khoá trong tên hằng.
# Trả Color alpha 0 = không vẽ (CONST_ME_NONE / rỗng). Tên lạ -> cam mặc định để vẫn thấy được hiệu ứng.
func _const_fx_color(effect: String) -> Color:
	var e := effect.to_upper()
	if e == "" or e.ends_with("_NONE"):
		return Color(0, 0, 0, 0)
	for kv in FX_KEYWORD_COLORS:
		for kw in kv[0]:
			if e.contains(kw):
				return kv[1]
	return Color(1.0, 0.55, 0.15)

const FX_KEYWORD_COLORS := [
	[["ICE", "SNOW", "FREEZ", "FROST"], Color(0.45, 0.8, 1.0)],
	[["ENERGY", "ELECTRIC", "PURPLE", "PINK", "VIOLET"], Color(0.7, 0.45, 1.0)],
	[["POISON", "EARTH", "GREEN", "PLANT", "LEAF", "SLIME", "ACID"], Color(0.35, 0.8, 0.3)],
	[["HOLY", "YELLOW", "GOLD", "LIGHT"], Color(1.0, 0.95, 0.55)],
	[["MORT", "DEATH", "BLACK", "DARK", "SHADOW", "CURSE", "DRAIN"], Color(0.4, 0.3, 0.45)],
	[["BLOOD", "RED", "BLEED"], Color(0.9, 0.15, 0.15)],
	[["BLUE", "WATER", "MANA", "TELEPORT"], Color(0.35, 0.6, 1.0)],
	[["FIRE", "FLAM", "EXPLOSION", "BURN", "LAVA", "BOMB"], Color(1.0, 0.45, 0.1)],
	[["SPEAR", "ARROW", "BOLT", "STONE", "THROWINGKNIFE", "THROWINGSTAR", "SMALLSTONE", "WHIRLWIND"], Color(0.85, 0.85, 0.85)],
]

## Màu số sát thương theo loại (server gửi `dtype` trong gói `effect`): vật lý trắng, lửa đỏ, băng xanh, điện vàng, độc (earth) tím.
const DMG_COL := {
	"physical": Color(1.0, 1.0, 1.0),
	"fire": Color(1.0, 0.58, 0.18),
	"ice": Color(0.35, 0.78, 1.0),
	"energy": Color(1.0, 0.88, 0.15),
	"earth": Color(0.4, 0.85, 0.2),
	"holy": Color(1.0, 0.95, 0.7),
	"death": Color(0.40, 0.40, 0.43),
	"drown": Color(0.25, 0.85, 0.85),
	"lifedrain": Color(1.0, 0.45, 0.7),
	"manadrain": Color(0.35, 0.6, 1.0),
}
var _dmg_stack := {}   # pid -> {t: ms, n: số con số vừa nổi} — để nhiều số liên tiếp trên cùng một thực thể không đè lên nhau

func _dmg_label(txt: String, fs: int, fill: Color, outline: Color, outline_px: int) -> Label:
	var lab := Label.new()
	lab.text = txt
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.add_theme_font_override("font", UiSkin.font("damage"))   # [SKIN] assets/fonts/damage.ttf nếu có
	lab.add_theme_font_size_override("font_size", fs)
	lab.add_theme_color_override("font_color", fill)
	lab.add_theme_color_override("font_outline_color", outline)
	lab.add_theme_constant_override("outline_size", outline_px)
	return lab

## Số sát thương/hồi máu bay lên kiểu game mobile: chữ to, viền tối dày, quầng sáng theo màu hệ, nảy to rồi thu nhỏ, bay lên và mờ dần.
## Cỡ chữ tăng theo độ lớn của số. Sát thương lên chính mình hiện dấu "-". Đòn trượt/bị chặn hết (0) hiện nhỏ, xám.
## id sinh vật từ gói server: null / thiếu -> "" (str(null) sẽ ra "<null>").
func _id_str(v) -> String:
	return "" if v == null else str(v)


func _float_dmg(pid: String, dmg: int, kind := "hit", dtype := "physical", crit := false, leech := false, reflect := false) -> void:
	if not tiles.has(pid):
		return
	var col: Color = DMG_COL.get(dtype, DMG_COL["physical"])
	var txt := str(dmg)
	var fs := int(clampf(20.0 + 8.0 * log(maxf(float(dmg), 1.0)) / log(10.0), 20.0, 46.0))
	if kind == "heal":
		col = Color(0.3, 1.0, 0.45)
		txt = "+%d" % dmg
		if leech:   # hút máu: số nhỏ hơn hồi máu thường
			fs = 14
	elif kind == "mana_leech":   # hút mana: xanh dương, nhỏ
		col = Color(0.4, 0.7, 1.0)
		txt = "+%d" % dmg
		fs = 14
	elif kind == "mana":
		col = DMG_COL["manadrain"]
	elif dmg <= 0:
		col = Color(0.75, 0.75, 0.75)
		fs = 16
	elif pid == player_id:
		txt = "-" + txt
	if reflect and kind == "hit" and dmg > 0:   # đòn phản: nhãn "Phản" + số, nhỏ hơn
		txt = "Phản " + txt
		fs = int(fs * 0.8)
	var pop := 1.8
	if crit and kind == "hit" and dmg > 0:   # đòn chí mạng: số to hơn, vàng cam, dấu "!", nảy mạnh hơn
		col = Color(1.0, 0.78, 0.15)
		txt += "!"
		fs = mini(int(fs * 1.4), 64)
		pop = 2.6
	var k: float = world.zoom / world.base_zoom / float(WorldView.ZOOM_LEVELS.back())   # zoom tối đa = 1.0 (như cũ), zoom nhỏ -> số nhỏ theo
	var now := Time.get_ticks_msec()
	var st: Dictionary = _dmg_stack.get(pid, {"t": 0, "n": 0})
	st["n"] = (int(st["n"]) + 1) if now - int(st["t"]) < 450 else 0
	st["t"] = now
	_dmg_stack[pid] = st
	var dark := Color(0.09, 0.04, 0.03)
	var root := Node2D.new()
	root.z_index = 60
	var halo := _dmg_label(txt, fs, Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.28), 16)
	var body := _dmg_label(txt, fs, col, dark, 7)
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	body.add_theme_constant_override("shadow_offset_x", 2)
	body.add_theme_constant_override("shadow_offset_y", 3)
	root.add_child(halo)
	root.add_child(body)
	var half: Vector2 = body.get_minimum_size() * 0.5
	halo.position = -half
	body.position = -half
	var y0 := world.tile_to_screen(tiles[pid]).y - 4.0 * k - float(int(st["n"]) % 3) * (fs * 0.55) * k
	root.position = Vector2(world.tile_to_screen(tiles[pid]).x + (16.0 + randf_range(-14.0, 14.0)) * k, y0)
	add_child(root)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector2(k, k), 0.14).from(Vector2(pop, pop) * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position:y", y0 - 38.0 * k, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(root.queue_free)
	if crit and kind == "hit" and dmg > 0:   # chí mạng: số RUNG ngang (giảm dần) trong lúc bay lên
		var sh := create_tween()
		var bx := root.position.x
		for i in 12:
			sh.tween_property(root, "position:x", bx + (7.0 if i % 2 == 0 else -7.0) * k * (1.0 - float(i) / 13.0), 0.035)
		sh.tween_property(root, "position:x", bx, 0.03)

func _show_death():
	# màn hình chết tối giản: chữ giữa màn hình ~2.5s (server đã đưa player về đền)
	if death_label == null:
		death_label = Label.new()
		death_label.text = "You are dead."
		death_label.add_theme_font_size_override("font_size", 32)
		death_label.add_theme_color_override("font_color", Color(0.9, 0.1, 0.1))
		death_label.add_theme_color_override("font_outline_color", Color.BLACK)
		death_label.add_theme_constant_override("outline_size", 6)
		death_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(death_label)
		death_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		death_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	death_label.modulate.a = 1.0
	death_label.show()
	var tw = create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(death_label, "modulate:a", 0.0, 1.0)

func _esc(s: String) -> String:
	return s.replace("[", "(").replace("]", ")").left(200)

func _cname(cid: String) -> String:
	return str(names.get(cid, cid))

## Ghi 1 dòng vào tab Battle (chỉ đòn liên quan tới bạn; tên quái lấy từ `names`).
func _battle_log(ek: String, eid: String, src: String, dmg: int, dtype: String, crit := false, reflect := false) -> void:
	var s := BattleLog.line(ek, player_id, eid, src, _cname(eid), _cname(src), dmg, dtype, crit, reflect)
	if s != "":
		ui.add_log("battle", s)

# ---------- actions (nối nút UI + phím) ----------

## Chuột có đang nằm trong một vùng UI (group "ui_block": panel đang hiện) không.
func _over_ui(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("ui_block"):
		var c := n as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false

## Đăng ký các panel/thanh không dựng bằng UiKit.panel()/TibiaUI._panel() vào group "ui_block".
func _register_ui_blockers() -> void:
	for c in [npc_panel, depot_panel, house_panel, market_panel, pointshop_panel, hunting_panel, dungeon_panel, friends_panel, guild_panel, bestiary_panel, highscore_panel, admin_panel, miniboss_panel, boss_lever_panel, world_map_panel, ui.spell_panel, ui.auto_panel, ui.dock, ui.hotbar, ui.hotbar.picker, ui.minimap, ui.vitals]:
		if c != null:
			UiKit.block_world(c)

var _pdrag := {}   # đang nhấn container nằm đất: {id, from}

## Kéo container nằm đất: theo dõi chuột, nhả ra thì dời (ground_move) sang ô thả, hoặc mở nếu gần như không kéo.
func _input(e) -> void:
	if _pdrag.is_empty():
		return
	if e is InputEventMouseMotion:
		world.drag_pos = e.position
		world.queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		var d := _pdrag
		_pdrag = {}
		world.drag_icon = 0
		world.queue_redraw()
		var pid := str(d["id"])
		var pile: Dictionary = world.piles.get(pid, {})
		if pile.is_empty():
			return
		var moved: bool = e.position.distance_to(d["from"]) > 14.0
		if not moved:
			_click_pile(pid)
			return
		if _over_ui(e.position):
			return   # thả lên panel: huỷ
		var t: Vector2i = world.screen_to_tile(e.position)
		if t == Vector2i(int(pile.get("x", 0)), int(pile.get("y", 0))):
			return
		var req := {"op": "ground_move", "id": pid, "x": t.x, "y": t.y}
		req.merge(pile["mv"])   # {idx} (container có ruột) hoặc {slot,item} (container rỗng)
		_send(req)
		get_viewport().set_input_as_handled()

func _unhandled_input(e):
	if world.map_loading():
		return   # đang nướng map mới: chưa cho thao tác (tránh đi/đánh khi nền chưa sẵn sàng)
	if e is InputEventMouseButton and e.pressed and get_viewport().gui_get_focus_owner() == ui.chat_input:
		ui.chat_input.release_focus()   # bấm ra map = rời ô chat (chuột vẫn hoạt động bình thường)
	if e is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
		return  # đang gõ chat: chỉ chặn phím, chuột vẫn dùng được
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER) and ui.chat_input.is_visible_in_tree():
		ui.chat_input.grab_focus()   # Enter (khi không gõ ở đâu) = vào ô chat
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.ctrl_pressed and e.shift_pressed and e.keycode >= KEY_F1 and e.keycode <= KEY_F4:   # đo hiệu năng: tắt/bật từng lớp vẽ
			_toggle_dbg(["ground", "deco", "actors", "vfx"][e.keycode - KEY_F1])
			return
		if e.keycode >= KEY_F1 and e.keycode <= KEY_F12:
			ui.hotbar.activate(e.keycode - KEY_F1)  # hotbar F1..F12 như hotkey Tibia gốc
			return
		match e.keycode:
			KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT: _press_move(e.keycode)   # giữ phím = đi liên tục (_held_move)
			KEY_ESCAPE: _cancel_aim()
			KEY_T: ui.auto_btn.button_pressed = not ui.auto_btn.button_pressed
			KEY_Y: ui.toggle_auto_panel()
			KEY_F: ui.chase_btn.button_pressed = not ui.chase_btn.button_pressed   # bật/tắt đuổi theo
			KEY_C, KEY_I: ui.toggle_char()   # I = túi đồ (chung panel Character)
			KEY_P: ui.party_panel.toggle()
			KEY_O: ui.toggle_spell()
			KEY_H: hunting_panel.toggle()
			KEY_G: dungeon_panel.toggle()
			KEY_J: friends_panel.toggle()
			KEY_Q: guild_panel.toggle()
			KEY_L: bestiary_panel.toggle()
			KEY_R: highscore_panel.toggle()
			KEY_F10: if admin_group >= 4: admin_panel.toggle()
			KEY_N:
				if not ActionDock.HIDDEN.has("wboss"):
					miniboss_panel.toggle()
			KEY_M: world_map_panel.toggle()
			KEY_Z: settings_panel.toggle()
			KEY_K: ui.toggle_popup("skills")
			KEY_B:
				if not ActionDock.HIDDEN.has("battle"):
					ui.toggle_popup("battle")
			KEY_U: ui.toggle_popup("status")
			KEY_V:
				ui.toggle_popup("vip")
				_send({"op": "who"})
			KEY_E: _send({"op": "add_exp", "exp": 500})
	elif e is InputEventMouseButton and e.pressed:
		get_viewport().gui_release_focus()
		if e.position.x >= world.full_size.x or e.position.y >= world.full_size.y:
			return
		if _over_ui(e.position):
			return   # chuột đang ở trên một panel/thanh UI: cuộn/click KHÔNG tác động bản đồ (hết lỗi zoom khi cuộn list)
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			world.zoom_step(1)   # cuộn lên: phóng to (x1 -> x2 -> x3)
			return
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			world.zoom_step(-1)  # cuộn xuống: thu nhỏ
			return
		if aim_item != 0:
			if e.button_index == MOUSE_BUTTON_LEFT:
				var aim_t := world.screen_to_tile(e.position)
				_send({"op": "use_on", "item": aim_item, "x": aim_t.x, "y": aim_t.y})
			if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
				_cancel_aim()
				return
		if e.button_index == MOUSE_BUTTON_LEFT:
			var cid = world.entity_at(e.position)
			if cid != "" and kinds.get(cid) == "npc":
				_click_npc(cid)  # NPC: mở panel Mua/Bán
			elif cid != "":
				set_target(cid)  # chọn target
			else:
				var lv: Dictionary = world.lever_at(world.screen_to_tile(e.position))
				if not lv.is_empty():
					boss_lever_panel.open_for(lv)   # click cần gạt boss: xem thông tin / gạt cần
					return
				if world.dungeon_chest_at(world.screen_to_tile(e.position)):
					_click_dchest()   # hòm thưởng dungeon: sát hòm thì nhận ngay, xa thì đi tới rồi tự nhận
					return
				var post: Dictionary = world.post_at(e.position)
				if not post.is_empty():
					_click_post(post)   # click bù nhìn: đứng sát thì tập ngay, xa thì đi tới rồi tự tập
					return
				var pile_id: String = world.pile_at(e.position)
				if pile_id != "":
					var pdd: Dictionary = world.piles.get(pile_id, {})
					if pdd.has("mv"):   # container nằm đất: nhấn giữ + kéo = dời sang ô khác; nhả không kéo = mở (xử lý ở _input)
						_pdrag = {"id": pile_id, "from": e.position}
						world.drag_icon = int(pdd.get("icon", 0))
						world.drag_pos = e.position
						return
					_click_pile(pile_id)   # click hòm xác: mở (sát hòm) hoặc đi tới rồi tự mở
					return
				var t = world.screen_to_tile(e.position)
				if world.map_w > 0 and (t.x < 0 or t.y < 0 or t.x >= world.map_w or t.y >= world.map_h):
					return   # click ra ngoài map (nước/viền): bỏ qua, không gửi goto
				_manual_override()
				world.dest = t
				_send({"op": "goto", "x": t.x, "y": t.y})  # đi tới ô click
				ui.add_log("server", "Đi tới (%d, %d)" % [t.x, t.y])
				world.queue_redraw()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			var cid2 = world.entity_at(e.position)
			if cid2 != "" and kinds.get(cid2) == "creature":
				set_target(cid2)  # chọn là tự dí + đánh (gửi trong set_target)
			elif cid2 != "" and kinds.get(cid2) == "player" and cid2 != player_id:
				_player_menu(cid2, e.position)   # người chơi khác: menu Mời vào Party
			else:
				_right_click_bed(world.screen_to_tile(e.position))

## Chuột phải giường: đứng cạnh (<= 1 ô) thì ngủ (server kiểm quyền chủ/khách + mọi điều kiện), còn xa thì đi tới giường trước.
func _player_menu(cid: String, pos: Vector2) -> void:
	ctx_target = cid
	ctx_menu.clear()
	ctx_menu.add_item("Mời %s vào Party" % str(names.get(cid, cid)), 0)
	ctx_menu.popup(Rect2i(Vector2i(pos), Vector2i.ZERO))

func _right_click_bed(t: Vector2i) -> void:
	var bh: Dictionary = world.bed_house_at(t)
	if bh.is_empty():
		return
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= 1:
		_send({"op": "bed_sleep", "x": t.x, "y": t.y})
		return
	_manual_override()
	world.dest = t
	_send({"op": "goto", "x": t.x, "y": t.y})
	ui.add_log("server", "Đi tới giường... chuột phải giường lần nữa để ngủ.")
	world.queue_redraw()

func _cancel_aim() -> void:
	aim_item = 0
	world.aim_active = false
	world.queue_redraw()

## Click bù nhìn tập đánh: đang tập chính nó -> dừng; sát (<= 1 ô) -> bắt đầu tập; còn xa -> đi tới ô kề rồi _npc_check tự gửi.
func _click_post(q: Dictionary) -> void:
	var id := str(q.get("id", ""))
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	var t := Vector2i(int(q.get("x", 0)), int(q.get("y", 0)))
	if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= 1:
		pending_post = ""
		_send({"op": "train", "id": id})
		return
	var best := Vector2i(-1, -1)
	var bd := 99999
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := t + Vector2i(dx, dy)
			if (dx == 0 and dy == 0) or world.wall_set.has(c) or c.x < 0 or c.y < 0 or c.x >= world.map_w or c.y >= world.map_h:
				continue
			var d := absi(c.x - me.x) + absi(c.y - me.y)
			if d < bd:
				bd = d
				best = c
	if best.x < 0:
		return
	pending_post = id
	_manual_override()
	world.dest = best
	_send({"op": "goto", "x": best.x, "y": best.y})
	ui.add_log("server", "Đi tới bù nhìn...")
	world.queue_redraw()

## Click hòm xác/đồ trên đất: đứng cùng ô hoặc ô kề thì mở ngay; còn xa thì đi tới ô hòm, tới nơi _npc_check tự mở.
func _click_pile(pid: String):
	var d: Dictionary = world.piles.get(pid, {})
	if d.is_empty():
		return
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	var t := Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))
	if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= PILE_RANGE:
		pending_pile = ""
		_send({"op": "ground_open", "id": pid})
		return
	pending_pile = pid
	_manual_override()
	world.dest = t
	_send({"op": "goto", "x": t.x, "y": t.y})
	world.queue_redraw()

## Hằng + hàm Dungeon (server dungeons.py). Mã `msg.code` kiểu dungeon_* -> Việt hoá; mã "thông tin" hiện màu xanh trong panel.
const DUNGEON_INFO_CODES := ["dungeon_queued", "dungeon_ready", "dungeon_stage_cleared", "dungeon_boss_defeated", "dungeon_kicked"]
const DUNGEON_TEXT := {
	"dungeon_disabled": "Hệ thống Dungeon đang tắt.", "dungeon_unknown": "Dungeon không tồn tại.", "dungeon_diff": "Độ khó không tồn tại.",
	"dungeon_hp": "Bạn không thể làm việc này khi đã chết.", "dungeon_in_team": "Bạn đã ở trong một tổ đội.", "dungeon_no_team": "Bạn chưa có tổ đội.",
	"dungeon_in_run": "Bạn đang ở trong dungeon.", "dungeon_level": "Chưa đủ cấp độ để vào độ khó này.", "dungeon_pz": "Hãy vào khu an toàn (PZ) rồi thử lại.",
	"dungeon_full": "Tổ đội đã đủ người.", "dungeon_locked": "Tổ đội đang xếp hàng hoặc đang chạy nên không đổi được.", "dungeon_code": "Không có tổ đội nào với mã này.",
	"dungeon_leader": "Chỉ trưởng nhóm làm được việc này.", "dungeon_target": "Người đó không ở trong tổ đội của bạn.", "dungeon_busy": "Dungeon đang bận.",
	"dungeon_empty": "Không ai trong tổ đội vào được lúc này.", "dungeon_queued": "Dungeon đang có nhóm khác. Tổ đội đã vào hàng chờ.",
	"dungeon_not_queued": "Tổ đội không ở trong hàng chờ.", "dungeon_none": "Bạn không ở trong dungeon.", "dungeon_chest": "Không có hòm nào để mở.",
	"dungeon_range": "Bạn đứng quá xa hòm.", "dungeon_claimed": "Bạn đã nhận phần thưởng này rồi.", "dungeon_nothing": "Hòm không có đồ cho nghề của bạn.",
	"dungeon_bag": "Túi không đủ chỗ hoặc sức chứa. Dọn túi rồi bấm hòm lại.", "dungeon_sealed": "Cổng bị niêm phong. Hạ hết quái ở đây trước.",
	"dungeon_spawn": "Không chuẩn bị được map dungeon.", "dungeon_invalid": "Yêu cầu không hợp lệ.",
	"dungeon_ready": "Tới lượt rồi! Trưởng nhóm hãy xác nhận trong thời gian quy định.", "dungeon_ready_expired": "Quá hạn xác nhận, tổ đội rời khỏi hàng chờ.",
	"dungeon_stage_cleared": "Đã hạ hết quái. Cổng sang map sau đã mở.",
	"dungeon_boss_defeated": "Boss đã bị hạ! Mở hòm thưởng và ra cổng warp.", "dungeon_died": "Bạn đã chết trong dungeon.",
	"dungeon_timeout": "Hết giờ. Bạn bị đưa ra khỏi dungeon.", "dungeon_kicked": "Bạn bị mời ra khỏi tổ đội.",
}


func _dungeon_text(code: String, fallback: String) -> String:
	if code == "dungeon_level":   # server ghi sẵn số level cần trong text: lấy ra đưa vào câu tiếng Việt
		var rx := RegEx.new()
		rx.compile("\\d+")
		var m := rx.search(fallback)
		if m != null:
			return "Cần đạt cấp độ %s trở lên." % m.get_string()
	return str(DUNGEON_TEXT.get(code, fallback))


func _click_dchest() -> void:
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	var t := Vector2i(int(world.dg_chest.get("x", 0)), int(world.dg_chest.get("y", 0)))
	if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= DCHEST_RANGE:
		pending_dchest = false
		_send({"op": "dungeon_chest_open"})
		return
	pending_dchest = true
	_manual_override()
	world.dest = t
	_send({"op": "goto", "x": t.x, "y": t.y})
	world.queue_redraw()


func _dg_set_chest(msg: Dictionary) -> void:
	dg_chest = msg.duplicate(true)
	dg_chest["end_at"] = Time.get_ticks_msec() / 1000.0 + float(msg.get("expires_s", 0))
	_dg_apply_objects()


func _dg_set_portal(msg: Dictionary) -> void:
	dg_portal = msg.duplicate(true)
	dg_portal["end_at"] = Time.get_ticks_msec() / 1000.0 + float(msg.get("expires_s", 0))
	_dg_apply_objects()


## Hòm/cổng chỉ vẽ ở đúng map (`map` trong gói); hòm chỉ vẽ khi mình nhận được (can_claim).
func _dg_apply_objects() -> void:
	var ch := {}
	if not dg_chest.is_empty() and bool(dg_chest.get("can_claim", false)) and str(dg_chest.get("map", "")) == map_id:
		ch = dg_chest
	world.set_dungeon_chest(ch)
	var po := {}
	if not dg_portal.is_empty() and str(dg_portal.get("map", "")) == map_id:
		po = dg_portal
	world.set_dungeon_portal(po)


func _dg_clear_objects() -> void:
	dg_chest = {}
	dg_portal = {}
	pending_dchest = false
	world.set_dungeon_chest({})
	world.set_dungeon_portal({})


func _dg_reset() -> void:
	_dg_status_sent = false
	_dg_clear_objects()


func _click_npc(cid: String):
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	var t: Vector2i = tiles.get(cid, me)
	if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= NPC_RANGE:
		pending_npc = ""
		_send({"op": "npc_open", "id": cid})
		return
	pending_npc = cid   # còn xa: đi tới gần, tới nơi _npc_check sẽ tự mở
	_manual_override()
	var dest: Vector2i = t + Vector2i(signi(me.x - t.x), signi(me.y - t.y)) * 2
	world.dest = dest
	_send({"op": "goto", "x": dest.x, "y": dest.y})
	ui.add_log("server", "Đi tới %s..." % _cname(cid))
	world.queue_redraw()

## Gọi mỗi khi nhân vật mình đổi ô: tới gần NPC đã click thì mở shop; đi xa NPC đang mở thì đóng panel.
func _npc_check():
	var me: Vector2i = tiles.get(player_id, Vector2i(0, 0))
	if pending_npc != "" and tiles.has(pending_npc):
		var t: Vector2i = tiles[pending_npc]
		if maxi(absi(t.x - me.x), absi(t.y - me.y)) <= NPC_RANGE:
			var nid := pending_npc
			pending_npc = ""
			_send({"op": "npc_open", "id": nid})
	if pending_pile != "":
		var pd: Dictionary = world.piles.get(pending_pile, {})
		if pd.is_empty():
			pending_pile = ""   # hòm đã biến mất
		else:
			var pt := Vector2i(int(pd.get("x", 0)), int(pd.get("y", 0)))
			if maxi(absi(pt.x - me.x), absi(pt.y - me.y)) <= PILE_RANGE:
				var pid := pending_pile
				pending_pile = ""
				_send({"op": "ground_open", "id": pid})
	if pending_dchest:
		if world.dg_chest.is_empty():
			pending_dchest = false   # hòm đã biến mất
		else:
			var dgt := Vector2i(int(world.dg_chest.get("x", 0)), int(world.dg_chest.get("y", 0)))
			if maxi(absi(dgt.x - me.x), absi(dgt.y - me.y)) <= DCHEST_RANGE:
				pending_dchest = false
				_send({"op": "dungeon_chest_open"})
	if pending_post != "":
		for pq in world.posts:
			if str(pq.get("id", "")) == pending_post:
				if maxi(absi(int(pq.get("x", 0)) - me.x), absi(int(pq.get("y", 0)) - me.y)) <= 1:
					var tid := pending_post
					pending_post = ""
					_send({"op": "train", "id": tid})
				break
	if ground_panel.visible:
		var gd: Dictionary = world.piles.get(ground_panel.pile_id, {})
		if not gd.is_empty() and maxi(absi(int(gd.get("x", 0)) - me.x), absi(int(gd.get("y", 0)) - me.y)) > PILE_RANGE:
			ground_panel.hide_panel()   # đi xa hòm: đóng (server cũng tự đóng)
	if npc_panel.visible and tiles.has(npc_panel.npc_id):
		var t2: Vector2i = tiles[npc_panel.npc_id]
		if maxi(absi(t2.x - me.x), absi(t2.y - me.y)) > NPC_RANGE:
			npc_panel.hide_shop()
	if depot_panel.visible and tiles.has(depot_panel.npc_id):
		var t3: Vector2i = tiles[depot_panel.npc_id]
		if maxi(absi(t3.x - me.x), absi(t3.y - me.y)) > NPC_RANGE:
			depot_panel.hide_panel()
	if market_panel.visible and tiles.has(market_panel.npc_id):
		var t5: Vector2i = tiles[market_panel.npc_id]
		if maxi(absi(t5.x - me.x), absi(t5.y - me.y)) > NPC_RANGE:
			market_panel.hide_panel()
	if pointshop_panel.visible and tiles.has(pointshop_panel.npc_id):
		var t6: Vector2i = tiles[pointshop_panel.npc_id]
		if maxi(absi(t6.x - me.x), absi(t6.y - me.y)) > NPC_RANGE:
			pointshop_panel.hide_panel()
	if house_panel.visible and tiles.has(house_panel.npc_id):
		var t4: Vector2i = tiles[house_panel.npc_id]
		if maxi(absi(t4.x - me.x), absi(t4.y - me.y)) > NPC_RANGE:
			house_panel.hide_panel()

## Bật đuổi theo: bỏ điểm đánh dấu move (world.dest) để không bị kéo ngược về điểm đó; server cũng xóa dest/path của click đi trước.
func _on_chase_toggled(on: bool) -> void:
	if on:
		world.dest = Vector2i(-1, -1)
	_send({"op": "chase", "on": on})

## Người chơi tự đi (WASD / click đất / click NPC) thì tắt Auto để không giằng co với lệnh đi của Auto.
## Người chơi tự đi (phím / click đất / click NPC): TẮT chế độ đuổi theo ngay (server cũng tự tắt qua world.manual_walk và báo lại).
## Auto (target + spell + pot...) KHÔNG bị tắt: chỉ thôi tự đi. Muốn đuổi lại: bấm nút Đ hoặc phím F.
func _manual_override():
	if ui.chase_btn.button_pressed:
		ui.set_chase(false)
		ui.add_log("server", "[i]Đuổi theo: TẮT (đang đi tay). Bấm F để bật lại.[/i]")

const MOVE_HOLD_REPEAT_S := 0.05   # giữ phím: gửi lệnh đi tối đa 20 lần/giây; server tự bỏ lệnh đến sớm (chưa hết bước)
var _held_keys: Array = []         # phím đi đang giữ, theo thứ tự bấm; mỗi trục (ngang/dọc) lấy phím bấm sau cùng; giữ 2 trục = đi chéo
var _hold_t := 0.0

func _move_dir_of(k: int) -> Vector2i:
	match k:
		KEY_W, KEY_UP: return Vector2i(0, -1)
		KEY_S, KEY_DOWN: return Vector2i(0, 1)
		KEY_A, KEY_LEFT: return Vector2i(-1, 0)
		KEY_D, KEY_RIGHT: return Vector2i(1, 0)
	return Vector2i.ZERO

## Hướng đi gộp từ các phím đang giữ: mỗi trục lấy phím bấm sau cùng (ví dụ giữ Lên + Phải = chéo Đông-Bắc; Trái rồi Phải = Phải).
func _held_dir() -> Vector2i:
	var d := Vector2i.ZERO
	for k in _held_keys:
		var v := _move_dir_of(int(k))
		if v.x != 0:
			d.x = v.x
		if v.y != 0:
			d.y = v.y
	return d

## Bấm phím đi: đi 1 bước ngay, rồi _held_move lặp lại tới khi nhả phím.
func _press_move(k: int) -> void:
	_held_keys.erase(k)
	_held_keys.append(k)
	_hold_t = MOVE_HOLD_REPEAT_S
	var d := _held_dir()
	_do_move(d.x, d.y)

## Gọi mỗi khung hình: phím nào đã nhả (kể cả khi UI nuốt sự kiện nhả) thì bỏ. Giữ phím = chỉ báo HƯỚNG cho server khi nó đổi
## (+ nhắc lại mỗi HOLD_HEARTBEAT_S); server tự đi từng bước theo nhịp của nó (như click đất) nên không còn phụ thuộc ping/jitter.
## Nhả hết phím = báo hướng (0,0). Bấm nhanh (tap) vẫn chỉ là 1 lệnh `move` từ _press_move.
const HOLD_HEARTBEAT_S := 0.5
var _sent_dir := Vector2i.ZERO
var _hold_hb := 0.0

func _held_move(dt: float) -> void:
	for k in _held_keys.duplicate():
		if not Input.is_key_pressed(k as Key):
			_held_keys.erase(k)
	if not connected or world.map_loading():
		_sent_dir = Vector2i.ZERO
		return
	var d := Vector2i.ZERO
	if not _held_keys.is_empty() and not (get_viewport().gui_get_focus_owner() is LineEdit):   # đang gõ chat thì không đi
		d = _held_dir()
	if touch_dir != Vector2i.ZERO and not (get_viewport().gui_get_focus_owner() is LineEdit):   # cần điều khiển ảo (điện thoại)
		d = touch_dir
	_hold_hb -= dt
	if d != _sent_dir or (d != Vector2i.ZERO and _hold_hb <= 0.0):
		var changed := d != _sent_dir
		_sent_dir = d
		_hold_hb = HOLD_HEARTBEAT_S
		_send({"op": "walkdir", "dx": d.x, "dy": d.y})
		if changed and d != Vector2i.ZERO:
			_manual_override()
			pending_npc = ""

## Ctrl+Shift+F1 nền/tường · F2 cây+props · F3 nhân vật/quái · F4 hiệu ứng (vfx). Nhãn FPS hiện lớp đang tắt. Bấm lại để bật.
var dbg_off := {}
func _toggle_dbg(layer: String) -> void:
	if dbg_off.has(layer):
		dbg_off.erase(layer)
	else:
		dbg_off[layer] = true
	world.dbg_off = dbg_off
	_apply_vfx_visibility()
	world.queue_redraw()

## Áp cài đặt đồ họa từ SettingsPanel: cây / props (WorldView.gfx_off), hiệu ứng skill (lớp VFX), nhãn FPS.
func _apply_gfx(cfg: Dictionary) -> void:
	var off := {}
	if not bool(cfg.get("trees", true)):
		off["trees"] = true
	if not bool(cfg.get("props", true)):
		off["props"] = true
	world.gfx_off = off
	world.show_obst = bool(cfg.get("obst", true))
	world.show_mobs = bool(cfg.get("mobs", true))
	world.show_names = bool(cfg.get("names", true))
	_apply_vfx_visibility()
	if fps_label != null:
		fps_label.visible = bool(cfg.get("fps", true))
	ui.set_status_bars(bool(cfg.get("exp_bar", true)), bool(cfg.get("st_bar", true)))
	world.queue_redraw()

func _apply_vfx_visibility() -> void:
	if vfx != null and vfx.layer != null:
		var on := not dbg_off.has("vfx") and (settings_panel == null or bool(settings_panel.cfg.get("vfx", true)))
		vfx.layer.visible = on

# ---------- Đồng hồ FPS (bên phải panel nhân vật) ----------
## Xanh: tốt · Vàng: hơi lag · Đỏ: lag. Kèm "khung hình chậm nhất trong 1 giây" (ms): FPS cao mà số này vọt lên = có khung bị khựng.
const FPS_GOOD := 50.0        # >= : xanh
const FPS_OK := 30.0          # >= : vàng, thấp hơn: đỏ
const FPS_SPIKE_MS := 100.0   # khung chậm nhất vượt mức này thì ép tối thiểu màu vàng (FPS trung bình che mất khựng)
var fps_label: Label
var _fps_acc := 0.0
var _fps_frames := 0
var _fps_worst := 0.0

func _build_fps_label() -> void:
	fps_label = Label.new()
	fps_label.text = "FPS: --"
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.z_index = 100
	fps_label.add_theme_font_size_override("font_size", 11)   # nhỏ, nằm dải trên cùng màn hình
	fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	fps_label.add_theme_constant_override("outline_size", 3)
	ui.add_child(fps_label)

func _update_fps(dt: float) -> void:
	if fps_label == null:
		return
	_fps_acc += dt
	_fps_frames += 1
	_fps_worst = maxf(_fps_worst, dt)
	if _fps_acc >= 0.5:
		var fps := float(_fps_frames) / _fps_acc
		var worst_ms := _fps_worst * 1000.0
		var col := Color(0.35, 1.0, 0.45)            # xanh
		if fps < FPS_OK:
			col = Color(1.0, 0.3, 0.3)               # đỏ
		elif fps < FPS_GOOD or worst_ms >= FPS_SPIKE_MS:
			col = Color(1.0, 0.85, 0.25)             # vàng
		fps_label.text = "FPS: %d (chậm nhất %d ms)" % [int(roundf(fps)), int(roundf(worst_ms))]
		if world.map_w > 0:
			fps_label.text += "  ·  Map: %dx%d  ·  deco: %d khối" % [world.map_w, world.map_h, world.deco_count()]
		if not dbg_off.is_empty():
			fps_label.text += "  [TẮT: " + ", ".join(dbg_off.keys()) + "]"
		fps_label.add_theme_color_override("font_color", col)
		_fps_acc = 0.0
		_fps_frames = 0
		_fps_worst = 0.0
	fps_label.global_position = Vector2(10, 3)   # dải trên cùng, góc trái (trên panel nhân vật)

func _do_move(dx: int, dy: int):
	_manual_override()
	pending_npc = ""
	_send({"op": "move", "dx": dx, "dy": dy})
	if not connected:
		_move_mark(player_id, tiles.get(player_id, Vector2i(100, 100)) + Vector2i(dx, dy))

func set_target(cid: String):
	target = cid
	ui.add_log("server", "Attacking " + _cname(cid) + " ...")
	if connected and (kinds.get(cid) == "creature" or (kinds.get(cid) == "player" and cid != player_id)):
		_send({"op": "attack", "target": cid, "auto": true})  # chọn là đánh luôn (người chơi: server pvp.py kiểm luật, trái luật thì báo lý do trong log)
	_push_world()
	_push_battle()
	_push_target()

## Bật/tắt Auto: logic chạy ở server (tibia_py/auto.py); trạng thái thật về qua gói auto_state.
func _on_auto(on: bool):
	if not connected:
		ui.add_log("server", "[i]Auto cần kết nối server.[/i]")
		ui.apply_auto_state({"on": false})
		return
	_send({"op": "auto", "on": on})

func _push_target():
	if target != "" and tiles.has(target):
		ui.set_target_bar(_cname(target), int(hps.get(target, [0, 1])[0]),
			int(hps.get(target, [0, 1])[1]) if hps.has(target) else 1)
	else:
		ui.set_target_bar("", 0, 1)

func _on_centre():
	world.follow = true
	world.anchor = tiles.get(player_id, Vector2i(100, 100))
	world.queue_redraw()
	_push_minimap()

func _on_vip():
	_send({"op": "who"})

func _on_logout():
	# thoát game: server lưu nhân vật khi ngắt kết nối; quay về màn đăng nhập (đăng nhập lại nếu muốn chơi tiếp)
	pending_out.clear()
	if connected:
		ws.close()
		connected = false
		ui.set_online(false)
		ui.add_log("server", "[i]Đã đăng xuất.[/i]")
	login_screen.show_login()

func _on_cast_spell(sid: String):
	var info: Dictionary = spell_info.get(sid, {})
	if sid == "summon_creature":   # quái lấy từ bảng chọn trong Panel Spell (mặc định Orc Leader)
		var pick: String = ui.spell_panel.summon_pick
		last_cast_t = Time.get_ticks_msec() / 1000.0
		last_cast_spell = sid
		world.cast(player_id)
		_send({"op": "cast", "spell": sid, "param": pick, "target": target})
		if not connected:
			ui.add_log("server", "[i]Offline: không cast được.[/i]")
		return
	if bool(info.get("has_params", false)):
		_ask_spell_param(sid)   # Summon Creature: hỏi tên quái rồi mới cast
		return
	last_cast_element = str(info.get("element", ""))
	last_cast_t = Time.get_ticks_msec() / 1000.0
	last_cast_spell = sid
	world.cast(player_id)   # animation thi pháp (không chờ server)
	_send({"op": "cast", "spell": sid, "target": target})
	if not connected:
		ui.add_log("server", "[i]Offline: không cast được.[/i]")

func _on_chat(text: String):
	var t = text.strip_edges()
	if t == "":
		ui.chat_input.release_focus()   # Enter trên dòng trống = thoát ô chat để đi / dùng phím tắt
		return
	if t.begins_with("/g ") or t.begins_with("/guild "):
		_send({"op": "guild_say", "text": t.substr(t.find(" ") + 1).strip_edges()})   # chat guild
		return
	if t.begins_with("/"):
		_send({"op": "party_cmd", "text": t})   # lệnh chat tạm (/party invite <tên>...) cho tới khi có Panel Party
		return
	_send({"op": "say", "text": t})
	if not connected:
		ui.add_log("local", "[color=#5fb0ff]%s:[/color] %s" % [player_id, _esc(t)])

# ---------- state -> view ----------

func _place(pid: String, t: Vector2i, kind: String, pname := "", hp := 1, max_hp := 1):
	tiles[pid] = t
	kinds[pid] = kind
	if pname != "":
		names[pid] = pname
	if kind == "creature":
		hps[pid] = [hp, max_hp]
	if pid == player_id and world.follow:
		world.anchor = t
	_push_world()
	_push_battle()
	_push_minimap()

func _move_mark(pid: String, t: Vector2i):
	if not tiles.has(pid):
		_place(pid, t, kinds.get(pid, "player"))
		return
	tiles[pid] = t
	if pid == player_id:
		if world.follow:
			world.anchor = t  # camera bám theo
		if world.dest == t:
			world.dest = Vector2i(-1, -1)  # tới nơi
		_npc_check()
	_push_world()

func _remove(pid: String):
	world.looks.erase(pid)
	world.forget(pid)
	tiles.erase(pid)
	kinds.erase(pid)
	names.erase(pid)
	hps.erase(pid)
	_push_world()
	_push_battle()
	_push_minimap()
	if pid == target:
		_push_target()

func _push_top():
	_push_target()

## Thăng cấp thành công: rung + cổng + rèm đóng/mở như lúc đổi map, rồi animation lên cấp (VFX + nhân vật ăn mừng) khi rèm mở xong.
func _promotion_celebrate() -> void:
	npc_panel.hide_shop()
	world.promotion_fx()
	await get_tree().create_timer(world.promotion_fx_time()).timeout
	vfx.on_level_up(player_id)
	world.cheer(player_id)

func _push_status(msg := {}):
	var no = int(msg.get("regen_s", 0))
	ui.set_identity(my_name, int(stats.get("level", 0)), str(VOC_NAMES.get(my_voc, "")))
	ui.set_map_name(map_name)  # tên map đặt dưới minimap (thay nút Centre)
	ui.set_status([
		"Cấp độ: %d" % int(stats.get("level", 0)),
		"No: %d:%02d (food)" % [no / 60, no % 60],
	])

func _push_world():
	world.set_data(tiles, kinds, names, hps, player_id)
	world.target = target
	world.queue_redraw()
	_push_minimap()

func _push_minimap():
	world_map_panel.set_hero(map_id, tiles.get(player_id, Vector2i.ZERO), int(stats.get("level", 1)))
	ui.minimap.refresh(tiles, kinds, world.anchor, world.walls, player_id, world.gates)

func _push_battle():
	if not ui.battle_panel.visible:
		return   # bảng Battle đang đóng: khỏi duyệt/sắp xếp toàn bộ quái + dựng nút mỗi lần ai đó di chuyển (sẽ dựng lại lúc mở)
	var list := []
	var me: Vector2i = tiles.get(player_id, Vector2i(100, 100))
	for pid in tiles:
		if kinds.get(pid) == "creature" and not world.invisible.get(pid, false):
			var t: Vector2i = tiles[pid]
			list.append({"id": pid, "name": names.get(pid, pid), "hp": hps.get(pid, [0])[0],
				"d": maxi(absi(t.x - me.x), absi(t.y - me.y))})
	list.sort_custom(func(a, b): return a["d"] < b["d"])  # gần nhất lên đầu
	ui.refresh_battle(list, target)

func _push_stats():
	ui.set_hp(int(stats.get("hp", 0)), int(stats.get("max_hp", max_hp_for(int(stats.get("level", 8))))))
	ui.set_exp(int(stats["exp"]), int(stats["level"]), exp_percent(int(stats["exp"]), int(stats["level"])))


## Tường trong gói map: danh sách [x,y] (cũ) hoặc `wb` = bitmap base64 (w*h bit; bit i = ô cột i % w, hàng i / w; bit thấp trước), gọn hơn nhiều.
@warning_ignore("integer_division")
func _walls_of(msg: Dictionary) -> Array:
	if not msg.has("wb"):
		return msg.get("walls", [])
	var w := int(msg.get("w", 0))
	var h := int(msg.get("h", 0))
	var b := Marshalls.base64_to_raw(str(msg["wb"]))
	var out: Array = []
	for i in range(mini(b.size() * 8, w * h)):
		if ((b[i >> 3] >> (i & 7)) & 1) == 1:
			out.append([i % w, i / w])
	return out


func _ask_spell_param(sid: String) -> void:
	var info: Dictionary = spell_info.get(sid, {})
	var for_player := sid == "heal_friend"   # tham số là TÊN NGƯỜI CHƠI (exura sio "tên"); các spell khác (Creature Illusion...) là tên quái
	var dlg := ConfirmationDialog.new()
	dlg.title = "Tên người chơi muốn chữa" if for_player else "Tên quái muốn triệu hồi"
	var le := LineEdit.new()
	le.placeholder_text = "vd: Bob (hoặc Bob~ để gõ tắt)" if for_player else "vd: Skeleton"
	if for_player and target != "" and str(kinds.get(target, "")) == "player":
		le.text = str(names.get(target, ""))   # đang nhắm một người chơi: điền sẵn tên
	dlg.add_child(le)
	add_child(dlg)
	dlg.confirmed.connect(func():
		world.cast(player_id)
		_send({"op": "cast", "spell": sid, "param": le.text.strip_edges(), "target": target})
		dlg.queue_free())
	dlg.canceled.connect(func(): dlg.queue_free())
	dlg.popup_centered(Vector2i(340, 110))
	le.grab_focus()
