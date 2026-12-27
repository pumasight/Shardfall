# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=harvguard. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #171 SHARDFALL_TEST=harvguard: idle un-ordered fighters go and guard a working harvester while the base
## keeps MIN_HOME men; a trooper the player just ordered is left alone; the player's own guard order stays; the
## switch turns it off; the "Next:" line asks for a harvester when none is left; losing one raises an alert.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER:
			u.cmd_stop()
	G.HarvGuard.reset()
	G.Features._snap["states"]["officers_lead"] = "off"   # with officers, whole squads guard (see baseguard)
	for u in G.units.duplicate():   # a clean slate: no other harvesters, no other fighters near the base
		if u.team == G.PLAYER and (u.kind == "harvester" or u.weapon != ""):
			u.alive = false
			G.units.erase(u)
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var h = main.spawn_unit("harvester", G.PLAYER, base + Vector3(30.0, 0.0, 10.0))
	var men: Array = []
	for i in 6:
		men.append(main.spawn_unit("trooper", G.PLAYER, base + Vector3(-6.0 + i * 2.0, 0.0, 8.0)))
	var ordered = main.spawn_unit("trooper", G.PLAYER, base + Vector3(-10.0, 0.0, 12.0))
	G.issue(G.PLAYER, {"type": "move", "units": [ordered], "pos": ordered.position + Vector3(1.0, 0.0, 0.0)})   # Tim's order, now
	var own = main.spawn_unit("trooper", G.PLAYER, base + Vector3(-12.0, 0.0, 12.0))
	G.issue(G.PLAYER, {"type": "guard", "units": [own], "target": hq})   # Tim's guard post
	var was_st = G.Features._snap.get("states", {}).get("protect_harvesters", "auto")
	G.Features._snap["states"]["protect_harvesters"] = "off"
	for i in 80:
		G.tick(0.1)
	var off_ok: bool = G.HarvGuard.guards_of(h) == 0
	G.Features._snap["states"]["protect_harvesters"] = "on"
	for i in 200:
		G.tick(0.1)
	var guards: int = G.HarvGuard.guards_of(h)
	var home_n := 0
	for u in G.units:
		if u.team == G.PLAYER and u.alive and u.weapon != "" and u.kind != "harvester" and u.guard_of == null \
				and u.position.distance_to(base) <= G.HarvGuard.HOME_RADIUS:
			home_n += 1
	var guard_ok: bool = guards >= 1 and guards <= G.HarvGuard.PER_HARVESTER
	var home_ok: bool = home_n >= G.HarvGuard.MIN_HOME
	var order_ok: bool = ordered.guard_of == null and own.guard_of == hq and not own.auto_guard
	var auto_ok: bool = men.any(func(m): return m.guard_of == h and m.auto_guard)
	var dbg: String = str(men.map(func(m): return "%s/%s/%s" % [m.order, m.guard_of != null, m.squad != null]))
	# A squad order may take an auto guard back at once; a player guard post resists (#160).
	var picked = men.filter(func(m): return m.guard_of == h)[0] if auto_ok else null
	G.issue(G.PLAYER, {"type": "move", "units": [picked, own], "pos": base + Vector3(0.0, 0.0, 20.0), "from_squad": true}) if picked != null else null
	var retask_ok: bool = picked != null and picked.guard_of == null and own.guard_of == hq
	# "Next:" line and the loss alert.
	var Obj = load("res://scripts/objective.gd")
	h.alive = false
	G.units.erase(h)
	var next_txt: String = Obj.next_step({"type": "destroy_enemy_buildings"}, G)
	var refinery: bool = G.count_buildings(G.PLAYER, "refinery", true) > 0
	var alerts0: int = main.hud.alert_count
	for i in 40:
		G.tick(0.1)
	var next_ok: bool = (next_txt.find("Harvester") >= 0) if refinery else true
	var alert_ok: bool = (main.hud.alert_count > alerts0) if refinery else true
	G.Features._snap["states"]["protect_harvesters"] = was_st
	var ok: bool = off_ok and guard_ok and home_ok and order_ok and auto_ok and retask_ok and next_ok and alert_ok
	print("HARVGUARD %s off=%s guards=%d home=%d guard_ok=%s home_ok=%s order=%s auto=%s retask=%s next=%s alert=%s refinery=%s %s" % [
		"PASS" if ok else "FAIL", off_ok, guards, home_n, guard_ok, home_ok, order_ok, auto_ok, retask_ok, next_ok, alert_ok, refinery, dbg if not ok else ""])
	main.end_test(0 if ok else 1)
