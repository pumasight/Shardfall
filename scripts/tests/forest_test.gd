# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=forest. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const Forest = preload("res://scripts/forest.gd")
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=forest SHARDFALL_MAP=forest (change #47): both bases and every crystal field are connected by road,
## the shortest base-to-base route is at least 1.5x the straight line, no straight stretch is longer than 20 cells,
## and an enemy trooper ordered from its base reaches the player base along that route.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		G.Features._snap["states"]["officers_lead"] = "off"   # one lone unit: no officer may take it on guard duty
		var problems: Array = []
		if main.forest_info.is_empty():
			print("FOREST FAIL: run with SHARDFALL_MAP=forest")
			main.end_test()
			return
		var pb := G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))
		var eb := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
		pb = main._free_cell_near(pb)
		eb = main._free_cell_near(eb)
		var path: Array = Array(G.astar.get_id_path(eb, pb))
		var ratio: float = Forest.path_ratio(path, eb, pb)
		var straight: int = Forest.longest_straight(path)
		var open_n := 0
		for v in main.forest_info["open"]:
			open_n += v
		var share := 1.0 - float(open_n) / float(G.N * G.N)
		if OS.get_environment("SHARDFALL_FOREST_DUMP") != "":
			var rows := PackedStringArray()
			var on_path := {}
			for pc in path:
				on_path[pc] = true
			for y in G.N:
				var row := ""
				for x in G.N:
					row += "*" if on_path.has(Vector2i(x, y)) else ("." if main.forest_info["open"][y * G.N + x] == 1 else "#")
				rows.append(row)
			FileAccess.open("/tmp/forest_map.txt", FileAccess.WRITE).store_string("\n".join(rows))
		for f in [Vector2(65, 147), Vector2(41, 101), Vector2(113, 167), Vector2(96, 96)]:
			var fc := G.cell_of(Vector3(f.x, 0, f.y))
			if G.astar.get_id_path(pb, fc).size() < 2:
				problems.append("field %s unreachable" % fc)
		if ratio < Forest.MIN_RATIO:
			problems.append("route ratio %.2f < %.1f" % [ratio, Forest.MIN_RATIO])
		if straight > 20:
			problems.append("straight run %d" % straight)
		if share < 0.5:
			problems.append("trees cover only %.0f%%" % (share * 100.0))
		print("FOREST map ratio=%.2f longest_straight=%d trees=%.0f%% tries=%d path_cells=%d" % [ratio, straight, share * 100.0, main.forest_info["tries"], path.size()])
		var e = main.spawn_unit("trooper", G.ENEMY, G.cell_center(eb))
		e.hp = 9999.0  # only the route is under test, not the player's defence
		for u in G.units_of(G.PLAYER):   # he stops to fight whoever shoots at him: nobody in his way
			if u.weapon != "":
				u.alive = false
		if e.squad != null:
			e.squad.remove(e)   # one lone man: only the route is under test
		e.cmd_move(G.cell_center(pb))
		main._scn = {"goal": G.cell_center(pb), "e": e, "problems": problems, "t0": G.time}
		return
	var e = main._scn["e"]
	# The player base shoots back, so "arrived" means: got within 16 m of the goal at some point.
	if is_instance_valid(e):
		main._scn["best"] = minf(main._scn.get("best", 999.0), e.position.distance_to(main._scn["goal"]))
	var arrived: bool = main._scn.get("best", 999.0) < 16.0
	if not arrived and is_instance_valid(e) and e.alive and G.time - main._scn["t0"] < 150.0:
		return
	if not arrived:
		main._scn["problems"].append("trooper did not arrive (alive=%s, closest %.0f m)" % [is_instance_valid(e) and e.alive, main._scn.get("best", 999.0)])
	print("FOREST %s %s (trooper %.0f s)" % ["PASS" if main._scn["problems"].is_empty() else "FAIL", "; ".join(main._scn["problems"]), G.time - main._scn["t0"]])
	main.end_test()
