extends RefCounted
## Rules + rally state machine. Deterministic: same Commands in -> same match out.
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Court = preload("res://src/court.gd")
const Shots = preload("res://src/shots.gd")
const V2Rig = preload("res://src/v2/rig.gd")
const V2Win = preload("res://src/v2/window.gd")
const V2Stroke = preload("res://src/v2/stroke.gd")
const V2Tele = preload("res://src/v2/telemetry.gd")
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
## gameplay_v2: what the sim confirmed for a player (practice labels). code: "hit" | "miss" | "no_press"
signal v2_outcome(player: int, code: String, info: Dictionary)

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
# --- gameplay_v2 (feature flag). One pipeline: when on, the hold/release swing in Athlete.step and the
# contact loop in _play are NOT used; Command.hit pulses go through V2Win -> V2Stroke instead.
var gameplay_v2 := false
var v2_t := 0                 # integer sim tick (the unit every v2 window is measured in)
var flight_id := 0            # new id on every toss / commit; stale commands are rejected by id
var wins: Array = []
var serve_cmd := ""           # intent latched during the toss
var serve_mod := false
var log_rows: Array = []      # telemetry: one row per press (final state) + one per flight (see src/v2/telemetry.gd)
var frame_ms := 0.0           # set by the view; copied into rows
var match_id := 0
var is_human: Array = [false, false]   # set by the view; only copied into the log
var press_seq := 0
var cur_pid: Array = [0, 0]   # press id of this tick's pulse per player (0 = none)
var press_rec: Array = [{}, {}]   # the accepted, still unresolved press of each player
var flight_kind := "pre_serve"    # what created the current flight
var flight_presses := [0, 0]      # presses seen from each player during this flight
var flight_open := false

func _init(points_to_win: int = 21, first_server: int = 0, v2: bool = false) -> void:
	target_score = points_to_win
	server = first_server
	gameplay_v2 = v2
	if v2:
		wins = [V2Win.new(), V2Win.new()]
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
	if gameplay_v2:
		serve_cmd = ""
		_v2_new_flight("pre_serve")
		for w in wins:
			w.incoming(flight_id, false)   # idle: nobody receives until the toss is hit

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
	if gameplay_v2:
		return v2_plan(i, cursor)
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
	if gameplay_v2:
		_v2_end_flight(reason, w)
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
	if gameplay_v2:
		_v2_intake(cmds)
	# serve: first click tosses; the swing system only sees the second click
	if phase == Phase.SERVE:
		var sc = cmds[server]
		if gameplay_v2:
			if sc.hit != "" and timer <= 0.0:
				_v2_press_row(server, cmds[server], "toss", "")
				toss(server)
			elif sc.hit != "":
				_v2_press_row(server, sc, "rejected", "serve_not_ready")
			sc.hit = ""
		else:
			if sc.swing_press and timer <= 0.0:
				toss(server)
			if sc.swing_press or sc.swing_down:
				sc.swing_press = false
				sc.swing_release = false
				sc.swing_down = false
	v2_t += 1
	for i in 2:
		if gameplay_v2:
			ath[i].step_v2(cmds[i], bounds_for(i))
			continue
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
	if gameplay_v2:
		if phase == Phase.TOSS:
			_v2_serve(_cmds)
		elif phase == Phase.RALLY:
			_v2_rally(_cmds)
	# contacts first (racket swings through the shuttle's current position)
	for i in 2:
		if gameplay_v2:
			break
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

# ------------------------------------------------------------------ gameplay_v2
## What the reticle shows: the target of the stroke a left click would play right now.
func v2_plan(i: int, cursor: Vector3) -> Dictionary:
	var a: Athlete = ath[i]
	var serving := phase == Phase.TOSS or (phase == Phase.SERVE and i == server)
	var aimv := V2Rig.aim_vec(cursor, a.side)
	var kind := "high_serve" if serving else "clear"
	var label := ""
	var local := V2Rig.to_local(shuttle, a.side)
	if not serving and phase == Phase.RALLY and last_hitter != i and local.z > 0.04:
		var s := V2Stroke.pose(a.steps, local, 1, true)
		if s.error == "":
			var lv := V2Rig.to_local(vel, a.side)
			kind = V2Stroke.choose("safe", false, s, lv.z > 12.0 and lv.y < -1.6, false)
			label = Shots.label_of(V2Rig.game_kind(kind), {"FH": "fore", "BH": "back", "ATH": "head"}[s.hand], s.air)
	var depth: float = float(V2Stroke.DEPTH[kind]) * V2Rig.K + aimv.y * 0.78 * V2Rig.K
	var x := aimv.x * (Court.HALF_W - 0.1) * 0.9
	if serving:
		x = serve_target_sign * clampf(absf(cursor.x), 0.3, Court.HALF_W - Court.MARGIN)
		depth = clampf(depth, Court.SHORT + 0.06, Court.HALF_L - 0.14)
		x *= a.side
	var tgt := Vector3(x * a.side, 0.0, -a.side * clampf(depth, 0.45, Court.HALF_L - 0.13))
	return {"kind": kind, "tgt": tgt, "stroke": "fore", "label": label, "ctx": {"airborne": a.pos.y > 0.25}}

# --- telemetry helpers ---------------------------------------------------------------------------
func _v2_new_flight(kind: String) -> void:
	flight_id += 1
	flight_kind = kind
	flight_presses = [0, 0]
	flight_open = true

func _v2_row(event: String, i: int, extra: Dictionary) -> Dictionary:
	var a: Athlete = ath[i]
	var row := {"event": event, "match_id": match_id, "flight_id": flight_id, "press_id": "", "actor": "human" if is_human[i] else "bot",
		"player": i, "tick": v2_t, "assist": wins[i].relaxed, "incoming": flight_kind, "frame_ms": frame_ms}
	V2Tele.put(row, "foot", V2Rig.to_local(a.pos, a.side))
	V2Tele.put(row, "cork", V2Rig.to_local(shuttle, a.side))
	row.merge(extra, true)
	return row

## What is remembered about an accepted press until it is resolved (state at the press edge).
func _v2_press_rec(i: int, c: Object, tick: int) -> Dictionary:
	var a: Athlete = ath[i]
	var rec := {"press_id": cur_pid[i], "binding": c.hit_src, "cmd": c.hit, "modifier": c.hit_mod, "press_tick": tick}
	V2Tele.put(rec, "press_foot", V2Rig.to_local(a.pos, a.side))
	V2Tele.put(rec, "press_cork", V2Rig.to_local(shuttle, a.side))
	return rec

## Pulse of this tick belonged to nobody who can use it: log it with the reason.
func _v2_press_row(i: int, c: Object, status: String, reason: String) -> void:
	var row := _v2_row("press", i, {"press_id": cur_pid[i], "binding": c.hit_src, "cmd": c.hit, "modifier": c.hit_mod,
		"status": status, "reason": reason, "press_tick": v2_t})
	log_rows.append(row)

func _v2_intake(cmds: Array) -> void:
	for i in 2:
		cur_pid[i] = 0
		if cmds[i].hit != "":
			press_seq += 1
			cur_pid[i] = press_seq
			flight_presses[i] += 1
	if phase == Phase.POINT or phase == Phase.OVER:
		for i in 2:
			if cur_pid[i] != 0:
				_v2_press_row(i, cmds[i], "rejected", "dead_ball")
	elif phase == Phase.SERVE or phase == Phase.TOSS:
		var other := 1 - server
		if cur_pid[other] != 0:
			_v2_press_row(other, cmds[other], "rejected", "not_server")

## Final state of the accepted press of player i (hit / miss / replaced / cancelled).
func _v2_finish_press(i: int, status: String, reason: String, extra := {}) -> void:
	var rec: Dictionary = press_rec[i]
	if rec.is_empty():
		return
	var row := _v2_row("press", i, rec)
	row.merge({"status": status, "reason": reason}, true)
	row.merge(extra, true)
	log_rows.append(row)
	press_rec[i] = {}

func _v2_end_flight(reason: String, scorer: int) -> void:
	if not flight_open:
		return
	flight_open = false
	var r := 1 - last_hitter if last_hitter >= 0 else server
	for i in 2:
		if not press_rec[i].is_empty():
			_v2_finish_press(i, "cancelled", "flight_ended")
			if is_human[i]:
				emit_signal("v2_outcome", i, "miss", {"reason": "flight_ended"})
	var row := _v2_row("flight_end", r, {"status": "presses=%d" % flight_presses[r], "result": reason + ("" if scorer < 0 else "/point_to_%d" % scorer)})
	var p := Vector3(shuttle.x * ath[r].side, shuttle.y, shuttle.z * ath[r].side)
	row["landed"] = "%.2f/%.2f" % [p.x, p.z]
	log_rows.append(row)
	if flight_presses[r] == 0 and phase == Phase.RALLY and last_hitter != r and flight_kind != "pre_serve":
		emit_signal("v2_outcome", r, "no_press", {})

## Drop a pending command without a stroke (pause, focus loss). Logged, never silent.
func v2_cancel_pending(i: int, reason: String) -> void:
	if not gameplay_v2:
		return
	if wins[i].cancel() and not press_rec[i].is_empty():
		_v2_finish_press(i, "cancelled", reason)

func _v2_serve(cmds: Array) -> void:
	var a: Athlete = ath[server]
	var c = cmds[server]
	if c.hit != "":
		if serve_cmd == "":
			serve_cmd = c.hit
			serve_mod = c.hit_mod
			press_rec[server] = _v2_press_rec(server, c, v2_t)
		else:
			_v2_press_row(server, c, "rejected", "repeat")
	if serve_cmd == "" or shuttle.y > V2Rig.SERVE_MAX_Y or vel.y >= 0.0:
		return
	var p := V2Rig.to_local(shuttle, a.side)
	var pose := {"point": p, "q": 1.0, "hand": "FH", "high": false, "air": false, "front": 0.42, "height": p.y, "low": false, "radius": 0.0}
	var shot := V2Stroke.launch(pose, serve_cmd, serve_mod, V2Rig.aim_vec(a.aim, a.side), false, int(signf(a.pos.x * a.side)))
	if not shot.ok:
		var why := "serve_" + str(shot.get("reason", ""))
		_v2_finish_press(server, "miss", why, {"contact_tick": v2_t, "wanted": shot.get("wanted", "")})
		if is_human[server]:
			emit_signal("v2_outcome", server, "miss", {"reason": why})
		serve_cmd = ""
		award(1 - server, "SERVICE FAULT")
		return
	shot["at"] = v2_t
	shot["pressed"] = v2_t
	shot["locked_at"] = v2_t
	shot["cmd"] = serve_cmd
	serve_cmd = ""
	_v2_commit(server, shot, true)

func _v2_rally(cmds: Array) -> void:
	for i in 2:
		var w = wins[i]
		var c = cmds[i]
		if last_hitter == i or not pending.is_empty():
			if cur_pid[i] != 0:
				_v2_press_row(i, c, "rejected", "not_receiver" if last_hitter == i else "net_fault")
			continue
		var a: Athlete = ath[i]
		var side := a.side
		if c.hit != "":
			var why: String = w.reject_reason(v2_t, flight_id, c.hit)
			if why != "":
				_v2_press_row(i, c, "rejected", why)
			else:
				var replaced: bool = w.command != ""
				if replaced:
					_v2_finish_press(i, "replaced", "by_press_%d" % cur_pid[i])
				w.press(v2_t, flight_id, c.hit, c.hit_mod)
				a.swing_charging = true
				a.swing_charge = 0.0
				press_rec[i] = _v2_press_rec(i, c, w.pressed)
		var stick := Vector2(c.move.x * side, c.move.y * side).limit_length(1.0)
		var e: Dictionary = w.tick(v2_t, flight_id, a.steps, stick, V2Rig.to_local(shuttle, side), V2Rig.to_local(vel, side), V2Rig.aim_vec(c.aim, side))
		if e.state == "locked":
			_v2_start_swing(a, int(e.plan.at) - v2_t)
		elif e.state == "hit":
			_v2_commit(i, e, false)
			return
		elif e.state == "miss":
			a.swing_charging = false
			if not (a.swinging and not a.swing_hit):
				a.swing_t = Athlete.SWING_FWD    # no lock phase happened: the racket is already at the end of its forward stroke
			a.swinging = true
			a.swing_hit = false
			_v2_finish_press(i, "miss", e.reason, {"contact_tick": v2_t, "lock_tick": w.locked_at})
			if is_human[i]:
				emit_signal("v2_outcome", i, "miss", {"reason": e.reason})

## The forward stroke lasts SWING_FWD; it is started so that it ends exactly on the contact tick
## (the plan is locked `ticks_left` ticks ahead). Animation only, nothing here moves the shuttle.
func _v2_start_swing(a: Athlete, ticks_left: int) -> void:
	if a.swinging and not a.swing_hit:
		return          # already pre-swinging for this contact (an old follow-through is restarted)
	# swing_charging stays as it was: the v2 AI still reads it until the contact is resolved
	a.swinging = true
	a.swing_hit = false
	a.swing_t = maxf(0.0, Athlete.SWING_FWD - float(ticks_left) * DT)

## Apply a confirmed stroke: the only place the shuttle's velocity changes in v2.
func _v2_commit(i: int, e: Dictionary, serving: bool) -> void:
	var a: Athlete = ath[i]
	var side := a.side
	var pose: Dictionary = e.pose
	var kind := V2Rig.game_kind(e.kind)
	var tgt: Vector3 = e.target
	var fast: bool = e.get("fast", false)
	var info := {"kind": e.kind, "wanted": e.wanted, "cut": e.get("cut", false), "hand": pose.hand, "fast": fast, "air": pose.air}
	_v2_finish_press(i, "hit", ("downgrade:" + e.downgrade) if e.get("downgrade", "") != "" else "", {
		"lock_tick": e.locked_at, "contact_tick": e.at, "wanted": e.wanted, "kind": e.kind, "downgrade": e.get("downgrade", ""),
		"hand": pose.hand, "cut": e.get("cut", false), "q": pose.q, "reach_radius": pose.radius, "reach_error": e.get("reach_error", 0.0),
		"aim": "%.2f/%.2f" % [e.get("aim_x", 0.0), e.get("aim_y", 0.0)], "landing": "%.2f/%.2f" % [tgt.x * side, tgt.z * side]})
	_v2_end_flight("hit_by_%d" % i, -1)      # closes the flight BEFORE last_hitter changes: the hitter was its receiver
	_v2_new_flight(e.kind)
	var stroke: String = {"FH": "fore", "BH": "back", "ATH": "head"}[pose.hand]
	vel = Vector3(e.v.x * side, e.v.y, e.v.z * side)
	curve = 0.0
	a.swing_charging = false
	if not (a.swinging and not a.swing_hit):
		a.swing_t = Athlete.SWING_FWD      # serve or a contact with no lock phase: racket meets the cork now, then follows through
	a.swinging = true
	a.swing_hit = true
	a.swing_power = pose.q
	a.contact_pos = shuttle
	a.last_kind = kind
	a.last_quality = pose.q
	a.last_stroke = stroke
	a.last_label = Shots.label_of(kind, stroke, pose.air)
	serve_active = serving
	phase = Phase.RALLY
	last_hitter = i
	since_hit = 0.0
	rally += 1
	longest = maxi(longest, rally)
	prev_d = [INF, INF]
	if is_human[i]:
		emit_signal("v2_outcome", i, "hit", info)
	var r := 1 - i
	wins[r].incoming(flight_id, e.kind in ["smash", "jump_smash", "half", "kill"])
	ath[r].steps.opponent_contact()
	if kind in ["smash", "slice"] or (kind == "half_smash" and pose.air):
		stats.smash[i] += 1
	emit_signal("hit", i, kind, vel.length(), pose.q, shuttle)
