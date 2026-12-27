# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=roles. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._ro.is_empty():
		var bp: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		var mk := func(at: Vector3, n: int, role: String):
			var us: Array = []
			for i in n:
				us.append(main.spawn_unit("trooper", G.PLAYER, at + Vector3(i, 0.0, 0.0)))
			var sq = G.SquadScript.new(G.PLAYER, "T" + role)
			G.squads[G.PLAYER].append(sq)
			for u in us:
				if u.squad != null:
					u.squad.remove(u)
				sq.add(u)
			sq.set_role(role)
			return sq
		main._ro["bp"] = bp
		main._ro["def"] = mk.call(bp + Vector3(8.0, 0.0, 8.0), 3, "defense")
		var h = main.spawn_unit("harvester", G.PLAYER, bp + Vector3(-12.0, 0.0, 14.0))
		main._ro["h"] = h
		main._ro["esc"] = mk.call(bp + Vector3(-8.0, 0.0, 14.0), 3, "escort")
		main._ro["esc"].escort_pref = h   # this one: the map has its own harvester, and he would take the nearest
		main._ro["str"] = mk.call(bp + Vector3(12.0, 0.0, -4.0), 3, "strike")
		# High ground: a sandbox hill 14 m from the base (only if the map has none), squad starts on the flat.
		var hc := G.cell_of(bp + Vector3(-14.0, 0.0, -14.0))
		G.set_level(hc - Vector2i(3, 3), Vector2i(7, 7), 1)
		main._ro["hg_anchor"] = bp + Vector3(-14.0, 0.0, -14.0)
		main._ro["hg"] = mk.call(bp + Vector3(-4.0, 0.0, -4.0), 3, "highground")
		main._ro["hg"].role_anchor = main._ro["hg_anchor"]
		main._ro["t0"] = main.test_t
		main._ro["phase"] = 0
		var eb = null
		for b in G.buildings:
			if b.team == G.ENEMY and b.alive:
				eb = b
				break
		main._ro["eb"] = eb
		main._ro["str_d0"] = main._ro["str"]._centre().distance_to(eb.position)
		return
	var bp: Vector3 = main._ro["bp"]
	if main._ro["phase"] == 0:
		if main.test_t - main._ro["t0"] < 4.0:
			return
		# Hit a building with an enemy trooper close by, and send the harvester away.
		var tb = G.nearest_building(G.PLAYER, "hq", bp)
		var foe = main.spawn_unit("trooper", G.ENEMY, tb.position + Vector3(10.0, 0.0, 6.0))
		main._ro["foe"] = foe
		tb.take_damage(20.0, "rifle", foe)
		main._ro["h0"] = main._ro["h"].position
		G.issue(G.PLAYER, {"type": "move", "units": [main._ro["h"]], "pos": main._ro["h"].position + Vector3(25.0, 0.0, 0.0)})
		main._ro["phase"] = 1
		main._ro["t1"] = main.test_t
		return
	if main._ro["phase"] == 1:
		var st = main._ro["str"]
		if not st.living().is_empty():
			main._ro["str_min"] = minf(main._ro.get("str_min", 1e9), st._centre().distance_to(main._ro["eb"].position))
			main._ro["str_state"] = st.role_state
		if main._ro["def"].role_state == "fight":
			main._ro["def_fought"] = true
		if main.test_t - main._ro["t1"] > 10.0:   # judged over the trip: at one moment the harvester may just have driven off
			main._ro["d_sum"] = main._ro.get("d_sum", 0.0) + main._ro["esc"]._centre().distance_to(main._ro["h"].position)
			main._ro["d_n"] = main._ro.get("d_n", 0) + 1
		if main.test_t - main._ro["t1"] < 40.0:
			return
		var foe = main._ro["foe"]
		var foe_dead: bool = not is_instance_valid(foe) or not foe.alive
		var ok_def: bool = main._ro.get("def_fought", false) or foe_dead
		print("ROLES defense %s fought=%s foe_dead=%s" % ["PASS" if ok_def else "FAIL", main._ro.get("def_fought", false), foe_dead])
		var h = main._ro["h"]
		var esc = main._ro["esc"]
		var dist: float = main._ro["d_sum"] / main._ro["d_n"]
		var moved: float = h.position.distance_to(main._ro["h0"])
		print("ROLES escort %s average_dist=%.1f harvester_moved=%.1f" % ["PASS" if (not esc.living().is_empty() and dist < 11.0 and moved > 10.0) else "FAIL", dist, moved])
		var s = main._ro["str"]
		var d1: float = main._ro.get("str_min", 1e9)
		var ok_s: bool = d1 < main._ro["str_d0"] - 15.0
		print("ROLES strike %s state=%s dist_start=%.1f closest=%.1f alive=%d" % ["PASS" if ok_s else "FAIL", main._ro.get("str_state", ""), main._ro["str_d0"], d1, s.living().size()])
		var hg = main._ro["hg"]
		var lv: int = G.level_at(hg._centre())
		print("ROLES highground %s level=%d note=%s" % ["PASS" if lv >= 1 else "FAIL", lv, hg.role_note if hg.role_note != "" else "terrain heights used (hill made by test)"])
		main.end_test()
