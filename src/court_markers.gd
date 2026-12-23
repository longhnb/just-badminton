extends Node3D
## Ground markers drawn on the court: aim reticle (pink ring + plus), landing "X", the cyan foot
## ring with the green stamina arc under the human, and the jump-charge arc.
const Match = preload("res://src/match_sim.gd")
const Athlete = preload("res://src/athlete.gd")
const Flight = preload("res://src/flight.gd")
const T = preload("res://src/toon.gd")
const UI = preload("res://src/ui_kit.gd")

const PINK := Color("ff3f9e")
const INK := Color(0.03, 0.12, 0.16, 1.0)

var _aim := Node3D.new()
var _aim_ring: MeshInstance3D
var _aim_plus: Array[MeshInstance3D] = []
var _aim_label := Label3D.new()
var _land := Node3D.new()
var _foot := MeshInstance3D.new()
var _foot_mesh := ImmediateMesh.new()
var _jump := MeshInstance3D.new()
var _jump_mesh := ImmediateMesh.new()
var _land_cache := Vector3.ZERO
var _land_t := 0.0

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
	_land.visible = false
	for mi in [_foot, _jump]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_foot.mesh = _foot_mesh
	_jump.mesh = _jump_mesh

func update(m: Match, dt: float, playing: bool) -> void:
	var a: Athlete = m.ath[0]
	# aim reticle: turns red when the serve target is illegal
	var aim := Vector3(0, 0, -5)
	var label := ""
	if playing:
		# the reticle shows where the shot WILL go: the cursor is resolved into a legal target for
		# the stroke you are about to play (same function the match uses at contact)
		var c: float = a.swing_charge if a.swing_charging else 0.3
		var pl := m.plan_shot(0, c, a.cmd_key, a.aim)
		aim = pl.tgt
		var serving: bool = (m.phase == Match.Phase.SERVE or m.phase == Match.Phase.TOSS) and m.server == 0
		var incoming: bool = m.phase == Match.Phase.RALLY and m.last_hitter != 0 and m.shuttle.z > 0.0 and m.shuttle.distance_to(a.pos) < 5.0
		var live := serving or incoming
		label = pl.label if live else ""
	_aim.position = aim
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
			_land_cache = Flight.landing(m.shuttle, m.vel, m.curve).pos
		_land.global_position = Vector3(_land_cache.x, 0.0, _land_cache.z)
	_draw_jump(a)
	_draw_foot(a, playing)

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

## Colour of the stamina arc: red flash when winded, amber when low, else green.
static func stamina_color(stamina: float, winded: float, now_ms: int) -> Color:
	if winded > 0.0 and (now_ms / 120) % 2 == 0:
		return Color("ff4a4a")
	return Color("52e86f") if stamina > 0.3 else Color("ffc23a")

func _draw_foot(a: Athlete, playing: bool) -> void:
	_foot_mesh.clear_surfaces()
	if not playing:
		return
	var c := Vector3(a.pos.x, 0.04, a.pos.z)
	var up := Vector3(0, 0.012, 0)
	arc_band(_foot_mesh, c, 0.50, 0.66, 0.0, TAU, INK)
	arc_band(_foot_mesh, c + up, 0.535, 0.625, 0.0, TAU, Color("33d6ee"))
	arc_band(_foot_mesh, c, 0.0, 0.2, 0.0, TAU, INK)
	arc_band(_foot_mesh, c + up * 1.5, 0.0, 0.15, 0.0, TAU, Color("33d6ee"))
	var span := TAU * 0.78 * clampf(a.stamina, 0.0, 1.0)
	if span > 0.05:
		var mid := PI / 2.0
		arc_band(_foot_mesh, c, 0.70, 0.86, mid - span * 0.5, mid + span * 0.5, INK)
		arc_band(_foot_mesh, c + up, 0.735, 0.825, mid - span * 0.5, mid + span * 0.5, stamina_color(a.stamina, a.winded, Time.get_ticks_msec()))

func _draw_jump(a: Athlete) -> void:
	_jump_mesh.clear_surfaces()
	if not a.jump_charging:
		return
	var col := Color(1, 1, 1, 0.95) if a.bam_window() else Color(0.3, 0.92, 0.45, 0.9)
	arc_band(_jump_mesh, Vector3(a.pos.x, 0.07, a.pos.z), 0.95, 1.09, -PI / 2.0, -PI / 2.0 + TAU * a.jump_charge, col)
