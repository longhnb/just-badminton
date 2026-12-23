extends SceneTree
## gameplay_v2 through the real Match (same Command the human and the AI use).
## godot --headless --path . --script tests/v2/sim.gd
const Match = preload("res://src/match_sim.gd")
const AI = preload("res://src/ai.gd")
const Command = preload("res://src/command.gd")
const Athlete = preload("res://src/athlete.gd")
const Court = preload("res://src/court.gd")
const R = preload("res://src/v2/rig.gd")
const Solver = preload("res://src/v2/solver.gd")
const Telemetry = preload("res://src/v2/telemetry.gd")
const K := Court.K
var fails := 0
var checks := 0
var last_reason := ""
var hits_by := [0, 0]

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ", what)

## Opponent (far side) has just jump-smashed from (0, 2.88, -4.8) to (0, 0, +5.4); we are the near player.
func smash_scene(recv_x := 0.3) -> Match:
	var m := Match.new(11, 1, true)
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 2
	m.ath[0].pos = Vector3(recv_x, 0, 3.45 * K)
	m.ath[1].pos = Vector3(0, 0, -4.0 * K)
	var shot := Solver.solve(Vector3(0, 2.88, 4.0 * K), Vector3(0, 0, -4.5 * K), "jump_smash")
	m.shuttle = Vector3(0, 2.88, -4.0 * K)
	m.vel = Vector3(-shot.v.x, shot.v.y, -shot.v.z)
	m.flight_id += 1
	m.wins[0].incoming(m.flight_id, true)
	m.ath[0].steps.opponent_contact()
	return m

## press `hit` at tick `at`, run until our contact or the shuttle is dead. Returns {hit, tick, kind, v}
func defend(at: int, hit: String, recv_x := 0.3, mod := false) -> Dictionary:
	var m := smash_scene(recv_x)
	var h := Command.new()
	var o := Command.new()
	h.aim = Vector3(1.5, 0, -4.5 * K)
	var contacts := 0
	var res := {"hit": false, "tick": -1, "kind": "", "m": m}
	for t in 120:
		h.clear_pulses()
		h.hit_mod = mod
		if t == at:
			h.hit = hit
		var before := m.last_hitter
		m.tick(h, o)
		if m.last_hitter == 0 and before != 0:
			contacts += 1
			res = {"hit": true, "tick": t, "kind": m.ath[0].last_kind, "v": m.vel, "m": m}
		if m.phase == Match.Phase.POINT:
			break
	res["contacts"] = contacts
	return res

func test_flag_and_rig() -> void:
	check(R.SHOULDER_Y == Athlete.SHOULDER_Y, "rig shoulder equals the athlete's")
	check(not Match.new(11, 0).gameplay_v2, "flag is off by default")
	# flag off: the new Command fields do nothing and the hold/release swing still works
	var m := Match.new(11, 0)
	var h := Command.new()
	h.hit = "safe"
	for i in 200:
		m.tick(h, Command.new())
	check(m.phase == Match.Phase.SERVE, "flag off: Command.hit is ignored (no toss)")

func test_one_press_one_contact() -> void:
	var r := defend(25, "soft")
	check(r.hit and r.kind == "block", "soft vs smash is a block (got %s)" % r.kind)
	check(r.contacts == 1, "exactly one contact per flight")
	check(r.v.z < 0.0, "returned towards the far side")
	# spamming: ten presses in the same flight are one stroke at most
	var m := smash_scene()
	var h := Command.new()
	var o := Command.new()
	var n := 0
	var prev := -1
	for t in 100:
		h.clear_pulses()
		if t >= 20 and t < 40:
			h.hit = "soft"
		m.tick(h, o)
		if m.last_hitter == 0 and prev != 0:
			n += 1
		prev = m.last_hitter
	check(n == 1, "20 presses in a row still make one stroke (%d)" % n)

func test_stale_command_dies() -> void:
	# we press attack while the opponent is still serving; the held intent must not fire on their serve
	var m := Match.new(11, 1, true)
	var h := Command.new()
	var o := Command.new()
	var served := false
	for t in 400:
		h.clear_pulses()
		if t == 30:
			h.hit = "attack"
		o.clear_pulses()
		if m.phase == Match.Phase.SERVE and m.timer <= 0.0 and not served:
			o.hit = "soft"
			served = true
		elif m.phase == Match.Phase.TOSS and t % 5 == 0:
			o.hit = "soft"
		m.tick(h, o)
		if m.phase == Match.Phase.RALLY and m.last_hitter == 1:
			break
	check(m.phase == Match.Phase.RALLY and m.last_hitter == 1, "opponent served")
	hits_by = [0, 0]
	m.hit.connect(func(i, k, s, q, at): hits_by[i] += 1)
	for t in 20:
		h.clear_pulses()
		m.tick(h, o)
	check(hits_by[0] == 0, "a press from before their serve did not carry over")

func test_serve() -> void:
	var m := Match.new(11, 0, true)
	var h := Command.new()
	var o := Command.new()
	for i in 90:
		m.tick(h, o)
	h.aim = Vector3(m.serve_target_sign * 1.3, 0, -3.0)
	h.hit = "soft"
	m.tick(h, o)
	h.clear_pulses()
	check(m.phase == Match.Phase.TOSS, "first press tosses")
	for i in 30:
		m.tick(h, o)
	h.hit = "soft"
	m.tick(h, o)
	h.clear_pulses()
	for i in 40:
		m.tick(h, o)
	check(m.phase == Match.Phase.RALLY and m.last_hitter == 0, "second press serves (phase %d)" % m.phase)
	check(m.ath[0].last_kind == "serve_short", "right click = short serve (%s)" % m.ath[0].last_kind)
	var done := false
	for i in 600:
		m.tick(h, o)
		if m.phase == Match.Phase.POINT:
			done = true
			break
	check(done and m.score[0] == 1, "legal short serve scores when unreturned %s %s" % [str(m.score), m.message])
	# all three serves are legal from both sides
	for cmdn in ["safe", "soft", "attack"]:
		for first in [0, 1]:
			var s := Match.new(11, first, true)
			var c0 := Command.new()
			var c1 := Command.new()
			var sv: Command = [c0, c1][first]
			for i in 90:
				s.tick(c0, c1)
			sv.aim = Vector3(s.serve_target_sign * 1.5, 0, -s.ath[first].side * 4.0)
			sv.hit = cmdn
			s.tick(c0, c1)
			sv.clear_pulses()
			for i in 40:
				s.tick(c0, c1)
			sv.hit = cmdn
			s.tick(c0, c1)
			sv.clear_pulses()
			last_reason = ""
			s.scored.connect(func(w, r): last_reason = r)
			for i in 600:
				s.tick(c0, c1)
				if s.phase == Match.Phase.POINT:
					break
			check(last_reason == "SERVICE IN", "serve %s from player %d is legal (%s)" % [cmdn, first, last_reason])

func state_hash(m: Match) -> String:
	return "%s|%s|%s|%d|%s" % [str(m.shuttle), str(m.ath[0].pos), str(m.ath[1].pos), m.rally, str(m.score)]

func test_determinism_and_ai() -> void:
	var out := []
	for rep in 2:
		var m := Match.new(11, 0, true)
		var a0 := AI.new(0, "medium", 5)
		var a1 := AI.new(1, "hard", 9)
		var n := 0
		while m.phase != Match.Phase.OVER and n < 120 * 60 * 20:
			m.tick(a0.think(m), a1.think(m))
			n += 1
		out.append(state_hash(m) + "|" + str(n) + "|" + str(m.log_rows.size()))
		check(m.phase == Match.Phase.OVER, "AI v2 match finishes")
	check(out[0] == out[1], "same inputs -> same match (%s)" % out[0])
	# difficulty ladder survives the new controls
	var rows := {}
	for pair in [["novice", "easy"], ["novice", "medium"], ["novice", "hard"]]:
		var w := 0
		var l := 0
		for sd in [21, 22, 23]:
			var m := Match.new(11, 0, true)
			var a0 := AI.new(0, pair[0], sd)
			var a1 := AI.new(1, pair[1], sd + 5)
			var n := 0
			while m.phase != Match.Phase.OVER and n < 120 * 60 * 20:
				m.tick(a0.think(m), a1.think(m))
				n += 1
			w += m.score[0]
			l += m.score[1]
		rows[pair[1]] = [w, l]
	print("novice points vs easy/medium/hard (v2): ", rows)
	var share := func(k): return float(rows[k][0]) / float(maxi(1, rows[k][0] + rows[k][1]))
	check(share.call("easy") > share.call("medium") and share.call("medium") >= share.call("hard"), "ladder: easy > medium >= hard for the same casual player")

func test_telemetry() -> void:
	var r := defend(25, "soft")
	var rows: Array = r.m.log_rows
	var presses := rows.filter(func(x): return x.event == "press" and x.status == "hit")
	check(presses.size() >= 1 and presses[0].kind == "block", "a hit writes a press row with status hit")
	var csv := Telemetry.to_csv(rows)
	check(csv.begins_with("event,match_id,flight_id,press_id,actor,player,tick,binding,cmd,modifier,assist,status,reason,"), "csv header")
	var late := defend(3, "soft")          # too early for the window: it must be explained
	if not late.hit:
		var why := ""
		for row in late.m.log_rows:
			if row.event == "press" and row.status == "miss":
				why = row.reason
		check(why != "", "a miss always carries a reason (%s)" % why)

func _initialize() -> void:
	test_flag_and_rig()
	test_one_press_one_contact()
	test_stale_command_dies()
	test_serve()
	test_telemetry()
	test_determinism_and_ai()
	print("v2 sim checks=%d failed=%d" % [checks, fails])
	quit(1 if fails else 0)
