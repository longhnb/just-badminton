extends Node3D
## Venue builders, modelled on the two venues seen in the Just Volleyball gameplay videos.
##  "gym"   = bright school gym: glossy wood floor, pink apron band, pale walls with a pink stripe,
##            red panel + double doors, tiered stands full of flat colourful chibi spectators.
##  "arena" = "Nationals" arena: cyan apron, orange court, green ad boards, dark stands with confetti.
const T = preload("res://src/toon.gd")
const Court = preload("res://src/court.gd")

const FLOOR_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform vec3 base : source_color = vec3(0.93, 0.66, 0.43);
uniform float board_w = 0.55;
varying vec3 wp;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float b = wp.x / board_w;
	float id = floor(b);
	float n = h21(vec2(id, 3.0));
	float f = fract(b);
	float seam = smoothstep(0.0, 0.04, f) * smoothstep(1.0, 0.96, f);
	// long soft grain along the boards + a slow lighter/darker wash, like the polished gym floor
	float grain = vnoise(vec2(wp.x * 9.0 + id * 7.0, wp.z * 0.7)) * 0.5 + vnoise(vec2(wp.x * 31.0, wp.z * 2.2)) * 0.25;
	float wash = vnoise(wp.xz * 0.35);
	vec3 c = base * (0.9 + 0.1 * n + 0.08 * grain);
	c = mix(c, c * vec3(1.08, 1.05, 1.0), wash * 0.6);
	ALBEDO = c * mix(0.86, 1.0, seam);
	ROUGHNESS = 0.55;
}
"""
const NET_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 cells = vec2(56.0, 7.0);
uniform float thick = 0.07;
void fragment() {
	vec2 g = UV * cells;
	vec2 f = abs(fract(g) - 0.5);
	vec2 aa = fwidth(g) * 0.9;
	float lx = smoothstep(0.5 - thick - aa.x, 0.5 - thick + aa.x, f.x);
	float ly = smoothstep(0.5 - thick - aa.y, 0.5 - thick + aa.y, f.y);
	ALBEDO = vec3(0.04, 0.04, 0.06);
	ALPHA = max(lx, ly) * 0.92;
}
"""
const TAPE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float dashes = 60.0;
void fragment() {
	float d = step(0.5, fract(UV.x * dashes));
	float edge = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.82, UV.y);
	ALBEDO = mix(vec3(0.05, 0.05, 0.07), vec3(1.0), max(edge, 1.0 - d * 0.55));
}
"""
const CONFETTI_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec4 col;
void vertex() {
	col = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	wp.y -= mod(TIME * (0.35 + INSTANCE_CUSTOM.x * 0.3) + INSTANCE_CUSTOM.y * 11.0, 9.0);
	wp.x += sin(TIME * (0.8 + INSTANCE_CUSTOM.x) + INSTANCE_CUSTOM.y * 6.28) * 0.35;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float tw = 0.6 + 0.4 * sin(TIME * (3.0 + INSTANCE_CUSTOM.x * 4.0) + INSTANCE_CUSTOM.y * 20.0);
	vec3 pos = wp + (right * VERTEX.x + up * VERTEX.y) * INSTANCE_CUSTOM.z * tw;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}
void fragment() { ALBEDO = col.rgb; }
"""

const SS := 2                  # supersampling of the hand-drawn sprites (crisp at close range)
const SPR_W := 44 * SS
const SPR_H := 66 * SS
const SPR_COLS := 6
const SPR_ROWS := 4

var venue := "gym"

func build(v: String = "gym") -> void:
	venue = v
	if v == "arena":
		_build_arena()
	else:
		_build_gym()
	_net()

# ---------------------------------------------------------------- shared pieces
func _floor(color: Color) -> void:
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("base", color)
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(90, 0.3, 90)
	mi.mesh = bx
	mi.material_override = m
	mi.position = Vector3(0, -0.15, 0)
	add_child(mi)

func _slab(col: Color, y: float, w: float, l: float, thick := 0.008) -> void:
	T.box(self, col, Vector3(0, y, 0), Vector3(w, thick, l))

func _lines(col: Color, y := 0.016) -> void:
	var back := Court.HALF_L - 0.76 * Court.K       # back service line (doubles long service)
	for z in [-Court.HALF_L, -back, -Court.SHORT, Court.SHORT, back, Court.HALF_L]:
		T.box(self, col, Vector3(0, y, z), Vector3(Court.POST_X * 2.0 + 0.04, 0.006, 0.05))
	for x in [-Court.POST_X, -Court.HALF_W, Court.HALF_W, Court.POST_X]:
		T.box(self, col, Vector3(x, y, 0), Vector3(0.05, 0.006, Court.HALF_L * 2.0))
	for sd in [-1, 1]:
		T.box(self, col, Vector3(0, y, sd * (Court.SHORT + Court.HALF_L) * 0.5), Vector3(0.05, 0.006, Court.HALF_L - Court.SHORT))

func _post(post_col: Color, pad: bool) -> void:
	for sx in [-1, 1]:
		var x: float = (Court.POST_X + 0.05) * sx
		T.cyl(self, post_col, Vector3(x, 0.8, 0), 0.05, 1.6, true)
		T.cyl(self, post_col.darkened(0.25), Vector3(x, 0.04, 0), 0.2, 0.08, true)
		if pad:
			T.box(self, post_col.lightened(0.1), Vector3(x, 0.95, 0), Vector3(0.14, 1.1, 0.14), true)
		# red / white striped antenna above the tape
		for k in 7:
			T.cyl(self, Color("e8344a") if k % 2 == 0 else Color("ffffff"), Vector3(x - sx * 0.04, 1.6 + 0.07 + k * 0.12, 0), 0.016, 0.12, false)

func _net() -> void:
	var post := Color("e8567a") if venue == "gym" else Color("2f6fe0")
	_post(post, venue == "arena")
	var shader := Shader.new()
	shader.code = NET_SHADER
	var nm := ShaderMaterial.new()
	nm.shader = shader
	var net := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(Court.NET_LEN, 0.74)
	net.mesh = qm
	net.material_override = nm
	net.position = Vector3(0, 1.17, 0)
	add_child(net)
	var tsh := Shader.new()
	tsh.code = TAPE_SHADER
	for yy in [1.57, 0.8]:
		var tape := MeshInstance3D.new()
		var tq := QuadMesh.new()
		tq.size = Vector2(Court.NET_LEN, 0.07 if yy > 1.0 else 0.05)
		tape.mesh = tq
		var tm := ShaderMaterial.new()
		tm.shader = tsh
		tape.material_override = tm
		tape.position = Vector3(0, yy, 0)
		add_child(tape)

# ---------------------------------------------------------------- flat sprite crowd
## Procedurally drawn chibi spectators (big head, tiny body, dark outline), one atlas cell each.
func _sd_ell(px: float, py: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var dx := (px - cx) / rx
	var dy := (py - cy) / ry
	return (sqrt(dx * dx + dy * dy) - 1.0) * minf(rx, ry)

func _sd_box(px: float, py: float, cx: float, cy: float, hx: float, hy: float, r: float) -> float:
	var qx := absf(px - cx) - hx + r
	var qy := absf(py - cy) - hy + r
	return sqrt(maxf(qx, 0.0) * maxf(qx, 0.0) + maxf(qy, 0.0) * maxf(qy, 0.0)) + minf(maxf(qx, qy), 0.0) - r

func _stamp(img: Image, ox: int, oy: int, kind: int, a0: float, b0: float, c0: float, d0: float, col: Color, ol: Color) -> void:
	var a := a0 * SS
	var b := b0 * SS
	var c := c0 * SS
	var d := d0 * SS
	var x0 := maxi(0, int(a - c - 3 * SS))
	var x1 := mini(SPR_W - 1, int(a + c + 3 * SS))
	var y0 := maxi(0, int(b - d - 3 * SS))
	var y1 := mini(SPR_H - 1, int(b + d + 3 * SS))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var px := x + 0.5
			var py := y + 0.5
			var sd := _sd_ell(px, py, a, b, c, d) if kind == 0 else _sd_box(px, py, a, b, c, d, minf(c, d) * 0.55)
			var cov_o := clampf(0.5 - (sd - 1.3 * SS), 0.0, 1.0)
			var cov := clampf(0.5 - sd, 0.0, 1.0)
			if cov_o <= 0.0:
				continue
			var old := img.get_pixel(ox + x, oy + y)
			var cur := old
			var ao := cov_o
			cur = Color(old.r * (1.0 - ao) + ol.r * ao, old.g * (1.0 - ao) + ol.g * ao, old.b * (1.0 - ao) + ol.b * ao, maxf(old.a, ao))
			if cov > 0.0:
				cur = Color(cur.r * (1.0 - cov) + col.r * cov, cur.g * (1.0 - cov) + col.g * cov, cur.b * (1.0 - cov) + col.b * cov, maxf(cur.a, cov))
			img.set_pixel(ox + x, oy + y, cur)

static var _atlas: ImageTexture

func _crowd_atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var img := Image.create(SPR_W * SPR_COLS, SPR_H * SPR_ROWS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var skins := [Color("f6d3b3"), Color("ecc09a"), Color("d9a47a"), Color("b9805a"), Color("8d5a3c"), Color("f9e0cc")]
	var hairs := [Color("2a1c18"), Color("4a2e20"), Color("7a4a2a"), Color("c9a043"), Color("e8d27a"), Color("d94a4a"), Color("3fbf8f"), Color("2f8f6a"), Color("5a63d9"), Color("8a4ad9"), Color("f26ea8"), Color("f4f0ea"), Color("1c1c24")]
	var shirts := [Color("ffd23f"), Color("4aa8ff"), Color("ff6b6b"), Color("f4f0ea"), Color("3fbf6a"), Color("b07cff"), Color("ff9a3c"), Color("2f3a5a"), Color("ff8fb8")]
	var pants := [Color("4a5f8a"), Color("3a3f4a"), Color("f4f0ea"), Color("6b8f5a"), Color("8a4a5a")]
	var ol := Color("1d1722")
	for i in SPR_COLS * SPR_ROWS:
		var ox := (i % SPR_COLS) * SPR_W
		var oy := (i / SPR_COLS) * SPR_H
		var skin: Color = skins[rng.randi() % skins.size()]
		var hair: Color = hairs[rng.randi() % hairs.size()]
		var shirt: Color = shirts[rng.randi() % shirts.size()]
		var pant: Color = pants[rng.randi() % pants.size()]
		var cx := SPR_W / float(SS) * 0.5
		var cheer := rng.randf() < 0.3
		var long_hair := rng.randf() < 0.4
		# legs
		_stamp(img, ox, oy, 1, cx - 6.5, 58.0, 4.2, 6.5, pant, ol)
		_stamp(img, ox, oy, 1, cx + 6.5, 58.0, 4.2, 6.5, pant, ol)
		# long hair behind the head and shoulders
		if long_hair:
			_stamp(img, ox, oy, 1, cx, 33.0, 17.5, 15.0, hair, ol)
		# arms (hands up when cheering)
		var ay := 30.0 if cheer else 46.0
		var ax := 14.5 if cheer else 12.5
		_stamp(img, ox, oy, 0, cx - ax - 2.0, ay, 3.6, 5.8 if cheer else 6.2, skin, ol)
		_stamp(img, ox, oy, 0, cx + ax + 2.0, ay, 3.6, 5.8 if cheer else 6.2, skin, ol)
		# torso
		_stamp(img, ox, oy, 1, cx, 47.0, 9.5, 11.0, shirt, ol)
		# head
		_stamp(img, ox, oy, 1, cx, 24.5, 16.5, 14.5, skin, ol)
		# hair cap + fringe
		_stamp(img, ox, oy, 1, cx, 15.0, 17.2, 8.5, hair, ol)
		var fr := rng.randi() % 3
		if fr == 0:
			_stamp(img, ox, oy, 1, cx - 8.0, 21.0, 7.5, 3.8, hair, ol)
		elif fr == 1:
			_stamp(img, ox, oy, 1, cx + 7.0, 21.0, 8.0, 3.6, hair, ol)
		else:
			_stamp(img, ox, oy, 1, cx, 20.5, 10.0, 3.0, hair, ol)
		if rng.randf() < 0.3:
			_stamp(img, ox, oy, 0, cx + 15.5, 11.0, 4.0, 4.0, hair, ol)   # bun / pigtail
		# face: small, low
		var ey := 27.0 + rng.randf_range(-0.5, 1.0)
		_stamp(img, ox, oy, 0, cx - 6.0, ey, 1.9, 2.4, ol, ol)
		_stamp(img, ox, oy, 0, cx + 6.0, ey, 1.9, 2.4, ol, ol)
		_stamp(img, ox, oy, 0, cx, 33.2, 2.6 if rng.randf() < 0.5 else 1.6, 1.4, Color("c8584f"), Color("8a3a36"))
		if rng.randf() < 0.45:
			_stamp(img, ox, oy, 0, cx - 11.0, 31.0, 2.4, 1.5, Color(1.0, 0.55, 0.55, 1.0), Color(1.0, 0.55, 0.55, 1.0))
			_stamp(img, ox, oy, 0, cx + 11.0, 31.0, 2.4, 1.5, Color(1.0, 0.55, 0.55, 1.0), Color(1.0, 0.55, 0.55, 1.0))
	img.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(img)
	return _atlas

## spots: Array of Vector3 (feet position). Each cell of the atlas becomes one MultiMesh.
func _sprite_crowd(spots: Array[Vector3], rng: RandomNumberGenerator, tint: Color, size := Vector2(0.78, 1.16)) -> void:
	var tex := _crowd_atlas()
	var buckets: Array = []
	for i in SPR_COLS * SPR_ROWS:
		buckets.append([])
	for s in spots:
		buckets[rng.randi() % buckets.size()].append(s)
	for i in buckets.size():
		var list: Array = buckets[i]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var q := QuadMesh.new()
		q.size = size
		q.center_offset = Vector3(0, size.y * 0.5, 0)
		mm.mesh = q
		mm.instance_count = list.size()
		for k in list.size():
			var sc := rng.randf_range(0.9, 1.12)
			mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), list[k]))
			var shade := rng.randf_range(0.9, 1.0)
			mm.set_instance_color(k, Color(tint.r * shade, tint.g * shade, tint.b * shade, 1.0))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.billboard_keep_scale = true
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.uv1_scale = Vector3(1.0 / SPR_COLS, 1.0 / SPR_ROWS, 1.0)
		mat.uv1_offset = Vector3(float(i % SPR_COLS) / SPR_COLS, float(i / SPR_COLS) / SPR_ROWS, 0.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

## Tiered stands along both sides: dark steps, coloured seat strips, handrails.
func _stands(step_col: Color, seat_col: Color, rail_col: Color, rows: int, x0: float, z_from: float, z_to: float, spots: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var zc := (z_from + z_to) * 0.5
	var zl := absf(z_to - z_from)
	for sd in [-1, 1]:
		for r in rows:
			var h := 0.45 + r * 0.5
			var x: float = sd * (x0 + r * 0.85)
			T.box(self, step_col, Vector3(x + sd * 0.4, h * 0.5, zc), Vector3(0.85, h, zl))
			T.box(self, step_col.lightened(0.08), Vector3(x, h + 0.02, zc), Vector3(0.55, 0.05, zl))
			T.box(self, seat_col, Vector3(x - sd * 0.02, h + 0.1, zc), Vector3(0.3, 0.14, zl))
			var z := z_from + 0.5
			while z < z_to - 0.4:
				if rng.randf() < 0.93:
					spots.append(Vector3(x + sd * 0.12 + rng.randf_range(-0.08, 0.08), h + 0.14, z + rng.randf_range(-0.1, 0.1)))
				z += 0.64

# ---------------------------------------------------------------- GYM (wood floor, pink apron, pale walls)
func _build_gym() -> void:
	_floor(Color(0.96, 0.74, 0.52))
	var pink := Color("f2748f")
	# pink apron ring around the wooden playing floor (a thick frame of four bars)
	var iw := Court.POST_X * 2.0 + 7.4
	var il := Court.HALF_L * 2.0 + 5.2
	var ow := iw + 4.2
	var ol := il + 4.4
	var bar_w := (ow - iw) * 0.5
	var bar_l := (ol - il) * 0.5
	T.box(self, pink, Vector3(-(iw * 0.5 + bar_w * 0.5), 0.006, 0), Vector3(bar_w, 0.012, ol))
	T.box(self, pink, Vector3(iw * 0.5 + bar_w * 0.5, 0.006, 0), Vector3(bar_w, 0.012, ol))
	T.box(self, pink, Vector3(0, 0.006, -(il * 0.5 + bar_l * 0.5)), Vector3(iw, 0.012, bar_l))
	T.box(self, pink, Vector3(0, 0.006, il * 0.5 + bar_l * 0.5), Vector3(iw, 0.012, bar_l))
	_lines(Color("fffaf0"), 0.018)
	var wall := Color("dedcd8")
	# far wall: pale, pink stripe, big red mat panel, double doors with green exit signs
	T.box(self, wall, Vector3(0, 8, -13.8), Vector3(70, 16, 0.5))
	T.box(self, pink, Vector3(0, 5.2, -13.52), Vector3(70, 0.22, 0.1))
	T.box(self, Color("e24a62"), Vector3(0, 1.6, -13.48), Vector3(8.0, 3.2, 0.14))
	for dx in [-10.0, 10.0]:
		T.box(self, Color("e4b98a"), Vector3(dx, 1.7, -13.46), Vector3(2.5, 3.4, 0.18))
		T.box(self, Color("c99768"), Vector3(dx - 0.62, 1.55, -13.35), Vector3(0.9, 1.2, 0.06))
		T.box(self, Color("c99768"), Vector3(dx + 0.62, 1.55, -13.35), Vector3(0.9, 1.2, 0.06))
		var sgn := T.box(self, Color("3fd07a"), Vector3(dx, 3.75, -13.4), Vector3(0.7, 0.2, 0.06))
		sgn.material_override = T.unshaded(Color("3fd07a"))
	# pillars + side walls
	for dx in [-14.0, -6.0, 6.0, 14.0]:
		T.box(self, wall.lightened(0.03), Vector3(dx, 8, -15.5), Vector3(1.6, 16, 1.0))
	for sd in [-1, 1]:
		T.box(self, wall, Vector3(sd * 27, 8, 0), Vector3(0.5, 16, 70))
	T.box(self, wall, Vector3(0, 8, 30), Vector3(70, 16, 0.5))
	T.box(self, Color("e6e4e0"), Vector3(0, 16.2, 0), Vector3(70, 0.5, 70))
	# stands + sprite crowd
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spots: Array[Vector3] = []
	_stands(Color("5b5e66"), Color("cf3a52"), Color("30323a"), 10, 9.3, -12.5, 12.5, spots, rng)
	_sprite_crowd(spots, rng, Color(1, 1, 1))
	for i in range(-2, 3):
		for j in range(-2, 3):
			var lamp := T.box(self, Color("ffffff"), Vector3(i * 7.0, 15.8, j * 8.0), Vector3(3.0, 0.1, 0.8))
			lamp.material_override = T.unshaded(Color("ffffff"))

# ---------------------------------------------------------------- ARENA ("Nationals": cyan apron, orange court, dark crowd)
func _build_arena() -> void:
	_floor(Color(0.2, 0.78, 0.84))
	T.box(self, Color("34cdd9"), Vector3(0, 0.003, 0), Vector3(90, 0.004, 90))
	_slab(Color("fb9a3b"), 0.006, Court.POST_X * 2.0 + 0.4, Court.HALF_L * 2.0 + 0.4, 0.012)
	T.box(self, Color("f58a2a"), Vector3(0, 0.01, 0), Vector3(Court.POST_X * 2.0, 0.008, Court.HALF_L * 2.0))
	_lines(Color("fffaf0"), 0.02)
	var dark := Color("14161c")
	T.box(self, dark, Vector3(0, 8, -22), Vector3(90, 16, 0.5))
	T.box(self, dark, Vector3(0, 8, 32), Vector3(90, 16, 0.5))
	for sd in [-1, 1]:
		T.box(self, dark, Vector3(sd * 30, 8, 0), Vector3(0.5, 16, 90))
	# green ad boards ringing the apron
	var gd := Color("1c8a52")
	var gl := Color("27a463")
	var bz := 11.0
	var bx := 8.4
	for i in range(-5, 6):
		var c := gd if i % 2 == 0 else gl
		T.box(self, c, Vector3(i * 2.2, 0.55, -bz), Vector3(2.2, 1.1, 0.2))
		T.box(self, Color("e9fff2"), Vector3(i * 2.2, 1.12, -bz), Vector3(2.2, 0.05, 0.22))
	for sd in [-1, 1]:
		for i in range(-5, 5):
			var c := gd if i % 2 == 0 else gl
			T.box(self, c, Vector3(sd * bx, 0.55, i * 2.2 - 0.0), Vector3(0.2, 1.1, 2.2))
			T.box(self, Color("e9fff2"), Vector3(sd * bx, 1.12, i * 2.2), Vector3(0.22, 0.05, 2.2))
	for i in range(-2, 3):
		var l := Label3D.new()
		l.text = "just badminton"
		l.font_size = 64
		l.pixel_size = 0.0058
		l.modulate = Color("f2fff7")
		l.outline_size = 0
		l.position = Vector3(i * 4.4, 0.6, -bz + 0.12)
		add_child(l)
	for sd in [-1, 1]:
		for i in range(-2, 2):
			var l := Label3D.new()
			l.text = "just badminton"
			l.font_size = 64
			l.pixel_size = 0.0058
			l.modulate = Color("f2fff7")
			l.outline_size = 0
			l.position = Vector3(sd * (bx - 0.12), 0.6, i * 4.4 + 2.2)
			l.rotation.y = -sd * PI / 2
			add_child(l)
	# green chevron banner strips floating over the stands
	for k in 3:
		var strip := T.box(self, Color("1fb36a"), Vector3(0, 8.0 + k * 0.0, -20.4), Vector3(14, 0.6, 0.1))
		strip.material_override = T.unshaded(Color("1fb36a"))
		strip.position.y = 8.2
	# stands (dark) with a dim sprite crowd + glow sticks and confetti
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var spots: Array[Vector3] = []
	_stands(Color("1c1e25"), Color("23262e"), Color("2c2f38"), 11, 10.4, -19.5, 14.0, spots, rng)
	for r in 11:
		var h := 0.45 + r * 0.62
		T.box(self, Color("1c1e25"), Vector3(0, h * 0.5, -13.0 - r * 1.0), Vector3(36, h, 1.0))
		var xx := -17.0
		while xx < 17.0:
			if rng.randf() < 0.93:
				spots.append(Vector3(xx + rng.randf_range(-0.1, 0.1), h + 0.14, -13.0 - r * 1.0))
			xx += 0.64
	_sprite_crowd(spots, rng, Color(0.13, 0.14, 0.19))
	_confetti(rng)

func _confetti(rng: RandomNumberGenerator) -> void:
	var n := 420
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.26)
	mm.mesh = q
	mm.instance_count = n
	var cols := [Color("ff4f9a"), Color("ffe14d"), Color("4fd8ff"), Color("7dff6a"), Color("ffffff"), Color("ff9a3c")]
	for i in n:
		var side := rng.randi() % 3
		var p := Vector3(rng.randf_range(-16, 16), rng.randf_range(7.0, 15.0), rng.randf_range(-19, -9))
		if side == 1:
			p = Vector3(-rng.randf_range(10, 22), rng.randf_range(6.0, 14.0), rng.randf_range(-14, 12))
		elif side == 2:
			p = Vector3(rng.randf_range(10, 22), rng.randf_range(6.0, 14.0), rng.randf_range(-14, 12))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_color(i, cols[rng.randi() % cols.size()])
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.8, 1.6), 1.0))
	var sh := Shader.new()
	sh.code = CONFETTI_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 40, 80))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
