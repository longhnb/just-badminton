extends CanvasLayer
## All 2D UI: scoreboard, call-outs, score pop-ups, chat feed, Tab stats board,
## off-screen shuttle indicator, slow-mo spotlight vignette, menu, pause and end screens.
## It owns no game state: Game feeds it a Match each frame and listens to its signals.
const Match = preload("res://src/match_sim.gd")
const K = preload("res://src/ui_kit.gd")

signal play_pressed
signal menu_pressed
signal level_selected(level: String)
signal points_selected(points: int)
signal venue_selected(venue: String)
signal drill_selected(id: String)

enum Mode { MENU, PLAY, PAUSE, END }

const VIEW := Vector2(1280, 720)
const HINT_POINTS := 2        # the control hint is shown until this many points have been played
const SPOT_SHADER := """
shader_type canvas_item;
uniform vec2 spot = vec2(0.5, 0.5);
uniform float amount = 0.0;
uniform float radius = 0.2;
uniform float aspect = 1.7778;
void fragment() {
	float d = length((UV - spot) * vec2(aspect, 1.0));
	float v = smoothstep(radius, radius + 0.42, d);
	float glow = smoothstep(radius * 0.9, 0.0, d) * 0.10;
	COLOR = vec4(mix(vec3(0.02, 0.02, 0.05), vec3(1.0, 0.97, 0.88), glow), clamp(v * 0.66 + glow * 0.3, 0.0, 1.0) * amount);
}
"""

## Marker that points at the shuttle when it is outside the view (bubble + arrow), as in JV.
class Bubble extends Control:
	var ring := Color.WHITE
	var dir := Vector2.UP
	func _draw() -> void:
		var tip := dir * 44.0
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, dir * 30.0 + side * 9.0, dir * 30.0 - side * 9.0]), ring)
		draw_circle(Vector2.ZERO, 27.0, Color(0.07, 0.08, 0.11, 0.92))
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 48, ring, 4.0, true)
		# shuttle glyph: cork + feather skirt
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 1), Vector2(3, 1), Vector2(9, -14), Vector2(-9, -14)]), Color("fffdf4"))
		draw_circle(Vector2(0, 5), 5.5, Color("ffb938"))

var mode: int = Mode.MENU
var _score := Label.new()
var _sub := Label.new()
var _panel := Panel.new()
var _you: Label
var _cpu: Label
var _srv := Panel.new()
var _call := Label.new()
var _pop_a: Label
var _pop_b: Label
var _pop_dash: Label
var _rally: Label
var _hint: Label
var _pause := Control.new()
var _chat_box := Control.new()
var _chat: Array = []
var _tab := Control.new()
var _tab_rows: Array = []
var _tab_foot: Label
var _bubble := Bubble.new()
var _spot_rect := ColorRect.new()
var _spot_mat := ShaderMaterial.new()
var _menu := Control.new()
var _end := Control.new()
var _end_title: Label
var _end_stats: Label
var _end_again_btn: Button
var _drill_mode := false
var _drill_bar := Panel.new()
var _drill_title: Label
var _drill_counts: Label
var _drill_reason: Label
var _level_btns := {}
var _points_btns := {}
var _venue_btns := {}
var _call_tw: Tween
var _pop_tw: Tween
var _pop_until := 0.0

func _ready() -> void:
	layer = 10
	_build_scoreboard()
	_build_calls()
	_build_chat()
	_build_tab()
	_build_indicator()
	_build_spot()
	_build_menu()
	_build_end()
	set_mode(Mode.MENU)

# ---------------------------------------------------------------- construction
func _build_scoreboard() -> void:
	var sb := K.rbox(Color("14151cf2"), 0)
	sb.corner_radius_bottom_left = 18
	sb.corner_radius_bottom_right = 18
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(516, 0)
	_panel.size = Vector2(248, 62)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_you = K.pill(self, "you", Rect2(392, 3, 136, 42), 22, K.GREEN, Color("0f1a14"), 3)
	_cpu = K.pill(self, "cpu", Rect2(752, 3, 136, 42), 22, K.MAGENTA, Color("0f1a14"), 3)
	K.style(_score, 34, Color.WHITE, K.INK, 7, 900)
	_score.position = Vector2(516, 1)
	_score.size = Vector2(248, 42)
	add_child(_score)
	K.style(_sub, 12, Color("d8dbe6"), K.INK, 0, 700)
	_sub.position = Vector2(516, 41)
	_sub.size = Vector2(248, 18)
	add_child(_sub)
	_srv.add_theme_stylebox_override("panel", K.rbox(Color.WHITE, 6, K.INK, 2))
	_srv.size = Vector2(12, 12)
	_srv.position = Vector2(454, 50)
	_srv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_srv)
	_rally = K.pill(self, "", Rect2(1090, 14, 170, 40), 18, Color("1d7a63e6"))
	_rally.visible = false
	_hint = K.label(self, "", Rect2(240, 672, 800, 30), 17, Color.WHITE, K.INK, 6, 700)
	_build_pause()

## Not full screen: only the two buttons take clicks.
func _build_pause() -> void:
	add_child(_pause)
	K.pill(_pause, "PAUSED", Rect2(490, 300, 300, 80), 34, Color("14233ae6"))
	_pause.add_child(K.button("PLAY AGAIN", Rect2(500, 400, 280, 64), func(): play_pressed.emit(), 28))
	_pause.add_child(K.button("MENU", Rect2(560, 480, 160, 44), func(): menu_pressed.emit(), 18))
	_pause.visible = false

func _build_calls() -> void:
	K.style(_call, 64, Color("ff2fb4"), Color.WHITE, 18, 900)
	_call.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_call.add_theme_constant_override("shadow_offset_y", 5)
	_call.position = Vector2(240, 150)
	_call.size = Vector2(800, 90)
	_call.pivot_offset = Vector2(400, 45)
	_call.visible = false
	add_child(_call)
	_pop_a = K.pill(self, "0", Rect2(468, 84, 112, 76), 52, Color("fbf8ffee"), Color(0, 0, 0, 0), 0, K.INK)
	_pop_b = K.pill(self, "0", Rect2(700, 84, 112, 76), 52, Color("fbf8ffee"), Color(0, 0, 0, 0), 0, K.INK)
	for l in [_pop_a, _pop_b]:
		l.add_theme_constant_override("outline_size", 0)
		l.pivot_offset = l.size * 0.5
	_pop_dash = K.label(self, "-", Rect2(590, 84, 100, 76), 50, Color.WHITE, K.INK, 10, 900)
	_set_pop_visible(false)

func _build_chat() -> void:
	_chat_box.position = Vector2(18, 470)
	_chat_box.size = Vector2(420, 180)
	_chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chat_box)

func _build_tab() -> void:
	_tab.position = Vector2(300, 150)
	_tab.size = Vector2(680, 300)
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", K.rbox(Color("14151cea"), 22))
	bg.size = _tab.size
	_tab.add_child(bg)
	var heads := ["player", "pts", "smash", "ace"]
	var xs := [30.0, 350.0, 455.0, 560.0]
	for i in heads.size():
		var h := K.label(_tab, heads[i], Rect2(xs[i], 22, 90, 26), 15, Color("9aa0b5"), K.INK, 0, 700)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
	for r in 2:
		var row := {}
		var y := 70.0 + r * 78.0
		var tag := K.pill(_tab, "you" if r == 0 else "cpu", Rect2(24, y, 150, 54), 24, K.GREEN if r == 0 else K.MAGENTA, K.INK, 3)
		row["tag"] = tag
		var cells := []
		for i in range(1, heads.size()):
			cells.append(K.label(_tab, "0", Rect2(xs[i] - 10, y + 6, 90, 44), 28, Color.WHITE, K.INK, 6, 900))
		row["cells"] = cells
		_tab_rows.append(row)
	_tab_foot = K.label(_tab, "", Rect2(0, 240, 680, 40), 17, Color("c9cde0"), K.INK, 0, 700)
	_tab.visible = false
	add_child(_tab)

func _build_indicator() -> void:
	_bubble.visible = false
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble)

func _build_spot() -> void:
	var sh := Shader.new()
	sh.code = SPOT_SHADER
	_spot_mat.shader = sh
	_spot_rect.material = _spot_mat
	_spot_rect.color = Color.WHITE
	_spot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_spot_rect)
	_spot_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_spot_rect.visible = false

func _build_menu() -> void:
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.07, 0.11, 0.84)
	_menu.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	K.label(_menu, "just badminton", Rect2(0, 56, 1280, 110), 84, Color.WHITE, Color("0e7d59"), 16, 900)
	K.label(_menu, "aim with the mouse  ·  click once to swing", Rect2(0, 160, 1280, 32), 22, Color("e9ecf5"), K.INK, 0, 700)
	K.label(_menu, "OPPONENT", Rect2(300, 222, 200, 22), 14, Color("c9cde0"), K.INK, 0, 800).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var x := 300.0
	for k in ["easy", "medium", "hard"]:
		var b := K.button(k.capitalize(), Rect2(x, 248, 120, 46), func(): level_selected.emit(k); K.mark_selected(_level_btns, k))
		_level_btns[k] = b
		_menu.add_child(b)
		x += 130.0
	K.label(_menu, "FIRST TO", Rect2(720, 222, 200, 22), 14, Color("c9cde0"), K.INK, 0, 800).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	x = 720.0
	for k in [7, 11, 21]:
		var b2 := K.button(str(k), Rect2(x, 248, 84, 46), func(): points_selected.emit(k); K.mark_selected(_points_btns, k))
		_points_btns[k] = b2
		_menu.add_child(b2)
		x += 94.0
	K.label(_menu, "VENUE", Rect2(300, 302, 200, 22), 14, Color("c9cde0"), K.INK, 0, 800).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	x = 300.0
	for k in ["gym", "arena"]:
		var b3 := K.button("Nationals" if k == "arena" else "Gym", Rect2(x, 326, 130, 40), func(): venue_selected.emit(k); K.mark_selected(_venue_btns, k), 18)
		_venue_btns[k] = b3
		_menu.add_child(b3)
		x += 140.0
	_menu.add_child(K.button("PLAY", Rect2(720, 304, 272, 64), func(): play_pressed.emit(), 32))
	K.label(_menu, "TRAINING", Rect2(300, 380, 200, 22), 14, Color("c9cde0"), K.INK, 0, 800).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	x = 300.0
	for pair: Array in [["smash_defense", "SMASH DEFENSE"], ["corners", "4 CORNERS"], ["serve", "SERVE"]]:
		var did: String = pair[0]
		var b4 := K.button(pair[1], Rect2(x, 404, 210, 42), func(): drill_selected.emit(did), 17)
		_menu.add_child(b4)
		x += 224.0
	var help := "WASD  run     SHIFT + direction  dive to save     SPACE  hop (press, then LEFT CLICK / E on the way up to smash)\nMOUSE left / right  picks the side; the stroke decides how deep\nLEFT CLICK  deep (clear / lift / serve high)     RIGHT CLICK  short (drop / net / block)     E  attack (smash / drive / push)\nQ held with a smash  = half power     click a little EARLY: the game picks the best contact within 0.2 s\nA fast smash coming: RIGHT CLICK blocks it, LEFT CLICK lifts it\nSERVE  click to toss, click again to hit (left = high, right = short, E = flick)          Tab  stats     P  pause"
	K.label(_menu, help, Rect2(0, 464, 1280, 210), 17, Color("fff9e6"), Color("10223a"), 6, 700)

func _build_end() -> void:
	add_child(_end)
	_end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.07, 0.11, 0.7)
	_end.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_title = K.label(_end, "", Rect2(0, 170, 1280, 100), 76, Color.WHITE, Color("10223a"), 14, 900)
	_end_stats = K.label(_end, "", Rect2(0, 290, 1280, 140), 24, Color.WHITE, K.INK, 6, 800)
	_end_again_btn = K.button("PLAY AGAIN", Rect2(500, 450, 280, 64), func(): play_pressed.emit(), 28)
	_end.add_child(_end_again_btn)
	_end.add_child(K.button("MENU", Rect2(560, 530, 160, 44), func(): menu_pressed.emit(), 18))
	_build_drill_bar()

func _build_drill_bar() -> void:
	_drill_bar.add_theme_stylebox_override("panel", K.rbox(Color("14151cf2"), 14))
	_drill_bar.position = Vector2(400, 8)
	_drill_bar.size = Vector2(480, 64)
	_drill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drill_bar.visible = false
	add_child(_drill_bar)
	_drill_title = K.label(_drill_bar, "", Rect2(16, 6, 220, 22), 14, Color("37e271"), K.INK, 0, 800)
	_drill_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_drill_counts = K.label(_drill_bar, "", Rect2(16, 28, 448, 30), 20, Color.WHITE, K.INK, 4, 800)
	_drill_counts.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_drill_reason = K.label(self, "", Rect2(340, 80, 600, 32), 20, Color("ffd23f"), K.INK, 6, 800)
	_drill_reason.visible = false

# ---------------------------------------------------------------- public API
func setup(level: String, points: int, venue: String) -> void:
	K.mark_selected(_level_btns, level)
	K.mark_selected(_points_btns, points)
	K.mark_selected(_venue_btns, venue)

func select_venue(venue: String) -> void:
	K.mark_selected(_venue_btns, venue)

func set_mode(new_mode: int) -> void:
	mode = new_mode
	var playing := mode == Mode.PLAY or mode == Mode.PAUSE or mode == Mode.END
	for n in [_panel, _score, _sub, _you, _cpu, _srv, _hint, _chat_box]:
		n.visible = playing and not _drill_mode
	_drill_bar.visible = playing and _drill_mode
	if not _drill_mode or not playing:
		_drill_reason.visible = false
	_menu.visible = mode == Mode.MENU
	_end.visible = mode == Mode.END
	_pause.visible = mode == Mode.PAUSE
	if mode == Mode.MENU:
		_call.visible = false
		_set_pop_visible(false)
		_bubble.visible = false
		_tab.visible = false
		set_spot(Vector2(0.5, 0.5), 0.0)

func set_drill_active(on: bool) -> void:
	_drill_mode = on
	_end_again_btn.text = "AGAIN" if on else "PLAY AGAIN"
	set_mode(mode)

func refresh_drill(title: String, shot_n: int, total: int, returned: int, in_zone: int, reason: String) -> void:
	_drill_title.text = "%s   ·   %d/%d" % [title, mini(shot_n, total), total]
	_drill_counts.text = "trả được: %d/%d     đúng vùng: %d/%d" % [returned, total, in_zone, total]
	_drill_reason.text = reason
	_drill_reason.visible = _drill_mode and mode == Mode.PLAY and reason != ""

## The key lights sit bottom-left: lift the chat above them and keep the hint clear of them.
func set_keys_visible(on: bool) -> void:
	_chat_box.position.y = 360.0 if on else 470.0
	_hint.position.x = 290.0 if on else 240.0
	_hint.size.x = 700.0 if on else 800.0

func call_out(text: String, col: Color, secs := 1.6) -> void:
	_call.text = text
	_call.add_theme_color_override("font_color", col)
	_call.visible = true
	_call.modulate.a = 1.0
	_call.scale = Vector2.ONE * 1.35
	if _call_tw:
		_call_tw.kill()
	_call_tw = create_tween().set_ignore_time_scale(true)
	_call_tw.tween_property(_call, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_call_tw.tween_interval(maxf(secs - 0.45, 0.1))
	_call_tw.tween_property(_call, "modulate:a", 0.0, 0.3)
	_call_tw.tween_callback(func(): _call.visible = false)

func show_points(a: int, b: int, scorer: int) -> void:
	_pop_a.text = str(a)
	_pop_b.text = str(b)
	_set_pop_visible(true)
	_pop_until = Time.get_ticks_msec() / 1000.0 + 1.8
	var hot: Label = _pop_a if scorer == 0 else _pop_b
	hot.scale = Vector2.ONE * 1.3
	if _pop_tw:
		_pop_tw.kill()
	_pop_tw = create_tween().set_ignore_time_scale(true)
	_pop_tw.tween_property(hot, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func chat(who: String, text: String, col: Color) -> void:
	var l := Label.new()
	l.text = "%s: %s" % [who, text]
	K.style(l, 17, Color.WHITE, K.INK, 6, 800)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", col)
	l.size = Vector2(420, 26)
	_chat_box.add_child(l)
	_chat.append({"node": l, "born": Time.get_ticks_msec() / 1000.0})
	while _chat.size() > 6:
		_chat.pop_front().node.queue_free()
	_layout_chat()

func clear_chat() -> void:
	for c in _chat:
		c.node.queue_free()
	_chat.clear()

func set_tab(on: bool, m: Match = null) -> void:
	_tab.visible = on and mode != Mode.MENU
	if _tab.visible and m != null:
		for r in 2:
			var cells: Array = _tab_rows[r].cells
			cells[0].text = str(m.stats.points[r])
			cells[1].text = str(m.stats.smash[r])
			cells[2].text = str(m.stats.aces[r])
		_tab_foot.text = "longest rally  %d     ·     first to %d, win by 2" % [m.longest, m.target_score]

## Spotlight for slow-mo moments: `uv` is the focus in 0..1 screen space.
func set_spot(uv: Vector2, amount: float) -> void:
	_spot_rect.visible = amount > 0.002
	_spot_mat.set_shader_parameter("spot", uv)
	_spot_mat.set_shader_parameter("amount", amount)

func show_end(winner: int, m: Match) -> void:
	set_mode(Mode.END)
	_end_title.text = "YOU WIN!" if winner == 0 else "CPU WINS"
	_end_title.add_theme_color_override("font_color", Color("6dff9a") if winner == 0 else Color("ff8a8a"))
	_end_stats.text = "%d  -  %d\nsmashes %d / %d     longest rally %d" % [m.score[0], m.score[1], m.stats.smash[0], m.stats.smash[1], m.longest]

func show_drill_end(title: String, returned: int, in_zone: int, total: int) -> void:
	set_mode(Mode.END)
	_end_title.text = title
	_end_title.add_theme_color_override("font_color", Color("6dff9a") if in_zone >= 8 else Color("ffd23f"))
	_end_stats.text = "trả được: %d / %d\nđúng vùng: %d / %d" % [returned, total, in_zone, total]

## Per-frame refresh from the simulation. `cam` is only used to project the shuttle.
static func score_text(m: Match) -> String:
	return "%d  —  %d" % [m.score[0], m.score[1]]

## The scoreboard shows something else than the match holds (diagnostics only).
func score_mismatch(m: Match) -> bool:
	return mode != Mode.MENU and _score.text != score_text(m)

func refresh(m: Match, cam: Camera3D, shuttle_at: Vector3 = m.shuttle) -> void:
	if mode == Mode.MENU:
		return
	_score.text = score_text(m)
	_sub.text = "game 1   ·   to %d" % m.target_score
	_srv.position.x = (460.0 if m.server == 0 else 820.0) - 6.0
	_rally.visible = m.phase == Match.Phase.RALLY and m.rally >= 4
	_rally.text = "RALLY  %d" % m.rally
	_hint.text = _hint_for(m) if mode == Mode.PLAY else ""
	var now := Time.get_ticks_msec() / 1000.0
	if _pop_until > 0.0 and now > _pop_until:
		_pop_until = 0.0
		_set_pop_visible(false)
	_update_chat(now)
	_update_bubble(m, cam, shuttle_at)

static func _hint_for(m: Match) -> String:
	if m.score[0] + m.score[1] >= HINT_POINTS:
		return ""                 # later it would only cover the feet of a player at the baseline
	match m.phase:
		Match.Phase.SERVE:
			return "click to toss, click again to hit   ·   left = high, right = short, E = flick   ·   the ring is kept in the right box" if m.server == 0 else "cpu is serving…"
		Match.Phase.TOSS:
			return "now click: left = high deep, right = short, E = flick" if m.server == 0 else ""
		Match.Phase.RALLY:
			return "left = deep  ·  right = short / block  ·  E = attack  ·  click a touch early, the game finds the contact" if m.rally < 3 else ""
	return ""

# ---------------------------------------------------------------- internals
func _set_pop_visible(v: bool) -> void:
	_pop_a.visible = v
	_pop_b.visible = v
	_pop_dash.visible = v

func _layout_chat() -> void:
	var y := 0.0
	for c in _chat:
		c.node.position = Vector2(0, y)
		y += 26.0

func _update_chat(now: float) -> void:
	for c in _chat.duplicate():
		var age: float = now - c.born
		c.node.modulate.a = clampf((9.0 - age) / 1.5, 0.0, 1.0)
		if age > 9.0:
			c.node.queue_free()
			_chat.erase(c)
			_layout_chat()

## Pure helper (unit-tested): where the off-screen marker sits and which way it points.
## `p` is the projected shuttle position, `behind` flips it when it is behind the camera.
static func edge_indicator(view: Rect2, inner: Rect2, p: Vector2, behind: bool) -> Dictionary:
	var c := view.get_center()
	var q := c - (p - c) if behind else p
	if not behind and inner.has_point(q):
		return {"visible": false, "pos": q, "dir": Vector2.UP}
	var d := q - c
	if d.length() < 0.001:
		d = Vector2.UP
	var kx := INF if absf(d.x) < 0.0001 else inner.size.x * 0.5 / absf(d.x)
	var ky := INF if absf(d.y) < 0.0001 else inner.size.y * 0.5 / absf(d.y)
	var k := minf(kx, ky)
	var ic := inner.get_center()
	return {"visible": true, "pos": ic + d * k, "dir": d.normalized()}

func _update_bubble(m: Match, cam: Camera3D, shuttle_at: Vector3) -> void:
	var live := mode == Mode.PLAY and (m.phase == Match.Phase.RALLY or m.phase == Match.Phase.TOSS)
	if not live:
		_bubble.visible = false
		return
	var view := Rect2(Vector2.ZERO, VIEW)
	var inner := Rect2(46, 96, VIEW.x - 92, VIEW.y - 96 - 70)
	var sp := cam.unproject_position(shuttle_at)
	var res := edge_indicator(view, inner, sp, cam.is_position_behind(shuttle_at))
	_bubble.visible = res.visible
	if res.visible:
		_bubble.position = res.pos
		_bubble.dir = res.dir
		_bubble.ring = Color("52e86f") if m.last_hitter == 0 else Color("ff4fc2")
		_bubble.queue_redraw()
