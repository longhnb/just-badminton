extends SceneTree
## Feet must not slide: feeds the real CharView a constant-velocity Athlete and measures the foot on the floor.
##   godot --headless --path . --script tests/gait.gd
## Then it starts, stops, reverses, circles, bursts and turns on the spot. A shoe touching the floor must not
## move or swivel at all, a lifted one must not jump, and the feet must still spend time on the floor.
## planted_foot_ratio = planted-foot world speed along travel / body speed (0 = the foot stays put,
## 1 = dragged with the body). mean_slip = same, but the length of the velocity, so errors cannot cancel out.

const CharView = preload("res://src/char_view.gd")
const Athlete = preload("res://src/athlete.gd")
const LIMIT := 0.10
const TICK := 1.0 / 120.0
const SWING_MAX := 26.0                        # m/s, fastest a lifted foot may travel
const MAX_STRETCH := 0.45                      # m, furthest a shoe may get from its neutral spot
const STILL := 0.002                           # m per frame a shoe on the floor may move (float noise)
const LOOK := {"skin": "f2c9a0", "hair": "8a4a22", "hair_style": "short", "jersey": "5cc8f2", "trim": "151a24", "shorts": "15171d",
	"shoes": "ffffff", "socks": "15171d", "pad": "15171d", "pad_on": true, "number": "12", "racket": "ff5a3c"}

var failed := 0
var checks := 0

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var dirs := {"W": Vector3(0, 0, -1), "S": Vector3(0, 0, 1), "A": Vector3(-1, 0, 0), "D": Vector3(1, 0, 0),
		"WD": Vector3(1, 0, -1).normalized(), "SA": Vector3(-1, 0, 1).normalized()}
	for cfg in [["slow", 3.7, 3.7], ["fast", 5.9, 5.9], ["run", 5.8, 4.55]]:
		for side in [1.0, -1.0]:
			for k in dirs:
				var speed: float = cfg[2] if k.begins_with("S") else cfg[1]
				var r: Dictionary = await _measure(side, dirs[k], speed)
				checks += 1
				var ok: bool = r.n > 50 and absf(r.ratio) <= LIMIT and r.slip <= LIMIT
				if not ok:
					failed += 1
				print("%s %-9s side=%+.0f key=%-2s planted_foot_ratio=%.2f mean_slip=%.2f samples=%d" % ["ok  " if ok else "FAIL", cfg[0], side, k, r.ratio, r.slip, r.n])
	for side in [1.0, -1.0]:
		for fps in [60.0, 120.0, 144.0]:
			# accel 46 is Athlete's turn-around; 1e9 is an instant flip
			for cfg in [["slow", 3.7, 46.0], ["fast", 5.9, 46.0], ["run", 5.8, 46.0], ["instant", 5.8, 1e9]]:
				for k in ["W", "D", "WD"]:
					_judge(await _drive("reversal", side, dirs[k], cfg[1], cfg[2], fps), "%-9s side=%+.0f key=%-2s fps=%3.0f reversal" % [cfg[0], side, k, fps], fps)
			for scene in ["circle", "burst", "aim"]:
				_judge(await _drive(scene, side, dirs["D"], 5.8, 46.0, fps), "%-9s side=%+.0f fps=%3.0f" % [scene, side, fps], fps)
	print("gait checks=%d failed=%d" % [checks, failed])
	quit(1 if failed > 0 else 0)

func _judge(r: Dictionary, name: String, fps: float) -> void:
	var lifted_limit: float = SWING_MAX * maxf(1.0 / fps, TICK)
	var ok: bool = r.planted <= STILL and r.swivel <= 0.01 and r.lifted <= lifted_limit and r.stretch <= MAX_STRETCH \
		and r.rest <= 0.08 and r.share >= 0.25
	checks += 1
	if not ok:
		failed += 1
	if not ok:
		print("FAIL %s planted=%.3f swivel=%.3f lifted=%.3f (max %.3f) stretch=%.3f rest=%.3f floor_share=%.2f" % [name, r.planted, r.swivel, r.lifted, lifted_limit, r.stretch, r.rest, r.share])

func _view() -> Node3D:
	var view := CharView.new()
	root.add_child(view)
	view.setup(LOOK)
	return view

## Athlete moves on 120 Hz ticks, the view draws at `fps`; after 1 s of warm-up the scene plays and ends with
## 0.8 s standing. Scenes: "reversal" flips the wished direction after uneven intervals (every part of the step
## cycle gets hit), "circle" goes round eight directions, "burst" darts 1 m each way on the floor, "aim" stands
## still while the swing aim swings the body from side to side.
func _drive(scene: String, side: float, dir: Vector3, speed: float, accel: float, fps: float) -> Dictionary:
	var view := _view()
	await process_frame
	var a := Athlete.new(side)
	var out := {"planted": 0.0, "swivel": 0.0, "lifted": 0.0, "stretch": 0.0, "rest": 0.0, "share": 1.0}
	var last := [null, null]
	var floor_before := [false, false]
	var turn_before := [0.0, 0.0]
	var on_floor_frames := [0, 0]
	var frames := 0
	var dt := 1.0 / fps
	var time := 0.0
	var ticked := 0
	var flips := [0.31, 0.2, 0.17, 0.26, 0.13, 0.29, 0.23, 0.11, 0.35, 0.19]
	var stop_at := 4.0
	var end := stop_at + 0.8
	while time < end:
		time += dt
		while (ticked + 1) * TICK <= time + 1.0e-6:
			ticked += 1
			var t := ticked * TICK
			var wish := Vector3.ZERO
			if t < stop_at:
				match scene:
					"reversal":
						var at := 1.0
						var sign_ := 1.0
						for gap: float in flips:
							at += gap
							if t >= at:
								sign_ = -sign_
						wish = dir * speed * sign_
					"circle":
						wish = dir.rotated(Vector3.UP, floorf(t / 0.2) * PI / 4.0) * speed
					"burst":
						var beat := fposmod(t, 0.6)
						var way := 1.0 if int(t / 0.6) % 2 == 0 else -1.0
						wish = dir * way * (3.6 + 5.4 * (1.0 - beat / 0.16)) if beat < 0.16 else Vector3.ZERO
			if scene == "burst":
				a.vel = wish if wish != Vector3.ZERO else a.vel.move_toward(wish, accel * TICK)
			else:
				a.vel = a.vel.move_toward(wish, accel * TICK)
			if scene == "aim":
				a.swing_charging = t < stop_at
				a.aim = 4.5 if int(t / 0.5) % 2 == 0 else -4.5      # far past the lines: the widest turn the view can be asked for
			a.pos += a.vel * TICK
			if a.vel.length() > 0.5:
				a.stride += a.vel.length() * TICK * 2.4
		view.update(a, Vector3(0, 2, -5 * side), dt)
		if time > 1.0 and time < stop_at:
			frames += 1
		for f in 2:
			var shoe: Node3D = view.shoes[f]
			var on_floor: bool = shoe.position.y <= 0.0651
			var p := shoe.global_position
			p.y = 0.0
			var turn := shoe.global_rotation.y
			if time > 1.0 and last[f] != null:
				var moved: float = p.distance_to(last[f])
				if on_floor and floor_before[f]:
					out.planted = maxf(out.planted, moved)
					out.swivel = maxf(out.swivel, absf(angle_difference(turn_before[f], turn)))
				else:
					out.lifted = maxf(out.lifted, moved)
			if time > 1.0:
				var neutral := Vector2((-1.0 + 2.0 * f) * 0.15, -0.07)
				var away := Vector2(shoe.position.x, shoe.position.z).distance_to(neutral)
				out.stretch = maxf(out.stretch, away)
				if time + dt >= end:
					out.rest = maxf(out.rest, away)
				if on_floor and time < stop_at:
					on_floor_frames[f] += 1
			last[f] = p
			floor_before[f] = on_floor
			turn_before[f] = turn
	out.share = minf(on_floor_frames[0], on_floor_frames[1]) / float(frames)
	view.queue_free()
	return out

func _measure(side: float, dir: Vector3, speed: float) -> Dictionary:
	var view := CharView.new()
	root.add_child(view)
	view.setup({"skin": "f2c9a0", "hair": "8a4a22", "hair_style": "short", "jersey": "5cc8f2", "trim": "151a24", "shorts": "15171d",
		"shoes": "ffffff", "socks": "15171d", "pad": "15171d", "pad_on": true, "number": "12", "racket": "ff5a3c"})
	await process_frame
	var a := Athlete.new(side)
	a.vel = dir * speed
	var dt := 1.0 / 240.0
	var last := [null, null]
	var sum := 0.0
	var slip := 0.0
	var n := 0
	for i in 960:
		a.pos += a.vel * dt
		a.stride += speed * dt * 2.4
		view.update(a, Vector3(0, 2, -5 * side), dt)
		for f in 2:
			var shoe: Node3D = view.shoes[f]
			var on_floor: bool = shoe.position.y <= 0.0651
			if i > 480 and on_floor and last[f] != null:
				var v: Vector3 = (shoe.global_position - last[f]) / dt
				sum += v.dot(dir) / speed
				slip += v.length() / speed
				n += 1
			last[f] = shoe.global_position if on_floor else null
	view.queue_free()
	return {"ratio": sum / maxi(n, 1), "slip": slip / maxi(n, 1), "n": n}
