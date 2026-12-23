extends SceneTree
## Before/after on the SAME shuttle: a jump smash (0,2.88,-4.8) -> (0,0,+5.4), receiver at (0.3, 0, 4.14).
## For every press tick 0..60 and each input style, what does the player get back?
## godot --headless --path . --script tests/v2/compare.gd -- --out=docs/v2/compare-smash-defence.csv
const Match = preload("res://src/match_sim.gd")
const Command = preload("res://src/command.gd")
const Court = preload("res://src/court.gd")
const Flight = preload("res://src/flight.gd")
const Solver = preload("res://src/v2/solver.gd")
const K := Court.K

func scene(v2: bool) -> Match:
	var m := Match.new(11, 1, v2)
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 2
	m.ath[0].pos = Vector3(0.3, 0, 3.45 * K)
	m.ath[1].pos = Vector3(0, 0, -4.0 * K)
	var shot := Solver.solve(Vector3(0, 2.88, 4.0 * K), Vector3(0, 0, -4.5 * K), "jump_smash")
	m.shuttle = Vector3(0, 2.88, -4.0 * K)
	m.vel = Vector3(-shot.v.x, shot.v.y, -shot.v.z)
	if v2:
		m.flight_id += 1
		m.wins[0].incoming(m.flight_id, true)
		m.ath[0].steps.opponent_contact()
	return m

## style: v1_tap (release 6 ticks after press), v1_hold (release after 30), v2_left / v2_right / v2_attack
func run(style: String, press: int) -> Dictionary:
	var v2 := style.begins_with("v2")
	var m := scene(v2)
	var h := Command.new()
	var o := Command.new()
	h.aim = Vector3(1.5, 0, -4.5 * K)
	var hold := 6 if style == "v1_tap" else 30
	var out := {"returned": 0, "contact_tick": -1, "kind": "", "speed": 0.0, "lands": "", "ok_return": 0}
	for t in 140:
		h.clear_pulses()
		if v2:
			if t == press:
				h.hit = {"v2_left": "safe", "v2_right": "soft", "v2_attack": "attack"}[style]
		else:
			if t == press:
				h.swing_press = true
			h.swing_down = t >= press and t < press + hold
			if t == press + hold:
				h.swing_release = true
		var before := m.last_hitter
		m.tick(h, o)
		if m.last_hitter == 0 and before != 0:
			var l := Flight.landing(m.shuttle, m.vel)
			var inside: bool = l.pos.z < 0.0 and absf(l.pos.x) <= Court.HALF_W and absf(l.pos.z) <= Court.HALF_L and l.net_y >= Court.NET_H
			out = {"returned": 1, "contact_tick": t, "kind": m.ath[0].last_kind, "speed": snappedf(m.vel.length(), 0.01),
				"lands": "%.2f/%.2f" % [l.pos.x, l.pos.z], "ok_return": 1 if inside else 0}
			break
		if m.phase == Match.Phase.POINT:
			break
	return out

func _initialize() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			path = a.substr(6)
	var lines := PackedStringArray(["engine_input,press_tick,returned,contact_tick,kind,speed_mps,lands_x_z,legal_return"])
	var summary := {}
	for style in ["v1_tap", "v1_hold", "v2_left", "v2_right", "v2_attack"]:
		var n_ret := 0
		var n_legal := 0
		var kinds := {}
		var first := -1
		var last := -1
		for p in 61:
			var r := run(style, p)
			lines.append("%s,%d,%d,%d,%s,%s,%s,%d" % [style, p, r.returned, r.contact_tick, r.kind, r.speed, r.lands, r.ok_return])
			if r.returned == 1:
				n_ret += 1
				n_legal += r.ok_return
				kinds[r.kind] = kinds.get(r.kind, 0) + 1
				if first < 0: first = p
				last = p
		summary[style] = {"returned": n_ret, "legal": n_legal, "first": first, "last": last, "kinds": kinds}
		print("%-9s returned %2d/61  legal-return %2d  press ticks %d..%d  kinds %s" % [style, n_ret, n_legal, first, last, kinds])
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		print("wrote ", path)
	quit()
