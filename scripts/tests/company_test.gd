# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=company. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #181 SHARDFALL_TEST=company: a tank squad takes infantry (about 1 per tank, at least 2) as new men
## join; the top-up pulls free infantry from a pure infantry squad; idle infantry walk back to their tanks and step
## in front on contact; the card line shows the mix; the officer is an infantryman; the switch turns it all off.
func tick(_delta: float) -> void:
	G.Features._snap["states"]["officers_lead"] = "off"   # this check needs squads that wait for orders
	G.free_officers = G.SquadScript.MAX_OFFICERS   # this is about who joins whom, not promotion
	for u in G.units.duplicate():
		if u.squad != null:
			u.squad.remove(u)
		if u.team == G.PLAYER and (u.kind == "harvester" or u.weapon != ""):
			u.alive = false
			G.units.erase(u)
	G.squads[G.PLAYER] = []
	G.Company.reset()
	G.HarvGuard.reset()
	var was_truce: bool = G.Truce.active
	G.Truce.active = false   # find_enemy sees nobody during a truce
	var was_st = G.Features._snap.get("states", {}).get("hill_garrison", "auto")
	G.Features._snap["states"]["hill_garrison"] = "off"
	var base: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
	var o: Vector3 = base + Vector3(16.0, 0.0, 0.0)
	# 1. three tanks, then troopers arriving one by one
	var tanks: Array = []
	for i in 3:
		tanks.append(main.spawn_unit("tank", G.PLAYER, o + Vector3(0.0, 0.0, i * 3.0)))
	var sq = tanks[0].squad
	var short1: bool = true   # (the old infantry_short hint was replaced by the tank ratio, tested below)
	var men: Array = []
	for i in 3:
		men.append(main.spawn_unit("trooper", G.PLAYER, o + Vector3(-8.0, 0.0, i * 2.0)))
	var join_ok: bool = men.all(func(m): return m.squad == sq)
	var kinds: String = G.Company.kind_of(sq.living())
	var leader_ok: bool = G.squad_class(sq.leader) == "infantry"
	var card: String = G.SquadView.company_line(sq)
	var card_ok: bool = card.contains("3 vehicles") and card.contains("3 infantry") and G.SquadView.squad_word(sq).begins_with("Company")
	var short2: bool = false
	# 2. a pure infantry squad far away; a new 2-tank company in need pulls a spare man
	var pure: Array = []
	for i in 6:
		pure.append(main.spawn_unit("trooper", G.PLAYER, base + Vector3(-20.0, 0.0, 14.0 + i * 1.5)))
	var pure_sq = pure[0].squad
	var pure_ok: bool = pure_sq != sq and G.Company.kind_of(pure_sq.living()) == "infantry" and pure_sq.living().size() >= 5
	var inf_before: int = G.Company.counts(sq.living())["inf"]
	for i in 3:
		main.spawn_unit("tank", G.PLAYER, o + Vector3(6.0, 0.0, i * 3.0))   # a 4th joins, then a second company forms
	var tank_sq2 = null
	for q in G.squads[G.PLAYER]:
		if q != sq and G.Company.counts(q.living())["veh"] > 0:
			tank_sq2 = q
	var topup_ok: bool = false
	if tank_sq2 != null:
		for i in 80:
			G.tick(0.1)
		topup_ok = G.Company.counts(tank_sq2.living())["inf"] >= 2 and G.Company.topped > 0
	# 3. station: a straggler far from the tanks gets a move order back to them
	var far = men[0]
	far.position = o + Vector3(-30.0, 0.0, 0.0)
	far.order = "idle"
	for i in 30:
		G.tick(0.1)
	var vc: Vector3 = G.Company._vehicle_centre(sq.living())
	var station_ok: bool = far.order == "move" and far.goal.distance_to(vc) < 12.0
	# 4. contact: a foe near the tanks: an idle man steps toward it
	var foe = main.spawn_unit("trooper", G.ENEMY, vc + Vector3(14.0, 0.0, 0.0))
	foe.max_hp = 99999.0   # the tanks must not kill it before the infantry react
	foe.hp = 99999.0
	var scr = men[1]
	scr.position = vc + Vector3(-3.0, 0.0, 0.0)
	scr.order = "idle"
	for i in 30:
		G.rebuild_hash()
		G.tick(0.1)
	var screen_ok: bool = scr.order != "idle" and scr.goal.x > vc.x
	foe.alive = false
	G.units.erase(foe)
	# 5. switch off: old rule, tanks and troopers apart
	G.Features._snap["states"]["mixed_companies"] = "off"
	var t_off = main.spawn_unit("tank", G.PLAYER, o + Vector3(20.0, 0.0, 20.0))
	var m_off = main.spawn_unit("trooper", G.PLAYER, o + Vector3(21.0, 0.0, 20.0))
	var off_ok: bool = t_off.squad != m_off.squad and G.Company.want_vehicle(G.PLAYER)
	G.Features._snap["states"].erase("mixed_companies")
	G.Truce.active = was_truce
	G.Features._snap["states"]["hill_garrison"] = was_st
	# 6. build ratio: 1 tank per harvester, 2 after an attack, back to 1 after the calm period
	G.Features._snap["states"].erase("mixed_companies")
	G.Company.attacked_t = [-INF, -INF]
	var hv := 0
	for u in G.units:
		if u.team == G.PLAYER and u.kind == "harvester":
			hv += 1
	for i in maxi(0, 3 - hv):
		main.spawn_unit("harvester", G.PLAYER, base + Vector3(-10.0, 0.0, 30.0 + i * 3.0))
	var target0: int = G.Company.tank_target(G.PLAYER)
	G.Company.note_attacked(G.PLAYER)
	var target1: int = G.Company.tank_target(G.PLAYER)
	G.time += G.Company.CALM + 5.0
	var target2: int = G.Company.tank_target(G.PLAYER)
	var ratio_ok: bool = target0 == 3 and target1 == 6 and target2 == 3 and not G.Company.want_vehicle(G.PLAYER) == (G.Company.vehicles(G.PLAYER) >= 3)
	# 7. size cap: nine new troopers make a squad of 7 and one of 2
	var cap_men: Array = []
	for i in 9:
		cap_men.append(main.spawn_unit("trooper", G.PLAYER, base + Vector3(-30.0, 0.0, -20.0 + i * 1.2)))
	var cap_ok: bool = false
	var most := 0
	var cap_over := false
	for q in G.squads[G.PLAYER]:
		var f: int = G.Company.foot(q.living())
		most = maxi(most, f)
		cap_over = cap_over or f > G.Company.INFANTRY_CAP
	cap_ok = most == G.Company.INFANTRY_CAP and not cap_over and cap_men.all(func(m): return m.squad != null)
	var ok: bool = ratio_ok and cap_ok and short1 and join_ok and kinds == "mixed" and leader_ok and card_ok and short2 == false and pure_ok and topup_ok and station_ok and screen_ok and off_ok
	print("COMPANY %s short1=%s join=%s kind=%s leader_inf=%s card=%s('%s') short2=%s pure=%s topup=%s station=%s screen=%s off=%s ratio=%s(%d/%d/%d) cap=%s inf_before=%d" % ["PASS" if ok else "FAIL", short1, join_ok, kinds, leader_ok, card_ok, card, short2, pure_ok, topup_ok, station_ok, screen_ok, off_ok, ratio_ok, target0, target1, target2, cap_ok, inf_before])
	main.end_test(0 if ok else 1)
