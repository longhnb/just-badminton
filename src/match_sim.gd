extends RefCounted
## Rules + rally state machine. Deterministic: same Commands in -> same match out.
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Court = preload("res://src/court.gd")
const Shots = preload("res://src/shots.gd")
const DT := Flight.DT

const HALF_W := Court.HALF_W     # singles side line
const HALF_L := Court.HALF_L     # baseline
const SHORT := Court.SHORT       # short service line
const POST_X := Court.POST_X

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
	return Court.LANE * ath[i].side * (1.0 if score[i] % 2 == 0 else -1.0)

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
	s.pos = Vector3(lane_x(server), 0.0, Court.SERVE_Z * s.side)
	r.pos = Vector3(-s.pos.x, 0.0, -s.pos.z)
	s.aim = Vector3(-s.pos.x, 0, -s.side * 5.0)
	r.aim = Vector3(r.pos.x, 0, -r.side * 5.0)
	serve_target_sign = -signf(s.pos.x)
	shuttle = hand_of(server)

func hand_of(i: int) -> Vector3:
	var a: Athlete = ath[i]
	return a.pos + Vector3(0.26 * a.side, 1.0, -0.5 * a.side)

func bounds_for(i: int) -> Rect2:
	var a: Athlete = ath[i]
	if phase == Phase.SERVE or phase == Phase.TOSS:
		if i == server:
			var x0 := 0.18 if lane_x(i) > 0 else -3.0
			return Rect2(x0, 2.2 * Court.K, 2.82, 4.3 * Court.K)
		else:
			var x0 := 0.18 if a.pos.x > 0 else -3.0
			return Rect2(x0, 0.7 * Court.K, 2.82, 6.0 * Court.K)
	return Court.rally_bounds()

func in_reach(i: int) -> bool:
	var a: Athlete = ath[i]
	if shuttle.z * a.side < -0.02:
		return false
	return shuttle.distance_to(a.shoulder()) <= a.reach_radius()

func can_hit(i: int) -> bool:
	if phase == Phase.TOSS:
		return i == server
	return phase == Phase.RALLY and last_hitter != i

## Everything `Shots.select` needs, read from the live match (the AI passes a predicted shuttle).
func shot_ctx(i: int, c: float, key: Vector2, serving: bool, sh: Vector3, v: Vector3) -> Dictionary:
	var a: Athlete = ath[i]
	var rel := sh - a.pos
	return {
		"c": c, "fwd": -key.y * a.side, "lat": key.x, "h": sh.y, "dn": absf(sh.z),
		"airborne": a.pos.y > 0.25, "serving": serving, "down": a.is_diving() or a.is_lying(),
		"incoming_fast": v.length() > Shots.FAST_INCOMING and v.y < -1.5 and v.z * a.side > 0.0,
		"behind": rel.z * a.side > 0.15, "stroke": Shots.stroke_of(rel, a.side),
	}

func select_kind(i: int, c: float, key: Vector2, serving: bool) -> String:
	return Shots.select(shot_ctx(i, c, key, serving, shuttle, vel))

func quality_of(i: int) -> float:
	var a: Athlete = ath[i]
	var rel := shuttle - a.pos
	var err := (shuttle - a.strike_point()).length()
	var q := 1.0 - 0.5 * smoothstep(0.5, 1.75, err)
	if -rel.z * a.side < -0.1:
		q -= 0.2
	if a.pos.y > 0.25:
		q -= 0.15 * clampf(absf(a.vel.y) / 4.5, 0.0, 1.0)
	if Shots.stroke_of(rel, a.side) == "back":
		q -= 0.06
	return clampf(q, 0.35, 1.0)

## The shot the player would play right now with the charge/keys given: kind, label and the
## resolved landing point. Used for the live reticle and by do_contact itself.
func plan_shot(i: int, c: float, key: Vector2, cursor: Vector3) -> Dictionary:
	var a: Athlete = ath[i]
	var serving := phase == Phase.TOSS or (phase == Phase.SERVE and i == server)
	var ctx := shot_ctx(i, c, key, serving, shuttle, vel)
	var kind := Shots.select(ctx)
	var tgt: Vector3
	if serving:
		tgt = Shots.resolve_serve(kind, cursor, a.side, serve_target_sign)
	else:
		tgt = Shots.resolve_target(kind, cursor, a.side)
	return {"kind": kind, "tgt": tgt, "stroke": ctx.stroke, "label": Shots.label_of(kind, ctx.stroke, ctx.airborne), "ctx": ctx}

func do_contact(i: int) -> void:
	var a: Athlete = ath[i]
	var c := a.swing_power
	var key := a.cmd_key
	var serving := phase == Phase.TOSS
	var pl := plan_shot(i, c, key, a.aim)
	var kind: String = pl.kind
	var q := 1.0 if serving else quality_of(i)
	var inp := {"cursor": a.aim, "side": a.side, "c": c, "q": q, "stroke": pl.stroke, "airborne": pl.ctx.airborne,
		"serving": serving, "serve_sign": serve_target_sign, "rel_x": shuttle.x - a.pos.x - 0.22 * a.side + 0.001, "shift": Vector3.ZERO}
	curve = 0.0
	if kind == "slice":
		curve = (1.0 if key.x >= 0.0 else -1.0) * 0.9
	elif kind in ["clear", "drive", "serve_long"] and absf(key.x) > 0.0:
		curve = clampf(key.x, -1.0, 1.0) * 0.5
	var res := Shots.shoot(kind, shuttle, inp)
	if curve != 0.0 and res.kind == kind:
		# curl is for show and deception: aim so the curved flight still lands on the target
		var want: Vector3 = res.tgt
		var shift := Vector3.ZERO
		for _n in 3:
			var land: Vector3 = Flight.landing(shuttle, res.v, curve).pos
			shift += Vector3(want.x - land.x, 0.0, want.z - land.z)
			shift.x = clampf(shift.x, -4.0, 4.0)
			inp.shift = shift
			res = Shots.shoot(kind, shuttle, inp)
	elif res.kind != kind:
		curve = 0.0
	kind = res.kind
	vel = res.v
	a.swing_hit = true
	a.contact_pos = shuttle
	a.last_kind = kind
	a.last_quality = q
	a.last_stroke = pl.stroke
	a.last_label = Shots.label_of(kind, pl.stroke, pl.ctx.airborne)
	serve_active = serving
	phase = Phase.RALLY
	last_hitter = i
	since_hit = 0.0
	rally += 1
	longest = maxi(longest, rally)
	prev_d = [INF, INF]
	ath[1 - i].split = 0.16
	if kind in ["smash", "slice"] or (kind == "half_smash" and pl.ctx.airborne):
		stats.smash[i] += 1
		if kind == "smash" and q > 0.75:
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
			var d := shuttle.distance_to(a.strike_point())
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
