extends RefCounted
## Shot vocabulary shared by the match, the AI and the view: stroke names, forehand / backhand /
## around-the-head, and the thresholds that describe where a shuttle is. Pure functions.
## Which stroke is played and where it flies is decided in src/stroke.gd.
const Court = preload("res://src/court.gd")

const NAMES := {
	"serve_short": "short serve", "serve_long": "high serve", "smash": "smash", "half_smash": "half smash",
	"slice": "slice smash", "kill": "kill", "drive": "drive", "push": "push", "clear": "clear", "lift": "lift",
	"drop": "drop shot", "net": "net shot", "block": "block",
}

const FAST_INCOMING := 17.0     # m/s: a shuttle this fast and falling is an attack to defend
const HIGH := 1.85              # contact above this height can be played overhead
const NET_ZONE := 1.9 * Court.K # within this of the tape we are "at the net"

## forehand / backhand / around-the-head from where the shuttle is relative to the body.
## `rel` = shuttle - player position, `side` = +1 near end, -1 far end.
static func stroke_of(rel: Vector3, side: float) -> String:
	var lat := rel.x * side          # >0 = racket side (right-hander)
	if lat > -0.28:
		return "fore"
	return "head" if rel.y >= HIGH else "back"

## Display text for the shot ("backhand lift", "jump smash"...).
static func label_of(kind: String, stroke: String, airborne: bool) -> String:
	var n: String = NAMES[kind]
	if airborne and kind in ["smash", "half_smash", "slice"]:
		n = "jump " + n
	if stroke == "back" and not kind in ["net", "block"]:
		n = "backhand " + n
	elif stroke == "head":
		n = "around-the-head " + n
	return n
