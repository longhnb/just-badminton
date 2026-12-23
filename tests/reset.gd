extends SceneTree
## Match resets: gameplay keys never reset, every legitimate reset is logged with its source.
##   godot --headless --path . --script tests/reset.gd            (V1)
##   godot --headless --path . --script tests/reset.gd -- --v2    (V2)
## Keys and clicks go through Input.parse_input_event -> the game's own handlers.

const LOG := "user://match-reset-test.jsonl"
const FIELDS := ["match_instance_id", "previous_match_instance_id", "scene_instance_id", "previous_phase", "new_phase",
	"timestamp", "physics_tick", "render_frame", "match_id", "previous_score", "new_score", "previous_match_state",
	"new_match_state", "reset_reason", "caller", "stack_trace", "pressed_keys", "input_event", "echo", "gameplay_version",
	"active_scene", "input_history"]

var game: Node
var failed := 0
var checks := 0
var shift_down := false

func _initialize() -> void:
	_run()

func check(name: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", name, "  ", detail)

func key(code: int, down: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.echo = echo
	if code == KEY_SHIFT:          # like a keyboard: every event carries the modifier while Shift is down
		shift_down = down
		e.location = KEY_LOCATION_LEFT
	e.shift_pressed = shift_down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func click(at_canvas: Vector2) -> void:
	var at := root.get_final_transform() * at_canvas      # the headless window is tiny and stretched
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func entries() -> Array:
	var out := []
	if FileAccess.file_exists(LOG):
		for line in FileAccess.get_file_as_string(LOG).split("\n", false):
			out.append(JSON.parse_string(line))
	return out

func tap_r() -> void:
	key(KEY_R, true)
	await ticks(2)
	key(KEY_R, false)
	await ticks(2)

func wait_ms(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() < t + ms:
		await process_frame

func start_match(a: int, b: int) -> void:
	game.start_play()
	await ticks(90)
	game.m.score[0] = a
	game.m.score[1] = b
	await ticks(2)

func _run() -> void:
	if FileAccess.file_exists(LOG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG))
	OS.set_environment("MATCH_RESET_LOG", LOG)
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await ticks(4)
	check("boot is logged", entries().any(func(e): return e.get("reset_reason") == "ready"))

	# 1. gameplay keys, all held together, never reset
	await start_match(3, 2)
	var m = game.m
	var before := entries().size()
	var held := [KEY_SHIFT, KEY_Q, KEY_E, KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_J, KEY_K, KEY_UP, KEY_LEFT, KEY_CTRL]
	for k in held:
		key(k, true)
		await ticks(2)
	for i in 30:
		for k in held:
			key(k, true, true)
		await ticks(4)
	for k in held:
		key(k, false)
	await ticks(30)
	check("gameplay keys keep the match", game.m == m and game.m.score[0] >= 3 and game.m.score[1] >= 2, str(game.m.score))
	check("gameplay keys log no reset", entries().size() == before, str(entries().slice(before)))

	# 2. R R while Shift+Q+E are held: resets (documented key) and says so
	await start_match(3, 2)
	key(KEY_F, true); key(KEY_F, false)
	await wait_ms(5200)
	for k in [KEY_SHIFT, KEY_Q, KEY_E]:
		key(k, true)
	await ticks(4)
	await tap_r()                 # first press only arms
	before = entries().size()
	var old_id: int = game.m.match_id
	var old_instance := str(game.m.get_instance_id())
	var old_phase: String = game.Match.Phase.keys()[game.m.phase]
	key(KEY_R, true)
	await ticks(2)
	for k in [KEY_R, KEY_SHIFT, KEY_Q, KEY_E]:
		key(k, false)
	var got := entries().slice(before)
	check("R logs exactly one reset", got.size() == 1, str(got.size()))
	if got.size() == 1:
		var r: Dictionary = got[0]
		for f in FIELDS:
			check("field " + f, r.has(f))
		check("reason", r.get("reset_reason") == "key_R", str(r.get("reset_reason")))
		check("previous score", r.get("previous_score") == [3.0, 2.0], str(r.get("previous_score")))
		check("new score", r.get("new_score") == [0.0, 0.0], str(r.get("new_score")))
		check("states", str(r.get("previous_match_state")).begins_with("PLAY") and str(r.get("new_match_state")).begins_with("PLAY"))
		check("event is R", str(r.get("input_event")).contains("R") and r.get("echo") == false, str(r.get("input_event")))
		var p: Array = r.get("pressed_keys", [])
		check("pressed keys", p.has("Shift") and p.has("Q") and p.has("E") and p.has("R"), str(p))
		var h := str(r.get("input_history"))
		check("history keeps 5 s", h.contains("\"F\""), h.left(200))
		check("history has the combo", h.contains("Shift") and h.contains("\"Q\"") and h.contains("\"E\""))
		check("stack names start_play", str(r.get("stack_trace")).contains("start_play"), str(r.get("stack_trace")))
		check("caller", str(r.get("caller")).contains("start_play"), str(r.get("caller")))
		check("match id moves", int(r.get("match_id")) == old_id + 1, "%s -> %s" % [old_id, r.get("match_id")])
		check("version", r.get("gameplay_version") == ("v2" if game.v2 else "v1"))
		check("scene", str(r.get("active_scene")).ends_with("main.tscn"), str(r.get("active_scene")))
		check("old match instance", r.get("previous_match_instance_id") == old_instance, str(r.get("previous_match_instance_id")))
		check("new match instance", r.get("match_instance_id") == str(game.m.get_instance_id()) and r.get("match_instance_id") != old_instance, str(r.get("match_instance_id")))
		check("scene instance", r.get("scene_instance_id") == str(game.get_instance_id()), str(r.get("scene_instance_id")))
		check("phases", r.get("previous_phase") == old_phase and r.get("new_phase") == "SERVE", "%s -> %s" % [r.get("previous_phase"), r.get("new_phase")])
		var ie: Dictionary = r.get("input_event") if r.get("input_event") is Dictionary else {}
		check("event codes", int(ie.get("keycode", 0)) == KEY_R and int(ie.get("physical_keycode", 0)) == KEY_R, str(ie))
		check("event shift", ie.get("shift_pressed") == true and ie.get("echo") == false, str(ie))

	# 3. mid-match one R is not enough; holding it (key repeat) is still one press
	await start_match(4, 4)
	m = game.m
	before = entries().size()
	key(KEY_R, true)
	await ticks(2)
	for i in 5:
		key(KEY_R, true, true)
		await ticks(2)
	key(KEY_R, false)
	await ticks(2)
	check("one R keeps the match", game.m == m and game.m.score == [4, 4], str(game.m.score))
	check("one R asks to press again", game.hud._call.visible and game.hud._call.text.contains("R AGAIN"), game.hud._call.text)
	got = entries().slice(before)
	check("one R is logged, not as a reset", got.size() == 1 and got[0].get("reset_reason") == "key_R_unconfirmed"
		and got[0].get("new_score") == [4.0, 4.0], str(got.map(func(e): return e.get("reset_reason"))))
	check("older reset still in the file", entries().any(func(e): return e.get("reset_reason") == "key_R"))

	# the confirmation expires
	await wait_ms(2200)
	await tap_r()
	check("a late second R only arms again", game.m == m and game.m.score == [4, 4], str(game.m.score))
	await tap_r()
	check("then a quick second R restarts", game.m != m and game.m.score == [0, 0], str(game.m.score))
	check("the restart takes the prompt away", not (game.hud._call.visible and game.hud._call.text.contains("R AGAIN")), game.hud._call.text)

	# an armed R does not carry over into the next match
	await start_match(2, 1)
	await tap_r()
	await start_match(2, 1)
	m = game.m
	await tap_r()
	check("new match forgets the first R", game.m == m and game.m.score == [2, 1], str(game.m.score))

	# paused is still mid-match
	await start_match(6, 6)
	m = game.m
	key(KEY_P, true); key(KEY_P, false)
	await ticks(4)
	await tap_r()
	check("paused: one R keeps the match", game.m == m and game.m.score == [6, 6], str(game.m.score))
	await tap_r()
	check("paused: R R restarts", game.m != m and game.m.score == [0, 0] and game.state == game.State.PLAY, str(game.m.score))

	# the match is over: nothing left to lose, one R plays again
	game.points = 11
	await start_match(10, 0)
	game.m.award(0, "IN")
	await ticks(4)
	before = entries().size()
	await tap_r()
	got = entries().slice(before)
	check("end screen: one R restarts", got.size() == 1 and got[0].get("reset_reason") == "key_R" and game.m.score == [0, 0],
		str(got.map(func(e): return e.get("reset_reason"))))

	# 4. the end screen buttons still work and are named
	for b in [["play_button", Vector2(640, 482)], ["menu_button", Vector2(640, 552)]]:
		game.points = 11             # not whatever this machine has saved in settings.cfg
		await start_match(10, 0)
		game.m.award(0, "IN")
		await ticks(4)
		before = entries().size()
		await click(b[1])
		await ticks(4)
		got = entries().slice(before)
		check(b[0] + " restarts", got.size() == 1 and got[0].get("reset_reason") == b[0] and game.m.score == [0, 0], str(got.map(func(e): return e.get("reset_reason"))))

	# a headless run (tests, CI) must never write into the log a real player is asked to send back
	OS.set_environment("MATCH_RESET_LOG", "")
	var headless_path: String = load("res://src/reset_log.gd").new().path
	OS.set_environment("MATCH_RESET_LOG", LOG)
	check("headless keeps out of the player's log", headless_path != "user://match-reset-debug.jsonl", headless_path)

	# 5. a reset from a path nobody instrumented is still caught
	await start_match(5, 5)
	before = entries().size()
	game.m.score[0] = 0
	await ticks(3)
	got = entries().slice(before)
	check("score lowered in place is caught", got.size() == 1 and got[0].get("reset_reason") == "score_decreased_in_place", str(got))
	before = entries().size()
	var swapped_out := str(game.m.get_instance_id())
	game.m = game.Match.new(11, 0, game.v2)
	await ticks(3)
	got = entries().slice(before)
	check("replaced Match object is caught", got.size() == 1 and got[0].get("reset_reason") == "untracked_new_match", str(got))
	check("...and names the object it replaced", got.size() == 1 and got[0].get("previous_match_instance_id") == swapped_out, str(got))

	print("reset checks=%d failed=%d v2=%s" % [checks, failed, game.v2])
	quit(1 if failed > 0 else 0)
