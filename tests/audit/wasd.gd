extends "res://tests/audit/common.gd"
## WASD only never dives / lunges: counted per physics tick, with the match phases counted separately.
##   godot --headless --fixed-fps 60 --path . --script tests/audit/wasd.gd -- [--v1|--v2]
## Suites: serve_wait   the player holds the serve, nobody hits (no rally can start)
##         cpu_serves   the serve is handed to the CPU whenever the player has it (forced_serves, NOT rallies)
##         rally_play   WASD steers to the shuttle and hit keys / clicks return it (still no Shift, Q, E, RMB)
## rally_starts counts real transitions into Phase.RALLY, whoever caused them.

var c := {}
var prev_phase := -1
var prev_active := [false, false]
var counting := false
var held_keys := {}

func _initialize() -> void:
	_run()

func _sample() -> void:
	if not counting:
		return
	var m = game.m
	c.ticks += 1
	if game.state != 1:
		c.paused_ticks += 1
	else:
		var names := ["serve_ticks", "toss_ticks", "shuttle_in_flight_ticks", "point_transition_ticks", "match_ended_ticks"]
		c[names[m.phase]] += 1
	if m.phase == game.Match.Phase.RALLY:
		c.rally_starts += int(prev_phase != game.Match.Phase.RALLY)
		c.max_shots_in_rally = maxi(c.max_shots_in_rally, m.rally)
	if m.phase == game.Match.Phase.POINT:
		c.points_played += int(prev_phase != game.Match.Phase.POINT)
	prev_phase = m.phase
	for i in 2:
		var a = m.ath[i]
		var active: bool = (a.steps.burst > 0) if game.v2 else a.dive_t > 0.0
		if active and not prev_active[i]:
			c["player_activations" if i == 0 else "cpu_activations"] += 1
		prev_active[i] = active
	c.shift_ticks += int(Input.is_key_pressed(KEY_SHIFT))

func _start() -> void:
	release_all()
	game.start_play()
	await ticks(120)
	c = {"ticks": 0, "rally_starts": 0, "forced_serves": 0, "max_shots_in_rally": 0, "points_played": 0, "serve_ticks": 0, "toss_ticks": 0,
		"shuttle_in_flight_ticks": 0, "point_transition_ticks": 0, "match_ended_ticks": 0, "paused_ticks": 0,
		"player_activations": 0, "cpu_activations": 0, "shift_ticks": 0}
	prev_phase = game.m.phase
	prev_active = [false, false]
	counting = true

func _end(name: String) -> void:
	counting = false
	release_all()
	print("WASD config=%s v2=%s suite=%s %s" % [config(), game.v2, name, JSON.stringify(c)])

## Long holds, diagonals, double taps, opposite keys, rolling overlap. 30 s.
func _pattern30() -> void:
	for n in 2:
		for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
			await _hold([k], 1.0)
		for pair in [[KEY_W, KEY_A], [KEY_W, KEY_D], [KEY_S, KEY_A], [KEY_S, KEY_D]]:
			await _hold(pair, 0.5)
		for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
			await _hold([k], 0.1)
			await ticks(12)
			await _hold([k], 0.8)
		await _hold([KEY_A, KEY_D], 0.5)
		await _hold([KEY_W, KEY_S], 0.5)
		for i in 10:
			var k: int = [KEY_W, KEY_A, KEY_S, KEY_D][i % 4]
			var nx: int = [KEY_W, KEY_A, KEY_S, KEY_D][(i + 1) % 4]
			key(k, true)
			await ticks(24)
			key(nx, true)
			await ticks(12)
			key(k, false)
			await ticks(12)
			key(nx, false)

func _hold(keys: Array, sec: float) -> void:
	for k: int in keys:
		key(k, true)
	await ticks(int(round(sec * 120.0)))
	for k: int in keys:
		key(k, false)

func _want(k: int, on: bool) -> void:
	if on != down.has(k):
		key(k, on)

## One tick of the autopilot: move under the shuttle, hit when it is in reach.
func _play_tick(t: int, hitting: Array) -> void:
	var m = game.m
	var a = m.ath[0]
	var target := Vector2(0.0, 3.8 * a.side)
	if m.phase == game.Match.Phase.RALLY and m.shuttle.z * a.side > -0.5:
		target = Vector2(m.shuttle.x - 0.22 * a.side, m.shuttle.z + 0.4 * a.side)
	var d := target - Vector2(a.pos.x, a.pos.z)
	_want(KEY_D, d.x > 0.25)
	_want(KEY_A, d.x < -0.25)
	_want(KEY_S, d.y > 0.25)
	_want(KEY_W, d.y < -0.25)
	var serve: bool = (m.phase == game.Match.Phase.SERVE and m.server == 0 and t % 60 == 0) or \
		(m.phase == game.Match.Phase.TOSS and m.server == 0 and m.vel.y < 0.0 and m.shuttle.y < 1.35)
	var rally: bool = m.phase == game.Match.Phase.RALLY and m.shuttle.z * a.side > 0.0 and m.shuttle.distance_to(a.shoulder()) < 1.8
	if hitting[0] > 0:
		hitting[0] -= 1
		if hitting[0] == 0:
			if game.v2:
				key(KEY_J, false)
			else:
				mouse(MOUSE_BUTTON_LEFT, false)
	elif (serve or rally) and t - hitting[1] > 20:
		hitting[0] = 2 if serve or game.v2 else 18
		hitting[1] = t
		if game.v2:
			key(KEY_J, true)
		else:
			mouse(MOUSE_BUTTON_LEFT, true)

func _run() -> void:
	await boot()
	sampler.on_physics = _sample
	await _start()
	await _pattern30()
	_end("serve_wait_30s")

	await _start()
	var hand_over := func() -> void:
		if game.m.server == 0 and game.m.phase == game.Match.Phase.SERVE:
			game.m.server = 1
			game.m.reset_serve()
			c.forced_serves += 1
	sampler.on_physics = func(): hand_over.call(); _sample()
	await _pattern30()
	_end("cpu_serves_30s")
	sampler.on_physics = _sample

	game.points = 21
	await _start()
	var hitting := [0, -100]
	for t in 120 * 60:
		_play_tick(t, hitting)
		await physics_frame
	mouse(MOUSE_BUTTON_LEFT, false)
	_end("rally_play_60s")
	quit()
