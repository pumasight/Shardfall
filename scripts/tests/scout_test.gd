# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=scout. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=scout: one scout, no orders, 240 s of game time. It must stay alive and the share of coarse
## map cells ever seen (by anyone) must grow past 40%. Also checks enemy units ignore it beyond G.SCOUT_STEALTH.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var s = main.spawn_unit("scout", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
		var e = main.spawn_unit("trooper", G.ENEMY, s.position + Vector3(12.0, 0.0, 0.0))
		var hidden: bool = G.find_enemy(G.ENEMY, e.position, 30.0, false) != s
		e.free()
		G.units.erase(e)
		main._scn = {"s": s, "t0": G.time, "hidden": hidden}
		print("SCOUT start hidden_at_12m=%s" % hidden)
		return
	var s = main._scn["s"]
	if not is_instance_valid(s) or not s.alive:
		print("SCOUT FAIL scout died")
		main.get_tree().quit()
		return
	if G.time - main._scn["t0"] < 240.0:
		return
	var n := 0
	for v in G.explored:
		if v >= 0.0:
			n += 1
	var frac: float = float(n) / float(G.XC * G.XC)
	var ok: bool = frac > 0.4 and main._scn["hidden"]
	print("SCOUT %s explored=%.0f%% fled=%d hp=%.0f/%.0f hidden=%s" % ["PASS" if ok else "FAIL", frac * 100.0, s.scout_fled, s.hp, s.max_hp, main._scn["hidden"]])
	main.get_tree().quit()
