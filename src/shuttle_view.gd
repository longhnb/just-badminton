extends Node3D
## Everything you see of the shuttle: model, floor shadow, cue halo, speed ribbon, drop line, impact squash.
const Match = preload("res://src/match_sim.gd")
const T = preload("res://src/toon.gd")

const TRAIL_MIN_SPEED := 9.0
const TRAIL_MAX_POINTS := 34
const MINE := Color(0.33, 0.9, 0.5)
const THEIRS := Color(0.95, 0.27, 0.72)
const REST_SCALE := 1.35
# impact: flat against the strings, then drawn out along the flight axis, then back (local +Y is that axis)
const FLAT_SHAPE := Vector3(1.18, 0.75, 1.18)
const LONG_SHAPE := Vector3(0.82, 1.32, 0.82)
const FLAT_SECONDS := 0.03
const SQUASH_SECONDS := 0.07
const STRETCH_FADE := 0.015      # time constant of the way back from the long shape

var bird := Node3D.new()
var dir := Vector3(0, -1, 0)
var _halo: MeshInstance3D
var _shadow: MeshInstance3D
var _drop: MeshInstance3D
var _trail := MeshInstance3D.new()
var _trail_mesh := ImmediateMesh.new()
var _pts: Array = []
var _squash := 0.0               # strength of the impact being shown, 0 at rest
var _squash_age := 0.0

func _ready() -> void:
	add_child(bird)
	T.oval(bird, Color("ffb938"), Vector3.ZERO, Vector3.ONE * 0.17)
	var skirt := CylinderMesh.new()
	skirt.top_radius = 0.05
	skirt.bottom_radius = 0.125
	skirt.height = 0.22
	skirt.radial_segments = 14
	var sk := MeshInstance3D.new()
	sk.mesh = skirt
	sk.material_override = T.mat(Color("fffdf4"))
	sk.position = Vector3(0, 0.13, 0)
	bird.add_child(sk)
	_halo = T.ring(self, Color.WHITE, 0.34, 0.025, Vector3.ZERO, 0.9)
	_halo.top_level = true
	_shadow = T.soft_shadow(self)
	_drop = T.unit_cyl(self, Color.WHITE)
	_drop.material_override = T.unshaded(MINE, 0.55)
	_drop.top_level = true
	_drop.visible = false
	_trail.mesh = _trail_mesh
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)

## Nothing left over from the last match.
func reset_effects() -> void:
	_squash = 0.0
	_pts.clear()
	_trail_mesh.clear_surfaces()

func impact_squash(strength: float) -> void:
	_squash = clampf(strength, 0.0, 1.0)
	_squash_age = 0.0

func trail_size() -> int:
	return _pts.size()

## `at` is where to draw the shuttle (between the last two ticks).
func update(m: Match, cam: Camera3D, dt: float, playing: bool, at: Vector3 = m.shuttle) -> void:
	bird.global_position = at
	var sp := m.vel.length()
	if sp > 1.5:
		dir = _nlerp(dir, m.vel.normalized(), 1.0 - exp(-36.0 * dt))
	elif m.phase == Match.Phase.SERVE:
		dir = _nlerp(dir, Vector3.UP, 0.3)
	# the skirt trails the cork: model +Y points away from the travel direction
	bird.global_basis = _basis_up(-dir)
	bird.scale = _shape(dt)          # after the basis: setting that resets the scale
	_shadow.global_position = Vector3(at.x, 0.014, at.z)
	_shadow.scale = Vector3(0.45, 1.0, 0.35) * (1.0 - clampf(at.y * 0.1, 0.0, 0.5))
	_update_halo(m, cam, playing, at)
	_update_drop(m, playing, at)
	# ribbon: sampled only while the shuttle is fast
	if sp > TRAIL_MIN_SPEED and m.phase == Match.Phase.RALLY and (_pts.is_empty() or not at.is_equal_approx(_pts[0][0])):
		_pts.push_front([at, 1.0])
	for p in _pts:
		p[1] -= dt * 2.6
	while _pts.size() > 0 and _pts.back()[1] <= 0.0:
		_pts.pop_back()
	if _pts.size() > TRAIL_MAX_POINTS:
		_pts.resize(TRAIL_MAX_POINTS)
	_draw_trail(cam.global_position, MINE if m.last_hitter == 0 else THEIRS)

func _shape(dt: float) -> Vector3:
	var shape := Vector3.ONE
	if _squash > 0.0:
		_squash_age += dt
		if _squash_age >= SQUASH_SECONDS:
			_squash = 0.0
		elif _squash_age < FLAT_SECONDS:
			shape = Vector3.ONE.lerp(FLAT_SHAPE, _squash)
		else:
			shape = Vector3.ONE.lerp(LONG_SHAPE, _squash * exp(-(_squash_age - FLAT_SECONDS) / STRETCH_FADE))
	return shape * REST_SCALE

func _update_halo(m: Match, cam: Camera3D, playing: bool, at: Vector3) -> void:
	var cue := m.contact_cue(0)
	_halo.visible = playing and cue.reachable
	if not _halo.visible:
		return
	var sweet: bool = cue.sweet
	(_halo.material_override as StandardMaterial3D).albedo_color = Color("5ff0ff") if sweet else Color.WHITE
	_halo.global_position = at
	_halo.look_at(cam.global_position, Vector3.UP)
	_halo.rotate_object_local(Vector3.RIGHT, PI / 2)
	_halo.scale = Vector3.ONE * (1.0 + (0.12 * sin(Time.get_ticks_msec() * 0.03) if sweet else 0.0))

## Dotted-look vertical line from the shuttle to the floor, tinted by who hit it last.
func _update_drop(m: Match, playing: bool, at: Vector3) -> void:
	var on := playing and m.phase == Match.Phase.RALLY and at.y > 0.5
	_drop.visible = on
	if not on:
		return
	var c := MINE if m.last_hitter == 0 else THEIRS
	(_drop.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.55)
	T.link(_drop, Vector3(at.x, 0.04, at.z), at, 0.012)

func _draw_trail(cam_pos: Vector3, base: Color) -> void:
	_trail_mesh.clear_surfaces()
	var n := _pts.size()
	if n < 3:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in n:
		var p: Vector3 = _pts[k][0]
		var life: float = _pts[k][1]
		var nxt: Vector3 = _pts[mini(k + 1, n - 1)][0] if k < n - 1 else p
		var prv: Vector3 = _pts[maxi(k - 1, 0)][0]
		var d := (prv - nxt).normalized() if k < n - 1 else (p - prv).normalized()
		if d.length() < 0.01:
			d = Vector3.FORWARD
		var side := d.cross((cam_pos - p).normalized()).normalized()
		var w := 0.46 * smoothstep(0.0, 0.5, life) * (1.0 - float(k) / n * 0.5)
		var c := Color(base.r, base.g, base.b, 0.62 * clampf(life, 0.0, 1.0))
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_add_vertex(p + side * w)
		_trail_mesh.surface_set_color(c)
		_trail_mesh.surface_add_vertex(p - side * w)
	_trail_mesh.surface_end()

static func _nlerp(a: Vector3, b: Vector3, k: float) -> Vector3:
	var r := a.lerp(b, k)
	if r.length_squared() < 0.0001:
		r = b + Vector3(0.01, 0, 0)
	return r.normalized()

static func _basis_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3.BACK)
	if x.length_squared() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))
