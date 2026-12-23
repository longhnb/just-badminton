extends RefCounted
## Practice-mode result text (Vietnamese). Pure functions: the label comes from what the sim CONFIRMED
## (the shot that actually left the racket, or the reason the window gave up), never from a button.
const KIND := {
	"high_serve": "Giao cao", "short_serve": "Giao ngắn", "flick": "Giao flick",
	"clear": "Phông cao", "lift": "Nâng cầu", "drop": "Bỏ nhỏ", "net": "Gài lưới", "block": "Chặn",
	"push": "Đẩy", "drive": "Tạt", "kill": "Vồ", "smash": "Đập", "jump_smash": "Đập nhảy", "half": "Đập giảm lực",
}
## sim reason -> text. Only what the log can prove; "expired" never claims the press was late.
const MISS := {
	"behind": "Cầu sau người", "reach": "Ngoài tầm", "down": "Đang nằm sàn", "angle": "Không đủ góc",
	"speed_or_tape": "Không qua được lưới", "geometry": "Không đủ góc",
	"trajectory_changed": "Cầu đổi đường", "skipped_tick": "Lỡ nhịp chạm",
	"early_or_out_of_reach": "Hết thời gian chờ", "flight_ended": "Cầu rơi trước khi chạm",
	"pause": "", "focus_lost": "",
}

## info: {kind, wanted, cut, hand, fast, air}. "Đập → Tạt" when the wanted stroke was changed.
static func hit_label(info: Dictionary) -> String:
	var kind: String = info.get("kind", "")
	var wanted: String = info.get("wanted", kind)
	var base := _name(kind, info)
	var hand: String = info.get("hand", "FH")
	if hand == "BH":
		if kind == "clear":
			base = "Ve phông"
		elif info.get("cut", false):
			base = "Ve cắt" if kind == "drop" else "Ve " + base.to_lower()
		else:
			base = "Ve " + base.to_lower()
	elif hand == "ATH":
		base = "Choàng đầu" if kind == "clear" else "Choàng đầu · " + base.to_lower()
	if wanted != kind and KIND.has(wanted):
		return "%s → %s" % [_name(wanted, info), base]
	return base

static func _name(kind: String, info: Dictionary) -> String:
	if kind == "block" and info.get("fast", false):
		return "Chặn đập"
	if info.get("cut", false):
		if kind == "drop":
			return "Cắt bỏ nhỏ"
		if kind == "net":
			return "Vê lưới"
	return KIND.get(kind, kind)

static func miss_label(reason: String) -> String:
	if reason.begins_with("serve_"):
		return "Lỗi giao cầu"
	return MISS.get(reason, "Hết thời gian chờ")
