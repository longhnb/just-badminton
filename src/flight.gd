extends RefCounted
## Shuttlecock flight model + shot solvers. One integrator is shared by the live match,
## the shot solver, the AI and the tests, so a shot always lands where the solver said.
const DT := 1.0 / 120.0
const G := 9.81
const DRAG := 0.12      # quadratic drag, m^-1 (terminal speed ~9 m/s); tuned for the 1.2x court
const NET_H := 1.55
const CURVE_ACCEL := 3.6  # m/s^2 of sideways push at curve = 1

static func advance(v: Vector3, curve: float = 0.0) -> Vector3:
	var sp := v.length()
	var nv := v * (1.0 - DRAG * sp * DT) + Vector3.DOWN * (G * DT)
	if curve != 0.0:
		var h := Vector2(v.x, v.z)
		if h.length() > 0.5:
			var side := Vector3(-v.z, 0.0, v.x).normalized()
			nv += side * (curve * CURVE_ACCEL * minf(sp, 22.0) / 22.0 * DT)
	return nv

## Where does a shuttle launched from p with velocity v come down? Returns {pos, t, net_y}.
static func landing(p: Vector3, v: Vector3, curve: float = 0.0, max_t: float = 6.0) -> Dictionary:
	var net_y := 99.0
	var t := 0.0
	while t < max_t:
		var old := p
		v = advance(v, curve)
		p += v * DT
		t += DT
		if old.z * p.z <= 0.0 and old.z != p.z and net_y == 99.0:
			net_y = lerpf(old.y, p.y, old.z / (old.z - p.z))
		if p.y <= 0.0:
			var f := old.y / (old.y - p.y)
			return {"pos": old.lerp(p, f), "t": t, "net_y": net_y}
	return {"pos": p, "t": t, "net_y": net_y}

# --- scalar 2-D versions (vertical plane towards the target), used by the solvers ---
static func _range2d(h: float, speed: float, ang: float, net_d: float) -> Vector2:
	var u := speed * cos(ang)
	var w := speed * sin(ang)
	var x := 0.0
	var y := h
	var net_y := 99.0
	for i in 900:
		var k := DRAG * sqrt(u * u + w * w) * DT
		u *= (1.0 - k)
		w = w * (1.0 - k) - G * DT
		var nx := x + u * DT
		var ny := y + w * DT
		if net_y == 99.0 and x < net_d and nx >= net_d:
			net_y = lerpf(y, ny, (net_d - x) / maxf(nx - x, 0.0001))
		if ny <= 0.0:
			return Vector2(lerpf(x, nx, y / (y - ny)), net_y)
		x = nx
		y = ny
	return Vector2(x, net_y)

## Lob-type shot: launch angle is a design choice, solve the speed that lands on the target.
## Returns velocity (Vector3.ZERO if impossible). `capped` set when speed cap forced a short shot.
static func solve_lob(p: Vector3, target: Vector3, deg: float, vmax: float, margin: float = 0.12) -> Dictionary:
	var flat := Vector3(target.x - p.x, 0.0, target.z - p.z)
	var d := maxf(flat.length(), 0.3)
	var dir := flat / d
	var net_d := d * absf(p.z) / maxf(absf(target.z - p.z), 0.001) if p.z * target.z < 0.0 else -1.0
	var ang := deg_to_rad(deg)
	var speed := vmax
	var capped := false
	for attempt in 14:
		var lo := 2.0
		var hi := vmax
		if _range2d(p.y, hi, ang, net_d).x < d:
			speed = vmax
			capped = true
		else:
			for j in 16:
				var mid := (lo + hi) * 0.5
				if _range2d(p.y, mid, ang, net_d).x < d:
					lo = mid
				else:
					hi = mid
			speed = hi
			capped = false
		if net_d < 0.0:
			break
		var r := _range2d(p.y, speed, ang, net_d)
		if r.y >= NET_H + margin or ang > deg_to_rad(80.0):
			break
		ang += deg_to_rad(3.0)
	return {"v": dir * speed * cos(ang) + Vector3.UP * (speed * sin(ang)), "speed": speed, "capped": capped, "angle": rad_to_deg(ang)}

## Attack shot: speed is fixed (charge), solve the flattest angle that reaches the target.
## ok=false if it can't clear the net (caller may downgrade the shot).
static func solve_flat(p: Vector3, target: Vector3, speed: float, margin: float = 0.08) -> Dictionary:
	var flat := Vector3(target.x - p.x, 0.0, target.z - p.z)
	var d := maxf(flat.length(), 0.3)
	var dir := flat / d
	var net_d := d * absf(p.z) / maxf(absf(target.z - p.z), 0.001) if p.z * target.z < 0.0 else -1.0
	var lo := deg_to_rad(-80.0)
	var hi := deg_to_rad(35.0)
	# range grows monotonically with angle on the flat branch (before the 45-degree peak)
	if _range2d(p.y, speed, hi, net_d).x < d:
		return {"ok": false, "v": Vector3.ZERO, "speed": speed, "angle": 35.0}
	if _range2d(p.y, speed, lo, net_d).x > d:
		lo = deg_to_rad(-89.0)
	for j in 22:
		var mid := (lo + hi) * 0.5
		if _range2d(p.y, speed, mid, net_d).x < d:
			lo = mid
		else:
			hi = mid
	var ang := hi
	var r := _range2d(p.y, speed, ang, net_d)
	var ok := net_d < 0.0 or r.y >= NET_H + margin
	return {"ok": ok, "v": dir * speed * cos(ang) + Vector3.UP * (speed * sin(ang)), "speed": speed, "angle": rad_to_deg(ang)}
