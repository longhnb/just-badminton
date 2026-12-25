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
		"front": forward, "height": rel.y, "point": p, "low": low, "radius": radius,
		"side_off": side - (0.17 if style == "FH" else -0.07), "balance": m.balance, "move": m.velocity, "dive": diving, "hand_sign": hand}

## Below this height above the feet a stroke is taken lower than it likes: [starts at, m over which it is full].
const LOW := {"drop": [1.6, 1.0], "net": [1.0, 0.7], "block": [0.9, 0.6], "push": [1.2, 0.5], "drive": [1.1, 0.5], "lift": [0.4, 0.35]}

## How far this contact is from the one stroke `kind` likes, each cause on its own axis, 0 = fine, 1 = at its
## worst. Reaching is sideways, behind and ahead: a normal high contact straight above the shoulder is none.
static func strain(s: Dictionary, kind: String) -> Dictionary:
	var out := {"behind": 0.0, "ahead": 0.0, "lateral": 0.0, "low": 0.0, "balance": 0.0, "back": 0.0,
		"forward": 0.0, "across": 0.0, "rush": float(s.get("rush", 0.0)), "dive": 0.0}
	if s.dive:           # stretched flat on purpose: that is one fault, not five
		out.dive = 1.0
		return out
	var overhead: bool = s.high
	out.behind = clampf((0.16 - s.front) / 0.35, 0.0, 1.0)
	# a clear has to be met nearly over the head: far out in front starts sooner for it than for anything else
	out.ahead = clampf((s.front - (0.55 if kind == "clear" else 0.70 if overhead else 0.85)) / 0.35, 0.0, 1.0)
	out.lateral = clampf((absf(s.side_off) - (0.45 if overhead else 0.70)) / 0.45, 0.0, 1.0)
	if LOW.has(kind):
		out.low = clampf((LOW[kind][0] - s.height) / LOW[kind][1], 0.0, 1.0)
	out.balance = clampf((0.97 - s.balance) / 0.27, 0.0, 1.0)
	var move: Vector3 = s.move
	out.back = clampf((move.z - 1.0) / (R.RUN_BACK - 1.0), 0.0, 1.0)
	out.forward = clampf((-move.z - 2.0) / (R.RUN_FWD - 2.0), 0.0, 1.0)
	out.across = signf(move.x) * clampf((absf(move.x) - 1.0) / (R.RUN_FWD - 1.0), 0.0, 1.0)
	return out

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
			return "half" if modifier else "jump_smash"
		return "clear" if s.high and not fast else "lift"
	if p.y < 1.05:
		return "block" if fast else "lift"
	if close:
		return "push"
	if s.high and s.front >= 0 and not fast and s.hand != "BH":
		return "half" if modifier else ("jump_smash" if s.air else "smash")
	return "drive"

## Landing depth beyond the net, regulation metres [short end, deep end]; K is applied by depth_m() only.
const DEPTH := {
	"high_serve": [6.02, 6.02], "short_serve": [2.24, 2.24], "flick": [5.65, 5.65],
	"clear": [5.7, 6.5], "lift": [5.3, 6.5], "drive": [4.0, 6.2], "push": [2.5, 4.5],
	"drop": [0.8, 1.8], "net": [0.2, 0.8], "block": [0.6, 2.2],
	"smash": [2.0, 5.3], "jump_smash": [1.5, 4.8], "half": [2.5, 5.5], "kill": [0.5, 3.6],
}
## The rally stroke a balanced player means to play, regulation metres: [depth it is meant to land at,
## the end of its own range it may move towards when this contact cannot clear the tape there]. No q.
const NOMINAL := {
	"clear": [6.5, 5.7], "lift": [6.5, 5.3], "drive": [6.2, 6.2], "push": [4.5, 4.5],
	"drop": [1.3, 1.8], "net": [0.5, 0.8], "block": [1.4, 2.2],
}
## Smashes and the kill are struck at a pace (m/s at launch) along the steepest line that clears the tape,
## and the flight says where that lands. From so far back that it would pass DEPTH's deep end, the pace eases off.
const PACE := {"smash": 28.0, "jump_smash": 32.0, "half": 20.0, "kill": 16.0}
const RING_DEPTH := 3.35                                # the aim ring: mid court, regulation metres

static func depth_m(regulation: float) -> float:
	return regulation * K

## Sideways edges (hitter-local x, left then right) of the diagonal service box.
## `service_side` +1 / -1 is the court the server stands in.
static func serve_box(service_side: int) -> Vector2:
	var far := Court.HALF_W - 0.10
	return Vector2(-far, -0.23) if service_side > 0 else Vector2(0.23, far)

## Where a stroke is aimed, hitter-local. The stroke AND the ring use these, so they cannot disagree.
static func rally_target(aim: float, depth: float) -> Vector3:
	return Vector3(clampf(aim, -1.0, 1.0) * (Court.HALF_W - 0.10), 0.0, -depth)

static func serve_target(kind: String, aim: float, service_side: int) -> Vector3:
	var box := serve_box(service_side)
	var x := lerpf(box.x, box.y, (clampf(aim, -1.0, 1.0) + 1.0) * 0.5)
	return Vector3(x, 0.0, -depth_m(DEPTH[kind][0]))

## The shot this contact is meant to make, before anything about the body: stroke, contact point and aim.
## The meant depth if it clears from here, else the nearest depth that does.
static func nominal(kind: String, p: Vector3, aim: float) -> Dictionary:
	if PACE.has(kind):
		return Solver.strike(p, rally_target(aim, 1.0).x, PACE[kind], depth_m(DEPTH[kind][1]), kind)
	var meant := depth_m(NOMINAL[kind][0])
	var target := rally_target(aim, meant)
	var result := Solver.solve(p, target, kind)
	var easy := depth_m(NOMINAL[kind][1])
	if not result.get("clean", false) and easy != meant:
		var no := meant
		var depth := easy
		if Solver.can_clear(p, rally_target(aim, depth), kind):
			for i in 5:
				var mid := (no + depth) * 0.5
				if Solver.can_clear(p, rally_target(aim, mid), kind):
					depth = mid
				else:
					no = mid
		target = rally_target(aim, depth)
		result = Solver.solve(p, target, kind)
	result["target"] = target
	return result

## Execution error, per group of strokes. At full strain: [pace gained (+) or lost (-) as a share,
## pitch in degrees: + face open (up), - closed (down), yaw in degrees].
const GROUP := {"drop": "touch", "net": "touch", "block": "touch",
	"smash": "power", "jump_smash": "power", "half": "power", "kill": "power",
	"drive": "flat", "push": "flat", "clear": "lob", "lift": "lob"}
const FAULT := {
	# soft strokes leave with little pace and cross close to the tape, so the hand decides: scooped from behind,
	# low down or jabbed it floats; carried in it runs long; stretched or backing off it has no legs;
	# reaching past it or off balance it dies in the net.
	"touch": {"behind": [0.08, 6.0, 0.0], "ahead": [-0.09, -3.0, 0.0], "lateral": [-0.07, 0.0, 3.0], "low": [0.08, 4.0, 0.0],
		"balance": [-0.10, -3.0, 0.0], "back": [-0.08, 0.0, 0.0], "forward": [0.15, 0.0, 0.0], "across": [0.0, 0.0, 3.0],
		"rush": [0.12, 2.0, 0.0], "dive": [0.08, 3.0, 0.0]},
	"power": {"behind": [-0.15, -5.0, 0.0], "ahead": [-0.10, -4.0, 0.0], "lateral": [-0.15, 0.0, 4.0], "low": [0.0, 0.0, 0.0],
		"balance": [-0.12, -3.0, 0.0], "back": [-0.15, 0.0, 0.0], "forward": [0.05, 0.0, 0.0], "across": [0.0, 0.0, 4.0],
		"rush": [-0.10, -3.0, 0.0], "dive": [-0.25, 6.0, 0.0]},
	"flat": {"behind": [-0.12, -4.0, 0.0], "ahead": [-0.08, -3.0, 0.0], "lateral": [-0.15, 0.0, 4.0], "low": [-0.08, -3.0, 0.0],
		"balance": [-0.12, -3.0, 0.0], "back": [-0.12, 0.0, 0.0], "forward": [0.08, 0.0, 0.0], "across": [0.0, 0.0, 4.0],
		"rush": [-0.10, -2.0, 0.0], "dive": [-0.25, 6.0, 0.0]},
	# clear and lift already aim a hand's width inside the back line. Running in adds nothing to them; met too far
	# out in front they leave flat and a little strong, and can carry over.
	"lob": {"behind": [-0.18, -4.0, 0.0], "ahead": [0.03, -5.0, 0.0], "lateral": [-0.18, 0.0, 4.0], "low": [-0.10, -2.0, 0.0],
		"balance": [-0.15, -3.0, 0.0], "back": [-0.18, 0.0, 0.0], "forward": [0.0, 0.0, 0.0], "across": [0.0, 0.0, 4.0],
		"rush": [-0.10, -2.0, 0.0], "dive": [-0.30, 8.0, 0.0]},
}

## The largest (either way) of these causes: one thing is charged once.
static func _worst(f: Dictionary, table: Dictionary, names: Array, column: int) -> float:
	var out := 0.0
	for n: String in names:
		var value: float = f[n] * table[n][column]
		if absf(value) > absf(out):
			out = value
	return out

## Move the meant launch vector by what the body was doing: pace, pitch and yaw, then only Flight acts.
## Pace is charged once for the body (balance / backing off / dive), once for the reach (behind / ahead /
## sideways / too low) and once for timing; pitch and yaw take their single largest cause.
static func execute(result: Dictionary, s: Dictionary, kind: String, fast: bool) -> void:
	if not GROUP.has(kind):
		return
	var group: String = GROUP[kind]
	var table: Dictionary = FAULT[group]
	var f := strain(s, kind)
	var timing: float = f.rush * table.rush[0]
	if group == "lob" and kind == "lift" and fast:
		timing = -timing          # caught late on a fast shuttle: its pace is pushed back, long
	var mult := (1.0 + _worst(f, table, ["balance", "back", "dive"], 0)) * (1.0 + _worst(f, table, ["behind", "ahead", "lateral", "low"], 0))
	mult *= (1.0 + timing) * (1.0 + f.forward * table.forward[0])
	var pitch := 0.0
	for n: String in ["behind", "ahead", "low", "balance", "rush", "dive"]:
		var value: float = f[n] * table[n][1]
		if s.high and group != "touch" and n in ["behind", "rush"]:     # a full swing caught late overhead: face open
			value = -value
		if absf(value) > absf(pitch):
			pitch = value
	var across: float = f.across * table.across[2]
	var toward: float = f.lateral * table.lateral[2] * signf(s.side_off) * (-1.0 if s.hand_sign < 0 else 1.0)
	var yaw := across if absf(across) >= absf(toward) else toward
	var v: Vector3 = result.v
	var flat := Vector2(v.x, v.z).length()
	var speed := v.length() * mult
	if kind == "clear" and s.hand == "BH" and s.point.z >= 0.6 * Court.HALF_L:
		speed = minf(speed, 0.93 * v.length())       # a backhand has less to give from the back
	speed = minf(speed, float(Solver.PROFILE[kind][2]))
	var elevation := clampf(atan2(v.y, flat) + deg_to_rad(pitch), deg_to_rad(-80.0), deg_to_rad(80.0))
	var heading := atan2(v.x, -v.z) + deg_to_rad(yaw)
	var out := Vector3(sin(heading) * cos(elevation), sin(elevation), -cos(heading) * cos(elevation)) * speed
	if not out.is_equal_approx(v):
		result.v = out

static func launch(s: Dictionary, cmd: String, mod: bool, aim: float, fast: bool, service_side := 0) -> Dictionary:
	var serving := service_side != 0
	var p: Vector3 = s.point
	var kind := choose(cmd, mod, s, fast, serving)
	var target := Vector3.ZERO
	var result := {}
	if serving:
		target = serve_target(kind, aim, service_side)
		result = Solver.solve(p, target, kind)
	else:      # the stroke never changes to clear the net: only its depth moves, then the net decides
		result = nominal(kind, p, aim)
		if result.ok:
			target = result.target
			execute(result, s, kind, fast)
	if not result.ok:
		return {"ok": false, "reason": result.reason, "wanted": kind}
	result.merge({"kind": kind, "wanted": kind, "pose": s, "target": target, "aim": aim}, true)
	return result
