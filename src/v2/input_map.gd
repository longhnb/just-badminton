extends RefCounted
## gameplay_v2 input adapter: the ONE place that turns InputEvents into Command pulses and into the key
## lights of the on-screen overlay. game.gd and the tests both go through it, so what the overlay shows
## and what the game receives cannot drift apart.
##
## Bindings mirror game.gd's polling (`Input.is_key_pressed(KEY_W)` is keycode based, not physical), so on
## an AZERTY keyboard the tile "W" lights for the key the game really treats as W.

## key -> overlay tile
const TILE := {
	KEY_W: "W", KEY_UP: "W", KEY_A: "A", KEY_LEFT: "A", KEY_S: "S", KEY_DOWN: "S", KEY_D: "D", KEY_RIGHT: "D",
	KEY_SHIFT: "Shift", KEY_SPACE: "Space", KEY_E: "E", KEY_Q: "Q", KEY_J: "L", KEY_K: "R",
}
## hit pulse by key (the mouse buttons are handled below)
const HIT_KEY := {KEY_J: "safe", KEY_K: "soft", KEY_E: "attack"}
const HIT_SRC := {KEY_J: "J", KEY_K: "K", KEY_E: "E"}

var cmd: RefCounted
var q_held := false

func _init(c: RefCounted = null) -> void:
	cmd = c

## The pulse this event would produce: {"hit": "safe|soft|attack", "src": "LMB"...} or {}.
static func hit_of(e: InputEvent) -> Dictionary:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			return {"hit": "safe", "src": "LMB"}
		if e.button_index == MOUSE_BUTTON_RIGHT:
			return {"hit": "soft", "src": "RMB"}
	elif e is InputEventKey and e.pressed and not e.echo and HIT_KEY.has(e.keycode):
		return {"hit": HIT_KEY[e.keycode], "src": HIT_SRC[e.keycode]}
	return {}

## Overlay light changes for this event: [[tile, down, source], ...]. Key repeat gives nothing.
static func lights_of(e: InputEvent) -> Array:
	if e is InputEventKey and not e.echo and TILE.has(e.keycode):
		return [[TILE[e.keycode], e.pressed, OS.get_keycode_string(e.keycode)]]
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			return [["L", e.pressed, "LMB"]]
		if e.button_index == MOUSE_BUTTON_RIGHT:
			return [["R", e.pressed, "RMB"]]
	return []

## Feed one event to the Command. Returns the lights it caused (empty for events the game ignores).
func feed(e: InputEvent) -> Array:
	if e is InputEventKey and not e.echo and e.keycode == KEY_Q:
		q_held = e.pressed
	var h := hit_of(e)
	if not h.is_empty():
		cmd.hit = h.hit
		cmd.hit_src = h.src
		cmd.hit_mod = q_held          # Q is read on the press edge and travels with the pulse
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				cmd.jump_press = true
			KEY_SHIFT:
				cmd.lunge = true
	return lights_of(e)

## After a pause / focus loss the held state is unknown: read it back from the device.
func resync() -> Array:
	q_held = Input.is_key_pressed(KEY_Q)
	var out := []
	for code: int in TILE:
		if Input.is_key_pressed(code):
			out.append([TILE[code], true, OS.get_keycode_string(code)])
	for b: Array in [[MOUSE_BUTTON_LEFT, "L", "LMB"], [MOUSE_BUTTON_RIGHT, "R", "RMB"]]:
		if Input.is_mouse_button_pressed(b[0]):
			out.append([b[1], true, b[2]])
	return out
