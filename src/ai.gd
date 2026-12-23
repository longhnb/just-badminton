extends RefCounted
## Opponent. Reads the shuttle like a player would, then drives an Athlete through the same
## Command the human uses (move / sprint / jump hold / swing hold / aim / WASD shaping).
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Command = preload("res://src/command.gd")
const Match = preload("res://src/match_sim.gd")
const DT := Flight.DT

const LEVELS := {
	"easy": {"reaction": 0.38, "err": 1.0, "smash": 0.30, "dive": 0.3, "accuracy": 0.55},
	"medium": {"reaction": 0.24, "err": 0.55, "smash": 0.60, "dive": 0.6, "accuracy": 0.8},
	"hard": {"reaction": 0.13, "err": 0.22, "smash": 0.88, "dive": 0.9, "accuracy": 1.0},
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
var aim_goal := Vector3.ZERO
var key_goal := Vector2.ZERO
var dived := false
var last_phase := -1

func _init(idx: int = 1, level: String = "medium", seed_value: int = 7) -> void:
	i = idx
	cfg = LEVELS[level]
	rng.seed = seed_value + idx * 101

func home(side: float, opp: Vector3) -> Vector3:
	return Vector3(clampf(-opp.x * 0.25, -0.8, 0.8), 0.0, side * 3.4)

func _toward(a: Athlete, p: Vector3, hurry: float) -> void:
	var d := Vector2(p.x - a.pos.x, p.z - a.pos.z)
	cmd.move = (d / 0.5).limit_length(1.0)
	cmd.sprint = d.length() > hurry

func think(m: Match) -> Command:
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
			aim_goal = Vector3(m.serve_target_sign * rng.randf_range(0.7, 1.9), 0.0, -side * (rng.randf_range(2.6, 3.4) if short else rng.randf_range(5.0, 6.1)))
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
		if not a.swing_charging and not a.swinging and plan_t < charge_goal * Athlete.SWING_CHARGE_TIME + 0.12 and a.can_act():
			cmd.swing_press = true
			cmd.swing_down = true
			hold_t = 0.0
		elif a.swing_charging:
			cmd.swing_down = true
	if a.swing_charging:
		hold_t += DT
		cmd.swing_down = true
		cmd.key = key_goal
		var near := m.in_reach(i)
		var good := near and (mode == "ground" or a.pos.y > 0.3 and a.vel.y < 1.6 or plan_t < 0.0)
		if good or hold_t > 1.1:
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
	var jump_p := Vector3.ZERO
	var jump_t := -1.0
	var lp := p
	for n in 520:
		v = Flight.advance(v, m.curve)
		lp += v * DT
		t += DT
		if lp.y <= 0.0:
			break
		if lp.z * side > 0.0 and v.y < 0.0:
			if jump_t < 0.0 and lp.y <= 2.55 and lp.y >= 1.95:
				jump_p = lp
				jump_t = t
			if lp.y <= 1.45:
				ground_p = lp
				ground_t = t
				break
	if ground_t < 0.0:
		if jump_t < 0.0:
			planned = false
			return
		ground_p = lp
		ground_t = t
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
	else:
		mode = "ground"
		plan_p = ground_p
		plan_t = ground_t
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

func _choose_shot(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	var err: float = cfg.err
	var ox := o.pos.x
	var tx := -signf(ox) * 1.85 if absf(ox) > 0.25 else (1.85 if rng.randf() < 0.5 else -1.85)
	tx = clampf(tx + rng.randf_range(-err, err) * 0.8, -2.45, 2.45)
	var opp_deep := absf(o.pos.z) > 4.4
	var opp_net := absf(o.pos.z) < 3.0
	key_goal = Vector2.ZERO
	if mode == "jump":
		charge_goal = 0.9
		var tz := 2.6 if not opp_net else 4.6
		aim_goal = Vector3(tx, 0.0, -side * (tz + rng.randf_range(-err, err) * 0.5))
		if rng.randf() < 0.35:
			key_goal = Vector2(0, -side)  # power smash
	elif plan_p.y < 1.05:
		charge_goal = 0.65
		if opp_deep and rng.randf() < 0.55:
			aim_goal = Vector3(tx * 0.5, 0.0, -side * 1.3)
			key_goal = Vector2(0, side)  # net shot (S while low)
			charge_goal = 0.4
		else:
			aim_goal = Vector3(tx, 0.0, -side * (5.7 + rng.randf_range(-err, err) * 0.3))
	else:
		if opp_deep and rng.randf() < 0.5:
			charge_goal = 0.5
			aim_goal = Vector3(tx * 0.6, 0.0, -side * (1.7 + rng.randf_range(0, err) * 0.4))
			key_goal = Vector2(0, side)  # drop
		else:
			charge_goal = 0.7
			aim_goal = Vector3(tx, 0.0, -side * (5.8 + rng.randf_range(-err, err) * 0.3))
