# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=spots. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #111 step 5 SHARDFALL_TEST=leadermortar: with NO player input a free infantry squad takes the
## objective "covering the mortar"; then an enemy trooper inside the mortar's minimum range is met by the guards.
## Job change #119 step 3 SHARDFALL_TEST=hunter: a squad whose team has SEEN an enemy mortar sets off to hunt it
## (after the reaction delay), gets inside its blind zone and kills it; one hunter squad at a time; the enemy
## side never records a shooter it cannot see and has a reaction floor of 3 s.
## Job change #112 step 1 SHARDFALL_TEST=spots: defense suggestions are valid, ranked, on the threatened side,
## use only what the team sees, and a second suggestion fills a gap instead of stacking on the first turret.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	await main.get_tree().physics_frame
	var Spots = preload("res://scripts/spots.gd")
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var valid := func(c0: Vector2i) -> bool: return main._valid_place("turret", c0)
	var no_peek: bool = Spots.threats(G.PLAYER).size() == 1 and Spots.threats(G.PLAYER)[0].distance_to(Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)) < 1.0
	var t0 := Time.get_ticks_usec()
	var a: Array = Spots.suggest("turret", G.PLAYER, valid)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	var all_valid := a.size() > 0 and a.size() <= 3
	for s in a:
		if not main._valid_place("turret", s["c0"]):
			all_valid = false
	var sorted_ok := true
	for i in range(1, a.size()):
		if a[i]["score"] > a[i - 1]["score"]:
			sorted_ok = false
	var facing: float = (a[0]["pos"] - base).normalized().dot(toward) if a.size() > 0 else -1.0
	var side_ok: bool = facing > 0.3
	var reason_ok: bool = a.size() > 0 and String(a[0]["reason"]) != ""
	var gap_ok := false
	var second := ""
	if a.size() > 0:
		main.spawn_building("turret", G.PLAYER, a[0]["c0"], true)
		var b: Array = Spots.suggest("turret", G.PLAYER, valid)
		gap_ok = b.size() > 0 and b[0]["pos"].distance_to(a[0]["pos"]) >= Spots.SEP * 0.5
		second = String(b[0]["reason"]) if b.size() > 0 else ""
	var fast: bool = ms < 50.0
	# step 2: placing a defense fills spot_list, a non-defense does not, cancel clears it
	G.money[0] = 99999
	if G.nearest_building(G.PLAYER, "barracks", Vector3.ZERO) == null:
		var bc: Vector2i = G.cell_of(base) + Vector2i(-9, 0)
		main.spawn_building("barracks", G.PLAYER, bc, true)
	main.start_place("turret")
	main.refresh_spots()
	var ui_on: bool = main.mode == "place" and main.spot_list.size() > 0
	var money_before: int = G.money[0]
	main._cancel_mode()
	var ui_clear: bool = main.spot_list.is_empty() and G.money[0] == money_before
	main.start_place("power")
	main.refresh_spots()
	var ui_other: bool = main.spot_list.is_empty()
	main._cancel_mode()
	var ui_ok: bool = ui_on and ui_clear and ui_other
	# step 3: heavy-unit stations
	var centre := Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	var tk = main.spawn_unit("tank", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 8.0))))
	var mz = main.spawn_unit("mortar", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 6.0))))
	main.selected = [tk]
	main.refresh_unit_spots()
	var tank_n: int = main.unit_spots.size()
	var tank_face: float = (main.unit_spots[0]["pos"] - base).normalized().dot(toward) if tank_n > 0 else -1.0
	var tank_pos: Vector3 = main.unit_spots[0]["pos"] if tank_n > 0 else base
	main.selected = [mz]
	main.refresh_unit_spots()
	var mz_n: int = main.unit_spots.size()
	var mst: Dictionary = G.UNITS["mortar"]
	var mz_d: float = main.unit_spots[0]["pos"].distance_to(centre) if mz_n > 0 else 0.0
	var mz_range_ok: bool = mz_n > 0 and mz_d >= float(mst["minrange"]) and mz_d <= float(mst["range"])
	var mz_behind: bool = mz_n > 0 and main.unit_spots[0]["pos"].distance_to(centre) >= tank_pos.distance_to(centre) - 1.0
	var mz_sorted: bool = mz_n < 2 or main.unit_spots[1]["score"] <= main.unit_spots[0]["score"]
	main.selected = [tk]
	main.refresh_unit_spots()
	main._send_to_unit_spot(0)
	var sent: bool = tk.order == "move" and tk.goal.distance_to(tank_pos) < 1.0
	main.selected = []
	main.refresh_unit_spots()
	var none_sel: bool = main.unit_spots.is_empty()
	var heavy_ok: bool = tank_n > 0 and tank_face > 0.3 and mz_range_ok and mz_behind and mz_sorted and sent and none_sel
	print("SPOTS_HEAVY ok=%s tank_n=%d face=%.2f mortar_n=%d mz_d=%.1f range_ok=%s behind=%s sorted=%s sent=%s none_sel=%s" % [heavy_ok, tank_n, tank_face, mz_n, mz_d, mz_range_ok, mz_behind, mz_sorted, sent, none_sel])
	var ok: bool = no_peek and all_valid and sorted_ok and side_ok and reason_ok and gap_ok and fast and ui_ok and heavy_ok
	print("SPOTS_UI ui_on=%s clear=%s other=%s" % [ui_on, ui_clear, ui_other])
	print("SPOTS %s n=%d facing=%.2f no_peek=%s valid=%s sorted=%s reason=\"%s\" second=\"%s\" gap=%s ms=%.1f" % ["PASS" if ok else "FAIL", a.size(), facing, no_peek, all_valid, sorted_ok, a[0]["reason"] if a.size() > 0 else "", second, gap_ok, ms])
	main.get_tree().quit()
