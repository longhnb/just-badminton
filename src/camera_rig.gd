extends Camera3D
## Gameplay camera measured from the Just Volleyball videos: high, behind the human player,
## looking down ~35 degrees so the whole half-court (and the shuttle) stays in view.
## For a high or deep shuttle it steps back and up; the view barely tilts, so the player stays in it.
const Match = preload("res://src/match_sim.gd")

const HEIGHT := 6.2
const BACK := 6.1
const AHEAD := 5.6
const BASE_FOV := 60.0
# dolly-out, all at full strength
const DOLLY_BACK := 3.0
const DOLLY_UP := 1.0
const GAZE_LIFT := 1.3       # metres the look point rises for a high shuttle
const HIGH_FOV := 2.0        # degrees
const HIGH_FROM := 2.8       # shuttle height where the camera starts to move...
const HIGH_FULL := 6.0       # ...and where it is all the way out
const DEEP_FROM := 0.3       # the same for how far the shuttle is behind the player
const DEEP_FULL := 3.3
const OUT_RATE := 4.5        # quick enough to catch a clear
const IN_RATE := 2.2         # slow, so trading clears does not make the picture pump
const LOW_FROM := 2.8        # height under which a shuttle near or behind you starts to pull the view down...
const LOW_FULL := 2.2        # ...and where it pulls fully

var pull := 0.0              # 0..1 how far the camera has stepped out
var raise := 0.0             # 0..1 how much the shuttle's height lifts the gaze
var focus := Vector3(0, 0, 4.1)
var shake := 0.0
var fov_kick := 0.0
## Dev/capture override: [x, y, z, look_x, look_y, look_z, fov]
var override: Array = []

func _init() -> void:
	near = 0.5
	far = 140.0
	fov = BASE_FOV

func snap_to(m: Match) -> void:
	focus = Vector3(m.ath[0].pos.x * 0.7, 0, m.ath[0].pos.z)
	pull = 0.0
	raise = 0.0

func kick(shake_amount: float, fov_amount := 0.0) -> void:
	shake = maxf(shake, shake_amount)
	fov_kick = maxf(fov_kick, fov_amount)

func follow(m: Match, dt: float, at: Vector3 = m.ath[0].pos, shuttle_at: Vector3 = m.shuttle) -> void:
	if override.size() >= 7:
		position = Vector3(override[0], override[1], override[2])
		look_at(Vector3(override[3], override[4], override[5]), Vector3.UP)
		fov = override[6]
		return
	focus = focus.lerp(Vector3(at.x * 0.72, 0, at.z), 1.0 - exp(-5.0 * dt))
	var s := shuttle_at
	var live := m.phase != Match.Phase.SERVE
	var high := clampf((s.y - HIGH_FROM) / (HIGH_FULL - HIGH_FROM), 0.0, 1.0) if live else 0.0
	var deep := clampf((s.z - at.z - DEEP_FROM) / (DEEP_FULL - DEEP_FROM), 0.0, 1.0) if live else 0.0
	pull = _damp(pull, maxf(high, deep), dt)
	raise = _damp(raise, high, dt)
	shake = maxf(0.0, shake - dt * 0.9)
	fov_kick = lerpf(fov_kick, 0.0, 1.0 - exp(-9.0 * dt))
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.35
	position = Vector3(focus.x * 0.8, HEIGHT + DOLLY_UP * pull, focus.z + BACK + DOLLY_BACK * pull) + jitter
	var look := Vector3(focus.x * 0.45, 0.2 + GAZE_LIFT * raise, focus.z - AHEAD)
	# a low shuttle near/behind the player tilts the view down toward it
	if s.z > at.z - 0.5 and s.y < LOW_FROM and m.phase != Match.Phase.SERVE:
		var near_k := clampf((s.z - (at.z - 0.5)) / 2.5, 0.0, 1.0) * clampf((LOW_FROM - s.y) / (LOW_FROM - LOW_FULL), 0.0, 1.0) * 0.55
		look = look.lerp(s, near_k)
	look_at(look, Vector3.UP)
	fov = BASE_FOV + fov_kick + HIGH_FOV * raise

static func _damp(value: float, goal: float, dt: float) -> float:
	return lerpf(value, goal, 1.0 - exp(-(OUT_RATE if goal > value else IN_RATE) * dt))
