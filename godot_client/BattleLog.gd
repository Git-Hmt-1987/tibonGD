class_name BattleLog
extends RefCounted
## Dòng chữ cho tab "Battle" (khung chat): chỉ các đòn liên quan tới BẠN (bạn đánh / bạn bị đánh / hồi máu), tên quái cụ thể.
## Vd: Tấn công "Rotworm" sát thương 17 máu · "Rotworm" tấn công bạn, sát thương 9 máu · Hồi 12 máu.
## Trả "" nếu đòn không liên quan tới bạn (người khác đánh nhau gần đó) -> không ghi.

const ELEM := {"fire": "lửa", "ice": "băng", "energy": "điện", "earth": "độc", "holy": "thánh", "death": "tử", "drown": "nước",
	"lifedrain": "hút máu", "manadrain": "hút mana"}
const COL_DEALT := "#f0a030"
const COL_TAKEN := "#ff5a4a"
const COL_HEAL := "#4fd06a"
const COL_MANA := "#5fb0ff"


## ek: hit|heal|mana · me: id của bạn · tgt/src: id bị đánh / người đánh ("" nếu không rõ) · tname/sname: tên hiển thị.
static func line(ek: String, me: String, tgt: String, src: String, tname: String, sname: String, dmg: int, dtype: String, crit := false, reflect := false) -> String:
	var q_t := '"%s"' % _esc(tname)
	var q_s := '"%s"' % _esc(sname)
	var el: String = ELEM.get(dtype, "")
	var el_txt := (" (%s)" % el) if el != "" and ek == "hit" else ""
	if reflect and ek == "hit" and dmg > 0:
		el_txt += " [phản sát thương]"
	if crit and ek == "hit" and dmg > 0:
		el_txt += " [b]CHÍ MẠNG![/b]"
	if ek == "heal":
		if tgt == me:
			return "[color=%s]Hồi %d máu[/color]" % [COL_HEAL, dmg]
		if src == me:
			return "[color=%s]Hồi %s %d máu[/color]" % [COL_HEAL, q_t, dmg]
		return ""
	if ek == "mana":
		if tgt == me:
			return "[color=%s]Mana Shield hấp thụ %d[/color]" % [COL_MANA, dmg]
		return ""
	if src == me and tgt != me:
		if dmg <= 0:
			return "[color=%s]Tấn công %s: trượt[/color]" % [COL_DEALT, q_t]
		return "[color=%s]Tấn công %s sát thương %d máu%s[/color]" % [COL_DEALT, q_t, dmg, el_txt]
	if tgt == me:
		var who := (q_s + " tấn công bạn, ") if src != "" and src != me else "Bạn nhận "
		if dmg <= 0:
			return "[color=%s]%s%s[/color]" % [COL_TAKEN, (q_s + " tấn công bạn: trượt") if src != "" and src != me else "Đòn trượt", ""]
		return "[color=%s]%ssát thương %d máu%s[/color]" % [COL_TAKEN, who, dmg, el_txt] if src != "" and src != me else "[color=%s]Bạn nhận %d sát thương%s[/color]" % [COL_TAKEN, dmg, el_txt]
	return ""


static func _esc(t: String) -> String:
	return t.replace("[", "[lb]")
