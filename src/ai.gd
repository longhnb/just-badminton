extends RefCounted
## Opponent. Reads the shuttle like a player would, then drives an Athlete through the same
## Command the human uses: move, jump, dive, aim and one press per flight.
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Command = preload("res://src/command.gd")
const Match = preload("res://src/match_sim.gd")
const Court = preload("res://src/court.gd")
const Shots = preload("res://src/shots.gd")
const Rig = preload("res://src/rig.gd")
const DT := Flight.DT
const JUMP_RUN_SPEED := 5.9   # m/s the jump-smash decision assumes it can cover ground at
const DIVE_REACH := 3.2       # metres a dive can still make up
const PLAYS_DEEP := 0.62      # your depth (1 = baseline) past which a drop is worth it, and below which you are crowding the net
const PLAYS_UP := 0.32
const CORNER_RUN := 3         # shots running it will send into one quarter of your court while you cover it
const LEFT_OPEN := 4.5         # metres from every one of those spots at which you have left that corner open
const SERVE_REACTION := 0.17   # seconds: receivers watch the server's toss, not a mid-rally surprise

## reaction  seconds before it starts moving after you hit          speed   share of top speed it uses
## err       placement noise (metres)                                 smash   chance to commit to a jump smash
## attack    chance to pick an attacking shot (drive/kill/push/smash) dive    willingness to dive for a save
## tricks    chance of drop / net shots
## tactics   reads how deep you stand (drop when you hang back, over your head when you crowd the net)
##           and does not keep hitting a corner you are covering
## "novice" is a calibration opponent (not selectable): a casual human.
const LEVELS := {
	"easy": {"reaction": 0.55, "speed": 0.68, "err": 1.9, "hand": 1.25, "smash": 0.0, "attack": 0.0, "dive": 0.0, "tricks": 0.05, "tactics": false},
	"medium": {"reaction": 0.32, "speed": 0.82, "err": 1.0, "hand": 0.95, "smash": 0.2, "attack": 0.2, "dive": 0.2, "tricks": 0.1, "tactics": true},
	"hard": {"reaction": 0.17, "speed": 0.96, "err": 0.4, "hand": 0.6, "smash": 0.65, "attack": 0.5, "dive": 0.6, "tricks": 0.25, "tactics": true},
	"novice": {"reaction": 0.38, "speed": 0.8, "err": 1.3, "hand": 1.05, "smash": 0.1, "attack": 0.1, "dive": 0.1, "tricks": 0.15, "tactics": false},
}
const AIM_DEPTH := {
	"clear": 6.15, "lift": 5.88, "drop": 1.52, "net": 0.81, "block": 2.10,
	"push": 3.55, "drive": 5.55, "kill": 2.20, "smash": 4.85, "short_smash": 4.19,
}

var i := 1
var cfg: Dictionary = LEVELS["medium"]
var cmd := Command.new()
var rng := RandomNumberGenerator.new()
var stage := 0
var wait := 0.0
var replan := 0.0
var mode := "ground"
var plan_t := 9.0
var plan_p := Vector3.ZERO
var planned := false
var plan_v := Vector3.ZERO
var plan_kind := "clear"
var aim_goal := Vector3.ZERO
var _dive_decided_flight := -1
var _landings: Array[Vector3] = []   # where its last few shots of this rally came down
var _seen_flight := -1
var last_phase := -1

func _init(idx: int = 1, level: String = "medium", seed_value: int = 7) -> void:
	i = idx
	cfg = LEVELS[level]
	rng.seed = seed_value + idx * 101

func home(side: float, opp: Vector3) -> Vector3:
	return Vector3(clampf(-opp.x * 0.25, -0.8, 0.8), 0.0, side * Court.SERVE_Z)

func _toward(a: Athlete, p: Vector3) -> void:
	var d := Vector2(p.x - a.pos.x, p.z - a.pos.z)
	cmd.move = (d / 0.5).limit_length(1.0) * float(cfg.speed)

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
		v = Flight.advance(v)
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
		if dj < JUMP_RUN_SPEED * (jump_t - 0.25):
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

## Decide what to play and where. The kind only picks which of the three presses is sent.
func _choose_shot(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	var err: float = cfg.err
	var hand: float = cfg.hand
	var ox := o.pos.x
	var wide := Court.HALF_W + Rig.AIM_OUT
	var tx := -signf(ox) * 0.75 * Court.HALF_W if absf(ox) > 0.3 else (0.75 if rng.randf() < 0.5 else -0.75) * Court.HALF_W
	tx = clampf(tx + rng.randf_range(-hand, hand), -wide, wide)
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
			kind = "short_smash"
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
	# two-beat play, on top of the stroke chosen above; not while defending, jumping or putting it away
	if cfg.tactics and not airborne and not (fast and h < Shots.HIGH + 0.1) and not kind in ["smash", "kill"]:
		var away := -signf(ox) if absf(ox) > 0.3 else signf(tx)
		if depth > PLAYS_DEEP and rng.randf() < minf(1.0, trick * 2.0):
			kind = "drop"
			t = rng.randf_range(0.0, 0.35)
			var cross := -signf(plan_p.x) if absf(plan_p.x) > 0.3 else away
			tx = clampf(cross * 0.75 * Court.HALF_W + rng.randf_range(-hand, hand), -wide, wide)
		elif depth < PLAYS_UP and rng.randf() < minf(1.0, atk * 1.5):
			kind = "push" if dn < Shots.NET_ZONE and h < Shots.HIGH else "clear"
			t = rng.randf_range(0.8, 1.0)
			tx = clampf(away * 0.75 * Court.HALF_W + rng.randf_range(-hand, hand), -wide, wide)
	t = clampf(t + rng.randf_range(-err, err) * 0.18, 0.0, 1.0)
	plan_kind = kind
	var ay := (lerpf(0.6, Court.HALF_L - 0.4, t) - 3.35 * Court.K) / (3.35 * Court.K)
	var z := minf((float(AIM_DEPTH[kind]) + ay * (0.24 if kind == "net" else 0.78)) * Court.K, Court.HALF_L - 0.45) + rng.randf_range(-hand, hand) * 0.5
	aim_goal = Vector3(tx, 0.0, -side * maxf(z, 0.3))
	if cfg.tactics and _corner_is_worn_out(signf(aim_goal.x), o.pos):
		aim_goal.x = -aim_goal.x

## Note where its own shot is really going to land: the stroke, not the aim, decides how deep.
func _watch_shot(m: Match) -> void:
	if m.last_hitter != i or m.flight_id == _seen_flight or m.serve_active:
		return
	_seen_flight = m.flight_id
	_landings.append(Flight.landing(m.shuttle, m.vel).pos)
	if _landings.size() > CORNER_RUN:
		_landings.pop_front()

static func _corner(p: Vector3) -> Vector2i:
	return Vector2i(1 if p.x >= 0.0 else -1, int(absf(p.z) > Court.HALF_L * 0.5))

## The last shots all came down in one quarter, `x_side` would send another to that flank, and you
## have not left the quarter open: you are still near one of those spots. (The flank is all the aim
## controls for certain, so the next shot then goes to the other one.)
func _corner_is_worn_out(x_side: float, you: Vector3) -> bool:
	if _landings.size() < CORNER_RUN or x_side != float(_corner(_landings[0]).x):
		return false
	var near := false
	for spot: Vector3 in _landings:
		if _corner(spot) != _corner(_landings[0]):
			return false
		near = near or Vector2(spot.x - you.x, spot.z - you.z).length() <= LEFT_OPEN
	return near

# ------------------------------------------------------------------ output
# _plan / _choose_shot pick the contact, the stroke and the target; what comes out is one intent pulse
# per flight (left / right / E on the human's keyboard), plus move, jump, dive and aim.
const INTENT := {
	"clear": "safe", "lift": "safe", "serve_long": "safe",
	"drop": "soft", "net": "soft", "block": "soft", "serve_short": "soft",
	"smash": "attack", "short_smash": "attack", "half_smash": "attack", "kill": "attack", "drive": "attack", "push": "attack",
}
var _pressed_flight := -1
var _cord_flight := -1
var _lead_flight := -1
var _jump_flight := -1
var _press_lead := 0.2
var _serve_intent := "safe"

func think(m: Match) -> Command:
	cmd.clear_pulses()
	cmd.move = Vector2.ZERO
	var a: Athlete = m.ath[i]
	var o: Athlete = m.ath[1 - i]
	if m.phase != last_phase:
		if m.phase != Match.Phase.TOSS:
			stage = 0
			wait = rng.randf_range(0.5, 1.0)
		planned = false
		if m.phase == Match.Phase.SERVE:
			_landings.clear()
		last_phase = m.phase
	cmd.aim = aim_goal
	match m.phase:
		Match.Phase.SERVE, Match.Phase.TOSS:
			if m.server == i:
				_serve(m, a)
		Match.Phase.RALLY:
			_rally(m, a, o)
	return cmd

func _serve(m: Match, a: Athlete) -> void:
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

func _rally(m: Match, a: Athlete, o: Athlete) -> void:
	var side := a.side
	cmd.aim = aim_goal
	var hp := home(side, o.pos)
	_watch_shot(m)
	var react := minf(float(cfg.reaction), SERVE_REACTION) if m.serve_active else float(cfg.reaction)
	if m.last_hitter == i or m.since_hit < react:
		planned = false
		replan = 0.0
		_toward(a, hp)
		return
	# the tape changed the shot: a press sent for the old path is spent, so there is one more
	if m.cord_flight == m.flight_id and _cord_flight != m.flight_id and m.wins[i].command == "":
		_cord_flight = m.flight_id
		_pressed_flight = -1
	replan -= DT
	var committed_jump := _jump_flight == m.flight_id and not a.grounded
	if replan <= 0.0 and not committed_jump:     # once airborne the plan is frozen: replanning would drop the smash
		replan = 0.07
		_plan(m, a, o)
	if not planned:
		_toward(a, hp)
		return
	plan_t -= DT
	# stand so the shuttle arrives ~0.42 m in front of the body and just inside the racket hand
	var stand := Vector3(plan_p.x - 0.1 * side, 0.0, plan_p.z + 0.42 * side)
	var dist := Vector2(stand.x - a.pos.x, stand.z - a.pos.z).length()
	_toward(a, stand)
	if dist < 0.08:
		cmd.move = Vector2.ZERO
	# running cannot get there in time: dive or let it go, decided once (a dive costs a second on the floor)
	var short_by := dist - Rig.RUN_FWD * maxf(plan_t, 0.0)
	if m.flight_id != _dive_decided_flight and a.grounded and plan_t < 0.35 and short_by > 0.35 and dist < DIVE_REACH:
		_dive_decided_flight = m.flight_id
		cmd.dive = rng.randf() < cfg.dive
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
