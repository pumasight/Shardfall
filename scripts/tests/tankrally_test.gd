# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=tankrally. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #175 SHARDFALL_TEST=tankrally: with an idle infantry squad and an idle tank squad the infantry
## take the base guard and the tanks do not; a new tank rallies toward the crystals; a chosen rally point wins.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	G.squads[G.PLAYER] = []
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	for i in 3:
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 + side * (i * 1.5)))))
		main.spawn_unit("tank", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 - side * (4.0 + i * 3.0)))))
	var inf = null
	var veh = null
	for q in G.squads[G.PLAYER]:
		if q.living().is_empty():
			continue
		if G.squad_class(q.living()[0]) == "vehicle":
			veh = q
		elif G.squad_class(q.living()[0]) == "infantry":
			inf = q
	var LG = preload("res://scripts/leader_goals.gd")
	var veh_o: Dictionary = LG.choose(veh) if veh != null else {"kind": "none"}
	var inf_o: Dictionary = LG.choose(inf) if inf != null else {"kind": "none"}
	var tanks_free: bool = veh_o.get("kind", "") != "home"
	var inf_home: bool = inf_o.get("kind", "") == "home" or inf_o.get("kind", "") == "building" or inf_o.get("kind", "") == "harvester"
	var fac = G.nearest_building(G.PLAYER, "factory", Vector3.ZERO)
	if fac == null:
		fac = main.spawn_building("factory", G.PLAYER, G.nearest_open(G.cell_of(base + side * 22.0)), true)
	var fwd: bool = false
	var custom: bool = false
	if fac != null:
		var r: Vector3 = fac.spawn_rally()
		fwd = r.distance_to(fac.exit_point()) > 8.0
		fac.rally = fac.exit_point() + Vector3(5.0, 0.0, 0.0)
		fac.rally_custom = true
		custom = fac.spawn_rally().distance_to(fac.rally) < 0.01
	var ok: bool = inf != null and veh != null and tanks_free and inf_home and fwd and custom
	print("TANKRALLY %s tank_squad_goal=%s infantry_goal=%s forward_rally=%s custom_rally_wins=%s" % ["PASS" if ok else "FAIL", veh_o.get("kind", ""), inf_o.get("kind", ""), fwd, custom])
	main.get_tree().quit()
