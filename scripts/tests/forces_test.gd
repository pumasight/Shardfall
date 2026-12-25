# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=forces: the status card lists troops and vehicles by kind.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	for u in G.units_of(G.PLAYER):
		if u.team == G.PLAYER:
			u.team = G.ENEMY
	for k in ["trooper", "trooper", "rocket", "tank"]:
		main.spawn_unit(k, G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var t: String = main.forces_text()
	var ok: bool = t.contains("Troops 3\n  Trooper 2\n  Rocket 1") and t.contains("Vehicles 1\n  Tank 1") and t.contains("Harvesters 0")
	print("forces: ", t.replace("\n", " / "))
	print("forces: PASS" if ok else "forces: FAIL")
	main.end_test()
