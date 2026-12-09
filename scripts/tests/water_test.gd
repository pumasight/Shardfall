# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=water. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const PLAYER_BASE := Vector2(34, 152)
const RiverScenery = preload("res://scripts/river_scenery.gd")

## SHARDFALL_TEST=water (change #144): the water features exist, sit clear of bases, crystal fields and roads,
## and the river cells themselves are exactly the old ones (run with SHARDFALL_MAP_CHOICE=river SHARDFALL_CROSSING=none).
func tick(_delta: float) -> void:
	var problems: Array = []
	var mode := str(main.water_info.get("mode", ""))
	if G.water.is_empty() or mode == "":
		problems.append("no river (use SHARDFALL_MAP_CHOICE=river)")
	elif mode != "off":
		if int(main.water_info.get("fall_cells", 0)) < 2:
			problems.append("no waterfall (%s)" % str(main.water_info.get("fall_cells")))
		# #150: a tall fall, the corner mountain (with the river springing from it), a lake ON the river and a pond with a stream
		if float(main.water_info.get("fall_height", 0.0)) < 3.0:
			problems.append("fall too low (%s)" % str(main.water_info.get("fall_height")))
		var mtn: Dictionary = main.water_info.get("mountain", {})
		if int(mtn.get("tris", 0)) < 1000:
			problems.append("no mountain")
		var ponds: Array = main.water_info.get("ponds", [])
		if ponds.size() != 2 or str(ponds[0].get("kind", "")) != "lake" or str(ponds[1].get("kind", "")) != "pond":
			problems.append("lake + pond: %d (want 2): %s" % [ponds.size(), str(ponds.map(func(p): return p["kind"]))])
		var open: PackedByteArray = main.forest_info.get("open", PackedByteArray())
		var bases: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)), G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))]
		var fcs: Array = [G.cell_of(Vector3(96, 0, 96))]
		for f in [Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]:
			fcs.append(G.cell_of(Vector3(f.x, 0, f.y)))
			fcs.append(Vector2i(G.N - 1, G.N - 1) - fcs[-1])
		for pd in ponds:
			var c: Vector2i = pd["cell"]
			for b in bases + fcs:
				if Vector2(c).distance_to(Vector2(b)) < 14.0:
					problems.append("%s %s near base/field %s" % [str(pd["kind"]), str(c), str(b)])
			# the footprint (sand included) sits on river cells or plain forest only: never on a road, base or crystal field
			for q in pd["footprint"]:
				if not G.water.has(q) and (not G.tree_cells.has(q) or (open.size() > 0 and open[q.y * G.N + q.x] == 1)):
					problems.append("%s covers non-forest cell %s" % [str(pd["kind"]), str(q)])
					break
		if not ponds.is_empty() and ponds[0].has("footprint"):
			var wet := 0
			for q in ponds[0]["footprint"]:
				if G.water.has(q):
					wet += 1
			if wet < 8:
				problems.append("the lake is not on the river (%d river cells)" % wet)
		# the mountain stays inside cells that are solid anyway: no road under it, nothing walkable looks like rock
		if int(mtn.get("tris", 0)) > 0:
			var roads_hit := 0
			for y in range(0, 50):
				for x in range(0, 50):
					var q := Vector2i(x, y)
					if not G.water.has(q) and not G.tree_cells.has(q) and RiverScenery.height_at(G.cell_center(q).x, G.cell_center(q).z) > 0.3:
						roads_hit += 1
			if roads_hit > 0:
				problems.append("mountain stands on %d walkable cells" % roads_hit)
	# the path grid must still treat every river cell as solid (nothing opened or closed by the drawing)
	for c in G.water.keys():
		if not G.astar.is_in_boundsv(c) or not G.astar.is_point_solid(c):
			problems.append("river cell %s not solid" % str(c))
			break
	print("WATER %s %s (mode=%s, river cells=%d, fall faces=%s, ponds=%d %s)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), mode, G.water.size(), str(main.water_info.get("fall_cells", 0)), (main.water_info.get("ponds", []) as Array).size(), str((main.water_info.get("ponds", []) as Array).map(func(p): return p["pos"]))])
	main.get_tree().quit()
