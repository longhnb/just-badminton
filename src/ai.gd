extends RefCounted
## Opponent. Reads the shuttle like a player would, then drives an Athlete through the same
## Command the human uses (move / sprint / jump hold / swing hold / aim / WASD shaping).
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Command = preload("res://src/command.gd")
const Match = preload("res://src/match_sim.gd")
const Court = preload("res://src/court.gd")
const Shots = preload("res://src/shots.gd")
const DT := Flight.DT

## reaction  seconds before it starts moving after you hit          speed   share of top speed it uses
## err       placement noise (metres)                                 smash   chance to commit to a jump smash
## attack    chance to pick an attacking shot (drive/kill/push/smash) dive    chance to lunge
## sprint    may sprint                                               tricks  chance of drop / net shots
## "novice" is a calibration opponent (not selectable): a casual human.
const LEVELS := {
	"easy": {"reaction": 0.55, "speed": 0.68, "sprint": false, "err": 1.9, "smash": 0.0, "attack": 0.0, "dive": 0.0, "tricks": 0.05, "accuracy": 0.4},
	"medium": {"reaction": 0.32, "speed": 0.82, "sprint": true, "err": 1.0, "smash": 0.2, "attack": 0.2, "dive": 0.2, "tricks": 0.1, "accuracy": 0.75},
	"hard": {"reaction": 0.17, "speed": 0.96, "sprint": true, "err": 0.4, "smash": 0.65, "attack": 0.5, "dive": 0.6, "tricks": 0.25, "accuracy": 1.0},
	"novice": {"reaction": 0.38, "speed": 0.8, "sprint": true, "err": 1.3, "smash": 0.1, "attack": 0.1, "dive": 0.1, "tricks": 0.15, "accuracy": 0.5},
}

var i := 1
var cfg: Dictionary = LEVELS["medium"]
var cmd := Command.new()
var rng := RandomNumberGenerator.new()
var stage := 0
var wait := 0.0
var hold_t := 0.0
var replan := 0.0
var mode := "ground"
var plan_t := 9.0
var plan_p := Vector3.ZERO
var planned := false
var charge_goal := 0.7
var plan_v := Vector3.ZERO
var plan_kind := "clear"
var aim_goal := Vector3.ZERO
var key_goal := Vector2.ZERO
var dived := false
var last_phase := -1

func _init(idx: int = 1, level: String = "medium", seed_value: int = 7) -> void:
	i = idx
	cfg = LEVELS[level]
	rng.seed = seed_value + idx * 101

func home(side: float, opp: Vector3) -> Vector3:
	return Vector3(clampf(-opp.x * 0.25, -0.8, 0.8), 0.0, side * Court.SERVE_Z)

func _toward(a: Athlete, p: Vector3, hurry: float) -> void:
	var d := Vector2(p.x - a.pos.x, p.z - a.pos.z)
	cmd.move = (d / 0.5).limit_length(1.0) * float(cfg.speed)
	cmd.sprint = cfg.sprint and d.length() > hurry

func think(m: Match) -> Command:
	if m.gameplay_v2:
		return _think_v2(m)
	cmd.clear_pulses()
	cmd.move = Vector2.ZERO
	cmd.sprint = false
	cmd.key = Vector2.ZERO
	var a: Athlete = m.ath[i]
	var o: Athlete = m.ath[1 - i]
	var side := a.side
	if m.phase != last_phase:
		if m.phase != Match.Phase.TOSS:
			stage = 0
			wait = rng.randf_range(0.5, 1.0)
		planned = false
		hold_t = 0.0
		last_phase = m.phase
	cmd.aim = aim_goal
	match m.phase:
		Match.Phase.SERVE:
			if m.server == i:
				_serve(m, a)
			else:
				cmd.move = Vector2.ZERO
		Match.Phase.TOSS:
			if m.server == i:
				_serve(m, a)
		Match.Phase.RALLY:
			_rally(m, a, o)
		_:
			cmd.swing_down = false
			cmd.jump_down = false
	return cmd

func _serve(m: Match, a: Athlete) -> void:
	var side := a.side
	if m.phase == Match.Phase.SERVE:
		wait -= DT
		if wait <= 0.0 and m.timer <= 0.0:
			var short := rng.randf() < 0.55
			charge_goal = 0.25 if short else 0.9
			aim_goal = Vector3(m.serve_target_sign * rng.randf_range(0.8, 2.0), 0.0, -side * (Court.SHORT + 0.3 if short else Court.HALF_L - 0.4))
			cmd.aim = aim_goal
			cmd.swing_press = true
			cmd.swing_down = true
			stage = 1
			wait = 0.22
	else:
		cmd.aim = aim_goal
		wait -= DT
		if stage == 1 and wait <= 0.0:
			cmd.swing_press = true
			cmd.swing_down = true
			stage = 2
			hold_t = 0.0
		elif stage == 2:
			hold_t += DT
			cmd.swing_down = true
			if hold_t >= charge_goal * Athlete.SWING_CHARGE_TIME:
				cmd.swing_down = false
				cmd.swing_release = true
				stage = 3

func _rally(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	cmd.aim = aim_goal
	var hp := home(side, o.pos)
	if m.last_hitter == i or m.since_hit < cfg.reaction:
		planned = false
		dived = false
		replan = 0.0
		if a.swinging or a.swing_charging:
			cmd.swing_down = a.swing_charging
		if a.jump_charging:
			cmd.jump_down = false
			cmd.jump_release = true
		_toward(a, hp, 2.5)
		return
	replan -= DT
	if replan <= 0.0:
		replan = 0.07
		_plan(m, a, o)
	if not planned:
		_toward(a, hp, 3.0)
		return
	plan_t -= DT
	# stand behind the point of contact so the shuttle arrives in front of the body
	var stand := Vector3(plan_p.x - 0.22 * side, 0.0, plan_p.z + 0.5 * side)
	var dist := Vector2(stand.x - a.pos.x, stand.z - a.pos.z).length()
	var tleft := maxf(plan_t, 0.05)
	_toward(a, stand, Athlete.WALK * tleft * 0.85)
	if dist < 0.1:
		cmd.move = Vector2.ZERO
	# lunge for it
	if not dived and a.grounded and plan_t < 0.38 and dist > 1.15 and a.stamina > 0.3 and rng.randf() < cfg.dive * 0.1:
		cmd.dive = true
		cmd.dive_dir = Vector2(stand.x - a.pos.x, stand.z - a.pos.z)
		dived = true
	# jump timing so the apex meets the shuttle
	if mode == "jump":
		if not a.jump_charging and a.grounded and plan_t < 0.78 and plan_t > 0.3 and not a.swing_charging:
			cmd.jump_press = true
			cmd.jump_down = true
			cmd.swing_press = true
			cmd.swing_down = true
			hold_t = 0.0
		elif a.jump_charging:
			cmd.jump_down = a.jump_charge < 0.7
			cmd.jump_release = a.jump_charge >= 0.7
			cmd.swing_down = true
		elif a.swing_charging:
			cmd.swing_down = true
	else:
		var lead := charge_goal * Athlete.SWING_CHARGE_TIME + 0.06
		if not a.swing_charging and not a.swinging and plan_t < lead and a.can_act() and (dist < 1.0 or plan_t < 0.22):
			# running late: shorten the charge so the touch still lands (a soft shot beats a miss)
			if plan_t < charge_goal * Athlete.SWING_CHARGE_TIME:
				charge_goal = maxf(plan_t - 0.04, 0.05) / Athlete.SWING_CHARGE_TIME
			cmd.swing_press = true
			cmd.swing_down = true
			hold_t = 0.0
		elif a.swing_charging:
			cmd.swing_down = true
	if a.swinging:
		cmd.key = key_goal          # keys are read at the moment of contact, after the release
	if a.swing_charging:
		hold_t += DT
		cmd.swing_down = true
		cmd.key = key_goal
		var near := m.in_reach(i)
		var ready := hold_t >= charge_goal * Athlete.SWING_CHARGE_TIME * 0.92
		var good := ready and (near or plan_t < 0.1) if mode == "ground" else near and ready and (a.pos.y > 0.3 and a.vel.y < 1.6 or plan_t < 0.0)
		if good or hold_t > charge_goal * Athlete.SWING_CHARGE_TIME + 0.3:
			cmd.swing_down = false
			cmd.swing_release = true
			cmd.key = key_goal

func _plan(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	var p := m.shuttle
	var v := m.vel
	var t := 0.0
	var ground_p := Vector3.ZERO
	var ground_t := -1.0
	var ground_v := Vector3.ZERO
	var jump_p := Vector3.ZERO
	var jump_t := -1.0
	var jump_v := Vector3.ZERO
	var lp := p
	for n in 520:
		v = Flight.advance(v, m.curve)
		lp += v * DT
		t += DT
		if lp.y <= 0.0:
			break
		if lp.z * side > 0.0 and v.y < 0.0:
			if jump_t < 0.0 and lp.y <= 2.7 and lp.y >= 2.0:
				jump_p = lp
				jump_t = t
				jump_v = v
			if lp.y <= 1.3:
				ground_p = lp
				ground_t = t
				ground_v = v
				break
	if ground_t < 0.0:
		if jump_t < 0.0:
			planned = false
			return
		ground_p = lp
		ground_t = t
		ground_v = v
	# jump smash only if there's time to get under it and the dice (difficulty) say so
	var want_jump := false
	if _locked_rally == m.rally and mode == "jump" and jump_t > 0.25:
		want_jump = true
	elif jump_t > 0.85:
		var dj := Vector2(jump_p.x - 0.22 * side - a.pos.x, jump_p.z + 0.5 * side - a.pos.z).length()
		if dj < Athlete.SPRINT * (jump_t - 0.25) and a.stamina > 0.3:
			want_jump = _roll_jump(m)
			if want_jump:
				_locked_rally = m.rally
	var was_mode := mode
	if want_jump:
		mode = "jump"
		plan_p = jump_p
		plan_t = jump_t
		plan_v = jump_v
	else:
		mode = "ground"
		plan_p = ground_p
		plan_t = ground_t
		plan_v = ground_v
	planned = true
	if was_mode != mode or not a.swing_charging:
		_choose_shot(m, a, o)

var _locked_rally := -1
var _jump_rolled := -1
var _jump_ok := false
func _roll_jump(m: Match) -> bool:
	if _jump_rolled != m.rally:
		_jump_rolled = m.rally
		_jump_ok = rng.randf() < cfg.smash
	return _jump_ok

## Decide what to play, then find the charge + keys that make the shared rules (Shots.select)
## produce it. The AI uses the same inputs as the human, nothing more.
func _choose_shot(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	var err: float = cfg.err
	var ox := o.pos.x
	var reach_x := Court.HALF_W - 0.35
	var tx := -signf(ox) * 0.75 * Court.HALF_W if absf(ox) > 0.3 else (0.75 if rng.randf() < 0.5 else -0.75) * Court.HALF_W
	tx = clampf(tx + rng.randf_range(-err, err) * 0.7, -reach_x, reach_x)
	var depth := absf(o.pos.z) / Court.HALF_L          # 1 = opponent on the baseline
	var opp_deep := depth > 0.45
	var opp_net := depth < 0.4
	var h := plan_p.y
	var dn := absf(plan_p.z)
	var airborne := mode == "jump"
	var fast := plan_v.length() > Shots.FAST_INCOMING and plan_v.y < -1.5
	var atk: float = cfg.attack
	var trick: float = cfg.tricks
	var r := rng.randf()
	var kind := "clear"
	var t := 0.82
	if fast and h < Shots.HIGH + 0.1:
		kind = "lift" if (r < 0.6 or atk <= 0.0) else "block"
		t = 0.9 if kind == "lift" else 0.2
	elif airborne:
		if r < 0.6:
			kind = "smash"
			t = 0.9 if opp_net else rng.randf_range(0.25, 0.6)
		elif r < 0.85:
			kind = "slice"
			t = rng.randf_range(0.2, 0.55)
		else:
			kind = "drop"
			t = rng.randf_range(0.1, 0.5)
	elif dn < Shots.NET_ZONE and h > Court.NET_H + 0.1 and h >= 1.25:
		if r < atk:
			kind = "kill"
			t = rng.randf_range(0.0, 0.5)
		else:
			kind = "net"
			t = rng.randf_range(0.0, 0.6)
	elif h < 1.05:
		if dn < 3.0 * Court.K and r < trick:
			kind = "net"
			t = rng.randf_range(0.0, 0.6)
		elif dn < 3.0 * Court.K and r < trick + atk * 0.5:
			kind = "push"
			t = rng.randf_range(0.5, 1.0)
		else:
			kind = "lift"
			t = rng.randf_range(0.55, 1.0)
	elif h < Shots.HIGH:
		if opp_deep and r < trick:
			kind = "drop"
			t = rng.randf_range(0.0, 0.7)
		elif r < trick + atk * 0.5:
			kind = "drive"
			t = rng.randf_range(0.4, 1.0)
		else:
			kind = "clear"
			t = rng.randf_range(0.4, 1.0)
	else:
		if r < atk * 0.7:
			kind = "smash"
			t = 0.9 if opp_net else rng.randf_range(0.25, 0.6)
		elif opp_deep and r < atk * 0.7 + trick:
			kind = "drop"
			t = rng.randf_range(0.0, 0.7)
		else:
			kind = "clear"
			t = rng.randf_range(0.4, 1.0)
	t = clampf(t + rng.randf_range(-err, err) * 0.18, 0.0, 1.0)
	plan_kind = kind
	var intent := _intent(m, a, kind)
	charge_goal = intent.c
	key_goal = intent.key
	aim_goal = Vector3(tx, 0.0, -side * lerpf(0.6, Court.HALF_L - 0.4, t))

## First (charge, keys) pair for which the shared selector returns `kind` at the planned contact.
func _intent(m: Match, a: Athlete, kind: String) -> Dictionary:
	var side := a.side
	var cands: Array = [Shots.intent_for(kind, side)]
	for c in [0.1, 0.3, 0.55, 0.9]:
		for k in [Vector2.ZERO, Vector2(0, -side), Vector2(0, side), Vector2(1, 0)]:
			cands.append({"c": c, "key": k})
	for cd in cands:
		var ctx := m.shot_ctx(i, cd.c, cd.key, false, plan_p, plan_v)
		ctx.airborne = mode == "jump"
		ctx.down = false
		ctx.behind = false
		ctx.stroke = "fore"
		if Shots.select(ctx) == kind:
			return cd
	return {"c": 0.3, "key": Vector2.ZERO}

# ------------------------------------------------------------------ gameplay_v2
# Same planner (_plan / _choose_shot pick the contact, the stroke and the target); only the OUTPUT differs:
# one intent pulse per flight (left / right / E on the human's keyboard), plus move, jump, lunge and aim.
const INTENT := {
	"clear": "safe", "lift": "safe", "serve_long": "safe",
	"drop": "soft", "net": "soft", "block": "soft", "serve_short": "soft",
	"smash": "attack", "slice": "attack", "half_smash": "attack", "kill": "attack", "drive": "attack", "push": "attack",
}
var _pressed_flight := -1
var _lead_flight := -1
var _jump_flight := -1
var _press_lead := 0.2
var _serve_intent := "safe"

func _think_v2(m: Match) -> Command:
	cmd.clear_pulses()
	cmd.move = Vector2.ZERO
	cmd.sprint = false
	cmd.key = Vector2.ZERO
	cmd.hit_mod = false
	var a: Athlete = m.ath[i]
	var o: Athlete = m.ath[1 - i]
	if m.phase != last_phase:
		if m.phase != Match.Phase.TOSS:
			stage = 0
			wait = rng.randf_range(0.5, 1.0)
		planned = false
		hold_t = 0.0
		last_phase = m.phase
	cmd.aim = aim_goal
	match m.phase:
		Match.Phase.SERVE, Match.Phase.TOSS:
			if m.server == i:
				_serve_v2(m, a)
		Match.Phase.RALLY:
			_rally_v2(m, a, o)
	return cmd

func _serve_v2(m: Match, a: Athlete) -> void:
	var side := a.side
	cmd.aim = aim_goal
	if m.phase == Match.Phase.SERVE:
		wait -= DT
		if wait <= 0.0 and m.timer <= 0.0:
			var short := rng.randf() < 0.55
			_serve_intent = "soft" if short else "safe"
			aim_goal = Vector3(m.serve_target_sign * rng.randf_range(0.8, 2.0), 0.0, -side * (Court.SHORT + 0.3 if short else Court.HALF_L - 0.4))
			cmd.aim = aim_goal
			cmd.hit = _serve_intent     # first press: toss
			stage = 1
			wait = 0.28
	elif stage == 1:
		wait -= DT
		if wait <= 0.0:
			cmd.hit = _serve_intent     # second press: strike as it falls
			stage = 2

func _rally_v2(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	cmd.aim = aim_goal
	var hp := home(side, o.pos)
	if m.last_hitter == i or m.since_hit < cfg.reaction:
		planned = false
		dived = false
		replan = 0.0
		_toward(a, hp, 2.5)
		return
	replan -= DT
	var committed_jump := _jump_flight == m.flight_id and not a.grounded
	if replan <= 0.0 and not committed_jump:     # once airborne the plan is frozen: replanning would drop the smash
		replan = 0.07
		_plan(m, a, o)
	if not planned:
		_toward(a, hp, 3.0)
		return
	plan_t -= DT
	# stand so the shuttle arrives ~0.42 m in front of the body and just inside the racket hand
	var stand := Vector3(plan_p.x - 0.1 * side, 0.0, plan_p.z + 0.42 * side)
	var dist := Vector2(stand.x - a.pos.x, stand.z - a.pos.z).length()
	_toward(a, stand, 99.0)
	if dist < 0.08:
		cmd.move = Vector2.ZERO
	# one lunge when it is too far to run to in time
	if not dived and a.grounded and plan_t < 0.3 and dist > 1.0 and rng.randf() < cfg.dive * 0.1:
		cmd.lunge = true
		dived = true
	if m.flight_id != _lead_flight:
		_lead_flight = m.flight_id
		_press_lead = clampf(0.15 + rng.randf_range(-1.0, 1.0) * float(cfg.err) * 0.045, 0.02, 0.3)
	if m.flight_id != _pressed_flight:
		if mode == "jump" and a.grounded and plan_t < 0.34 and plan_t > 0.1 and a.steps.jump_request == 0:
			cmd.jump_press = true
			_jump_flight = m.flight_id
		# the window is 0.2 s wide: press a little ahead of the contact, noisier on easy
		if plan_t < _press_lead:
			cmd.hit = INTENT.get(plan_kind, "safe")
			_pressed_flight = m.flight_id
