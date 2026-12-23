extends SceneTree
## Bugs found in review, each pinned so it cannot come back.
##   godot --headless --path . --script tests/regressions.gd
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Telemetry = preload("res://src/telemetry.gd")
const ResetLog = preload("res://src/reset_log.gd")

const PRESS_LOG := "user://press_log_headless.csv"     # never the player's own log
const REAL_LOG := "user://press_log.csv"

var checks := 0
var fails := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func _initialize() -> void:
	_run()

func _run() -> void:
	serve_ring_is_where_the_shuttle_lands()
	cancelled_serve_stays_cancelled()
	cancel_drops_the_wind_up()
	shift_waits_for_the_direction()
	ring_follows_the_chosen_serve()
	receiver_has_no_serve_ring()
	pause_drops_a_waiting_dive()
	empty_log_keeps_the_old_one()
	evidence_log_is_never_rotated()
	await game_scene()
	print("regressions checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)

# ---------------------------------------------------------------- simulation
## A match standing at the first serve, ready for the toss. `server` picks the near or far player.
func at_serve(server := 0) -> Dictionary:
	var m := Match.new(11, server)
	m.is_human = [true, true]
	var cmds := [Command.new(), Command.new()]
	for n in 400:
		m.tick(cmds[0], cmds[1])
	return {"m": m, "cmds": cmds}

func press(g: Dictionary, i: int, cursor: Vector3, hit := "safe") -> void:
	var c: Command = g.cmds[i]
	c.aim = cursor
	c.hit = hit
	g.m.tick(g.cmds[0], g.cmds[1])
	c.clear_pulses()

func ticks(g: Dictionary, n: int) -> void:
	for k in n:
		g.m.tick(g.cmds[0], g.cmds[1])

func serve_ring_is_where_the_shuttle_lands() -> void:
	for server in 2:
		for cursor_x in [-2.6, -0.1, 0.1, 2.6]:
			var g := at_serve(server)
			var m: Match = g.m
			var cursor := Vector3(cursor_x, 0.0, -m.ath[server].side * 5.0)
			press(g, server, cursor)
			ticks(g, 5)
			var ring: Vector3 = m.plan_shot(server, cursor).tgt
			press(g, server, cursor)
			for n in 600:
				ticks(g, 1)
				if m.phase == Match.Phase.POINT:
					break
			var gap := Vector2(ring.x - m.landed_at.x, ring.z - m.landed_at.z).length()
			check(gap < 0.25, "serve ring, server %d cursor x %.1f: shuttle lands %.2f m from the ring" % [server, cursor_x, gap])

func cancelled_serve_stays_cancelled() -> void:
	var g := at_serve()
	var m: Match = g.m
	press(g, 0, Vector3(0, 0, -5))
	press(g, 0, Vector3(0, 0, -5))
	m.cancel_pending(0, "pause")
	for n in 400:
		ticks(g, 1)
		if m.phase != Match.Phase.TOSS:
			break
	check(m.last_hitter != 0, "a serve pressed before the pause is not struck after it")
	var cancelled := m.log_rows.filter(func(r): return r.event == "press" and r.status == "cancelled")
	check(cancelled.size() == 1, "the cancelled serve press is logged (%d rows)" % cancelled.size())

## A rally ball coming at player 0, pressed early, then cancelled: no racket left cocked.
func cancel_drops_the_wind_up() -> void:
	var g := at_serve(1)
	var m: Match = g.m
	press(g, 1, Vector3(0, 0, 5))
	ticks(g, 5)
	press(g, 1, Vector3(0, 0, 5))
	for n in 200:
		ticks(g, 1)
		if m.last_hitter == 1:
			break
	press(g, 0, Vector3(0, 0, -5))
	check(m.ath[0].swing_charging, "setup: an early press winds the racket up")
	m.cancel_pending(0, "pause")
	check(not m.ath[0].swing_charging and m.ath[0].swing_charge == 0.0 and not m.ath[0].swinging,
		"cancelling a pending shot lowers the racket")

## Pressing Shift a few ticks ahead of the direction key is one gesture.
func shift_waits_for_the_direction() -> void:
	var move := func(shift_move: Vector2, later_move: Vector2, after: int) -> Vector3:
		var g := at_serve(1)
		var m: Match = g.m
		var c: Command = g.cmds[0]
		var from: Vector3 = m.ath[0].pos
		c.move = shift_move
		c.dive = true
		m.tick(g.cmds[0], g.cmds[1])
		c.clear_pulses()
		for k in after:
			m.tick(g.cmds[0], g.cmds[1])
		c.move = later_move
		ticks(g, 24)
		return m.ath[0].pos - from
	var late: Vector3 = move.call(Vector2.ZERO, Vector2(-1, 0), 4)
	check(late.x < -0.6 and absf(late.z) < 0.2, "Shift then A 33 ms later dives left (moved x %.2f z %.2f)" % [late.x, late.z])
	var together: Vector3 = move.call(Vector2(-1, 0), Vector2(-1, 0), 0)
	check(together.x < -0.6 and absf(together.z) < 0.2, "Shift with A held dives left at once (x %.2f z %.2f)" % [together.x, together.z])
	var alone: Vector3 = move.call(Vector2.ZERO, Vector2.ZERO, 0)
	check(alone.z < -0.6 and absf(alone.x) < 0.2, "Shift alone still dives forward (x %.2f z %.2f)" % [alone.x, alone.z])

## Right click = short serve, E = flick: the ring moves with the serve that was asked for.
func ring_follows_the_chosen_serve() -> void:
	for hit in ["soft", "attack"]:
		var g := at_serve()
		var m: Match = g.m
		var cursor := Vector3(2.6, 0.0, -5.0)
		press(g, 0, cursor, hit)
		ticks(g, 5)
		press(g, 0, cursor, hit)
		var ring: Vector3 = m.plan_shot(0, cursor).tgt
		for n in 600:
			ticks(g, 1)
			if m.phase == Match.Phase.POINT:
				break
		var gap := Vector2(ring.x - m.landed_at.x, ring.z - m.landed_at.z).length()
		check(gap < 0.25, "serve ring after a %s press: shuttle lands %.2f m from the ring" % [hit, gap])

func receiver_has_no_serve_ring() -> void:
	var g := at_serve(1)
	var m: Match = g.m
	press(g, 1, Vector3(0, 0, 5))
	check(m.phase == Match.Phase.TOSS and m.plan_shot(0, Vector3(0, 0, -5)).kind != "high_serve",
		"while the opponent tosses, the receiver's ring is not a serve")

func pause_drops_a_waiting_dive() -> void:
	var g := at_serve(1)
	var m: Match = g.m
	var c: Command = g.cmds[0]
	var from: Vector3 = m.ath[0].pos
	c.dive = true
	m.tick(g.cmds[0], g.cmds[1])
	c.clear_pulses()
	m.cancel_pending(0, "pause")
	ticks(g, 40)
	check(m.ath[0].pos.distance_to(from) < 0.05, "a Shift waiting for its direction dies with the pause (moved %.2f m)" % m.ath[0].pos.distance_to(from))

func empty_log_keeps_the_old_one() -> void:
	var path := "user://empty-log-test.csv"
	FileAccess.open(path + ".old", FileAccess.WRITE).store_string("earlier matches")
	FileAccess.open(path, FileAccess.WRITE).close()
	Telemetry.append(path, [{"event": "press"}])
	check(FileAccess.get_file_as_string(path + ".old") == "earlier matches", "an empty log does not overwrite .old")
	check(FileAccess.get_file_as_string(path).begins_with("event,"), "an empty log gets its header and rows")

## A path named on purpose (diagnostic session, test harness) is evidence: it is read back by position.
func evidence_log_is_never_rotated() -> void:
	var path := "user://evidence-test.jsonl"
	DirAccess.remove_absolute(path + ".old")
	FileAccess.open(path, FileAccess.WRITE).store_string("x".repeat(3 * 1024 * 1024) + "\n")
	OS.set_environment("MATCH_RESET_LOG", path)
	var log := ResetLog.new()
	OS.set_environment("MATCH_RESET_LOG", "")
	log.write("test", {"previous_score": [0, 0], "new_score": [0, 0]})
	check(not FileAccess.file_exists(path + ".old") and FileAccess.get_file_as_bytes(path).size() > 3 * 1024 * 1024,
		"a log path named by MATCH_RESET_LOG is appended to, not rotated")

# ---------------------------------------------------------------- the real game scene
func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)
	await process_frame
	await process_frame

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func game_scene() -> void:
	FileAccess.open(REAL_LOG, FileAccess.WRITE).store_string("the player's own data")
	DirAccess.remove_absolute(PRESS_LOG)
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await frames(5)

	# Q is followed even while the game is not listening for shots
	for lights in [true, false]:
		g.show_keys = lights
		g.start_play("test")
		await process_frame
		await process_frame
		key(KEY_Q, true)
		await frames(3)
		await tap(KEY_P)
		key(KEY_Q, false)
		await frames(3)
		await tap(KEY_P)
		check(not g.binder.q_held, "Q released during pause is released (key lights %s)" % ("on" if lights else "off"))
		key(KEY_Q, true)
		await frames(3)
		g.start_play("test")
		await process_frame
		check(g.binder.q_held, "Q held through a restart still counts (key lights %s)" % ("on" if lights else "off"))
		key(KEY_Q, false)
		await frames(3)

	# every press reaches the CSV: across restarts, and without duplicates on repeated pauses
	g.show_keys = true
	g.start_play("test")
	DirAccess.remove_absolute(PRESS_LOG)
	await frames(200)
	await tap(KEY_J)
	await frames(5)
	g.start_play("test")
	var first := press_lines()
	check(first >= 1, "a restart keeps the rows of the match it ends (%d)" % first)
	await frames(200)
	await tap(KEY_J)
	await frames(5)
	await tap(KEY_P)
	await tap(KEY_P)
	await tap(KEY_P)
	var second := press_lines()
	check(second == first + 1, "a later match adds its rows once, and keeps the earlier ones (%d -> %d)" % [first, second])

	# a press still waiting for its contact is written when the match is thrown away
	await serve_reaches_the_player(g)
	DirAccess.remove_absolute(PRESS_LOG)
	await tap(KEY_J)
	g.start_play("test")
	check(FileAccess.file_exists(PRESS_LOG) and FileAccess.get_file_as_string(PRESS_LOG).contains(",cancelled,restart,"),
		"a press waiting at restart is logged as cancelled")

	# neither log may grow for ever
	for path: String in [PRESS_LOG, g.reset_log.path]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("x".repeat(3 * 1024 * 1024))
		f.close()
	g.reset_log.write("test", {"previous_score": [0, 0], "new_score": [0, 0]})
	g.start_play("test")
	await frames(200)
	await tap(KEY_J)
	await frames(5)
	await tap(KEY_P)
	for path: String in [PRESS_LOG, g.reset_log.path]:
		var size := FileAccess.get_file_as_bytes(path).size()
		check(size > 0 and size < 2 * 1024 * 1024, "%s was rotated (%d bytes)" % [path.get_file(), size])
		check(FileAccess.file_exists(path + ".old"), "%s keeps the previous file as .old" % path.get_file())
	check(FileAccess.get_file_as_string(REAL_LOG) == "the player's own data", "a headless run leaves the player's press log alone")

	await r_does_not_restart(g)
	no_control_list_on_the_right(g)
	await pause_screen_offers_restart_and_menu(g)

func r_does_not_restart(g: Node) -> void:
	g.start_play("test")
	await frames(5)
	var m: Match = g.m
	await tap(KEY_R)
	await tap(KEY_R)
	check(g.m == m, "R twice keeps the running match")
	m.phase = Match.Phase.OVER
	g._on_finished(0)
	await tap(KEY_R)
	check(g.m == m, "R on the end screen keeps the finished match")

## The key lights bottom left are the only in-match control guide.
func no_control_list_on_the_right(g: Node) -> void:
	var texts: Array = g.hud.find_children("*", "Label", true, false).map(func(l: Label): return l.text)
	for gone: String in ["LMB", "RMB", "deep", "short", "attack", "jump", "dive", "move", "pause"]:
		check(not gone in texts, "the control list on the right is gone (%s)" % gone)
	check(not texts.any(func(t: String): return t.contains("restart")), "no help text offers a restart key")

func click(at_canvas: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at_canvas      # the headless window is tiny and stretched
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await process_frame

func pause_screen_offers_restart_and_menu(g: Node) -> void:
	var again := Vector2(640, 432)
	var menu := Vector2(640, 502)

	g.start_play("test")
	await frames(5)
	var m: Match = g.m
	m.score[0] = 3
	await click(again)
	await click(menu)
	check(g.m == m and g.state == g.State.PLAY, "the pause buttons are not there during play")

	await tap(KEY_P)
	await click(Vector2(200, 200))
	check(g.m == m and g.state == g.State.PAUSE, "a click beside the buttons keeps the game paused")
	await click(again)
	check(g.m != m and g.m.score == [0, 0] and g.state == g.State.PLAY, "PLAY AGAIN on the pause screen starts a new match")

	await tap(KEY_P)
	await click(menu)
	check(g.state == g.State.MENU and g.hud.mode == g.hud.Mode.MENU, "MENU on the pause screen goes to the menu")

## The CPU serves; returns on the tick its serve is in flight towards player 0.
func serve_reaches_the_player(g: Node) -> void:
	g.start_play("test")
	g.m.server = 1
	g.m.reset_serve()
	for n in 1200:
		await physics_frame
		if g.m.phase == Match.Phase.RALLY and g.m.last_hitter == 1:
			return

## Data rows in the press log whose event is a press.
func press_lines() -> int:
	if not FileAccess.file_exists(PRESS_LOG):
		return 0
	var n := 0
	for line in FileAccess.get_file_as_string(PRESS_LOG).split("\n", false):
		if line.begins_with("press,"):
			n += 1
	return n
