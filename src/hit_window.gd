extends RefCounted
## ONE pending command per player. Press once on the edge, plan the contact by forecasting feet
## and shuttle with the same integrators as the match, lock ~33 ms before, hit only at the planned tick.
const S = preload("res://src/stroke.gd")
const Solver = preload("res://src/solver.gd")
const M = preload("res://src/steps.gd")
const R = preload("res://src/rig.gd")
var window := R.WINDOW
var window_assist := R.WINDOW_ASSIST
var lock_ticks := R.LOCK
var hand := 1
var guard := -1
var _ghost := M.new()      # the body the forecast walks forward
var command := ""
var modifier := false
var pressed := -1
var deadline := -1
var plan := {}
var claimed := false
var incoming_attack := false
var last_error := ""
var locked_aim := Vector2.ZERO
var locked_at := -1
var relaxed := true          # assist: wider window after an attack, looser contact tolerance, safe strokes

## Call once for each NEW incoming flight, never per input.
func incoming(id: int, attack: bool) -> void:
	if id <= guard:
		return
	guard = id
	command = ""
	plan = {}
	claimed = false
	incoming_attack = attack
	last_error = ""
	pressed = -1
	locked_at = -1

## Why a press would be refused right now ("" = it would be accepted). No side effects.
func reject_reason(t: int, id: int, cmd: String) -> String:
	if cmd not in ["safe", "soft", "attack"]:
		return "bad_command"
	if id != guard or id < 0:
		return "stale_flight"
	if claimed:
		return "already_hit"
	if not plan.is_empty():
		return "contact_locked"
	if command != "":
		if cmd != "soft" or command == "soft":
			return "repeat"
		if t > deadline:
			return "after_deadline"
	return ""

func press(t: int, id: int, cmd: String, mod := false) -> bool:
	if reject_reason(t, id, cmd) != "":
		return false
	if command == "":
		last_error = ""
		pressed = t
		deadline = t + (maxi(window, window_assist) if incoming_attack and relaxed else window)
	command = cmd
	modifier = mod
	return true

## The shuttle changed course mid-flight (net cord): a locked contact was for the old path, and it is
## no longer a fast ball. A press already made stays, with its deadline.
func deflected() -> void:
	plan = {}
	locked_at = -1
	incoming_attack = false

## Drop a pending command (pause, focus loss, end of the flight). Returns whether there was one.
func cancel() -> bool:
	var had := command != ""
	command = ""
	plan = {}
	return had

## A shuttle too quick for a full swing (hitter-local velocity): only the quick strokes are on.
func is_fast(v: Vector3) -> bool:
	return incoming_attack or (v.z > 12 and v.y < -1.6)

func preview(t: int, m: M, stick: Vector2, p: Vector3, v: Vector3) -> Dictionary:
	_ghost.copy_from(m)
	var best := {}
	var score := -INF
	for k in range(deadline - t + 1):
		if p.z > 0.04:
			var s := S.pose(_ghost, p, hand, t + k - pressed >= 9)
			if s.error == "":
				var speed_def := is_fast(v)
				var cost := absf(s.front - 0.42) * 0.26 + k * 0.006
				cost += maxf(0, 0.65 - p.y) * 0.92
				if not speed_def:
					cost += maxf(0.0, 5.0 - (t + k - pressed)) * 0.038
					if command == "attack" and p.y >= 1.86 and not s.high:
						cost += 0.24
				var merit: float = s.q - cost
				if merit > score:
					score = merit
					best = {"at": t + k, "pose": s, "fast": speed_def}
			else:
				last_error = s.error
		var nv := Solver.advance(v)
		var next := p + nv * Solver.H
		if Solver.segment(p, next):
			break
		p = next
		v = nv
		_ghost.tick(stick)
	return best

func done(reason: String) -> Dictionary:
	command = ""
	plan = {}
	last_error = reason
	claimed = reason == ""
	return {"state": "miss", "reason": reason}

## Tick AFTER locomotion and BEFORE advancing the shuttle. A plan is animation data only.
func tick(t: int, id: int, m: M, stick: Vector2, p: Vector3, v: Vector3, aim: Vector2, service_side := 0) -> Dictionary:
	if id != guard or command == "":
		return {"state": "idle"}
	if plan.is_empty():
		var candidate := preview(t, m, stick, p, v)
		if candidate.is_empty():
			if t >= deadline:
				return done("early_or_out_of_reach" if last_error == "" else last_error)
			return {"state": "waiting"}
		if candidate.at > t + lock_ticks:
			return {"state": "prepare", "candidate": candidate}
		plan = candidate
		locked_aim = aim
		locked_at = t
	if t < plan.at:
		return {"state": "locked", "plan": plan}
	if t > plan.at:
		return done("skipped_tick")
	var s := S.pose(m, p, hand, t - pressed >= 9)
	if s.error != "":
		return done(s.error)
	var tol := R.TOL_EASY if relaxed else R.TOL_NORMAL
	if plan.pose.point.distance_to(p) > tol:
		return done("trajectory_changed")
	var prep := clampf(float(t - pressed) / (3.0 if plan.fast else 8.0), 0.0, 1.0)
	s.q = clampf(s.q - (1.0 - prep) * 0.14, 0.3, 1.0)
	var shot := S.launch(s, command, modifier, locked_aim, plan.fast, service_side, relaxed)
	if not shot.ok:
		return done(shot.reason)
	shot["reach_error"] = plan.pose.point.distance_to(p)
	shot["aim_x"] = locked_aim.x
	shot["aim_y"] = locked_aim.y
	shot["state"] = "hit"
	shot["id"] = id
	shot["delay"] = t - pressed
	shot["cmd"] = command
	shot["fast"] = plan.fast
	shot["pressed"] = pressed
	shot["locked_at"] = locked_at
	shot["at"] = t
	done("")
	return shot
