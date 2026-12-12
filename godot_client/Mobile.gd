class_name Mobile
extends RefCounted
## Tiện ích cho bản WEB chạy trên điện thoại / máy tính bảng (cảm ứng).
## - is_mobile(): true khi trình duyệt có con trỏ "thô" (ngón tay). Ép bằng ?mobile=1 (bật) / ?mobile=0 (tắt) trên link,
##   hoặc biến môi trường FORCE_MOBILE=1 khi thử trên máy tính.
## - ui_scale(): hệ số phóng giao diện để chiều cao logic của màn hình xấp xỉ TARGET_H (nút đủ to cho ngón tay).

const TARGET_H := 540.0   # chiều cao logic mong muốn khi xoay ngang (px giao diện)

static var _cached := -1

static func is_mobile() -> bool:
	if _cached >= 0:
		return _cached == 1
	var r := false
	if OS.get_environment("FORCE_MOBILE") != "":
		r = OS.get_environment("FORCE_MOBILE") != "0"
	elif OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('mobile')")
		if q != null and str(q) != "":
			r = str(q) == "1"
		elif OS.has_feature("web_android") or OS.has_feature("web_ios"):
			r = true
		else:
			r = bool(JavaScriptBridge.eval("window.matchMedia('(pointer: coarse)').matches"))
	_cached = 1 if r else 0
	return r

## Hệ số phóng theo cạnh NGẮN của cửa sổ (pixel thật), giới hạn 1..3.
static func ui_scale() -> float:
	var s := DisplayServer.window_get_size()
	return clampf(float(mini(s.x, s.y)) / TARGET_H, 1.0, 3.0)
