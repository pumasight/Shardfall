# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=canopy. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=canopy (change #47b): on the forest map an aerial scout 7 m from an enemy trooper on an open
## road sees it, but not an enemy trooper 7 m away on a canopy road cell. A tank 5 m from the canopy trooper
## (ground sight) still sees it. About two-thirds of the road cells must be canopy.
func tick(_delta: float) -> void:
	if main.forest_info.is_empty() or G.canopy.is_empty():
		print("CANOPY FAIL: run with SHARDFALL_MAP=forest and feature canopy on")
		main.get_tree().quit()
		return
	var canopy_cells: Array = []
	var open_cells: Array = []
	var road_n := 0
	# Road cells come from the generator's open map (1 = road).
	var open_map: PackedByteArray = main.forest_info["open"]
	for y in G.N:
		for x in G.N:
			if open_map[y * G.N + x] != 1:
				continue
			road_n += 1
			if G.canopy[y * G.N + x] == 1:
				canopy_cells.append(Vector2i(x, y))
			else:
				open_cells.append(Vector2i(x, y))
	var share := float(canopy_cells.size()) / maxf(float(road_n), 1.0)
	# Find a spot with an open road cell and a canopy road cell both 6-8 m away (scan canopy cells in turn).
	var spot := Vector3.ZERO
	var on_open := Vector2i(-1, -1)
	var on_canopy := Vector2i(-1, -1)
	for spot_cell in canopy_cells:
		spot = G.cell_center(spot_cell)
		on_open = main._cell_at_distance(open_cells, spot, 6.0, 8.0)
		on_canopy = main._cell_at_distance(canopy_cells, spot, 6.0, 8.0)
		if on_open != Vector2i(-1, -1) and on_canopy != Vector2i(-1, -1):
			break
	if on_open == Vector2i(-1, -1) or on_canopy == Vector2i(-1, -1):
		print("CANOPY FAIL: no open and canopy road cells 6-8 m apart (share %.2f)" % share)
		main.get_tree().quit()
		return
	var ap = main.spawn_unit("airscout", G.PLAYER, spot)
	# Part 2: the air scout's explore picks must never be a canopy cell (20 picks, randomised).
	var picked_canopy := 0
	for _i in 20:
		var pick: Vector3 = ap._scout_pick()
		if G.in_canopy(pick):
			picked_canopy += 1
	var e_open = main.spawn_unit("trooper", G.ENEMY, G.cell_center(on_open))
	var e_canopy = main.spawn_unit("trooper", G.ENEMY, G.cell_center(on_canopy))
	main._update_fog()
	var seen_open: bool = e_open.visible
	var seen_canopy: bool = e_canopy.visible
	main.spawn_unit("tank", G.PLAYER, G.cell_center(on_canopy) + Vector3(5, 0, 0))
	main._update_fog()
	var ground_sees: bool = e_canopy.visible
	var ok: bool = seen_open and not seen_canopy and ground_sees and share > 0.55 and share < 0.8 and picked_canopy == 0
	print("CANOPY %s share=%.2f aerial_sees_open=%s aerial_sees_canopy=%s ground_sees_canopy=%s scout_canopy_picks=%d" % ["PASS" if ok else "FAIL", share, seen_open, seen_canopy, ground_sees, picked_canopy])
	main.get_tree().quit()
