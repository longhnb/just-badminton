extends Node3D
## Short-lived 3D effects: expanding hit rings, floating call-out text, dust puffs.
const T = preload("res://src/toon.gd")

var _items: Array = []

func burst(p: Vector3, col: Color, scale_to: float, flat := false) -> void:
	var r := T.ring(self, col, 0.2, 0.02, p, 0.95)
	_items.append({"node": r, "t": 0.0, "life": 0.28, "grow": scale_to * 2.6, "flat": flat, "base": Vector3.ONE})

func label(p: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 84
	l.pixel_size = 0.0046
	l.modulate = col
	l.outline_size = 26
	l.outline_modulate = Color("1b1230")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = p
	add_child(l)
	_items.append({"node": l, "t": 0.0, "life": 0.8, "label": true})

func puff(p: Vector3) -> void:
	var n := T.oval(self, Color.WHITE, p + Vector3(randf_range(-0.12, 0.12), 0.1, randf_range(-0.1, 0.1)), Vector3.ONE * randf_range(0.16, 0.26), false)
	n.material_override = T.unshaded(Color.WHITE, 0.85)
	_items.append({"node": n, "t": 0.0, "life": 0.45, "grow": 1.6, "flat": true, "base": n.scale})

func tick(dt: float, cam_pos: Vector3) -> void:
	for f in _items.duplicate():
		f.t += dt
		var k: float = f.t / f.life
		var n: Node3D = f.node
		if k >= 1.0:
			n.queue_free()
			_items.erase(f)
			continue
		if f.has("label"):
			n.position.y += dt * 1.3
			(n as Label3D).modulate.a = 1.0 - k * k
			n.scale = Vector3.ONE * (1.0 + 0.3 * sin(minf(k * 3.0, 1.0) * PI))
			continue
		n.scale = (f.base as Vector3) * (1.0 + k * f.grow)
		(n.material_override as StandardMaterial3D).albedo_color.a = 0.95 * (1.0 - k)
		if not f.flat:
			n.look_at(cam_pos, Vector3.UP)
			n.rotate_object_local(Vector3.RIGHT, PI / 2)
