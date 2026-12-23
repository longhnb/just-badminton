extends SceneTree
## Every v2 stroke branch through the REAL path: InputEvent -> input_map (adapter) -> Command -> Match.tick -> window queue
## -> velocity change -> log row. Plus the awkward cases: out of reach, floor before the plan, key held, change of mind,
## both players pressing, stale press. godot --headless --path . --script tests/v2/paths.gd
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Binder = preload("res://src/v2/input_map.gd")
const Flight = preload("res://src/flight.gd")
const Athlete = preload("res://src/athlete.gd")
const Stroke = preload("res://src/v2/stroke.gd")
const Telemetry = preload("res://src/v2/telemetry.gd")
const Outcome = preload("res://src/v2/outcome.gd")
const K := 1.2
var checks := 0
var fails := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

# ---- InputEvent builders (the same objects the engine hands to game._input)
func ev_mouse(button: int, pressed: bool) -> InputEvent:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	return e

func ev_key(code: Key, pressed: bool, echo := false) -> InputEvent:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	e.echo = echo
	return e

func click(name: String) -> Array:      # press events for a binding name
	match name:
		"safe": return [ev_mouse(MOUSE_BUTTON_LEFT, true)]
		"soft": return [ev_mouse(MOUSE_BUTTON_RIGHT, true)]
		"attack": return [ev_key(KEY_E, true)]
	return []

## One flight, built so the cork passes `target` (hitter-local, player 0 = our side, local == world) at tick `at`.
## `v` is the incoming velocity, `fast` marks an attack in flight (wider window + block logic).
func scene(target: Vector3, feet: Vector3, v: Vector3, at: int, fast: bool) -> Match:
	var m := Match.new(11, 1, true)
	m.is_human = [true, false]
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 2
	var p := target
	var vel := v
	for _i in at:
		vel = Flight.advance(vel, 0.0)
		p -= vel * Flight.DT
	# rewind: start so that after `at` ticks the cork is at target (translation invariant integrator)
	var q := Vector3.ZERO
	var w := v
	for _i in at:
		w = Flight.advance(w, 0.0)
		q += w * Flight.DT
	m.shuttle = target - q
	m.vel = v
	m.ath[0].pos = feet
	m.ath[1].pos = Vector3(0, 0, -4.0 * K)
	m._v2_new_flight("smash" if fast else "clear")
	m.wins[0].incoming(m.flight_id, fast)
	m.ath[0].steps.opponent_contact()
	return m

func run(m: Match, events: Dictionary, ticks := 140, aim := Vector3(0.6, 0, -5.4), jump_at := -1) -> Dictionary:
	var cmd := Command.new()
	var other := Command.new()
	var bind := Binder.new(cmd)
	cmd.aim = aim
	var hits := [0]
	m.hit.connect(func(i, k, s, q, at): hits[0] += int(i == 0))
	var vel_changes := 0
	var swing_at_contact := -1.0
	var lights := []
	var last_vel := m.vel
	for t in ticks:
		cmd.clear_pulses()
		if t == jump_at:
			events.get_or_add(t, []).append(ev_key(KEY_SPACE, true))
		for e: InputEvent in events.get(t, []):
			lights.append_array(bind.feed(e))
		m.tick(cmd, other)
		# a velocity change that the flight integrator alone cannot explain = a stroke
		var drift := Flight.advance(last_vel, m.curve)
		if m.vel.distance_to(drift) > 1e-6 and m.phase == Match.Phase.RALLY and m.last_hitter == 0:
			vel_changes += 1
		last_vel = m.vel
		if swing_at_contact < 0.0 and m.last_hitter == 0 and m.ath[0].swing_hit:
			swing_at_contact = m.ath[0].swing_t        # first tick after the commit: the stroke phase the view will draw
		if m.phase == Match.Phase.POINT or m.phase == Match.Phase.OVER:
			break
	var out := {"m": m, "hits": hits[0], "vel_changes": vel_changes, "lights": lights}
	if swing_at_contact >= 0.0:
		out["swing_at_contact"] = swing_at_contact
	return out

func press_rows(m: Match) -> Array:
	return m.log_rows.filter(func(r): return r.event == "press")

func final_row(m: Match) -> Dictionary:
	var rows := press_rows(m).filter(func(r): return r.status == "hit")
	return rows[0] if not rows.is_empty() else {}

func branch(name: String, btn: String, mod: bool, target: Vector3, feet: Vector3, expect: String, v := Vector3(0, -3.0, 3.0), fast := false, jump := false, hand := "", at := 22, press_t := 6) -> void:
	var m := scene(target, feet, v, at, fast)
	var ev := {}
	var list := []
	if mod:
		list.append(ev_key(KEY_Q, true))
	list.append_array(click(btn))
	ev[press_t] = list
	if mod:
		ev[press_t + 1] = [ev_key(KEY_Q, false)]          # Q may be released straight away: it was read on the press edge
	var r := run(m, ev, 140, Vector3(0.6, 0, -5.4), (at - 17) if jump else -1)
	var row := final_row(m)
	if row.has("contact_tick") and r.has("swing_at_contact"):
		check(absf(float(r.swing_at_contact) - Athlete.SWING_FWD) <= Athlete.DT * 1.01, "%s: racket forward stroke ends on the contact tick (swing_t %.4f vs %.4f)" % [name, r.swing_at_contact, Athlete.SWING_FWD])
	var got: String = row.get("kind", "(none)")
	var ok: bool = got == expect and (hand == "" or row.get("hand", "") == hand)
	check(ok, "%s: %s -> %s%s (got %s/%s)" % [name, btn + ("+Q" if mod else ""), expect, "" if hand == "" else "/" + hand, got, row.get("hand", "")])
	check(r.hits == 1 and r.vel_changes <= 1, "%s: exactly one contact, one velocity change (%d, %d)" % [name, r.hits, r.vel_changes])
	if row.has("press_id"):
		check(int(row.press_id) > 0 and row.binding != "" and row.contact_tick >= row.press_tick, "%s: log row has press id, binding, contact after press" % name)

func test_branches() -> void:
	var G := Vector3(0, 0, 0)
	# ground strokes: target in hitter-local metres, feet 0.42 behind the cork (forward = 0.42)
	branch("clear", "safe", false, Vector3(0.18, 2.00, 4.0), Vector3(0, 0, 4.42), "clear")
	branch("lift", "safe", false, Vector3(0.18, 0.90, 4.0), Vector3(0, 0, 4.42), "lift")
	branch("drop", "soft", false, Vector3(0.18, 2.00, 4.0), Vector3(0, 0, 4.42), "drop")
	branch("net", "soft", false, Vector3(0.18, 1.35, 0.85), Vector3(0, 0, 1.27), "net")
	branch("drive", "attack", false, Vector3(0.18, 1.55, 4.0), Vector3(0, 0, 4.42), "drive")
	branch("smash", "attack", false, Vector3(0.18, 2.05, 4.0), Vector3(0, 0, 4.42), "smash")
	branch("half (attack+Q)", "attack", true, Vector3(0.18, 2.05, 4.0), Vector3(0, 0, 4.42), "half")
	branch("kill", "safe", false, Vector3(0.18, 2.00, 1.0), Vector3(0, 0, 1.42), "kill")
	branch("push", "attack", false, Vector3(0.18, 1.45, 1.0), Vector3(0, 0, 1.42), "push")
	branch("block (soft vs smash)", "soft", false, Vector3(0.18, 1.19, 3.7), Vector3(0, 0, 4.12), "block", Vector3(0, -6, 16), true)
	branch("lift (safe vs smash)", "safe", false, Vector3(0.18, 1.19, 3.7), Vector3(0, 0, 4.12), "lift", Vector3(0, -6, 16), true)
	branch("block keeps priority with Q", "soft", true, Vector3(0.18, 1.19, 3.7), Vector3(0, 0, 4.12), "block", Vector3(0, -6, 16), true)
	branch("cut drop", "soft", true, Vector3(0.18, 2.00, 4.0), Vector3(0, 0, 4.42), "drop")
	branch("cut net", "soft", true, Vector3(0.18, 1.35, 0.85), Vector3(0, 0, 1.27), "net")
	branch("backhand clear", "safe", false, Vector3(-0.70, 1.95, 4.0), Vector3(0, 0, 4.42), "clear", Vector3(0, -3.0, 3.0), false, false, "BH")
	branch("around the head", "safe", false, Vector3(-0.36, 1.95, 4.0), Vector3(0, 0, 4.42), "clear", Vector3(0, -3.0, 3.0), false, false, "ATH", 22, 6)
	branch("jump smash (attack)", "attack", false, Vector3(0.18, 2.60, 4.0), Vector3(0, 0, 4.42), "jump_smash", Vector3(0, -3.0, 3.0), false, true, "", 40, 28)
	branch("jump smash (safe)", "safe", false, Vector3(0.18, 2.60, 4.0), Vector3(0, 0, 4.42), "jump_smash", Vector3(0, -3.0, 3.0), false, true, "", 40, 28)
	branch("half in the air (safe+Q)", "safe", true, Vector3(0.18, 2.60, 4.0), Vector3(0, 0, 4.42), "half", Vector3(0, -3.0, 3.0), false, true, "", 40, 28)

func test_backhand_cut() -> void:
	var m := scene(Vector3(-0.70, 1.95, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	run(m, {6: [ev_key(KEY_Q, true), click("soft")[0]]})
	var row := final_row(m)
	check(row.get("kind", "") == "drop" and row.get("hand", "") == "BH" and row.get("cut", false) == true, "BH + soft + Q = cut drop on the backhand (%s/%s/%s)" % [row.get("kind", ""), row.get("hand", ""), row.get("cut", "")])
	check(Outcome.hit_label({"kind": row.get("kind", ""), "wanted": row.get("wanted", ""), "hand": row.get("hand", ""), "cut": row.get("cut", false)}) == "Ve cắt", "...and the practice label says Ve cắt")

func test_q_pairs() -> void:
	# same pose, same target, same flight; only Q differs
	for pair in [["attack", "smash", "half", Vector3(0.18, 2.05, 4.0), Vector3(0, 0, 4.42)], ["soft", "drop", "drop", Vector3(0.18, 2.00, 4.0), Vector3(0, 0, 4.42)], ["soft", "net", "net", Vector3(0.18, 1.35, 0.85), Vector3(0, 0, 1.27)]]:
		var out := []
		for q in [false, true]:
			var m := scene(pair[3], pair[4], Vector3(0, -3, 3), 22, false)
			var list := []
			if q:
				list.append(ev_key(KEY_Q, true))
			list.append_array(click(pair[0]))
			run(m, {6: list})
			out.append(final_row(m))
		check(out[0].get("kind", "") == pair[1] and out[1].get("kind", "") == pair[2], "Q pair %s: %s / %s" % [pair[0], out[0].get("kind", ""), out[1].get("kind", "")])
		check(not out[0].cut and (out[1].cut == (pair[1] in ["drop", "net"])), "Q pair %s: cut flag follows Q only for drop/net" % pair[0])
		check(out[0].landing != out[1].landing or pair[1] == pair[2] and out[1].cut, "Q pair %s: Q changes the flight" % pair[0])
		check(out[0].q == out[1].q, "Q pair %s: same pose, same quality (only Q differs)" % pair[0])

func test_serves() -> void:
	for pair in [["safe", "high_serve"], ["soft", "short_serve"], ["attack", "flick"]]:
		var m := Match.new(11, 0, true)
		m.is_human = [true, false]
		var cmd := Command.new()
		var other := Command.new()
		var bind := Binder.new(cmd)
		cmd.aim = Vector3(1.0, 0, -5.0)
		var counts := [0, 0]
		m.tossed.connect(func(_i): counts[0] += 1)
		m.hit.connect(func(_i, _k, _s, _q, _a): counts[1] += 1)
		var tossed_at := -1
		for t in 400:
			cmd.clear_pulses()
			var evs := []
			if m.phase == Match.Phase.SERVE and m.timer <= 0.0 and t % 3 == 0 and tossed_at < 0:
				evs = click(pair[0])
				tossed_at = t
			elif m.phase == Match.Phase.TOSS and t - tossed_at == 30 and counts[1] == 0:
				evs = click(pair[0])
			for e: InputEvent in evs:
				bind.feed(e)
			m.tick(cmd, other)
			if m.phase == Match.Phase.RALLY:
				break
		var row := final_row(m)
		check(counts[0] == 1 and counts[1] == 1, "serve %s: one toss, one contact (%d, %d)" % [pair[0], counts[0], counts[1]])
		check(row.get("kind", "") == pair[1], "serve %s -> %s (got %s)" % [pair[0], pair[1], row.get("kind", "")])
		var toss_rows := press_rows(m).filter(func(r): return r.status == "toss")
		check(toss_rows.size() == 1, "serve %s: the toss click is logged as a toss, not a stroke" % pair[0])

func test_awkward() -> void:
	# 1. out of reach: the shuttle passes 3 m away; one press, no stroke, a row with a reason
	var m := scene(Vector3(2.4, 1.0, 3.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	var r := run(m, {6: click("safe")})
	var miss := press_rows(m).filter(func(x): return x.status == "miss")
	check(r.hits == 0 and miss.size() == 1 and miss[0].reason != "", "out of reach: no stroke, one miss row with a reason (%s)" % (miss[0].reason if not miss.is_empty() else "-"))
	# 2. the floor comes first: shuttle already low and about to land
	m = scene(Vector3(0.18, 0.04, 3.0), Vector3(0, 0, 5.9), Vector3(0, -8, 3), 3, false)
	r = run(m, {0: click("safe")})
	var rows := m.log_rows.filter(func(x): return x.event == "press")
	check(r.hits == 0 and rows.size() >= 1 and rows[rows.size() - 1].status in ["miss", "cancelled"], "floor first: no stroke and the press ends as miss/cancelled (%s)" % str(rows.map(func(x): return x.status + ":" + x.reason)))
	var ends := m.log_rows.filter(func(x): return x.event == "flight_end")
	check(ends.size() >= 1, "floor first: the flight still gets its closing row")
	# 3. a key held down is ONE press (echo events and the release produce nothing)
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	var ev := {6: click("safe")}
	for t in range(7, 30):
		ev[t] = [ev_mouse(MOUSE_BUTTON_LEFT, false), ev_key(KEY_E, true, true)]
	r = run(m, ev)
	check(press_rows(m).filter(func(x): return str(x.press_id) != "").size() == 1 and r.hits == 1, "held button: one press id, one stroke")
	# 4. change of mind: safe then soft inside the window = the later soft wins and the first is logged as replaced
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	r = run(m, {6: click("safe"), 9: click("soft")})
	var st := press_rows(m).map(func(x): return x.status)
	check("replaced" in st and "hit" in st and final_row(m).get("kind", "") == "drop", "change of mind: first press replaced, soft played (%s, %s)" % [str(st), final_row(m).get("kind", "")])
	# 4b. soft then safe: the second is refused, not silently dropped
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	r = run(m, {6: click("soft"), 9: click("safe")})
	var rej := press_rows(m).filter(func(x): return x.status == "rejected")
	check(rej.size() == 1 and rej[0].reason == "repeat" and final_row(m).get("kind", "") == "drop", "second different press is rejected with a reason (%s)" % str(rej.map(func(x): return x.reason)))
	# 5. both players press at once: only the receiver can strike; the hitter's press is logged and dies
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	var cmd := Command.new()
	var cmd1 := Command.new()
	var bind := Binder.new(cmd)
	var n := [0]
	m.hit.connect(func(i, k, s, q, at): n[0] += 1)
	for t in 100:
		cmd.clear_pulses()
		cmd1.clear_pulses()
		if t == 6:
			bind.feed(click("safe")[0])
			cmd1.hit = "attack"
			cmd1.hit_src = "bot"
		m.tick(cmd, cmd1)
	var by_player := press_rows(m).map(func(x): return str(x.player) + ":" + x.status + ":" + x.reason)
	check(n[0] == 1 and by_player.has("1:rejected:not_receiver"), "two players press: one stroke, the other press logged (%s)" % str(by_player))
	# 6. stale press: pressed while the opponent still owns the shuttle, nothing survives into the next flight
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 60, false)
	m.last_hitter = 0       # our own flight: pressing now is early
	r = run(m, {2: click("attack")}, 20)
	check(r.hits == 0 and press_rows(m).any(func(x): return x.reason == "not_receiver"), "press during our own flight is rejected and logged")
	# 7. the flight ends without any press: the closing row exists and the sim says so
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	var told := []
	m.v2_outcome.connect(func(p, code, info): told.append(code))
	run(m, {}, 400)
	ends = m.log_rows.filter(func(x): return x.event == "flight_end")
	check(ends.size() >= 1 and ends[0].status == "presses=0" and "no_press" in told, "no press: flight_end row with presses=0 and a no_press outcome (%s)" % str(told))
	# 8. pause drops the pending command and says so
	m = scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 40, false)
	cmd = Command.new()
	bind = Binder.new(cmd)
	for t in 10:
		cmd.clear_pulses()
		if t == 2:
			bind.feed(click("safe")[0])
		m.tick(cmd, Command.new())
	m.v2_cancel_pending(0, "pause")
	check(press_rows(m).any(func(x): return x.status == "cancelled" and x.reason == "pause") and m.wins[0].command == "", "pause: pending command cancelled and logged")
	# 9. rows are coherent: every press id is unique and final-state rows never repeat
	var ids := {}
	var dup := false
	for x in m.log_rows:
		if x.event == "press" and str(x.press_id) != "":
			var k := "%s/%s" % [x.press_id, x.status]
			dup = dup or ids.has(k)
			ids[k] = true
	check(not dup, "no press id logs the same final state twice")

func test_downgrade_is_reported_as_what_happened() -> void:
	# E asks for a smash but the angle is not there: the stroke is a drive. Everything downstream must say drive.
	var m := scene(Vector3(0.18, 1.9, 3.0), Vector3(0, 0, 3.42), Vector3(0, -3, 3), 22, false)
	var told := []
	var kinds := []
	m.v2_outcome.connect(func(p, code, info): if code == "hit": told.append(info))
	m.hit.connect(func(i, k, s, q, at): kinds.append(k))
	run(m, {6: click("attack")}, 140, Vector3(-3.2, 0, 0))
	var row := final_row(m)
	check(row.get("wanted", "") == "smash" and row.get("kind", "") == "drive" and str(row.get("downgrade", "")) == "angle", "attack asked smash, flew drive (%s -> %s, %s)" % [row.get("wanted", ""), row.get("kind", ""), row.get("downgrade", "")])
	check(kinds == ["drive"] and m.stats.smash[0] == 0, "hit signal says drive and the smash counter stays 0 (so no SMASH! pop-up)")
	var shown := Outcome.hit_label(told[0]) if told.size() > 0 else "-"
	check(told.size() == 1 and shown == "Đập → Tạt", "practice label tells both (%s, n=%d)" % [shown, told.size()])

func test_labels() -> void:
	var cases := [
		[{"kind": "block", "wanted": "block", "fast": true}, "Chặn đập"],
		[{"kind": "clear", "wanted": "clear", "hand": "BH"}, "Ve phông"],
		[{"kind": "drop", "wanted": "drop", "hand": "BH", "cut": true}, "Ve cắt"],
		[{"kind": "drop", "wanted": "drop", "cut": true}, "Cắt bỏ nhỏ"],
		[{"kind": "net", "wanted": "net", "cut": true}, "Vê lưới"],
		[{"kind": "clear", "wanted": "clear", "hand": "ATH"}, "Choàng đầu"],
		[{"kind": "kill", "wanted": "kill"}, "Vồ"],
		[{"kind": "push", "wanted": "push"}, "Đẩy"],
		[{"kind": "half", "wanted": "half"}, "Đập giảm lực"],
		[{"kind": "lift", "wanted": "smash"}, "Đập → Nâng cầu"],
	]
	for c in cases:
		check(Outcome.hit_label(c[0]) == c[1], "label %s -> %s (got %s)" % [c[0].kind, c[1], Outcome.hit_label(c[0])])
	check(Outcome.miss_label("behind") == "Cầu sau người" and Outcome.miss_label("reach") == "Ngoài tầm", "miss labels from sim reasons")
	check(Outcome.miss_label("early_or_out_of_reach") == "Hết thời gian chờ", "unknown cause is called a timeout, never 'pressed late'")
	for r in ["behind", "reach", "angle", "speed_or_tape", "trajectory_changed", "skipped_tick", "early_or_out_of_reach", "flight_ended", "serve_angle"]:
		check(not Outcome.miss_label(r).containsn("muộn") and not Outcome.miss_label(r).containsn("trễ"), "no label blames a late press (%s)" % r)

const STATUS := ["hit", "miss", "rejected", "replaced", "cancelled", "toss"]

func test_log_integrity() -> void:
	# a whole AI-vs-AI match with the player-0 side flagged as human: every flight closes, every press ends once
	var m := Match.new(7, 0, true)
	m.is_human = [true, false]
	var a0 := preload("res://src/ai.gd").new(0, "medium", 5)
	var a1 := preload("res://src/ai.gd").new(1, "hard", 9)
	var n := 0
	while m.phase != Match.Phase.OVER and n < 120 * 60 * 20:
		m.tick(a0.think(m), a1.think(m))
		n += 1
	var presses := m.log_rows.filter(func(r): return r.event == "press")
	var ends := m.log_rows.filter(func(r): return r.event == "flight_end")
	check(ends.size() > 10 and presses.size() > 10, "match logged %d presses, %d flight rows" % [presses.size(), ends.size()])
	check(presses.all(func(r): return r.status in STATUS), "every press row has a known final status")
	var flights := {}
	for r in ends:
		flights[r.flight_id] = flights.get(r.flight_id, 0) + 1
	check(flights.values().all(func(c): return c == 1), "exactly one closing row per flight")
	check(flights.size() == m.flight_id - (1 if m.flight_open else 0), "no flight is left without a closing row (%d rows, %d flights)" % [flights.size(), m.flight_id])
	var final_per_press := {}
	var twice := false
	for r in presses:
		if r.status in ["hit", "miss", "replaced", "cancelled"]:
			twice = twice or final_per_press.has(r.press_id)
			final_per_press[r.press_id] = true
	check(not twice, "no accepted press ends twice")
	var hits := presses.filter(func(r): return r.status == "hit")
	check(hits.all(func(r): return r.kind != "" and r.hand != "" and int(r.contact_tick) >= int(r.press_tick) and r.reach_radius is float), "hit rows carry kind, hand, contact >= press, reach radius")
	var misses := presses.filter(func(r): return r.status == "miss")
	check(misses.all(func(r): return r.reason != ""), "miss rows carry a reason")
	var csv := Telemetry.to_csv(m.log_rows)
	var lines: Array = Array(csv.strip_edges().split("\n"))
	var cols := Telemetry.COLUMNS.size()
	check(lines.all(func(l): return l.split(",").size() == cols), "every CSV line has %d columns" % cols)
	var f := FileAccess.open("res://docs/v2/sample-log.csv", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines.slice(0, 160)) + "\n")

func test_one_hit_per_flight_stress() -> void:
	# mash every binding for 100 ticks across a flight: still one stroke, every press accounted for
	var m := scene(Vector3(0.18, 2.0, 4.0), Vector3(0, 0, 4.42), Vector3(0, -3, 3), 22, false)
	var ev := {}
	for t in range(4, 90):
		ev[t] = click(["safe", "soft", "attack"][t % 3])
	var r := run(m, ev)
	var accounted := press_rows(m).size()
	check(r.hits == 1 and r.vel_changes <= 1, "mashing: one stroke (%d), one velocity change (%d)" % [r.hits, r.vel_changes])
	check(accounted >= 80, "mashing: %d presses all have a row" % accounted)

func _initialize() -> void:
	test_branches()
	test_backhand_cut()
	test_q_pairs()
	test_serves()
	test_awkward()
	test_downgrade_is_reported_as_what_happened()
	test_labels()
	test_log_integrity()
	test_one_hit_per_flight_stress()
	print("v2 paths checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)
