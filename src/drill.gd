extends RefCounted
## Pure simulation for P2.3 Practice Drills (10 shots each).
## No render node reads; deterministic RNG seeded from (drill_id, attempt_seed).
## Feeds go through the real stroke pipeline: Stroke.pose -> choose -> Solver.solve -> Match._commit_shot.
## The feeder alone picks an exact spot; a player only picks a side.
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Stroke = preload("res://src/stroke.gd")
const Solver = preload("res://src/solver.gd")
const Court = preload("res://src/court.gd")
const Rig = preload("res://src/rig.gd")
const Flight = preload("res://src/flight.gd")
const DT := Flight.DT

const IDS := ["smash_defense", "corners", "serve"]
const TITLES := {
	"smash_defense": "SMASH DEFENSE",
	"corners": "4 CORNERS",
	"serve": "SERVE",
}
const TOTAL_SHOTS := 10
const WAIT_TICKS := 144       # ~1.2 s between shots
const PREP_TICKS := 72        # ~0.6 s racket raise before feeding
const JUMP_WAIT_TICKS := 36   # ~0.3 s after jump press (near apex)
const FEEDER_Z := -5.5        # world Z (opponent side)

const REASON_VI := {
	"OUT": "Ngoài sân",
	"NET": "Mắc lưới",
	"OWN SIDE": "Rơi sân nhà",
	"SERVICE FAULT": "Lỗi giao cầu",
	"MISSED SERVE": "Giao hụt",
	"wrong_zone": "Sai vùng",
	"wrong_button": "Sai nút",
	"not_returned": "Không đỡ được",
}

var id := "smash_defense"
var rng := RandomNumberGenerator.new()
var total := TOTAL_SHOTS
var plan: Array = []
var index := 0
var returned := 0
var in_zone := 0
var done := false
var last_reason := ""
var results: Array = []

# Internal state machine for the current shot
var state := "prep"           # "wait" | "prep" | "jump" | "live" | "serve_live" | "finished"
var timer_ticks := 0
var player_hit := false
var player_kind := ""
var player_cmd := ""
var scored_reason := ""
var scored_winner := -1
var _feeder_cmd := Command.new()

func _init(drill_id: String, attempt_seed := 1) -> void:
	id = drill_id if drill_id in IDS else "smash_defense"
	rng.seed = hash(Vector2i(IDS.find(id) + 1, attempt_seed))
	_build_plan()

func title() -> String:
	return str(TITLES.get(id, id))

func _build_plan() -> void:
	plan.clear()
	match id:
		"smash_defense":
			for i in TOTAL_SHOTS:
				var is_jump := i >= 3
				var tx := 0.0
				var depth := 3.75
				if i < 3:
					tx = -1.2 if i % 2 == 0 else 1.2
					depth = rng.randf_range(3.52, 4.0)
				elif i < 7:
					tx = 1.2 if (i - 3) % 2 == 0 else -1.2
					depth = rng.randf_range(4.0, 4.5)
				else:
					var opts := [-1.2, 0.0, 1.2]
					tx = opts[rng.randi() % opts.size()]
					depth = rng.randf_range(4.0, 4.5)
				var front_zone := Rect2(-Court.HALF_W, -3.0, Court.HALF_W * 2.0, 3.0)
				var back_zone := Rect2(-Court.HALF_W, -Court.HALF_L, Court.HALF_W * 2.0, Court.HALF_L - 5.0)
				plan.append({
					"kind": "jump_smash" if is_jump else "half",
					"jump": is_jump,
					"mod": not is_jump,
					"feed_target": Vector3(tx, 0.0, depth),
					"cmd": "soft",
					"target_center": Vector3(0.0, 0.0, -1.8),
					"zones": [front_zone, back_zone],
				})
		"corners":
			var order: Array[String] = ["fl", "fr", "bl", "br", "fl", "fr", "bl", "br"]
			order.append(["fl", "fr"][rng.randi() % 2])
			order.append(["bl", "br"][rng.randi() % 2])
			for i in range(order.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var tmp: String = order[i]
				order[i] = order[j]
				order[j] = tmp
			for i in TOTAL_SHOTS:
				var c: String = order[i]
				var is_front := c.begins_with("f")
				var sx := -1.0 if c.ends_with("l") else 1.0
				var z_rect: Rect2
				var tc: Vector3
				if is_front:
					z_rect = Rect2(-Court.HALF_W if sx < 0 else 1.0, -2.2, Court.HALF_W - 1.0, 2.2)
					tc = Vector3(sx * 2.05, 0.0, -1.2)
				else:
					z_rect = Rect2(-Court.HALF_W if sx < 0 else 1.0, -Court.HALF_L, Court.HALF_W - 1.0, Court.HALF_L - 5.0)
					tc = Vector3(sx * 2.05, 0.0, -6.5)
				var feed_x := 0.0 if i < 5 else (-1.5 if (i - 5) % 2 == 0 else 1.5)
				var feed_d := rng.randf_range(4.6, 5.6)
				plan.append({
					"corner": c,
					"jump": false,
					"mod": false,
					"feed_target": Vector3(feed_x, 0.0, feed_d),
					"cmd": "soft" if is_front else "safe",
					"target_center": tc,
					"zones": [z_rect],
				})
		"serve":
			var seq: Array[String] = ["soft", "soft", "soft", "soft", "safe", "safe", "safe", "attack", "attack", "attack"]
			for i in TOTAL_SHOTS:
				var cmd: String = seq[i]
				# score[0] = i -> even: player stands on +X side, serves to -X; odd: player on -X, serves to +X
				var box_sign := -1.0 if i % 2 == 0 else 1.0
				var near_t := i % 4 < 2
				var x_lo := 0.25 if near_t else 1.80
				var x_hi := 1.30 if near_t else 3.00
				var z_lo := 2.44
				var z_hi := 2.90       # a short serve lands 2.69 m deep
				if cmd == "safe":
					z_lo = 7.0
					z_hi = Court.HALF_L
				elif cmd == "attack":
					z_lo = 6.5
					z_hi = Court.HALF_L
				var rect_x := box_sign * x_hi if box_sign < 0 else x_lo
				var rect := Rect2(rect_x, -z_hi, x_hi - x_lo, z_hi - z_lo)
				var tc := Vector3(box_sign * (x_lo + x_hi) * 0.5, 0.0, -(z_lo + z_hi) * 0.5)
				plan.append({
					"cmd": cmd,
					"target_center": tc,
					"zones": [rect],
				})

func spec() -> Dictionary:
	if index >= 0 and index < plan.size():
		return plan[index]
	return plan[plan.size() - 1]

func zones() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var st := spec()
	for r in st.get("zones", []):
		out.append(r)
	return out

func shot_ready() -> bool:
	return id == "serve" and state == "serve_live" and not done

func setup(m: Match) -> void:
	m.auto_reset = false
	m.target_score = 30
	m.score = [0, 0]
	m.server = 0 if id == "serve" else 1
	m.is_human = [true, false]
	if not m.hit.is_connected(_on_hit):
		m.hit.connect(_on_hit)
	if not m.scored.is_connected(_on_scored):
		m.scored.connect(_on_scored)
	index = 0
	returned = 0
	in_zone = 0
	done = false
	last_reason = ""
	results.clear()
	_begin_shot(m, true)

func _begin_shot(m: Match, first_shot: bool) -> void:
	player_hit = false
	player_kind = ""
	player_cmd = ""
	scored_reason = ""
	scored_winner = -1
	_feeder_cmd = Command.new()
	if id == "serve":
		m.score[0] = index
		m.server = 0
		m.reset_serve()
		# Keep the CPU completely out of the way for serve drill
		m.ath[1].pos = Vector3(0.0, 0.0, -7.8)
		m.ath[1].prev_pos = m.ath[1].pos
		m.ath[1].steps.feet = Vector3(0.0, 0.0, 7.8)
		state = "serve_live"
		return
	var saved_p0: Vector3 = m.ath[0].pos
	var saved_steps = m.ath[0].steps
	m.score[0] = index
	m.server = 1
	m.reset_serve()
	# Place feeder at z = -5.5 m
	m.ath[1].pos = Vector3(0.0, 0.0, FEEDER_Z)
	m.ath[1].prev_pos = m.ath[1].pos
	m.ath[1].steps.feet = Vector3(0.0, 0.0, -FEEDER_Z)
	m.ath[1].swing_charging = true
	m.ath[1].swing_charge = 1.0
	if first_shot:
		m.ath[0].pos = Vector3(0.0, 0.0, Court.SERVE_Z)
		m.ath[0].prev_pos = m.ath[0].pos
		m.ath[0].steps.feet = Vector3(0.0, 0.0, Court.SERVE_Z)
	else:
		# Player runs back manually — no teleport!
		m.ath[0].pos = saved_p0
		m.ath[0].prev_pos = saved_p0
		m.ath[0].steps = saved_steps
	timer_ticks = PREP_TICKS
	state = "prep"
	m.phase = Match.Phase.SERVE
	m.last_hitter = -1
	m.pending = {}
	m.vel = Vector3.ZERO
	m.shuttle = _feeder_hold_pos(m)
	m.prev_shuttle = m.shuttle

func _feeder_hold_pos(m: Match) -> Vector3:
	return m.ath[1].pos + Vector3(-0.17, 2.05, 0.25)

func _on_hit(i: int, kind: String, _speed: float, _q: float, _at: Vector3) -> void:
	if i == 0 and not player_hit:
		player_hit = true
		player_kind = kind

func _on_scored(w: int, reason: String) -> void:
	scored_winner = w
	scored_reason = reason

func step(m: Match, c0: Command) -> void:
	if done:
		return
	_feeder_cmd.clear_pulses()
	_feeder_cmd.move = Vector2.ZERO
	if c0.hit != "" and not player_hit:
		player_cmd = c0.hit
	match state:
		"wait":
			# Keep ticking in Phase.POINT: shuttle stays on floor, player runs back, previous zone stays visible
			m.tick(c0, _feeder_cmd)
			if timer_ticks > 0:
				timer_ticks -= 1
			if timer_ticks <= 0 and m.ath[0].steps.phase != "down":
				index += 1
				_begin_shot(m, false)
		"prep":
			m.ath[0].step(c0, Court.rally_bounds())
			m.ath[1].swing_charging = true
			m.ath[1].swing_charge = 1.0
			m.shuttle = _feeder_hold_pos(m)
			m.prev_shuttle = m.shuttle
			timer_ticks -= 1
			if timer_ticks <= 0:
				var st := spec()
				if st.get("jump", false):
					_feeder_cmd.jump_press = true
					m.ath[1].step(_feeder_cmd, Court.rally_bounds())
					_feeder_cmd.clear_pulses()
					timer_ticks = JUMP_WAIT_TICKS
					state = "jump"
				else:
					_fire_feed(m, st)
		"jump":
			m.ath[0].step(c0, Court.rally_bounds())
			m.ath[1].step(_feeder_cmd, Court.rally_bounds())
			m.shuttle = _feeder_hold_pos(m)
			m.prev_shuttle = m.shuttle
			timer_ticks -= 1
			if timer_ticks <= 0:
				_fire_feed(m, spec())
		"live":
			# Feeder stands still and never returns
			m.tick(c0, _feeder_cmd)
			if m.phase == Match.Phase.POINT or m.phase == Match.Phase.OVER:
				_judge_shot(m)
		"serve_live":
			m.tick(c0, _feeder_cmd)
			if m.phase == Match.Phase.POINT or m.phase == Match.Phase.OVER:
				_judge_shot(m)

func _fire_feed(m: Match, st: Dictionary) -> void:
	var a1 = m.ath[1]
	var side: float = a1.side
	var feet_local := Rig.to_local(a1.pos, side)
	var is_jump: bool = st.get("jump", false)
	var contact_y := feet_local.y + (2.15 if is_jump else 2.08)
	var p_local := Vector3(0.17, contact_y, feet_local.z - 0.25)
	var pose := Stroke.pose(a1.steps, p_local, 1, true)
	if pose.error != "":
		pose = {
			"point": p_local, "q": 1.0, "hand": "FH", "high": true,
			"air": is_jump, "front": 0.25, "height": contact_y - feet_local.y,
			"low": false, "radius": 0.9,
		}
	var wt: Vector3 = st.feed_target
	var target_local := Rig.to_local(wt, side)
	var cmd_name: String = "attack" if id == "smash_defense" else "safe"
	var mod_flag: bool = st.get("mod", false)
	var kind := Stroke.choose(cmd_name, mod_flag, pose, false, false)
	var shot := Solver.solve(p_local, target_local, kind)
	if not shot.ok:
		kind = Stroke.choose("safe", false, pose, false, false)
		shot = Solver.solve(p_local, target_local, kind)
	shot.merge({"kind": kind, "wanted": kind, "pose": pose, "target": target_local, "aim": 0.0}, true)
	shot["at"] = m.sim_tick
	shot["pressed"] = m.sim_tick
	shot["locked_at"] = m.sim_tick
	shot["cmd"] = cmd_name
	m.shuttle = Rig.to_local(p_local, side)
	m.prev_shuttle = m.shuttle
	m._commit_shot(1, shot, false)
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	state = "live"

func _judge_shot(m: Match) -> void:
	var st := spec()
	var ok_ret := false
	var ok_zone := false
	var reason := ""
	var lp: Vector3 = m.landed_at
	if id == "serve":
		var legal := scored_reason == "SERVICE IN" and scored_winner == 0
		ok_ret = legal
		if not legal:
			reason = str(REASON_VI.get(scored_reason, scored_reason))
		else:
			var in_rect := _in_any_zone(lp, st.zones)
			var want_flight: String = {"soft": "short_serve", "safe": "high_serve", "attack": "flick"}[st.cmd]
			if not in_rect:
				reason = REASON_VI.wrong_zone
			elif m.flight_kind != want_flight:
				reason = REASON_VI.wrong_button
			else:
				ok_zone = true
	else:
		if not player_hit:
			reason = REASON_VI.not_returned
		elif scored_winner != 0 or scored_reason != "IN":
			reason = str(REASON_VI.get(scored_reason, scored_reason))
		else:
			ok_ret = true
			if id == "smash_defense":
				var depth := absf(lp.z)
				var is_soft := player_kind in ["block", "drop", "net"]
				var is_safe := player_kind in ["lift", "clear"]
				if (is_soft and depth <= 3.0) or (is_safe and depth >= 5.0):
					ok_zone = true
				elif depth <= 3.0 or depth >= 5.0:
					reason = REASON_VI.wrong_button
				else:
					reason = REASON_VI.wrong_zone
			elif id == "corners":
				var in_rect := _in_any_zone(lp, st.zones)
				var want_cmd: String = st.cmd
				var right_btn := (want_cmd == "soft" and player_kind in ["block", "drop", "net"]) or (want_cmd == "safe" and player_kind in ["clear", "lift", "kill"])
				if not in_rect:
					reason = REASON_VI.wrong_zone
				elif not right_btn:
					reason = REASON_VI.wrong_button
				else:
					ok_zone = true
	if ok_ret:
		returned += 1
	if ok_zone:
		in_zone += 1
	last_reason = reason
	results.append({"index": index, "returned": ok_ret, "in_zone": ok_zone, "reason": reason, "landed": lp, "kind": player_kind})
	if index + 1 >= total:
		index += 1
		done = true
		state = "finished"
	else:
		timer_ticks = WAIT_TICKS
		state = "wait"

static func _in_any_zone(p: Vector3, rects: Array) -> bool:
	var pt := Vector2(p.x, p.z)
	for r: Rect2 in rects:
		if r.has_point(pt):
			return true
	return false
