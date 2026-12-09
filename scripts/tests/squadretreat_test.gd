# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadretreat. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var hold_p := Vector3(10.0, 0.0, 10.0)
	if main._sr.is_empty():
		var us: Array = []
		for i in 3:
			us.append(main.spawn_unit("trooper", G.PLAYER, Vector3(10.0 + i, 0.0, 10.0)))
		var sq = us[0].squad
		for u in us:
			sq.add(u)
		sq.hold(hold_p)
		main._sr = {"us": us, "sq": sq, "t0": main.test_t, "ph": 0}
		return
	var us2: Array = main._sr["us"]
	var sq2 = main._sr["sq"]
	var u0 = us2[0]
	if main._sr["ph"] == 0 and main.test_t - main._sr["t0"] > 4.0:
		# Wound the first member and put a foe next to it, then let the think loop react.
		u0.hp = u0.max_hp * 0.2
		u0.hurt_t = 2.0
		main.spawn_unit("trooper", G.ENEMY, Vector3(14.0, 0.0, 10.0))
		main._sr["t1"] = main.test_t
		main._sr["ph"] = 1
		return
	if main._sr["ph"] == 1 and main.test_t - main._sr["t1"] > 3.0:
		var ok: bool = is_instance_valid(u0) and u0.alive and u0.retreating and sq2.holding
		print("SQUADRETREAT %s retreating=%s squad_holding=%s hp=%.0f/%.0f" % ["PASS" if ok else "FAIL", str(u0.retreating), str(sq2.holding), u0.hp, u0.max_hp])
		main.get_tree().quit()
