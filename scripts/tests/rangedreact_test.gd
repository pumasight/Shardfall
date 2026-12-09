# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=rangedreact. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var c := Vector3(18.0, 0.0, 120.0)
	for u in G.units.duplicate():
		u.queue_free()
		G.units.erase(u)
	# A: known shooter out of reach -> trooper charges it after the delay (and not before).
	var tr = main.spawn_unit("trooper", G.PLAYER, c)
	var sn = main.spawn_unit("sniper", G.ENEMY, c + Vector3(26.0, 0.0, 0.0))
	var eye = main.spawn_unit("trooper", G.PLAYER, c + Vector3(14.0, 0.0, 6.0))   # its eyes see the sniper
	G.rebuild_hash()
	tr.threat = sn
	tr.hurt_t = 3.0
	tr.think_t = 99.0
	G.RangedReact.think(tr)
	var early_none: bool = tr.rr_mode == "" and tr.order == "idle"
	for i in 6:
		tr.hurt_t = 3.0
		G.RangedReact.think(tr)
	var charged: bool = tr.rr_mode == "charge" and tr.order == "attack" and tr.target == sn
	# B: unseen shooter -> trooper steps away from it.
	var tb = main.spawn_unit("trooper", G.PLAYER, c + Vector3(0.0, 0.0, 60.0))
	var mo = main.spawn_unit("sniper", G.ENEMY, c + Vector3(30.0, 0.0, 60.0))
	G.rebuild_hash()
	var seen_b: bool = G.team_sees(G.PLAYER, mo.position)
	tb.threat = mo
	for i in 6:
		tb.hurt_t = 3.0
		G.RangedReact.think(tb)
	var hid: bool = tb.rr_mode == "hide" and tb.order == "move" and tb.path.size() >= 0 \
		and tb.goal.distance_to(mo.position) > tb.position.distance_to(mo.position)
	# C: the same unit with a player move order does not react; a hurt unit leaves it to the retreat rules.
	var tc = main.spawn_unit("trooper", G.PLAYER, c + Vector3(0.0, 0.0, -40.0))
	tc.order = "move"
	tc.threat = mo
	for i in 6:
		tc.hurt_t = 3.0
		G.RangedReact.think(tc)
	var obeys: bool = tc.rr_mode == ""
	# D: the enemy side waits at least the floor and never reacts on a shooter its team cannot see... floor check.
	var floor_ok: bool = G.RangedReact.delay_for(G.ENEMY) >= G.RangedReact.AI_DELAY_FLOOR and G.RangedReact.delay_for(G.ENEMY) > G.RangedReact.delay_for(G.PLAYER)
	# E: feature off -> nothing.
	G.Features.on("ranged_counters")   # loads the snapshot (in memory only, nothing saved)
	var old_st = G.Features._snap["states"].get("ranged_counters", "auto")
	G.Features._snap["states"]["ranged_counters"] = "off"
	var te = main.spawn_unit("trooper", G.PLAYER, c + Vector3(0.0, 0.0, -80.0))
	te.threat = sn
	for i in 6:
		te.hurt_t = 3.0
		G.RangedReact.think(te)
	var off_ok: bool = te.rr_mode == ""
	G.Features._snap["states"]["ranged_counters"] = old_st
	var ok: bool = early_none and charged and not seen_b and hid and obeys and floor_ok and off_ok
	print("RANGEDREACT %s early_none=%s charged=%s unseen=%s hid=%s obeys=%s floor=%s off=%s" % [
		"PASS" if ok else "FAIL", early_none, charged, not seen_b, hid, obeys, floor_ok, off_ok])
	main.get_tree().quit()
