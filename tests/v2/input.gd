extends SceneTree
## Key-light overlay + the input adapter. Standalone checks (no game scene).
## godot --headless --path . --script tests/v2/input.gd
const Echo = preload("res://src/v2/input_echo.gd")
const Binder = preload("res://src/v2/input_map.gd")
const Command = preload("res://src/command.gd")
const Match = preload("res://src/match_sim.gd")
const AI = preload("res://src/ai.gd")
var hud := Echo.new()
var checks := 0
var fails := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func key(code: Key, pressed: bool, repeat := false, physical: Key = KEY_NONE) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = physical if physical != KEY_NONE else code
	e.pressed = pressed
	e.echo = repeat
	return e

func mouse(code: MouseButton, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = code
	e.pressed = pressed
	return e

func feed(e: InputEvent) -> void:
	for l: Array in Binder.lights_of(e):
		hud.observe(l[0], l[1], l[2])

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.add_child(hud)
	await process_frame
	hud.now_ms = 1000
	check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.focus_mode == Control.FOCUS_NONE, "overlay captures no UI input")
	# --- chords and mouse buttons are independent
	feed(key(KEY_S, true))
	feed(key(KEY_D, true))
	feed(mouse(MOUSE_BUTTON_RIGHT, true))
	check(hud.is_held("S") and hud.is_held("D") and hud.is_held("R"), "S + D + right button all lit")
	feed(key(KEY_D, false))
	check(hud.is_held("S") and hud.is_held("R") and not hud.is_held("D"), "release D: S and right button stay lit")
	feed(key(KEY_SHIFT, true))
	check(hud.is_held("Shift"), "Shift lit with the others")
	feed(key(KEY_E, true, true))
	check(not hud.is_held("E"), "key repeat is ignored")
	# --- Q only exists as a tile when it is a real binding
	hud.show_modifier = false
	feed(key(KEY_Q, true))
	check(not hud.is_held("Q"), "Q hidden when the modifier is off")
	hud.show_modifier = true
	feed(key(KEY_Q, true))
	feed(key(KEY_Q, false))
	hud.now_ms = 1000
	feed(key(KEY_Q, true))
	check(hud.is_held("Q"), "Q lit when it is a binding")
	feed(key(KEY_Q, false))
	# --- tap: yellow until 90 ms after the press, even though the key is already up
	hud.clear_state()
	hud.now_ms = 5000
	feed(mouse(MOUSE_BUTTON_LEFT, true))
	feed(mouse(MOUSE_BUTTON_LEFT, false))
	check(not hud.is_held("L") and hud.is_flashing("L") and "L" in hud.lit_tiles(), "a tap stays visible after release")
	hud.now_ms = 5089
	check(hud.is_flashing("L"), "still visible at 89 ms")
	hud.now_ms = 5090
	check(not hud.is_flashing("L") and not ("L" in hud.lit_tiles()), "gone at 90 ms")
	feed(key(KEY_W, true))
	hud.now_ms = 6000
	check(hud.is_held("W"), "a held key stays on past the flash")
	# --- aliases: the game treats J like the left button, K like the right, arrows like WASD
	hud.clear_state()
	feed(key(KEY_J, true))
	feed(mouse(MOUSE_BUTTON_LEFT, true))
	feed(key(KEY_J, false))
	check(hud.is_held("L"), "J released while the left button is held: L stays lit")
	feed(mouse(MOUSE_BUTTON_LEFT, false))
	check(not hud.is_held("L"), "both released: L off")
	feed(key(KEY_LEFT, true))
	feed(key(KEY_A, true))
	feed(key(KEY_A, false))
	check(hud.is_held("A"), "arrow left keeps the A tile lit")
	# --- the tiles follow the game's keycode bindings (AZERTY: the key at the QWERTY-W spot is Z, the game reads keycode)
	hud.clear_state()
	feed(key(KEY_Z, true, false, KEY_W))
	check(not hud.is_held("W"), "AZERTY: the key printed Z (physical W) does NOT light W, the game does not move on it")
	feed(key(KEY_W, true, false, KEY_Z))
	check(hud.is_held("W"), "AZERTY: the key printed W lights W")
	# --- on/off, focus, hide
	hud.set_active(false)
	feed(key(KEY_W, true))
	hud.observe("L", true)
	check(hud.lit_tiles().is_empty() and not hud.visible, "inactive: nothing lights and it is hidden")
	hud.set_active(true)
	feed(key(KEY_A, true))
	check(hud.is_held("A"), "active again")
	hud.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(hud.lit_tiles().is_empty(), "focus out clears every light")
	feed(key(KEY_D, true))
	hud.hide()
	check(hud.lit_tiles().is_empty(), "hide clears")
	hud.show()
	# --- result text: opt in, from a confirmed result only, 750 ms
	hud.now_ms = 10000
	hud.show_outcome("ignored")
	check(hud.result_text() == "", "outcome is opt-in")
	hud.show_result = true
	feed(key(KEY_E, true))
	check(hud.result_text() == "", "a press alone never reports a hit")
	hud.show_outcome("Chặn đập")
	check(hud.result_text() == "Chặn đập", "result shown")
	hud.now_ms = 10749
	check(hud.result_text() == "Chặn đập", "still there at 749 ms")
	hud.now_ms = 10750
	check(hud.result_text() == "", "gone at 750 ms")
	# --- listening directly must not swallow events
	hud.listen_directly = true
	hud.clear_state()
	hud._input(key(KEY_W, true))
	check(hud.is_held("W") and not root.is_input_handled(), "direct mode lights W and leaves the event unhandled")
	hud.listen_directly = false
	# --- adapter: Command pulses, the Q latch, and parity with the lights
	var cmd := Command.new()
	var b := Binder.new(cmd)
	b.feed(key(KEY_Q, true))
	b.feed(mouse(MOUSE_BUTTON_LEFT, true))
	b.feed(key(KEY_Q, false))                       # released before the tick that consumes the pulse
	check(cmd.hit == "safe" and cmd.hit_mod and cmd.hit_src == "LMB", "Q is latched on the press edge (released before the tick)")
	cmd.clear_pulses()
	check(cmd.hit == "" and not cmd.hit_mod and cmd.hit_src == "", "pulse and its Q state are cleared together")
	b.feed(mouse(MOUSE_BUTTON_RIGHT, true))
	check(cmd.hit == "soft" and not cmd.hit_mod and cmd.hit_src == "RMB", "no Q: right button is a plain soft")
	cmd.clear_pulses()
	b.feed(key(KEY_Q, true))
	b.feed(key(KEY_E, true))
	check(cmd.hit == "attack" and cmd.hit_mod and cmd.hit_src == "E", "Q + E latched with the attack pulse")
	cmd.clear_pulses()
	b.feed(key(KEY_E, true, true))
	b.feed(mouse(MOUSE_BUTTON_LEFT, false))
	b.feed(key(KEY_E, false))
	check(cmd.hit == "", "key repeat and releases make no pulse")
	b.feed(key(KEY_J, true))
	check(cmd.hit == "safe" and cmd.hit_src == "J", "J is the same intent as the left button")
	cmd.clear_pulses()
	b.feed(key(KEY_SPACE, true))
	b.feed(key(KEY_SHIFT, true))
	check(cmd.jump_press and cmd.lunge, "Space and Shift are one-shot pulses")
	# --- overlay on / off must not change the match: same recorded input, same contacts, same velocities, same score
	var outs := []
	for with_overlay in [false, true]:
		var m := Match.new(11, 0, true)
		m.is_human = [true, false]
		var c := Command.new()
		var ad := Binder.new(c)
		var bot := AI.new(1, "medium", 4)
		var echo := Echo.new()
		echo.set_active(true)
		root.add_child(echo)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var sig := PackedStringArray()
		for t in 6000:
			c.clear_pulses()
			c.aim = Vector3(rng.randf_range(-2.0, 2.0), 0, -rng.randf_range(1.0, 6.0))
			c.move = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) if t % 50 < 30 else Vector2.ZERO
			if rng.randf() < 0.05:
				var evs := [mouse(MOUSE_BUTTON_LEFT, true), mouse(MOUSE_BUTTON_RIGHT, true), key(KEY_E, true), key(KEY_Q, true), key(KEY_Q, false), key(KEY_SPACE, true), key(KEY_SHIFT, true)]
				var e: InputEvent = evs[rng.randi() % evs.size()]
				var lights := ad.feed(e)
				if with_overlay:
					for l: Array in lights:
						echo.observe(l[0], l[1], l[2])
			m.tick(c, bot.think(m))
			if t % 100 == 0:
				sig.append("%s|%s|%s" % [str(m.shuttle), str(m.ath[0].pos), str(m.score)])
		outs.append("\n".join(sig) + "\n" + Telemetry_csv(m))
		echo.queue_free()
	check(outs[0] == outs[1], "same recorded input: identical match and log with the overlay on and off")
	check(outs[0].length() > 5000, "the recorded run actually played (%d chars)" % outs[0].length())
	print("v2 input checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)

func Telemetry_csv(m: Match) -> String:
	return preload("res://src/v2/telemetry.gd").to_csv(m.log_rows)
