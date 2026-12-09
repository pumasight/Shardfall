# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=rockcolour. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Models = preload("res://scripts/models.gd")

func tick(delta: float) -> void:
	var holder := Node3D.new()
	main.add_child(holder)
	var rn := Models.rock_model(holder, "nature/rock_largeA.glb", 2.0, Vector3.ZERO)
	var meshes := 0
	var worst := 0.0
	if rn != null:
		var stack: Array = [rn]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D and (cur as MeshInstance3D).material_override != null:
				meshes += 1
				var col: Color = (cur as MeshInstance3D).material_override.albedo_color
				worst = maxf(worst, (maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))) / maxf(maxf(col.r, maxf(col.g, col.b)), 0.001))
			stack.append_array(cur.get_children())
	var ok_rock: bool = rn != null and meshes > 0 and worst < 0.2
	print("rockcolour: meshes %d, most saturated %.2f" % [meshes, worst])
	print("rockcolour: PASS" if ok_rock else "rockcolour: FAIL")
	main.get_tree().quit()
	return
