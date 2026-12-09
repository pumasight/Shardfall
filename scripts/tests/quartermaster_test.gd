# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=quartermaster. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=quartermaster: with 3000 credits, barracks and factory built, AUTO on must queue units within
## 15 s; AUTO off must queue nothing for 10 s. Total = queued + living player units (production moves units
## from queue to field, so the total only grows when the Quartermaster queues something).
func tick(_delta: float) -> void:
	var staff = G.staff[G.PLAYER]
	if main._st.is_empty():
		var c := Vector2i(30, 60)
		for kind in ["barracks", "factory"]:
			for i in 40:
				if G.area_free(c, G.BUILDINGS[kind]["size"]):
					main.spawn_building(kind, G.PLAYER, c, true)
					break
				c += Vector2i(4, 0)
		G.money[G.PLAYER] = 3000
		staff.qm_auto = true
		main._st = {"t0": main.test_t, "phase": 1, "base": main._qm_total()}
		return
	if main._st["phase"] == 1:
		if main.test_t - main._st["t0"] < 15.0:
			return
		var grown: int = main._qm_total() - main._st["base"]
		print("QM on %s queued_or_built=%d" % ["PASS" if grown >= 3 else "FAIL", grown])
		staff.qm_auto = false
		G.money[G.PLAYER] = 3000
		main._st = {"t0": main.test_t, "phase": 2, "base": main._qm_total()}
		return
	if main.test_t - main._st["t0"] < 10.0:
		return
	var grown2: int = main._qm_total() - main._st["base"]
	print("QM off %s queued=%d" % ["PASS" if grown2 == 0 else "FAIL", grown2])
	main.get_tree().quit()
