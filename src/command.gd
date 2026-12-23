extends RefCounted
## One tick of intent. Humans, the AI (and later network peers) all drive an Athlete through this.
var move := Vector2.ZERO      # world X / world Z, length <= 1
var key := Vector2.ZERO       # raw WASD at this instant (world X / world Z): shapes the shot
var aim := Vector3.ZERO       # world point the shot should land on
var sprint := false
var swing_down := false
var jump_down := false
# pulses (latched by the input layer until a tick consumes them)
var swing_press := false
var swing_release := false
var jump_press := false
var jump_release := false
var dive := false
var dive_dir := Vector2.ZERO
# gameplay_v2 (one pulse per press edge; the mouse button hold/release model is not used)
var hit := ""             # "safe" (left / J) | "soft" (right / K) | "attack" (E)
var hit_mod := false      # Q state AT THE PRESS EDGE (latched with the pulse, never polled later)
var hit_src := ""         # which input made the pulse: LMB / RMB / J / K / E (telemetry only)
var lunge := false        # Shift + direction

func clear_pulses() -> void:
	swing_press = false
	swing_release = false
	jump_press = false
	jump_release = false
	dive = false
	hit = ""
	hit_mod = false
	hit_src = ""
	lunge = false
