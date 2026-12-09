# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=autopilot. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Autopilot test (compressed clock): autopilot at 5 s, takeover at 20 s, hand back at 50 s.
func tick(_delta: float) -> void:
	var staff = G.staff[G.PLAYER]
	if main._ap.is_empty():
		var c := Vector2i(30, 60)
		for kind in ["barracks", "factory"]:
			for i in 40:
				if G.area_free(c, G.BUILDINGS[kind]["size"]):
					main.spawn_building(kind, G.PLAYER, c, true)
					break
				c += Vector2i(4, 0)
		G.money[G.PLAYER] = 3000
		var us: Array = []
		for i in 3:
			us.append(main.spawn_unit("trooper", G.PLAYER, Vector3(10.0 + i, 0.0, 10.0)))
		var sq = us[0].squad
		for u in us:
			sq.add(u)
		main._ap = {"us": us, "sq": sq, "ph": 0, "ok": true, "base": main._qm_total()}
		return
	var sq = main._ap["sq"]
	var us: Array = main._ap["us"]
	var ph: int = main._ap["ph"]
	if ph == 0 and main.test_t > 5.0:
		staff.set_autopilot(true)
		main._ap["ph"] = 1
	elif ph == 1 and main.test_t > 20.0:
		sq.take()
		# an enemy walks up: autopilot must not give the locked squad a Hold, and a direct order must not break the squad
		main.spawn_unit("trooper", 1 - G.PLAYER, Vector3(14.0, 0.0, 10.0))
		G.issue(G.PLAYER, {"type": "move", "units": us, "pos": Vector3(20.0, 0.0, 12.0)})
		main._ap["ph"] = 2
	elif ph == 2 and main.test_t > 45.0:
		var in_squad: bool = us.all(func(u): return not is_instance_valid(u) or not u.alive or u.squad == sq)
		main._ap["ok"] = main._ap["ok"] and in_squad and not sq.holding and sq.locked
		print("AUTOPILOT taken: in_squad=%s holding=%s locked=%s" % [in_squad, sq.holding, sq.locked])
		main._ap["ph"] = 3
	elif ph == 3 and main.test_t > 50.0:
		sq.give_back()
		main._ap["ph"] = 4
	elif ph == 4 and main.test_t > 55.0:
		var grown: int = main._qm_total() - main._ap["base"]
		# Staff control is back: holding, or a defence role already engaging a foe near our base.
		var back_ok: bool = (not sq.locked) and (sq.holding or sq.role_state == "fight" or sq.living().is_empty())
		var ok: bool = main._ap["ok"] and grown >= 3 and back_ok
		staff.set_autopilot(false)
		print("AUTOPILOT %s economy_growth=%d handback_holding=%s qm_restored=%s" % ["PASS" if ok and not staff.qm_auto else "FAIL", grown, back_ok, not staff.qm_auto])
		main.get_tree().quit()
