extends RefCounted
## The ONE place where the reference model (regulation-court metres, human shoulders)
## is converted to this game (court scaled horizontally by Court.K, chibi characters).
## Change a number here, never inside steps/stroke/window.
const Court = preload("res://src/court.gd")
const Flight = preload("res://src/flight.gd")

const K := Court.K
const H := Flight.DT

# --- body (local metres). Shoulder height is the existing chibi's, so the approved art is untouched.
const SHOULDER_Y := 0.95        # == Athlete.SHOULDER_Y (asserted in tests/sim.gd; no preload: cycle)
const NATURAL_REACH := 1.12      # shoulder -> racket centre without leaning (reference model value)
const REACH_MAX := 1.18          # after the lean below (reference model value)
const REACH_MIN := 0.145
const LEAN := 0.125

# --- dive save (Shift): fly, lie on the floor, get up
const DIVE_GRACE := 8          # ticks (67 ms) a Shift pressed with no direction waits for one
const DIVE_TICKS := 48         # 0.40 s in the air
const DOWN_TICKS := 60         # 0.50 s on the floor, cannot hit
const GETUP_TICKS := 26        # 0.22 s at about half speed
const DIVE_SPEED := 8.2        # m/s at take-off
const DIVE_DRAG := 9.0         # m/s^2 while flying
const SLIDE_BRAKE := 22.0      # m/s^2 once on the floor
const DIVE_STRETCH := 0.55     # the flying shoulder is this far ahead of the feet, along the dive
const DIVE_SHOULDER_Y := 0.45  # and this high
const DIVE_NET_GAP := 1.1      # a dive at the net stops its feet this far short, so the head does not go through

# --- court
const NET_ZONE := 1.65 * K       # "near the net": contact within this of the tape
const SERVE_MAX_Y := 1.15

# --- timing (ticks at 120 Hz)
const WINDOW := 24               # 200 ms
const WINDOW_ASSIST := 39        # 325 ms after an attack
const LOCK := 4                  # ~33 ms
const TOL_EASY := 0.115
const TOL_NORMAL := 0.075

# --- assist off: what a poor contact can cost (q = contact quality, aim in [-1, 1])
const RISK_AIM := 0.85           # aiming closer to a side or back line than this ...
const RISK_LINE_Q := 0.72        # ... below this quality can miss the court
const RISK_NET_Q := 0.65         # below this a net shot or kill is never turned into a lift
const TAPE_SAG := 0.5            # and loses this many metres of net clearance per point of quality under it

# --- net cord: a shuttle meeting the tape this close, with this much pace, rolls over
const CORD_BELOW := 0.035        # m under the top of the net
const CORD_ABOVE := 0.015        # m over it
const CORD_PACE := 3.5           # m/s towards the other side

# --- locomotion (m/s, m/s^2)
const RUN_FWD := 5.8
const RUN_BACK := 4.55
const ACCEL := 42.0
const BRAKE := 59.0
const AIR_ACCEL := 7.0
const JUMP_V := 4.55
const GRAV := 15.0

## Aim helpers: the cursor's floor point (world) -> (x, depth) in [-1, 1], hitter-local.
static func aim_vec(world_aim: Vector3, side: float) -> Vector2:
	var lx := world_aim.x * side
	var lz := world_aim.z * side
	return Vector2(clampf(lx / Court.HALF_W, -1.0, 1.0), clampf((-lz - 3.35 * K) / (3.35 * K), -1.0, 1.0))

static func to_local(p: Vector3, side: float) -> Vector3:
	return Vector3(p.x * side, p.y, p.z * side)

## world kind names the rest of the game (sfx, HUD, labels) already knows
const GAME_KIND := {"high_serve": "serve_long", "short_serve": "serve_short", "flick": "serve_long",
	"half": "half_smash", "jump_smash": "smash"}
static func game_kind(k: String) -> String:
	return GAME_KIND.get(k, k)
