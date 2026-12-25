extends RefCounted
## locomotion, hitter-local (+Z towards own baseline, facing -Z). No automatic path to the shuttle.
const R = preload("res://src/rig.gd")
const DT := R.H
var feet := Vector3.ZERO
var velocity := Vector3.ZERO
var phase := "ready"
var split := 0
var dive := 0                     # ticks of flight left
var down := 0                     # ticks on the floor left
var settle := 0
var axis := Vector2.ZERO
var balance := 1.0
var tired := 0
var turning := Vector2.ZERO       # the way the body was running when it planted against it
var jump_request := 0
var dive_wait := 0                # Shift is down, the direction key has not arrived yet
var lo := Vector2(-99.0, -99.0)   # local clamp (x, z)
var hi := Vector2(99.0, 99.0)

func opponent_contact() -> void:
	if feet.y <= 0 and dive == 0 and down == 0 and settle == 0:
		split = 14

func tick(stick: Vector2, jump := false, save := false) -> void:
	var dir := stick.limit_length()
	if jump:
		jump_request = 10
	var grounded := feet.y <= 0 and velocity.y <= 0
	if grounded and settle == 0 and dive == 0 and down == 0:
		var aimed := dir.length() > 0.01
		var go := (save or dive_wait > 0) and aimed
		if save and not aimed:
			dive_wait = R.DIVE_GRACE
		elif dive_wait > 0 and not aimed:
			dive_wait -= 1
			go = dive_wait == 0          # no direction came: forward, towards the net
		if go:
			dive_wait = 0
			dive = R.DIVE_TICKS
			jump_request = 0
			split = 0
			axis = dir.normalized() if aimed else Vector2.UP
		elif dive_wait > 0:
			jump_request = 0
		elif jump_request > 0:
			velocity.y = R.JUMP_V
			grounded = false
			jump_request = 0
		elif split > 0 and dir.length() > 0.1:
			split = 0
	jump_request = maxi(0, jump_request - 1)
	var flat := Vector2(velocity.x, velocity.z)
	var braking := grounded and dive == 0 and down == 0 and flat.dot(dir) < -1.0
	if braking and turning == Vector2.ZERO:
		turning = flat.normalized()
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
	if dive > 0:          # committed: the stick does nothing until the body is up again
		phase = "dive"
		flat = axis * (R.DIVE_SPEED - R.DIVE_DRAG * DT * (R.DIVE_TICKS - dive))
		dive -= 1
		if dive == 0:
			down = R.DOWN_TICKS
	elif down > 0:
		phase = "down"
		flat = flat.move_toward(Vector2.ZERO, R.SLIDE_BRAKE * DT)
		down -= 1
		if down == 0:
			settle = R.GETUP_TICKS
	else:
		flat = flat.move_toward(dir * top, accel * DT)
	velocity = Vector3(flat.x, velocity.y - R.GRAV * DT, flat.y)
	var was_z := feet.z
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
	if phase == "dive" or phase == "down":      # the head is ahead of the feet: stop before the net, never push back
		feet.z = maxf(feet.z, minf(was_z, R.DIVE_NET_GAP * maxf(-axis.y, 0.0)))
	if old.x != feet.x:
		velocity.x = 0
	if old.z != feet.z:
		velocity.z = 0
	# Stopping is footwork and so is anything done in the air; being sent back the other way costs the feet,
	# for as long as they are still gathering speed the new way.
	var turned := false
	if turning != Vector2.ZERO:
		var back := -Vector2(velocity.x, velocity.z).dot(turning)
		if not grounded or dir.dot(turning) >= 0.0 or back > R.TURN_DONE:
			turning = Vector2.ZERO
		else:
			turned = back > 1.0
	tired = 12 if turned else maxi(0, tired - 1)
	balance = clampf(1.0 - tired * 0.018 - settle * 0.012 - (0.3 if dive > 0 else 0.0), 0.45, 1.0)

## Take over another body's state: the forecast runs on one ghost instead of a new one each tick.
func copy_from(src) -> void:
	feet = src.feet
	velocity = src.velocity
	phase = src.phase
	split = src.split
	dive = src.dive
	down = src.down
	settle = src.settle
	axis = src.axis
	balance = src.balance
	tired = src.tired
	turning = src.turning
	jump_request = src.jump_request
	dive_wait = src.dive_wait
	lo = src.lo
	hi = src.hi
