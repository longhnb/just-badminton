extends SceneTree
## V1 double-tap sprint must end when W is let go, whatever screen is up at that moment.
##   godot --headless --path . --script tests/sprint.gd            (V1)
##   godot --headless --path . --script tests/sprint.gd -- --v2    (V2 has no sprint latch: never sprints)

var game: Node
var failed := 0
var checks := 0

func _initialize() -> void:
	_run()

func check(name: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", name, "  ", detail)

func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func tap(code: int) -> void:
	key(code, true)
	await ticks(3)
	key(code, false)
	await ticks(3)

## W, W again within the double-tap window, and keep it down.
func double_tap_hold(code: int) -> void:
	await tap(code)
	key(code, true)
	await ticks(3)

## Is the player sprinting when they next walk with D?
func sprints_on_d() -> bool:
	key(KEY_D, true)
	await ticks(4)
	var out: bool = game.cmd.sprint
	key(KEY_D, false)
	await ticks(4)
	return out

func fresh() -> void:
	game.start_play()
	await ticks(60)

func _run() -> void:
	OS.set_environment("MATCH_RESET_LOG", "user://match-reset-test.jsonl")
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await ticks(4)
	var v1: bool = not game.v2

	await fresh()
	check("walking with D does not sprint", not await sprints_on_d())

	for w: int in [KEY_W, KEY_UP]:
		var n := OS.get_keycode_string(w)
		await fresh()
		await double_tap_hold(w)
		check("double tap %s sprints (V1 only)" % n, game.cmd.sprint == v1)
		key(w, false)
		await ticks(4)
		check("releasing %s ends the sprint" % n, not await sprints_on_d())

		for pause_key: int in [KEY_P, KEY_ESCAPE]:
			await fresh()
			await double_tap_hold(w)
			await tap(pause_key)
			key(w, false)
			await ticks(4)
			await tap(pause_key)
			check("%s released in pause (%s): D does not sprint" % [n, OS.get_keycode_string(pause_key)], not await sprints_on_d())

		await fresh()
		await double_tap_hold(w)
		await tap(KEY_P)
		await tap(KEY_P)
		check("%s held through pause keeps the sprint (V1 only)" % n, game.cmd.sprint == v1)
		key(w, false)
		await ticks(4)

		await fresh()
		await double_tap_hold(w)
		game.show_menu()
		key(w, false)
		await ticks(4)
		await fresh()
		check("%s released on the menu: next match does not sprint" % n, not await sprints_on_d())

		await fresh()
		await double_tap_hold(w)
		game._on_finished(0)          # the end-of-match screen
		key(w, false)
		await ticks(4)
		await fresh()
		check("%s released on the end screen: next match does not sprint" % n, not await sprints_on_d())

	print("sprint checks=%d failed=%d v2=%s" % [checks, failed, game.v2])
	quit(1 if failed > 0 else 0)
