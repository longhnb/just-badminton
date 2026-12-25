extends RefCounted
## Diagnostic log for unexpected match resets: one JSON line per (re)initialisation of the match or drop
## in the score, with the input that led to it. Appended to a local file (the default file is rotated to .old when large), nothing is sent.
## macOS: ~/Library/Application Support/Godot/app_userdata/Just Badminton/match-reset-debug.jsonl
## Web: the same lines are printed to the browser console.

const Telemetry = preload("res://src/telemetry.gd")
const PATH := "user://match-reset-debug.jsonl"
const HEADLESS_PATH := "user://match-reset-headless.jsonl"      # tests and CI: nobody is playing
const KEEP_MS := 10000      # input history carried by every entry

var path := PATH
var rotates := true          # only the automatic log: a path named on purpose keeps everything
var session := "%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
var history: Array = []
var held := {}              # keycode -> true, as seen by the game's _input

func _init() -> void:
	if DisplayServer.get_name() == "headless":
		path = HEADLESS_PATH
	var override := OS.get_environment("MATCH_RESET_LOG")
	if override != "":
		path = override
		rotates = false

## Call for every key / mouse button event, before the game acts on it.
func record(e: InputEvent) -> void:
	var item := {}
	if e is InputEventKey:
		item = {"kind": "key", "key": OS.get_keycode_string(e.keycode), "keycode": e.keycode, "physical_keycode": e.physical_keycode,
			"physical": OS.get_keycode_string(e.physical_keycode), "location": e.location,
			"pressed": e.pressed, "echo": e.echo, "shift_pressed": e.shift_pressed, "ctrl": e.ctrl_pressed, "alt": e.alt_pressed, "meta": e.meta_pressed}
		if e.pressed:
			held[e.keycode] = true
		else:
			held.erase(e.keycode)
	elif e is InputEventMouseButton:
		item = {"kind": "mouse", "button": e.button_index, "pressed": e.pressed, "echo": false, "x": roundi(e.position.x), "y": roundi(e.position.y)}
	else:
		return
	_add(item)

## Non-input facts worth having on the timeline (focus loss).
func note(what: String) -> void:
	_add({"kind": what})

func _add(item: Dictionary) -> void:
	item["ms"] = Time.get_ticks_msec()
	item["tick"] = Engine.get_physics_frames()
	item["frame"] = Engine.get_process_frames()
	history.append(item)
	while not history.is_empty() and item.ms - history[0].ms > KEEP_MS:
		history.pop_front()

func pressed_keys() -> Array:
	var out := []
	for code: int in held:
		if Input.is_key_pressed(code):
			out.append(OS.get_keycode_string(code))
	for b: Array in [[MOUSE_BUTTON_LEFT, "LMB"], [MOUSE_BUTTON_RIGHT, "RMB"], [MOUSE_BUTTON_MIDDLE, "MMB"]]:
		if Input.is_mouse_button_pressed(b[0]):
			out.append(b[1])
	return out

## The input event being handled in this frame, or null when the reset did not come from input.
func _current_event() -> Variant:
	for i in range(history.size() - 1, -1, -1):
		var h: Dictionary = history[i]
		if h.kind in ["key", "mouse"]:
			return h if h.frame == Engine.get_process_frames() else null
	return null

func write(reason: String, info: Dictionary) -> void:
	var stack := []
	for s: Dictionary in get_stack():       # empty in release exports: reset_reason still names the source
		if not str(s.source).ends_with("reset_log.gd"):
			stack.append("%s:%d %s" % [s.source, s.line, s.function])
	var ev: Variant = _current_event()
	var entry := {
		"timestamp": Time.get_datetime_string_from_system(false, true), "ms_since_start": Time.get_ticks_msec(),
		"physics_tick": Engine.get_physics_frames(), "render_frame": Engine.get_process_frames(), "session": session,
		"reset_reason": reason, "caller": stack[1] if stack.size() > 1 else "", "stack_trace": stack,
		"pressed_keys": pressed_keys(), "input_event": ev, "echo": ev.echo if ev != null else null,
		"input_history": history,
	}
	entry.merge(info)
	var line := JSON.stringify(entry)
	if rotates:
		Telemetry.rotate(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		push_warning("match-reset log not writable: %s" % path)
	else:
		f.seek_end()
		f.store_line(line)
		f.close()
	if OS.has_feature("web"):
		print("[match-reset] ", line)
	else:
		print("[match-reset] %s %s -> %s" % [reason, info.get("previous_score"), info.get("new_score")])
