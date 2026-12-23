extends RefCounted
## One player on court: locomotion comes from `Steps` (hitter-local); this keeps the fields the view reads.
const Flight = preload("res://src/flight.gd")
const Steps = preload("res://src/steps.gd")
const DT := Flight.DT

const SHOULDER_Y := 0.95
const REACH := 1.5         # shoulder -> shuttle distance within which the "you can hit it" ring shows
const SWING_FWD := 0.075   # time of the fast forward stroke
const SWING_WINDOW := 0.2  # how long after the start of a swing the view still follows the shuttle
const SWING_TOTAL := 0.36

var side := 1.0               # +1 = near end (z>0), -1 = far end
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var grounded := true
var land_squash := 0.0
# swing
var swing_charging := false   # wind-up: a press is waiting for its contact
var swing_charge := 0.0
var swinging := false
var swing_t := 0.0
var swing_hit := false
var swing_power := 0.0
var contact_pos := Vector3.ZERO
var last_kind := ""
var last_quality := 1.0
var last_stroke := "fore"
var last_label := ""
# for visuals
var aim := Vector3.ZERO
var stride := 0.0
var split := 0.0              # opponent-just-hit "split step"
var steps := Steps.new()      # locomotion state (hitter-local)

func _init(s: float = 1.0) -> void:
	side = s

func shoulder() -> Vector3:
	return pos + Vector3(0.18 * side, SHOULDER_Y, 0.0)

## Where the racket face meets the shuttle best: in front of the body, a bit above the shoulder.
func strike_point() -> Vector3:
	return pos + Vector3(0.22 * side, SHOULDER_Y + 0.28, -0.5 * side)

func reach_radius() -> float:
	return REACH

## A lunge is a short burst and a jump is a fixed hop.
func step(cmd: Object, bounds: Rect2) -> void:
	aim = cmd.aim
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
	if swing_charging:
		swing_charge = minf(1.0, swing_charge + DT / 0.18)
	if swinging:
		swing_t += DT
		if swing_t >= SWING_TOTAL:
			swinging = false
			swing_hit = false
