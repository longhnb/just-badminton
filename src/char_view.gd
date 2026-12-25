extends Node3D
## Chibi athlete: big head, tiny body, floating mitten hands, thick outline.
## Everything is posed procedurally from the Athlete simulation (no baked clips), so the
## racket head can be placed exactly on the shuttle at the contact tick.
const T = preload("res://src/toon.gd")
const Athlete = preload("res://src/athlete.gd")
const Shots = preload("res://src/shots.gd")
const Rig = preload("res://src/rig.gd")
const Stroke = preload("res://src/stroke.gd")

const SHOULDER_L := Vector3(0.22, 0.93, 0.0)
const RACKET_LEN := 0.52
# Athlete.stride grows by distance * 2.4 and one stance is 1.0 of stride, so the body travels 1/2.4 m
# while a foot is on the floor. The planted foot goes back by exactly that: +HALF_STEP -> -HALF_STEP.
const HALF_STEP := 0.5 / 2.4
const GAIT_FULL_SPEED := 0.8   # below this the step shrinks to a neutral stance
# Footwork: a shoe on the floor is locked to its spot and heading; the only way to move it is to lift it.
const MAX_REACH := 0.3          # a shoe further than this from neutral has to step, whatever the stride says
const MAX_TWIST := 0.7          # same for the angle between its toe and the body
const REST_REACH := 0.06        # standing still, tidy up (one foot at a time) beyond these
const REST_TWIST := 0.35
const MIN_STEP := 0.05          # seconds in the air
const MAX_STEP := 0.14
const STEP_LIFT := 0.05         # a step taken at walking pace still clears the floor
const SWING_SPEED := 12.0       # m/s on top of body speed: how fast a landing spot may be re-aimed
const SHOE_SPEED := 22.0        # m/s, hard ceiling on a shoe in the air

class Foot:
	var spot := Vector3.ZERO    # the shoe, world x/z
	var face := 0.0             # its toe, world yaw
	var from := Vector3.ZERO    # where the current step started
	var from_face := 0.0
	var goal := Vector3.ZERO    # where it is going to land
	var t := 1.0                # progress of the step; 1 = on the floor
	var dur := 0.1
	var due := true             # has not stepped yet in this half of the stride

var yawn := Node3D.new()      # yaw only
var tilt := Node3D.new()      # lean / squash / dive pitch (pivot at hips)
var head := Node3D.new()
var legs: Array[MeshInstance3D] = []
var shoes: Array[MeshInstance3D] = []
var pads: Array[MeshInstance3D] = []
var socks: Array[MeshInstance3D] = []
var skin := Color("ffd2a8")
var hand_r: MeshInstance3D
var hand_l: MeshInstance3D
var racket := Node3D.new()
var shadow: MeshInstance3D
var yaw := 0.0
var racket_col := Color("ff5a3c")
var number := "07"
var bob := 0.0
var gait_dir := Vector3.FORWARD   # travel direction (world axes), kept while standing
var feet: Array[Foot] = [Foot.new(), Foot.new()]
var gait_from := Vector3(1e9, 0.0, 0.0)   # body position at the previous frame

func setup(look: Dictionary) -> void:
	skin = Color(look.skin)
	number = look.number
	racket_col = Color(look.racket)
	add_child(yawn)
	yawn.add_child(tilt)
	tilt.position = Vector3(0, 0.38, 0)
	var jersey := Color(look.jersey)
	var trim := Color(look.trim)
	var shorts := Color(look.shorts)
	# --- torso: wide flared "tube" jersey + short shorts
	T.blob(tilt, shorts, Vector3(0, -0.03, 0), Vector3(0.40, 0.22, 0.32), 2.4)
	T.blob(tilt, jersey, Vector3(0, 0.22, 0), Vector3(0.47, 0.46, 0.34), 2.3)
	T.blob(tilt, trim, Vector3(0, 0.38, -0.01), Vector3(0.36, 0.08, 0.30), 2.6)       # collar band
	for s in [-1, 1]:
		T.blob(tilt, trim, Vector3(s * 0.225, 0.2, 0.0), Vector3(0.045, 0.36, 0.2), 2.2, false)   # side panels
	for z in [-1, 1]:
		var lab := Label3D.new()
		lab.text = number
		lab.font_size = 64
		lab.pixel_size = 0.0034
		lab.outline_size = 0
		lab.modulate = trim
		lab.position = Vector3(0, 0.2, z * 0.172)
		lab.rotation.y = 0.0 if z > 0 else PI
		lab.double_sided = false
		tilt.add_child(lab)
	# --- head: big, wide, softly boxy, features small and LOW
	tilt.add_child(head)
	head.position = Vector3(0, 0.63, 0)
	T.blob(head, skin, Vector3.ZERO, Vector3(0.76, 0.60, 0.64), 2.7)
	for s in [-1, 1]:
		var ear := T.shard(head, skin, Vector3(s * 0.4, -0.02, 0.0), 0.06, 0.15)
		ear.rotation.z = -s * (PI / 2.0 + 0.25)
		T.blob(head, Color("1a1420"), Vector3(s * 0.135, -0.07, -0.318), Vector3(0.042, 0.066, 0.03), 2.0, false)      # eyes
		T.blob(head, Color.WHITE, Vector3(s * 0.135 + 0.01, -0.05, -0.331), Vector3(0.014, 0.02, 0.012), 2.0, false)  # eye glint
		var brow := T.blob(head, Color("3a2a22"), Vector3(s * 0.135, 0.02, -0.322), Vector3(0.08, 0.014, 0.02), 2.0, false)
		brow.rotation.z = s * 0.12
		T.blob(head, Color("f0907a"), Vector3(s * 0.235, -0.14, -0.285), Vector3(0.09, 0.05, 0.03), 2.0, false)       # blush
	T.blob(head, Color("c98a6a"), Vector3(0, -0.1, -0.328), Vector3(0.022, 0.022, 0.02), 2.0, false)                  # nose
	T.blob(head, Color("6a2e2a"), Vector3(-0.024, -0.165, -0.318), Vector3(0.05, 0.02, 0.02), 2.0, false).rotation.z = -0.35
	T.blob(head, Color("6a2e2a"), Vector3(0.024, -0.165, -0.318), Vector3(0.05, 0.02, 0.02), 2.0, false).rotation.z = 0.35
	_build_hair(look)
	# --- legs: thigh blob + shin, black knee pads, socks, big flat shoes
	for k in 2:
		legs.append(T.unit_cyl(yawn, skin))     # thigh
		legs.append(T.unit_cyl(yawn, skin))     # shin
		var pad := T.blob(yawn, Color(look.pad), Vector3.ZERO, Vector3(0.17, 0.15, 0.17), 2.4)
		pad.visible = look.pad_on
		pads.append(pad)
		socks.append(T.unit_cyl(yawn, Color(look.socks)))
		shoes.append(T.blob(yawn, Color(look.shoes), Vector3.ZERO, Vector3(0.2, 0.11, 0.34), 2.3))
	# --- floating mitten hands (no arms, like the original look)
	hand_r = T.blob(yawn, skin, Vector3.ZERO, Vector3(0.19, 0.17, 0.19), 2.2)
	hand_l = T.blob(yawn, skin, Vector3.ZERO, Vector3(0.19, 0.17, 0.19), 2.2)
	# --- racket (+Y toward the head)
	yawn.add_child(racket)
	T.cyl(racket, Color("2b2236"), Vector3(0, 0.14, 0), 0.026, 0.28, true)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.125
	tm.outer_radius = 0.172
	tm.rings = 28
	tm.ring_segments = 8
	rim.mesh = tm
	rim.material_override = T.mat(racket_col, true)
	rim.rotation.x = PI / 2
	rim.scale = Vector3(0.86, 1.0, 1.18)
	rim.position = Vector3(0, 0.41, 0)
	racket.add_child(rim)
	var strings := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.34)
	strings.mesh = q
	strings.material_override = T.unshaded(Color.WHITE, 0.42)
	strings.position = Vector3(0, 0.41, 0)
	racket.add_child(strings)
	var strings2 := strings.duplicate()
	strings2.rotation.y = PI / 2
	racket.add_child(strings2)
	shadow = T.soft_shadow(self)

func _build_hair(look: Dictionary) -> void:
	var hc := Color(look.hair)
	var dark := hc.darkened(0.18)
	var style: String = look.hair_style
	# cap over the skull and down the back (faceted low-poly dome)
	T.facet_dome(head, hc, Vector3(0, 0.1, 0.07), Vector3(0.86, 0.66, 0.78))
	T.blob(head, dark, Vector3(0, -0.17, 0.27), Vector3(0.6, 0.3, 0.2), 2.4)
	# fringe: pointed shards over the forehead
	var n := 6
	for i in n:
		var x := -0.28 + 0.56 * float(i) / (n - 1)
		var sh := T.shard(head, hc, Vector3(x, 0.17 - absf(x) * 0.12, -0.285), 0.085, 0.22)
		sh.rotation = Vector3(PI + 0.18, 0.0, -x * 1.1)
	# side locks
	for s in [-1, 1]:
		var lock := T.shard(head, dark, Vector3(s * 0.36, 0.0, -0.1), 0.09, 0.32)
		lock.rotation = Vector3(PI, 0.0, s * 0.12)
	if style == "spiky":
		for i in 5:
			var x := -0.3 + 0.15 * i
			var sp := T.shard(head, hc, Vector3(x, 0.4, -0.02 + 0.03 * (i % 2)), 0.1, 0.3)
			sp.rotation = Vector3(0.0, 0.0, -x * 1.3)
	elif style == "long":
		var back := T.blob(head, dark, Vector3(0, -0.12, 0.3), Vector3(0.62, 0.62, 0.22), 2.2)
		back.rotation.x = -0.1
	elif style == "bob":
		for s in [-1, 1]:
			T.blob(head, dark, Vector3(s * 0.34, -0.06, 0.1), Vector3(0.14, 0.36, 0.4), 2.2)

func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

## `at` is where to draw the player (between the last two ticks).
func update(a: Athlete, shuttle: Vector3, dt: float, at: Vector3 = a.pos) -> void:
	var s := a.side
	position = at
	var vh := Vector2(a.vel.x, a.vel.z)
	var sp := vh.length()
	# ---- dive save: `flat` is how much of the body is off its feet (0 standing, 1 stretched out)
	var diving: bool = a.steps.phase == "dive"
	var lying: bool = a.steps.phase == "down"
	var flown := float(Rig.DIVE_TICKS - a.steps.dive) * Athlete.DT
	var risen := 1.0 - float(a.steps.down) / Rig.DOWN_TICKS
	var flat := 0.0
	if diving:
		flat = _ease(flown / 0.12)
		position.y += maxf(0.0, 2.3 * flown - 7.5 * flown * flown)      # the leap is drawn only; the sim stays on the floor
	elif lying:
		flat = 1.0 - smoothstep(0.6, 1.0, risen)
	var runk := clampf(sp / 6.0, 0.0, 1.2) if a.grounded and not (diving or lying) else 0.0
	# ---- facing: toward the net, turning toward aim while hitting
	var fwd := Vector2(0, -s)
	var want := fwd
	if a.swing_charging or a.swinging:
		var to := Rig.to_local(Stroke.rally_target(a.aim, Stroke.depth_m(Stroke.RING_DEPTH)), s)
		var ad := Vector2(to.x - at.x, to.z - at.z)
		if ad.length() > 0.5:
			want = ad.normalized()
	elif sp > 1.2:
		want = (fwd * 1.0 + vh.normalized() * 0.9).normalized()
	var base := atan2(-fwd.x, -fwd.y)
	if diving or lying:
		want = a.steps.axis * s
	var target_yaw := atan2(-want.x, -want.y)
	var off := wrapf(target_yaw - base, -PI, PI)
	if not (diving or lying):
		off = clampf(off, -1.05, 1.05)
	yaw = lerp_angle(yaw, base + off, 1.0 - exp(-16.0 * dt))
	yawn.rotation.y = yaw

	# ---- body
	bob += dt * 1.0
	var crouch := 0.0
	if a.swing_charging:
		crouch = 0.03 + 0.03 * a.swing_charge
	crouch += a.land_squash * 0.1 + (sin(PI * clampf(a.split / 0.16, 0.0, 1.0)) * 0.06)
	var step_bob := absf(sin(a.stride * PI)) * 0.045 * runk
	var idle := sin(bob * 3.0) * 0.008
	var sq := 1.0 - crouch * 1.1 + (0.07 if (not a.grounded and a.vel.y > 0.5) else 0.0)
	tilt.scale = Vector3(1.0 + (1.0 - sq) * 0.55, sq, 1.0 + (1.0 - sq) * 0.55)
	tilt.position = Vector3(0, 0.38 - crouch * 0.6 + step_body_y(step_bob, idle), 0)
	var lean_x := -0.14 * runk
	var roll := 0.0
	if sp > 0.5 and not (diving or lying):
		var local_v := Vector3(vh.x, 0, vh.y).rotated(Vector3.UP, -yaw)
		lean_x = local_v.z * 0.028
		roll = -local_v.x * 0.025
	if diving or lying:
		lean_x = -1.45 * flat
	tilt.rotation = Vector3(lean_x, 0.0, roll)
	var wob := 0.0
	if a.swinging:
		wob = sin(clampf(a.swing_t / Athlete.SWING_TOTAL, 0, 1) * PI) * 0.25
	tilt.rotation.y = -wob * (-1.0 if a.last_stroke == "back" and a.swinging else 1.0) * 0.6 * (a.swing_power * 0.7 + 0.3)

	# ---- legs / feet (local space of yawn): thigh blob -> knee -> shin -> big flat shoe
	if sp > 0.05:
		gait_dir = Vector3(vh.x, 0.0, vh.y).normalized()
	var body := Vector3(at.x, 0.0, at.z)
	var flat_vel := Vector3(a.vel.x, 0.0, a.vel.z)
	var held := a.grounded and not (diving or lying)
	var warped := body.distance_to(gait_from) > 0.5   # put somewhere else (new point): no footstep to keep
	gait_from = body
	var moving := sp > 0.5      # Athlete.stride stops growing below this
	var lead := gait_dir * HALF_STEP * clampf(sp / GAIT_FULL_SPEED, 0.0, 1.0) if moving else Vector3.ZERO
	var spread := 1.0 if crouch > 0.04 else 0.0
	var drawn: Array[Vector3] = []
	for k in 2:
		var side_k := -1.0 + 2.0 * k
		var ph := a.stride * PI + (0.0 if k == 0 else PI)
		var cyc := fposmod(ph, TAU)
		var f := feet[k]
		if cyc >= PI:
			f.due = true
		# neutral shoe: under the hip, a little wider in a crouch
		var stand := Vector3(side_k * (0.15 + 0.05 * spread), 0.065, -0.07 + side_k * 0.03 * spread)
		var neutral := Vector3(stand.x, 0.0, stand.z).rotated(Vector3.UP, yaw)
		var face := yaw + side_k * 0.1
		var lift := 0.0
		if warped:
			f.t = 1.0
			f.spot = body + neutral
			f.face = face
		elif held:
			if f.t >= 1.0:
				var away := (f.spot - body - neutral).length()
				var twist := absf(angle_difference(f.face, face))
				var in_stride := moving and cyc < PI and f.due
				var stretched := away > MAX_REACH or twist > MAX_TWIST
				var untidy := not moving and feet[1 - k].t >= 1.0 and (away > REST_REACH or twist > REST_TWIST)
				if in_stride or stretched or untidy:
					f.t = 0.0
					f.from = f.spot
					f.from_face = f.face
					f.goal = f.spot
					# one stance is 2 * HALF_STEP of travel; in stride, land when this half of the stride ends
					f.dur = clampf(2.0 * HALF_STEP / maxf(sp, 0.1), MIN_STEP, MAX_STEP)
					if in_stride:
						f.dur = maxf(MIN_STEP, f.dur * (1.0 - cyc / PI))
					if cyc < PI:
						f.due = false
			if f.t < 1.0:
				f.t += dt / f.dur
				if f.t > 0.999:   # float error must not leave a shoe on the floor with its step unfinished
					f.t = 1.0
				var land := body + flat_vel * (1.0 - f.t) * f.dur + neutral + lead
				f.goal = f.goal.move_toward(land, (SWING_SPEED + sp) * dt)
				var e := smoothstep(0.0, 1.0, f.t)
				f.spot = f.spot.move_toward(f.from.lerp(f.goal, e), SHOE_SPEED * dt)
				f.face = lerp_angle(f.from_face, face, e)
				lift = sin(f.t * PI) * maxf(STEP_LIFT, 0.16 * runk)
		var shoe := (f.spot - body).rotated(Vector3.UP, -yaw) + Vector3(0, 0.065 + lift, 0)
		var toe := angle_difference(yaw, f.face)
		if not held:
			var pose := stand
			if diving or lying:       # legs trail behind the body, then come back under it
				pose = stand.lerp(Vector3(side_k * 0.14, 0.3, 0.51), flat)
			elif not a.grounded:
				pose = Vector3(side_k * 0.14, 0.2 + (0.1 if k == 0 else 0.0), -0.16 if k == 0 else 0.06)
			# remember where the pose leaves the shoe, so that it lands there
			shoe = pose
			toe = side_k * 0.1
			f.t = 1.0
			f.spot = body + Vector3(pose.x, 0.0, pose.z).rotated(Vector3.UP, yaw)
			f.face = face
		drawn.append(shoe)
		shoes[k].rotation.y = toe
	for k in 2:
		var side_k := -1.0 + 2.0 * k
		var foot := drawn[k] + Vector3(0, 0, 0.04)   # the ankle sits behind the middle of the shoe
		var hp := Vector3(side_k * 0.12, 0.36 - crouch * 0.6 + step_bob * 0.3, 0.0)
		if diving or lying:
			hp = hp.lerp(tilt.transform * Vector3(side_k * 0.12, 0.05, 0.05), flat)
		var ankle := foot + Vector3(0, 0.07, 0)
		var knee := hp.lerp(ankle, 0.5) + Vector3(0, 0, -0.07 - crouch * 0.5)
		T.link(legs[k * 2], hp, knee, 0.092)
		T.link(legs[k * 2 + 1], knee, ankle, 0.062)
		pads[k].position = knee
		T.link(socks[k], ankle + Vector3(0, 0.07, 0), ankle - Vector3(0, 0.02, 0), 0.078)
		shoes[k].position = drawn[k]

	# ---- arms: floating mittens
	# stroke: forehand / backhand / around-the-head, from where the shuttle is (or was struck)
	var stroke: String = a.last_stroke if (a.swinging and a.swing_hit) else Shots.stroke_of(shuttle - at, s)
	var sh_r := tilt.transform * SHOULDER_L
	var sh_l := tilt.transform * Vector3(-SHOULDER_L.x, SHOULDER_L.y, 0)
	var ready_dir := Vector3(0.35, 1.0, -0.38).normalized()
	var racket_dir := ready_dir
	var hand_pos := sh_r + Vector3(0.14, -0.28, -0.26)
	var lhand := sh_l + Vector3(-0.1, -0.3, -0.3)
	var run_swing := sin(a.stride * PI) * 0.12 * runk
	hand_pos.z += run_swing
	lhand.z -= run_swing
	hand_pos.y += idle * 2.0
	lhand.y += idle * 2.0
	if not a.grounded and not a.swinging:
		hand_pos += Vector3(0.1, 0.35, -0.15)
		lhand += Vector3(-0.1, 0.4, -0.2)
		racket_dir = Vector3(0.3, 1.0, -0.2).normalized()
	if a.swing_charging:
		var c := a.swing_charge
		# cock the racket back behind the head; free hand points at the shuttle
		var cock := sh_r + _cock_offset(stroke)
		hand_pos = hand_pos.lerp(cock, 0.35 + 0.65 * c)
		racket_dir = ready_dir.lerp(_cock_dir(stroke), 0.4 + 0.6 * c).normalized()
		var tgt_l := yawn.to_local(shuttle)
		lhand = sh_l + (tgt_l - sh_l).normalized() * 0.42
	if a.swinging:
		var local_target := yawn.to_local(a.contact_pos) if a.swing_hit else sh_r + Vector3(0.18, 0.55, -0.85)
		if not a.swing_hit and a.swing_t < Athlete.SWING_WINDOW:
			var ls := yawn.to_local(shuttle)
			if ls.distance_to(sh_r) < 1.4:
				local_target = ls
		var cock_head := sh_r + _cock_offset(stroke) + _cock_dir(stroke) * RACKET_LEN
		var finish := sh_r + _finish_offset(stroke)
		var head_pos := local_target
		var t := a.swing_t
		if t < Athlete.SWING_FWD:
			head_pos = cock_head.lerp(local_target, _ease(t / Athlete.SWING_FWD))
		else:
			var strength := 1.0
			if a.last_kind in ["net", "drop", "serve_short"]:
				strength = 0.3
			head_pos = local_target.lerp(finish, _ease((t - Athlete.SWING_FWD) / (Athlete.SWING_TOTAL - Athlete.SWING_FWD)) * strength)
		var dir := (head_pos - sh_r)
		var dl := maxf(dir.length(), 0.01)
		dir /= dl
		var hand_d := clampf(dl - RACKET_LEN, 0.12, 0.8)
		hand_pos = sh_r + dir * hand_d
		racket_dir = (head_pos - hand_pos).normalized()
		lhand = sh_l + Vector3(-0.1, -0.05, -0.35) * (1.0 - clampf(t / 0.2, 0, 1)) + Vector3(-0.2, -0.15, 0.2) * clampf(t / 0.2, 0, 1)
	if diving or lying:       # both arms reach out past the head
		if not a.swinging:
			hand_pos = hand_pos.lerp(tilt.transform * Vector3(0.18, 0.65, 0.0) + Vector3(0, 0, -0.35), flat)
			racket_dir = racket_dir.lerp(Vector3(0.2, 0.1, -1.0).normalized(), flat).normalized()
		lhand = lhand.lerp(tilt.transform * Vector3(-0.2, 0.75, 0.0) + Vector3(0, 0, -0.4), flat)
	hand_r.position = hand_pos
	hand_l.position = lhand
	var yv := racket_dir
	var xv := yv.cross(Vector3.BACK)
	if xv.length_squared() < 0.01:
		xv = yv.cross(Vector3.RIGHT)
	xv = xv.normalized()
	racket.transform = Transform3D(Basis(xv, yv, xv.cross(yv)), hand_pos - yv * 0.04)
	# shadow
	var sh_scale := 1.0 - clampf(at.y * 0.25, 0.0, 0.5)
	shadow.global_position = Vector3(at.x, 0.012, at.z)
	shadow.scale = Vector3(1.25, 1.0, 0.95) * sh_scale
	shadow.rotation.y = 0.0
	if diving or lying:
		shadow.rotation.y = lerp_angle(0.0, yawn.rotation.y, flat)
		shadow.scale = shadow.scale.lerp(Vector3(1.0, 1.0, 1.9), flat)

## Racket cock-back pose per stroke, in body space (forward is -z, +x is the racket side).
static func _cock_offset(stroke: String) -> Vector3:
	match stroke:
		"back": return Vector3(-0.28, 0.02, -0.12)     # across the chest
		"head": return Vector3(-0.3, 0.46, 0.08)       # over the far shoulder
	return Vector3(0.1, 0.34, 0.22)

static func _cock_dir(stroke: String) -> Vector3:
	match stroke:
		"back": return Vector3(-0.75, 0.15, 0.45).normalized()
		"head": return Vector3(-0.45, 0.75, 0.5).normalized()
	return Vector3(0.2, 0.2, 1.0).normalized()

static func _finish_offset(stroke: String) -> Vector3:
	match stroke:
		"back": return Vector3(-0.78, 0.12, -0.62)     # follow-through stays on the backhand side
		"head": return Vector3(0.45, -0.3, -0.5)
	return Vector3(-0.55, -0.15, -0.55)

func step_body_y(step_bob: float, idle: float) -> float:
	return step_bob + idle

## Floating name tag above the head (JV shows "name + badge" over every player).
func set_tag(text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/Nunito.ttf")
	l.font_size = 56
	l.pixel_size = 0.0042
	l.modulate = col
	l.outline_size = 18
	l.outline_modulate = Color("14151c")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 1.72, 0)
	add_child(l)
