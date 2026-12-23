extends SceneTree
## gameplay_v2 acceptance on the isolated decision layer (no Match, no view):
##   1. footwork: 3 m start, walk misses, lunge saves, 3.4 m still misses
##   2. block:    jump smash defence, press at every tick 0..60, normal and assisted
##   3. grid:     every intent x position resolves to a legal landing
## godot --headless --path . --script tests/v2/accept.gd
const R = preload("res://src/v2/rig.gd")
const Solver = preload("res://src/v2/solver.gd")
const Stroke = preload("res://src/v2/stroke.gd")
const Steps = preload("res://src/v2/steps.gd")
const Win = preload("res://src/v2/window.gd")
const Court = preload("res://src/court.gd")
const K := R.K
var fails := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func pickup(lunge: bool, step: float) -> Dictionary:
	var m := Steps.new()
	m.feet.z = step
	var w := Win.new()
	w.incoming(1, false)
	w.press(0, 1, "soft")
	var p := Vector3(0.18, 1.01, 0.75)
	var v := Vector3(0, -4, 1.1)
	for i in 25:
		m.tick(Vector2.UP, false, lunge and i == 0)
		var e := w.tick(i, 1, m, Vector2.UP, p, v, Vector2.ZERO)
		if e.state == "hit":
			return {"tick": i, "feet": m.feet, "impact": p, "kind": e.kind}
		v = Solver.advance(v)
		var next := p + v * Solver.H
		if Solver.segment(p, next):
			break
		p = next
	return {}

func defend(at: int, lateral: float, cmd: String, assist: bool) -> Dictionary:
	var start := Vector3(0, 2.88, 4.0 * K)
	var shot := Solver.solve(start, Vector3(0, 0, -4.5 * K), "jump_smash")
	var p := Vector3(-start.x, start.y, -start.z)
	var v := Vector3(-shot.v.x, shot.v.y, -shot.v.z)
	var m := Steps.new()
	m.feet = Vector3(lateral, 0, 3.45 * K)
	m.opponent_contact()
	var w := Win.new()
	w.relaxed = assist
	w.incoming(11, true)
	for i in 100:
		m.tick(Vector2.ZERO)
		if i == at:
			w.press(i, 11, cmd)
		var e := w.tick(i, 11, m, Vector2.ZERO, p, v, Vector2.ZERO)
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
	for start in [2.6, 2.8, 3.0, 3.2, 3.4]:
		var w := pickup(false, start)
		var l := pickup(true, start)
		print("%.1f walk=%s lunge=%s" % [start, "miss" if w.is_empty() else "t%d %s" % [w.tick, w.kind], "miss" if l.is_empty() else "t%d %s h=%.2f" % [l.tick, l.kind, l.impact.y]])
	check(pickup(false, 3.0).is_empty(), "3.0 m: walking cannot reach")
	check(pickup(true, 3.0).get("kind", "") == "net", "3.0 m: lunge saves with a net shot")
	check(pickup(true, 3.4).is_empty(), "3.4 m: lunge is still not magic")
	print("--- 2. block a jump smash, press tick 0..60 (hitter at z=%.1f, lands %.1f deep, receiver x=0.25 z=%.2f)" % [4.0 * K, 4.5 * K, 3.45 * K])
	for assist in [false, true]:
		var ticks := []
		var kinds := {}
		for i in 61:
			var h := defend(i, 0.25, "soft", assist)
			if not h.is_empty():
				ticks.append(i)
				kinds[h.kind] = kinds.get(h.kind, 0) + 1
		var span := "none" if ticks.is_empty() else "%d..%d" % [ticks[0], ticks[-1]]
		print("assist=%s hits=%d/61 span=%s kinds=%s" % [assist, ticks.size(), span, kinds])
		check(ticks.size() >= 30, "block usable, assist=%s (%d/61)" % [assist, ticks.size()])
		check(kinds.keys() == ["block"], "soft intent vs smash is always a block: %s" % str(kinds))
		if assist:
			check(ticks.size() > 0 and ticks[0] == 0 or ticks.size() > 0 and ticks[0] <= 2, "assist covers the first ticks (starts %s)" % span)
		else:
			check(ticks.size() > 0 and ticks[0] >= 5, "normal mode does not accept a press at tick 0")
	check(defend(25, 2.55 * K, "soft", true).is_empty(), "2.55 m wide is out of reach (no teleport)")
	check(defend(25, 0.25, "safe", true).get("kind", "") == "lift", "safe intent defends with a lift")
	print("--- 3. grid: every intent from every pose lands legally")
	var tested := 0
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
						var out := Stroke.launch(s, cmd, false, Vector2(ax, 0.0), false)
						tested += 1
						if not out.ok:
							check(false, "grid fault %s %s %s" % [cmd, p, out.get("reason", "")])
							continue
						kinds2[out.kind] = kinds2.get(out.kind, 0) + 1
						var land := _land(p, out.v)
						worst = maxf(worst, Vector2(land.x - out.target.x, land.z - out.target.z).length())
						check(land.z < 0 and out.net_y >= Court.NET_H, "grid lands over the net")
	print("tested=%d worst landing error=%.4f m kinds=%s" % [tested, worst, kinds2])
	check(tested > 300 and worst < 0.02, "grid accuracy (%.4f)" % worst)

func _land(p: Vector3, v: Vector3) -> Vector3:
	for n in 700:
		v = Solver.advance(v)
		var nx := p + v * Solver.H
		var e := Solver.segment(p, nx)
		if not e.is_empty():
			return e.point
		p = nx
	return p

func _initialize() -> void:
	run_checks()
	print("checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)
