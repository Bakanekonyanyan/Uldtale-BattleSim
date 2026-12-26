# res://tests/load_check.gd
# Loads every script and scene under res:// (skipping .gdignore'd folders) to
# surface parse and load errors. Prints "CHECKED <n> files, <m> failures".
#   godot --headless res://tests/load_check.tscn
extends Node

func _ready() -> void:
	var bad := 0
	var count := 0
	for path in _walk("res://"):
		count += 1
		var res = load(path)
		if res == null:
			bad += 1
			print("LOAD FAILED: ", path)
		elif res is GDScript and not res.can_instantiate():
			bad += 1
			print("CANNOT INSTANTIATE: ", path)
	print("CHECKED %d files, %d failures" % [count, bad])
	get_tree().quit(1 if bad > 0 else 0)

func _walk(dir: String) -> Array:
	var out := []
	var d = DirAccess.open(dir)
	if d == null:
		return out
	if d.file_exists(".gdignore") and dir != "res://":
		return out
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if sub.begins_with("."):
			continue
		out.append_array(_walk(dir.path_join(sub)))
	return out
