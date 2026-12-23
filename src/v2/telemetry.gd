extends RefCounted
## gameplay_v2 local log. One row per press with its FINAL state, plus one `flight_end` row per flight
## (also when nobody pressed). Rows join on match_id + flight_id + press_id; player is 0 / 1.
## Coordinates are hitter-local metres (x to the hitter's right, z away from the net towards the own baseline),
## the same frame as the 24 review cases. `cork` is the shuttle; the racket centre is not modelled, a contact
## happens when the cork is within reach of the shoulder, so `reach_radius` (shoulder -> cork) is the distance.
const COLUMNS := ["event", "match_id", "flight_id", "press_id", "actor", "player", "tick",
	"binding", "cmd", "modifier", "assist", "status", "reason",
	"press_tick", "lock_tick", "contact_tick", "incoming", "wanted", "kind", "downgrade", "hand", "cut", "q",
	"press_foot_x", "press_foot_y", "press_foot_z", "press_cork_x", "press_cork_y", "press_cork_z",
	"foot_x", "foot_y", "foot_z", "cork_x", "cork_y", "cork_z", "reach_radius", "reach_error",
	"aim", "landing", "landed", "result", "frame_ms", "rtt_ms"]
const FLOATS := ["frame_ms", "q", "reach_radius", "reach_error", "foot_x", "foot_y", "foot_z", "cork_x", "cork_y", "cork_z",
	"press_foot_x", "press_foot_y", "press_foot_z", "press_cork_x", "press_cork_y", "press_cork_z"]

## Writes `prefix_x/_y/_z` into a row from a hitter-local vector.
static func put(row: Dictionary, prefix: String, v: Vector3) -> void:
	row[prefix + "_x"] = v.x
	row[prefix + "_y"] = v.y
	row[prefix + "_z"] = v.z

static func cell(c: String, v: Variant) -> String:
	if v is float:
		return ("%.2f" % v) if c == "frame_ms" else ("%.3f" % v)
	if v is bool:
		return "true" if v else "false"
	return str(v).replace(",", ";").replace("\n", " ")

static func to_csv(rows: Array) -> String:
	var out := PackedStringArray([",".join(COLUMNS)])
	for r in rows:
		var cells := PackedStringArray()
		for c in COLUMNS:
			cells.append(cell(c, r.get(c, "")))
		out.append(",".join(cells))
	return "\n".join(out) + "\n"

static func write(path: String, rows: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(to_csv(rows))
