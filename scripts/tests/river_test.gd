# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=river. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const MapChoice = preload("res://scripts/map_choice.gd")   # #143: skirmish map choice
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=river (change #48): on the forest map no ground route crosses the river.
func tick(_delta: float) -> void:
	if G.water.is_empty():
		print("RIVER FAIL: run with SHARDFALL_MAP=forest SHARDFALL_RIVER=1")
		main.get_tree().quit()
		return
	var pb := main._free_cell_near(G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)))
	var eb := main._free_cell_near(G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y)))
	var path := G.astar.get_id_path(pb, eb)
	var problems: Array = []
	if path.size() > 1 and not MapChoice.bridge():   # a bridge is meant to give a route (#143)
		problems.append("route exists (%d cells)" % path.size())
	if G.water.has(pb) or G.water.has(eb):
		problems.append("a base is in the water")
	var fields_ok := 0
	for f in [Vector2(96, 96), Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]:
		var fc := G.cell_of(Vector3(f.x, 0, f.y))
		if not G.water.has(fc) and G.astar.get_id_path(pb, fc).size() > 1 or G.astar.get_id_path(eb, fc).size() > 1:
			fields_ok += 1
	if fields_ok < 3:
		problems.append("only %d fields dry/reachable" % fields_ok)
	print("RIVER %s %s (water cells=%d)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), G.water.size()])
	main.get_tree().quit()
