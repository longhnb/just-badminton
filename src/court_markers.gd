extends Node3D
## Ground markers drawn on the court: aim reticle (pink ring + plus), landing "X" with a ring that
## closes in as the shuttle comes down, the cyan foot ring with the footing arc under the human.
const Match = preload("res://src/match_sim.gd")
const Athlete = preload("res://src/athlete.gd")
const Flight = preload("res://src/flight.gd")
const Steps = preload("res://src/steps.gd")
const Rig = preload("res://src/rig.gd")
const T = preload("res://src/toon.gd")
const UI = preload("res://src/ui_kit.gd")

const PINK := Color("ff3f9e")
const INK := Color(0.03, 0.12, 0.16, 1.0)
const STEADY := Color("52e86f")
const UNSTEADY := Color("ffd23f")
const FALLEN := Color("ff6b6b")
const RING_HIGH := 4.5       # shuttle height at which the landing ring is widest
const RING_WIDE := 2.2
const RING_TIGHT := 0.55

var _aim := Node3D.new()
var _aim_ring: MeshInstance3D
var _aim_plus: Array[MeshInstance3D] = []
var _aim_label := Label3D.new()
var _land := Node3D.new()
var _land_ring := Node3D.new()
var _foot := MeshInstance3D.new()
var _foot_mesh := ImmediateMesh.new()
var _land_cache := Vector3.ZERO
var _land_t := 0.0
var _drill_zone := Node3D.new()
var _drill_zone_key := ""

func _ready() -> void:
	add_child(_aim)
	# JV reticle: a squashed pink ring with a plus inside, white keyline
	var keyline := T.ring(_aim, Color.WHITE, 0.4, 0.05, Vector3(0, 0.03, 0), 0.95)
	keyline.scale = Vector3(1, 1, 0.78)
	_aim_ring = T.ring(_aim, PINK, 0.4, 0.032, Vector3(0, 0.034, 0), 1.0)
	_aim_ring.scale = Vector3(1, 1, 0.78)
	for k in 2:
		var white := T.box(_aim, Color.WHITE, Vector3(0, 0.036, 0), Vector3(0.5 if k == 0 else 0.13, 0.004, 0.13 if k == 0 else 0.5))
		white.material_override = T.unshaded(Color.WHITE)
		var bar := T.box(_aim, PINK, Vector3(0, 0.04, 0), Vector3(0.42 if k == 0 else 0.07, 0.004, 0.07 if k == 0 else 0.42))
		bar.material_override = T.unshaded(PINK)
		_aim_plus.append(bar)
	_aim_label.font = UI.font(800)
	_aim_label.font_size = 56
	_aim_label.fixed_size = true       # constant on-screen size however far the target is
	_aim_label.pixel_size = 0.0007
	_aim_label.outline_size = 18
	_aim_label.outline_modulate = Color("1b1230")
	_aim_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_aim_label.no_depth_test = true
	_aim_label.position = Vector3(0, 0.45, 0)
	_aim.add_child(_aim_label)
	# landing "X" (white keyline under pink bars)
	add_child(_land)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var w := T.box(_land, Color.WHITE, Vector3(0, 0.03, 0), Vector3(0.62, 0.004, 0.17))
		w.material_override = T.unshaded(Color.WHITE)
		w.rotation.y = s * PI / 4.0
		var p := T.box(_land, PINK, Vector3(0, 0.036, 0), Vector3(0.52, 0.004, 0.09))
		p.material_override = T.unshaded(PINK)
		p.rotation.y = s * PI / 4.0
	# the ring: a dark edge under a light band, so it reads on the orange court as well as on wood
	_land.add_child(_land_ring)
	T.ring(_land_ring, INK, 0.6, 0.06, Vector3(0, 0.026, 0))
	T.ring(_land_ring, Color("ffd6ee"), 0.6, 0.03, Vector3(0, 0.04, 0), 0.95)
	for band: MeshInstance3D in _land_ring.get_children():
		band.scale.y = 0.2           # flat on the floor, not a tube
		(band.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_land.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_foot.material_override = mat
	_foot.top_level = true
	_foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_foot)
	_foot.mesh = _foot_mesh
	add_child(_drill_zone)
	_drill_zone.visible = false

func set_drill_zones(rects: Array[Rect2]) -> void:
	var key := str(rects)
	if key == _drill_zone_key:
		return
	_drill_zone_key = key
	for c in _drill_zone.get_children():
		c.queue_free()
	_drill_zone.visible = not rects.is_empty()
	for r: Rect2 in rects:
		var c := r.get_center()
		var fill := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(r.size.x, 0.008, r.size.y)
		fill.mesh = fm
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(0.22, 0.92, 0.56, 0.24)
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fill.material_override = fmat
		fill.position = Vector3(c.x, 0.024, c.y)
		_drill_zone.add_child(fill)
		for edge: Array in [
			[Vector3(c.x, 0.029, r.position.y), Vector3(r.size.x, 0.006, 0.07)],
			[Vector3(c.x, 0.029, r.end.y), Vector3(r.size.x, 0.006, 0.07)],
			[Vector3(r.position.x, 0.029, c.y), Vector3(0.07, 0.006, r.size.y)],
			[Vector3(r.end.x, 0.029, c.y), Vector3(0.07, 0.006, r.size.y)],
		]:
			var b := T.box(_drill_zone, Color("37e271"), edge[0], edge[1])
			b.material_override = T.unshaded(Color("37e271"))

func update(m: Match, dt: float, playing: bool, mod_held := false, at: Vector3 = m.ath[0].pos) -> void:
	var a: Athlete = m.ath[0]
	# aim ring: which way the next stroke goes, not where it lands
	var spot := Vector3(0, 0, -5)
	var label := ""
	if playing:
		# the same functions the match uses at contact give the side and name of the stroke
		var pl := m.plan_shot(0, a.aim, mod_held)
		spot = pl.tgt
		var serving: bool = (m.phase == Match.Phase.SERVE or m.phase == Match.Phase.TOSS) and m.server == 0
		var incoming: bool = m.phase == Match.Phase.RALLY and m.last_hitter != 0 and m.shuttle.z > 0.0 and m.shuttle.distance_to(a.pos) < 5.0
		var live := serving or incoming
		label = pl.label if live else ""
	_aim.position = spot
	_aim_label.text = label
	_aim_label.visible = label != ""
	var col := PINK
	(_aim_ring.material_override as StandardMaterial3D).albedo_color = col
	for b in _aim_plus:
		(b.material_override as StandardMaterial3D).albedo_color = col
	_aim.visible = playing
	# landing X for shuttles heading to my side
	_land_t -= dt
	var heading := m.phase == Match.Phase.RALLY and m.last_hitter == 1 and m.pending.is_empty()
	_land.visible = heading and playing
	if heading:
		if _land_t <= 0.0:
			_land_t = 0.05
			_land_cache = Flight.landing(m.shuttle, m.vel).pos
		_land.global_position = Vector3(_land_cache.x, 0.0, _land_cache.z)
		_size_land_ring(m.shuttle, m.vel)
	_draw_foot(a, playing, at)

## Width says how long is left: wide while the shuttle is high, tight and solid as it arrives. While it
## is still climbing it counts as being at the top of its climb, so the ring only ever closes.
func _size_land_ring(p: Vector3, v: Vector3) -> void:
	var height := p.y
	while v.y > 0.0:
		v = Flight.advance(v)
		height += v.y * Flight.DT
	var up := clampf(height / RING_HIGH, 0.0, 1.0)
	var k := lerpf(RING_TIGHT, RING_WIDE, up)
	_land_ring.scale = Vector3(k, 1.0, k)
	for band: MeshInstance3D in _land_ring.get_children():
		(band.material_override as StandardMaterial3D).albedo_color.a = lerpf(1.0, 0.55, up)

## What the arc under the human says about the footing: how much of it is left, and how bad.
## On the floor it fills up instead, so the player sees when a stroke is possible again.
static func foot_gauge(st: Steps) -> Dictionary:
	if st.phase == "down":
		return {"ratio": clampf(1.0 - float(st.down) / float(Rig.DOWN_TICKS), 0.05, 1.0), "color": FALLEN}
	var ratio := clampf(inverse_lerp(0.45, 1.0, st.balance), 0.08, 1.0)
	var col := STEADY if st.balance >= 0.79 else UNSTEADY       # 0.79: enough to go around the head
	if st.phase == "dive" or st.balance < 0.60:
		col = FALLEN
	return {"ratio": ratio, "color": col}

static func arc_band(mesh: ImmediateMesh, c: Vector3, r0: float, r1: float, a0: float, a1: float, col: Color) -> void:
	var segs := maxi(2, int(absf(a1 - a0) / TAU * 64.0))
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in segs + 1:
		var ang := a0 + (a1 - a0) * float(k) / segs
		var d := Vector3(cos(ang), 0, sin(ang))
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c + d * r0)
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c + d * r1)
	mesh.surface_end()

func _draw_foot(a: Athlete, playing: bool, at: Vector3) -> void:
	_foot_mesh.clear_surfaces()
	if not playing:
		return
	var c := Vector3(at.x, 0.04, at.z)
	var up := Vector3(0, 0.012, 0)
	arc_band(_foot_mesh, c, 0.50, 0.66, 0.0, TAU, INK)
	arc_band(_foot_mesh, c + up, 0.535, 0.625, 0.0, TAU, Color("33d6ee"))
	arc_band(_foot_mesh, c, 0.0, 0.2, 0.0, TAU, INK)
	arc_band(_foot_mesh, c + up * 1.5, 0.0, 0.15, 0.0, TAU, Color("33d6ee"))
	var gauge := foot_gauge(a.steps)
	var span := TAU * 0.78
	var lit: float = span * gauge.ratio
	var mid := PI / 2.0
	arc_band(_foot_mesh, c, 0.70, 0.86, mid - span * 0.5, mid + span * 0.5, INK)
	arc_band(_foot_mesh, c + up, 0.735, 0.825, mid - lit * 0.5, mid + lit * 0.5, gauge.color)
