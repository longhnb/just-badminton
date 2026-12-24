extends SceneTree
## The code holds ONE version of the game. An upgrade replaces code in place; old versions live in git.
## This fails when a version number creeps into a file name, identifier, flag, path or comment.
##   godot --headless --path . --script tests/no_versions.gd
const ROOTS := ["res://src", "res://tests", "res://tools"]
const FILES := ["res://project.godot", "res://README.md", "res://main.tscn"]
const TEXT := ["gd", "sh", "command", "mjs", "godot", "tscn", "md", "gdshader", "csv", "py"]
const SELF := "no_versions.gd"

var found: Array[String] = []
var scanned := 0

func _initialize() -> void:
	var in_name := RegEx.create_from_string("(?i)(^|[_\\-./])v\\d+($|[_\\-./])")
	var in_text := RegEx.create_from_string("(?i:gameplay[_ -]?v\\d|--v\\d)|(?<![A-Za-z0-9])_?[vV]\\d+_|_[vV]\\d+(?![A-Za-z0-9])|(?<![A-Za-z0-9])V\\d+(?![0-9])|(?<![A-Za-z0-9_])v[12](?![A-Za-z0-9_])")
	var paths: Array = FILES.duplicate()
	for root_dir: String in ROOTS:
		_walk(root_dir, paths)
	for path: String in paths:
		if path.get_file().begins_with(SELF):
			continue
		scanned += 1
		if in_name.search(path.trim_prefix("res://")) != null:
			found.append("%s (file name)" % path)
		if path.get_extension() in TEXT:
			var n := 0
			for line in FileAccess.get_file_as_string(path).split("\n"):
				n += 1
				var hit := in_text.search(line)
				if hit != null:
					found.append("%s:%d  %s" % [path, n, hit.get_string()])
	for f in found.slice(0, 30):
		printerr("FAIL ", f)
	print("version-name checks=%d failed=%d" % [scanned, found.size()])
	quit(1 if not found.is_empty() else 0)

func _walk(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)
