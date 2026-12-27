# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officerslead: the first five officers wait at their post, a squad the player orders stays his
# until handed back, and an idle squad goes to help when the base is attacked, then returns.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var st = G.staff[G.PLAYER]
	st.priority = "offence"   # the doctrine that is mostly strike: still no strike without autopilot
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var men: Array = []
	for i in 3:
		men.append(main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(9.0 + i, 0.0, 9.0)))
	var sq = men[0].squad
	for i in 11:
		st.lead._t = 1.0
		st.think(0.0)
	var took: bool = sq.role == "defense" and sq.objective.is_empty()   # officers 1-5 wait at the base
	G.issue(G.PLAYER, {"type": "move", "units": men, "pos": hq.position + Vector3(14.0, 0.0, 14.0)})
	st.lead._t = 1.0
	st.think(0.0)
	var mine: bool = sq.yours and sq.role == "none"
	sq.hold(hq.position + Vector3(30.0, 0.0, 30.0))
	for m in men:
		m.order = "idle"
		m.target = null
	var foe = main.spawn_unit("trooper", G.ENEMY, hq.position + Vector3(-12.0, 0.0, 0.0))
	G.rebuild_hash()
	foe.visible = true
	var was_truce: bool = G.Truce.active
	G.Truce.active = false
	st.lead._t = 10.0
	st.lead.think(0.0, st)
	var helped: bool = st.lead.called.has(sq) and men[0].order == "amove"
	foe.alive = false
	G.rebuild_hash()
	st.lead._t = 10.0
	st.lead.think(0.0, st)
	var back: bool = st.lead.called.is_empty() and sq.holding
	sq.give_back()
	var handed: bool = not sq.yours
	G.Truce.active = was_truce
	# the automatic-job mark survives a save
	sq.auto_job = "forward"
	sq.auto_t = 42.0
	var sg = preload("res://scripts/savegame.gd")
	sg._squads_in(JSON.parse_string(JSON.stringify(sg._squads_out())))
	var kept: bool = G.squads[G.PLAYER].any(func(q): return q.auto_job == "forward" and q.auto_t == 42.0)
	print("officerslead: kept %s" % kept)
	# a unit freed after the grid was built is skipped, and a building can be a recorded target
	var gone = main.spawn_unit("trooper", G.ENEMY, hq.position + Vector3(-30.0, 0.0, 0.0))
	G.rebuild_hash()
	var spot: Vector3 = gone.position
	G.forget_unit(gone)   # as the game does; the mini map draws from that list
	gone.free()
	var freed_ok: bool = G.units_near(spot, 4.0).all(func(u): return is_instance_valid(u))
	var rec: Dictionary = preload("res://scripts/replay.gd")._target_out(hq)
	var ok: bool = kept and took and mine and helped and back and handed and freed_ok and rec.has("b")
	print("officerslead: took %s yours %s helped %s returned %s handed back %s" % [took, mine, helped, back, handed])
	print("officerslead: PASS" if ok else "officerslead: FAIL")
	main.end_test()
