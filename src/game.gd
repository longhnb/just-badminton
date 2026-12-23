extends Node3D
## Scene root. Owns the match, turns input into a Command, steps the simulation at the physics
## rate and wires the view modules together. Rules live in match_sim.gd, looks in the *_view /
## hud / arena modules, so this file is orchestration only.
const Match = preload("res://src/match_sim.gd")
const AI = preload("res://src/ai.gd")
const Command = preload("res://src/command.gd")
const Athlete = preload("res://src/athlete.gd")
const CharView = preload("res://src/char_view.gd")
const Arena = preload("res://src/arena.gd")
const Sfx = preload("res://src/sfx.gd")
const Hud = preload("res://src/hud.gd")
const CameraRig = preload("res://src/camera_rig.gd")
const Fx = preload("res://src/fx.gd")
const ShuttleView = preload("res://src/shuttle_view.gd")
const CourtMarkers = preload("res://src/court_markers.gd")
const Settings = preload("res://src/settings.gd")
const Telemetry = preload("res://src/v2/telemetry.gd")
const InputMap2 = preload("res://src/v2/input_map.gd")
const InputEcho = preload("res://src/v2/input_echo.gd")
const Outcome = preload("res://src/v2/outcome.gd")
const ResetLog = preload("res://src/reset_log.gd")

enum State { MENU, PLAY, PAUSE }

const SLOWMO_SCALE := 0.32
const SLOWMO_SECONDS := 1.05
const R_CONFIRM_MS := 2000      # mid-match a restart takes R twice within this time
const QUIPS_WIN := ["nice one", "ugh", "wow ok", "good shot"]
const QUIPS_LOSE := ["gg ez", "too easy", "nice try", "lol"]

var state: int = State.MENU
var m: Match
var reset_log := ResetLog.new()
var match_seq := 0
var seen_match: Match          # watchdog: the Match / score every logged path left behind
var seen_score: Array = [0, 0]
var seen_phase := ""
var hud_was_wrong := false
var r_armed_ms := 0             # time of the first R of a restart, 0 = none
var ai: AI
var demo_ai: AI
var cmd := Command.new()
var level := "medium"
var points := 11
var venue := "gym"

var cam := CameraRig.new()
var hud := Hud.new()
var fx := Fx.new()
var shuttle_view := ShuttleView.new()
var markers := CourtMarkers.new()
var chars: Array = []
var arena_node: Node3D
var world_env: Environment
var sfx := {}
var voices: Array[AudioStreamPlayer] = []
var voice_i := 0

var mouse_pos := Vector2(640, 220)
var sprint_latch := false
# gameplay_v2 feature flag. Off by default. On: `--v2` on the command line, GAMEPLAY_V2=1 in the environment,
# or `?v2=1` in the web URL. Off again: `--v1`, unset it, or drop the query. Nothing is persisted.
var v2 := false
var aim_ready := false
var mouse_dirty := false
# v2 key-light overlay (local observer, bottom left). `H` hides / shows it, `--nokeys` / `?keys=0` start hidden.
# Practice: `T`, `--practice`, `?practice=1` or PRACTICE=1 show the sim's confirmed result under the keys.
var show_keys := true
var practice := false
var binder: InputMap2
var echo: Control
var demo_echo: PackedStringArray = []
var demo_result := ""
var last_w := -9.0
var tab_held := false
var dust_t := 0.0
var phase_prev := -1
var slow_left := 0.0
var spot_world := Vector3.ZERO

# dev harness: --demo --level= --points= --venue= --pose=dive|bam|charge --cam=x,y,z,lx,ly,lz,fov --shots=t1,t2 --out=dir
var demo := false
var demo_fx := false     # --fx: keep slow-mo in demo runs
var demo_tab := false    # --tab: show the stats board
var shots: Array = []
var out_dir := ""
var demo_frame := 0
var pose := ""
var pose_cmd := Command.new()
var probe := {"frames": 0, "off": 0, "worst_run": 0, "run": 0}

func _ready() -> void:
	var prefs := Settings.load_prefs()
	level = prefs.level
	points = prefs.points
	venue = prefs.venue
	v2 = OS.get_environment("GAMEPLAY_V2") == "1"
	practice = OS.get_environment("PRACTICE") == "1"
	if OS.has_feature("web"):
		v2 = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('v2')")) == "1"
		practice = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('practice')")) == "1"
		show_keys = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('keys')")) != "0"
	for a in OS.get_cmdline_user_args():
		if a == "--v2":
			v2 = true
		elif a == "--v1":
			v2 = false
		elif a == "--practice":
			practice = true
		elif a == "--nokeys":
			show_keys = false
		elif a.begins_with("--echo="):
			demo_echo = a.substr(7).split(",")
		elif a.begins_with("--echo-result="):
			demo_result = a.substr(14)
		elif a == "--demo":
			demo = true
		elif a == "--fx":
			demo_fx = true
		elif a == "--tab":
			demo_tab = true
		elif a.begins_with("--shots="):
			for s in a.substr(8).split(","):
				shots.append(float(s))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--cam="):
			for s in a.substr(6).split(","):
				cam.override.append(float(s))
		elif a.begins_with("--pose="):
			pose = a.substr(7)
		elif a.begins_with("--venue="):
			venue = a.substr(8)
		elif a.begins_with("--level="):
			level = a.substr(8)
		elif a.begins_with("--points="):
			points = int(a.substr(9))
	Hud.v2 = v2
	_build_world()
	add_child(hud)
	_build_echo()
	hud.play_pressed.connect(start_play.bind("play_button"))
	hud.menu_pressed.connect(show_menu.bind("menu_button"))
	hud.level_selected.connect(func(l: String): level = l; _save_prefs())
	hud.points_selected.connect(func(p: int): points = p; _save_prefs())
	hud.venue_selected.connect(func(v: String): set_venue(v); _save_prefs())
	hud.setup(level, points, venue)
	sfx = Sfx.build()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		voices.append(p)
	new_match("ready")
	if demo:
		start_play("ready_demo")
	else:
		show_menu("ready_menu")

func _exit_tree() -> void:
	reset_log.write("scene_exit", _log_info(_snapshot()))
	Engine.time_scale = 1.0
	_dump_log()

## gameplay_v2 telemetry: one CSV row per resolved press, local file only (nothing is sent anywhere).
func _dump_log() -> void:
	if v2 and m != null and not m.log_rows.is_empty() and not demo:
		Telemetry.write("user://gameplay_v2_log.csv", m.log_rows)

func _build_echo() -> void:
	if not v2:
		return
	echo = InputEcho.new()
	echo.listen_directly = false
	echo.show_modifier = true
	echo.show_result = practice
	hud.add_child(echo)
	echo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	echo.set_active(false)

## Lights are on only while the match is being played (not in menu / pause / end screen).
func _sync_echo() -> void:
	if echo == null:
		return
	var want := show_keys and state == State.PLAY and (not demo or not demo_echo.is_empty())
	if want == echo.is_enabled():
		return
	echo.set_active(want)
	hud.set_keys_visible(want)
	if want:
		for l: Array in binder.resync():
			echo.observe(l[0], l[1], l[2])
		for k in demo_echo:
			echo.observe(k, true)
		if demo_result != "":
			echo.now_ms = 1                 # capture harness only: freeze the overlay clock so the text stays on screen
			echo.show_result = true
			echo.show_outcome(demo_result)

func _on_v2_outcome(player: int, code: String, info: Dictionary) -> void:
	if echo == null or not practice or player != 0 or not m.is_human[0]:
		return
	var label := ""
	match code:
		"hit":
			label = Outcome.hit_label(info)
		"miss":
			label = Outcome.miss_label(info.get("reason", ""))
		"no_press":
			label = "Không bấm"
	if label != "":
		echo.show_outcome(label)

func _save_prefs() -> void:
	if not demo:
		Settings.save_prefs(level, points, venue)

# ------------------------------------------------------------------ world
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.fog_enabled = true
	env.fog_sky_affect = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3ec")
	env.ambient_light_energy = 0.84
	cam.environment = env
	world_env = env
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 24, 0)
	sun.light_energy = 0.40
	add_child(sun)
	arena_node = Arena.new()
	add_child(arena_node)
	arena_node.build(venue)
	_apply_venue_env()
	chars = [CharView.new(), CharView.new()]
	add_child(chars[0])
	chars[0].setup({"skin": "f2c9a0", "hair": "8a4a22", "hair_style": "short", "jersey": "5cc8f2", "trim": "151a24", "shorts": "15171d",
		"shoes": "ffffff", "socks": "15171d", "pad": "15171d", "pad_on": true, "number": "12", "racket": "ff5a3c"})
	chars[0].set_tag("you", Color("37e271"))
	add_child(chars[1])
	chars[1].setup({"skin": "e2b07c", "hair": "e3b04a", "hair_style": "spiky", "jersey": "f4b734", "trim": "1b1b24", "shorts": "6f8fc9",
		"shoes": "8fa860", "socks": "8a2f9a", "pad": "15171d", "pad_on": false, "number": "18", "racket": "2e5fd8"})
	chars[1].set_tag("cpu", Color("ef2bb5"))
	add_child(shuttle_view)
	add_child(markers)
	add_child(fx)

func _apply_venue_env() -> void:
	if venue == "arena":
		world_env.background_color = Color("0d0f14")
		world_env.fog_light_color = Color("14171d")
		world_env.fog_density = 0.0008
	else:
		world_env.background_color = Color("c9d0d0")
		world_env.fog_light_color = Color("dfe3df")
		world_env.fog_density = 0.0045

func set_venue(v: String) -> void:
	venue = v
	var old := arena_node
	arena_node = Arena.new()
	add_child(arena_node)
	arena_node.build(v)
	old.queue_free()
	_apply_venue_env()
	hud.select_venue(v)

func new_match(reason := "direct", next_state := -1) -> void:
	var before := _snapshot()
	m = Match.new(points, 0, v2)
	match_seq += 1
	m.match_id = match_seq
	r_armed_ms = 0
	_watch_sync()
	reset_log.write(reason, _log_info(before, next_state))
	aim_ready = false
	ai = AI.new(1, level, randi() % 1000)
	demo_ai = AI.new(0, "hard", 11)
	cmd = Command.new()
	binder = InputMap2.new(cmd)
	m.is_human = [not demo, false]
	m.v2_outcome.connect(_on_v2_outcome)
	if echo != null:
		echo.clear_state()
	m.hit.connect(_on_hit)
	m.scored.connect(_on_scored)
	m.tossed.connect(func(_i): play("toss", 1.0, -6.0))
	m.landed.connect(_on_landed)
	m.net_touched.connect(func(_at): play("net"); cam.kick(0.05))
	m.finished.connect(_on_finished)
	shuttle_view.clear_trail()
	cam.snap_to(m)
	phase_prev = -1
	_end_slowmo()

# ------------------------------------------------------------------ reset diagnostics
func _state_name(s := -1) -> String:
	var name: String = State.keys()[state if s < 0 else s]
	return name if m == null else "%s/%s" % [name, Match.Phase.keys()[m.phase]]

## What an entry reports as "previous": taken before the change, or left over from the last tick.
func _snapshot() -> Dictionary:
	if m == null:
		return {"score": null, "state": _state_name(), "phase": null, "instance": null}
	return {"score": m.score.duplicate(), "state": _state_name(), "phase": Match.Phase.keys()[m.phase], "instance": str(m.get_instance_id())}

func _log_info(before: Dictionary, next_state := -1) -> Dictionary:
	# instance ids are strings: they do not survive a round trip through JSON numbers
	return {"match_id": m.match_id, "previous_score": before.score, "new_score": m.score.duplicate(),
		"previous_match_state": before.state, "new_match_state": _state_name(next_state),
		"previous_phase": before.phase, "new_phase": Match.Phase.keys()[m.phase],
		"previous_match_instance_id": before.instance, "match_instance_id": str(m.get_instance_id()),
		"scene_instance_id": str(get_instance_id()),
		"gameplay_version": "v2" if v2 else "v1",
		"active_scene": get_tree().current_scene.scene_file_path if get_tree().current_scene != null else scene_file_path}

func _watch_sync() -> void:
	seen_match = m
	seen_score = m.score.duplicate()
	seen_phase = Match.Phase.keys()[m.phase]

## Catches a reset that did not come through new_match().
func _watch_score() -> void:
	var last := {"score": seen_score, "state": _state_name(), "phase": seen_phase, "instance": str(seen_match.get_instance_id())}
	if m != seen_match:
		reset_log.write("untracked_new_match", _log_info(last))
	elif m.score[0] < seen_score[0] or m.score[1] < seen_score[1]:
		reset_log.write("score_decreased_in_place", _log_info(last))
	_watch_sync()

# ------------------------------------------------------------------ flow
func show_menu(reason := "api") -> void:
	new_match(reason, State.MENU)
	state = State.MENU
	hud.clear_chat()
	hud.set_mode(Hud.Mode.MENU)

func start_play(reason := "api") -> void:
	new_match(reason, State.PLAY)
	state = State.PLAY
	hud.clear_chat()
	hud.set_mode(Hud.Mode.PLAY)
	hud.chat("cpu", "good luck!", Color("ff8fd6"))

func _pause() -> void:
	state = State.PAUSE
	hud.set_mode(Hud.Mode.PAUSE)
	if v2:
		# a command still waiting for its contact must not wake up after the pause
		cmd.clear_pulses()
		m.v2_cancel_pending(0, "pause")
		_dump_log()

# ------------------------------------------------------------------ audio + events
func play(name: String, pitch := 1.0, vol := 0.0) -> void:
	var p := voices[voice_i]
	voice_i = (voice_i + 1) % voices.size()
	p.stream = sfx[name]
	p.pitch_scale = pitch
	p.volume_db = vol
	p.play()

func _on_hit(i: int, kind: String, _speed: float, q: float, at: Vector3) -> void:
	match kind:
		"smash", "slice":
			play("smash", 0.9 + 0.2 * q)
			cam.kick(0.18 * q, 7.0 * q)
		"kill", "half_smash":
			play("hit", 1.2)
			cam.kick(0.06)
		"drive", "push":
			play("hit", 1.15)
			cam.kick(0.05)
		"clear", "lift", "serve_long":
			play("hit", 0.95 + 0.2 * q)
		_:
			play("hit_soft", 0.9 + 0.2 * q, -3.0)
	fx.burst(at, Color.WHITE if q < 0.85 else Color("7fe8ff"), 0.5 + 0.5 * q)
	if kind == "smash" and q > 0.8:
		fx.label(at + Vector3(0, 0.5, 0), "SMASH!", Color("ffec5c"))
	elif i == 0 and q > 0.93 and m.rally > 0:
		fx.label(at + Vector3(0, 0.5, 0), "NICE!", Color("7fe8ff"))
	elif i == 0 and m.rally > 0 and kind not in ["serve_short", "serve_long"]:
		fx.label(at + Vector3(0, 0.5, 0), m.ath[0].last_label, Color.WHITE if q > 0.6 else Color("ffb4a8"))
	if m.rally in [8, 14, 20] and i == 1:
		hud.chat("cpu", "what a rally!", Color("ff8fd6"))

func _on_scored(w: int, reason: String) -> void:
	hud.call_out(_call_text(reason) + "!", Color("ff2fb4") if w == 0 else Color("7a5cff"))
	hud.show_points(m.score[0], m.score[1], w)
	play("point" if w == 0 else "lose")
	if randf() < 0.45:
		hud.chat("cpu", (QUIPS_WIN if w == 0 else QUIPS_LOSE).pick_random(), Color("ff8fd6"))
	var decisive: bool = m.score[w] >= m.target_score - 1 and m.score[w] - m.score[1 - w] >= 1
	if (not demo or demo_fx) and (decisive or m.rally >= 12 or (w == 0 and m.last_hitter == 0 and m.ath[0].last_kind == "smash")):
		_begin_slowmo(m.shuttle)

## Point reasons -> short JV-style call-outs.
static func _call_text(reason: String) -> String:
	match reason:
		"IN":
			return "point"
		"SERVICE IN":
			return "ace"
	return reason.to_lower()

func _on_landed(at: Vector3, _inside: bool) -> void:
	play("floor", 1.0, -4.0)
	fx.burst(Vector3(at.x, 0.03, at.z), Color.WHITE, 0.4, true)

func _on_finished(w: int) -> void:
	state = State.PAUSE
	_end_slowmo()
	_dump_log()
	hud.show_end(w, m)
	hud.chat("cpu", "gg" if w == 0 else "gg ez", Color("ff8fd6"))

## Called once per serve: pressure call-outs like JV's "break point!".
func _announce_pressure() -> void:
	var t: int = m.target_score
	var s0: int = m.score[0]
	var s1: int = m.score[1]
	if s0 + s1 == 0:
		return
	if s0 >= t - 1 and s1 >= t - 1 and s0 == s1:
		hud.call_out("deuce!", Color("ffd23f"), 1.4)
	elif maxi(s0, s1) >= t - 1 and absi(s0 - s1) >= 1:
		hud.call_out("game point!" if s0 > s1 else "careful!", Color("ffd23f") if s0 > s1 else Color("ff6b6b"), 1.4)

# ------------------------------------------------------------------ slow motion
func _begin_slowmo(at: Vector3) -> void:
	spot_world = at
	slow_left = SLOWMO_SECONDS
	Engine.time_scale = SLOWMO_SCALE

func _end_slowmo() -> void:
	slow_left = 0.0
	Engine.time_scale = 1.0
	hud.set_spot(Vector2(0.5, 0.5), 0.0)

func _update_slowmo(real_dt: float) -> void:
	if slow_left <= 0.0:
		return
	slow_left -= real_dt
	if slow_left <= 0.0:
		_end_slowmo()
		return
	var k := clampf(slow_left / SLOWMO_SECONDS, 0.0, 1.0)
	var amount := minf(smoothstep(0.0, 0.12, 1.0 - k), smoothstep(0.0, 0.2, k))
	var uv := cam.unproject_position(spot_world) / Hud.VIEW
	hud.set_spot(uv, clampf(amount, 0.0, 1.0))
	Engine.time_scale = lerpf(1.0, SLOWMO_SCALE, smoothstep(0.0, 0.25, k))

# ------------------------------------------------------------------ input
func _input(e: InputEvent) -> void:
	reset_log.record(e)
	if e is InputEventMouseMotion:
		mouse_pos = e.position
		mouse_dirty = true
	# a release counts on every screen: the sprint latch must not outlive the key that set it
	if e is InputEventKey and not e.pressed and (e.keycode == KEY_W or e.keycode == KEY_UP):
		sprint_latch = false
	if state == State.MENU:
		return
	if e is InputEventKey and e.keycode == KEY_TAB and not e.echo:
		tab_held = e.pressed
		hud.set_tab(tab_held, m)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_P or e.keycode == KEY_ESCAPE:
			if state == State.PLAY:
				_pause()
			elif state == State.PAUSE and hud.mode == Hud.Mode.PAUSE:
				state = State.PLAY
				hud.set_mode(Hud.Mode.PLAY)
		if e.keycode == KEY_R:
			_press_restart()
			return
		if v2 and e.keycode == KEY_H:
			show_keys = not show_keys
		if v2 and e.keycode == KEY_T and echo != null:
			practice = not practice
			echo.show_result = practice
			hud.call_out("PRACTICE ON" if practice else "PRACTICE OFF", Color("1fae7a"), 1.0)
	if state != State.PLAY:
		return
	if v2:
		_input_v2(e)
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				cmd.swing_press = true
			else:
				cmd.swing_release = true
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			cmd.dive = true
	if e is InputEventKey and not e.echo:
		if e.keycode == KEY_SPACE:
			if e.pressed:
				cmd.jump_press = true
			else:
				cmd.jump_release = true
		elif (e.keycode == KEY_Q or e.keycode == KEY_E) and e.pressed:
			cmd.dive = true
		elif (e.keycode == KEY_W or e.keycode == KEY_UP) and e.pressed:
			var now := Time.get_ticks_msec() / 1000.0
			if now - last_w < 0.26:
				sprint_latch = true
			last_w = now

## One stray R must not throw a running match away; once it is over there is nothing left to lose.
func _press_restart() -> void:
	var now := Time.get_ticks_msec()
	var confirmed := r_armed_ms > 0 and now - r_armed_ms <= R_CONFIRM_MS
	if confirmed or m.phase == Match.Phase.OVER:
		if confirmed:
			hud.clear_call()
		start_play("key_R")
		return
	r_armed_ms = now
	hud.call_out("R AGAIN TO RESTART", Color("ffd23f"), R_CONFIRM_MS / 1000.0)
	reset_log.write("key_R_unconfirmed", _log_info(_snapshot()))

## gameplay_v2: every action is ONE pulse on the press edge. Releases and key repeat do nothing.
## The Command and the key lights come from the same adapter call, so they cannot disagree.
func _input_v2(e: InputEvent) -> void:
	var lights := binder.feed(e)
	if echo != null:
		for l: Array in lights:
			echo.observe(l[0], l[1], l[2])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_log.note("focus_out")
		cmd.clear_pulses()
		if binder != null:
			binder.q_held = false
		cmd.swing_down = false
		cmd.jump_down = false
		sprint_latch = false
		if state == State.PLAY and not demo:
			_pause()

func _poll_keys() -> void:
	var mv := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	cmd.key = mv
	cmd.move = mv.limit_length(1.0)
	cmd.sprint = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL) or sprint_latch
	cmd.swing_down = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	cmd.jump_down = Input.is_key_pressed(KEY_SPACE)
	if cmd.dive:
		var d := mv
		if d.length() < 0.1:
			d = Vector2(m.shuttle.x - m.ath[0].pos.x, m.shuttle.z - m.ath[0].pos.z)
		cmd.dive_dir = d

## Dev harness: scripted human inputs so poses can be captured deterministically.
func _pose_commands() -> Command:
	var c := pose_cmd
	c.clear_pulses()
	var a: Athlete = m.ath[0]
	c.aim = Vector3(1.5, 0, -4.5)
	var t := m.time
	if pose == "dive":
		c.move = Vector2(1, 0)
		c.dive_dir = Vector2(1, 0)
		c.dive = t > 1.0 and t < 1.01
	elif pose == "bam":
		c.move = Vector2.ZERO
		if t > 1.0 and not a.jump_charging and a.grounded and t < 1.1:
			c.jump_press = true
		c.jump_down = a.jump_charging and not a.bam_window() or (t > 1.0 and t < 1.1)
		if a.bam_window():
			c.jump_down = false
			c.jump_release = true
	elif pose == "charge":
		c.move = Vector2.ZERO
		c.swing_down = t > 1.2
		c.swing_press = t > 1.2 and t < 1.21
	return c

func aim_from_mouse() -> Vector3:
	var o := cam.project_ray_origin(mouse_pos)
	var d := cam.project_ray_normal(mouse_pos)
	var p: Vector3
	if d.y < -0.004:
		p = o - d * (o.y / d.y)
	else:
		p = o + Vector3(d.x, 0, d.z).normalized() * 60.0
	if Vector2(p.x - o.x, p.z - o.z).length() > 60.0:
		p = o + Vector3(d.x, 0, d.z).normalized() * 60.0
	p.y = 0.0
	p.x = clampf(p.x, -8.0, 8.0)
	p.z = clampf(p.z, -16.0, 13.0)
	return p

# ------------------------------------------------------------------ loop
func _physics_process(_dt: float) -> void:
	_watch_score()
	if state != State.PLAY:
		return
	var c0: Command = cmd
	if demo and pose != "":
		c0 = _pose_commands()
	elif demo:
		c0 = demo_ai.think(m)
	else:
		_poll_keys()
		if not v2 or mouse_dirty or not aim_ready:
			# v2: the aim only follows the POINTER; a moving camera never drags the target with it
			cmd.aim = aim_from_mouse()
			mouse_dirty = false
			aim_ready = true
	var c1: Command = ai.think(m)
	var before: bool = m.ath[0].grounded
	m.tick(c0, c1)
	if not demo:
		cmd.clear_pulses()
	var a0: Athlete = m.ath[0]
	if before and not a0.grounded:
		play("bam" if a0.bam else "jump", 1.0, -4.0)
		if a0.bam:
			fx.label(a0.pos + Vector3(0, 2.0, 0), "BAM!", Color.WHITE)
			cam.kick(0.12)
	elif not before and a0.grounded:
		play("land", 1.0, -8.0)
	if a0.dive_t > 0.0 and a0.dive_t > Athlete.DIVE_TIME - Athlete.DT * 1.5:
		play("dive", 1.0, -4.0)
	if m.phase != phase_prev:
		if m.phase == Match.Phase.SERVE:
			_announce_pressure()
		phase_prev = m.phase

func _process(dt: float) -> void:
	var real_dt := dt / maxf(Engine.time_scale, 0.001)
	m.frame_ms = real_dt * 1000.0
	_sync_echo()
	_update_slowmo(real_dt)
	for i in 2:
		chars[i].update(m.ath[i], m.shuttle, dt)
	var playing := state == State.PLAY
	shuttle_view.update(m, cam, dt, playing)
	markers.update(m, dt, playing or state == State.PAUSE)
	_dust(dt)
	cam.follow(m, dt)
	fx.tick(dt, cam.global_position)
	hud.refresh(m, cam)
	var hud_wrong: bool = hud.score_mismatch(m)
	if hud_wrong and not hud_was_wrong:
		reset_log.write("hud_mismatch", _log_info(_snapshot()))
	hud_was_wrong = hud_wrong
	if tab_held or demo_tab:
		hud.set_tab(true, m)
	_demo_tick()

func _dust(dt: float) -> void:
	dust_t -= dt
	var a: Athlete = m.ath[0]
	if state == State.PLAY and dust_t <= 0.0 and a.grounded and Vector2(a.vel.x, a.vel.z).length() > 4.2:
		dust_t = 0.07
		fx.puff(a.pos)

# ------------------------------------------------------------------ capture harness
func _demo_tick() -> void:
	if not demo and shots.is_empty():
		return
	demo_frame += 1
	var t := float(demo_frame) / 60.0
	if demo_fx and demo_frame == 150:
		_begin_slowmo(m.ath[1].pos + Vector3(0, 1.0, 0))
	# probe: is the shuttle always on screen during a rally?
	if m.phase == Match.Phase.RALLY:
		probe.frames += 1
		var sp := cam.unproject_position(m.shuttle)
		var inside := not cam.is_position_behind(m.shuttle) and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(sp)
		if not inside:
			probe.off += 1
			probe.run += 1
			probe.worst_run = maxi(probe.worst_run, probe.run)
		else:
			probe.run = 0
	if shots.size() > 0 and t >= shots[0]:
		var when: float = shots[0]
		var path := "%s/shot_%05.2f.png" % [out_dir, when]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path, " simtime ", snapped(m.time, 0.01), " shuttle ", m.shuttle.snapped(Vector3.ONE * 0.01), " rally ", m.rally, " trail ", shuttle_view.trail_size(), " speed ", snapped(m.vel.length(), 0.1), " frames ", demo_frame)
		shots.pop_front()
		if shots.size() == 0:
			print("probe ", probe, " score ", m.score)
			get_tree().quit()
