extends RefCounted
## Shot vocabulary: which stroke the player plays, where it goes, and how it is launched.
## Pure functions (no scene, no match state) so the human, the AI and the tests share them.
##
## How a stroke is chosen (the same inputs the human has: the mouse, how long the click is
## charged, and WASD held at contact):
##   charge  tap -> soft touch, short hold -> controlled, full -> power
##   W       attack (flatter, faster)      S  soft (drop / net / block)      A D  slice / cut
##   context shuttle height, distance to the net, whether it is a fast incoming smash,
##           which side of the body it is on (forehand / backhand / around the head)
const Court = preload("res://src/court.gd")
const Flight = preload("res://src/flight.gd")

## mode "lob": launch angle is chosen (ang at charge 0 -> charge 1), the speed is solved.
## mode "flat": speed is chosen (spd at charge 0 -> 1), the flattest clearing angle is solved.
## depth: where the shot lands beyond the net as a fraction of the half court (0 = tape, 1 = baseline).
const KINDS := {
	"serve_short": {"name": "short serve", "mode": "lob", "ang": [32.0, 32.0], "vmax": 14.0, "depth": [0.0, 1.0]},
	"serve_long": {"name": "high serve", "mode": "lob", "ang": [62.0, 48.0], "vmax": 32.0, "depth": [0.0, 1.0]},
	"smash": {"name": "smash", "mode": "flat", "spd": [22.0, 40.0], "depth": [0.35, 0.85], "q": 0.78, "fallback": "drive", "power": true},
	"half_smash": {"name": "half smash", "mode": "flat", "spd": [15.0, 24.0], "depth": [0.28, 0.7], "q": 0.85, "fallback": "drop", "power": true},
	"slice": {"name": "slice smash", "mode": "flat", "spd": [18.0, 34.0], "depth": [0.22, 0.62], "q": 0.8, "fallback": "drop", "power": true, "curve": 1.0},
	"kill": {"name": "kill", "mode": "flat", "spd": [18.0, 32.0], "depth": [0.1, 0.5], "q": 0.8, "fallback": "net", "power": true},
	"drive": {"name": "drive", "mode": "flat", "spd": [16.0, 28.0], "depth": [0.45, 0.9], "q": 0.85, "fallback": "clear"},
	"push": {"name": "push", "mode": "flat", "spd": [12.0, 19.0], "depth": [0.55, 0.95], "q": 0.88, "fallback": "lift"},
	"clear": {"name": "clear", "mode": "lob", "ang": [54.0, 36.0], "vmax": 34.0, "depth": [0.8, 0.97]},
	"lift": {"name": "lift", "mode": "lob", "ang": [60.0, 46.0], "vmax": 34.0, "depth": [0.82, 0.98]},
	"drop": {"name": "drop shot", "mode": "lob", "ang": [42.0, 24.0], "vmax": 16.0, "depth": [0.14, 0.42], "fallback": "clear"},
	"net": {"name": "net shot", "mode": "lob", "ang": [52.0, 52.0], "vmax": 9.0, "depth": [0.03, 0.13], "fallback": "drop"},
	"block": {"name": "block", "mode": "lob", "ang": [58.0, 50.0], "vmax": 13.0, "depth": [0.1, 0.4], "fallback": "lift"},
}

const FAST_INCOMING := 17.0     # m/s: a shuttle this fast and falling is an attack to defend
const HIGH := 1.85              # contact above this height can be played overhead
const NET_ZONE := 1.9 * Court.K # within this of the tape we are "at the net"

## forehand / backhand / around-the-head from where the shuttle is relative to the body.
## `rel` = shuttle - player position, `side` = +1 near end, -1 far end.
static func stroke_of(rel: Vector3, side: float) -> String:
	var lat := rel.x * side          # >0 = racket side (right-hander)
	if lat > -0.28:
		return "fore"
	return "head" if rel.y >= HIGH else "back"

## What the player plays. `fwd` = +1 when W (towards the net) is held, -1 for S; `lat` = A/D.
static func select(ctx: Dictionary) -> String:
	var c: float = ctx.c
	var fwd: float = ctx.fwd
	var lat: float = ctx.lat
	var h: float = ctx.h
	var dn: float = ctx.dn
	var airborne: bool = ctx.airborne
	if ctx.serving:
		return "serve_long" if c > 0.5 else "serve_short"
	if ctx.down:
		return "lift"
	var back: bool = ctx.stroke == "back"
	var kind := ""
	if ctx.incoming_fast and h < HIGH + 0.1:
		# defending a smash/drive
		if c >= 0.5 and fwd <= 0.0:
			kind = "lift"
		elif fwd > 0.0 and c >= 0.3:
			kind = "drive"
		else:
			kind = "block"
	elif dn < NET_ZONE and h > Court.NET_H + 0.1 and h >= 1.25:
		kind = "net" if (fwd < 0.0 or c < 0.14) else "kill"
	elif h < 1.05:
		if c < 0.14 or fwd < 0.0:
			kind = "net" if dn < 3.0 * Court.K else "lift"
		elif fwd > 0.0:
			kind = "push"
		else:
			kind = "lift"
	elif h < HIGH:
		if c < 0.14:
			kind = "net" if dn < 2.4 * Court.K else "drop"
		elif fwd < 0.0:
			kind = "drop"
		elif fwd > 0.0 or c >= 0.6:
			kind = "drive"
		else:
			kind = "clear"
	elif ctx.behind:
		# overhead but the shuttle is behind the body: a smash is impossible, defend deep or drop
		kind = "drop" if (c < 0.14 or fwd < 0.0) else "clear"
	else:
		if c < 0.14 or fwd < 0.0:
			kind = "drop"
		elif absf(lat) > 0.3 and c >= 0.45:
			kind = "slice"
		elif c >= 0.7 or (fwd > 0.0 and c >= 0.3):
			kind = "smash"
		elif c >= 0.45:
			kind = "half_smash"
		else:
			kind = "clear"
	# the backhand is a touch/placement stroke, not a power stroke
	if back:
		kind = {"smash": "half_smash", "slice": "half_smash", "kill": "push"}.get(kind, kind)
	return kind

## Display text for the shot ("backhand lift", "jump smash"...).
static func label_of(kind: String, stroke: String, airborne: bool) -> String:
	var n: String = KINDS[kind].name
	if airborne and kind in ["smash", "half_smash", "slice"]:
		n = "jump " + n
	if stroke == "back" and not kind in ["net", "block"]:
		n = "backhand " + n
	elif stroke == "head":
		n = "around-the-head " + n
	return n

## Where the shot is aimed. The cursor picks the side and how deep *within this shot's natural
## zone*; it can never produce an out-of-court or own-half target ("smart aim").
## `aim` = cursor point on the floor, `side` = hitter's end (+1 near).
static func resolve_target(kind: String, aim: Vector3, side: float) -> Vector3:
	var k: Dictionary = KINDS[kind]
	var beyond := -aim.z * side                       # metres past the net on the opponent half
	var t := clampf(inverse_lerp(0.6, Court.HALF_L - 0.4, beyond), 0.0, 1.0)
	var d: float = lerpf(k.depth[0], k.depth[1], t) * Court.HALF_L
	return Vector3(Court.clamp_in(aim.x), 0.0, -side * d)

## Legal service target: forced into the diagonal box, depth chosen by the cursor inside it.
static func resolve_serve(kind: String, aim: Vector3, side: float, diag_sign: float) -> Vector3:
	var beyond := -aim.z * side
	var x: float = diag_sign * clampf(absf(aim.x), 0.3, Court.HALF_W - Court.MARGIN)
	var lo: float = Court.SHORT + 0.2 if kind == "serve_short" else Court.HALF_L - 1.7
	var hi: float = Court.SHORT + 1.5 if kind == "serve_short" else Court.HALF_L - 0.35
	var t := clampf(inverse_lerp(Court.SHORT, Court.HALF_L - 0.4, beyond), 0.0, 1.0)
	return Vector3(x, 0.0, -side * lerpf(lo, hi, t))

## Plays `kind` from p. `in` carries: cursor, side, c, q, stroke, airborne, serving, serve_sign, rel_x, shift.
## If the shot cannot clear the net from here (a soft shot from far away, a steep smash from close
## in), the next shot down its chain is played with its own target, so the result is always legal.
## Returns {kind, v, speed, tgt}.
static func shoot(kind: String, p: Vector3, inp: Dictionary) -> Dictionary:
	var res := {}
	for _n in 5:
		var k: Dictionary = KINDS[kind]
		var side: float = inp.side
		var tgt: Vector3
		if inp.serving:
			tgt = resolve_serve(kind, inp.cursor, side, inp.serve_sign)
		else:
			tgt = resolve_target(kind, inp.cursor, side)
			# a poorly timed hit loses depth and drifts sideways; it never turns into a free point
			var bad: float = 1.0 - inp.q
			var deep: bool = k.depth[1] > 0.6
			tgt.z += side * bad * (1.6 if deep else 0.5) * Court.K
			tgt.x = clampf(tgt.x + signf(inp.rel_x) * bad * 0.7, -(Court.HALF_W - 0.12), Court.HALF_W - 0.12)
		tgt += inp.shift
		res = _launch_once(kind, k, p, tgt, inp)
		# the target the shot really flies to, without the curve compensation (the caller uses it)
		res["tgt"] = tgt - inp.shift + Vector3(0.0, 0.0, -signf(p.z) * res.get("dz", 0.0))
		if res.ok or not k.has("fallback"):
			return res
		kind = k.fallback
	return res

static func _launch_once(kind: String, k: Dictionary, p: Vector3, tgt: Vector3, inp: Dictionary) -> Dictionary:
	var pw := 1.0
	if inp.stroke == "back":
		pw = 0.86
	elif inp.stroke == "head":
		pw = 0.95
	if k.mode == "flat":
		var sp: float = lerpf(k.spd[0], k.spd[1], inp.c) * lerpf(k.q, 1.0, inp.q) * pw * _power_bonus(kind, k, inp.airborne)
		var r := Flight.solve_flat(p, tgt, sp)
		# a steep attack from close to the net cannot land short: let it land deeper instead
		var dz := 0.0
		while not r.ok and dz < 4.0:
			dz += 0.5
			var t2 := tgt + Vector3(0.0, 0.0, -signf(p.z) * dz)
			if absf(t2.z) > Court.HALF_L - Court.MARGIN * 0.5:
				break
			r = Flight.solve_flat(p, t2, sp)
		return {"kind": kind, "ok": r.ok, "v": r.v, "speed": sp, "dz": dz}
	var ang := lerpf(k.ang[0], k.ang[1], inp.c)
	var r := Flight.solve_lob(p, tgt, ang, k.vmax * (pw if kind in ["clear", "lift", "serve_long"] else 1.0))
	return {"kind": kind, "ok": _clears(p, r.v), "v": r.v, "speed": r.speed}

## True if a shuttle launched from p with velocity v goes over the net and comes down on the far side.
static func _clears(p: Vector3, v: Vector3) -> bool:
	var l := Flight.landing(p, v)
	return l.net_y >= Court.NET_H + 0.03 and l.pos.z * p.z < 0.0

static func _power_bonus(kind: String, k: Dictionary, airborne: bool) -> float:
	if not k.get("power", false):
		return 1.0
	if airborne:
		return 1.1
	return 0.88 if kind in ["smash", "slice"] else 1.0

## For the AI: the charge and WASD that make `select` return `kind` (assuming the right height).
static func intent_for(kind: String, side: float) -> Dictionary:
	var toward := Vector2(0, -side)   # "W" in this player's frame
	match kind:
		"smash": return {"c": 0.9, "key": toward}
		"half_smash": return {"c": 0.55, "key": Vector2.ZERO}
		"slice": return {"c": 0.6, "key": Vector2(1, 0)}
		"kill": return {"c": 0.6, "key": toward}
		"drive": return {"c": 0.65, "key": toward}
		"push": return {"c": 0.5, "key": toward}
		"clear": return {"c": 0.32, "key": Vector2.ZERO}
		"lift": return {"c": 0.6, "key": Vector2.ZERO}
		"drop": return {"c": 0.3, "key": -toward}
		"net": return {"c": 0.1, "key": -toward}
		"block": return {"c": 0.3, "key": Vector2.ZERO}
	return {"c": 0.5, "key": Vector2.ZERO}
