extends "res://tests/audit/common.gd"
## Planted-foot slip of the real CharView.
##   godot --headless --path . --script tests/audit/anim.gd -- --part=constant
##   godot --headless --fixed-fps 120 --path . --script tests/audit/anim.gd -- --part=match --fps=120 [--v2]
## A foot is "planted" while its shoe is on the floor; speeds are between two consecutive planted samples.
##   signed     mean world speed along the travel direction / body speed (the old planted_foot_ratio)
##   abs_ratio  mean horizontal speed / body speed (nothing cancels out)
##   abs, rms, p95, max   horizontal planted-foot speed in m/s
##   stance     furthest a shoe got from its own touchdown point during one stance, metres
##   lateral    speed across the travel direction, m/s
## "constant" drives a CharView with a constant-velocity Athlete. "match" drives main.tscn with real key
## events; the match is parked in the POINT phase (with the timer held) so the player has the whole half court.

const FLOOR := 0.0651

var rec := {}
var last := [null, null]      # previous planted position per foot
var touch := [null, null]
var far := [0.0, 0.0]
var heading := Vector3.FORWARD

func _initialize() -> void:
	_run()

func _new_record() -> void:
	rec = {"v": [], "lat": [], "signed": [], "ratio": [], "stance": [], "frames": 0, "clamped": 0}
	last = [null, null]
	touch = [null, null]
	far = [0.0, 0.0]

## One sample of both shoes. `vel` is the body velocity, `dt` the time since the previous sample.
func _observe(view: Node3D, vel: Vector3, dt: float) -> void:
	rec.frames += 1
	var flat := Vector3(vel.x, 0.0, vel.z)
	var speed := flat.length()
	if speed > 0.05:
		heading = flat / speed
	for f in 2:
		var shoe: Node3D = view.shoes[f]
		if shoe.position.y > FLOOR:
			_end_stance(f)
			continue
		var p: Vector3 = shoe.global_position
		p.y = 0.0
		if last[f] == null:
			touch[f] = p
			far[f] = 0.0
		else:
			var v: Vector3 = (p - last[f]) / dt
			rec.v.append(v.length())
			rec.lat.append(absf(v.dot(heading.cross(Vector3.UP))))
			if speed > 0.5:
				rec.signed.append(v.dot(heading) / speed)
				rec.ratio.append(v.length() / speed)
			far[f] = maxf(far[f], p.distance_to(touch[f]))
		last[f] = p

func _end_stance(f: int) -> void:
	if last[f] != null:
		rec.stance.append(far[f])
	last[f] = null

func _mean(a: Array) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxi(a.size(), 1)

func _report(part: String, name: String) -> void:
	_end_stance(0)
	_end_stance(1)
	var v: Array = rec.v.duplicate()
	v.sort()
	var sq := 0.0
	for x: float in v:
		sq += x * x
	var n := v.size()
	var stance: Array = rec.stance
	print("ANIM part=%s %s contact_samples=%d signed=%.3f abs_ratio=%.3f abs=%.3f rms=%.3f p95=%.3f max=%.3f stance_max=%.3f stance_mean=%.3f stances=%d lateral_mean=%.3f lateral_max=%.3f frames=%d clamped=%d" % [
		part, name, n, _mean(rec.signed), _mean(rec.ratio), _mean(v), sqrt(sq / maxi(n, 1)), v[int(0.95 * (n - 1))] if n else 0.0,
		v[n - 1] if n else 0.0, stance.max() if stance.size() else 0.0, _mean(stance), stance.size(),
		_mean(rec.lat), rec.lat.max() if n else 0.0, rec.frames, rec.clamped])

# ------------------------------------------------------------------ constant velocity
func _constant() -> void:
	var CharView = load("res://src/char_view.gd")
	var Athlete = load("res://src/athlete.gd")
	await process_frame
	var dirs := {"W": Vector3(0, 0, -1), "S": Vector3(0, 0, 1), "A": Vector3(-1, 0, 0), "D": Vector3(1, 0, 0),
		"WD": Vector3(1, 0, -1).normalized(), "SA": Vector3(-1, 0, 1).normalized()}
	for cfg in [["V1_walk", 3.7, 3.7], ["V1_sprint", 5.9, 5.9], ["V2_run", 5.8, 4.55]]:
		for k: String in dirs:
			var view = CharView.new()
			root.add_child(view)
			view.setup({"skin": "f2c9a0", "hair": "8a4a22", "hair_style": "short", "jersey": "5cc8f2", "trim": "151a24",
				"shorts": "15171d", "shoes": "ffffff", "socks": "15171d", "pad": "15171d", "pad_on": true, "number": "12", "racket": "ff5a3c"})
			await process_frame
			var speed: float = cfg[2] if k.begins_with("S") else cfg[1]
			var a = Athlete.new(1.0)
			a.vel = dirs[k] * speed
			var dt := 1.0 / 240.0
			_new_record()
			for i in 960:
				a.pos += a.vel * dt
				a.stride += speed * dt * 2.4
				view.update(a, Vector3(0, 2, -5), dt)
				if i > 480:
					_observe(view, a.vel, dt)
			_report("constant", "cfg=%s key=%s speed=%.2f" % [cfg[0], k, speed])
			view.queue_free()

# ------------------------------------------------------------------ the actual match
var recording := false
var frame_dt := 1.0 / 120.0

func _on_frame() -> void:
	if not recording:
		return
	var a = game.m.ath[0]
	_observe(game.chars[0], a.vel, frame_dt)
	var b: Rect2 = game.m.bounds_for(0)
	var z: float = a.pos.z * a.side
	if a.pos.x <= b.position.x + 0.001 or a.pos.x >= b.end.x - 0.001 or z <= b.position.y + 0.001 or z >= b.end.y - 0.001:
		rec.clamped += 1

## `steps` is a list of [keys held, seconds]; 0.4 s with nothing held is appended.
func _locomotion(name: String, steps: Array, sprint := false) -> void:
	game.start_play()
	await ticks(30)
	game.m.phase = game.Match.Phase.POINT
	game.m.timer = 1e9
	var a = game.m.ath[0]
	a.pos = Vector3(0.0, 0.0, 3.6 * a.side)
	a.vel = Vector3.ZERO
	await ticks(60)
	_new_record()
	recording = true
	if sprint:
		key(KEY_SHIFT, true)
	for st: Array in steps + [[[], 0.4]]:
		var keys: Array = st[0]
		for code: int in down.keys():
			if code != KEY_SHIFT and not code in keys:
				key(code, false)
		for code: int in keys:
			if not down.has(code):
				key(code, true)
		await ticks(int(round(st[1] * 120.0)))
	recording = false
	release_all()
	_report("match", "v2=%s fps=%s case=%s" % [game.v2, arg("fps", "?"), name])

func _match() -> void:
	sampler.on_frame = _on_frame
	frame_dt = 1.0 / float(arg("fps", "120"))
	var circle := []
	for lap in 2:
		for keys in [[KEY_W], [KEY_W, KEY_D], [KEY_D], [KEY_S, KEY_D], [KEY_S], [KEY_S, KEY_A], [KEY_A], [KEY_W, KEY_A]]:
			circle.append([keys, 0.2])
	var cases := {
		"start": [[[KEY_D], 0.25]],
		"run": [[[KEY_D], 0.55]],
		"stop": [[[KEY_W], 0.5], [[], 0.3]],
		"reversal": [[[KEY_D], 0.4], [[KEY_A], 0.4], [[KEY_D], 0.4], [[KEY_A], 0.4]],
		"diagonals": [[[KEY_W, KEY_D], 0.35], [[KEY_S, KEY_A], 0.35], [[KEY_W, KEY_A], 0.35], [[KEY_S, KEY_D], 0.35]],
		"circle": circle,
	}
	for name: String in cases:
		await _locomotion(name, cases[name])
	if not game.v2:                       # in V2 Shift is a lunge, not a sprint
		await _locomotion("sprint_reversal", [[[KEY_D], 0.3], [[KEY_A], 0.3], [[KEY_D], 0.3], [[KEY_A], 0.3]], true)

func _run() -> void:
	if arg("part", "constant") == "constant":
		await _constant()
	else:
		await boot()
		await _match()
	quit()
