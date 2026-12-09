# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=parseall: every .gd under scripts/ and tools/ compiles (the smoke check, job #189).
# Compile errors are printed by Godot itself as SCRIPT ERROR lines; this test also lists which files failed.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var bad := 0
	var total := 0
	var stack: Array = ["res://scripts", "res://tools"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(d):
			stack.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				total += 1
				var s = load(d + "/" + f)
				if s == null:
					print("PARSE FAIL ", d, "/", f)
					bad += 1
	print("parseall: %d scripts, %d failed -> %s" % [total, bad, "PASS" if bad == 0 else "FAIL"])
	main.get_tree().quit()
