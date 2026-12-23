extends Control
## Local visual observer of the player's keys (gameplay_v2). Full Rect under the match CanvasLayer.
## It never writes a Command, never calls set_input_as_handled and never touches the Input singleton's
## state; it only draws what `observe` was told. Adapted from the review's InputEcho.gd with these changes:
##  - a tile stays lit while ANY source is held (J and the left button both light "L", arrows light WASD)
##  - the tap flash and the outcome text are timestamps read at draw time, not state mutated in _process
##  - labels follow the game's keycode bindings (see input_map.gd), so AZERTY is mirrored correctly
@export var listen_directly: bool = false     # the game feeds it through input_map.gd; true is for the standalone demo
@export var show_modifier: bool = true        # Q is a real binding in v2 (cut / half power)
@export var show_result: bool = false         # practice only
@export var bottom_offset: float = 0.0
@export var margin_left: float = 18.0
const InputMap2 = preload("res://src/v2/input_map.gd")
const TILES := ["W", "A", "S", "D", "Q", "E", "Shift", "Space", "L", "R"]
const PALE := Color("f4fffe")
const INK := Color("132331")
const LIT := Color("5dffac")
const TAP := Color("ffe080")
const IDLE := Color("142131aa")
const FLASH_MS := 90
const RESULT_MS := 750
var _src: Dictionary = {}      # tile -> {source: true}
var _until: Dictionary = {}    # tile -> msec until which the tap colour shows (from the press time)
var _result := ""
var _result_until := 0
var _enabled := true
var _style := StyleBoxFlat.new()
var now_ms := -1               # tests set this to a fixed clock; -1 = real time

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_style.set_border_width_all(1)
	resized.connect(queue_redraw)
	visibility_changed.connect(clear_state)

func _now() -> int:
	return now_ms if now_ms >= 0 else Time.get_ticks_msec()

func is_enabled() -> bool:
	return _enabled

func set_active(active: bool) -> void:
	_enabled = active
	visible = active
	clear_state()

func clear_state() -> void:
	_src.clear()
	_until.clear()
	_result = ""
	_result_until = 0
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_state()

func _input(event: InputEvent) -> void:
	if not listen_directly or not _enabled or not is_visible_in_tree():
		return
	for l: Array in InputMap2.lights_of(event):
		observe(l[0], l[1], l[2])

func is_held(tile: String) -> bool:
	return _src.has(tile)

## True during the first FLASH_MS after a press, also when the key is already up again.
func is_flashing(tile: String) -> bool:
	return _until.has(tile) and _now() < int(_until[tile])

func lit_tiles() -> Array:
	var out := []
	for t: String in TILES:
		if is_held(t) or is_flashing(t):
			out.append(t)
	return out

## Call from the local binding adapter on press AND release. `source` tells aliases apart.
func observe(tile: String, down: bool, source: String = "") -> void:
	if not _enabled or not is_visible_in_tree() or not TILES.has(tile) or (tile == "Q" and not show_modifier):
		return
	var s := source if source != "" else tile
	if down:
		var set: Dictionary = _src.get_or_add(tile, {})
		if set.has(s):
			return
		if set.is_empty():
			_until[tile] = _now() + FLASH_MS
		set[s] = true
	elif _src.has(tile):
		_src[tile].erase(s)
		if _src[tile].is_empty():
			_src.erase(tile)
	queue_redraw()
	if down and is_inside_tree():
		get_tree().create_timer(FLASH_MS / 1000.0 + 0.02).timeout.connect(queue_redraw)   # repaint when the tap colour ends

## Feed from a confirmed local result only, never from a key press.
func show_outcome(label: String) -> void:
	if show_result and _enabled and is_visible_in_tree():
		_result = label.left(24)
		_result_until = _now() + RESULT_MS
		queue_redraw()
		if is_inside_tree():
			get_tree().create_timer(RESULT_MS / 1000.0 + 0.02).timeout.connect(queue_redraw)

func result_text() -> String:
	return _result if _now() < _result_until else ""

func _tile(key: String, x: float, y: float, w: float, h: float) -> void:
	var held := is_held(key)
	var flash := is_flashing(key)
	var rect := Rect2(x, y + (1.5 if held else 0.0), w, h)
	_style.set_corner_radius_all(7)
	_style.bg_color = LIT if held else (TAP if flash else IDLE)
	_style.border_color = Color.WHITE if held or flash else Color("ffffffbc")
	draw_style_box(_style, rect)
	var font := ThemeDB.fallback_font
	var fs := 13 if key.length() > 1 else 16
	var line := rect.get_center().y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, Vector2(x, line), key, HORIZONTAL_ALIGNMENT_CENTER, w, fs, INK if held or flash else PALE)
	if held:
		draw_line(Vector2(x + 7, rect.end.y - 4), Vector2(x + w - 7, rect.end.y - 4), INK, 2.0)

func _draw() -> void:
	var k := minf(size.x / 1280.0, size.y / 720.0)
	if k <= 0.0:
		return
	draw_set_transform(Vector2(margin_left * k, size.y - (116.0 + bottom_offset) * k), 0, Vector2(k, k))
	if show_modifier:
		_tile("Q", 55, 0, 34, 30)
	_tile("W", 93, 0, 34, 30)
	_tile("E", 131, 0, 34, 30)
	_tile("Shift", 0, 34, 51, 30)
	_tile("A", 55, 34, 34, 30)
	_tile("S", 93, 34, 34, 30)
	_tile("D", 131, 34, 34, 30)
	_tile("Space", 55, 68, 110, 28)
	_style.set_corner_radius_all(20)
	_style.bg_color = Color("15263487")
	_style.border_color = Color("ffffffbc")
	draw_style_box(_style, Rect2(177, 0, 74, 96))
	_tile("L", 181, 5, 31, 43)
	_tile("R", 216, 5, 31, 43)
	draw_line(Vector2(214, 57), Vector2(214, 68), PALE, 3.0)
	var text := result_text() if show_result else ""
	if text != "":
		_style.bg_color = IDLE
		_style.set_corner_radius_all(7)
		draw_style_box(_style, Rect2(0, -35, 251, 29))
		draw_string(ThemeDB.fallback_font, Vector2(0, -15), text, HORIZONTAL_ALIGNMENT_CENTER, 251, 14, PALE)
