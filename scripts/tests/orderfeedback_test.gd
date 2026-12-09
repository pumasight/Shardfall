# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=orderfeedback. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Change #15 SHARDFALL_TEST=ranged: a mortar cannot see a trooper 38 m away on its own (sight 12) and a trooper 6 m
## away is inside its minimum range (in_reach false). A deployed sensor spots the far trooper, so the mortar must hit it.
## SHARDFALL_TEST=popup: a player popup turret is hidden and untargetable; an enemy trooper outside its range
## changes nothing; inside the range it pops up, becomes targetable and shoots; after the enemy is gone it retracts.
## Job change #70: right-click in a click-mode cancels it AND orders; unreachable = message + red marker.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var u = null
	for x in G.units:
		if x.team == G.PLAYER and x.alive and x.kind != "harvester":
			u = x
			break
	if u == null:
		print("ORDERFEEDBACK FAIL no player unit")
		main.get_tree().quit(1)
		return
	main.selected = [u]
	# A cell with no ground route from the unit (pocket, plateau or island), if this map has one.
	var a0: Vector2i = G.nearest_open(G.cell_of(u.position))
	var sealed := Vector3.INF
	for cx in range(2, G.N - 2, 2):
		for cy in range(2, G.N - 2, 2):
			var c := Vector2i(cx, cy)
			if sealed == Vector3.INF and G.is_open(c) and c != a0 and G.astar.get_id_path(a0, c).size() <= 1:
				sealed = G.cell_center(c)
	# No natural pocket: wall off a test cell in the search grid (restored below).
	var walled: Array = []
	if sealed == Vector3.INF:
		var pc: Vector2i = G.nearest_open(G.cell_of(u.position + Vector3(20.0, 0.0, 20.0)))
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var n := pc + Vector2i(dx, dy)
				if n != pc and not G.astar.is_point_solid(n):
					G.astar.set_point_solid(n, true)
					walled.append(n)
		sealed = G.cell_center(pc)
	# 1) right-click while a road mode is active: mode ends and the move is still given.
	main.mode = "road_a"
	var banner_ok := main.mode_banner().contains("ROAD MODE")
	u.order = ""
	var fx_before: int = G.fx.get_child_count()
	main._click_right_at(u.position + Vector3(6.0, 0.0, 0.0))
	var cancel_ok: bool = main.mode == "" and u.order == "move"
	var marker_ok: bool = G.fx.get_child_count() > fx_before
	# 2) a reachable ground move gives note "ok".
	main._click_right_at(u.position + Vector3(-6.0, 0.0, 0.0))
	var ok_note: bool = main.last_order_note == "ok"
	# 3) an unreachable spot gives note "unreachable" (message + red marker), and the unit still moves.
	var unreach_ok := false
	if sealed != Vector3.INF:
		main._click_right_at(sealed)
		unreach_ok = main.last_order_note == "unreachable" and u.order == "move"
	for n in walled:
		G.astar.set_point_solid(n, false)
	var ok: bool = banner_ok and cancel_ok and marker_ok and ok_note and unreach_ok
	print("ORDERFEEDBACK %s banner=%s cancel_then_move=%s marker=%s reachable_note=%s unreachable_note=%s (walled test pocket: %d cells)" % ["PASS" if ok else "FAIL", banner_ok, cancel_ok, marker_ok, ok_note, unreach_ok, walled.size()])
	main.get_tree().quit(0 if ok else 1)
