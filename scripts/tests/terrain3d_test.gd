# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=terrain3d. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._terrain3d_done:
		return
	main._terrain3d_done = true
	var problems: Array = []
	var saved_dir: String = G.Features.dir
	G.Features.dir = "user://terrain3d_test/"
	DirAccess.make_dir_recursive_absolute(G.Features.dir)
	G.Features.set_terrain_look("3d")
	if G.Features.terrain_look() != "3d":
		problems.append("default not 3d")
	var nxt: String = G.Features.next_terrain_look(G.Features.terrain_look())
	G.Features.set_terrain_look(nxt)
	if G.Features.terrain_look() != "flat":
		problems.append("cycle 3d->flat failed (%s)" % G.Features.terrain_look())
	if G.Features.next_terrain_look("flat") != "3d":
		problems.append("cycle flat->3d failed")
	G.Features.set_terrain_look("bogus")
	if G.Features.terrain_look() != "3d":
		problems.append("unknown value not reset to 3d")
	G.Features.dir = saved_dir
	main._terrain3d_mesh_checks(problems)
	main._terrain3d_lift_checks(problems)
	main._terrain3d_pick_checks(problems)
	print("TERRAIN3D %s problems=%s" % ["PASS" if problems.is_empty() else "FAIL", str(problems)])
	main.get_tree().quit()
