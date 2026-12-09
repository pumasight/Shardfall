# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=forestsight. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=forestsight (change #47 step 2): on the forest map an enemy 8 m away on a forest road is seen,
## the same enemy 16 m away (inside the tank's 17 m sight but past FOREST_SIGHT) is not.
func tick(_delta: float) -> void:
	if main.forest_info.is_empty():
		print("FORESTSIGHT FAIL: run with SHARDFALL_MAP=forest")
		main.get_tree().quit()
		return
	var pb := main._free_cell_near(G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)))
	var eb := main._free_cell_near(G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y)))
	var path: Array = Array(G.astar.get_id_path(pb, eb))
	# Pick route cells by real distance from the tank: first cell past 8 m, and first cell past 14 m.
	var k := path.size() / 3
	var p0 := G.cell_center(path[k])
	var j8 := k + 1
	while j8 < path.size() - 1 and G.cell_center(path[j8]).distance_to(p0) < 8.0:
		j8 += 1
	var j14 := j8
	while j14 < path.size() - 1 and G.cell_center(path[j14]).distance_to(p0) < 14.0:
		j14 += 1
	main.spawn_unit("tank", G.PLAYER, p0)
	var e = main.spawn_unit("trooper", G.ENEMY, G.cell_center(path[j8]))
	var near_ok: bool = G.in_forest(e.position)
	main._update_fog()
	var seen_8m: bool = e.visible
	e.position = G.cell_center(path[j14])
	main._update_fog()
	var seen_16m: bool = e.visible
	var ok: bool = near_ok and seen_8m and not seen_16m
	print("FORESTSIGHT %s in_forest=%s seen_8m=%s seen_%.0fm=%s" % ["PASS" if ok else "FAIL", near_ok, seen_8m, p0.distance_to(e.position), seen_16m])
	main.get_tree().quit()
