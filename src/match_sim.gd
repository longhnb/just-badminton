extends RefCounted
## Rules + rally state machine. Deterministic: same Commands in -> same match out.
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const DT := Flight.DT

const HALF_W := 2.59     # singles side line
const HALF_L := 6.7      # baseline
const SHORT := 1.98      # short service line
const POST_X := 3.05

enum Phase { SERVE, TOSS, RALLY, POINT, OVER }

signal hit(i: int, kind: String, speed: float, quality: float, at: Vector3)
signal tossed(i: int)
signal net_touched(at: Vector3)
signal landed(at: Vector3, inside: bool)
signal scored(winner: int, reason: String)
signal finished(winner: int)

var ath: Array = [Athlete.new(1.0), Athlete.new(-1.0)]
var score: Array = [0, 0]
var server := 0
var phase: int = Phase.SERVE
var shuttle := Vector3.ZERO
var vel := Vector3.ZERO
var curve := 0.0
var last_hitter := -1
var rally := 0
var longest := 0
var timer := 0.0
var since_hit := 99.0
var pending := {}
var message := ""
var target_score := 21
var hitstop := 0.0
var serve_active := false
var serve_target_sign := 1.0
var prev_d: Array = [INF, INF]
var winner := -1
var landed_at := Vector3.ZERO
var stats := {"smash": [0, 0], "points": [0, 0], "aces": [0, 0], "dives": [0, 0]}
var time := 0.0

func _init(points_to_win: int = 21, first_server: int = 0) -> void:
	target_score = points_to_win
	server = first_server
	reset_serve()

func lane_x(i: int) -> float:
	return 1.3 * ath[i].side * (1.0 if score[i] % 2 == 0 else -1.0)

func reset_serve() -> void:
	phase = Phase.SERVE
	timer = 0.6
	rally = 0
	last_hitter = -1
	pending = {}
	serve_active = false
	message = ""
	curve = 0.0
	vel = Vector3.ZERO
	var s: Athlete = ath[server]
	var r: Athlete = ath[1 - server]
	var keep := [s.stamina, r.stamina]
	for i in 2:
		ath[i] = Athlete.new(ath[i].side)
		ath[i].stamina = maxf(0.6, keep[i])
	s = ath[server]
	r = ath[1 - server]
	s.pos = Vector3(lane_x(server), 0.0, 3.4 * s.side)
	r.pos = Vector3(-s.pos.x, 0.0, -s.pos.z)
	s.aim = Vector3(-s.pos.x, 0, -s.side * 4.0)
	r.aim = Vector3(r.pos.x, 0, -r.side * 4.0)
	serve_target_sign = -signf(s.pos.x)
	shuttle = hand_of(server)

func hand_of(i: int) -> Vector3:
	var a: Athlete = ath[i]
	return a.pos + Vector3(0.26 * a.side, 1.0, -0.5 * a.side)

func bounds_for(i: int) -> Rect2:
	var a: Athlete = ath[i]
	if phase == Phase.SERVE or phase == Phase.TOSS:
		if i == server:
			var x0 := 0.15 if lane_x(i) > 0 else -2.5
			return Rect2(x0, 2.2, 2.35, 4.3)
		else:
			var x0 := 0.15 if a.pos.x > 0 else -2.5
			return Rect2(x0, 0.7, 2.35, 6.0)
	return Rect2(-3.5, 0.45, 7.0, 7.3)

func in_reach(i: int) -> bool:
	var a: Athlete = ath[i]
	if shuttle.z * a.side < -0.02:
		return false
	return shuttle.distance_to(a.shoulder()) <= a.reach_radius()

func can_hit(i: int) -> bool:
	if phase == Phase.TOSS:
		return i == server
	return phase == Phase.RALLY and last_hitter != i

## Shot family from the situation + keys held at contact (shared with the AI).
func select_kind(i: int, c: float, key: Vector2, serving: bool) -> String:
	var a: Athlete = ath[i]
	var rel := shuttle - a.pos
	var fwd := -key.y * a.side
	if serving:
		return "serve_long" if c > 0.5 else "serve_short"
	if a.is_diving() or a.is_lying():
		return "lift"
	var airborne := a.pos.y > 0.25
	if c < 0.14:
		return "net" if (shuttle.y < 1.25 or absf(shuttle.z) < 1.4) else "drop"
	if shuttle.y < 1.05:
		return "net" if fwd < 0.0 else "lift"
	if airborne and shuttle.y > 1.75 and rel.z * a.side < 0.15:
		return "drop" if fwd < 0.0 else "smash"
	if fwd < 0.0:
		return "drop"
	if fwd > 0.0:
		return "drive"
	return "clear"

func quality_of(i: int) -> float:
	var a: Athlete = ath[i]
	var rel := shuttle - a.pos
	var ideal := Vector3(0.22 * a.side, Athlete.SHOULDER_Y + 0.28, -0.5 * a.side)
	var err := (rel - ideal).length()
	var q := 1.0 - 0.55 * smoothstep(0.35, 1.35, err)
	if -rel.z * a.side < -0.1:
		q -= 0.25
	if a.pos.y > 0.25:
		q -= 0.2 * clampf(absf(a.vel.y) / 4.5, 0.0, 1.0)
	return clampf(q, 0.3, 1.0)

func launch_for(i: int, kind: String, c: float, q: float, tgt: Vector3, fwd: float) -> Dictionary:
	var p := shuttle
	var r := {}
	match kind:
		"smash":
			var sp := lerpf(22.0, 46.0, c) * lerpf(0.78, 1.0, q) * (1.1 if fwd > 0.0 else 1.0)
			r = Flight.solve_flat(p, tgt, sp)
			if r.ok:
				return {"kind": "smash", "v": r.v, "speed": sp}
			return launch_for(i, "drive", c, q, tgt, fwd)
		"drive":
			var sp := lerpf(16.0, 28.0, c) * lerpf(0.85, 1.0, q)
			r = Flight.solve_flat(p, tgt, sp)
			if r.ok:
				return {"kind": "drive", "v": r.v, "speed": sp}
			return launch_for(i, "clear", c, q, tgt, fwd)
		"clear":
			r = Flight.solve_lob(p, tgt, lerpf(62.0, 38.0, c), 27.0)
		"lift":
			r = Flight.solve_lob(p, tgt, lerpf(68.0, 52.0, c), 27.0)
		"drop":
			r = Flight.solve_lob(p, tgt, lerpf(42.0, 24.0, c), 14.0)
		"net":
			r = Flight.solve_lob(p, tgt, 52.0, 8.0)
		"serve_short":
			r = Flight.solve_lob(p, tgt, 32.0, 14.0)
		"serve_long":
			r = Flight.solve_lob(p, tgt, lerpf(66.0, 50.0, clampf((c - 0.5) * 2.0, 0.0, 1.0)), 24.0)
	return {"kind": kind, "v": r.v, "speed": r.speed}

func do_contact(i: int) -> void:
	var a: Athlete = ath[i]
	var side := a.side
	var rel := shuttle - a.pos
	var c := a.swing_power
	var key := a.cmd_key
	var fwd := -key.y * side
	var serving := phase == Phase.TOSS
	var kind := select_kind(i, c, key, serving)
	var q := 1.0 if serving else quality_of(i)
	var tgt := a.aim
	tgt.y = 0.0
	var bad := 1.0 - q
	var deep := kind in ["clear", "lift", "drive", "smash"]
	tgt.z += side * bad * (2.2 if deep else 0.7)
	tgt.x += signf(rel.x - 0.22 * side) * bad * 0.9
	var res := launch_for(i, kind, c, q, tgt, fwd)
	kind = res.kind
	vel = res.v
	curve = 0.0
	if kind in ["smash", "clear", "drive", "serve_long"]:
		curve = clampf(key.x, -1.0, 1.0) * 0.9
	a.swing_hit = true
	a.contact_pos = shuttle
	a.last_kind = kind
	a.last_quality = q
	serve_active = serving
	phase = Phase.RALLY
	last_hitter = i
	since_hit = 0.0
	rally += 1
	longest = maxi(longest, rally)
	prev_d = [INF, INF]
	ath[1 - i].split = 0.16
	if kind == "smash":
		stats.smash[i] += 1
		if q > 0.75:
			hitstop = 0.05
	emit_signal("hit", i, kind, vel.length(), q, shuttle)

func award(w: int, reason: String) -> void:
	if phase == Phase.POINT or phase == Phase.OVER:
		return
	score[w] += 1
	stats.points[w] += 1
	if serve_active and last_hitter == w and rally == 1:
		stats.aces[w] += 1
	server = w
	message = reason
	timer = 1.9
	phase = Phase.POINT
	emit_signal("scored", w, reason)
	if (score[w] >= target_score and score[w] - score[1 - w] >= 2) or score[w] >= 30:
		winner = w
		phase = Phase.OVER
		emit_signal("finished", w)

func toss(i: int) -> void:
	phase = Phase.TOSS
	vel = Vector3(0.0, 2.7, -0.25 * ath[i].side)
	curve = 0.0
	emit_signal("tossed", i)

func tick(c0: Object, c1: Object) -> void:
	if hitstop > 0.0:
		hitstop -= DT
		return
	time += DT
	var cmds := [c0, c1]
	since_hit += DT
	# serve: first click tosses; the swing system only sees the second click
	if phase == Phase.SERVE:
		var sc = cmds[server]
		if sc.swing_press and timer <= 0.0:
			toss(server)
		if sc.swing_press or sc.swing_down:
			sc.swing_press = false
			sc.swing_release = false
			sc.swing_down = false
	for i in 2:
		var was_diving: bool = ath[i].dive_t > 0.0
		ath[i].step(cmds[i], bounds_for(i))
		if not was_diving and ath[i].dive_t > 0.0:
			stats.dives[i] += 1
	timer -= DT
	match phase:
		Phase.SERVE:
			shuttle = hand_of(server)
		Phase.TOSS, Phase.RALLY:
			_play(cmds)
		Phase.POINT:
			_fall()
			if timer <= 0.0:
				reset_serve()
		Phase.OVER:
			_fall()

func _fall() -> void:
	if shuttle.y > 0.0:
		vel = Flight.advance(vel, 0.0)
		shuttle += vel * DT
		if shuttle.y <= 0.0:
			shuttle.y = 0.0
			vel = Vector3.ZERO

func _play(_cmds: Array) -> void:
	# contacts first (racket swings through the shuttle's current position)
	for i in 2:
		var a: Athlete = ath[i]
		if a.swinging and not a.swing_hit and a.swing_t <= Athlete.SWING_WINDOW and pending.is_empty():
			var d := shuttle.distance_to(a.shoulder())
			var closing: bool = d > prev_d[i]
			if a.swing_t <= Athlete.DT * 1.5:
				prev_d[i] = INF
				closing = false
			if can_hit(i) and in_reach(i) and (closing or a.swing_t >= Athlete.SWING_WINDOW - Athlete.DT):
				do_contact(i)
				break
			prev_d[i] = d
	var old := shuttle
	vel = Flight.advance(vel, curve)
	shuttle += vel * DT
	if phase == Phase.TOSS and shuttle.y <= 0.15 and vel.y < 0.0:
		award(1 - server, "MISSED SERVE")
		return
	# net
	if pending.is_empty() and old.z * shuttle.z <= 0.0 and old.z != shuttle.z:
		var cr := old.lerp(shuttle, old.z / (old.z - shuttle.z))
		if absf(cr.x) <= POST_X and cr.y < Flight.NET_H:
			shuttle = cr
			pending = {"w": 1 - last_hitter, "r": "NET"}
			vel = Vector3(vel.x * 0.1, minf(vel.y * 0.1, 0.0), -vel.z * 0.1)
			emit_signal("net_touched", cr)
			return
	if shuttle.y <= 0.0:
		shuttle = old.lerp(shuttle, old.y / (old.y - shuttle.y))
		shuttle.y = 0.0
		_landing()

func _landing() -> void:
	landed_at = shuttle
	var inside := absf(shuttle.x) <= HALF_W and absf(shuttle.z) <= HALF_L
	emit_signal("landed", shuttle, inside)
	vel = Vector3.ZERO
	if phase == Phase.TOSS:
		award(1 - server, "MISSED SERVE")
		return
	if not pending.is_empty():
		award(pending.w, pending.r)
		return
	var hs: float = ath[last_hitter].side
	var other_side := shuttle.z * hs < 0.0
	if serve_active:
		var ok := inside and other_side and absf(shuttle.z) >= SHORT and shuttle.x * serve_target_sign >= 0.0
		award(last_hitter if ok else 1 - last_hitter, "SERVICE IN" if ok else "SERVICE FAULT")
	elif not inside:
		award(1 - last_hitter, "OUT")
	elif other_side:
		award(last_hitter, "IN")
	else:
		award(1 - last_hitter, "OWN SIDE")
