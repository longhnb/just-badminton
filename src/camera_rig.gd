extends Camera3D
## Gameplay camera measured from the Just Volleyball videos: high, behind the human player,
## looking down ~35 degrees so the whole half-court (and the shuttle) stays in view.
const Match = preload("res://src/match_sim.gd")

const HEIGHT := 5.6
const BACK := 5.6
const AHEAD := 4.8
const BASE_FOV := 60.0

var focus := Vector3(0, 0, 3.4)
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

func kick(shake_amount: float, fov_amount := 0.0) -> void:
	shake = maxf(shake, shake_amount)
	fov_kick = maxf(fov_kick, fov_amount)

func follow(m: Match, dt: float) -> void:
	if override.size() >= 7:
		position = Vector3(override[0], override[1], override[2])
		look_at(Vector3(override[3], override[4], override[5]), Vector3.UP)
		fov = override[6]
		return
	var h = m.ath[0]
	var want := Vector3(h.pos.x * 0.72, 0, h.pos.z)
	# a shuttle dropping behind the player pulls the camera back so it never leaves the frame
	if m.shuttle.z > h.pos.z + 0.3 and m.phase != Match.Phase.SERVE:
		want.z += minf(m.shuttle.z - h.pos.z, 4.0) * 0.55
	focus = focus.lerp(want, 1.0 - exp(-5.0 * dt))
	shake = maxf(0.0, shake - dt * 0.9)
	fov_kick = lerpf(fov_kick, 0.0, 1.0 - exp(-9.0 * dt))
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.35
	position = Vector3(focus.x * 0.8, HEIGHT, focus.z + BACK) + jitter
	var look := Vector3(focus.x * 0.45, 0.2, focus.z - AHEAD)
	# lift the gaze toward a high shuttle so clears stay on screen
	var s := m.shuttle
	var lift := clampf((s.y - 2.8) / 6.0, 0.0, 1.0)
	look.y += lift * 3.2
	# a low shuttle near/behind the player tilts the view down toward it
	if s.z > h.pos.z - 0.5 and s.y < 2.2 and m.phase != Match.Phase.SERVE:
		var near_k := clampf((s.z - (h.pos.z - 0.5)) / 2.5, 0.0, 1.0) * 0.55
		look = look.lerp(s, near_k)
	look_at(look, Vector3.UP)
	fov = BASE_FOV + fov_kick + lift * 6.0
