extends RefCounted
## Rules + rally state machine. Deterministic: same Commands in -> same match out.
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Court = preload("res://src/court.gd")
const Shots = preload("res://src/shots.gd")
const Rig = preload("res://src/rig.gd")
const HitWindow = preload("res://src/hit_window.gd")
const Stroke = preload("res://src/stroke.gd")
const Telemetry = preload("res://src/telemetry.gd")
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
## What the sim confirmed for a player (practice labels). code: "hit" | "miss" | "no_press"
signal press_outcome(player: int, code: String, info: Dictionary)

var ath: Array = [Athlete.new(1.0), Athlete.new(-1.0)]
var score: Array = [0, 0]
var server := 0
var phase: int = Phase.SERVE
var shuttle := Vector3.ZERO
var prev_shuttle := Vector3.ZERO     # where it was one tick ago: the view draws between the two
var vel := Vector3.ZERO
var last_hitter := -1
var rally := 0
var longest := 0
var timer := 0.0
var since_hit := 99.0
var pending := {}
var message := ""
var target_score := 21
var serve_active := false
var serve_target_sign := 1.0
var winner := -1
var landed_at := Vector3.ZERO
var stats := {"smash": [0, 0], "points": [0, 0], "aces": [0, 0]}
var time := 0.0
# A press (Command.hit) goes through HitWindow -> Stroke, which picks the contact and the stroke.
var sim_tick := 0                 # integer sim tick (the unit every hit window is measured in)
var flight_id := 0            # new id on every toss / commit; stale commands are rejected by id
var cord_flight := 0          # the last flight whose path the net cord changed
var wins: Array = []
var serve_cmd := ""           # intent latched during the toss
var serve_mod := false
var log_rows: Array = []      # telemetry: one row per press (final state) + one per flight (see src/telemetry.gd)
var frame_ms := 0.0           # set by the view; copied into rows
var match_id := 0
var is_human: Array = [false, false]   # set by the view; only copied into the log
var press_seq := 0
var cur_pid: Array = [0, 0]   # press id of this tick's pulse per player (0 = none)
var press_rec: Array = [{}, {}]   # the accepted, still unresolved press of each player
var flight_kind := "pre_serve"    # what created the current flight
var flight_presses := [0, 0]      # presses seen from each player during this flight
var flight_open := false

func _init(points_to_win: int = 21, first_server: int = 0) -> void:
	target_score = points_to_win
	server = first_server
	wins = [HitWindow.new(), HitWindow.new()]
	reset_serve()

## Assist on (default): wider windows and strokes that are kept in the court and over the net.
func set_assist(i: int, on: bool) -> void:
	wins[i].relaxed = on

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
	vel = Vector3.ZERO
	var s: Athlete = ath[server]
	var r: Athlete = ath[1 - server]
	for i in 2:
		ath[i] = Athlete.new(ath[i].side)
	s = ath[server]
	r = ath[1 - server]
	s.pos = Vector3(lane_x(server), 0.0, Court.SERVE_Z * s.side)
	r.pos = Vector3(-s.pos.x, 0.0, -s.pos.z)
	s.aim = Vector3(-s.pos.x, 0, -s.side * 5.0)
	r.aim = Vector3(r.pos.x, 0, -r.side * 5.0)
	serve_target_sign = -signf(s.pos.x)
	shuttle = hand_of(server)
	prev_shuttle = shuttle       # a jump, not a movement: nothing is drawn gliding here
	s.prev_pos = s.pos
	r.prev_pos = r.pos
	serve_cmd = ""
	_new_flight("pre_serve")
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

## Trả về trạng thái tiếp xúc thực tế tại tick hiện tại cho lớp hiển thị (halo).
func contact_cue(i: int) -> Dictionary:
	var none := {"reachable": false, "sweet": false, "q": 0.0}
	if phase == Phase.TOSS:      # a serve is struck on the way down
		var due := i == server and vel.y < 0.0 and shuttle.y <= Rig.SERVE_MAX_Y
		return {"reachable": true, "sweet": true, "q": 1.0} if due else none
	if phase != Phase.RALLY or last_hitter == i or not pending.is_empty():
		return none
	var a: Athlete = ath[i]
	var local := Rig.to_local(shuttle, a.side)
	if local.z <= 0.04:
		return none
	var p := Stroke.pose(a.steps, local, 1, true)
	var reachable: bool = p.error == ""
	return {"reachable": reachable, "sweet": reachable and p.q >= 0.82, "q": p.q}

func award(w: int, reason: String) -> void:
	if phase == Phase.POINT or phase == Phase.OVER:
		return
	_end_flight(reason, w)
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
	emit_signal("tossed", i)

func tick(c0: Object, c1: Object) -> void:
	time += DT
	var cmds := [c0, c1]
	since_hit += DT
	prev_shuttle = shuttle
	_intake(cmds)
	# serve: the first press tosses, the second one strikes
	if phase == Phase.SERVE:
		var sc = cmds[server]
		if sc.hit != "" and timer <= 0.0:
			_log_press(server, sc, "toss", "")
			toss(server)
		elif sc.hit != "":
			_log_press(server, sc, "rejected", "serve_not_ready")
		sc.hit = ""
	sim_tick += 1
	if phase == Phase.SERVE or phase == Phase.TOSS:
		cmds[server].dive = false      # no diving with the shuttle in hand
	for i in 2:
		ath[i].step(cmds[i], bounds_for(i))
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
		vel = Flight.advance(vel)
		shuttle += vel * DT
		if shuttle.y <= 0.0:
			shuttle.y = 0.0
			vel = Vector3.ZERO

func _play(cmds: Array) -> void:
	# contacts first: a confirmed stroke changes the velocity before the shuttle moves this tick
	if phase == Phase.TOSS:
		_serve_contact(cmds)
	elif phase == Phase.RALLY:
		_rally_contacts(cmds)
	var old := shuttle
	vel = Flight.advance(vel)
	shuttle += vel * DT
	if phase == Phase.TOSS and shuttle.y <= 0.15 and vel.y < 0.0:
		award(1 - server, "MISSED SERVE")
		return
	# net
	if pending.is_empty() and old.z * shuttle.z <= 0.0 and old.z != shuttle.z:
		var cr := old.lerp(shuttle, old.z / (old.z - shuttle.z))
		if absf(cr.x) <= POST_X:
			if cr.y >= Flight.NET_H - Rig.CORD_BELOW and cr.y <= Flight.NET_H + Rig.CORD_ABOVE and absf(vel.z) > Rig.CORD_PACE:
				_net_cord(cr)
				return
			if cr.y < Flight.NET_H:
				shuttle = cr
				pending = {"w": 1 - last_hitter, "r": "NET"}
				vel = Vector3(vel.x * 0.1, minf(vel.y * 0.1, 0.0), -vel.z * 0.1)
				emit_signal("net_touched", cr)
				return
	if shuttle.y <= 0.0:
		shuttle = old.lerp(shuttle, old.y / (old.y - shuttle.y))
		shuttle.y = 0.0
		_landing()

## The tape takes the pace: the shuttle hops over and drops close behind the net. Play goes on, in the
## same flight, and it starts clear of the net plane so the next tick cannot catch it again.
func _net_cord(cr: Vector3) -> void:
	var toward := signf(vel.z)
	shuttle = Vector3(cr.x, Flight.NET_H + 0.025, toward * 0.02)
	vel = Vector3(vel.x * 0.25, 1.35, toward * 1.45)
	wins[1 - last_hitter].deflected()
	cord_flight = flight_id
	emit_signal("net_touched", cr)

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

# ------------------------------------------------------------------ presses and strokes
## What the reticle shows: the target of the stroke a left click would play right now, with Q
## held or not, at the quality of the body as it stands. With nothing to hit: a clean clear.
func plan_shot(i: int, cursor: Vector3, mod_held := false) -> Dictionary:
	var a: Athlete = ath[i]
	var serving := i == server and (phase == Phase.TOSS or phase == Phase.SERVE)
	var aimv := Rig.aim_vec(cursor, a.side)
	var kind := "clear"
	var q := 1.0
	var hand := "FH"
	var label := ""
	var service_side := 0
	var local := Rig.to_local(shuttle, a.side)
	if serving:       # the serve already pressed, else what a left click would play
		kind = Stroke.choose(serve_cmd if serve_cmd != "" else "safe", serve_mod, {}, false, true)
		service_side = int(signf(a.pos.x * a.side))
	elif phase == Phase.RALLY and last_hitter != i and local.z > 0.04:
		var s := Stroke.pose(a.steps, local, 1, true)
		if s.error == "":
			q = s.q
			hand = s.hand
			kind = Stroke.choose("safe", mod_held, s, wins[i].is_fast(Rig.to_local(vel, a.side)), false)
			label = Shots.label_of(Rig.game_kind(kind), {"FH": "fore", "BH": "back", "ATH": "head"}[s.hand], s.air)
	var tgt := Stroke.resolve_target(kind, aimv, q, hand, Stroke.cuts(kind, mod_held), service_side, wins[i].relaxed)
	return {"kind": kind, "tgt": Rig.to_local(tgt, a.side), "label": label}

# --- telemetry helpers ---------------------------------------------------------------------------
func _new_flight(kind: String) -> void:
	flight_id += 1
	flight_kind = kind
	flight_presses = [0, 0]
	flight_open = true

func _log_event(event: String, i: int, extra: Dictionary) -> Dictionary:
	var a: Athlete = ath[i]
	var row := {"event": event, "match_id": match_id, "flight_id": flight_id, "press_id": "", "actor": "human" if is_human[i] else "bot",
		"player": i, "tick": sim_tick, "assist": wins[i].relaxed, "incoming": flight_kind, "frame_ms": frame_ms}
	Telemetry.put(row, "foot", Rig.to_local(a.pos, a.side))
	Telemetry.put(row, "cork", Rig.to_local(shuttle, a.side))
	row.merge(extra, true)
	return row

## What is remembered about an accepted press until it is resolved (state at the press edge).
func _press_record(i: int, c: Object, tick: int) -> Dictionary:
	var a: Athlete = ath[i]
	var rec := {"press_id": cur_pid[i], "binding": c.hit_src, "cmd": c.hit, "modifier": c.hit_mod, "press_tick": tick}
	Telemetry.put(rec, "press_foot", Rig.to_local(a.pos, a.side))
	Telemetry.put(rec, "press_cork", Rig.to_local(shuttle, a.side))
	return rec

## Pulse of this tick belonged to nobody who can use it: log it with the reason.
func _log_press(i: int, c: Object, status: String, reason: String) -> void:
	var row := _log_event("press", i, {"press_id": cur_pid[i], "binding": c.hit_src, "cmd": c.hit, "modifier": c.hit_mod,
		"status": status, "reason": reason, "press_tick": sim_tick})
	log_rows.append(row)

func _intake(cmds: Array) -> void:
	for i in 2:
		cur_pid[i] = 0
		if cmds[i].hit != "":
			press_seq += 1
			cur_pid[i] = press_seq
			flight_presses[i] += 1
	if phase == Phase.POINT or phase == Phase.OVER:
		for i in 2:
			if cur_pid[i] != 0:
				_log_press(i, cmds[i], "rejected", "dead_ball")
	elif phase == Phase.SERVE or phase == Phase.TOSS:
		var other := 1 - server
		if cur_pid[other] != 0:
			_log_press(other, cmds[other], "rejected", "not_server")

## Final state of the accepted press of player i (hit / miss / replaced / cancelled).
func _finish_press(i: int, status: String, reason: String, extra := {}) -> void:
	var rec: Dictionary = press_rec[i]
	if rec.is_empty():
		return
	var row := _log_event("press", i, rec)
	row.merge({"status": status, "reason": reason}, true)
	row.merge(extra, true)
	log_rows.append(row)
	press_rec[i] = {}

func _end_flight(reason: String, scorer: int) -> void:
	if not flight_open:
		return
	flight_open = false
	var r := 1 - last_hitter if last_hitter >= 0 else server
	for i in 2:
		if not press_rec[i].is_empty():
			_finish_press(i, "cancelled", "flight_ended")
			if is_human[i]:
				emit_signal("press_outcome", i, "miss", {"reason": "flight_ended"})
	var row := _log_event("flight_end", r, {"status": "presses=%d" % flight_presses[r], "result": reason + ("" if scorer < 0 else "/point_to_%d" % scorer)})
	var p := Vector3(shuttle.x * ath[r].side, shuttle.y, shuttle.z * ath[r].side)
	row["landed"] = "%.2f/%.2f" % [p.x, p.z]
	log_rows.append(row)
	if flight_presses[r] == 0 and phase == Phase.RALLY and last_hitter != r and flight_kind != "pre_serve":
		emit_signal("press_outcome", r, "no_press", {})

## Drop a pending command without a stroke (pause, focus loss): a queued shot or a queued serve, and the
## wind-up that went with it. Logged, never silent.
func cancel_pending(i: int, reason: String) -> void:
	ath[i].steps.dive_wait = 0       # buffered Space / Shift must not fire after the pause either
	ath[i].steps.jump_request = 0
	var had: bool = wins[i].cancel()
	if i == server and serve_cmd != "":
		serve_cmd = ""
		had = true
	if not had:
		return
	var a: Athlete = ath[i]
	a.swing_charging = false
	a.swing_charge = 0.0
	if not a.swing_hit:
		a.swinging = false
	if not press_rec[i].is_empty():
		_finish_press(i, "cancelled", reason)

func _serve_contact(cmds: Array) -> void:
	var a: Athlete = ath[server]
	var c = cmds[server]
	if c.hit != "":
		if serve_cmd == "":
			serve_cmd = c.hit
			serve_mod = c.hit_mod
			press_rec[server] = _press_record(server, c, sim_tick)
		else:
			_log_press(server, c, "rejected", "repeat")
	if serve_cmd == "" or shuttle.y > Rig.SERVE_MAX_Y or vel.y >= 0.0:
		return
	var p := Rig.to_local(shuttle, a.side)
	var pose := {"point": p, "q": 1.0, "hand": "FH", "high": false, "air": false, "front": 0.42, "height": p.y, "low": false, "radius": 0.0}
	var shot := Stroke.launch(pose, serve_cmd, serve_mod, Rig.aim_vec(a.aim, a.side), false, int(signf(a.pos.x * a.side)))
	if not shot.ok:
		var why := "serve_" + str(shot.get("reason", ""))
		_finish_press(server, "miss", why, {"contact_tick": sim_tick, "wanted": shot.get("wanted", "")})
		if is_human[server]:
			emit_signal("press_outcome", server, "miss", {"reason": why})
		serve_cmd = ""
		award(1 - server, "SERVICE FAULT")
		return
	shot["at"] = sim_tick
	shot["pressed"] = sim_tick
	shot["locked_at"] = sim_tick
	shot["cmd"] = serve_cmd
	serve_cmd = ""
	_commit_shot(server, shot, true)

func _rally_contacts(cmds: Array) -> void:
	for i in 2:
		var w = wins[i]
		var c = cmds[i]
		if last_hitter == i or not pending.is_empty():
			if cur_pid[i] != 0:
				_log_press(i, c, "rejected", "not_receiver" if last_hitter == i else "net_fault")
			continue
		var a: Athlete = ath[i]
		var side := a.side
		if c.hit != "":
			var why: String = w.reject_reason(sim_tick, flight_id, c.hit)
			if why != "":
				_log_press(i, c, "rejected", why)
			else:
				var replaced: bool = w.command != ""
				if replaced:
					_finish_press(i, "replaced", "by_press_%d" % cur_pid[i])
				w.press(sim_tick, flight_id, c.hit, c.hit_mod)
				a.swing_charging = true
				a.swing_charge = 0.0
				press_rec[i] = _press_record(i, c, w.pressed)
		var stick := Vector2(c.move.x * side, c.move.y * side).limit_length(1.0)
		var e: Dictionary = w.tick(sim_tick, flight_id, a.steps, stick, Rig.to_local(shuttle, side), Rig.to_local(vel, side), Rig.aim_vec(c.aim, side))
		if e.state == "locked":
			_start_swing(a, int(e.plan.at) - sim_tick)
		elif e.state == "hit":
			_commit_shot(i, e, false)
			return
		elif e.state == "miss":
			a.swing_charging = false
			if not (a.swinging and not a.swing_hit):
				a.swing_t = Athlete.SWING_FWD    # no lock phase happened: the racket is already at the end of its forward stroke
			a.swinging = true
			a.swing_hit = false
			_finish_press(i, "miss", e.reason, {"contact_tick": sim_tick, "lock_tick": w.locked_at})
			if is_human[i]:
				emit_signal("press_outcome", i, "miss", {"reason": e.reason})

## The forward stroke lasts SWING_FWD; it is started so that it ends exactly on the contact tick
## (the plan is locked `ticks_left` ticks ahead). Animation only, nothing here moves the shuttle.
func _start_swing(a: Athlete, ticks_left: int) -> void:
	if a.swinging and not a.swing_hit:
		return          # already pre-swinging for this contact (an old follow-through is restarted)
	# swing_charging stays as it was: the AI still reads it until the contact is resolved
	a.swinging = true
	a.swing_hit = false
	a.swing_t = maxf(0.0, Athlete.SWING_FWD - float(ticks_left) * DT)

## Apply a confirmed stroke: the only place a player changes the shuttle's velocity.
func _commit_shot(i: int, e: Dictionary, serving: bool) -> void:
	var a: Athlete = ath[i]
	var side := a.side
	var pose: Dictionary = e.pose
	var kind := Rig.game_kind(e.kind)
	var tgt: Vector3 = e.target
	var fast: bool = e.get("fast", false)
	var info := {"kind": e.kind, "wanted": e.wanted, "cut": e.get("cut", false), "hand": pose.hand, "fast": fast, "air": pose.air}
	_finish_press(i, "hit", ("downgrade:" + e.downgrade) if e.get("downgrade", "") != "" else "", {
		"lock_tick": e.locked_at, "contact_tick": e.at, "wanted": e.wanted, "kind": e.kind, "downgrade": e.get("downgrade", ""),
		"hand": pose.hand, "cut": e.get("cut", false), "q": pose.q, "reach_radius": pose.radius, "reach_error": e.get("reach_error", 0.0),
		"aim": "%.2f/%.2f" % [e.get("aim_x", 0.0), e.get("aim_y", 0.0)], "landing": "%.2f/%.2f" % [tgt.x * side, tgt.z * side]})
	_end_flight("hit_by_%d" % i, -1)      # closes the flight BEFORE last_hitter changes: the hitter was its receiver
	_new_flight(e.kind)
	var stroke: String = {"FH": "fore", "BH": "back", "ATH": "head"}[pose.hand]
	vel = Vector3(e.v.x * side, e.v.y, e.v.z * side)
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
	serve_active = serving
	phase = Phase.RALLY
	last_hitter = i
	since_hit = 0.0
	rally += 1
	longest = maxi(longest, rally)
	if is_human[i]:
		emit_signal("press_outcome", i, "hit", info)
	var r := 1 - i
	wins[r].incoming(flight_id, e.kind in ["smash", "jump_smash", "half", "kill"])
	ath[r].steps.opponent_contact()
	if kind in ["smash", "slice"] or (kind == "half_smash" and pose.air):
		stats.smash[i] += 1
	emit_signal("hit", i, kind, vel.length(), pose.q, shuttle)
