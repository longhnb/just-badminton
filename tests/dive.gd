extends SceneTree
## Dive save (Shift): the body flies, saves a shuttle running cannot reach, then lies on the floor for a moment.
##   godot --headless --path . --script tests/dive.gd
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Binder = preload("res://src/input_map.gd")
const Steps = preload("res://src/steps.gd")
const Stroke = preload("res://src/stroke.gd")
const Solver = preload("res://src/solver.gd")
const Outcome = preload("res://src/outcome.gd")
const Athlete = preload("res://src/athlete.gd")
const CharView = preload("res://src/char_view.gd")
const DT := 1.0 / 120.0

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
	the_body_flies_then_lies_then_gets_up()
	it_dives_the_way_it_is_told()
	a_far_drop_shot_can_be_saved()
	a_dive_stops_before_the_net()
	nothing_is_hit_from_the_floor()
	the_server_cannot_dive_with_the_shuttle_in_hand()
	await the_view_dives()
	print("dive checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)

# ---------------------------------------------------------------- footwork
## Ticks one dive forward from a standstill. Returns how far the feet went and how long each part lasted.
func the_body_flies_then_lies_then_gets_up() -> void:
	var m := Steps.new()
	m.feet.z = 7.0
	m.tick(Vector2.UP, false, true)
	var flown := 1
	var z0 := 7.0
	for i in 200:
		if m.phase != "dive":
			break
		m.tick(Vector2.UP)
		if m.phase == "dive":
			flown += 1
	var distance := z0 - m.feet.z
	check(flown >= 45 and flown <= 51, "the flight lasts about 0.4 s (%d ticks)" % flown)
	check(distance > 2.3 and distance < 3.0, "a dive covers well over two metres (%.2f m)" % distance)
	var floor_start := m.feet.z
	var down := 0
	for i in 200:
		if m.phase != "down":
			break
		m.tick(Vector2.UP, i == 5)          # a hop pressed on the floor must not fire
		check(m.feet.y == 0.0, "no hop from the floor")
		down += 1
	check(down >= 55 and down <= 65, "then about 0.5 s on the floor (%d ticks)" % down)
	check(floor_start - m.feet.z < 0.7, "holding a direction does not move a body lying down (slid %.2f m)" % (floor_start - m.feet.z))
	check(m.phase == "recover", "then getting up (%s)" % m.phase)
	for i in 80:
		m.tick(Vector2.UP)
	check(-m.velocity.z > 5.0, "full running speed is back afterwards (%.2f m/s)" % -m.velocity.z)

func it_dives_the_way_it_is_told() -> void:
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2(-1, -1).normalized()]:
		var m := Steps.new()
		m.feet = Vector3(0, 0, 4.0)
		m.tick(dir, false, true)
		for i in 47:
			m.tick(Vector2.ZERO)
		var went := Vector2(m.feet.x, m.feet.z - 4.0)
		check(went.length() > 2.3 and went.normalized().dot(dir) > 0.99, "dives %s (went %s)" % [dir, went])

# ---------------------------------------------------------------- in a rally
func shift() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.pressed = true
	return e

func key(code: Key) -> InputEventKey:
	var e := shift()
	e.keycode = code
	return e

## The opponent's net shot from the tape, the player 5.5 m back, 0.3 s to react, then running at it.
## `dive_at` -1 = never press Shift. Returns whether the player got the shuttle back.
func save(dive_at: int, press_at: int, code: Key) -> bool:
	var from := Vector3(0, 1.3, 1.0)
	var r := Solver.solve(from, Vector3(0, 0, -0.97), "net")
	var m := Match.new(21, 1)
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 3
	m.ath[0].pos = Vector3(0, 0, 5.5)
	m.ath[1].pos = Vector3(0, 0, -3.0)
	m.shuttle = Vector3(-from.x, from.y, -from.z)
	m.vel = Vector3(-r.v.x, r.v.y, -r.v.z)
	m._new_flight("net")
	m.wins[0].incoming(m.flight_id, false)
	var c := Command.new()
	var b := Binder.new(c)
	var other := Command.new()
	for t in 130:
		c.move = Vector2(0, -1) if t >= 36 and m.ath[0].pos.z > 1.4 else Vector2.ZERO
		c.aim = Vector3(0, 0, -4)
		if t == dive_at:
			b.feed(shift())
		if t == press_at:
			b.feed(key(code))
		m.tick(c, other)
		c.clear_pulses()
		if m.last_hitter == 0:
			return true
		if m.phase != Match.Phase.RALLY:
			break
	return false

func a_far_drop_shot_can_be_saved() -> void:
	var run_only := 0
	for press in range(36, 120):
		run_only += int(save(-1, press, KEY_K)) + int(save(-1, press, KEY_J))
	check(run_only == 0, "running alone cannot reach it (%d presses did)" % run_only)
	var moments := []
	for dive_at in range(36, 110, 3):
		for press in range(dive_at, 116, 3):
			if save(dive_at, press, KEY_K):
				moments.append(dive_at)
				break
	check(moments.size() >= 10, "Shift saves it over a span of at least 0.25 s (%d x 3 ticks: %s)" % [moments.size(), moments])

## Lying down, the head is about 1.05 m ahead of the feet: a dive at the net must not carry it through.
func a_dive_stops_before_the_net() -> void:
	for start: float in [3.0, 1.8, 0.6]:
		var m := Steps.new()
		m.lo = Vector2(-9, 0.45)
		m.feet.z = start
		m.tick(Vector2.UP, false, true)
		var nearest := m.feet.z
		for i in 130:
			m.tick(Vector2.ZERO)
			nearest = minf(nearest, m.feet.z)
		check(nearest >= minf(1.1, start) - 0.01, "from %.1f m the feet stay back from the net (came to %.2f m)" % [start, nearest])
		check(m.feet.z <= start + 0.001, "and are never pushed backwards (%.2f m)" % m.feet.z)
	var side := Steps.new()
	side.lo = Vector2(-9, 0.45)
	side.feet.z = 0.6
	side.tick(Vector2.LEFT, false, true)
	for i in 47:
		side.tick(Vector2.ZERO)
	check(side.feet.x < -2.3, "a dive along the net is full length (%.2f m)" % side.feet.x)

func nothing_is_hit_from_the_floor() -> void:
	var m := Steps.new()
	m.feet = Vector3(0, 0, 4.0)
	m.tick(Vector2.UP, false, true)
	for i in 60:
		m.tick(Vector2.ZERO)
	var pose := Stroke.pose(m, m.feet + Vector3(0.2, 0.5, -0.5), 1, true)
	check(m.phase == "down" and pose.error == "down", "a body on the floor cannot strike (%s, %s)" % [m.phase, pose.error])
	check(Outcome.miss_label("down") == "Đang nằm sàn", "and the practice label says why (%s)" % Outcome.miss_label("down"))

func the_server_cannot_dive_with_the_shuttle_in_hand() -> void:
	var m := Match.new(11, 0)
	var c := Command.new()
	var b := Binder.new(c)
	for t in 100:
		m.tick(c, Command.new())
	var from: Vector3 = m.ath[0].pos
	b.feed(shift())
	for t in 40:
		m.tick(c, Command.new())
		c.clear_pulses()
	check(m.ath[0].pos.distance_to(from) < 0.05, "Shift while serving does nothing (moved %.2f m)" % m.ath[0].pos.distance_to(from))

# ---------------------------------------------------------------- what is drawn
func the_view_dives() -> void:
	var view := CharView.new()
	root.add_child(view)
	view.setup({"skin": "f2c9a0", "hair": "8a4a22", "hair_style": "short", "jersey": "5cc8f2", "trim": "151a24", "shorts": "15171d",
		"shoes": "ffffff", "socks": "15171d", "pad": "15171d", "pad_on": true, "number": "12", "racket": "ff5a3c"})
	await process_frame
	var a := Athlete.new(1.0)
	a.pos = Vector3(0, 0, 5)
	var c := Command.new()
	c.move = Vector2(-1, 0)
	var seen := {}
	for t in 220:
		if t == 10:
			Binder.new(c).feed(shift())
		a.step(c, Rect2(-9, 0.4, 18, 12))
		c.clear_pulses()
		if t > 10 + 48 + 20:
			c.move = Vector2.ZERO
		if t % 2 == 1:
			view.update(a, Vector3(0, 1.5, 0), 1.0 / 60.0)
			if t in [37, 89, 219]:
				seen[t] = {"pitch": view.tilt.rotation.x, "yaw": view.yawn.rotation.y, "lift": view.position.y, "shade": view.shadow.rotation.y}
	check(seen[37].pitch < -1.0, "mid-flight the body is nearly flat (pitch %.2f)" % seen[37].pitch)
	check(absf(angle_difference(seen[37].yaw, PI / 2)) < 0.25, "and points the way it dives (yaw %.2f)" % seen[37].yaw)
	check(absf(angle_difference(seen[37].shade, PI / 2)) < 0.25, "the shadow lies along the body (%.2f)" % seen[37].shade)
	check(absf(seen[219].shade) < 0.05, "and is round-side-on again standing (%.2f)" % seen[219].shade)
	check(seen[89].pitch < -0.8, "on the floor it stays down (pitch %.2f)" % seen[89].pitch)
	check(absf(seen[219].pitch) < 0.2, "and stands up again (pitch %.2f)" % seen[219].pitch)
	# the drawn head (0.6 m deep) must not be carried through the net (z = 0)
	a = Athlete.new(1.0)
	a.pos = Vector3(0, 0, 1.8)
	var at_net := Command.new()
	at_net.move = Vector2(0, -1)
	var nearest := 9.0
	for t in 130:
		if t == 10:
			Binder.new(at_net).feed(shift())
		a.step(at_net, Rect2(-9, 0.45, 18, 12))
		at_net.clear_pulses()
		if t % 2 == 1:
			view.update(a, Vector3(0, 1.5, 0), 1.0 / 60.0)
			if a.steps.phase in ["dive", "down"]:
				nearest = minf(nearest, view.head.global_position.z - 0.3)
	check(nearest >= -0.02, "diving at the net, the head stops at it (%.2f m past)" % -nearest)
	view.queue_free()
