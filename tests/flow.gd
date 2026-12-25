extends SceneTree
## The wiring in the real game scene: real InputEvents -> game._input -> adapter -> Command and key lights,
## pause / focus / hide, practice labels, log file. godot --headless --path . --script tests/flow.gd
var checks := 0
var fails := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)

func mouse(b: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = pressed
	e.position = Vector2(640, 300)
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	check(g.echo != null, "overlay built")
	check(not g.echo.is_enabled(), "menu: overlay is off")
	g.start_play()
	await frames(3)
	check(g.echo.is_enabled() and g.echo.visible, "play: overlay on")
	key(KEY_S, true)
	key(KEY_D, true)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await frames(2)
	check(g.echo.is_held("S") and g.echo.is_held("D") and g.echo.is_held("R"), "real events light S, D and the right button")
	key(KEY_D, false)
	await frames(2)
	check(g.echo.is_held("S") and g.echo.is_held("R") and not g.echo.is_held("D"), "release D: S + right button stay")
	check(g.cmd.hit == "soft" or g.m.log_rows.size() > 0, "the right click reached the Command (pulse or already logged)")
	# a press the game cannot use still lights (the opponent is serving or we are in the serve phase): lights are not the game's verdict
	key(KEY_Q, true)
	mouse(MOUSE_BUTTON_LEFT, true)
	key(KEY_Q, false)
	await frames(2)
	check(g.echo.is_held("L") and not g.echo.is_held("Q"), "left button lit, Q already released")
	# pause drops every light and the pending command
	key(KEY_P, true)
	key(KEY_P, false)
	await frames(2)
	check(g.state == g.State.PAUSE and not g.echo.is_enabled() and g.echo.lit_tiles().is_empty(), "pause: overlay off, nothing lit")
	check(g.cmd.hit == "", "pause: no gameplay pulse survives")
	key(KEY_P, true)
	key(KEY_P, false)
	await frames(3)
	check(g.state == g.State.PLAY and g.echo.is_enabled(), "resume: overlay back")
	# focus loss pauses and clears
	g.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check(g.state == g.State.PAUSE and g.echo.lit_tiles().is_empty(), "focus out: paused and cleared")
	key(KEY_P, true)
	key(KEY_P, false)
	await frames(2)
	# H hides, T toggles practice
	key(KEY_H, true)
	key(KEY_H, false)
	await frames(2)
	check(not g.echo.is_enabled(), "H hides the key lights")
	key(KEY_H, true)
	key(KEY_H, false)
	await frames(2)
	check(g.echo.is_enabled(), "H shows them again")
	check(not g.echo.show_result, "practice labels are off by default")
	key(KEY_T, true)
	key(KEY_T, false)
	await frames(1)
	check(g.echo.show_result and g.practice, "T turns practice labels on")
	# a confirmed stroke -> label (inject through the sim signal, same path as a real hit)
	g.m.press_outcome.emit(0, "hit", {"kind": "block", "wanted": "block", "fast": true, "hand": "FH"})
	check(g.echo.result_text() == "Chặn đập", "hit outcome reaches the overlay (%s)" % g.echo.result_text())
	g.m.press_outcome.emit(0, "miss", {"reason": "behind"})
	check(g.echo.result_text() == "Cầu sau người", "miss outcome reaches the overlay")
	g.m.press_outcome.emit(1, "hit", {"kind": "drive", "wanted": "drive"})
	check(g.echo.result_text() == "Cầu sau người", "the bot's strokes never show in the player's overlay")
	g.m.press_outcome.emit(0, "no_press", {})
	check(g.echo.result_text() == "Không bấm", "no press is reported as such")
	await keyboard_alone_plays_the_match(g)
	print("flow checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)

## Approved with P2.5: once a match is running it can be played without touching the mouse.
## (Menus and the end screen are still mouse only, so the match is started by the call PLAY makes.)
func keyboard_alone_plays_the_match(g: Node) -> void:
	g.start_play("test")
	check(g.m.server == 0 and g.cmd.aim == 0.0, "keys: the player serves, aim is straight ahead")
	for pair: Array in [[KEY_D, KEY_A], [KEY_RIGHT, KEY_LEFT]]:
		for code: Key in pair:
			var was: float = g.m.ath[0].pos.x
			key(code, true)
			await ticks(30)
			key(code, false)
			check(signf(g.m.ath[0].pos.x - was) == (1.0 if code == pair[0] else -1.0),
				"keys: %s moves the player" % OS.get_keycode_string(code))
			await ticks(30)
	await ticks(60)
	tap_key(KEY_J)                 # toss
	await ticks(30)
	tap_key(KEY_J)                 # strike
	for n in 240:
		if g.m.phase == g.m.Phase.RALLY:
			break
		await physics_frame
	check(g.m.phase == g.m.Phase.RALLY and g.m.last_hitter == 0, "keys: J J serves")
	tap_key(KEY_P)
	await frames(2)
	check(g.state == g.State.PAUSE, "keys: P pauses")
	tap_key(KEY_ESCAPE)
	await frames(2)
	check(g.state == g.State.PLAY, "keys: Esc resumes")

func tap_key(code: Key) -> void:
	key(code, true)
	key(code, false)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
