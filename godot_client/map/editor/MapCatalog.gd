class_name MapCatalog
extends RefCounted
## Danh mục cho MapEditor: THEME (nền + decor tự sinh), KIỂU TƯỜNG (tường nổi) và BẢNG CHỌN DECOR quét thẳng từ ảnh có sẵn + ảnh tự thêm.
## Chỉ THEME và kiểu tường được báo cho client; decor bạn đặt/xoá, ô lát đi kèm trong decor (server chuyển tiếp).


# ------------------------------------------------------------------ THEME (nền)
static func themes() -> Array:
	var out: Array = [
		{"id": "grass", "name": "Đồng cỏ (Pixel Crawler)", "group": "Đồng cỏ"},
		{"id": "mine", "name": "Hầm mỏ", "group": "Hang động"},
		{"id": "hell", "name": "Địa ngục", "group": "Lửa"},
		{"id": "desert", "name": "Sa mạc", "group": "Cát"},
		{"id": "sky", "name": "Trời mây", "group": "Mây"},
		{"id": "seabed", "name": "Đáy biển", "group": "Biển"},
		{"id": "dead", "name": "Thành phố chết (Necropolis)", "group": "Hang động"},
		{"id": "cursed", "name": "Thành phố nguyền rủa (Cursed Haven)", "group": "Hang động"},
		{"id": "dungeon", "name": "Hầm ngục (tường gạch, nâu)", "group": "Tường nổi"},
		{"id": "dungeon_crypt", "name": "Hầm ngục (tường gạch, xám xanh)", "group": "Tường nổi"},
		{"id": "dungeon_ember", "name": "Hầm ngục (tường gạch, đỏ than)", "group": "Tường nổi"},
		{"id": "stonewall", "name": "Tường đá ngoài trời (sàn cỏ)", "group": "Tường nổi"},
		{"id": "icewall", "name": "Tường băng (sàn tuyết)", "group": "Tường nổi"},
		{"id": "lavawall", "name": "Tường nham thạch (hồ dung nham)", "group": "Tường nổi"},
		{"id": "swamp", "name": "Đầm lầy (bờ sậy, nước đục)", "group": "Tường nổi"},
		{"id": "savanna", "name": "Thảo nguyên / rừng thú hoá (tán rừng)", "group": "Tường nổi"},
		{"id": "lizard", "name": "Phế tích Lizard / Draken (sa thạch)", "group": "Tường nổi"},
		{"id": "factory", "name": "Nhà máy (tấm thép, vạch cảnh báo)", "group": "Tường nổi"},
		{"id": "coast", "name": "Bờ biển (cát, nước nông có bọt)", "group": "Tường nổi"},
		{"id": "mushroom", "name": "Rừng nấm (mũ nấm khổng lồ)", "group": "Tường nổi"},
	]
	for t in MapCustom.reg()["themes"]:
		out.append({"id": str(t["id"]), "name": str(t["name"]), "group": str(t.get("group", "Tự thêm")), "custom": true})
	return out


## Kiểu tường = tường nổi (MapArtDungeon). Không chọn (NONE_ID) = tường theo theme. Ghép được với MỌI theme nền.
static func wall_styles() -> Array:
	return [
		{"id": "kit_dungeon", "name": "Hầm ngục (gạch nâu)", "group": "Tường nổi", "kit": "dungeon"},
		{"id": "kit_dungeon_crypt", "name": "Hầm ngục (gạch xám xanh)", "group": "Tường nổi", "kit": "dungeon_crypt"},
		{"id": "kit_dungeon_ember", "name": "Hầm ngục (gạch đỏ than)", "group": "Tường nổi", "kit": "dungeon_ember"},
		{"id": "kit_stonewall", "name": "Đá ngoài trời (đá tảng, rêu)", "group": "Tường nổi", "kit": "stonewall"},
		{"id": "kit_icewall", "name": "Băng", "group": "Tường nổi", "kit": "icewall"},
		{"id": "kit_lavawall", "name": "Nham thạch", "group": "Tường nổi", "kit": "lavawall"},
		{"id": "kit_swamp", "name": "Đầm lầy (bờ sậy)", "group": "Tường nổi", "kit": "swamp"},
		{"id": "kit_savanna", "name": "Tán rừng", "group": "Tường nổi", "kit": "savanna"},
		{"id": "kit_lizard", "name": "Đá sa thạch Lizard", "group": "Tường nổi", "kit": "lizard"},
		{"id": "kit_factory", "name": "Tấm thép nhà máy", "group": "Tường nổi", "kit": "factory"},
		{"id": "kit_coast", "name": "Nước nông bờ biển", "group": "Tường nổi", "kit": "coast"},
		{"id": "kit_mushroom", "name": "Mũ nấm khổng lồ", "group": "Tường nổi", "kit": "mushroom"},
	]


## Kiểu tường mặc định khi mở map chưa ghi wall_style: theme tường nổi dùng chính kit của nó, còn lại theo theme ("none").
static func default_wall(theme: String) -> String:
	if MapArtDungeon.handles(theme):
		return "kit_" + theme
	return "none"


## Nhóm theo chủ đề: [{group, items:[entry...]}] giữ thứ tự xuất hiện đầu tiên.
static func grouped(entries: Array) -> Array:
	var order: Array = []
	var by := {}
	for e in entries:
		var g: String = e["group"]
		if not by.has(g):
			by[g] = []
			order.append(g)
		by[g].append(e)
	var out: Array = []
	for g in order:
		out.append({"group": g, "items": by[g]})
	return out


# ------------------------------------------------------------------ BẢNG CHỌN DECOR (quét từ ảnh)
## Khoá sprite có dạng "<gói>/<loại>/<tên>" (MapMeta.M); ảnh tự thêm là "custom/<tên>". Không cần bảng viết tay: thêm ảnh vào assets là tự có.
const CAT_NAMES := {"tree": "Cây", "bush": "Bụi", "plant": "Cây nhỏ & hoa", "rock": "Đá", "prop": "Vật dụng", "deco": "Trang trí", "house": "Nhà"}
const CAT_ORDER := ["tree", "bush", "plant", "rock", "prop", "deco", "house"]
const PACK_NAMES := {"classic": "Classic", "pixelcrawler": "Pixel Crawler", "seabed": "Đáy biển", "custom": "Của bạn"}


static func palette_cats() -> Array:
	var out: Array = [["all", "Tất cả"]]
	for c in CAT_ORDER:
		out.append([c, CAT_NAMES[c]])
	return out


static func palette_packs() -> Array:
	var out: Array = [["all", "Tất cả"]]
	for p in PACK_NAMES:
		out.append([p, PACK_NAMES[p]])
	return out


## Loại của 1 khoá sprite ("tree", "prop"...). Ảnh tự thêm: theo mục kind trong sổ đăng ký (cây = "tree", còn lại "prop").
static func category_of(key: String) -> String:
	if key.begins_with("custom/"):
		for d in MapCustom.reg()["deco"]:
			if (d["keys"] as Array).has(key):
				return "tree" if str(d.get("kind", "prop")) == "tree" else "prop"
		return "prop"
	var parts := key.split("/")
	return parts[1] if parts.size() >= 3 else ""


static func is_tree(key: String) -> bool:
	return category_of(key) == "tree"


## Danh sách khoá cho bảng chọn, lọc theo loại (hoặc "all") và gói (hoặc "all"), xếp theo tên.
static func palette_keys(cat: String, pack: String) -> Array:
	var out: Array = []
	for k in MapMeta.M.keys():
		var parts := String(k).split("/")
		if parts.size() < 3 or not CAT_NAMES.has(parts[1]):
			continue
		if (cat != "all" and parts[1] != cat) or (pack != "all" and parts[0] != pack):
			continue
		out.append(String(k))
	if pack == "all" or pack == "custom":
		for k in MapCustom.reg()["meta"].keys():
			var kk := String(k)
			if kk.begins_with("custom/") and (cat == "all" or category_of(kk) == cat):
				out.append(kk)
	out.sort()
	return out

