extends RefCounted
## locomotion, hitter-local (+Z towards own baseline, facing -Z). No automatic path to the shuttle.
const R = preload("res://src/rig.gd")
const DT := R.H
var feet := Vector3.ZERO
var velocity := Vector3.ZERO
var phase := "ready"
var split := 0
var burst := 0
var settle := 0
var axis := Vector2.ZERO
var balance := 1.0
var tired := 0
var jump_request := 0
var lunge_wait := 0               # Shift is down, the direction key has not arrived yet
var lo := Vector2(-99.0, -99.0)   # local clamp (x, z)
var hi := Vector2(99.0, 99.0)

func opponent_contact() -> void:
	if feet.y <= 0 and burst == 0 and settle == 0:
		split = 14

func tick(stick: Vector2, jump := false, lunge := false) -> void:
	var dir := stick.limit_length()
	if jump:
		jump_request = 10
	var grounded := feet.y <= 0 and velocity.y <= 0
	if grounded and settle == 0 and burst == 0:
		var aimed := dir.length() > 0.01
		var go := (lunge or lunge_wait > 0) and aimed
		if lunge and not aimed:
			lunge_wait = R.LUNGE_GRACE
		elif lunge_wait > 0 and not aimed:
			lunge_wait -= 1
			go = lunge_wait == 0          # no direction came: forward, towards the net
		if go:
			lunge_wait = 0
			burst = 19
			jump_request = 0
			axis = dir.normalized() if aimed else Vector2.UP
		elif lunge_wait > 0:
			jump_request = 0
		elif jump_request > 0:
			velocity.y = R.JUMP_V
			grounded = false
			jump_request = 0
		elif split > 0 and dir.length() > 0.1:
			split = 0
	jump_request = maxi(0, jump_request - 1)
	var flat := Vector2(velocity.x, velocity.z)
	var braking := flat.dot(dir) < -1.0
	var accel := R.BRAKE if braking or dir == Vector2.ZERO else R.ACCEL
	var top := lerpf(R.RUN_FWD, R.RUN_BACK, maxf(0, dir.y))
	phase = "ready" if dir.length() < 0.05 else ("backpedal" if dir.y > 0.45 else ("shuffle" if absf(dir.x) > 0.65 else "run"))
	if split > 0:
		phase = "split"
		split -= 1
	if braking:
		phase = "plant"
	if settle > 0:
		phase = "recover"
		top *= 0.52
		settle -= 1
	if not grounded:
		phase = "jump" if velocity.y > 0 else "fall"
		accel = R.AIR_ACCEL
	if burst > 0:
		phase = "lunge"
		flat = axis * (3.6 + 5.4 * burst / 19.0)
		burst -= 1
		if burst == 0:
			settle = 24
	else:
		flat = flat.move_toward(dir * top, accel * DT)
	velocity = Vector3(flat.x, velocity.y - R.GRAV * DT, flat.y)
	feet += velocity * DT
	if feet.y <= 0:
		if not grounded:
			settle = 13
			phase = "land"
		feet.y = 0
		velocity.y = 0
	var old := feet
	feet.x = clampf(feet.x, lo.x, hi.x)
	feet.z = clampf(feet.z, lo.y, hi.y)
	if old.x != feet.x:
		velocity.x = 0
	if old.z != feet.z:
		velocity.z = 0
	tired = 12 if braking else maxi(0, tired - 1)
	balance = clampf(1.0 - tired * 0.018 - settle * 0.012 - (0.18 if burst > 0 else 0.0), 0.45, 1.0)

func forecast_copy():
	var c = get_script().new()
	c.feet = feet
	c.velocity = velocity
	c.burst = burst
	c.settle = settle
	c.axis = axis
	c.tired = tired
	c.split = split
	c.phase = phase
	c.jump_request = jump_request
	c.lunge_wait = lunge_wait
	c.balance = balance
	c.lo = lo
	c.hi = hi
	return c
