extends SceneTree
## The review cases (tests/data/shot-cases.csv) run against THIS game's decision layer (Stroke / Steps),
## not against the template. A row with `expected_error` is a negative case: that contact must stay refused.
## Rows 25-34 are the same ten contacts brought down within reach. Writes docs/generated/shot-cases.csv with actual_* columns and the reason of any difference.
## godot --headless --path . --script tests/cases.gd
const Stroke = preload("res://src/stroke.gd")
const Steps = preload("res://src/steps.gd")
const IN := "res://tests/data/shot-cases.csv"
const OUT := "res://docs/generated/shot-cases.csv"
const CASES := 34
var total := 0
var same := 0

func _init() -> void:
	var f := FileAccess.open(IN, FileAccess.READ)
	if f == null:
		printerr("missing ", IN)
		quit(2)
		return
	var head := f.get_csv_line()
	var out := FileAccess.open(OUT, FileAccess.WRITE)
	out.store_csv_line(PackedStringArray(Array(head).filter(func(c): return c != "template_pass") + ["actual_kind", "actual_wanted", "actual_pose", "actual_clean", "pose_error", "actual_pass", "difference", "reachable_at_y", "kind_at_that_y"]))
	while not f.eof_reached():
		var c := f.get_csv_line()
		if c.size() < head.size():
			continue
		var r := {}
		for i in head.size():
			r[head[i]] = c[i]
		var m := Steps.new()
		m.feet = Vector3(0.0, float(r.feet_y), float(r.feet_z))
		var point := Vector3(float(r.cork_x), float(r.cork_y), float(r.cork_z))
		var pose := Stroke.pose(m, point, 1, r.prepared == "true")
		var shot := Stroke.launch(pose, r.command, r.modifier == "true", 0.0, r.incoming_fast == "true", int(r.serve_side))
		var kind: String = shot.get("kind", "")
		var why := PackedStringArray()
		if r.expected_error != "":
			if pose.error != r.expected_error:
				why.append("pose error '%s' != '%s'" % [pose.error, r.expected_error])
		else:
			if pose.error != "":
				why.append("pose error: " + pose.error)
			if not shot.ok:
				why.append("no shot: " + str(shot.get("reason", "")))
			if kind != r.expected_kind:
				why.append("kind %s != %s" % [kind, r.expected_kind])
			if shot.get("wanted", "") != r.expected_kind and shot.ok:
				why.append("wanted %s" % shot.get("wanted", ""))
			if pose.hand != r.expected_pose:
				why.append("pose %s != %s" % [pose.hand, r.expected_pose])
		# for a contact out of reach: highest cork height (0.01 steps down) this body can reach, and what it plays there
		var low_y := ""
		var low_kind := ""
		if pose.error == "reach":
			var y := point.y
			while y > 0.1:
				y -= 0.01
				var p2 := Stroke.pose(m, Vector3(point.x, y, point.z), 1, r.prepared == "true")
				if p2.error == "":
					var s2 := Stroke.launch(p2, r.command, r.modifier == "true", 0.0, r.incoming_fast == "true", int(r.serve_side))
					low_y = "%.2f" % y
					low_kind = str(s2.get("kind", "")) + ("/" + p2.hand)
					break
		var ok := why.is_empty()
		total += 1
		same += int(ok)
		var cells := PackedStringArray()
		for h in head:
			if h != "template_pass":
				cells.append(r[h])
		cells.append_array([kind, str(shot.get("wanted", "")), pose.hand, str(shot.get("clean", true)), pose.error, str(ok), "; ".join(why), low_y, low_kind])
		out.store_csv_line(cells)
		if not ok:
			print("case %s %s/%s: %s" % [r.id, r.command, r.expected_kind, "; ".join(why)])
	out.close()
	print("matches the review's expectation in %d/%d cases" % [same, total])
	quit(0 if total == CASES and same == CASES else 1)
