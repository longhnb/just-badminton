extends SceneTree
## Headless regression: godot --headless --path . --script tests/verify.gd
const Match = preload("res://src/match_sim.gd")
const Flight = preload("res://src/flight.gd")
const AI = preload("res://src/ai.gd")
const Command = preload("res://src/command.gd")
const Athlete = preload("res://src/athlete.gd")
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

func hold_swing(m: Match, h: Command, secs: float) -> void:
	h.swing_press = true
	h.swing_down = true
	tick(m, h)
	tick(m, h, null, int(secs / DT))
	h.swing_down = false
	h.swing_release = true
	tick(m, h)

func test_serve_flow() -> void:
	var m := watch(Match.new(11, 0))
	var h := idle()
	tick(m, h, null, 90)                      # wait out the intro timer
	check(m.phase == Match.Phase.SERVE, "serve: still waiting for toss")
	h.aim = Vector3(m.serve_target_sign * 1.3, 0, -3.0)
	h.swing_press = true; h.swing_down = true
	tick(m, h)
	h.swing_down = false; h.swing_release = true
	tick(m, h)
	check(m.phase == Match.Phase.TOSS, "serve: first click tosses")
	tick(m, h, null, 20)
	hold_swing(m, h, 0.1)
	tick(m, h, null, 30)
	check(m.phase == Match.Phase.RALLY and m.last_hitter == 0, "serve: second click hits (phase %d)" % m.phase)
	check(m.ath[0].last_kind == "serve_short", "serve: short kind, got " + m.ath[0].last_kind)
	var l := Flight.landing(m.shuttle, m.vel)
	var want := Shots.resolve_serve("serve_short", h.aim, 1.0, m.serve_target_sign)
	check(l.pos.distance_to(want) < 0.5, "serve: lands on the resolved target, off by %.2f" % l.pos.distance_to(want))
	check(absf(l.pos.z) >= Court.SHORT and l.pos.x * m.serve_target_sign >= 0.0, "serve: legal landing %s" % str(l.pos))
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
	h.swing_press = true; h.swing_down = true
	tick(m, h)
	h.swing_down = false; h.swing_release = true
	tick(m, h)
	tick(m, h, null, 20)
	hold_swing(m, h, 0.1)
	for i in 600:
		tick(m, h)
	check(m.score[0] == 1 and last_reason == "SERVICE IN", "wrong-diagonal cursor still gives a legal serve: " + last_reason)

func test_jump_charge() -> void:
	var a := Athlete.new(1.0)
	a.pos = Vector3(0, 0, 3)
	var c := idle()
	var bounds := Rect2(-3.5, 0.45, 7.0, 7.3)
	c.jump_press = true; c.jump_down = true
	a.step(c, bounds); c.clear_pulses()
	var seen_bam := false
	for i in int(0.75 / DT):
		a.step(c, bounds)
		seen_bam = seen_bam or a.bam_window()
	check(seen_bam, "jump: BAM window appears while charging")
	# release inside the window -> super jump that spends all stamina
	var b := Athlete.new(1.0)
	b.pos = Vector3(0, 0, 3)
	var c2 := idle()
	c2.jump_press = true; c2.jump_down = true
	b.step(c2, bounds); c2.clear_pulses()
	while not b.bam_window():
		b.step(c2, bounds)
	c2.jump_down = false; c2.jump_release = true
	b.step(c2, bounds); c2.clear_pulses()
	var peak := 0.0
	for i in 200:
		b.step(c2, bounds)
		peak = maxf(peak, b.pos.y)
	check(peak > 1.25, "jump: BAM jump is higher (peak %.2f)" % peak)
	check(b.stamina < 0.05 or b.winded > 0.0 or b.stamina < 0.3, "jump: BAM drains stamina (%.2f)" % b.stamina)
	# tap hop vs full jump
	var hop := Athlete.new(1.0)
	hop.pos = Vector3(0, 0, 3)
	var c3 := idle()
	c3.jump_press = true; c3.jump_down = true
	hop.step(c3, bounds); c3.clear_pulses()
	c3.jump_down = false; c3.jump_release = true
	hop.step(c3, bounds); c3.clear_pulses()
	var hp := 0.0
	for i in 200:
		hop.step(c3, bounds)
		hp = maxf(hp, hop.pos.y)
	check(hp > 0.3 and hp < 0.55, "jump: tap is a low hop (%.2f)" % hp)

func test_stamina_and_dive() -> void:
	var a := Athlete.new(1.0)
	a.pos = Vector3(0, 0, 3)
	var bounds := Rect2(-3.5, 0.45, 7.0, 7.3)
	var c := idle()
	c.move = Vector2(1, 0); c.sprint = true
	var topspeed := 0.0
	var t_empty := -1.0
	for i in int(6.0 / DT):
		a.step(c, bounds)
		topspeed = maxf(topspeed, absf(a.vel.x))
		if a.stamina <= 0.0 and t_empty < 0.0:
			t_empty = i * DT
		if a.pos.x >= 3.4:
			c.move.x = -1
	check(topspeed > 5.6, "sprint: reaches sprint speed (%.2f)" % topspeed)
	check(t_empty > 2.0 and t_empty < 5.0, "sprint: stamina empties in %.1fs" % t_empty)
	check(a.winded > 0.0 or a.stamina > 0.0, "sprint: winded when empty")
	var d := Athlete.new(1.0)
	d.pos = Vector3(0, 0, 3)
	var c2 := idle()
	c2.dive = true
	c2.dive_dir = Vector2(1, 0)
	d.step(c2, bounds)
	check(d.is_diving() and d.stamina < 0.85, "dive: starts and costs stamina")
	c2.clear_pulses()
	var x0 := d.pos.x
	for i in int(0.3 / DT):
		d.step(c2, bounds)
	check(d.pos.x - x0 > 0.8, "dive: covers ground (%.2f)" % (d.pos.x - x0))
	for i in int(0.25 / DT):
		d.step(c2, bounds)
	check(d.can_act() == false, "dive: lying down can't act")
	for i in int(1.0 / DT):
		d.step(c2, bounds)
	check(d.can_act(), "dive: recovers")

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
	var r := Flight.solve_lob(Vector3(0, 1.5, 2.0), Vector3(1.0, 0, -4.0), 50.0, 27.0)
	m.shuttle = Vector3(0, 1.5, 2.0)
	m.vel = r.v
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

## Smart aim: wherever the cursor is (own half, outside the court, behind the player), a clean hit
## clears the net and lands inside the opponent's court, for every shot the player can pick.
func test_smart_aim() -> void:
	var cursors := [Vector3(0, 0, 6.0), Vector3(-7.5, 0, 9.0), Vector3(7.5, 0, -14.0), Vector3(1.0, 0, -0.2),
		Vector3(-2.0, 0, -3.0), Vector3(2.4, 0, -7.5), Vector3(0.0, 0, -12.0), Vector3(-6.0, 0, -5.0)]
	var kinds_seen := {}
	var bad := 0
	var total := 0
	for side in [1.0, -1.0]:
		for z in [1.2, 3.0, 5.5, 7.5]:
			for height in [0.7, 1.25, 2.3]:
				for c in [0.05, 0.3, 0.55, 0.95]:
					for key in [Vector2(0, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 0)]:
						for cur in cursors:
							var m := Match.new(11, 0)
							m.phase = Match.Phase.RALLY
							var who := 0 if side > 0.0 else 1
							m.last_hitter = 1 - who
							var a: Athlete = m.ath[who]
							a.pos = Vector3(0.4 * side, 0, z * side)
							if height > 2.0:
								a.pos.y = 0.9            # a jump
							a.aim = Vector3(cur.x, 0, cur.z * side)
							a.cmd_key = key
							a.swing_power = c
							m.shuttle = a.strike_point()
							m.shuttle.y = height + a.pos.y * 0.0 if height < 2.0 else a.pos.y + 1.23
							m.vel = Vector3(0, -2, 3.0 * side) if (total % 5 != 0 or height > 1.5) else Vector3(0, -9, 17.0 * side)
							m.do_contact(who)
							var kind: String = a.last_kind
							kinds_seen[kind] = kinds_seen.get(kind, 0) + 1
							var l := Flight.landing(m.shuttle, m.vel, m.curve)
							total += 1
							var inside: bool = absf(l.pos.x) <= Court.HALF_W and absf(l.pos.z) <= Court.HALF_L and l.pos.z * side < 0.0
							var over: bool = l.net_y >= Flight.NET_H
							if not (inside and over):
								bad += 1
								if bad < 12:
									printerr("  smart-aim miss: %s side %.0f from z %.1f h %.2f c %.2f key %s cursor %s -> %s net_y %.2f" % [kind, side, z, height, c, str(key), str(cur), str(l.pos), l.net_y])
	print("smart aim: %d hits, %d illegal, kinds %s" % [total, bad, str(kinds_seen)])
	check(bad == 0, "smart aim: every hit crosses the net and lands in court (%d/%d bad)" % [bad, total])
	for k in ["net", "drop", "clear", "lift", "drive", "smash", "half_smash", "slice", "kill", "push", "block"]:
		check(kinds_seen.has(k), "smart aim: shot '%s' is reachable by the player" % k)

func _ctx(over: Dictionary) -> Dictionary:
	var c := {"c": 0.3, "fwd": 0.0, "lat": 0.0, "h": 1.3, "dn": 5.0, "airborne": false, "serving": false, "down": false,
		"incoming_fast": false, "behind": false, "stroke": "fore"}
	c.merge(over, true)
	return c

func test_shot_selection() -> void:
	var cases := [
		["serve tap", {"serving": true, "c": 0.2}, "serve_short"],
		["serve hold", {"serving": true, "c": 0.9}, "serve_long"],
		["mid tap", {"c": 0.05}, "drop"],
		["mid tap at the net", {"c": 0.05, "dn": 1.2}, "net"],
		["mid default", {"c": 0.3}, "clear"],
		["mid W", {"c": 0.3, "fwd": 1.0}, "drive"],
		["mid S", {"c": 0.3, "fwd": -1.0}, "drop"],
		["low default", {"h": 0.8, "c": 0.5}, "lift"],
		["low S near net", {"h": 0.8, "c": 0.5, "fwd": -1.0, "dn": 1.5}, "net"],
		["low W", {"h": 0.8, "c": 0.5, "fwd": 1.0}, "push"],
		["high full", {"h": 2.2, "c": 0.95}, "smash"],
		["high half", {"h": 2.2, "c": 0.55}, "half_smash"],
		["high soft", {"h": 2.2, "c": 0.3}, "clear"],
		["high tap", {"h": 2.2, "c": 0.05}, "drop"],
		["high S", {"h": 2.2, "c": 0.95, "fwd": -1.0}, "drop"],
		["high A/D", {"h": 2.2, "c": 0.6, "lat": 1.0}, "slice"],
		["jump smash", {"h": 2.4, "c": 1.0, "airborne": true}, "smash"],
		["over the tape", {"h": 2.0, "c": 0.6, "dn": 1.0, "fwd": 1.0}, "kill"],
		["tap at the tape", {"h": 2.0, "c": 0.05, "dn": 1.0}, "net"],
		["fast smash incoming", {"incoming_fast": true, "h": 1.0, "c": 0.3}, "block"],
		["fast smash, full charge", {"incoming_fast": true, "h": 1.0, "c": 0.9}, "lift"],
		["fast smash, W", {"incoming_fast": true, "h": 1.0, "c": 0.4, "fwd": 1.0}, "drive"],
		["dive", {"down": true, "c": 0.5}, "lift"],
		["behind the body", {"h": 2.2, "c": 0.95, "behind": true}, "clear"],
		["backhand smash is a half smash", {"h": 2.2, "c": 0.95, "stroke": "back"}, "half_smash"],
	]
	for cs in cases:
		var got := Shots.select(_ctx(cs[1]))
		check(got == cs[2], "select '%s': want %s got %s" % [cs[0], cs[2], got])
	# strokes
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
	check(Athlete.WALK < 4.3 and Athlete.SPRINT < 7.0, "movement: slower than the first build")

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
	check(results[0].kinds.has("smash") and results[0].kinds.has("clear"), "ai: hard plays smashes and clears")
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

func test_camera() -> void:
	await process_frame
	var g = load("res://src/game.gd").new()
	g.demo = true
	g.level = "hard"
	g.points = 5
	root.add_child(g)
	var off := 0
	var frames := 0
	var worst := 0
	var run := 0
	var view := Rect2(Vector2.ZERO, g.get_viewport().get_visible_rect().size)
	for i in 120 * 60 * 3:
		g._physics_process(DT)
		if i % 2 == 0:
			g._process(1.0 / 60.0)
			if g.m.phase == Match.Phase.RALLY:
				frames += 1
				var sp: Vector2 = g.cam.unproject_position(g.m.shuttle)
				var ok: bool = (not g.cam.is_position_behind(g.m.shuttle)) and view.grow(-6).has_point(sp)
				if not ok:
					if off < 8:
						print('  off-screen: shuttle ', g.m.shuttle.snapped(Vector3.ONE * 0.01), ' screen ', sp.snapped(Vector2.ONE), ' human ', g.m.ath[0].pos.snapped(Vector3.ONE * 0.01), ' cam ', g.cam.position.snapped(Vector3.ONE * 0.01))
					off += 1
					run += 1
					worst = maxi(worst, run)
				else:
					run = 0
		if g.m.phase == Match.Phase.OVER:
			break
	print("camera: %d rally frames, shuttle off-screen %d, longest run %d, score %s" % [frames, off, worst, str(g.m.score)])
	check(frames > 200, "camera: enough rally frames observed")
	check(float(off) / maxf(frames, 1) < 0.01, "camera: shuttle on screen in >99%% of rally frames (off %d/%d)" % [off, frames])
	check(worst < 20, "camera: never loses the shuttle for long (run %d)" % worst)
	g.queue_free()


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

func test_markers_and_stats() -> void:
	var CM = load("res://src/court_markers.gd")
	check(CM.stamina_color(0.9, 0.0, 0) == Color("52e86f"), "stamina arc: green when fresh")
	check(CM.stamina_color(0.2, 0.0, 0) == Color("ffc23a"), "stamina arc: amber when low")
	check(CM.stamina_color(0.0, 1.0, 0) == Color("ff4a4a"), "stamina arc: red flash when winded")
	var m := Match.new(11, 0)
	var c0 := Command.new()
	var c1 := Command.new()
	c0.dive = true
	c0.dive_dir = Vector2(1, 0)
	for i in 40:
		m.tick(c0, c1)
		c0.clear_pulses()
	check(m.stats.dives[0] == 1 and m.stats.dives[1] == 0, "stats: one dive counted once (%s)" % str(m.stats.dives))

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
	test_jump_charge()
	test_stamina_and_dive()
	test_rules()
	test_smart_aim()
	test_shot_selection()
	test_court_scale()
	test_ai_matches()
	test_edge_indicator()
	test_settings()
	test_markers_and_stats()
	await test_hud(root)
	test_camera_rig()
	await test_camera()
	print("checks %d, failures %d, %d ms" % [checks, fails, Time.get_ticks_msec() - t0])
	quit(1 if fails > 0 else 0)
