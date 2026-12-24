extends RefCounted
## stroke decision: contact pose -> shot kind -> target -> velocity. All hitter-local.
const R = preload("res://src/rig.gd")
const Solver = preload("res://src/solver.gd")
const Steps = preload("res://src/steps.gd")
const Court = preload("res://src/court.gd")
const K := R.K

## Can this body reach point p (hitter-local) with this footing? Fills quality inputs.
static func pose(m: Steps, p: Vector3, hand: int, prepared: bool) -> Dictionary:
	var rel := p - m.feet
	var forward := -rel.z
	var side := rel.x * hand
	var air := m.feet.y > 0.03
	var low := rel.y < 1.02 and not air
	var high := rel.y >= 1.86
	var style := "FH" if side >= -0.16 else "BH"
	if style == "BH" and high and side >= -0.63 and prepared and m.balance >= 0.79 and forward >= 0.02:
		style = "ATH"
	var dip := clampf((1.02 - rel.y) * 0.54, 0, 0.46) if low else 0.0
	var shoulder := m.feet + Vector3(hand * (0.17 if style == "FH" else -0.07), R.SHOULDER_Y - dip, 0)
	var diving := m.phase == "dive"
	if diving:       # the body is flat and stretched out: low and far along the dive
		shoulder = m.feet + Vector3(m.axis.x * R.DIVE_STRETCH, R.DIVE_SHOULDER_Y, m.axis.y * R.DIVE_STRETCH)
	var offset := p - shoulder
	var reach := offset.length()
	var lean := offset.normalized() * minf(maxf(reach - R.NATURAL_REACH, 0), R.LEAN)
	shoulder += lean
	var radius := shoulder.distance_to(p)
	var error := ""
	var passed := Vector2(rel.x, rel.z).dot(m.axis) < -0.32 if diving else forward < (-0.32 if high else -0.14)
	if m.phase == "down":
		error = "down"
	elif p.z < 0.045 or passed:
		error = "behind"
	elif rel.y < 0.065 or radius > R.REACH_MAX or radius < R.REACH_MIN:
		error = "reach"
	var q := clampf(m.balance - 0.42 * maxf(0, radius - 1.04) - 0.34 * maxf(0, 0.16 - forward) - 0.06 * absf(forward - 0.42), 0.3, 1)
	return {"hand": style, "high": high, "air": air, "q": q, "shoulder": shoulder, "error": error,
		"front": forward, "height": rel.y, "point": p, "low": low, "radius": radius}

## Intent (safe / soft / attack) + situation -> shot kind.
static func choose(cmd: String, modifier: bool, s: Dictionary, fast: bool, serve: bool) -> String:
	if serve:
		return {"safe": "high_serve", "soft": "short_serve", "attack": "flick"}[cmd]
	var p: Vector3 = s.point
	var close: bool = p.z <= R.NET_ZONE
	if cmd == "soft":
		if fast:
			return "block"
		return "net" if close else "drop"
	if cmd == "safe":
		if close and p.y > 1.84 and s.front > 0.04 and not fast:
			return "kill"
		if s.air and s.high and s.front > 0.0 and p.y > 2.30 and s.hand != "BH" and not fast:
			return "half" if modifier or s.q < 0.68 else "jump_smash"
		return "clear" if s.high and not fast else "lift"
	if p.y < 1.05:
		return "block" if fast else "lift"
	if close:
		return "push"
	if s.high and s.front >= 0 and not fast and s.hand != "BH":
		return "half" if modifier or s.q < 0.72 else ("jump_smash" if s.air else "smash")
	return "drive"

## Natural landing depth beyond the net for each stroke (regulation metres * K).
const DEPTH := {
	"high_serve": 6.02, "short_serve": 2.24, "flick": 5.65, "clear": 6.15, "lift": 5.88,
	"drop": 1.52, "net": 0.81, "block": 1.60, "push": 3.55, "drive": 5.55, "kill": 2.20,
	"smash": 4.85, "jump_smash": 4.50, "half": 4.19,
}
const ATTACK := ["smash", "jump_smash", "half", "kill"]

## Where a serve lands, hitter-local. The stroke AND the reticle use this, so they cannot disagree.
## `service_side` +1 / -1 is the court the server stands in; the serve must cross into the diagonal one.
static func serve_target(kind: String, aim: Vector2, service_side: int) -> Vector3:
	var x := clampf(aim.x, -1, 1) * (Court.HALF_W - 0.10)
	x = -service_side * clampf(-service_side * x, 0.23, Court.HALF_W - 0.10)
	var depth := float(DEPTH[kind]) * K + clampf(aim.y, -1, 1) * (0.24 if kind == "short_serve" else 0.78) * K
	depth = clampf(depth, Court.SHORT + 0.06, Court.HALF_L - 0.14)
	return Vector3(x, 0, -clampf(depth, 0.45, Court.HALF_L - 0.13))

## Q cuts only the soft strokes.
static func cuts(kind: String, mod: bool) -> bool:
	return mod and kind in ["drop", "net"]

## Where a stroke aims, hitter-local. The stroke AND the reticle use this, so they cannot disagree.
## `q` is the contact quality, `service_side` != 0 makes it a serve (see serve_target).
## Without `assist` a poor contact aimed close to a line can miss it (serves are not affected).
static func resolve_target(kind: String, aim: Vector2, q: float, hand: String, cut: bool, service_side := 0, assist := true) -> Vector3:
	var width := Court.HALF_W
	var loose := not assist and service_side == 0 and q < R.RISK_LINE_Q
	var wide := loose and absf(aim.x) > R.RISK_AIM
	var long := loose and aim.y > R.RISK_AIM and kind in ["clear", "lift", "drive"]
	var x := clampf(aim.x, -1, 1) * (width - 0.10) * (1.0 if wide else 0.68 + 0.32 * q)
	var depth := float(DEPTH[kind]) * K + clampf(aim.y, -1, 1) * (0.24 if kind in ["short_serve", "net"] else 0.78) * K
	if service_side != 0:
		var at := serve_target(kind, aim, service_side)
		x = at.x
		depth = -at.z
	elif kind in ["clear", "lift"] and not long:      # a weak contact falls short, more so on the backhand
		depth -= (1.0 - q) * 1.65 * K
		if hand == "BH":
			depth -= 0.36 * K
	if cut:
		depth *= 0.86
	depth = clampf(depth, 0.45, Court.HALF_L - 0.13)
	if long:                                          # nothing holds it inside the back line
		depth += drift(aim.y, q)
	if service_side == 0 and absf(aim.x) > 0.82:      # a poor contact drifts off a risky line
		x += signf(aim.x) * drift(absf(aim.x), q)
		if not wide:
			x = clampf(x, -(width - 0.05), width - 0.05)
	return Vector3(x, 0, -depth)

## How far (m) a contact of quality `q` carries past a line that is aimed at with `aim` in [0, 1].
static func drift(aim: float, q: float) -> float:
	return maxf(0.0, 0.83 - q) * 1.45 * smoothstep(0.82, 1.0, aim)

static func launch(s: Dictionary, cmd: String, mod: bool, aim: Vector2, fast: bool, service_side := 0, assist := true) -> Dictionary:
	var serving := service_side != 0
	var p: Vector3 = s.point
	var requested := choose(cmd, mod, s, fast, serving)
	var options := [requested]
	# without assist, a tight shot off a poor contact is flown low over the tape and not rescued by a lift
	var thin: bool = not assist and requested in ["net", "kill"] and s.q < R.RISK_NET_Q
	if requested in ATTACK:
		options.append("drive")
	if requested in ["drive", "push", "net", "block", "drop", "smash", "jump_smash", "half", "kill"] and not thin:
		options.append("lift")
	var last := "infeasible"
	for kind in options:
		var cut := cuts(kind, mod)
		var target := resolve_target(kind, aim, s.q, s.hand, cut, service_side, assist)
		var sag: float = (R.RISK_NET_Q - s.q) * R.TAPE_SAG if thin and kind == requested else 0.0
		var result := Solver.solve(p, target, kind, cut, sag)
		if kind == "lift" and not result.ok:
			var full := target
			for ratio in [0.73, 0.48, 0.30]:
				target = Vector3(lerpf(p.x, full.x, ratio), 0, full.z * ratio)
				result = Solver.solve(p, target, kind, cut)
				if result.ok:
					result["short_lift"] = true
					break
		if result.ok:
			result.merge({"kind": kind, "wanted": requested, "cut": cut, "pose": s, "target": target,
				"downgrade": last if kind != requested else ""})
			return result
		last = result.reason
	return {"ok": false, "reason": last, "wanted": requested}
