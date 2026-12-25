extends RefCounted
## One tick of intent. Humans, the AI (and later network peers) all drive an Athlete through this.
var move := Vector2.ZERO      # world X / world Z, length <= 1
var aim := 0.0                # sideways aim: -1 left ... +1 right, seen from behind the hitter
# pulses, one per press edge (latched by the input layer until a tick consumes them)
var jump_press := false
var dive := false             # Shift + direction
var hit := ""                 # "safe" (left / J) | "soft" (right / K) | "attack" (E)
var hit_mod := false          # Q state AT THE PRESS EDGE (latched with the pulse, never polled later)
var hit_src := ""             # which input made the pulse: LMB / RMB / J / K / E (telemetry only)

func clear_pulses() -> void:
	jump_press = false
	dive = false
	hit = ""
	hit_mod = false
	hit_src = ""
