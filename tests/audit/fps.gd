extends "res://tests/audit/common.gd"
## Lunge (V2) / dive (V1) activations, counted on EVERY physics tick of press, hold, release and recovery.
##   godot --headless --fixed-fps 30 --path . --script tests/audit/fps.gd -- --fps=30 [--v1|--v2]
## "old_window" repeats what the previous harness did (only the 48 ticks after release) for comparison.

const HOLD := 48
const RECOVERY := 96
const OLD_WINDOW := 48
const PHASES := ["press", "hold", "release", "recovery"]

var phase := ""
var recovery_tick := 0
var active_before := false
var old_before := false
var found := {}
var old_found := 0
var sampled := 0
var failed := 0

func _initialize() -> void:
	_run()

func _sample() -> void:
	if phase == "":
		return
	var a = game.m.ath[0]
	var active: bool = (a.steps.burst > 0) if game.v2 else a.dive_t > 0.0
	sampled += 1
	if active and not active_before:
		found[phase] += 1
	active_before = active
	if phase == "recovery":
		recovery_tick += 1
		if recovery_tick <= OLD_WINDOW:
			old_found += int(active and not old_before)
			old_before = active

## One scenario on a fresh match: each entry of `presses` is the set of keys held together.
func scenario(name: String, presses: Array, expected: int) -> void:
	game.start_play()
	await ticks(120)
	found = {"press": 0, "hold": 0, "release": 0, "recovery": 0}
	old_found = 0
	sampled = 0
	active_before = false
	var started := Engine.get_physics_frames()
	var travelled := []
	for keys: Array in presses:
		var p0: Vector3 = game.m.ath[0].pos
		recovery_tick = 0
		old_before = false
		for k: int in keys:
			key(k, true)
		phase = "press"
		await ticks(1)
		phase = "hold"
		await ticks(HOLD - 1)
		phase = "release"
		for k: int in keys:
			key(k, false)
		await ticks(1)
		phase = "recovery"
		await ticks(RECOVERY)
		travelled.append(snappedf(game.m.ath[0].pos.distance_to(p0), 0.01))
	phase = ""
	var total := 0
	for p: String in PHASES:
		total += found[p]
	var all_ticks := Engine.get_physics_frames() - started
	var ok := total == expected and sampled == presses.size() * (1 + HOLD - 1 + 1 + RECOVERY)
	failed += int(not ok)
	print("FPS fps=%s config=%s v2=%s scenario=%s expected=%d activations=%d by_phase=%s old_window=%d ticks_sampled=%d ticks_elapsed=%d dist=%s %s" % [
		arg("fps", "?"), config(), game.v2, name, expected, total, JSON.stringify(found), old_found, sampled, all_ticks, str(travelled), "ok" if ok else "FAIL"])

func _run() -> void:
	await boot()
	sampler.on_physics = _sample
	await scenario("wasd_D_A_W_S", [[KEY_D], [KEY_A], [KEY_W], [KEY_S]], 0)
	# positive control: exactly one Lunge / Dive must be seen, or the counter proves nothing
	await scenario("control_one_activation", [[KEY_D, KEY_SHIFT]] if game.v2 else [[KEY_D, KEY_Q]], 1)
	quit(1 if failed > 0 else 0)
