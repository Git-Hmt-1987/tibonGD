class_name GroundPanel
extends PanelContainer
## Panel mở hòm xác quái / đống đồ trên đất (server ground.py). Click hòm trên bản đồ (đứng cùng ô hoặc ô kề) ->
## server gửi `ground_container`: {id,name,kind,corpse,x,y,lock,locked,items:[{slot,id,n}],names}.
## Nhặt từng slot (`ground_take`) hoặc nhặt hết (`ground_take_all`). Server kiểm tầm / khóa chủ xác / cân nặng và gửi lại
## `ground_container` sau mỗi thao tác (hoặc `ground_remove`/`ground_close` khi hòm hết). Panel chỉ gửi yêu cầu và vẽ lại.

signal take(pile_id: String, slot: int, item: int)
signal take_all(pile_id: String)
signal take_pack(pile_id: String, idx: int)   # nhặt container có ruột (`packs[idx]` trong ground_container)
signal closed(pile_id: String)

const PANEL_W := 440.0
const PANEL_H := 470.0
const PER_PAGE := 6
const ROW_H := 54

var pile_id := ""
var data := {}
var title_lab: Label
var lock_lab: Label
var rows: VBoxContainer
var pager: Pager
var btn_all: Button

func build() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	set_anchors_preset(Control.PRESET_TOP_LEFT)   # tự đặt vị trí/kích thước trong _center() (như DepotPanel)
	get_viewport().size_changed.connect(_center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	UiKit.head_sep(head)
	title_lab = UiKit.title("Xác", 17)
	title_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lab)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(hide_panel)
	head.add_child(close_btn)
	lock_lab = UiKit.lab("", 12, Color(0.4, 0.4, 0.45))
	lock_lab.add_theme_color_override("font_color", UiTheme.muted())
	v.add_child(lock_lab)
	UiKit.block_world(self)
	var area := VBoxContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	v.add_child(area)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	area.add_child(rows)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	btn_all = RowKit.act_btn("Nhặt hết", true, 96)
	btn_all.pressed.connect(_on_take_all)
	foot.add_child(btn_all)
	pager = Pager.new()
	pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.page_changed.connect(func(_p): _refresh())
	foot.add_child(pager)
	pager.attach_wheel(area)

func _on_take_all() -> void:
	if pile_id != "":
		take_all.emit(pile_id)

## Server gửi `ground_container` (mở hòm, hoặc sau mỗi thao tác): vẽ lại. Hòm khác lần trước thì về trang 1.
func show_panel(msg: Dictionary) -> void:
	if str(msg.get("id", "")) != pile_id:
		pager.page = 0
	pile_id = str(msg.get("id", ""))
	data = msg
	visible = true
	_refresh()
	_center()

func _center() -> void:
	RowKit.center(self, PANEL_W, PANEL_H)

## Người chơi bấm X / đóng tay: báo server.
func hide_panel() -> void:
	if visible:
		visible = false
		closed.emit(pile_id)

## Server đã đóng/xoá hòm (đi xa, hòm biến mất): chỉ ẩn, không báo lại.
func hide_silent(for_id := "") -> void:
	if for_id == "" or for_id == pile_id:
		visible = false

func _refresh() -> void:
	var name_s := str(data.get("name", ""))
	title_lab.text = ("Xác %s" % name_s) if str(data.get("kind", "corpse")) == "corpse" else ("Đồ trên đất" if name_s == "" else name_s)
	var lock := int(data.get("lock", 0))
	lock_lab.text = "Khóa nhặt: còn %d giây (chỉ người đánh nhiều nhất nhặt được)" % lock if lock > 0 else ("Ai cũng nhặt được · không tự biến mất" if bool(data.get("perm", false)) else "Ai cũng nhặt được")
	var list: Array = []
	for pk in data.get("packs", []):   # container (có ruột) trước, rồi đồ thường
		var d: Dictionary = (pk as Dictionary).duplicate()
		d["_pack"] = true
		list.append(d)
	list.append_array(data.get("items", []))
	btn_all.disabled = list.is_empty()
	for c in rows.get_children():
		rows.remove_child(c)   # gỡ ngay để min-size không cộng dồn thẻ cũ
		c.queue_free()
	pager.set_total(list.size(), PER_PAGE)
	if list.is_empty():
		rows.add_child(UiKit.lab("(Trống)", 13, Color(0.4, 0.4, 0.45)))
	else:
		for r in Pager.slice(list, pager.page, PER_PAGE):
			rows.add_child(_item_row(r))
	_center()
	call_deferred("_center")

func _item_row(r: Dictionary) -> Control:
	var card := RowKit.row_card(ROW_H)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	var iid := int(r.get("id", 0))
	if r.has("_pack"):
		var pidx := int(r.get("idx", 0))
		var pnm := str(r.get("name", "")).capitalize()
		if pnm == "":
			pnm = TibiaUI.name_of(iid).capitalize()
		h.add_child(RowKit.item_icon(iid, pnm, 44))
		var pnb := RowKit.name_box(pnm, "Container có đồ bên trong")
		pnb.tooltip_text = pnm
		h.add_child(pnb)
		var pb := RowKit.act_btn("Nhặt", true, 64)
		pb.pressed.connect(func(): take_pack.emit(pile_id, pidx))
		h.add_child(pb)
		return card
	var n := maxi(1, int(r.get("n", 1)))
	var slot := int(r.get("slot", 0))
	var nm := str((data.get("names", {}) as Dictionary).get(str(iid), ""))
	if nm == "" or nm == str(iid):
		nm = TibiaUI.name_of(iid)
	h.add_child(RowKit.item_icon(iid, nm, 44))
	var nb := RowKit.name_box(nm, "x%s" % UiKit.fmt_int(n))
	nb.tooltip_text = nm
	h.add_child(nb)
	var b := RowKit.act_btn("Nhặt", true, 64)
	b.pressed.connect(func(): take.emit(pile_id, slot, iid))
	h.add_child(b)
	return card
