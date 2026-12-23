extends RefCounted
## Character simulation: movement, stamina, charged jump (+BAM jump), charged swing, dive.
const Flight = preload("res://src/flight.gd")
const DT := Flight.DT
const V2Steps = preload("res://src/v2/steps.gd")

const WALK := 3.7
const SPRINT := 5.9
const GRAVITY := 15.0
const SHOULDER_Y := 0.95
const REACH := 1.5
const JUMP_CHARGE_TIME := 0.62
const SWING_CHARGE_TIME := 0.55
const BAM_LO := 0.85
const BAM_HI := 0.95
const SWING_FWD := 0.075   # time of the fast forward stroke
const SWING_WINDOW := 0.2 # contact is possible this long after release
const SWING_TOTAL := 0.36
const DIVE_TIME := 0.40
const LIE_TIME := 0.50

var side := 1.0               # +1 = near end (z>0), -1 = far end
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var stamina := 1.0
var stamina_delay := 0.0
var winded := 0.0
var sprinting := false
var grounded := true
# jump
var jump_charging := false
var jump_charge := 0.0
var bam := false
var air_time := 0.0
var land_squash := 0.0
# swing
var swing_charging := false
var swing_charge := 0.0
var swinging := false
var swing_t := 0.0
var swing_hit := false
var swing_power := 0.0
var recover := 0.0
var contact_pos := Vector3.ZERO
var last_kind := ""
var last_quality := 1.0
var last_stroke := "fore"
var last_label := ""
# dive
var dive_t := 0.0
var lie_t := 0.0
var dive_dir := Vector2.ZERO
# for visuals
var aim := Vector3.ZERO
var cmd_key := Vector2.ZERO
var face := 0.0
var stride := 0.0
var split := 0.0              # opponent-just-hit "split step"
var steps := V2Steps.new()    # gameplay_v2 locomotion state (hitter-local); unused when the flag is off

func _init(s: float = 1.0) -> void:
	side = s

func is_diving() -> bool:
	return dive_t > 0.0

func is_lying() -> bool:
	return lie_t > 0.0

func can_act() -> bool:
	return dive_t <= 0.0 and lie_t <= 0.0

func shoulder() -> Vector3:
	if dive_t > 0.0 or lie_t > 0.0:
		return pos + Vector3(dive_dir.x, 0.0, dive_dir.y) * 0.55 + Vector3(0, 0.4, 0)
	return pos + Vector3(0.18 * side, SHOULDER_Y, 0.0)

## Where the racket face meets the shuttle best: in front of the body, a bit above the shoulder.
func strike_point() -> Vector3:
	if dive_t > 0.0 or lie_t > 0.0:
		return shoulder()
	return pos + Vector3(0.22 * side, SHOULDER_Y + 0.28, -0.5 * side)

func reach_radius() -> float:
	return REACH + (0.1 if dive_t > 0.0 else 0.0)

func bam_window() -> bool:
	return jump_charging and jump_charge >= BAM_LO and jump_charge <= BAM_HI

func step(cmd: Object, bounds: Rect2) -> void:
	aim = cmd.aim
	cmd_key = cmd.key
	split = maxf(0.0, split - DT)
	recover = maxf(0.0, recover - DT)
	land_squash = maxf(0.0, land_squash - DT * 5.0)
	winded = maxf(0.0, winded - DT)

	# ---- stamina
	if stamina_delay > 0.0:
		stamina_delay -= DT
	elif stamina < 1.0:
		stamina = minf(1.0, stamina + 0.30 * DT)
	if stamina <= 0.0 and winded <= 0.0:
		winded = 1.1

	# ---- dive
	if cmd.dive and grounded and can_act() and stamina >= 0.12 and winded <= 0.0:
		dive_dir = cmd.dive_dir.normalized() if cmd.dive_dir.length() > 0.1 else Vector2(0, -side)
		dive_t = DIVE_TIME
		vel = Vector3(dive_dir.x, 0.0, dive_dir.y) * 8.2
		vel.y = 2.3
		grounded = false
		stamina = maxf(0.0, stamina - 0.22)
		stamina_delay = 0.7
		jump_charging = false
		swing_charging = false
	if dive_t > 0.0:
		dive_t -= DT
		if dive_t <= 0.0:
			lie_t = LIE_TIME
	elif lie_t > 0.0:
		lie_t -= DT
		vel.x = move_toward(vel.x, 0.0, 22.0 * DT)
		vel.z = move_toward(vel.z, 0.0, 22.0 * DT)
		if lie_t <= 0.0:
			recover = 0.22

	# ---- charged jump
	if cmd.jump_press and grounded and can_act() and winded <= 0.0:
		jump_charging = true
		jump_charge = 0.0
	if jump_charging:
		jump_charge = minf(1.0, jump_charge + DT / JUMP_CHARGE_TIME)
		if cmd.jump_release or not cmd.jump_down:
			jump_charging = false
			bam = jump_charge >= BAM_LO and jump_charge <= BAM_HI and stamina > 0.25
			var vy := lerpf(3.4, 5.4, jump_charge)
			if bam:
				vy = 6.6
				stamina = 0.0
			vel.y = vy
			grounded = false
			air_time = 0.0
			stamina_delay = 0.6

	# ---- swing charge / release
	if cmd.swing_press and can_act() and recover <= 0.0 and not swinging:
		swing_charging = true
		swing_charge = 0.0
	if swing_charging:
		swing_charge = minf(1.0, swing_charge + DT / SWING_CHARGE_TIME)
		if cmd.swing_release or not cmd.swing_down:
			swing_charging = false
			swinging = true
			swing_t = 0.0
			swing_hit = false
			swing_power = swing_charge
	elif cmd.swing_press and dive_t > 0.0 and not swinging:
		# mid-dive taps: instant poke
		swinging = true
		swing_t = 0.0
		swing_hit = false
		swing_power = 0.4
	if swinging:
		swing_t += DT
		if swing_t >= SWING_TOTAL:
			swinging = false
			if not swing_hit:
				recover = 0.2
			swing_hit = false

	# ---- horizontal movement
	var wish: Vector2 = cmd.move.limit_length(1.0)
	if dive_t > 0.0:
		vel.x = move_toward(vel.x, 0.0, 9.0 * DT)
		vel.z = move_toward(vel.z, 0.0, 9.0 * DT)
	elif lie_t <= 0.0:
		var top := WALK
		sprinting = cmd.sprint and stamina > 0.0 and winded <= 0.0 and wish.length() > 0.2 and grounded
		if sprinting:
			top = SPRINT
			stamina = maxf(0.0, stamina - 0.28 * DT)
			stamina_delay = 0.8
		if swing_charging:
			top *= 0.78
		if jump_charging:
			top *= 0.70
		if recover > 0.0:
			top *= 0.55
		if winded > 0.0:
			top *= 0.22
		var cur := Vector2(vel.x, vel.z)
		if grounded:
			var tgt := wish * top
			var accel := 34.0
			if tgt.length() < cur.length() or cur.dot(tgt) < 0.0:
				accel = 46.0
			cur = cur.move_toward(tgt, accel * DT)
			if cur.length() > 0.5:
				stride += cur.length() * DT * 2.4
		else:
			# a little air steering, momentum is kept
			cur = cur.move_toward(wish * minf(top, cur.length() + 1.0), 4.0 * DT)
		vel.x = cur.x
		vel.z = cur.y

	# ---- vertical
	if not grounded:
		vel.y -= GRAVITY * DT
		air_time += DT
	pos += vel * DT
	if pos.y <= 0.0:
		pos.y = 0.0
		if not grounded and vel.y < 0.0:
			land_squash = clampf(-vel.y / 6.0, 0.25, 1.0)
			grounded = true
			air_time = 0.0
			if bam:
				winded = 1.3
				bam = false
		if vel.y < 0.0:
			vel.y = 0.0
	pos.x = clampf(pos.x, bounds.position.x, bounds.end.x)
	pos.z = clampf(pos.z * side, bounds.position.y, bounds.end.y) * side

## gameplay_v2: locomotion is `V2Steps` (hitter-local); this keeps the fields the view reads in sync.
## No charge, no stamina, no dive: a lunge is a short burst and a jump is a fixed hop.
func step_v2(cmd: Object, bounds: Rect2) -> void:
	aim = cmd.aim
	cmd_key = cmd.key
	var s := side
	steps.feet = Vector3(pos.x * s, pos.y, pos.z * s)
	steps.velocity = Vector3(vel.x * s, vel.y, vel.z * s)
	var xa := bounds.position.x * s
	var xb := bounds.end.x * s
	steps.lo = Vector2(minf(xa, xb), bounds.position.y)
	steps.hi = Vector2(maxf(xa, xb), bounds.end.y)
	var was_air := not grounded
	steps.tick(Vector2(cmd.move.x * s, cmd.move.y * s).limit_length(1.0), cmd.jump_press, cmd.lunge)
	pos = Vector3(steps.feet.x * s, steps.feet.y, steps.feet.z * s)
	vel = Vector3(steps.velocity.x * s, steps.velocity.y, steps.velocity.z * s)
	grounded = pos.y <= 0.0
	land_squash = maxf(0.0, land_squash - DT * 5.0)
	if grounded and was_air:
		land_squash = 0.6
	if grounded and Vector2(vel.x, vel.z).length() > 0.5:
		stride += Vector2(vel.x, vel.z).length() * DT * 2.4
	split = steps.split * DT
	recover = steps.settle * DT
	if swing_charging:
		swing_charge = minf(1.0, swing_charge + DT / 0.18)
	if swinging:
		swing_t += DT
		if swing_t >= SWING_TOTAL:
			swinging = false
			swing_hit = false
