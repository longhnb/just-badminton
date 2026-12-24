extends RefCounted
## local log. One row per press with its FINAL state, plus one `flight_end` row per flight
## (also when nobody pressed). Rows join on match_id + flight_id + press_id; player is 0 / 1.
## Coordinates are hitter-local metres (x to the hitter's right, z away from the net towards the own baseline),
## the same frame as the 24 review cases. `cork` is the shuttle; the racket centre is not modelled, a contact
## happens when the cork is within reach of the shoulder, so `reach_radius` (shoulder -> cork) is the distance.
const COLUMNS := ["event", "match_id", "flight_id", "press_id", "actor", "player", "tick",
	"binding", "cmd", "modifier", "status", "reason",
	"press_tick", "lock_tick", "contact_tick", "incoming", "wanted", "kind", "clean", "hand", "q",
	"press_foot_x", "press_foot_y", "press_foot_z", "press_cork_x", "press_cork_y", "press_cork_z",
	"foot_x", "foot_y", "foot_z", "cork_x", "cork_y", "cork_z", "reach_radius", "reach_error",
	"aim", "landing", "landed", "result", "frame_ms", "rtt_ms", "session"]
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

const MAX_LOG_BYTES := 1024 * 1024

## A log that has grown past the cap moves to `<path>.old` (one generation is kept).
static func rotate(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < MAX_LOG_BYTES:
		return
	f.close()
	DirAccess.remove_absolute(path + ".old")
	DirAccess.rename_absolute(path, path + ".old")

## First unused archive name for a log whose columns differ. Never the bare .old: rotate() overwrites that one.
static func _archive_path(path: String) -> String:
	var n := 1
	while FileAccess.file_exists("%s.old.%d" % [path, n]):
		n += 1
	return "%s.old.%d" % [path, n]

## Adds rows to the CSV. A file written with other columns (an older build) is set aside, not mixed.
## Returns false when nothing could be written.
static func append(path: String, rows: Array) -> bool:
	rotate(path)
	var text := to_csv(rows)
	var header := ",".join(COLUMNS)
	var old := FileAccess.open(path, FileAccess.READ_WRITE)
	if old != null and old.get_line() == header:
		old.seek_end()
		old.store_string(text.substr(header.length() + 1))
		return true
	if old != null and old.get_length() > 0:       # an empty file is simply overwritten
		old.close()
		DirAccess.rename_absolute(path, _archive_path(path))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	return true
