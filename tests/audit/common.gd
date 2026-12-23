extends SceneTree
## Shared plumbing for the harnesses in tests/audit/: boots the real main.tscn, feeds it input events through
## Input.parse_input_event (the game's own handlers) and samples after the game on every physics tick / frame.

class Sampler extends Node:
	var on_physics := Callable()
	var on_frame := Callable()
	func _physics_process(_dt: float) -> void:
		if on_physics.is_valid():
			on_physics.call()
	func _process(_dt: float) -> void:
		if on_frame.is_valid():
			on_frame.call()

var game: Node
var sampler: Sampler
var down := {}            # keycode -> physics tick it went down

func boot() -> void:
	if OS.get_environment("MATCH_RESET_LOG") == "":
		OS.set_environment("MATCH_RESET_LOG", "user://match-reset-audit.jsonl")
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	sampler = Sampler.new()
	sampler.process_physics_priority = 100       # after the game
	sampler.process_priority = 100
	root.add_child(sampler)
	await ticks(4)

func config() -> String:
	var a := OS.get_cmdline_user_args()
	return "--v2" if "--v2" in a else ("--v1" if "--v1" in a else "default")

func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return fallback

## Modifier flags as a real keyboard reports them: every event carries Shift while Shift is down.
func key(code: int, pressed: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.key_label = code
	e.pressed = pressed
	e.echo = echo
	e.shift_pressed = pressed if code == KEY_SHIFT else down.has(KEY_SHIFT)
	if code == KEY_SHIFT:
		e.location = KEY_LOCATION_LEFT
	elif pressed and code >= KEY_A and code <= KEY_Z:
		e.unicode = code if e.shift_pressed else code + 32
	if not pressed:
		down.erase(code)
	elif not echo:
		down[code] = Engine.get_physics_frames()
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func mouse(button: int, pressed: bool, at := Vector2(640, 220)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	e.shift_pressed = down.has(KEY_SHIFT)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func release_all() -> void:
	for code: int in down.keys():
		key(code, false)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
