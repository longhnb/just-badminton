extends RefCounted
## shot solver. Same semi-implicit step as the live match (Flight.advance), so planning == flight.
const R = preload("res://src/rig.gd")
const Flight = preload("res://src/flight.gd")
const Court = preload("res://src/court.gd")
const H := Flight.DT
const TAPE := Court.NET_H
const CORK := 0.013

static func advance(v: Vector3) -> Vector3:
	return Flight.advance(v)

## First floor / net event on the segment a->b (hitter-local or world: only z sign and |x| matter).
static func segment(a: Vector3, b: Vector3) -> Dictionary:
	var floor_t := 2.0
	var tape_t := 2.0
	if b.y <= 0 and b.y < a.y:
		floor_t = clampf(a.y / (a.y - b.y), 0, 1)
	if a.z * b.z <= 0 and a.z != b.z and a.z != 0:
		var t := a.z / (a.z - b.z)
		var q := a.lerp(b, t)
		if absf(q.x) <= Court.POST_X + CORK and q.y <= TAPE + CORK:
			tape_t = t
	if tape_t <= floor_t and tape_t <= 1:
		return {"type": "net", "point": a.lerp(b, tape_t)}
	if floor_t <= 1:
		return {"type": "floor", "point": a.lerp(b, floor_t)}
	return {}

static var _tape_y := 0.0      # height of the last shot flown where it crossed plane `n`, -1 if it never did
static var _speed := 0.0       # horizontal speed found by the last _clears()
static var _reached := false   # whether the last _clears() reached distance `d` at max speed

## 2-D projection of the same integrator; stop exactly on plane d. Returns height there (or -1).
## On the way it notes in _tape_y the height at the nearer plane n: one flight answers both.
static func plane(h: float, u: float, slope: float, d: float, n := -1.0) -> float:
	var x := 0.0
	var w := u * slope
	var before_tape := n >= 0.0
	_tape_y = -1.0
	for step in 520:
		var k := 1.0 - Flight.DRAG * sqrt(u * u + w * w) * H
		u *= k
		w = w * k - Flight.G * H
		if before_tape and x + u * H >= n:
			before_tape = false
			_tape_y = h + w * (n - x) / u
		if x + u * H >= d:
			return h + w * (d - x) / u
		h += w * H
		x += u * H
		if h < 0:
			break
	return -1.0

# [initial rise budget (m), extra clearance over the tape, speed cap m/s]
const PROFILE := {
	"high_serve": [8.5, 1.0, 40.0], "short_serve": [1.0, 0.08, 13.0], "flick": [4.5, 0.35, 31.0],
	"clear": [11.5, 1.0, 61.0], "lift": [10.8, 0.14, 48.0], "drop": [2.4, 0.25, 25.0],
	"net": [1.2, 0.18, 11.0], "block": [1.45, 0.25, 18.0], "push": [1.5, 0.14, 18.0],
	"drive": [1.65, 0.08, 39.0], "kill": [0.28, 0.035, 33.0], "smash": [0.88, 0.10, 67.0],
	"half": [1.80, 0.13, 43.0], "jump_smash": [0.79, 0.10, 78.0],
}
const STEP := 0.32
const LOFT := 3.5
const LOFT_HIGH := 7.36
const HIGH_KINDS := ["clear", "lift", "high_serve", "short_serve", "flick"]
const REACH_SLOPE := 0.9

## At one launch angle a faster shot crosses the tape higher. So the angle is settled as soon as
## the fastest shot, or any shot that still arrives, is below `margin` there.
static func _clears(h: float, slope: float, d: float, n: float, cap: float, margin: float) -> bool:
	var high := cap / sqrt(1.0 + slope * slope)
	_reached = plane(h, high, slope, d, n) >= 0.0
	if not _reached or _tape_y < margin:
		return false
	var low := 0.0
	var best_y := _tape_y
	for j in 17:
		var u := (low + high) * 0.5
		if plane(h, u, slope, d, n) < 0.0:
			low = u
		else:
			high = u
			best_y = _tape_y
			if best_y < margin:
				return false
	_speed = high
	_tape_y = best_y
	return best_y >= margin

## Keep the launch angle, find the speed that reaches `target` ignoring the net. The stroke's speed cap
## still holds: out of reach, the angle rises to REACH_SLOPE and then the shot falls short.
static func refly(p: Vector3, target: Vector3, slope: float, cap: float) -> Dictionary:
	var ray := Vector3(target.x - p.x, 0.0, target.z - p.z)
	var d := maxf(ray.length(), 0.05)
	var dir := ray / d if ray.length() > 1e-6 else Vector3(0.0, 0.0, -1.0)
	var n := d * p.z / (p.z - target.z) if p.z > 0.0 and target.z < 0.0 else -1.0
	while plane(p.y, cap / sqrt(1.0 + slope * slope), slope, d, n) < 0.0 and slope < REACH_SLOPE:
		slope += 0.1
	if not _clears(p.y, slope, d, n, cap, -INF):
		_speed = cap / sqrt(1.0 + slope * slope)
		plane(p.y, _speed, slope, d, n)
	return {"ok": true, "v": dir * _speed + Vector3.UP * slope * _speed, "slope": slope, "net_y": _tape_y}

## Would solve() come out clean? Only the loftiest angle the stroke allows is tried: solve() itself gives up
## when that one arrives and still does not clear. Cheap enough to search depths with.
static func can_clear(p: Vector3, target: Vector3, kind: String) -> bool:
	if p.z <= 0 or target.z >= 0 or not PROFILE.has(kind) or p.y <= 0:
		return false
	var d := Vector3(target.x - p.x, 0, target.z - p.z).length()
	var n := d * p.z / (p.z - target.z)
	var spec: Array = PROFILE[kind]
	var margin := TAPE + CORK + float(spec[1])
	var rise := float(spec[0])
	var slope := maxf((rise - p.y) / d, (margin - p.y) / n)
	var top := 0.0 if kind in ["smash", "jump_smash", "half", "kill"] else maxf(slope, (rise - p.y) / d) + (LOFT_HIGH if kind in HIGH_KINDS else LOFT) / d
	# Height at the tape only rises with speed at a fixed angle, so a short speed that clears settles it.
	var high := float(spec[2]) / sqrt(1.0 + top * top)
	if plane(p.y, high, top, d, n) < 0.0:
		return bool(solve(p, target, kind).clean)
	if _tape_y < margin:
		return false
	var low := 0.0
	for j in 17:
		var u := (low + high) * 0.5
		if plane(p.y, u, top, d, n) < 0.0:
			low = u
			if _tape_y >= margin:
				return true
		else:
			high = u
			if _tape_y < margin:
				return false
	return true

## Horizontal distance covered when the shuttle reaches the floor, same integrator as plane().
static func _range(h: float, u: float, slope: float) -> float:
	var x := 0.0
	var w := u * slope
	for step in 720:
		var k := 1.0 - Flight.DRAG * sqrt(u * u + w * w) * H
		u *= k
		w = w * k - Flight.G * H
		var next_h := h + w * H
		if next_h <= 0.0:
			return x + u * H * h / (h - next_h)
		h = next_h
		x += u * H
	return x

## Struck at `pace`: the steepest line that still clears the tape by `margin`, turned so that it comes down
## at sideways `x`. The depth is whatever that flight gives.
## The heading moves both the tape distance and the carry, so it is closed on by secant: on a sharp cross-court
## from close to the net, simply re-aiming by the last carry swings from side to side and never settles.
static func _steepest(p: Vector3, x: float, pace: float, margin: float) -> Dictionary:
	var heading := Vector2(x - p.x, -4.0 - p.z).normalized().x      # sideways share of the flat direction
	var dir := Vector2.ZERO                                          # (x, z)
	var slope := 0.0
	var u := 0.0
	var reach := 0.0
	var was := 0.0
	var was_miss := 0.0
	for i in 8:
		dir = Vector2(heading, -sqrt(1.0 - heading * heading))
		var n := p.z / -dir.y
		var low := -1.6
		var high := 0.7
		for j in 14:
			var mid := (low + high) * 0.5
			if plane(p.y, pace / sqrt(1.0 + mid * mid), mid, n) >= margin:
				high = mid
			else:
				low = mid
		slope = high
		u = pace / sqrt(1.0 + slope * slope)
		reach = _range(p.y, u, slope)
		var miss := p.x + dir.x * reach - x
		var aimed := clampf((x - p.x) / reach, -0.95, 0.95)       # the heading that puts this carry on the line
		if absf(miss) < 0.005 or is_equal_approx(aimed, heading) or (i > 0 and is_equal_approx(miss, was_miss)):
			dir = Vector2(aimed, -sqrt(1.0 - aimed * aimed))      # carry does not depend on heading: land it exactly
			break
		var next := aimed if i == 0 else clampf(heading - miss * (heading - was) / (miss - was_miss), -0.95, 0.95)
		was = heading
		was_miss = miss
		heading = next
	var net_y := plane(p.y, u, slope, p.z / -dir.y)
	var landing := Vector3(p.x + dir.x * reach, 0.0, p.z + dir.y * reach)
	return {"ok": true, "clean": net_y >= margin, "v": Vector3(dir.x * u, slope * u, dir.y * u), "slope": slope,
		"net_y": net_y, "target": landing, "pace": pace}

static func strike(p: Vector3, x: float, pace: float, deepest: float, kind: String) -> Dictionary:
	if p.z <= 0 or p.y <= 0 or not PROFILE.has(kind):
		return {"ok": false, "reason": "geometry"}
	var margin := TAPE + CORK + float(PROFILE[kind][1])
	var shot := _steepest(p, x, pace, margin)
	if -shot.target.z <= deepest:
		return shot
	var low := 8.0
	var high := pace
	var inside := {}
	for i in 6:
		var mid := (low + high) * 0.5
		var tried := _steepest(p, x, mid, margin)
		if -tried.target.z > deepest:
			high = mid
		else:
			low = mid
			inside = tried
	return inside if not inside.is_empty() else _steepest(p, x, low, margin)

static func solve(p: Vector3, target: Vector3, kind: String) -> Dictionary:
	if p.z <= 0 or target.z >= 0 or not PROFILE.has(kind) or p.y <= 0:
		return {"ok": false, "reason": "geometry"}
	var ray := Vector3(target.x - p.x, 0, target.z - p.z)
	var d := ray.length()
	var dir := ray / d
	var n := d * p.z / (p.z - target.z)
	var spec: Array = PROFILE[kind]
	var attack := kind in ["smash", "jump_smash", "half", "kill"]
	var margin := TAPE + CORK + float(spec[1])
	var rise := float(spec[0])
	var slope := maxf((rise - p.y) / d, (margin - p.y) / n)
	var cap := float(spec[2])
	var top := 0.0 if attack else maxf(slope, (rise - p.y) / d) + (LOFT_HIGH if kind in HIGH_KINDS else LOFT) / d
	slope = top if kind == "half" else minf(slope, top)
	var first := true
	while slope <= top:
		if _clears(p.y, slope, d, n, cap, margin):
			return {"ok": true, "clean": true, "v": dir * _speed + Vector3.UP * slope * _speed, "slope": slope, "net_y": _tape_y}
		if slope == top or (first and not _clears(p.y, top, d, n, cap, margin) and _reached):
			break
		first = false
		slope = minf(top, slope + STEP / d)
	var out := refly(p, target, top, cap)
	out["clean"] = false
	return out
