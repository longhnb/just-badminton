extends SceneTree
## Headless regression: godot --headless --path . --script tests/verify.gd
const Match = preload("res://src/match_sim.gd")
const Flight = preload("res://src/flight.gd")
const AI = preload("res://src/ai.gd")
const Command = preload("res://src/command.gd")
const Shots = preload("res://src/shots.gd")
const Court = preload("res://src/court.gd")
const DT := Flight.DT
var fails := 0
var checks := 0
var last_reason := ""

func watch(m: Match) -> Match:
	m.scored.connect(func(w, r): last_reason = r)
	return m

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

func idle() -> Command:
	var c := Command.new()
	return c

## Steps the match with human command `h` (mutated by caller between ticks) and a passive opponent.
func tick(m: Match, h: Command, o: Command = null, n: int = 1) -> void:
	for i in n:
		m.tick(h, o if o != null else idle())
		h.clear_pulses()

## One press toss, one press hit: waits out the intro, then serves short (right click) at `h.aim`.
func serve_short(m: Match, h: Command) -> void:
	h.hit = "soft"
	tick(m, h)
	tick(m, h, null, 30)
	h.hit = "soft"
	tick(m, h)
	tick(m, h, null, 40)

func test_serve_flow() -> void:
	var m := watch(Match.new(11, 0))
	var h := idle()
	tick(m, h, null, 90)                      # wait out the intro timer
	check(m.phase == Match.Phase.SERVE, "serve: still waiting for toss")
	h.aim = Vector3(m.serve_target_sign * 1.3, 0, -3.0)
	h.hit = "soft"
	tick(m, h)
	check(m.phase == Match.Phase.TOSS, "serve: first press tosses")
	tick(m, h, null, 30)
	h.hit = "soft"
	tick(m, h)
	tick(m, h, null, 40)
	check(m.phase == Match.Phase.RALLY and m.last_hitter == 0, "serve: second press hits (phase %d)" % m.phase)
	check(m.ath[0].last_kind == "serve_short", "serve: short kind, got " + m.ath[0].last_kind)
	var l := Flight.landing(m.shuttle, m.vel)
	check(absf(l.pos.z) >= Court.SHORT and absf(l.pos.z) <= Court.HALF_L and absf(l.pos.x) <= Court.HALF_W \
		and l.pos.x * m.serve_target_sign >= 0.0, "serve: legal landing %s" % str(l.pos))
	var done := false
	for i in 600:
		tick(m, h)
		if m.phase == Match.Phase.POINT:
			done = true
			break
	check(done and m.score[0] == 1, "serve: valid short serve awards point when unreturned %s" % str(m.score))

func test_wrong_diagonal_is_corrected() -> void:
	# smart aim: pointing the cursor at the wrong service box still produces a legal serve
	var m := watch(Match.new(11, 0))
	var h := idle()
	tick(m, h, null, 90)
	h.aim = Vector3(-m.serve_target_sign * 1.3, 0, -3.0)
	serve_short(m, h)
	for i in 600:
		tick(m, h)
	check(m.score[0] == 1 and last_reason == "SERVICE IN", "wrong-diagonal cursor still gives a legal serve: " + last_reason)

func test_rules() -> void:
	# net fault
	var m := watch(Match.new(11, 0))
	m.phase = Match.Phase.RALLY
	m.last_hitter = 0
	m.shuttle = Vector3(0, 1.0, 0.5)
	m.vel = Vector3(0, 0, -8)
	for i in 600:
		m.tick(idle(), idle())
	check(m.score[1] == 1 and last_reason == "NET", "rules: shuttle into the net -> point to opponent (%s %s)" % [str(m.score), last_reason])
	# out
	m = watch(Match.new(11, 0))
	m.phase = Match.Phase.RALLY
	m.last_hitter = 0
	m.shuttle = Vector3(0, 3.0, 1.0)
	m.vel = Vector3(0, 0, -30)
	for i in 900:
		m.tick(idle(), idle())
	check(m.score[1] == 1 and last_reason == "OUT", "rules: long shot is OUT (%s)" % last_reason)
	# in
	m = watch(Match.new(11, 0))
	m.phase = Match.Phase.RALLY
	m.last_hitter = 0
	m.shuttle = Vector3(0, 1.5, 2.0)
	m.vel = Vector3(0.9, 7.0, -9.0)
	var l := Flight.landing(m.shuttle, m.vel)
	check(l.net_y > Flight.NET_H and l.pos.z < 0.0 and absf(l.pos.z) < Court.HALF_L and absf(l.pos.x) < Court.HALF_W,
		"rules: the test lob itself is in (%s, net %.2f)" % [str(l.pos), l.net_y])
	for i in 900:
		m.tick(idle(), idle())
	check(m.score[0] == 1 and last_reason == "IN", "rules: in-court landing scores (%s)" % last_reason)
	# deuce / cap
	m = Match.new(21, 0)
	m.score = [20, 20]
	m.phase = Match.Phase.RALLY
	m.last_hitter = 0
	m.shuttle = Vector3(0, 0.1, -3)
	m.vel = Vector3(0, -1, 0)
	for i in 60:
		m.tick(idle(), idle())
	check(m.score[0] == 21 and m.phase != Match.Phase.OVER, "rules: 21-20 is not game over")

func test_strokes_and_labels() -> void:
	check(Shots.stroke_of(Vector3(0.3, 1.2, -0.4), 1.0) == "fore", "stroke: right side is forehand")
	check(Shots.stroke_of(Vector3(-0.8, 1.2, -0.4), 1.0) == "back", "stroke: far left is backhand")
	check(Shots.stroke_of(Vector3(-0.8, 2.2, 0.1), 1.0) == "head", "stroke: high on the left is around-the-head")
	check(Shots.stroke_of(Vector3(0.8, 1.2, 0.0), -1.0) == "back", "stroke: mirrored for the far end")
	check(Shots.label_of("smash", "fore", true) == "jump smash", "label: jump smash")
	check(Shots.label_of("lift", "back", false) == "backhand lift", "label: backhand lift")
	check(Shots.label_of("clear", "head", false) == "around-the-head clear", "label: around-the-head")

func test_court_scale() -> void:
	check(Court.HALF_L > 6.7 and Court.HALF_W > 2.59, "court: larger than before (%.2f x %.2f)" % [Court.HALF_W, Court.HALF_L])
	var m := Match.new(11, 0)
	check(absf(m.ath[0].pos.z) < Court.HALF_L and absf(m.ath[0].pos.x) < Court.HALF_W, "court: server stands inside")

func run_match(l0: String, l1: String, seed_v: int, target: int) -> Dictionary:
	var m := Match.new(target, 0)
	var a0 := AI.new(0, l0, seed_v)
	var a1 := AI.new(1, l1, seed_v + 5)
	var ticks := 0
	var reasons := {}
	var kinds := {}
	m.scored.connect(func(w, r): reasons[r] = reasons.get(r, 0) + 1)
	m.hit.connect(func(i, k, s, q, at): kinds[k] = kinds.get(k, 0) + 1)
	while m.phase != Match.Phase.OVER and ticks < 120 * 60 * 25:
		m.tick(a0.think(m), a1.think(m))
		ticks += 1
	return {"ticks": ticks, "score": m.score.duplicate(), "over": m.phase == Match.Phase.OVER, "reasons": reasons, "kinds": kinds, "longest": m.longest}

func test_ai_matches() -> void:
	var results := []
	for cfg in [["hard", "hard", 1], ["medium", "medium", 2], ["easy", "hard", 3], ["hard", "easy", 4]]:
		var r := run_match(cfg[0], cfg[1], cfg[2], 11)
		print(cfg, " -> ", r.score, " longest ", r.longest, " ", r.kinds)
		check(r.over, "ai: match finishes " + str(cfg))
		results.append(r)
	# the AI's deep shot is whatever the contact height allows: in these matches that is a lift, not a clear
	check(results[0].kinds.has("smash") and (results[0].kinds.has("clear") or results[0].kinds.has("lift")), "ai: hard plays smashes and deep shots")
	check(results[2].score[1] > results[2].score[0], "ai: hard beats easy %s" % str(results[2].score))
	check(results[3].score[0] > results[3].score[1], "ai: hard beats easy (swapped) %s" % str(results[3].score))
	# the entry level must be beatable: a casual player wins most points against easy
	var won := 0
	var lost := 0
	for sd in [21, 22, 23]:
		var r := run_match("novice", "easy", sd, 11)
		won += r.score[0]
		lost += r.score[1]
	print("novice vs easy points %d:%d" % [won, lost])
	check(float(won) / float(won + lost) > 0.7, "ai: a casual player wins >70%% of points on easy (%d:%d)" % [won, lost])
	var nm := 0
	var mn := 0
	for sd in [31, 32, 33]:
		var r := run_match("novice", "medium", sd, 11)
		nm += r.score[0]
		mn += r.score[1]
	print("novice vs medium points %d:%d" % [nm, mn])
	check(nm > 0 and float(nm) / float(nm + mn) < float(won) / float(won + lost), "ai: medium is harder than easy (%d:%d)" % [nm, mn])
	var a := run_match("hard", "medium", 9, 11)
	var b := run_match("hard", "medium", 9, 11)
	check(a.score == b.score and a.ticks == b.ticks, "determinism: same seed, same match")

## Two promises over whole CPU matches: you are never cut out of the picture, and the shuttle is never
## lost up to 6 m. Higher than that it may leave over the top, and then the off-screen marker is on.
## (The camera does not chase it: that would cost you your feet.) Fixed seeds, so a failure repeats.
## The level is set on the CPU itself: the scene takes its own from the saved settings.
func test_camera() -> void:
	await process_frame
	var off := 0
	var frames := 0
	var worst := 0
	var low := 0        # lost while no higher than 6 m
	var beside := 0     # lost any other way than over the top
	var unmarked := 0   # lost with the off-screen marker not showing
	var cut := 0        # your feet or head out of the picture
	for seed_v in 4:
		var g = load("res://src/game.gd").new()
		g.demo = true
		g.points = 5
		root.add_child(g)
		seed(seed_v)        # the camera shake draws on the global generator
		g.ai = AI.new(1, "hard", seed_v)
		var run := 0
		var view := Rect2(Vector2.ZERO, g.get_viewport().get_visible_rect().size)
		for i in 120 * 60 * 3:
			g._physics_process(DT)
			if i % 2 == 0:
				g._process(1.0 / 60.0)
				if g.m.phase == Match.Phase.RALLY:
					frames += 1
					var you: Vector3 = g.m.ath[0].pos
					if not view.has_point(g.cam.unproject_position(you)) or not view.has_point(g.cam.unproject_position(you + Vector3(0, 1.75, 0))):
						cut += 1
					var sp: Vector2 = g.cam.unproject_position(g.m.shuttle)
					var ok: bool = (not g.cam.is_position_behind(g.m.shuttle)) and view.grow(-6).has_point(sp)
					if not ok:
						if off < 8:
							print('  off-screen: shuttle ', g.m.shuttle.snapped(Vector3.ONE * 0.01), ' screen ', sp.snapped(Vector2.ONE), ' human ', g.m.ath[0].pos.snapped(Vector3.ONE * 0.01), ' cam ', g.cam.position.snapped(Vector3.ONE * 0.01))
						off += 1
						run += 1
						worst = maxi(worst, run)
						low += int(g.m.shuttle.y <= 6.0)
						beside += int(sp.y >= 6.0)
						unmarked += int(not g.hud._bubble.visible)
					else:
						run = 0
			if g.m.phase == Match.Phase.OVER:
				break
		g.free()
	print("camera: %d rally frames, shuttle off-screen %d, longest run %d" % [frames, off, worst])
	check(frames > 800, "camera: enough rally frames observed")
	check(cut == 0, "camera: your feet and head stay in the picture (%d frames cut)" % cut)
	check(low == 0, "camera: a shuttle up to 6 m high is never lost (%d frames)" % low)
	check(beside == 0, "camera: a higher one is only ever lost over the top (%d frames otherwise)" % beside)
	check(unmarked == 0, "camera: and the off-screen marker shows all that time (%d frames without it)" % unmarked)


func test_edge_indicator() -> void:
	var Hud = load("res://src/hud.gd")
	var view := Rect2(0, 0, 1280, 720)
	var inner := Rect2(46, 96, 1188, 554)
	var inside: Dictionary = Hud.edge_indicator(view, inner, Vector2(640, 360), false)
	check(not inside.visible, "indicator: hidden while the shuttle is on screen")
	var above: Dictionary = Hud.edge_indicator(view, inner, Vector2(640, -400), false)
	check(above.visible and absf(above.pos.y - inner.position.y) < 0.5 and above.dir.y < -0.9, "indicator: clamps to the top edge and points up %s" % str(above.pos))
	var right: Dictionary = Hud.edge_indicator(view, inner, Vector2(3000, 360), false)
	check(right.visible and absf(right.pos.x - inner.end.x) < 0.5, "indicator: clamps to the right edge")
	var corner: Dictionary = Hud.edge_indicator(view, inner, Vector2(-2000, 2000), false)
	check(inner.grow(0.6).has_point(corner.pos), "indicator: corner case stays inside the margin %s" % str(corner.pos))
	var behind: Dictionary = Hud.edge_indicator(view, inner, Vector2(640, 100), true)
	check(behind.visible and behind.pos.y > 360.0, "indicator: behind-camera shuttle is mirrored to the opposite edge")

func test_settings() -> void:
	var S = load("res://src/settings.gd")
	var ok: Dictionary = S.sanitize("hard", 21, "arena")
	check(ok.level == "hard" and ok.points == 21 and ok.venue == "arena", "settings: valid values survive")
	var bad: Dictionary = S.sanitize("nightmare", 99, 5)
	check(bad.level == "medium" and bad.points == 11 and bad.venue == "gym", "settings: corrupted values fall back to defaults")
	var none: Dictionary = S.sanitize(null, null, null)
	check(none.level == "medium", "settings: missing values fall back to defaults")

func test_hud(root_node: Node) -> void:
	var Hud = load("res://src/hud.gd")
	var h = Hud.new()
	root_node.add_child(h)
	await process_frame
	check(h.mode == Hud.Mode.MENU, "hud: starts on the menu")
	var m := Match.new(11, 0)
	h.set_mode(Hud.Mode.PLAY)
	var cam = load("res://src/camera_rig.gd").new()
	root_node.add_child(cam)
	cam.snap_to(m)
	cam.follow(m, 1.0 / 60.0)
	h.refresh(m, cam)
	check(h._score.text.begins_with("0"), "hud: scoreboard shows the score")
	for i in 9:
		h.chat("cpu", "line %d" % i, Color.WHITE)
	check(h._chat.size() <= 6, "hud: chat feed is capped (%d)" % h._chat.size())
	m.stats.points[0] = 3
	h.set_tab(true, m)
	check(h._tab.visible and h._tab_rows[0].cells[0].text == "3", "hud: Tab board reflects match stats")
	h.set_mode(Hud.Mode.MENU)
	check(not h._tab.visible and not h._bubble.visible, "hud: menu hides in-game overlays")
	h.queue_free()
	cam.queue_free()

func test_camera_rig() -> void:
	var CR = load("res://src/camera_rig.gd")
	var m := Match.new(11, 0)
	var a = CR.new()
	var b = CR.new()
	root.add_child(a)
	root.add_child(b)
	a.snap_to(m)
	b.snap_to(m)
	m.ath[0].pos = Vector3(2.0, 0.0, 5.0)
	for i in 120:
		a.follow(m, 1.0 / 60.0)
		b.follow(m, 1.0 / 60.0)
	check(a.position.is_equal_approx(b.position), "camera rig: deterministic without shake")
	check(a.position.y > 4.0 and a.position.z > m.ath[0].pos.z + 4.0, "camera rig: high and behind the player %s" % str(a.position))
	a.queue_free()
	b.queue_free()

func _initialize() -> void:
	run()

func run() -> void:
	var t0 := Time.get_ticks_msec()
	test_serve_flow()
	test_wrong_diagonal_is_corrected()
	test_rules()
	test_strokes_and_labels()
	test_court_scale()
	test_ai_matches()
	test_edge_indicator()
	test_settings()
	await test_hud(root)
	test_camera_rig()
	await test_camera()
	print("checks %d, failures %d, %d ms" % [checks, fails, Time.get_ticks_msec() - t0])
	quit(1 if fails > 0 else 0)
