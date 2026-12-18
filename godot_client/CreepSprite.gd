class_name CreepSprite
extends RefCounted
## Sprite quái từ atlas: sprites/creeps/<slug>/<slug>_atlas.png + .json (slug = tên quái viết thường, "_" thay khoảng trắng).
## JSON: cell, feet[x,y], scale, fps{idle,walk,attack}, attack_time, hit_center[x,y] (đơn vị ô, từ chân), rows{"<state>_<S|N|W|E>"|"dead"}, frames{state:n}.
## Quái chưa có atlas -> has() = false, WorldView dùng hình tạm như cũ.

const DIRS := ["S", "N", "W", "E"]   # khớp VocSprite.Dir
static var _cache: Dictionary = {}

# ---------- "juice" (chỉnh ở đây) ----------
const SHADOW_A := 0.20          # độ đậm bóng đổ dưới chân
const SHADOW_W := 0.62          # bán trục ngang bóng / nửa khung
const SHADOW_H := 0.11          # bán trục dọc bóng / chiều cao khung
const BREATH_AMP := 0.014       # nhịp thở khi đứng (tỉ lệ chiều cao)
const WALK_BOB := 0.05          # nhún khi đi (tỉ lệ chiều cao)
const WALK_SQUASH := 0.022      # squash/stretch khi đi
const LUNGE := 0.045            # lao tới khi đánh/thi pháp (tỉ lệ chiều cao)
const HIT_SHAKE := 0.022        # rung khi trúng đòn (tỉ lệ chiều cao)
const HIT_PUSH := 0.012         # đẩy lùi khi trúng đòn (tỉ lệ chiều cao)
const DEATH_BLEND := 0.16       # giây chuyển từ khung đứng sang khung gục
const DEATH_FADE := 0.45        # giây mờ dần trước khi xác biến mất

## Bóng đổ: ảnh elip dựng sẵn 1 lần (trước đây draw_colored_polygon 16 đỉnh mỗi quái mỗi khung -> phải chia tam giác lại mỗi lần, rất tốn trên web).
static var _shadow_tex: Texture2D = null

static func shadow_fast(ci: CanvasItem, feet: Vector2, rx: float, ry: float, a := 0.20) -> void:
	if rx <= 0.5 or ry <= 0.2 or a <= 0.0:
		return
	if _shadow_tex == null:
		var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 64:
				var dd := pow((float(x) + 0.5 - 32.0) / 32.0, 2.0) + pow((float(y) + 0.5 - 16.0) / 16.0, 2.0)
				img.set_pixel(x, y, Color(0, 0, 0, clampf((1.0 - dd) * 12.0, 0.0, 1.0)))
		_shadow_tex = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_shadow_tex, Rect2(feet - Vector2(rx, ry), Vector2(rx * 2.0, ry * 2.0)), false, Color(1, 1, 1, a))

static func slug(nm: String) -> String:
	return nm.strip_edges().to_lower().replace(" ", "_")

static func _load(nm: String) -> Dictionary:
	var s := slug(nm)
	if _cache.has(s):
		return _cache[s]
	var info := {}
	var jp := "res://sprites/creeps/%s/%s_atlas.json" % [s, s]
	var ip := "res://sprites/creeps/%s/%s_atlas.png" % [s, s]
	if FileAccess.file_exists(jp) and ResourceLoader.exists(ip):
		var data = JSON.parse_string(FileAccess.get_file_as_string(jp))
		if data is Dictionary:
			info = data
			info["tex"] = load(ip)
	_cache[s] = info
	return info

static func has(nm: String) -> bool:
	return not _load(nm).is_empty()

static func attack_time(nm: String) -> float:
	return float(_load(nm).get("attack_time", 0.3))

static func cast_time(nm: String) -> float:
	return float(_load(nm).get("cast_time", attack_time(nm)))

## Chiều cao thân THẬT (px màn hình, từ chân lên đỉnh đầu) của quái `nm` ở zoom 1: quét hàng pixel đục cao nhất của khung idle hướng Nam
## (nhiều quái có ô atlas to + scale khác nhau nên không thể dùng số cố định). Cache; lỗi/không có sprite -> 0.
static var _head_cache: Dictionary = {}

static func body_height(nm: String) -> float:
	var s := slug(nm)
	if _head_cache.has(s):
		return _head_cache[s]
	var h := 0.0
	var info := _load(nm)
	if not info.is_empty() and info.has("tex"):
		var rows: Dictionary = info["rows"]
		var key := "idle_S" if rows.has("idle_S") else ("dead" if rows.has("dead") else "")
		if key != "":
			var img: Image = (info["tex"] as Texture2D).get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				var cell := int(info["cell"])
				var n := maxi(1, int(info["frames"].get("idle", 1)))
				var top := cell
				var y0 := int(rows[key]) * cell
				for f in n:
					var x0 := f * cell
					for yy in cell:
						if yy >= top:
							break
						var hit := false
						for xx in range(0, cell, 2):
							if x0 + xx < img.get_width() and y0 + yy < img.get_height() and img.get_pixel(x0 + xx, y0 + yy).a > 0.1:
								hit = true
								break
						if hit:
							top = yy
							break
				var feet_y := float(info["feet"][1])
				h = maxf(0.0, (feet_y - float(top))) * float(info.get("scale", 0.5))
	_head_cache[s] = h
	return h


## Trung tâm thân (px thật, tương đối ô) để hiệu ứng trúng đòn nhắm vào.
static func hit_center(nm: String, tile: float) -> Vector2:
	var hc: Array = _load(nm).get("hit_center", [0, -0.4])
	return Vector2(float(hc[0]), float(hc[1])) * tile

## state: VocSprite.State; dir: VocSprite.Dir
## t: giây kể từ lúc bắt đầu trạng thái. Riêng DEAD: **giây kể từ lúc chết**.
## flash: đang trúng đòn (rung + đẩy lùi). dead_left: thời gian còn nằm gục (<0 = không rõ, vẽ thẳng khung gục).
## wdist: quãng đường đã trượt (ô) khi WALK — >= 0 thì pha khung + nhún tính theo quãng đường (chân bám đất),
## < 0 thì tính theo thời gian như cũ.
static func draw(ci: CanvasItem, nm: String, tile_pos: Vector2, tile: float, state: int, dir: int, t: float,
		tint := Color.WHITE, flash := false, dead_left := -1.0, wdist := -1.0) -> void:
	var info := _load(nm)
	if info.is_empty():
		return
	var sname := "dead"
	match state:
		VocSprite.State.DEAD:
			tint = tint * Color(0.75, 0.75, 0.8)
		VocSprite.State.ATTACK:
			sname = "attack"
		VocSprite.State.CAST:
			sname = "cast" if info["rows"].has("cast_S") else "attack"
		VocSprite.State.WALK:
			sname = "walk"
		_:
			sname = "idle"
	var key := "dead" if sname == "dead" else "%s_%s" % [sname, DIRS[dir]]
	var rows: Dictionary = info["rows"]
	if not rows.has(key):
		return
	var n := int(info["frames"].get(sname, 1))
	if info.has("row_frames") and info["row_frames"].has(key):
		n = int(info["row_frames"][key])
	n = maxi(1, n)
	var cell := float(info["cell"])
	var feet := Vector2(float(info["feet"][0]), float(info["feet"][1]))
	var sc := float(info.get("scale", 0.5))
	var size := Vector2(cell, cell) * sc
	var feet_off := feet * sc
	var feet_screen := tile_pos + Vector2(tile / 2.0, tile - 1.0)
	var at := maxf(t, 0.0)
	var dirv := SpriteFx.dir_vec(dir)

	# ---------- chết: khung đứng mờ dần -> khung gục hiện ra -> mờ dần rồi biến mất ----------
	if sname == "dead" and dead_left >= 0.0:
		var k := clampf(at / DEATH_BLEND, 0.0, 1.0)
		var fade := 1.0 if dead_left >= DEATH_FADE else clampf(dead_left / DEATH_FADE, 0.0, 1.0)
		var sink := k * feet_off.y * 0.07
		shadow_fast(ci, feet_screen + Vector2(0, -1), feet_off.x * SHADOW_W,
			feet_off.y * SHADOW_H, SHADOW_A * fade)
		var stand_key := "idle_%s" % DIRS[dir]
		if k < 1.0 and rows.has(stand_key):
			var ct := tint
			ct.a *= 1.0 - k
			SpriteFx.blit(ci, info["tex"], Rect2(0.0, int(rows[stand_key]) * cell, cell, cell), feet_screen,
				feet_off, size, 1.0, 1.0 - 0.22 * k, Vector2(0, sink * 0.5), false, ct)
		var dt := tint
		dt.a *= k * fade
		SpriteFx.blit(ci, info["tex"], Rect2(float(n - 1) * cell, int(rows["dead"]) * cell, cell, cell),
			feet_screen, feet_off, size, 1.0, 1.0, Vector2(0, sink), false, dt)
		return

	# ---------- juice theo trạng thái (neo ở chân) ----------
	var kx := 1.0
	var ky := 1.0
	var off := Vector2.ZERO
	match sname:
		"idle":
			var br := sin(at * 2.1 + SpriteFx.phase_of(nm))
			ky = 1.0 + BREATH_AMP * br
			kx = 1.0 - BREATH_AMP * 0.55 * br
		"walk":
			var ph: float
			if wdist >= 0.0:
				ph = fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0)   # pha theo quãng đường: 1 chu kỳ = 2 bước = 2 ô
			else:
				var fps_w := maxf(1.0, float(info["fps"].get("walk", 6.0)))
				var cyc := maxf(0.08, float(n) / fps_w)
				ph = fposmod(at, cyc) / cyc
			var sw := sin(ph * TAU)
			off.y = -absf(sw) * feet_off.y * WALK_BOB
			ky = 1.0 + WALK_SQUASH * sw
			kx = 1.0 - WALK_SQUASH * sw
		"attack", "cast":
			var dur := maxf(0.05, float(info.get("cast_time" if sname == "cast" else "attack_time", 0.3)))
			var lunge := sin(clampf(at / dur, 0.0, 1.0) * PI)
			off += dirv * feet_off.y * LUNGE * lunge
			ky = 1.0 - 0.022 * lunge
			kx = 1.0 + 0.012 * lunge
	if flash:
		off.x += sin(at * 72.0) * feet_off.y * HIT_SHAKE
		off -= dirv * feet_off.y * HIT_PUSH

	# ---------- khung hình ----------
	var fps := float(info["fps"].get(sname, 4.0))
	var fi := posmod(int(floor(at * fps)), n)   # posmod: t âm không còn cho khung âm (mất hình)
	if sname == "walk" and wdist >= 0.0:
		fi = clampi(int(floor(fposmod(wdist / SpriteFx.WALK_STRIDE, 1.0) * float(n))), 0, n - 1)
	elif sname == "attack" or sname == "cast":
		var dur2 := float(info.get("cast_time" if sname == "cast" else "attack_time", 0.3))
		fi = clampi(int(at / maxf(0.01, dur2) * n), 0, n - 1)
	elif sname == "dead":
		fi = n - 1   # giữ khung gục cuối
	fi = clampi(fi, 0, n - 1)
	var src := Rect2(fi * cell, int(rows[key]) * cell, cell, cell)
	shadow_fast(ci, feet_screen + Vector2(0, -1), feet_off.x * SHADOW_W, feet_off.y * SHADOW_H, SHADOW_A)
	SpriteFx.blit(ci, info["tex"], src, feet_screen, feet_off, size, kx, ky, off, false, tint)