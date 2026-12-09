# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=bridge. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=bridge (change #48 step 2): a bridge opens the river for ground units;
## when it falls the route closes again and a trooper standing on it dies.
func tick(_delta: float) -> void:
	if G.bridges.is_empty():
		print("BRIDGE FAIL: run with SHARDFALL_MAP=forest SHARDFALL_RIVER=1 SHARDFALL_BRIDGE=1")
		main.get_tree().quit()
		return
	var pb := main._free_cell_near(G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)))
	var eb := main._free_cell_near(G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y)))
	var b = G.bridges[0]
	var problems: Array = []
	if not G.buildings.has(b):
		problems.append("bridge not in G.buildings (enemy targeting cannot see it)")
	if G.astar.get_id_path(pb, eb).size() <= 1:
		problems.append("no route with bridge")
	var u = main.spawn_unit("trooper", G.PLAYER, b.position)
	b.take_damage(10000.0, "bullet", null)
	if G.buildings.has(b):
		problems.append("bridge still in G.buildings after it fell")
	if G.astar.get_id_path(pb, eb).size() > 1:
		problems.append("route still open after bridge fell")
	if not G.water.has(b.cells[0]) or G.is_open(b.cells[0]):
		problems.append("bridge cell not water again")
	if is_instance_valid(u) and u.alive:
		problems.append("trooper on bridge survived")
	print("BRIDGE %s %s" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems)])
	main.get_tree().quit()
