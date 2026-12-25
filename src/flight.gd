extends RefCounted
## Shuttlecock flight model. One integrator is shared by the live match, the shot solver,
## the AI and the tests, so a shot always lands where the solver said.
const DT := 1.0 / 120.0
const G := 9.81
const DRAG := 0.12      # quadratic drag, m^-1 (terminal speed ~9 m/s); tuned for the 1.2x court
const NET_H := 1.55

static func advance(v: Vector3) -> Vector3:
	var sp := v.length()
	return v * (1.0 - DRAG * sp * DT) + Vector3.DOWN * (G * DT)

## Where does a shuttle launched from p with velocity v come down? Returns {pos, t, net_y}.
static func landing(p: Vector3, v: Vector3, max_t: float = 6.0) -> Dictionary:
	var net_y := 99.0
	var t := 0.0
	while t < max_t:
		var old := p
		v = advance(v)
		p += v * DT
		t += DT
		if old.z * p.z <= 0.0 and old.z != p.z and net_y == 99.0:
			net_y = lerpf(old.y, p.y, old.z / (old.z - p.z))
		if p.y <= 0.0:
			var f := old.y / (old.y - p.y)
			return {"pos": old.lerp(p, f), "t": t, "net_y": net_y}
	return {"pos": p, "t": t, "net_y": net_y}
