# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=scrap. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=scrap (change #28): a destroyed building leaves rubble worth 25% of its price; with every
## crystal field empty, an idle player harvester drives to it, carries it home and the credits rise by that much.
func tick(_delta: float) -> void:
	if main._sv.is_empty():
		var h = null
		for u in G.units:
			if u.team == G.PLAYER and u.kind == "harvester":
				h = u
		var b = main.spawn_building("barracks", G.ENEMY, Vector2i(26, 66), true)
		var cost := float(b.stats["cost"])
		b.die()
		var rub = null
		for c in G.crystals:
			if c.is_wreck:
				rub = c
			else:
				c.amount = 0.0
		var want := cost * G.RUBBLE
		var ok_amt: bool = rub != null and absf(rub.amount - want) < 0.01
		print("SCRAP rubble=%s expected=%.0f (cost %.0f) amount_ok=%s" % [str(rub.amount) if rub != null else "none", want, cost, ok_amt])
		h.cargo = 0.0
		h.start_harvest(null)
		main._sv = {"h": h, "money0": G.money[0], "want": want, "amt_ok": ok_amt}
		return
	var gained: float = G.money[0] - main._sv["money0"]
	if gained >= main._sv["want"] * 0.6 or main.test_t > 120.0:
		var ok: bool = main._sv["amt_ok"] and gained >= main._sv["want"] * 0.6
		print("SCRAP t=%d gained=%d of %d: %s" % [int(main.test_t), int(gained), int(main._sv["want"]), "PASS" if ok else "FAIL"])
		main.get_tree().quit()
