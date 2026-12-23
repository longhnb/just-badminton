extends RefCounted
## gameplay_v2 shot solver. Same semi-implicit step as the live match (Flight.advance), so planning == flight.
const R = preload("res://src/v2/rig.gd")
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

## 2-D projection of the same integrator; stop exactly on plane d. Returns height there (or -1).
static func plane(h: float, u: float, slope: float, d: float) -> float:
	var x := 0.0
	var w := u * slope
	for n in 520:
		var k := 1.0 - Flight.DRAG * sqrt(u * u + w * w) * H
		u *= k
		w = w * k - Flight.G * H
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
	"clear": [11.5, 1.0, 61.0], "lift": [10.8, 0.74, 48.0], "drop": [2.4, 0.14, 25.0],
	"net": [1.2, 0.075, 11.0], "block": [1.45, 0.14, 18.0], "push": [1.5, 0.14, 18.0],
	"drive": [1.65, 0.08, 39.0], "kill": [0.28, 0.035, 33.0], "smash": [0.88, 0.10, 67.0],
	"half": [1.80, 0.13, 43.0], "jump_smash": [0.79, 0.10, 78.0],
}

static func solve(p: Vector3, target: Vector3, kind: String, cut := false) -> Dictionary:
	if p.z <= 0 or target.z >= 0 or not PROFILE.has(kind) or p.y <= 0:
		return {"ok": false, "reason": "geometry"}
	var ray := Vector3(target.x - p.x, 0, target.z - p.z)
	var d := ray.length()
	var n := d * p.z / (p.z - target.z)
	var spec: Array = PROFILE[kind]
	var attack := kind in ["smash", "jump_smash", "half", "kill"]
	var margin := TAPE + CORK + float(spec[1])
	var rise := float(spec[0]) + (0.34 if cut else 0.0)
	var slope := maxf((rise - p.y) / d, (margin - p.y) / n)
	var cap := float(spec[2]) * (0.85 if cut else 1.0)
	for attempt in 24:
		if attack and slope >= 0:
			return {"ok": false, "reason": "angle"}
		var high := cap / sqrt(1.0 + slope * slope)
		if plane(p.y, high, slope, d) >= 0:
			var low := 0.0
			for j in 17:
				var u := (low + high) * 0.5
				if plane(p.y, u, slope, d) < 0:
					low = u
				else:
					high = u
			var y := plane(p.y, high, slope, n)
			if y >= margin:
				return {"ok": true, "v": ray.normalized() * high + Vector3.UP * slope * high, "net_y": y}
		slope += 0.32 / d
	return {"ok": false, "reason": "speed_or_tape"}
