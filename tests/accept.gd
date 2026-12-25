extends SceneTree
## acceptance on the isolated decision layer (no Match, no view):
##   1. footwork: 3 m start, walk misses, a dive saves, 5.5 m still misses
##   2. block:    jump smash defence, press at every tick 0..60
##   3. grid:     every intent x position resolves to a flight; a clean contact lands where it was meant
## godot --headless --path . --script tests/accept.gd
const R = preload("res://src/rig.gd")
const Solver = preload("res://src/solver.gd")
const Stroke = preload("res://src/stroke.gd")
const Steps = preload("res://src/steps.gd")
const Win = preload("res://src/hit_window.gd")
const Court = preload("res://src/court.gd")
const K := R.K
var fails := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func pickup(save: bool, step: float) -> Dictionary:
	var m := Steps.new()
	m.feet.z = step
	var w := Win.new()
	w.incoming(1, false)
	w.press(0, 1, "soft")
	var p := Vector3(0.18, 1.01, 0.75)
	var v := Vector3(0, -4, 1.1)
	for i in 25:
		m.tick(Vector2.UP, false, save and i == 0)
		var e := w.tick(i, 1, m, Vector2.UP, p, v, 0.0)
		if e.state == "hit":
			return {"tick": i, "feet": m.feet, "impact": p, "kind": e.kind}
		v = Solver.advance(v)
		var next := p + v * Solver.H
		if Solver.segment(p, next):
			break
		p = next
	return {}

func defend(at: int, lateral: float, cmd: String) -> Dictionary:
	var start := Vector3(0, 2.88, 4.0 * K)
	var shot := Solver.solve(start, Vector3(0, 0, -4.5 * K), "jump_smash")
	var p := Vector3(-start.x, start.y, -start.z)
	var v := Vector3(-shot.v.x, shot.v.y, -shot.v.z)
	var m := Steps.new()
	m.feet = Vector3(lateral, 0, 3.45 * K)
	m.opponent_contact()
	var w := Win.new()
	w.incoming(11, true)
	for i in 100:
		m.tick(Vector2.ZERO)
		if i == at:
			w.press(i, 11, cmd)
		var e := w.tick(i, 11, m, Vector2.ZERO, p, v, 0.0)
		if e.state == "hit":
			e["tick"] = i
			return e
		v = Solver.advance(v)
		var next := p + v * Solver.H
		if Solver.segment(p, next):
			break
		p = next
	return {}

func run_checks() -> void:
	print("--- 1. footwork: start distance from net, shuttle 0.75 m from the tape, 1.01 m high")
	for start in [2.6, 3.0, 3.4, 4.0, 5.5]:
		var w := pickup(false, start)
		var d := pickup(true, start)
		print("%.1f walk=%s dive=%s" % [start, "miss" if w.is_empty() else "t%d %s" % [w.tick, w.kind], "miss" if d.is_empty() else "t%d %s h=%.2f" % [d.tick, d.kind, d.impact.y]])
	check(pickup(false, 3.0).is_empty(), "3.0 m: walking cannot reach")
	check(pickup(true, 3.0).get("kind", "") == "net", "3.0 m: a dive saves with a net shot")
	check(pickup(true, 5.5).is_empty(), "5.5 m: a dive is still not magic")
	print("--- 2. block a jump smash, press tick 0..60 (hitter at z=%.1f, lands %.1f deep, receiver x=0.25 z=%.2f)" % [4.0 * K, 4.5 * K, 3.45 * K])
	var ticks := []
	var kinds := {}
	for i in 61:
		var h := defend(i, 0.25, "soft")
		if not h.is_empty():
			ticks.append(i)
			kinds[h.kind] = kinds.get(h.kind, 0) + 1
	var span := "none" if ticks.is_empty() else "%d..%d" % [ticks[0], ticks[-1]]
	print("hits=%d/61 span=%s kinds=%s" % [ticks.size(), span, kinds])
	check(ticks.size() >= 30, "block usable (%d/61)" % ticks.size())
	check(kinds.keys() == ["block"], "soft intent vs smash is always a block: %s" % str(kinds))
	check(ticks.size() > 0 and ticks[0] <= 2, "attack defence window covers the first ticks (starts %s)" % span)
	check(defend(25, 2.55 * K, "soft").is_empty(), "2.55 m wide is out of reach (no teleport)")
	check(defend(25, 0.25, "safe").get("kind", "") == "lift", "safe intent defends with a lift")
	print("--- 3. grid: every intent from every pose; a contact with nothing wrong lands on its target or hits net")
	var tested := 0
	var clean := 0
	var kinds2 := {}
	var worst := 0.0
	for depth in [1.0, 2.0, 3.5, 5.0, 6.5, 7.8]:
		for x in [-1.8, 0.0, 1.8]:
			for y in [0.25, 0.65, 1.1, 1.6, 2.0, 2.4]:
				for cmd in ["safe", "soft", "attack"]:
					for ax in [-1.0, 0.0, 1.0]:
						var m := Steps.new()
						m.feet = Vector3(x - 0.18, 0, depth + 0.0)
						var p := Vector3(x, y, depth - 0.42)
						var s := Stroke.pose(m, p, 1, true)
						if s.error != "":
							continue
						var out := Stroke.launch(s, cmd, false, ax, false)
						tested += 1
						if not out.ok:
							check(false, "grid fault %s %s %s" % [cmd, p, out.get("reason", "")])
							continue
						kinds2[out.kind] = kinds2.get(out.kind, 0) + 1
						var e := _land(p, out.v)
						if not Stroke.strain(s, out.kind).values().all(func(n): return n == 0.0):
							check(e.type in ["floor", "net"], "a faulted stroke still comes down or finds the net (%s)" % e.type)
							continue
						clean += 1
						if e.type == "floor":
							var err := Vector2(e.point.x - out.target.x, e.point.z - out.target.z).length()
							worst = maxf(worst, err)
							check(e.point.z < 0.0 and err < 0.02, "grid lands on its target (err %.4f m)" % err)
						else:
							check(e.type == "net", "grid lands on its target or hits net (%s)" % e.type)
	print("tested=%d clean=%d worst clean landing error=%.4f m kinds=%s" % [tested, clean, worst, kinds2])
	check(tested > 300 and clean > 300 and worst < 0.02, "grid accuracy (%d clean, %.4f)" % [clean, worst])

func _land(p: Vector3, v: Vector3) -> Dictionary:
	for n in 700:
		v = Solver.advance(v)
		var nx := p + v * Solver.H
		var e := Solver.segment(p, nx)
		if not e.is_empty():
			return e
		p = nx
	return {"type": "none", "point": p}

func _initialize() -> void:
	run_checks()
	print("checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)
