extends RefCounted
## Cel-shaded mesh helpers. Every solid gets the same inverted-hull outline (JV "Mii-like" look).
static var _toon: Shader = load("res://src/toon.gdshader")
static var _outline: Shader = load("res://src/outline.gdshader")
static var _cache := {}
static var _outline_mat: ShaderMaterial

static func outline_material() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = _outline
	return _outline_mat

static func mat(color: Color, outlined := true, faceted := false) -> ShaderMaterial:
	var key := str(color.to_html(), outlined, faceted)
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = _toon
		m.set_shader_parameter("albedo", color)
		m.set_shader_parameter("faceted", faceted)
		if outlined:
			m.next_pass = outline_material()
		_cache[key] = m
	return _cache[key]

static func unshaded(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _mi(parent: Node, mesh: Mesh, color: Color, p: Vector3, outlined: bool, faceted := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, outlined, faceted)
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func oval(parent: Node, color: Color, p: Vector3, size: Vector3, outlined := true) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 20
	s.rings = 10
	var mi := _mi(parent, s, color, p, outlined)
	mi.scale = size
	return mi

static func box(parent: Node, color: Color, p: Vector3, size: Vector3, outlined := false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(parent, b, color, p, outlined)

static func cyl(parent: Node, color: Color, p: Vector3, r: float, h: float, outlined := false) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 14
	return _mi(parent, c, color, p, outlined)

static func ring(parent: Node, color: Color, radius: float, width: float, p := Vector3.ZERO, alpha := 1.0) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius - width
	t.outer_radius = radius + width
	t.rings = 40
	t.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = unshaded(color, alpha)
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Stretch a unit cylinder (radius 1, height 1) between two points.
static func link(obj: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var len := maxf(d.length(), 0.001)
	var y := d / len
	var x := y.cross(Vector3.BACK)
	if x.length_squared() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	obj.transform = Transform3D(Basis(x * r, y * len, z * r), (a + b) * 0.5)

static func unit_cyl(parent: Node, color: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 12
	return _mi(parent, c, color, Vector3.ZERO, true)

# ---- soft boxy "Mii" blobs: superellipsoid with exponent n (2 = ellipsoid, higher = boxier)
static var _blobs := {}
static func _sc(w: float, e: float) -> float:
	var c := cos(w)
	return signf(c) * pow(absf(c), e)
static func _ss(w: float, e: float) -> float:
	var s := sin(w)
	return signf(s) * pow(absf(s), e)

static func blob_mesh(size: Vector3, n: float) -> ArrayMesh:
	var key := str(size, n)
	if _blobs.has(key):
		return _blobs[key]
	var seg := 22
	var ring := 14
	var a := size.x * 0.5
	var b := size.y * 0.5
	var c := size.z * 0.5
	var e := 2.0 / n
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in ring + 1:
		var v := -PI / 2.0 + PI * float(j) / ring
		for i in seg + 1:
			var u := -PI + TAU * float(i) / seg
			verts.append(Vector3(a * _sc(v, e) * _sc(u, e), b * _ss(v, e), c * _sc(v, e) * _ss(u, e)))
			var nn := Vector3(_sc(v, 2.0 - e) * _sc(u, 2.0 - e) / a, _ss(v, 2.0 - e) / b, _sc(v, 2.0 - e) * _ss(u, 2.0 - e) / c)
			norms.append(nn.normalized() if nn.length() > 0.0001 else Vector3.UP)
	for j in ring:
		for i in seg:
			var i0 := j * (seg + 1) + i
			var i1 := i0 + 1
			var i2 := i0 + seg + 1
			var i3 := i2 + 1
			idx.append_array([i0, i1, i2, i1, i3, i2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_blobs[key] = m
	return m

static func blob(parent: Node, color: Color, p: Vector3, size: Vector3, n := 2.5, outlined := true) -> MeshInstance3D:
	var mi := _mi(parent, blob_mesh(size, n), color, p, outlined)
	return mi

## Sharp faceted shard (4-sided cone) pointing along +Y, used for hair tufts / ears.
static func shard(parent: Node, color: Color, p: Vector3, radius: float, height: float, outlined := true) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 4
	c.rings = 1
	var mi := _mi(parent, c, color, p, outlined, true)
	return mi

static func facet_dome(parent: Node, color: Color, p: Vector3, size: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 9
	s.rings = 5
	var mi := _mi(parent, s, color, p, true, true)
	mi.scale = size
	return mi

const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float strength = 0.4;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.05, 0.1, 0.1);
	ALPHA = smoothstep(1.0, 0.45, d) * strength;
}
"""
static var _shadow_mat: ShaderMaterial
static func soft_shadow(parent: Node) -> MeshInstance3D:
	if _shadow_mat == null:
		var sh := Shader.new()
		sh.code = SHADOW_SHADER
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = sh
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	parent.add_child(mi)
	return mi
