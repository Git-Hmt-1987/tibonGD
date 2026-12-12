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


# ---------- Bàn phím ảo + Dán (iPad/iPhone Safari) ----------
## Safari chỉ bật bàn phím khi focus() một ô nhập chạy NGAY trong sự kiện chạm của người dùng. Godot lại xử lý chạm ở khung hình kế
## tiếp nên bàn phím không hiện. Cách làm: JS nghe `touchend`/`click` trên canvas, hỏi Godot (gọi đồng bộ) "chạm này có trúng ô nhập
## không?" -> nếu có thì focus() ngay 1 ô nhập ẩn; sau đó Godot tự chuyển focus sang ô nhập của nó và bàn phím vẫn giữ nguyên.
## Tương tự nút "Dán": đọc clipboard (navigator.clipboard.readText) phải gọi trong chính sự kiện chạm, Safari hiện thanh "Dán" để người dùng xác nhận.

static var _tree: SceneTree
static var _cb_hit
static var _cb_paste
static var _paste_target: LineEdit
static var _cb_kb_text
static var _cb_kb_enter
static var _text_target: LineEdit

const _JS := """
(function(){
  if (window.__gdKbAssist) return; window.__gdKbAssist = true;
  var d = document.createElement('input');
  d.type = 'text'; d.setAttribute('autocapitalize','off'); d.setAttribute('autocomplete','off'); d.setAttribute('autocorrect','off'); d.setAttribute('spellcheck','false');
  d.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:1px;opacity:0;border:0;padding:0;margin:0;font-size:16px;z-index:-1;';
  document.body.appendChild(d);
  var c = document.getElementById('canvas') || document.querySelector('canvas');
  var last = 0;
  function onTap(e){
    var t = (e.changedTouches && e.changedTouches[0]) || e;
    var now = Date.now(); if (e.type === 'click' && now - last < 700) return; last = now;
    var r = c.getBoundingClientRect();
    window.__gdTextHit = false; window.__gdPasteHit = false;
    if (window.__gdTextAt) window.__gdTextAt(t.clientX - r.left, t.clientY - r.top, r.width, r.height);
    if (window.__gdPasteHit && navigator.clipboard && navigator.clipboard.readText) {
      navigator.clipboard.readText().then(function(x){ if (window.__gdPaste) window.__gdPaste(x); }).catch(function(){});
    } else if (window.__gdTextHit) {
      d.type = window.__gdTextSecret ? 'password' : 'text';
      d.value = window.__gdTextValue || '';
      d.focus();
      try { d.setSelectionRange(d.value.length, d.value.length); } catch (err) {}
    } else if (document.activeElement === d) {
      d.blur();   // chạm ra ngoài ô nhập: ẩn bàn phím
    }
  }
  // Gõ vào ô ẩn -> chuyển sang ô nhập (LineEdit) của Godot đang được chạm.
  d.addEventListener('input', function(){ if (window.__gdKbText) window.__gdKbText(d.value); });
  d.addEventListener('keydown', function(e){
    if (e.key === 'Enter') { if (window.__gdKbEnter) window.__gdKbEnter(); d.blur(); }
  });
  // iOS: sau khi xoay máy kích thước trang cập nhật trễ -> nhắc canvas tính lại kích thước vài lần
  function nudge(){ [100, 400, 1000].forEach(function(ms){ setTimeout(function(){ window.dispatchEvent(new Event('resize')); }, ms); }); }
  window.addEventListener('orientationchange', nudge);
  if (window.screen && screen.orientation && screen.orientation.addEventListener) screen.orientation.addEventListener('change', nudge);
  c.addEventListener('touchend', onTap, {passive: true});
  c.addEventListener('click', onTap, {passive: true});
})();
"""

static func install_text_assist(tree: SceneTree) -> void:
	if not OS.has_feature("web"):
		return
	_tree = tree
	_cb_hit = JavaScriptBridge.create_callback(_on_hit)
	_cb_paste = JavaScriptBridge.create_callback(_on_paste)
	var w := JavaScriptBridge.get_interface("window")
	w.set("__gdTextAt", _cb_hit)
	w.set("__gdPaste", _cb_paste)
	_cb_kb_text = JavaScriptBridge.create_callback(_on_kb_text)
	_cb_kb_enter = JavaScriptBridge.create_callback(_on_kb_enter)
	w.set("__gdKbText", _cb_kb_text)
	w.set("__gdKbEnter", _cb_kb_enter)
	JavaScriptBridge.eval(_JS)

## JS gọi (đồng bộ): chạm tại (x, y) trong canvas (px CSS, canvas rộng w x cao h) có trúng ô nhập / nút Dán không?
static func _on_hit(args: Array) -> void:
	if _tree == null or args.size() < 4:
		return
	var vp := _tree.root.get_visible_rect().size
	var p := Vector2(float(args[0]) / maxf(float(args[2]), 1.0) * vp.x, float(args[1]) / maxf(float(args[3]), 1.0) * vp.y)
	var text_hit := false
	var paste_hit := false
	for n in _tree.root.find_children("*", "LineEdit", true, false):
		var le := n as LineEdit
		if le.editable and le.is_visible_in_tree() and (le.get_global_transform() * Rect2(Vector2.ZERO, le.size)).has_point(p):   # gồm cả scale của thẻ đăng nhập
			text_hit = true
			_text_target = le
	for n in _tree.get_nodes_in_group("paste_btn"):
		var b := n as Control
		if b.is_visible_in_tree() and (b.get_global_transform() * Rect2(Vector2.ZERO, b.size)).has_point(p):
			paste_hit = true
			_paste_target = b.get_meta("paste_for", null) as LineEdit
	JavaScriptBridge.eval("window.__gdTextHit=%s;window.__gdPasteHit=%s" % [str(text_hit).to_lower(), str(paste_hit).to_lower()])
	if text_hit and _text_target != null:
		JavaScriptBridge.eval("window.__gdTextValue=%s;window.__gdTextSecret=%s" % [JSON.stringify(_text_target.text), str(_text_target.secret).to_lower()])

## Ô nhập ẩn (JS) có chữ mới -> đẩy vào LineEdit đang chọn.
static func _on_kb_text(args: Array) -> void:
	if _text_target == null or not is_instance_valid(_text_target) or args.is_empty():
		return
	var t := str(args[0])
	if _text_target.max_length > 0:
		t = t.left(_text_target.max_length)
	if t == _text_target.text:
		return
	_text_target.text = t
	_text_target.caret_column = t.length()
	_text_target.text_changed.emit(t)

static func _on_kb_enter(_args: Array) -> void:
	if _text_target != null and is_instance_valid(_text_target):
		_text_target.text_submitted.emit(_text_target.text)

static func _on_paste(args: Array) -> void:
	if _paste_target == null or not is_instance_valid(_paste_target) or args.is_empty():
		return
	var t := str(args[0]).strip_edges().replace("\n", " ")
	if t == "":
		return
	_paste_target.text = t.left(_paste_target.max_length) if _paste_target.max_length > 0 else t
	_paste_target.caret_column = _paste_target.text.length()
	_paste_target.text_changed.emit(_paste_target.text)

## Nút "Dán" cạnh ô nhập: bấm = dán nội dung clipboard vào ô (xử lý ở JS trong sự kiện chạm).
static func make_paste_button(target: LineEdit, btn: Button) -> void:
	btn.set_meta("paste_for", target)
	btn.add_to_group("paste_btn")
