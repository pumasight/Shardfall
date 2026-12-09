# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hills. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Hills = preload("res://scripts/hills.gd")

## SHARDFALL_TEST=hills (run with SHARDFALL_HILLS=1, optionally SHARDFALL_MAP=forest): one plateau per harvest
## area (7), each with a single ramp, top level 2, ramp level 1, and both bases still reach every field.
func tick(_delta: float) -> void:
	# Phase 1 (static, first frame): plateau count, single ramp, levels, reachability. Phase 2 (after 2 s):
	# an AI-team trooper is ordered to the first plateau top and must stand on level 2 within 45 s (ramp path).
	if main._hl.is_empty():
		main._hl = {"static": main._hills_static(), "t0": main.test_t, "spawned": false, "reached": false, "path_t": -1.0}
		return
	if not main._hl["spawned"]:
		if main.test_t - main._hl["t0"] < 2.0:
			return
		# Step 3b: the start garrison must stand on the plateau top (level 2) by now.
		var g_on := 0
		for gu in main._garrison:
			if is_instance_valid(gu) and gu.alive and G.level_at(gu.position) == Hills.TOP_LEVEL:
				g_on += 1
		main._hl["garrison"] = g_on
		main._hl["garrison_n"] = main._garrison.size()
		# Use the plateau whose field is nearest the map centre: the centre field has none now, and a field
		# near a base would get the test trooper shot before it climbs.
		var p: Dictionary = G.hills[0]
		for hp in G.hills:
			if Vector2(hp["field"]).distance_to(Vector2(G.N / 2, G.N / 2)) < Vector2(p["field"]).distance_to(Vector2(G.N / 2, G.N / 2)):
				p = hp
		var u = main.spawn_unit("trooper", G.ENEMY, G.cell_center(p["field"]))
		main._hl["unit"] = u
		main._hl["spawned"] = true
		main._hl["t1"] = main.test_t
		G.issue(G.ENEMY, {"type": "amove", "units": [u], "pos": G.cell_center(p["hill"])})
		return
	var unit = main._hl["unit"]
	if is_instance_valid(unit) and unit.alive and G.level_at(unit.position) == Hills.TOP_LEVEL:
		main._hl["reached"] = true
		main._hl["path_t"] = main.test_t - main._hl["t1"]
	var done: bool = main._hl["reached"] or main.test_t - main._hl["t1"] > 45.0
	if not done:
		return
	var st: Dictionary = main._hl["static"]
	var g_ok: bool = OS.get_environment("SHARDFALL_GARRISON") != "1" or (main._hl.get("garrison_n", 0) == 2 and main._hl.get("garrison", 0) == 2)
	var ok: bool = st["ok"] and main._hl["reached"] and g_ok
	print("HILLS %s hills=%d/6 single_ramp=%d levels_ok=%d bases_connected=%s ai_climb=%s in=%.1fs garrison=%d/%d" % ["PASS" if ok else "FAIL", st["n"], st["single"], st["levels"], str(st["conn"]), str(main._hl["reached"]), main._hl["path_t"], main._hl.get("garrison", 0), main._hl.get("garrison_n", 0)])
	main.get_tree().quit()
