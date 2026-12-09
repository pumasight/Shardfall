# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sniper. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=sniper (change #44): a sniper 30 m from an enemy trooper (out of the trooper's 11 m reach) kills it
## while staying alive. A direct sniper hit on a tank removes only a small part of its health.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var c: Vector3 = bp + Vector3(24.0, 0.0, -10.0)
		var s = main.spawn_unit("sniper", G.PLAYER, c)
		var e = main.spawn_unit("trooper", G.ENEMY, c + Vector3(30.0, 0.0, 0.0))
		var tank = main.spawn_unit("tank", G.ENEMY, c + Vector3(0.0, 0.0, 80.0))
		var before: float = tank.hp
		tank.take_damage(120.0, "sniper", s)
		main._scn = {"s": s, "e": e, "t0": G.time, "last_d": 30.0, "tank_drop": before - tank.hp, "tank_max": tank.max_hp}
		print("SNIPER start tank_hit=%.1f of %.0f" % [before - tank.hp, tank.max_hp])
		return
	var s = main._scn["s"]
	var e = main._scn["e"]
	var e_alive: bool = is_instance_valid(e) and e.alive
	if e_alive and is_instance_valid(s) and s.alive:
		main._scn["last_d"] = e.edge_dist(s.position)
	if e_alive and G.time - main._scn["t0"] < 25.0:
		return
	var killed: bool = not e_alive
	var s_alive: bool = is_instance_valid(s) and s.alive
	var ok: bool = killed and s_alive and main._scn["last_d"] > 11.0 and main._scn["tank_drop"] <= 0.15 * main._scn["tank_max"]
	print("SNIPER %s trooper_killed=%s sniper_alive=%s shot_range=%.1f tank_drop=%.1f" % ["PASS" if ok else "FAIL", killed, s_alive, main._scn["last_d"], main._scn["tank_drop"]])
	main.get_tree().quit()
