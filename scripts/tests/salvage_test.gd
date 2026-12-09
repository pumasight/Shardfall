# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=salvage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Blows up an enemy tank next to the player's harvester (should leave a wreck it salvages),
## and parks a damaged tank by a new War Factory (should get repaired for credits).
func tick(_delta: float) -> void:
	if main._sv.is_empty():
		var h = null
		for u in G.units:
			if u.team == G.PLAYER and u.kind == "harvester":
				h = u
		var et = main.spawn_unit("tank", G.ENEMY, h.position + Vector3(6, 0, -4))
		et.die()
		h.start_harvest(null)
		main.spawn_building("factory", G.PLAYER, Vector2i(26, 66), true)
		var t = null
		for u in G.units:
			if u.team == G.PLAYER and u.kind == "tank":
				t = u
		t.hp = 100.0
		t.cmd_move(Vector3(58, 0, 145))
		main._sv = {"tank": t, "money0": G.money[0], "wrecks0": G.crystals.filter(func(c): return c.is_wreck).size(), "w": G.crystals.filter(func(c): return c.is_wreck)}
		print("SALVAGE start wrecks=%d money=%d harvester_target_is_wreck=%s" % [main._sv["wrecks0"], G.money[0], h.crystal != null and h.crystal.is_wreck])
		return
	if int(main.test_t * 2) % 10 == 0 and main.test_t - main._sv.get("last", 0.0) >= 5.0:
		main._sv["last"] = main.test_t
		var w = main._sv["w"][0] if main._sv["w"].size() > 0 else null
		var t = main._sv["tank"]
		print("t=%2d wreck_left=%s money=%d tank_hp=%d" % [int(main.test_t), ("%d" % w.amount) if is_instance_valid(w) else "gone", G.money[0], int(t.hp)])
		for u in G.units:
			if u.team == G.PLAYER and u.kind == "harvester":
				print("   harv pos=%s state=%s order=%s tgt=%s path=%s/%d back=%.1f" % [u.position, u.hstate, u.order, u.crystal.position if u.crystal != null and is_instance_valid(u.crystal) else null, u.path_i, u.path.size(), u.back_t])
	if main.test_t > 60.0:
		main.get_tree().quit()
