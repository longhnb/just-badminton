extends Node3D
## Scene root. Owns the match, turns input into a Command, steps the simulation at the physics
## rate and wires the view modules together. Rules live in match_sim.gd, looks in the *_view /
## hud / arena modules, so this file is orchestration only.
const Match = preload("res://src/match_sim.gd")
const Flight = preload("res://src/flight.gd")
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
const Telemetry = preload("res://src/telemetry.gd")
const InputAdapter = preload("res://src/input_map.gd")
const InputEcho = preload("res://src/input_echo.gd")
const Outcome = preload("res://src/outcome.gd")
const ResetLog = preload("res://src/reset_log.gd")
const Drill = preload("res://src/drill.gd")

enum State { MENU, PLAY, PAUSE }

const SLOWMO_SCALE := 0.32
const AIM_SENS := 2.0        # 2.0: half a screen of mouse travel sweeps from one side line to the other
const SLOWMO_SECONDS := 1.05
# hitstop: the sim holds still on a heavy contact (no tick, pulses stay latched, time scale untouched)
const HITSTOP_HEAVY := 0.032     # a well-timed smash, or a net kill
const HITSTOP_LIGHT := 0.016     # a half smash or drive that leaves the racket fast
const HITSTOP_SMASH_Q := 0.78
const HITSTOP_FAST := 26.0       # m/s
const SWEET_Q := 0.85            # contact quality that rings, and below DULL_Q one that knocks
const DULL_Q := 0.60
const SQUEAK_GAP := 0.28         # seconds of match time between shoe squeaks
const CHEER_RALLY := 10
const PRESS_LOG := "user://press_log.csv"
const HEADLESS_PRESS_LOG := "user://press_log_headless.csv"      # tests and CI: nobody is playing
const QUIPS_WIN := ["nice one", "ugh", "wow ok", "good shot"]
const QUIPS_LOSE := ["gg ez", "too easy", "nice try", "lol"]

var state: int = State.MENU
var m: Match
var reset_log := ResetLog.new()
var match_seq := 0
var log_written := 0             # rows of m.log_rows already in the press log
var press_log := HEADLESS_PRESS_LOG if DisplayServer.get_name() == "headless" else PRESS_LOG
var seen_match: Match          # watchdog: the Match / score every logged path left behind
var seen_score: Array = [0, 0]
var seen_phase := ""
var hud_was_wrong := false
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

var mouse_want := Input.MOUSE_MODE_VISIBLE
var captured := false       # the game held the mouse on the last frame
# Key-light overlay (local observer, bottom left). `H` hides / shows it, `--nokeys` / `?keys=0` start hidden.
# Practice: `T`, `--practice`, `?practice=1` or PRACTICE=1 show the sim's confirmed result under the keys.
var show_keys := true
var practice := false
var binder: InputAdapter
var echo: Control
var demo_echo: PackedStringArray = []
var demo_result := ""
var tab_held := false
var dust_t := 0.0
var phase_prev := -1
var slow_left := 0.0
var hitstop_left := 0.0
var dive_heading := Vector2.ZERO # keys held with a dive asked for during a hitstop
var step_was := ""               # footwork phase and missed swings on the last tick: sounds start on the change
var missed_was := [false, false]
var squeak_ready := 0.0
var spot_world := Vector3.ZERO

# dev harness: --demo --level= --points= --venue= --cam=x,y,z,lx,ly,lz,fov --shots=t1,t2 --out=dir
var demo := false
var drill: Drill
var drill_id := ""
var drill_arg := ""
var demo_fx := false     # --fx: keep slow-mo in demo runs
var demo_tab := false    # --tab: show the stats board
var shots: Array = []
var out_dir := ""
var demo_frame := 0
var probe := {"frames": 0, "off": 0, "worst_run": 0, "run": 0}

func _ready() -> void:
	var prefs := Settings.load_prefs()
	level = prefs.level
	points = prefs.points
	venue = prefs.venue
	practice = OS.get_environment("PRACTICE") == "1"
	if OS.has_feature("web"):
		practice = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('practice')")) == "1"
		show_keys = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('keys')")) != "0"
	for a in OS.get_cmdline_user_args():
		if a == "--practice":
			practice = true
		elif a == "--nokeys":
			show_keys = false
		elif a.begins_with("--echo="):
			demo_echo = a.substr(7).split(",")
		elif a.begins_with("--echo-result="):
			demo_result = a.substr(14)
		elif a == "--demo":
			demo = true
		elif a.begins_with("--drill="):
			drill_arg = a.substr(8)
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
		elif a.begins_with("--venue="):
			venue = a.substr(8)
		elif a.begins_with("--level="):
			level = a.substr(8)
		elif a.begins_with("--points="):
			points = int(a.substr(9))
	_build_world()
	add_child(hud)
	_build_echo()
	hud.play_pressed.connect(func():
		if drill != null:
			start_drill(drill_id, "drill_again")
		else:
			start_play("play_button"))
	hud.menu_pressed.connect(show_menu.bind("menu_button"))
	hud.drill_selected.connect(func(id: String): start_drill(id, "drill_button"))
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
	if drill_arg != "":
		start_drill(drill_arg, "ready_drill")
	elif demo:
		start_play("ready_demo")
	else:
		show_menu("ready_menu")

func _exit_tree() -> void:
	reset_log.write("scene_exit", _log_info(_snapshot()))
	Engine.time_scale = 1.0
	_close_log()

func _close_log() -> void:
	if m != null:
		m.cancel_pending(0, "restart")
	_dump_log()

## Telemetry: one CSV row per resolved press, local file only (nothing is sent anywhere).
## Only the rows not yet on disk are added, so it is safe to call at every pause.
## When the match is about to be thrown away, the press still waiting for contact is closed first.
func _dump_log() -> void:
	if m == null or demo or drill != null or m.log_rows.size() <= log_written:
		return
	var fresh: Array = m.log_rows.slice(log_written)
	for row: Dictionary in fresh:
		row["session"] = reset_log.session
	if Telemetry.append(press_log, fresh):
		log_written = m.log_rows.size()      # a failed write is tried again at the next dump

func _build_echo() -> void:
	echo = InputEcho.new()
	echo.listen_directly = false
	echo.show_modifier = true
	echo.show_result = practice or drill != null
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

func _on_press_outcome(player: int, code: String, info: Dictionary) -> void:
	if echo == null or (not practice and drill == null) or player != 0 or not m.is_human[0]:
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
	if not demo and drill == null:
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
	_close_log()         # the match being replaced takes its unsaved rows with it otherwise
	log_written = 0
	m = Match.new(points, 0)
	match_seq += 1
	m.match_id = match_seq
	_watch_sync()
	reset_log.write(reason, _log_info(before, next_state))
	ai = AI.new(1, level, randi() % 1000)
	demo_ai = AI.new(0, "hard", 11)
	cmd = Command.new()
	binder = InputAdapter.new(cmd)
	binder.q_held = Input.is_key_pressed(KEY_Q)
	m.is_human = [not demo, false]
	m.press_outcome.connect(_on_press_outcome)
	if echo != null:
		echo.clear_state()
	m.hit.connect(_on_hit)
	m.scored.connect(_on_scored)
	m.tossed.connect(func(_i): play("toss", 1.0, -6.0))
	m.landed.connect(_on_landed)
	m.net_touched.connect(func(_at): play("net"); cam.kick(0.05))
	m.finished.connect(_on_finished)
	shuttle_view.reset_effects()
	hitstop_left = 0.0
	dive_heading = Vector2.ZERO
	step_was = ""
	missed_was = [false, false]
	squeak_ready = 0.0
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
	drill = null
	markers.set_drill_zones([])
	hud.set_drill_active(false)
	state = State.MENU
	if echo != null:
		echo.show_result = practice
	hud.clear_chat()
	hud.set_mode(Hud.Mode.MENU)

func start_play(reason := "api") -> void:
	new_match(reason, State.PLAY)
	drill = null
	markers.set_drill_zones([])
	hud.set_drill_active(false)
	state = State.PLAY
	if echo != null:
		echo.show_result = practice
	hud.clear_chat()
	hud.set_mode(Hud.Mode.PLAY)
	hud.chat("cpu", "good luck!", Color("ff8fd6"))

func start_drill(id: String, reason := "drill_button") -> void:
	new_match(reason, State.PLAY)
	drill_id = id
	drill = Drill.new(id, randi() % 1000)
	drill.setup(m)
	state = State.PLAY
	if echo != null:
		echo.show_result = true
	hud.clear_chat()
	hud.set_drill_active(true)
	hud.set_mode(Hud.Mode.PLAY)
	markers.set_drill_zones(drill.zones())
	cam.snap_to(m)

func _pause() -> void:
	state = State.PAUSE
	hud.set_mode(Hud.Mode.PAUSE)
	# a command still waiting for its contact must not wake up after the pause
	cmd.clear_pulses()
	m.cancel_pending(0, "pause")
	_dump_log()

# ------------------------------------------------------------------ audio + events
func play(name: String, pitch := 1.0, vol := 0.0) -> void:
	var p := voices[voice_i]
	voice_i = (voice_i + 1) % voices.size()
	p.stream = sfx[name]
	p.pitch_scale = pitch
	p.volume_db = vol
	p.play()

func _on_hit(i: int, kind: String, speed: float, q: float, at: Vector3) -> void:
	var stop := _hitstop_for(kind, speed, q)
	if stop > 0.0:
		hitstop_left = stop
		shuttle_view.impact_squash(stop / HITSTOP_HEAVY)
	match kind:
		"smash":
			play("smash", 0.8 + 0.35 * q, lerpf(-5.0, 0.0, q))
			cam.kick(0.18 * q, 7.0 * q)
		"kill", "half_smash":
			_play_contact(kind, q, "hit", 1.2)
			cam.kick(0.06)
		"drive", "push":
			_play_contact(kind, q, "hit", 1.15)
			cam.kick(0.05)
		"clear", "lift", "serve_long":
			_play_contact(kind, q, "hit", 0.95 + 0.2 * q)
		_:
			_play_contact(kind, q, "hit_soft", 0.9 + 0.2 * q, -3.0)
	fx.burst(at, Color.WHITE if q < 0.85 else Color("7fe8ff"), 0.5 + 0.5 * q)
	# only the stand-out strokes fly in the world; stroke names are in the practice box
	if kind == "smash" and q > 0.8:
		_shout(i, at, "SMASH!", Color("ffec5c"))
	elif i == 0 and q > 0.93 and m.rally > 0:
		_shout(i, at, "NICE!", Color("7fe8ff"))
	if drill == null and m.rally in [8, 14, 20] and i == 1:
		hud.chat("cpu", "what a rally!", Color("ff8fd6"))

## `clean` is the stroke's own sound. A mishit knocks on any stroke; only a full swing
## (clear, lift, drive) has a sweet-spot ping.
func _play_contact(kind: String, q: float, clean: String, pitch: float, vol := 0.0) -> void:
	var sound := clean
	if q >= SWEET_Q and kind in ["clear", "lift", "drive"]:
		sound = "hit_sweet"
	elif q < DULL_Q:
		sound = "hit_dull"
	play(sound, pitch, vol)

## Sounds read off the athletes after a tick: the hard stop of your shoes, a swing that met nothing.
func _footwork_and_miss_sounds() -> void:
	var step: String = m.ath[0].steps.phase
	if step == "plant" and step_was != "plant" and m.time >= squeak_ready:
		play("squeak", 1.0, -10.0)
		squeak_ready = m.time + SQUEAK_GAP
	step_was = step
	for i in 2:
		var a: Athlete = m.ath[i]
		# the forward stroke has run its course and the cork was never struck
		var missed := a.swinging and not a.swing_hit and a.swing_t >= Athlete.SWING_FWD - 1e-6
		if missed and not missed_was[i]:
			play("whiff", 1.0, -6.0)
		missed_was[i] = missed

static func _hitstop_for(kind: String, speed: float, q: float) -> float:
	if kind == "kill" or (kind == "smash" and q >= HITSTOP_SMASH_Q):
		return HITSTOP_HEAVY
	if (kind == "half_smash" or kind == "drive") and speed > HITSTOP_FAST:
		return HITSTOP_LIGHT
	return 0.0

## Above the hitter's head and off to the racket side, so it never covers the character.
func _shout(i: int, at: Vector3, text: String, col: Color) -> void:
	var body: Vector3 = m.ath[i].pos
	var side := 1.0 if at.x >= body.x else -1.0
	fx.label(body + Vector3(side * 0.9, 2.4, 0.0), text, col)

func _on_scored(w: int, reason: String) -> void:
	if drill != null:
		return
	hud.call_out(_call_text(reason) + "!", Color("ff2fb4") if w == 0 else Color("7a5cff"))
	hud.show_points(m.score[0], m.score[1], w)
	play("point" if w == 0 else "lose")
	if m.rally >= CHEER_RALLY or (m.last_hitter == w and m.ath[w].last_kind in ["smash", "kill"]):
		play("crowd_cheer", 1.0, -9.0)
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
	if drill != null:
		return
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
	# Q is a held key: follow it on every screen, or a release during pause is lost
	if binder != null and e is InputEventKey and e.keycode == KEY_Q and not e.echo:
		binder.q_held = e.pressed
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
		if e.keycode == KEY_H:
			show_keys = not show_keys
		if e.keycode == KEY_T and echo != null and drill == null:
			practice = not practice
			echo.show_result = practice
			hud.call_out("PRACTICE ON" if practice else "PRACTICE OFF", Color("1fae7a"), 1.0)
	if state != State.PLAY:
		return
	# aiming: only how far the mouse went left or right, as a share of the screen width
	if e is InputEventMouseMotion:
		cmd.aim = clampf(cmd.aim + e.relative.x / get_viewport().get_visible_rect().size.x * 2.0 * AIM_SENS, -1.0, 1.0)
		return
	# a browser only hands over the mouse on a click
	if e is InputEventMouseButton and e.pressed and not captured and not demo and DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# every action is ONE pulse on the press edge (releases and key repeat do nothing), and the
	# Command and the key lights come from the same adapter call, so they cannot disagree
	var waiting := [cmd.hit, cmd.hit_src, cmd.hit_mod]
	var lights := binder.feed(e)
	# in a freeze the first press stands, as it would have had the sim taken it at once
	if hitstop_left > 0.0 and waiting[0] != "":
		cmd.hit = waiting[0]
		cmd.hit_src = waiting[1]
		cmd.hit_mod = waiting[2]
	if echo != null:
		for l: Array in lights:
			echo.observe(l[0], l[1], l[2])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_log.note("focus_out")
		cmd.clear_pulses()
		if binder != null:
			binder.q_held = false
		if state == State.PLAY and not demo:
			_pause()

func _keys_heading() -> Vector2:
	var mv := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	return mv.limit_length(1.0)

## The mouse is held while a match is being played. Losing it there (Esc in a browser) pauses.
func _watch_capture(held: bool) -> void:
	if captured and not held and state == State.PLAY and not demo:
		_pause()
	captured = held

func _sync_mouse() -> void:
	var want := Input.MOUSE_MODE_CAPTURED if state == State.PLAY and not demo else Input.MOUSE_MODE_VISIBLE
	if want != mouse_want and DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE):
		mouse_want = want
		Input.mouse_mode = want
	_watch_capture(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

# ------------------------------------------------------------------ loop
func _physics_process(_dt: float) -> void:
	_watch_score()
	if state != State.PLAY:
		return
	if hitstop_left > 0.0:
		# nobody thinks or moves, and presses made now are read by the next tick
		hitstop_left -= Flight.DT
		if cmd.dive and dive_heading == Vector2.ZERO:
			dive_heading = _keys_heading()      # the direction may be let go before that tick
		return
	var c0: Command = cmd
	if demo:
		c0 = demo_ai.think(m)
	else:
		cmd.move = _keys_heading()
		if cmd.dive and dive_heading != Vector2.ZERO:
			cmd.move = dive_heading
		dive_heading = Vector2.ZERO
	var before: bool = m.ath[0].grounded
	if drill != null:
		drill.step(m, c0)
		if drill.done:
			state = State.PAUSE
			hud.show_drill_end(drill.title(), drill.returned, drill.in_zone, drill.total)
	else:
		var c1: Command = ai.think(m)
		m.tick(c0, c1)
	if not demo:
		cmd.clear_pulses()
	var a0: Athlete = m.ath[0]
	if before and not a0.grounded:
		play("jump", 1.0, -4.0)
	elif not before and a0.grounded:
		play("land", 1.0, -8.0)
	_footwork_and_miss_sounds()
	if drill == null and m.phase != phase_prev:
		if m.phase == Match.Phase.SERVE:
			_announce_pressure()
		phase_prev = m.phase

func _process(dt: float) -> void:
	var real_dt := dt / maxf(Engine.time_scale, 0.001)
	m.frame_ms = real_dt * 1000.0
	_sync_echo()
	_sync_mouse()
	_update_slowmo(real_dt)
	var playing := state == State.PLAY
	# the picture is between the last two physics ticks; with the sim stopped it is the current one
	var alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0) if playing else 1.0
	if playing and hitstop_left > 0.0:
		alpha = 0.0      # hold on the contact point instead of replaying the last tick over and over
	var shuttle_at: Vector3 = m.prev_shuttle.lerp(m.shuttle, alpha)
	var at: Array[Vector3] = []
	for i in 2:
		at.append(m.ath[i].prev_pos.lerp(m.ath[i].pos, alpha))
		chars[i].update(m.ath[i], shuttle_at, dt, at[i])
	shuttle_view.update(m, cam, dt, playing, shuttle_at)
	markers.update(m, dt, playing or state == State.PAUSE, binder != null and binder.q_held, at[0])
	_dust(dt, at[0])
	cam.follow(m, dt, at[0], shuttle_at)
	fx.tick(dt, cam.global_position)
	hud.refresh(m, cam, shuttle_at)
	if drill != null:
		hud.refresh_drill(drill.title(), drill.index + 1, drill.total, drill.returned, drill.in_zone, drill.last_reason)
		markers.set_drill_zones(drill.zones())
		hud_was_wrong = false
	else:
		var hud_wrong: bool = hud.score_mismatch(m)
		if hud_wrong and not hud_was_wrong:
			reset_log.write("hud_mismatch", _log_info(_snapshot()))
		hud_was_wrong = hud_wrong
	if tab_held or demo_tab:
		hud.set_tab(true, m)
	_demo_tick()

func _dust(dt: float, at: Vector3) -> void:
	dust_t -= dt
	var a: Athlete = m.ath[0]
	if state == State.PLAY and dust_t <= 0.0 and a.grounded and Vector2(a.vel.x, a.vel.z).length() > 4.2:
		dust_t = 0.07
		fx.puff(at)

# ------------------------------------------------------------------ capture harness
func _demo_tick() -> void:
	if not demo and drill_arg == "" and shots.is_empty():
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
