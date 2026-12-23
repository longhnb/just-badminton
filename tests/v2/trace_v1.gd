extends SceneTree
## Trace the REAL v1 input->contact->velocity path, tick by tick, for a jump-smash defence.
## godot --headless --path <repo> --script <this>
const Match = preload("res://src/match_sim.gd")
const Flight = preload("res://src/flight.gd")
const Command = preload("res://src/command.gd")
const Athlete = preload("res://src/athlete.gd")
const Shots = preload("res://src/shots.gd")
const Court = preload("res://src/court.gd")
const K := Court.K

func setup(recv_x: float) -> Match:
	var m := Match.new(11, 1)          # server = far player (1), we are player 0 (near, side +1)
	m.phase = Match.Phase.RALLY
	m.last_hitter = 1
	m.rally = 2
	m.ath[0].pos = Vector3(recv_x * K, 0, 3.45 * K)
	m.ath[1].pos = Vector3(0, 0, -4.0 * K)
	# opponent jump smash: contact (0, 2.88, -4K) -> lands (0, 0, +4.5K)
	var sh := Vector3(0, 2.88, -4.0 * K)
	var r := Shots.shoot("smash", sh, {"cursor": Vector3(0, 0, 4.5 * K), "side": -1.0, "c": 1.0, "q": 1.0, "stroke": "fore",
		"airborne": true, "serving": false, "serve_sign": 1.0, "rel_x": 0.001, "shift": Vector3.ZERO})
	m.shuttle = sh
	m.vel = r.v
	m.prev_d = [INF, INF]
	return m

## press mouse at tick `tp`, release `hold` ticks later; keys held = none. Returns log.
func run(recv_x: float, tp: int, hold: int, verbose: bool) -> Dictionary:
	var m := setup(recv_x)
	var h := Command.new()
	var o := Command.new()
	h.aim = Vector3(1.5, 0, -4.5)
	var res := {"hit": false, "tick": -1, "kind": "", "why": "no contact"}
	var first_in_reach := -1
	var last_in_reach := -1
	for t in 130:
		h.clear_pulses()
		if t == tp:
			h.swing_press = true
		h.swing_down = t >= tp and t < tp + hold
		if t == tp + hold:
			h.swing_release = true
		var a: Athlete = m.ath[0]
		var pre := m.vel
		m.tick(h, o)
		var inr := m.in_reach(0)
		if inr:
			if first_in_reach < 0: first_in_reach = t
			last_in_reach = t
		if verbose and t >= tp - 1 and t <= tp + hold + 16:
			print("t=%3d in=%s cmd[press=%s down=%s rel=%s] charge=%.2f swinging=%s swing_t=%.3f hit=%s recover=%.2f | shuttle=(%.2f,%.2f,%.2f) v=(%.1f,%.1f,%.1f) d_strike=%.2f" % [
				t, "Y" if inr else "-", h.swing_press, h.swing_down, h.swing_release, a.swing_charge, a.swinging, a.swing_t, a.swing_hit, a.recover,
				m.shuttle.x, m.shuttle.y, m.shuttle.z, m.vel.x, m.vel.y, m.vel.z, m.shuttle.distance_to(a.strike_point())])
		if m.last_hitter == 0 and not res.hit:
			res = {"hit": true, "tick": t, "kind": a.last_kind, "why": "", "v_before": pre, "v_after": m.vel}
		if m.phase == Match.Phase.POINT or m.shuttle.y <= 0.0:
			break
	res["reach"] = [first_in_reach, last_in_reach]
	return res

func _initialize() -> void:
	var ok := []
	var info := {}
	for tp in range(0, 71):
		var r := run(0.25, tp, 6, false)
		info[tp] = r
		if r.hit: ok.append(tp)
	print("SWEEP v1: smash from (0,2.88,-4.8) -> (0,0,5.4); receiver x=0.3, z=4.14; tap = press then release 6 ticks (50 ms) later")
	print("hits at press ticks: ", ok, "  => ", ok.size(), "/71 press timings")
	print("shuttle in reach (ticks): ", info[0].reach)
	print("kinds: ", ok.map(func(t): return info[t].kind))
	print("")
	var miss_tp := 2
	print("=== MISS: press t=%d release t=%d (swing window closes before shuttle in reach) ===" % [miss_tp, miss_tp + 6])
	print("RESULT ", run(0.25, miss_tp, 6, true))
	print("")
	var hit_tp: int = ok[ok.size() / 2]
	print("=== BLOCK/RETURN: press t=%d release t=%d ===" % [hit_tp, hit_tp + 6])
	print("RESULT ", run(0.25, hit_tp, 6, true))
	quit()
