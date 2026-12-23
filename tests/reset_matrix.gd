extends SceneTree
## Reproduction matrix for "holding Shift+Q+E sometimes resets the match". One process = one config and FPS:
##   godot --headless --fixed-fps 60 --path . --script tests/reset_matrix.gd -- --fps=60 --csv=/abs/out.csv [--v1|--v2]
## (no flag = the default configuration). game.start_play() only opens a case, never between its inputs.
## The soak block then keeps ONE match alive through many random combinations.
## Every key goes through Input.parse_input_event -> the game's own handlers. The match states are set up
## with keys where possible; "rally" hands the serve to the CPU and "point" calls Match.award().

const ORDERS := [["Shift", "Q", "E"], ["Shift", "E", "Q"], ["Q", "Shift", "E"], ["Q", "E", "Shift"], ["E", "Shift", "Q"], ["E", "Q", "Shift"]]
const CODES := {"Shift": KEY_SHIFT, "Q": KEY_Q, "E": KEY_E, "R": KEY_R, "W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D, "Space": KEY_SPACE}
const OFFSETS := [0, 1, 2, 4, 8, 16]
const HOLDS := [0.1, 0.5, 1.0, 3.0, 5.0]
const STATES := ["serve", "rally", "jump", "lunge", "recovery", "shot_pending", "contact", "point_awarded", "between_points"]
const SOAK_COMBOS := 200
const SOAK_KEYS := ["Shift", "Q", "E", "Space", "W", "A", "S", "D", "LMB"]
const HEADER := "block,config,version,fps,state,state_reached,press_order,offset_ticks,hold_s,release_order,echo,wasd,r_pressed," + \
	"scene_instance_id,match_instance_before,match_instance_after,phase_before,phase_after,score_before,score_after,log_entries,reset,result\n"

var game: Node
var fps := 60
var csv := ""
var down := {}
var rows: PackedStringArray = []
var resets := 0
var control_resets := 0
var controls := 0
var not_reached := 0
var log_path := "user://match-reset-matrix.jsonl"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps="):
			fps = int(a.substr(6))
		elif a.begins_with("--csv="):
			csv = a.substr(6)
	if OS.get_environment("MATCH_RESET_LOG") == "":
		OS.set_environment("MATCH_RESET_LOG", log_path)
	log_path = OS.get_environment("MATCH_RESET_LOG")
	_run()

func _config() -> String:
	var a := OS.get_cmdline_user_args()
	return "--v2" if "--v2" in a else ("--v1" if "--v1" in a else "default")

func _log_size() -> int:
	var f := FileAccess.open(log_path, FileAccess.READ)
	return 0 if f == null else f.get_length()

## reset_reason of every entry written after byte `from`.
func _log_reasons(from: int) -> Array:
	var out := []
	var f := FileAccess.open(log_path, FileAccess.READ)
	if f != null:
		f.seek(from)
		while f.get_position() < f.get_length():
			var line := f.get_line()
			if line != "":
				out.append(JSON.parse_string(line).reset_reason)
	return out

func _event(name: String, pressed: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = CODES[name]
	e.physical_keycode = CODES[name]
	e.key_label = CODES[name]
	e.pressed = pressed
	e.echo = echo
	# as a keyboard reports it: every event carries Shift while Shift is down, its own release does not
	e.shift_pressed = pressed if name == "Shift" else down.has("Shift")
	if name == "Shift":
		e.location = KEY_LOCATION_LEFT
	elif pressed and name != "Space":
		e.unicode = CODES[name] if e.shift_pressed else CODES[name] + 32
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	if pressed:
		down[name] = true
	else:
		down.erase(name)

func _mouse(button: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = root.get_final_transform() * Vector2(640, 220)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func until(cond: Callable, limit: int) -> bool:
	for i in limit:
		if cond.call():
			return true
		await physics_frame
	return cond.call()

func _lunge() -> bool:
	if game.v2:
		_event("D", true)
		_event("Shift", true)
		var ok := await until(func(): return game.m.ath[0].steps.burst > 0, 30)
		_event("Shift", false)
		_event("D", false)
		return ok
	_mouse(MOUSE_BUTTON_RIGHT, true)
	var dived := await until(func(): return game.m.ath[0].dive_t > 0.0, 30)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	return dived

func _rally() -> bool:
	game.m.server = 1
	game.m.reset_serve()
	return await until(func(): return game.m.phase == game.Match.Phase.RALLY, 900)

## Returns whether the state was really reached (never claim coverage that did not happen).
func _setup(state: String) -> bool:
	match state:
		"serve":
			return game.m.phase == game.Match.Phase.SERVE
		"rally":
			return await _rally()
		"jump":
			_event("Space", true)
			await ticks(30)
			_event("Space", false)
			return await until(func(): return not game.m.ath[0].grounded, 60)
		"lunge":
			return await _lunge()
		"recovery":
			if not await _lunge():
				return false
			if game.v2:
				return await until(func(): return game.m.ath[0].steps.burst == 0 and game.m.ath[0].steps.settle > 0, 60)
			return await until(func(): return game.m.ath[0].lie_t > 0.0, 90)
		"shot_pending":
			if not await _rally():
				return false
			_mouse(MOUSE_BUTTON_LEFT, true)       # stays down until the case ends (V1 charges while held)
			await ticks(2)
			if game.v2:
				return game.m.wins[0].command != ""
			return game.m.ath[0].swing_charging
		"contact":
			if not game.v2:
				return true      # V1: Q / E dive at once, so the serve is played later, with the keys still held
			_mouse(MOUSE_BUTTON_LEFT, true); await ticks(2); _mouse(MOUSE_BUTTON_LEFT, false)     # toss
			await ticks(20)
			_mouse(MOUSE_BUTTON_LEFT, true); await ticks(2); _mouse(MOUSE_BUTTON_LEFT, false)     # serve swing, contact follows
			if game.v2:      # the contact tick comes when the shuttle falls to serve height
				await until(func(): return game.m.vel.y < 0.0 and game.m.shuttle.y < 1.3, 240)
			return true      # confirmed after the case: the match's `hit` signal fired while keys were going
		"point_awarded":
			game.m.award(1, "OUT")
			return game.m.phase == game.Match.Phase.POINT
		"between_points":
			game.m.award(1, "OUT")
			await ticks(60)
			return game.m.phase == game.Match.Phase.POINT
	return false

func _phase() -> String:
	return game.Match.Phase.keys()[game.m.phase]

func _row(block: String, state: String, reached: bool, order: Array, offset: int, hold: float, release: Array, echo: bool, wasd: bool,
		r: bool, ids: Array, phases: Array, before: Array, after: Array, entries: Array, reset: bool) -> void:
	rows.append(",".join([block, _config(), "v2" if game.v2 else "v1", str(fps), state, str(reached).to_lower(), "+".join(order), str(offset),
		str(hold), "+".join(release), str(int(echo)), str(int(wasd)), str(int(r)), str(game.get_instance_id()), str(ids[0]), str(ids[1]),
		phases[0], phases[1], "%d-%d" % before, "%d-%d" % after, "+".join(entries), str(int(reset)), "RESET" if reset else "no_reset_observed"]))

## Lost match = a different Match object, a new match number, a score that went down, a new scene, or a log entry
## saying so. None of these may happen without a deliberate restart.
func _lost(match_ref: Object, seq: int, scene_id: int, before: Array, entries: Array) -> bool:
	return game.m != match_ref or game.match_seq != seq or game.get_instance_id() != scene_id or not game.is_inside_tree() \
		or game.m.score[0] < before[0] or game.m.score[1] < before[1] or entries.any(func(x): return x != "key_R_unconfirmed")

func _case(block: String, order: Array, offset: int, hold: float, release: Array, echo: bool, wasd: bool, state: String, control := "") -> void:
	game.start_play("matrix_setup")
	await ticks(80)
	game.m.score[0] = 3
	game.m.score[1] = 2
	await ticks(1)
	var reached := await _setup(state)
	var scene_id: int = game.get_instance_id()
	var seq: int = game.match_seq
	var match_ref = game.m
	var id_before: int = match_ref.get_instance_id()
	var phase_before := _phase()
	var before: Array = game.m.score.duplicate()
	var logged := _log_size()
	var contacts := [0]
	match_ref.hit.connect(func(_i, _kind, _speed, _q, _at): contacts[0] += 1)
	if wasd:
		_event("W", true)
		_event("D", true)
	for i in 3:
		if i > 0:
			await ticks(offset)
		_event(order[i], true)
	if state == "contact" and not game.v2:
		await ticks(130)         # dive and get-up are over, keys stay down
		_mouse(MOUSE_BUTTON_LEFT, true); await ticks(2); _mouse(MOUSE_BUTTON_LEFT, false)     # toss
		await ticks(20)
		_mouse(MOUSE_BUTTON_LEFT, true); await ticks(2); _mouse(MOUSE_BUTTON_LEFT, false)     # serve swing
		await until(func(): return contacts[0] > 0, 60)
	if control == "R":
		await ticks(4)
		for press in 2:          # mid-match a restart takes R twice
			_event("R", true)
			await ticks(1)
			_event("R", false)
			await ticks(1)
	for t in int(round(hold * 120.0)):
		await physics_frame
		if echo and t >= 6 and t % 4 == 0:
			for k in order:
				_event(k, true, true)
	for k in release:
		_event(k, false)
		await ticks(1)
	if wasd:
		_event("W", false)
		_event("D", false)
	_mouse(MOUSE_BUTTON_LEFT, false)
	if control == "play_again":          # the other legitimate rematch: the end screen's button
		game.m.phase = game.Match.Phase.OVER
		game._on_finished(0)
		await ticks(4)
		_mouse_click(Vector2(640, 482))
	await ticks(20)
	if state == "contact":
		reached = contacts[0] > 0
	var after: Array = game.m.score.duplicate()
	var entries := _log_reasons(logged)
	var reset := _lost(match_ref, seq, scene_id, before, entries)
	if control != "":
		controls += 1
		control_resets += int(reset)
	else:
		resets += int(reset)
		not_reached += int(not reached)
	_row(block, state, reached, order, offset, hold, release, echo, wasd, control == "R", [id_before, game.m.get_instance_id()],
		[phase_before, _phase()], before, after, entries, reset)

func _mouse_click(at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()

## ONE match, never restarted: random combinations of the gameplay keys until the match is nearly over.
func _soak() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s-%d" % [_config(), fps])
	game.points = 21
	game.start_play("matrix_setup")
	await ticks(80)
	game.m.target_score = 30          # keep the one match alive as long as the rules allow
	var scene_id: int = game.get_instance_id()
	var seq: int = game.match_seq
	var match_ref = game.m
	var high: Array = [0, 0]
	var seen := {}
	var lost := false
	var logged := _log_size()
	var combos := 0
	while combos < SOAK_COMBOS and maxi(game.m.score[0], game.m.score[1]) < 28:
		combos += 1
		if game.m.phase == game.Match.Phase.SERVE and game.m.server == 0 and rng.randf() < 0.5:
			game.m.server = 1          # let the CPU start a rally
			game.m.reset_serve()
		var keys := SOAK_KEYS.duplicate()
		var picked := ["Shift", "Q", "E"] if combos % 2 == 0 else []
		for i in rng.randi_range(1, 4):
			var k: String = keys[rng.randi_range(0, keys.size() - 1)]
			if not k in picked:
				picked.append(k)
		for k: String in picked:
			if k == "LMB":
				_mouse(MOUSE_BUTTON_LEFT, true)
			else:
				_event(k, true)
			await ticks([0, 1, 2, 4, 8, 16][rng.randi_range(0, 5)])
		for t in rng.randi_range(6, 240):
			await physics_frame
			seen[_phase()] = seen.get(_phase(), 0) + 1
			lost = lost or game.m != match_ref or game.m.score[0] < high[0] or game.m.score[1] < high[1]
			high = game.m.score.duplicate()
			if t >= 6 and t % 4 == 0:
				for k: String in picked:
					if k != "LMB":
						_event(k, true, true)
		picked.shuffle()
		for k: String in picked:
			if k == "LMB":
				_mouse(MOUSE_BUTTON_LEFT, false)
			else:
				_event(k, false)
			await ticks(1)
	var entries := _log_reasons(logged)
	lost = lost or _lost(match_ref, seq, scene_id, high, entries)
	resets += int(lost)
	_row("soak", "continuous_match", true, ["random"], 0, 0.0, ["random"], true, true, false, [match_ref.get_instance_id(), game.m.get_instance_id()],
		["SERVE", _phase()], [0, 0], game.m.score.duplicate(), entries, lost)
	print("soak config=%s fps=%d combos=%d final_score=%d-%d phase_ticks=%s log_entries=%d lost=%s" % [
		_config(), fps, combos, game.m.score[0], game.m.score[1], JSON.stringify(seen), entries.size(), lost])

func _run() -> void:
	if FileAccess.file_exists(log_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(log_path))
	await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await ticks(4)
	var f := [30, 60, 120].find(fps)
	var n := 0
	# block A: every order x press offset x state (the other factors rotate)
	for order in ORDERS:
		for offset in OFFSETS:
			for state in STATES:
				await _case("A", order, offset, HOLDS[n % 5], ORDERS[(n / 5) % 6], n % 2 == 1, (n / 2) % 2 == 1, state)
				n += 1
	# block B: every order x hold x release order x echo x WASD, split over the three FPS processes
	var i := 0
	for order in ORDERS:
		for hold in HOLDS:
			for release in ORDERS:
				for echo in [false, true]:
					for wasd in [false, true]:
						if i % 3 == f:
							await _case("B", order, OFFSETS[(i / 3) % 6], hold, release, echo, wasd, STATES[(i / 3) % 9])
						i += 1
	# controls: the same combo plus R must be seen as a reset
	for order in ORDERS:
		await _case("control_R", order, 1, 0.5, order, false, false, "serve", "R")
		await _case("control_play_again", order, 1, 0.5, order, false, false, "serve", "play_again")
	await _soak()
	var out := FileAccess.open(csv, FileAccess.WRITE)
	out.store_string(HEADER)
	out.store_string("\n".join(rows) + "\n")
	out.close()
	print("matrix config=%s v2=%s fps=%d cases=%d lost_without_restart=%d state_not_reached=%d deliberate_restarts_worked=%d/%d" % [
		_config(), game.v2, fps, rows.size() - controls, resets, not_reached, control_resets, controls])
	quit()
