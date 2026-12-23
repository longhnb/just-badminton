extends "res://tests/audit/common.gd"
## Real window, real OS focus loss: W is held (V1: double-tapped, so sprinting), Finder is brought to the
## front, no key-up is ever sent. Then back, resume, and walk with D. Briefly steals focus on this machine.
##   godot --path . --script tests/audit/focus.gd -- [--v1|--v2]

func _initialize() -> void:
	_run()

func wait(sec: float) -> void:
	await create_timer(sec).timeout

func state(tag: String) -> void:
	var a = game.m.ath[0]
	print("FOCUS config=%s v2=%s tag=%s window_focused=%s W_pressed=%s state=%s sprint_latch=%s pos=(%.2f,%.2f) speed=%.2f" % [
		config(), game.v2, tag, DisplayServer.window_is_focused(), Input.is_key_pressed(KEY_W), ["MENU", "PLAY", "PAUSE"][game.state],
		game.sprint_latch, a.pos.x, a.pos.z, Vector2(a.vel.x, a.vel.z).length()])

func _run() -> void:
	await boot()
	# without focus to begin with there is no focus loss to observe: insist on it, or say the run is void
	var steady := 0
	for i in 40:
		DisplayServer.window_move_to_foreground()
		await wait(0.5)
		steady = steady + 1 if DisplayServer.window_is_focused() else 0
		if steady == 3:
			break
	if steady < 3:
		print("FOCUS_RESULT config=%s INVALID the window never kept focus" % config())
		quit(1)
		return
	game.start_play()
	await wait(0.5)
	key(KEY_W, true); await ticks(3); key(KEY_W, false); await ticks(3)
	key(KEY_W, true)
	await wait(0.1)
	state("holding_W")
	var had_focus := DisplayServer.window_is_focused()
	if not had_focus:
		print("FOCUS_RESULT config=%s INVALID focus was lost before Finder was opened" % config())
		quit(1)
		return
	OS.execute("open", ["-a", "Finder"])
	await wait(1.5)
	var lost := not DisplayServer.window_is_focused()
	var paused: bool = game.state == 2
	var away: Vector3 = game.m.ath[0].pos
	state("after_focus_out")
	await wait(1.0)
	var moved_away: float = game.m.ath[0].pos.distance_to(away)
	state("still_away")
	DisplayServer.window_move_to_foreground()
	await wait(1.0)
	state("back")
	down.clear()                          # the OS took the key away: no key-up ever reaches the game
	if game.state == 2:
		key(KEY_P, true); key(KEY_P, false)
		await wait(0.3)
	var at_resume: Vector3 = game.m.ath[0].pos
	await wait(0.7)
	var drift: float = game.m.ath[0].pos.distance_to(at_resume)
	state("resumed_idle")
	key(KEY_D, true)
	await wait(0.2)
	var sprint_on_d: bool = game.cmd.sprint
	state("walking_D")
	key(KEY_D, false)
	print("FOCUS_RESULT config=%s focus_was_lost=%s paused_on_focus_loss=%s moved_while_away_m=%.3f drift_after_resume_m=%.3f sprint_on_D_after=%s" % [
		config(), lost, paused, moved_away, drift, sprint_on_d])
	quit(0 if lost else 1)
