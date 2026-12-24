extends SceneTree
## Bugs found in review, each pinned so it cannot come back.
##   godot --headless --path . --script tests/regressions.gd
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Telemetry = preload("res://src/telemetry.gd")
const ResetLog = preload("res://src/reset_log.gd")
const ShuttleView = preload("res://src/shuttle_view.gd")
const Stroke = preload("res://src/stroke.gd")
const Steps = preload("res://src/steps.gd")
const Solver = preload("res://src/solver.gd")
const CourtMarkers = preload("res://src/court_markers.gd")
const Athlete = preload("res://src/athlete.gd")
const Rig = preload("res://src/rig.gd")
const CameraRig = preload("res://src/camera_rig.gd")
const Hud = preload("res://src/hud.gd")
const AI = preload("res://src/ai.gd")
const Sfx = preload("res://src/sfx.gd")
const Court = preload("res://src/court.gd")
const Flight = preload("res://src/flight.gd")
const Settings = preload("res://src/settings.gd")
const DT := 1.0 / 120.0

const SWEET := Color("5ff0ff")
const STEADY := Color("52e86f")
const UNSTEADY := Color("ffd23f")
const FALLEN := Color("ff6b6b")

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
	column_change_keeps_earlier_logs()
	evidence_log_is_never_rotated()
	await halo_tells_the_truth()
	reticle_is_the_stroke_that_will_be_played()
	reticle_shows_the_q_stroke()
	foot_arc_shows_the_footing()
	sim_keeps_the_previous_tick()
	ghost_copy_takes_every_field()
	solver_shortcuts_change_no_answer()
	net_lift_is_quick_and_lands_deep()
	await camera_keeps_the_player_in_frame()
	await camera_dollies_out_instead_of_tilting()
	await landing_ring_closes_with_the_height()
	await view_does_not_snap_on_a_low_shuttle()
	hint_only_opens_the_match()
	await shuttle_squashes_on_impact()
	new_sounds_are_synthesised()
	cpu_decides_its_dive_once_a_flight()
	cpu_reads_your_depth()
	cpu_does_not_hit_one_corner_four_times()
	cpu_may_reuse_a_corner_you_left_open()
	old_settings_with_extra_keys_still_loads()
	net_cord_rolls_over_and_continues()
	cpu_plays_a_net_cord()
	cpu_returns_short_serves()
	free_aim_lands_on_cursor()
	aiming_outside_lines_goes_out()
	impossible_smash_flies_as_smash_into_net()
	half_differs_from_smash_and_nothing_flies_back()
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

func column_change_keeps_earlier_logs() -> void:
	var base := "col-change-test.csv"
	var path := "user://" + base
	var dir := DirAccess.open("user://")
	for f in dir.get_files():
		if f.begins_with(base):
			dir.remove(f)
	FileAccess.open(path, FileAccess.WRITE).store_string("col_a,col_b\n1,2\n")
	Telemetry.append(path, [{"event": "press"}])
	FileAccess.open(path, FileAccess.WRITE).store_string("col_c,col_d\n3,4\n")
	Telemetry.append(path, [{"event": "press"}])
	FileAccess.open(path, FileAccess.WRITE).store_string("event," + "x".repeat(Telemetry.MAX_LOG_BYTES))
	Telemetry.append(path, [{"event": "press"}])
	var archived := []
	for f in dir.get_files():
		if f.begins_with(base + ".old"):
			archived.append(FileAccess.get_file_as_string("user://" + f))
	check(archived.has("col_a,col_b\n1,2\n"), "first column-changed log is still intact after a second column change and a full log (%d archived)" % archived.size())
	check(archived.has("col_c,col_d\n3,4\n"), "second column-changed log is also archived")
	check(FileAccess.get_file_as_string(path).begins_with("event,"), "active log has the current header")
	for f in dir.get_files():
		if f.begins_with(base):
			dir.remove(f)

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

# ---------------------------------------------------------------- what the view claims vs what the sim does
## The near player waiting for a rally ball, standing still where the serve left them.
func receiving() -> Match:
	var m: Match = at_serve(1).m
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.pending = {}
	return m

## [ring visible, ring in the sweet-spot colour] after drawing one frame of `m`.
func ring_of(view: Node3D, cam: Camera3D, m: Match) -> Array:
	view.update(m, cam, 1.0 / 60.0, true)
	var halo: MeshInstance3D = view._halo
	return [halo.visible, halo.visible and (halo.material_override as StandardMaterial3D).albedo_color == SWEET]

func halo_tells_the_truth() -> void:
	var view := ShuttleView.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 6.2, 12)
	root.add_child(view)
	root.add_child(cam)
	await process_frame
	var shoulder_fh := Vector3(0.17, Rig.SHOULDER_Y, 0.0)      # near player: local == world, forward is -z

	var m := receiving()
	var feet: Vector3 = m.ath[0].steps.feet
	m.shuttle = feet + shoulder_fh + Vector3(0, 0, -1.38)      # past REACH_MAX + LEAN, inside the old 1.5 m
	check(Stroke.pose(m.ath[0].steps, m.shuttle, 1, true).error == "reach", "setup: 1.38 m from the shoulder is out of reach")
	check(not ring_of(view, cam, m)[0], "no ring 1.38 m from the shoulder: the racket cannot get there")

	m.shuttle = feet + Vector3(0.17, 1.4, 0.5)
	check(Stroke.pose(m.ath[0].steps, m.shuttle, 1, true).error == "behind", "setup: half a metre back is behind the player")
	check(not ring_of(view, cam, m)[0], "no ring for a shuttle behind the player")

	m.shuttle = feet + Vector3(0.17, 1.6, -0.42)
	var good := ring_of(view, cam, m)
	check(good[0] and good[1], "a shuttle well in front shows the sweet-spot ring %s" % str(good))

	m.ath[0].steps.balance = 0.7
	var awkward := ring_of(view, cam, m)
	check(awkward[0] and not awkward[1], "off balance: ring stays, sweet-spot colour goes %s" % str(awkward))

	m.ath[0].steps.balance = 1.0
	m.ath[0].steps.phase = "down"
	check(not ring_of(view, cam, m)[0], "no ring while the player is lying on the floor")

	m = receiving()
	m.shuttle = m.ath[0].steps.feet + Vector3(0.17, 1.6, -0.42)
	m.pending = {"w": 0, "r": "NET"}
	check(not ring_of(view, cam, m)[0], "no ring for a shuttle already caught by the net")

	# the serve: the racket meets the shuttle on the way down, at SERVE_MAX_Y, not on the way up
	var g := at_serve(0)
	m = g.m
	press(g, 0, Vector3(0, 0, -5))
	ticks(g, 5)
	check(m.phase == Match.Phase.TOSS and m.vel.y > 0.0 and not ring_of(view, cam, m)[0], "no ring while the toss is still rising")
	for n in 200:
		if m.vel.y < 0.0 and m.shuttle.y <= Rig.SERVE_MAX_Y:
			break
		ticks(g, 1)
	var serve := ring_of(view, cam, m)
	check(m.phase == Match.Phase.TOSS and serve[0] and serve[1], "the ring appears when the serve can be struck %s" % str(serve))
	view.queue_free()
	cam.queue_free()

## With the same body, cursor and stroke, the ring is the launch target, not a second formula.
func reticle_is_the_stroke_that_will_be_played() -> void:
	var compared := 0
	var wrong := 0
	var worst := 0.0
	var kinds := {}
	# [feet x, height, distance from the net], shuttle from the feet: all hitter-local
	var spots := [
		[Vector3(0.0, 0.0, 4.0), Vector3(0.17, 1.95, -0.42)],    # overhead forehand
		[Vector3(0.0, 0.0, 4.0), Vector3(-0.55, 1.5, -0.4)],     # backhand
		[Vector3(0.0, 0.0, 4.0), Vector3(0.3, 0.7, -0.6)],       # low
		[Vector3(0.4, 0.0, 1.2), Vector3(0.17, 1.95, -0.4)],     # high at the net
		[Vector3(0.0, 0.5, 2.5), Vector3(0.17, 1.9, -0.3)],      # in the air
	]
	for i in 2:
		var g := at_serve(1 - i)
		var m: Match = g.m
		m.phase = Match.Phase.RALLY
		m.last_hitter = 1 - i
		m.pending = {}
		m.vel = Vector3(0, -1, 0)
		var a: Athlete = m.ath[i]
		for attack: bool in [false, true]:       # coming off an attack: only the quick strokes are on
			m.wins[i].incoming_attack = attack
			for spot: Array in spots:
				a.steps.feet = spot[0]
				a.pos = Rig.to_local(a.steps.feet, a.side)
				var local: Vector3 = a.steps.feet + spot[1]
				m.shuttle = Rig.to_local(local, a.side)
				for balance: float in [1.0, 0.7]:
					a.steps.balance = balance
					for cx: float in [-3.0, -2.4, -1.0, 0.0, 1.7, 2.9]:
						for cz: float in [1.0, 4.0, 8.0]:
							var cursor := Vector3(cx * a.side, 0.0, -cz * a.side)
							var pose := Stroke.pose(a.steps, local, 1, true)
							if pose.error != "":
								continue
							var shot := Stroke.launch(pose, "safe", false, Rig.aim_point(cursor, a.side), attack)
							if not shot.ok:
								continue
							var ring := Rig.to_local(m.plan_shot(i, cursor).tgt, a.side)
							var gap: float = ring.distance_to(shot.target)
							compared += 1
							worst = maxf(worst, gap)
							if gap > 1e-4:
								wrong += 1
							kinds[shot.kind] = true
	check(compared > 500 and kinds.size() >= 4, "setup: %d strokes compared, kinds %s" % [compared, str(kinds.keys())])
	check(wrong == 0, "ring = launch target: %d of %d are off, worst %.2f m" % [wrong, compared, worst])

## Q turns an airborne overhead into the half smash: the ring keeps the cursor target and renames it.
func reticle_shows_the_q_stroke() -> void:
	var m := receiving()
	var a: Athlete = m.ath[0]
	a.steps.feet = Vector3(0.0, 0.5, 2.5)
	m.shuttle = a.steps.feet + Vector3(0.17, 1.9, -0.3)
	var cursor := Vector3(1.0, 0.0, -5.0)
	var plain := m.plan_shot(0, cursor)
	var held := m.plan_shot(0, cursor, true)
	check(plain.kind == "jump_smash" and held.kind == "half", "Q held: ring is for the half smash (%s -> %s)" % [plain.kind, held.kind])
	check(held.tgt.is_equal_approx(plain.tgt) and held.label != plain.label, "Q held keeps the cursor target and renames the ring (%s / %s)" % [plain.label, held.label])

## The arc under the human follows the real footing: full and green, shorter and yellow after a
## hard stop or getting up, red in a dive and while lying, filling as the player rises.
func foot_arc_shows_the_footing() -> void:
	var st := Steps.new()
	st.tick(Vector2.ZERO)
	var still := CourtMarkers.foot_gauge(st)
	check(still.ratio == 1.0 and still.color == STEADY, "standing: full green arc %s" % str(still))

	for n in 60:
		st.tick(Vector2.RIGHT)
	st.tick(Vector2.LEFT)
	var braking := CourtMarkers.foot_gauge(st)
	check(braking.ratio < 0.8 and braking.color == UNSTEADY, "hard stop: shorter yellow arc %s" % str(braking))

	st = Steps.new()
	st.tick(Vector2.LEFT, false, true)
	var diving := CourtMarkers.foot_gauge(st)
	check(st.phase == "dive" and diving.ratio < 0.6 and diving.color == FALLEN, "diving: short red arc %s" % str(diving))

	for n in 200:
		if st.phase == "down":
			break
		st.tick(Vector2.ZERO)
	var floored := CourtMarkers.foot_gauge(st)
	for n in 30:
		st.tick(Vector2.ZERO)
	var rising := CourtMarkers.foot_gauge(st)
	check(floored.color == FALLEN and floored.ratio <= 0.06, "just landed flat: red sliver %s" % str(floored))
	check(rising.color == FALLEN and rising.ratio > floored.ratio + 0.4, "the red arc fills while lying %s" % str(rising))

	for n in 200:
		if st.phase == "recover":
			break
		st.tick(Vector2.ZERO)
	var getting_up := CourtMarkers.foot_gauge(st)
	check(st.phase == "recover" and getting_up.color == UNSTEADY and getting_up.ratio < 0.6, "getting up: yellow %s" % str(getting_up))

	st = Steps.new()
	st.balance = 0.5
	check(CourtMarkers.foot_gauge(st).color == FALLEN, "badly off balance on the feet: red")

## The view draws between the last two ticks, so the sim keeps the previous one. A reset is a jump,
## not a movement: nothing may be drawn gliding across the court.
func sim_keeps_the_previous_tick() -> void:
	var g := at_serve(0)
	var m: Match = g.m
	press(g, 0, Vector3(0, 0, -5))
	ticks(g, 5)
	var ball := m.shuttle
	var body: Vector3 = m.ath[0].pos
	g.cmds[0].move = Vector2(1, 0)
	ticks(g, 1)
	check(m.prev_shuttle == ball and m.shuttle != ball, "the shuttle of the previous tick is kept")
	check(m.ath[0].prev_pos == body and m.ath[0].pos != body, "the player's previous position is kept")
	g.cmds[0].move = Vector2.ZERO
	for n in 600:
		ticks(g, 1)
		if m.phase == Match.Phase.POINT:
			break
	var reset := false
	for n in 600:
		ticks(g, 1)
		if m.phase == Match.Phase.SERVE:
			reset = true
			break
	check(reset and m.prev_shuttle == m.shuttle, "after the reset between points the shuttle does not glide")
	check(m.ath[0].prev_pos == m.ath[0].pos and m.ath[1].prev_pos == m.ath[1].pos and m.ath[0].pos != Vector3.ZERO,
		"after the reset neither player glides")

## The forecast reuses one ghost body: a field left out would carry over from the last press.
func ghost_copy_takes_every_field() -> void:
	var src := Steps.new()
	var ghost := Steps.new()
	var names: Array = Steps.new().get_script().get_script_property_list().filter(
		func(p): return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)
	for name: String in names:
		var v: Variant = src.get(name)
		match typeof(v):
			TYPE_VECTOR3: src.set(name, Vector3(1, 2, 3))
			TYPE_VECTOR2: src.set(name, Vector2(4, 5))
			TYPE_STRING: src.set(name, "dive")
			TYPE_INT: src.set(name, 7)
			TYPE_FLOAT: src.set(name, 0.25)
		check(src.get(name) != ghost.get(name), "setup: %s differs from a new body" % name)
	ghost.copy_from(src)
	var left: Array = names.filter(func(name: String): return ghost.get(name) != src.get(name))
	check(names.size() >= 14 and left.is_empty(), "the ghost takes all %d fields, left out: %s" % [names.size(), str(left)])

## The plain search: every launch angle bisected to the end, then judged at the tape. The solver may
## skip work, never change the answer.
func plain_solve(p: Vector3, target: Vector3, kind: String) -> Dictionary:
	var ray := Vector3(target.x - p.x, 0, target.z - p.z)
	var d := ray.length()
	var dir := ray / d
	var n := d * p.z / (p.z - target.z)
	var spec: Array = Solver.PROFILE[kind]
	var attack := kind in ["smash", "jump_smash", "half", "kill"]
	var margin := Solver.TAPE + Solver.CORK + float(spec[1])
	var rise := float(spec[0])
	var slope := maxf((rise - p.y) / d, (margin - p.y) / n)
	var cap := float(spec[2])
	var top := 0.0 if attack else maxf(slope, (rise - p.y) / d) + (Solver.LOFT_HIGH if kind in Solver.HIGH_KINDS else Solver.LOFT) / d
	slope = top if kind == "half" else minf(slope, top)
	while slope <= top:
		var high := cap / sqrt(1.0 + slope * slope)
		if Solver.plane(p.y, high, slope, d) >= 0:
			var low := 0.0
			for j in 17:
				var u := (low + high) * 0.5
				if Solver.plane(p.y, u, slope, d) < 0:
					low = u
				else:
					high = u
			var y := Solver.plane(p.y, high, slope, n)
			if y >= margin:
				return {"ok": true, "clean": true, "v": dir * high + Vector3.UP * slope * high, "slope": slope, "net_y": y}
		if slope == top:
			break
		slope = minf(top, slope + Solver.STEP / d)
	var out := Solver.refly(p, target, top)
	out["clean"] = false
	return out

func solver_shortcuts_change_no_answer() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var kinds: Array = Solver.PROFILE.keys()
	var differ := []
	var made := 0
	for i in 600:
		var p := Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(0.1, 3.2), rng.randf_range(0.05, 9.0))
		var target := Vector3(rng.randf_range(-3.0, 3.0), 0.0, -rng.randf_range(0.45, 8.0))
		var kind: String = kinds[i % kinds.size()]
		var want := plain_solve(p, target, kind)
		if want.clean:
			made += 1
		if Solver.solve(p, target, kind) != want:
			differ.append([kind, p, target])
	check(made > 200 and made < 550, "setup: a mix of clean and non-clean shots (%d of 600)" % made)
	check(differ.is_empty(), "solver answers equal the plain search, %d differ %s" % [differ.size(), str(differ.slice(0, 2))])

# ---------------------------------------------------------------- camera
const HEAD := Vector3(0.0, 1.45, 0.0)      # top of the hair above the feet

## Feet and head of the near player, inside the picture with a few pixels to spare.
func player_in_frame(cam: Camera3D, feet: Vector3) -> bool:
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(-6)
	for p: Vector3 in [feet, feet + HEAD]:
		if cam.is_position_behind(p) or not view.has_point(cam.unproject_position(p)):
			return false
	return true

## A clear hangs 6 m up (the longest ones go past 8): the player must not slide out of the bottom.
func camera_keeps_the_player_in_frame() -> void:
	var cam := CameraRig.new()
	root.add_child(cam)
	await process_frame
	var m := Match.new(11, 0)
	m.phase = Match.Phase.RALLY
	var lost := []
	for feet: Vector3 in [Vector3(0, 0, 4.1), Vector3(-3.0, 0, 7.5), Vector3(3.0, 0, 1.0)]:
		for y: float in [2.0, 4.0, 6.0, 8.5]:
			for z: float in [-6.0, 0.0, 4.0, 8.0]:
				m.ath[0].pos = feet
				m.shuttle = Vector3(0.0, y, z)
				cam.snap_to(m)
				for n in 180:
					cam.follow(m, 1.0 / 60.0)
					if not player_in_frame(cam, feet):
						lost.append([feet, y, z, n])
						break
	check(lost.is_empty(), "player in frame under a high shuttle, lost in %d of 48 spots %s" % [lost.size(), str(lost.slice(0, 3))])

	# running back under a high deep clear: the camera lags behind the body
	var feet := Vector3(0.0, 0.0, 2.0)
	m.ath[0].pos = feet
	m.shuttle = Vector3(0.0, 2.0, -5.0)
	cam.snap_to(m)
	var cut := 0
	for n in 90:
		feet.z = minf(8.5, feet.z + Rig.RUN_BACK / 60.0)
		m.ath[0].pos = feet
		m.shuttle = Vector3(0.5, 2.0 + 6.0 * sin(PI * n / 90.0), lerpf(-5.0, 7.5, n / 90.0))
		cam.follow(m, 1.0 / 60.0)
		if not player_in_frame(cam, feet):
			cut += 1
	check(cut == 0, "player in frame while backpedalling under a clear (%d frames cut)" % cut)
	cam.queue_free()

## A high shuttle steps the camera back and up; the view itself barely tilts or widens. It goes out
## fast and comes home slowly, so trading clears does not make the picture pump.
func camera_dollies_out_instead_of_tilting() -> void:
	var cam := CameraRig.new()
	root.add_child(cam)
	await process_frame
	var m := Match.new(11, 0)
	m.phase = Match.Phase.RALLY
	m.ath[0].pos = Vector3(0, 0, 4.1)
	var run := func(height: float, frames: int) -> void:
		m.shuttle = Vector3(0.0, height, 0.0)
		for n in frames:
			cam.follow(m, 1.0 / 60.0)
	var pitch := func() -> float: return rad_to_deg(asin((-cam.global_basis.z).y))
	cam.snap_to(m)
	run.call(1.5, 120)
	var home_pos: Vector3 = cam.position
	var home_pitch: float = pitch.call()
	var home_fov: float = cam.fov
	run.call(6.0, 240)
	var out_pos: Vector3 = cam.position
	var back := out_pos.z - home_pos.z
	var up := out_pos.y - home_pos.y
	check(back >= 2.5 and back <= 3.2, "high shuttle: camera steps back %.2f m" % back)
	check(up >= 0.8 and up <= 1.2, "high shuttle: camera rises %.2f m" % up)
	check(cam.fov - home_fov > 0.5 and cam.fov - home_fov <= 2.01, "high shuttle: fov opens %.2f degrees" % (cam.fov - home_fov))
	check(pitch.call() - home_pitch < 8.0, "high shuttle: the view tilts up only %.1f degrees" % (pitch.call() - home_pitch))

	run.call(1.5, 18)                  # 0.3 s after the shuttle came down
	var still_out := (cam.position.z - home_pos.z) / back
	cam.snap_to(m)
	run.call(1.5, 120)
	run.call(6.0, 18)                  # 0.3 s after it went up
	var gone_out := (cam.position.z - home_pos.z) / back
	check(gone_out > 0.65 and still_out > 0.45 and gone_out > (1.0 - still_out) * 1.4,
		"out fast (%.2f of the way in 0.3 s), home slowly (%.2f back)" % [gone_out, 1.0 - still_out])

	cam.snap_to(m)
	m.shuttle = Vector3(0.0, 1.5, 7.5)      # low and well behind the player
	for n in 240:
		cam.follow(m, 1.0 / 60.0)
	check(cam.position.z - home_pos.z >= 2.5, "a shuttle deep behind the player also pulls the camera back (%.2f m)" % (cam.position.z - home_pos.z))
	cam.queue_free()

# ---------------------------------------------------------------- court markers and text
## The ring round the X says WHEN: wide while the shuttle is high, tight as it comes down.
func landing_ring_closes_with_the_height() -> void:
	var marks := CourtMarkers.new()
	root.add_child(marks)
	await process_frame
	var m := receiving()
	var size := {}
	var alpha := {}
	for y: float in [6.0, 2.25, 0.05]:
		m.shuttle = Vector3(0.0, y, 1.0)
		m.vel = Vector3(0, -1, 3)
		marks.update(m, 1.0, true)
		var ring: Node3D = marks._land_ring
		size[y] = ring.scale.x
		check(ring.is_visible_in_tree() and ring.position.is_zero_approx() and ring.scale.z == ring.scale.x,
			"ring is round and centred on the X at %.1f m" % y)
		alpha[y] = (marks._land_ring.get_child(1).material_override as StandardMaterial3D).albedo_color.a
	check(is_equal_approx(size[6.0], 2.2) and size[2.25] < size[6.0] and size[0.05] < size[2.25] and size[0.05] < 0.6,
		"ring shrinks with the height %s" % str(size))
	check(alpha[0.05] > alpha[6.0], "ring grows more solid near the floor %s" % str(alpha))
	check(marks._land_ring.get_child_count() == 2, "a dark edge under the light ring, for the orange court")
	# a lift struck low: most time is left when the shuttle is lowest, so the ring must not start tight
	m.shuttle = Vector3(0.0, 1.0, -2.0)
	m.vel = Vector3(0.0, 13.0, 7.0)
	var widths := []
	while m.shuttle.y > 0.05:
		marks.update(m, 1.0, true)
		widths.append(marks._land_ring.scale.x)
		for n in 6:
			m.vel = Flight.advance(m.vel)
			m.shuttle += m.vel * DT
	var closing := true
	for n in widths.size() - 1:
		closing = closing and widths[n + 1] <= widths[n] + 0.001
	check(widths[0] > 2.0 and closing and widths[-1] < 0.8, "on a lift the ring starts wide and only closes %.2f -> %.2f" % [widths[0], widths[-1]])
	m.last_hitter = 0
	marks.update(m, 1.0, true)
	check(not marks._land_ring.is_visible_in_tree(), "no ring for my own shot")
	marks.queue_free()

## A shuttle sinking behind the player turns the view down gradually, not in one frame.
func view_does_not_snap_on_a_low_shuttle() -> void:
	var cam := CameraRig.new()
	root.add_child(cam)
	await process_frame
	var m := receiving()
	cam.snap_to(m)
	var at: Vector3 = m.ath[0].pos
	var worst := 0.0
	var last := Vector3.ZERO
	var y := 3.5
	while y > 0.4:
		cam.follow(m, 0.0, at, at + Vector3(0.0, y - at.y, 2.5))       # dt 0: only the look point can move
		var gaze := -cam.global_basis.z
		if last != Vector3.ZERO:
			worst = maxf(worst, rad_to_deg(last.angle_to(gaze)))
		last = gaze
		y -= 0.02
	check(worst < 0.6, "the view turns at most %.2f degrees for 2 cm of fall" % worst)
	cam.queue_free()

## The control hint is for the first two points; after that it only covers the player's feet.
func hint_only_opens_the_match() -> void:
	var m := Match.new(11, 0)
	for score: Array in [[0, 0], [1, 0], [1, 1], [0, 2], [7, 9]]:
		m.score = score.duplicate()
		var shown := []
		for phase: int in [Match.Phase.SERVE, Match.Phase.RALLY]:
			m.phase = phase
			shown.append(Hud._hint_for(m) != "")
		var early: bool = score[0] + score[1] < 2
		check(shown == [early, early], "hint at %s: %s" % [str(score), str(shown)])

## The model squashes and stretches along the flight axis, then returns to its resting size.
func shuttle_squashes_on_impact() -> void:
	var view := ShuttleView.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 6.2, 12)
	root.add_child(view)
	root.add_child(cam)
	await process_frame
	var m := receiving()
	m.shuttle = Vector3(0, 2, 1)
	m.vel = Vector3(0, -3, 20)
	var draw := func(dt: float) -> Vector3:
		view.update(m, cam, dt, true)
		return view.bird.scale
	var rest := Vector3.ONE * 1.35
	var before: Vector3 = draw.call(1.0 / 60.0)
	check(before.is_equal_approx(rest), "at rest the shuttle is drawn at 1.35 %s" % str(before))

	view.impact_squash(1.0)
	var flat: Vector3 = draw.call(0.025)
	check(flat.y < 1.15 and flat.x > 1.45 and is_equal_approx(flat.x, flat.z), "first it flattens against the strings %s" % str(flat))
	var along: Vector3 = view.bird.global_basis.y.normalized()
	check(along.dot(view.dir) < -0.99, "the deformed axis is the flight axis")
	var long: Vector3 = draw.call(0.01)
	check(long.y > 1.55 and long.x < 1.25, "then it is drawn out %s" % str(long))
	draw.call(0.04)
	var after: Vector3 = draw.call(1.0 / 60.0)
	check(after.is_equal_approx(rest), "0.07 s after the hit it is back to rest %s" % str(after))

	view.impact_squash(0.5)
	var soft: Vector3 = draw.call(0.01)
	check(soft.y > flat.y + 0.05 and soft.y < 1.33, "a lighter hit deforms less %s" % str(soft))
	view.impact_squash(1.0)
	view.reset_effects()
	check((draw.call(1.0 / 60.0) as Vector3).is_equal_approx(rest), "a new match starts undeformed")

	# a frozen shuttle must not stack trail points on one spot
	view.reset_effects()
	for n in 4:
		draw.call(1.0 / 60.0)
	check(view.trail_size() == 1, "a shuttle held still adds one trail point, not %d" % view.trail_size())
	view.queue_free()
	cam.queue_free()

func new_sounds_are_synthesised() -> void:
	var sfx := Sfx.build()
	var crossings := {}
	for row: Array in [["hit_sweet", 0.12, 0.3], ["hit_dull", 0.06, 0.15], ["whiff", 0.1, 0.2], ["squeak", 0.05, 0.15], ["crowd_cheer", 0.5, 1.2]]:
		check(sfx.has(row[0]), "there is a %s sound" % row[0])
		if not sfx.has(row[0]):
			continue
		var w: AudioStreamWAV = sfx[row[0]]
		var n := w.data.size() / 2
		var seconds := float(n) / w.mix_rate
		check(seconds >= row[1] and seconds <= row[2], "%s lasts %.2f s" % [row[0], seconds])
		var peak := 0
		var flips := 0
		var last := 0
		for i in n:
			var v := w.data.decode_s16(i * 2)
			peak = maxi(peak, absi(v))
			if v * last < 0:
				flips += 1
			if v != 0:
				last = v
		var tail := 0
		for i in range(n - 30, n):
			tail = maxi(tail, absi(w.data.decode_s16(i * 2)))
		check(peak > 4000, "%s is audible (peak %d)" % [row[0], peak])
		check(tail < 2500, "%s ends without a click (%d)" % [row[0], tail])
		crossings[row[0]] = flips / seconds
	check(crossings.get("hit_sweet", 0.0) > crossings.get("hit_dull", 0.0) * 1.3, "the sweet spot rings higher than a mishit %s" % str(crossings))

# ---------------------------------------------------------------- the CPU
## A CPU that is too far from a low shuttle to run there, held in that state for `ticks` per flight.
## Returns how many dive pulses it sent on each flight.
func dive_pulses(level: String, seed_value: int, ticks: int, flights := 1) -> Array:
	var m := receiving()
	m.last_hitter = 0
	m.since_hit = 1.0
	m.ath[1].pos = Vector3(0.0, 0.0, -3.5)
	m.ath[1].grounded = true
	m.shuttle = Vector3(2.3, 1.6, -3.5)
	m.vel = Vector3(0.0, -0.5, 0.0)
	var ai := AI.new(1, level, seed_value)
	var out := []
	for f in flights:
		m.flight_id += 1
		var pulses := 0
		for t in ticks:
			if ai.think(m).dive:
				pulses += 1
		out.append(pulses)
	return out

## The dive chance is rolled per flight, not per physics tick: it does not depend on how long the
## chance to dive lasts.
func cpu_decides_its_dive_once_a_flight() -> void:
	for ticks: int in [30, 200]:
		var dived := 0
		var most := 0
		var easy := 0
		for s in 600:
			var pulses: int = dive_pulses("hard", s, ticks)[0]
			dived += mini(pulses, 1)
			most = maxi(most, pulses)
			easy += dive_pulses("easy", s, ticks)[0]
		var rate := dived / 600.0
		check(rate > 0.54 and rate < 0.66, "hard dives for %.0f%% of such flights with %d ticks to decide (its dive is 60%%)" % [rate * 100, ticks])
		check(most == 1, "one dive per flight at most (%d)" % most)
		check(easy == 0, "easy never dives (%d)" % easy)
	var again := 0
	for s in 200:
		var two: Array = dive_pulses("hard", s, 30, 2)
		again += int(two[0] == 0 and two[1] == 1)
	check(again > 20, "a flight it let go does not stop it diving for the next one (%d)" % again)

## What the CPU picks for a contact at `p` (its half is z < 0) with you standing at `opp`, over many seeds.
func choices(level: String, p: Vector3, opp: Vector3, v := Vector3(0, -3, -6), mode := "ground") -> Array:
	var m := receiving()
	m.ath[0].pos = opp
	var out := []
	for s in 600:
		var ai := AI.new(1, level, s)
		ai.plan_p = p
		ai.plan_v = v
		ai.mode = mode
		ai._choose_shot(m, m.ath[1], m.ath[0])
		out.append({"kind": ai.plan_kind, "x": ai.aim_goal.x, "depth": absf(ai.aim_goal.z)})
	return out

static func share(rows: Array, cond: Callable) -> float:
	return rows.filter(cond).size() / float(maxi(rows.size(), 1))

## Two-beat play: you hang back, it drops cross-court; you crowd the net, it goes over your head.
func cpu_reads_your_depth() -> void:
	var drop := func(r: Dictionary) -> bool: return r.kind == "drop"
	var back := Vector3(-1.5, 0.0, Court.HALF_L * 0.8)
	var at_net := Vector3(1.5, 0.0, Court.HALF_L * 0.2)
	var high := Vector3(1.5, 2.3, -4.0)

	var hard := choices("hard", high, back)
	check(share(hard, drop) > 0.38, "hard drops more against a deep player %.2f" % share(hard, drop))
	var cross := share(hard.filter(drop), func(r: Dictionary) -> bool: return r.x < 0.0)
	check(cross > 0.6, "and mostly cross-court %.2f" % cross)
	check(share(choices("medium", high, back), drop) > 0.18, "medium does so too, less often %.2f" % share(choices("medium", high, back), drop))

	var clears := choices("hard", high, at_net).filter(func(r: Dictionary) -> bool: return r.kind == "clear")
	var deep := share(clears, func(r: Dictionary) -> bool: return r.depth > Court.HALF_L * 0.9)
	check(deep > 0.9, "against a player at the net its clears go to the back line %.2f" % deep)
	check(deeper_when_you_crowd("hard") > 0.04, "deeper than against a player in mid-court %.3f m" % deeper_when_you_crowd("hard"))
	check(share(clears, func(r: Dictionary) -> bool: return r.x < 0.0) > 0.9, "away from where you stand")
	var from_net := choices("hard", Vector3(1.0, 1.5, -1.0), at_net)
	var push := share(from_net, func(r: Dictionary) -> bool: return r.kind == "push")
	check(push > 0.6, "from the net it pushes past you %.2f" % push)

	# a shuttle it has to defend or can attack from the air is played as before
	check(share(choices("hard", Vector3(1.5, 1.7, -4.0), back, Vector3(0, -12, -18)), drop) == 0.0, "no drop from under a smash")
	check(share(choices("hard", Vector3(1.5, 2.5, -4.0), back, Vector3(0, -3, -6), "jump"), drop) < 0.22, "a jump is still mostly for hitting")
	# easy is not made harder
	var easy := choices("easy", high, back)
	check(share(easy, drop) < 0.1, "easy does not start dropping %.2f" % share(easy, drop))
	check(absf(deeper_when_you_crowd("easy")) < 0.04, "nor clearing deeper because you crowd the net %.3f m" % deeper_when_you_crowd("easy"))

## How much deeper (m, on average) a level clears when you stand at the net than when you stand in mid-court.
func deeper_when_you_crowd(level: String) -> float:
	var mean := []
	for z: float in [0.2, 0.5]:
		var clears := choices(level, Vector3(1.5, 2.3, -4.0), Vector3(1.5, 0.0, Court.HALF_L * z)).filter(func(r: Dictionary) -> bool: return r.kind == "clear")
		var sum := 0.0
		for r: Dictionary in clears:
			sum += r.depth
		mean.append(sum / maxi(clears.size(), 1))
	return mean[0] - mean[1]

## Measured where the shuttle really comes down, over whole matches: a CPU does not send a fourth shot
## running into a quarter you are covering.
func cpu_does_not_hit_one_corner_four_times() -> void:
	for level: String in ["medium", "hard"]:
		var tally := {"shots": 0, "repeats": 0}
		for s in 12:
			var m := Match.new(11, 0)
			var bots := [AI.new(0, "novice" if level == "medium" else "hard", 31 + s), AI.new(1, level, 36 + s)]
			var run := {"last": Vector2i.ZERO, "n": 0}
			m.hit.connect(func(i: int, _k: String, _sp: float, _q: float, _at: Vector3):
				if i != 1 or m.serve_active:
					return
				var down: Vector3 = Flight.landing(m.shuttle, m.vel).pos
				var corner := Vector2i(1 if down.x >= 0.0 else -1, int(absf(down.z) > Court.HALF_L * 0.5))
				run.n = run.n + 1 if corner == run.last else 1
				run.last = corner
				tally.shots += 1
				var opp: Vector3 = m.ath[0].pos
				if run.n > 3 and Vector2(down.x - opp.x, down.z - opp.z).length() < AI.LEFT_OPEN - 1.0:
					tally.repeats += 1)
			m.scored.connect(func(_w: int, _r: String): run.n = 0)
			var ticks := 0
			while m.phase != Match.Phase.OVER and ticks < 120 * 60 * 25:
				m.tick(bots[0].think(m), bots[1].think(m))
				ticks += 1
		check(tally.shots > 200, "setup: %s hit %d rally shots" % [level, tally.shots])
		check(tally.repeats * 100 <= tally.shots, "%s rarely lands a fourth shot running in a corner you cover (%d of %d)" % [level, tally.repeats, tally.shots])

## Three shots in the deep right quarter: a fourth goes there only if you are away from all of them.
func cpu_may_reuse_a_corner_you_left_open() -> void:
	var spots: Array[Vector3] = [Vector3(1.95, 0, 6.94), Vector3(2.38, 0, 7.25), Vector3(2.44, 0, 7.9)]
	var right := func(opp: Vector3) -> float:
		var m := receiving()
		m.ath[0].pos = opp
		var n := 0
		for s in 200:
			var ai := AI.new(1, "hard", s)
			ai.plan_p = Vector3(0.5, 2.3, -4.0)
			ai.plan_v = Vector3(0, -3, -6)
			ai.mode = "ground"
			for spot: Vector3 in spots:
				ai._landings.append(spot)
			ai._choose_shot(m, m.ath[1], m.ath[0])
			n += int(ai.aim_goal.x > 0.0)
		return n / 200.0
	# near the first of them, more than LEFT_OPEN from the last
	var covering: float = right.call(Vector3(-0.49, 0.0, 4.08))
	check(covering == 0.0, "covering any of those spots sends the fourth to the other flank %.2f" % covering)
	var away: float = right.call(Vector3(-2.5, 0.0, 1.0))
	check(away > 0.9, "away from all of them, the corner may be used again %.2f" % away)

# ---------------------------------------------------------------- settings compatibility and the net cord
## A settings.cfg left over from an older build (with removed keys) still loads the current choices.
func old_settings_with_extra_keys_still_loads() -> void:
	var had := FileAccess.file_exists(Settings.PATH)
	var before := FileAccess.get_file_as_string(Settings.PATH) if had else ""
	var cf := ConfigFile.new()
	cf.set_value("menu", "level", "hard")
	cf.set_value("menu", "points", 21)
	cf.set_value("menu", "venue", "arena")
	cf.set_value("menu", "legacy_toggle", false)
	cf.save(Settings.PATH)
	var got := Settings.load_prefs()
	check(got.level == "hard" and got.points == 21 and got.venue == "arena" and got.size() == 3,
		"old settings file with extra keys still loads cleanly %s" % str(got))
	if had:
		FileAccess.open(Settings.PATH, FileAccess.WRITE).store_string(before)
	else:
		DirAccess.remove_absolute(Settings.PATH)

## Player `hitter`'s shuttle about to cross the net at height `y`, `speed` m/s towards the other side.
func at_the_tape(hitter: int, y: float, speed: float) -> Match:
	var m := receiving()
	m.last_hitter = hitter
	var toward: float = -m.ath[hitter].side
	var v := Vector3(0.4, -1.0, speed * toward)
	var step := Flight.advance(v) * DT
	m.shuttle = Vector3(0.3, y - step.y * 0.5, -step.z * 0.5)
	m.vel = v
	return m

## A lift from close to the net reaches the back of the court and is not a slow moon ball: real ones
## are hit again about 1.6 s later, three out of four within 1.93 s.
func net_lift_is_quick_and_lands_deep() -> void:
	for z: float in [0.4, 0.5, 0.6, 0.8]:
		for y: float in [0.6, 0.8, 1.0]:
			for depth: float in [6.0, 7.0, 7.6]:
				var target := Vector3(1.5, 0.0, -depth)
				var p := Vector3(-1.0, y, z)
				var v: Vector3 = Solver.solve(p, target, "lift").v
				var miss: float = Flight.landing(p, v).pos.distance_to(target)
				var t := 0.0
				while v.y > 0.0 or p.y > 2.5:        # until it is back at smash height
					v = Flight.advance(v)
					p += v * DT
					t += DT
				var at := "lift from z %.1f, height %.1f to %.1f" % [z, y, depth]
				check(miss < 0.05, "%s: lands %.2f m off" % [at, miss])
				if z >= 0.5 and y >= 0.8:
					check(t <= 1.93, "%s: %.2f s to come down" % [at, t])

func net_cord_rolls_over_and_continues() -> void:
	for hitter in 2:
		for y: float in [Flight.NET_H - 0.03, Flight.NET_H, Flight.NET_H + 0.01]:
			var m := at_the_tape(hitter, y, 6.0)
			var toward: float = -m.ath[hitter].side
			var touches := [0]
			m.net_touched.connect(func(_at): touches[0] += 1)
			var r := 1 - hitter
			m.wins[r].incoming_attack = true
			var g := {"m": m, "cmds": [Command.new(), Command.new()]}
			var vx: float = Flight.advance(m.vel).x
			ticks(g, 1)
			var who := "player %d, %.3f m" % [hitter, y]
			check(m.pending.is_empty() and m.phase == Match.Phase.RALLY and touches[0] == 1, "%s: the cord is not a fault (%s)" % [who, str(m.pending)])
			check(m.vel.is_equal_approx(Vector3(vx * 0.25, 1.35, toward * 1.45)), "%s: the tape kills the pace %s" % [who, str(m.vel)])
			check(absf(m.shuttle.y - (Flight.NET_H + 0.025)) < 1e-5 and absf(m.shuttle.z - toward * 0.02) < 1e-5, "%s: it sits just over the far side %s" % [who, str(m.shuttle)])
			check(not m.wins[r].incoming_attack and m.wins[r].plan.is_empty(), "%s: the receiver reads a new, slow shuttle" % who)
			for n in 600:
				if m.phase != Match.Phase.RALLY:
					break
				ticks(g, 1)
			check(touches[0] == 1 and m.message == "IN" and m.score[hitter] == 1 and m.landed_at.z * toward > 0.0,
				"%s: rolls over once and lands on the far side (%s, %d touches, z %.2f)" % [who, m.message, touches[0], m.landed_at.z])
		for case: Array in [[Flight.NET_H - 0.05, 6.0, "below the cord"], [Flight.NET_H - 0.02, 3.0, "too slow to roll over"], [0.9, 6.0, "into the mesh"]]:
			var m := at_the_tape(hitter, case[0], case[1])
			var g := {"m": m, "cmds": [Command.new(), Command.new()]}
			ticks(g, 1)
			check(m.pending.get("r", "") == "NET" and m.pending.get("w", -1) == 1 - hitter, "player %d %s: NET (%s)" % [hitter, case[2], str(m.pending)])
		for case: Array in [[Flight.NET_H + 0.05, 6.0], [Flight.NET_H + 0.01, 3.0]]:
			var m := at_the_tape(hitter, case[0], case[1])
			var touches := [0]
			m.net_touched.connect(func(_at): touches[0] += 1)
			var g := {"m": m, "cmds": [Command.new(), Command.new()]}
			var v := Flight.advance(m.vel)
			ticks(g, 1)
			check(touches[0] == 0 and m.pending.is_empty() and m.vel == v, "player %d, %.3f m at %.1f m/s: passes untouched as before" % [hitter, case[0], case[1]])
	# a press made before the cord is still the receiver's press after it
	var m := at_the_tape(0, Flight.NET_H - 0.02, 6.0)
	var g := {"m": m, "cmds": [Command.new(), Command.new()]}
	press(g, 1, Vector3(0, 0, 5), "soft")
	check(m.pending.is_empty() and m.wins[1].command == "soft", "the cord does not swallow a waiting press (%s)" % m.wins[1].command)

## Fast velocity from `p` (z > 0) aimed to cross the net tape at height `tape_y`.
func tape_shot(p: Vector3, tape_y: float, u := 12.0) -> Vector3:
	var lo := -2.0
	var hi := 2.0
	for _i in 18:
		var mid := (lo + hi) * 0.5
		if Solver.plane(p.y, u, mid, p.z) < tape_y:
			lo = mid
		else:
			hi = mid
	return Vector3(0.0, u * (lo + hi) * 0.5, -u)

## The CPU has already pressed for the path it saw. After the tape changes it, that press is spent:
## it gets one more, for the shuttle that is really coming.
func cpu_plays_a_net_cord() -> void:
	var cords := 0
	var early := 0           # the CPU had pressed before the tape was touched
	var spent := 0           # ... and got no press for the shuttle that was then coming
	var returned := 0
	for x: float in [-0.8, 0.0, 0.8]:
		for y: float in [1.9, 2.2]:
			for z: float in [1.8, 2.6, 3.4]:
				var p := Vector3(x, y, z)
				var m := receiving()
				m.last_hitter = 0
				m.shuttle = p
				m.vel = tape_shot(p, Flight.NET_H - 0.01)
				m.since_hit = 0.0
				m.wins[1].incoming(m.flight_id, true)
				m.ath[0].pos = Vector3(x, 0, z + 0.4)
				var cpu := AI.new(1, "hard", 7)
				var idle := Command.new()
				var corded := [false]
				var before := 0
				var after := 0
				m.net_touched.connect(func(_at): corded[0] = m.pending.is_empty())
				for n in 600:
					var c := cpu.think(m)
					before += int(not corded[0] and c.hit != "")
					after += int(corded[0] and c.hit != "")
					idle.clear_pulses()
					m.tick(idle, c)
					if m.last_hitter == 1 or m.phase != Match.Phase.RALLY:
						break
				if not corded[0]:
					continue
				cords += 1
				early += before
				spent += int(after != 1)
				returned += int(m.last_hitter == 1)
	check(cords >= 4 and early > 0, "setup: net cords off a fast shot, some after the CPU had pressed (%d, %d)" % [cords, early])
	check(spent == 0, "the CPU presses once for the new path after every cord (%d of %d did not)" % [spent, cords])
	check(returned > 0, "and plays some of them (%d of %d)" % [returned, cords])

## Easy and Medium must be able to return short serves from a fixed seed without losing every one to reach.
func cpu_returns_short_serves() -> void:
	for row: Array in [["easy", 0.45], ["medium", 0.25]]:
		var level: String = row[0]
		var max_miss: float = row[1]
		var missed := 0
		var total := 10
		for s in total:
			var m := Match.new(11, 0)
			var rcv := AI.new(1, level, 100 + s * 7)
			var srv_cmd := Command.new()
			var tgt_x: float = m.serve_target_sign * (0.8 + float(s % 3) * 0.5)
			var tgt_z: float = -(Court.SHORT + 0.15 + float(s % 2) * 0.25)
			srv_cmd.aim = Vector3(tgt_x, 0.0, tgt_z)
			var tossed := false
			var struck := false
			for n in 800:
				srv_cmd.clear_pulses()
				if m.phase == Match.Phase.SERVE and m.timer <= 0.0 and not tossed:
					srv_cmd.hit = "soft"
					tossed = true
				elif m.phase == Match.Phase.TOSS and not struck and m.vel.y < 0.0 and m.shuttle.y <= Rig.SERVE_MAX_Y:
					srv_cmd.hit = "soft"
					struck = true
				m.tick(srv_cmd, rcv.think(m))
				if m.phase == Match.Phase.POINT or m.last_hitter == 1:
					break
			if m.phase == Match.Phase.POINT and m.score[0] == 1 and m.message == "SERVICE IN":
				missed += 1
		var rate := float(missed) / float(total)
		check(rate <= max_miss, "%s returns short serves (missed %d/%d = %.0f%%, limit %.0f%%)" % [level, missed, total, rate * 100.0, max_miss * 100.0])

## Play one rally strike from player 0 (local == world) at `contact` with `feet`, aiming at `cursor`.
func rally_strike(contact: Vector3, feet: Vector3, cursor: Vector3, cmd_name: String, mod := false) -> Dictionary:
	var m := Match.new(11, 1)
	m.is_human = [true, false]
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 2
	var v := Vector3(0.0, -2.5, 3.0)
	var at := 18
	var q := Vector3.ZERO
	var w := v
	for _i in at:
		w = Flight.advance(w)
		q += w * DT
	m.shuttle = contact - q
	m.vel = v
	m.ath[0].pos = feet
	m.ath[0].steps.feet = feet
	m.ath[1].pos = Vector3(0.0, 0.0, -4.0 * Court.K)
	m._new_flight("clear")
	m.wins[0].incoming(m.flight_id, false)
	m.ath[0].steps.opponent_contact()
	var c0 := Command.new()
	var c1 := Command.new()
	c0.aim = cursor
	var hit_vel := Vector3.ZERO
	var struck := false
	for t in 600:
		c0.clear_pulses()
		if t == 4:
			c0.hit = cmd_name
			c0.hit_mod = mod
			c0.hit_src = "test"
		m.tick(c0, c1)
		if not struck and m.last_hitter == 0:
			struck = true
			hit_vel = m.vel
		if m.phase == Match.Phase.POINT or m.phase == Match.Phase.OVER:
			break
	var rows := m.log_rows.filter(func(r): return r.event == "press" and r.status == "hit")
	return {"hit": struck, "vel": hit_vel, "message": m.message, "landed_at": m.landed_at, "row": rows[0] if not rows.is_empty() else {}}

func free_aim_lands_on_cursor() -> void:
	var spots := [
		[Vector3(0.18, 2.0, 1.0), Vector3(0.0, 0.0, 1.42)],
		[Vector3(0.18, 2.0, 3.5), Vector3(0.0, 0.0, 3.92)],
		[Vector3(0.18, 1.2, 5.0), Vector3(0.0, 0.0, 5.42)],
	]
	var targets := [Vector3(1.5, 0.0, -2.5), Vector3(-1.4, 0.0, -5.5), Vector3(0.3, 0.0, -4.0)]
	var cleared := 0
	var worst := 0.0
	for sp: Array in spots:
		for cmd_name: String in ["safe", "soft", "attack"]:
			for tgt: Vector3 in targets:
				var res := rally_strike(sp[0], sp[1], tgt, cmd_name)
				check(res.hit and float(res.row.get("q", 0.0)) >= 0.85, "free aim setup %s at %s q=%.2f" % [cmd_name, str(sp[0]), float(res.row.get("q", 0.0))])
				if res.message != "NET":
					cleared += 1
					var err := Vector2(res.landed_at.x - tgt.x, res.landed_at.z - tgt.z).length()
					worst = maxf(worst, err)
	check(cleared >= 18, "free aim: enough shots cleared the net (%d)" % cleared)
	check(worst < 0.01, "free aim with q>=0.85 lands within 0.01 m of cursor (worst %.4f m)" % worst)

func aiming_outside_lines_goes_out() -> void:
	for tgt: Vector3 in [Vector3(Court.HALF_W + 0.45, 0.0, -4.0), Vector3(0.0, 0.0, -(Court.HALF_L + 0.45))]:
		var res := rally_strike(Vector3(0.18, 2.0, 3.5), Vector3(0.0, 0.0, 3.92), tgt, "safe")
		check(res.hit and res.message == "OUT", "aiming at %s goes OUT (got %s at %s)" % [str(tgt), res.message, str(res.landed_at)])

func impossible_smash_flies_as_smash_into_net() -> void:
	var res := rally_strike(Vector3(0.18, 2.2, 6.5), Vector3(0.0, 0.0, 6.92), Vector3(0.0, 0.0, -1.0), "attack")
	check(res.hit and res.row.get("kind", "") == "smash" and res.row.get("wanted", "") == "smash" and res.message == "NET",
		"deep smash aimed 1 m past net flies as smash into NET (hit=%s kind=%s msg=%s)" % [res.hit, res.row.get("kind", ""), res.message])

func half_differs_from_smash_and_nothing_flies_back() -> void:
	var e_shot := rally_strike(Vector3(0.18, 2.05, 4.0), Vector3(0.0, 0.0, 4.42), Vector3(0.6, 0.0, -5.4), "attack", false)
	var qe_shot := rally_strike(Vector3(0.18, 2.05, 4.0), Vector3(0.0, 0.0, 4.42), Vector3(0.6, 0.0, -5.4), "attack", true)
	check(e_shot.hit and qe_shot.hit and e_shot.row.get("kind", "") == "smash" and qe_shot.row.get("kind", "") == "half",
		"E and Q+E strike smash vs half (%s / %s)" % [e_shot.row.get("kind", ""), qe_shot.row.get("kind", "")])
	check(e_shot.vel.distance_to(qe_shot.vel) > 0.5, "Q+E and E at the same aim have different flight velocities (%s vs %s)" % [str(e_shot.vel), str(qe_shot.vel)])
	var back := 0
	for cmd_name: String in ["safe", "soft", "attack"]:
		for tgt: Vector3 in [Vector3(0.0, 0.0, 3.0), Vector3(2.0, 0.0, -0.05), Vector3(-2.0, 0.0, -6.0)]:
			var res := rally_strike(Vector3(0.18, 1.8, 3.0), Vector3(0.0, 0.0, 3.42), tgt, cmd_name)
			if res.hit and res.vel.z >= 0.0:
				back += 1
	check(back == 0, "no shot flies back to own side (%d did)" % back)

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

	on_screen_ring_follows_q(g)
	await draws_between_ticks(g)
	await r_does_not_restart(g)
	no_control_list_on_the_right(g)
	await pause_screen_offers_restart_and_menu(g)
	only_the_big_shots_fly_text(g)
	new_match_snaps_the_camera(g)
	await hitstop_is_for_the_heavy_hits(g)
	await hitstop_never_eats_a_press(g)
	contact_sound_follows_the_quality(g)
	crowd_cheers_the_big_points(g)
	shoes_squeak_on_a_hard_stop(g)
	a_missed_swing_whooshes(g)
	for v: AudioStreamPlayer in g.voices:
		v.stop()          # sounds still playing at quit are reported as leaked objects
	await create_timer(0.3).timeout      # the audio thread lets go of them in its own time

## Between two physics ticks the picture is between the two states; paused, it is the current one.
func draws_between_ticks(g: Node) -> void:
	g.start_play("test")
	await frames(5)
	var alpha := 0.0
	for n in 4000:
		await process_frame
		alpha = Engine.get_physics_interpolation_fraction()
		if alpha > 0.15 and alpha < 0.85:
			break
	check(alpha > 0.15 and alpha < 0.85, "setup: caught a frame between two ticks (%.2f)" % alpha)
	var m: Match = g.m
	var a: Athlete = m.ath[0]
	m.prev_shuttle = Vector3(0.0, 2.0, 1.0)
	m.shuttle = Vector3(1.0, 3.0, 0.0)
	a.prev_pos = Vector3(0.0, 0.0, 4.0)
	a.pos = Vector3(1.0, 0.0, 5.0)
	a.steps.feet = a.pos
	g._process(1.0 / 60.0)
	var bird: Vector3 = g.shuttle_view.bird.global_position
	var drawn: Vector3 = g.chars[0].position
	check(bird.is_equal_approx(m.prev_shuttle.lerp(m.shuttle, alpha)), "shuttle drawn %.2f of the way %s" % [alpha, str(bird)])
	check(drawn.is_equal_approx(a.prev_pos.lerp(a.pos, alpha)), "player drawn %.2f of the way %s" % [alpha, str(drawn)])
	check(m.shuttle == Vector3(1.0, 3.0, 0.0) and a.pos == Vector3(1.0, 0.0, 5.0), "drawing never writes into the sim")
	g.state = g.State.PAUSE
	g._process(1.0 / 60.0)
	check(g.shuttle_view.bird.global_position.is_equal_approx(m.shuttle) and (g.chars[0].position as Vector3).is_equal_approx(a.pos),
		"with the sim stopped the current state is drawn")
	g.state = g.State.PLAY
	# Godot's jitter fix bends the fraction the drawing relies on: visible stutter in slow motion
	check(Engine.physics_jitter_fix == 0.0, "tick timing follows real time (jitter fix %.2f)" % Engine.physics_jitter_fix)

## The held Q reaches the ring drawn on the court, not only the stroke.
func on_screen_ring_follows_q(g: Node) -> void:
	g.start_play("test")
	var m: Match = g.m
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	var a: Athlete = m.ath[0]
	a.steps.feet = Vector3(0.0, 0.5, 2.5)
	a.pos = a.steps.feet
	m.shuttle = a.steps.feet + Vector3(0.17, 1.9, -0.3)
	var names := {}
	for held: bool in [false, true]:
		g.binder.q_held = held
		g._process(1.0 / 60.0)
		names[held] = (g.markers._aim_label as Label3D).text
	g.binder.q_held = false
	check(names[false] != names[true] and str(names[true]).contains("half"), "the court ring is renamed while Q is held %s" % str(names))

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


## Only SMASH! and NICE! float in the world, clear of the hitter's head. Stroke names stay in the
## practice box.
func only_the_big_shots_fly_text(g: Node) -> void:
	g.start_play("test")
	var m: Match = g.m
	m.rally = 3
	var texts := func() -> Array:
		return g.fx._items.filter(func(f): return f.has("label")).map(func(f): return (f.node as Label3D).text)
	var clear := func() -> void:
		for f: Dictionary in g.fx._items:
			(f.node as Node).free()
		g.fx._items.clear()
	for shot: Array in [["lift", 0.7], ["drive", 0.9], ["clear", 0.5], ["smash", 0.7]]:
		clear.call()
		g._on_hit(0, shot[0], 20.0, shot[1], Vector3(0, 1.0, 4.0))
		check(texts.call().is_empty(), "no 3D text for an ordinary %s (%s)" % [shot[0], str(texts.call())])
	for shot: Array in [["lift", 0.95, "NICE!"], ["smash", 0.9, "SMASH!"]]:
		clear.call()
		var feet: Vector3 = m.ath[0].pos
		var at := feet + Vector3(0.2, 1.2, -0.4)
		g._on_hit(0, shot[0], 20.0, shot[1], at)
		var labels: Array = g.fx._items.filter(func(f): return f.has("label"))
		check(texts.call() == [shot[2]], "%s floats for that %s (%s)" % [shot[2], shot[0], str(texts.call())])
		if labels.size() == 1:
			var p: Vector3 = labels[0].node.position
			check(p.y - feet.y >= 2.2 and absf(p.x - feet.x) >= 0.6, "%s is above and beside the head %s vs feet %s" % [shot[2], str(p), str(feet)])
	clear.call()

## Heavy contacts hold the picture for a moment; ordinary ones do not. Slow motion is separate.
func hitstop_is_for_the_heavy_hits(g: Node) -> void:
	g.start_play("test")
	for row: Array in [["smash", 30.0, 0.9, 0.032], ["smash", 30.0, 0.78, 0.032], ["smash", 30.0, 0.7, 0.0],
			["kill", 12.0, 0.3, 0.032], ["half_smash", 30.0, 0.9, 0.016], ["half_smash", 20.0, 0.9, 0.0],
			["drive", 27.0, 0.9, 0.016], ["drive", 26.0, 0.9, 0.0], ["clear", 40.0, 1.0, 0.0]]:
		g.hitstop_left = 0.0
		g._on_hit(1, row[0], row[1], row[2], Vector3(0, 2, -3))
		check(is_equal_approx(g.hitstop_left, row[3]), "%s at %.0f m/s q %.2f freezes %.3f s (%.3f)" % [row[0], row[1], row[2], row[3], g.hitstop_left])
	check(Engine.time_scale == 1.0, "a hitstop does not touch the time scale")
	g.hitstop_left = 0.0
	g.shuttle_view.reset_effects()
	g._on_hit(1, "smash", 30.0, 0.9, Vector3(0, 2, -3))
	await process_frame
	check(not (g.shuttle_view.bird.scale as Vector3).is_equal_approx(Vector3.ONE * 1.35), "the smash deforms the shuttle")

	# while frozen the frame is the contact: the shuttle where the tick started, not sliding on
	var m: Match = g.m
	g.set_physics_process(false)
	g.hitstop_left = 0.032
	m.prev_shuttle = Vector3(0.0, 2.0, 1.0)
	m.shuttle = Vector3(0.0, 1.8, 1.5)
	g._process(1.0 / 60.0)
	check(g.shuttle_view.bird.global_position.is_equal_approx(m.prev_shuttle), "frozen on the contact point %s" % str(g.shuttle_view.bird.global_position))
	g.set_physics_process(true)
	g.start_play("test")
	check(g.hitstop_left == 0.0, "a new match does not inherit a freeze")

## The sim and the CPU stand still for the freeze; a press made inside it is played on the next tick.
func hitstop_never_eats_a_press(g: Node) -> void:
	g.start_play("test")
	g.set_physics_process(false)
	var m: Match = g.m
	m.server = 1
	m.reset_serve()
	for n in 1200:
		g._physics_process(DT)
		if m.phase == Match.Phase.RALLY and m.last_hitter == 1:
			break
	check(m.phase == Match.Phase.RALLY and m.last_hitter == 1, "setup: the CPU serve is coming")
	g.hitstop_left = 0.032
	var tick := m.sim_tick
	var ball := m.shuttle
	var thinking := [g.ai.replan, g.ai.plan_t, g.ai.wait]
	key(KEY_J, true)
	key(KEY_J, false)
	key(KEY_SPACE, true)
	key(KEY_SPACE, false)
	var held := 0
	var kept := true
	for n in 20:
		g._physics_process(DT)
		if m.sim_tick != tick:
			break
		held += 1
		kept = kept and g.cmd.hit == "safe" and g.cmd.jump_press
	check(held == 4 and m.sim_tick == tick + 1, "32 ms hold the sim for 4 ticks (%d)" % held)
	check(kept, "the pulses wait through the freeze")
	check(m.press_rec[0].get("press_tick", -1) == tick + 1, "the press is taken by the first tick after %s" % str(m.press_rec[0]))
	check(g.cmd.hit == "" and not g.cmd.jump_press, "and only once")
	check(not m.ath[0].grounded, "the jump pressed in the freeze happens")

	g.hitstop_left = 0.032
	thinking = [g.ai.replan, g.ai.plan_t, g.ai.wait]
	ball = m.shuttle
	for n in 4:
		g._physics_process(DT)
	check([g.ai.replan, g.ai.plan_t, g.ai.wait] == thinking and m.shuttle == ball, "the CPU does not think while the sim is frozen")

	# two presses inside one freeze: the first stands, as it would have with the sim running
	g.cmd.clear_pulses()
	g.hitstop_left = 0.032
	tap_now(KEY_K)
	g._physics_process(DT)
	tap_now(KEY_J)
	check(g.cmd.hit == "soft", "the earlier press is the one kept (%s)" % g.cmd.hit)
	g.cmd.clear_pulses()
	g.hitstop_left = 0.0

	# a dive keeps the direction held with it, even if that key is up before the sim moves again
	g.start_play("test")
	m = g.m
	m.server = 1
	m.reset_serve()
	for n in 1200:
		g._physics_process(DT)
		if m.phase == Match.Phase.RALLY and m.last_hitter == 1:
			break
	g.hitstop_left = 0.032
	key(KEY_SHIFT, true)
	key(KEY_D, true)
	g._physics_process(DT)
	key(KEY_SHIFT, false)
	key(KEY_D, false)
	for n in 20:
		g._physics_process(DT)
	var st = m.ath[0].steps
	check(st.phase == "dive" and st.axis.x > 0.9, "the dive goes right, not to the net (%s, %s)" % [st.phase, str(st.axis)])
	g.set_physics_process(true)

func new_match_snaps_the_camera(g: Node) -> void:
	g.cam.pull = 1.0
	g.cam.raise = 1.0
	g.cam.focus = Vector3(-4.0, 0.0, 9.0)
	g.start_play("test")
	var at: Vector3 = g.m.ath[0].pos
	check(g.cam.pull == 0.0 and g.cam.raise == 0.0, "a new match starts with the camera in (%.1f, %.1f)" % [g.cam.pull, g.cam.raise])
	check(g.cam.focus.is_equal_approx(Vector3(at.x * 0.7, 0.0, at.z)), "and on the player %s" % str(g.cam.focus))

## The sounds (by name) the game started while `what` ran.
func played(g: Node, what: Callable) -> Array:
	var from: int = g.voice_i
	what.call()
	var names := []
	while from != g.voice_i:
		var stream: AudioStream = g.voices[from].stream
		names.append(g.sfx.find_key(stream))
		from = (from + 1) % g.voices.size()
	return names

func contact_sound_follows_the_quality(g: Node) -> void:
	g.start_play("test")
	for row: Array in [["clear", 0.9, "hit_sweet"], ["drive", 0.85, "hit_sweet"], ["lift", 0.95, "hit_sweet"], ["kill", 0.9, "hit"],
			["kill", 0.7, "hit"], ["lift", 0.5, "hit_dull"], ["drop", 0.7, "hit_soft"], ["drop", 0.9, "hit_soft"], ["net", 0.4, "hit_dull"],
			["smash", 0.9, "smash"]]:
		var names := played(g, func(): g._on_hit(1, row[0], 15.0, row[1], Vector3(0, 2, -3)))
		check(names == [row[2]], "%s at q %.2f sounds %s %s" % [row[0], row[1], row[2], str(names)])
	var smash := []
	for q: float in [0.3, 1.0]:
		var voice: int = g.voice_i
		g._on_hit(1, "smash", 30.0, q, Vector3(0, 2, -3))
		smash.append([g.voices[voice].pitch_scale, g.voices[voice].volume_db])
	check(smash[1][0] - smash[0][0] > 0.18 and smash[1][1] - smash[0][1] > 2.5, "a clean smash is higher and louder than a scuffed one %s" % str(smash))
	g.hitstop_left = 0.0

func crowd_cheers_the_big_points(g: Node) -> void:
	for row: Array in [[10, 0, 0, "clear", true], [9, 0, 0, "clear", false], [3, 0, 0, "smash", true], [3, 1, 1, "kill", true],
			[3, 1, 0, "smash", false], [3, 0, 0, "drop", false]]:
		g.start_play("test")
		var m: Match = g.m
		m.rally = row[0]
		var winner: int = row[1]
		m.last_hitter = row[2]
		m.ath[winner].last_kind = row[3]
		var names := played(g, func(): g._on_scored(winner, "IN"))
		check(names.has("crowd_cheer") == row[4], "rally %d, won by %d, last hit %d %s: cheer %s %s" % [row[0], winner, row[2], row[3], row[4], str(names)])
		g._end_slowmo()

## A hard change of direction squeaks once; flicking back and forth does not machine-gun it.
func shoes_squeak_on_a_hard_stop(g: Node) -> void:
	g.start_play("test")
	g.set_physics_process(false)
	var move := func(code: Key, ticks: int) -> int:
		key(code, true)
		var names := played(g, func():
			for n in ticks:
				g._physics_process(DT))
		key(code, false)
		return names.count("squeak")
	check(move.call(KEY_D, 30) == 0, "setting off is quiet")
	check(move.call(KEY_A, 12) == 1, "stopping dead to go back squeaks once")
	check(move.call(KEY_D, 12) == 0, "a second stop within 0.28 s stays quiet")
	move.call(KEY_A, 45)
	check(move.call(KEY_D, 12) == 1, "and after that it squeaks again")
	g.set_physics_process(true)

func a_missed_swing_whooshes(g: Node) -> void:
	g.start_play("test")
	g.set_physics_process(false)
	var m: Match = g.m
	m.server = 1
	m.reset_serve()
	for n in 1200:
		g._physics_process(DT)
		if m.phase == Match.Phase.RALLY and m.last_hitter == 1:
			break
	tap_now(KEY_J)
	var names := played(g, func():
		for n in 80:
			g._physics_process(DT))
	check(names.count("whiff") == 1, "a swing that meets nothing whooshes once %s" % str(names))

	g.start_play("test")
	m = g.m
	var struck := played(g, func():
		for n in 240:
			if m.phase == Match.Phase.SERVE and m.timer <= 0.0 or m.phase == Match.Phase.TOSS and n % 30 == 0:
				tap_now(KEY_J)
			g._physics_process(DT)
			if m.phase == Match.Phase.RALLY:
				for k in 30:
					g._physics_process(DT)
				break)
	check(m.rally >= 1 and not struck.has("whiff"), "a serve that is struck does not whoosh %s" % str(struck))
	g.set_physics_process(true)

func tap_now(code: Key) -> void:
	key(code, true)
	key(code, false)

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
