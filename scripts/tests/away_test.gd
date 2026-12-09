# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=away. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var st = G.staff[G.PLAYER]
	if main._aw.is_empty():
		var hq = st.away.hq()
		if hq == null:
			print("AWAY FAIL no HQ")
			main.get_tree().quit()
			return
		var c: Vector3 = hq.position
		var us: Array = []
		for i in 4:
			us.append(main.spawn_unit("trooper", G.PLAYER, c + Vector3(5.0 + i, 0.0, 3.0)))
		var sq = us[0].squad
		if sq == null:
			print("AWAY FAIL no squad")
			main.get_tree().quit()
			return
		for u in us:
			sq.add(u)
		main.spawn_unit("trooper", 1 - G.PLAYER, c + Vector3(30.0, 0.0, 0.0))
		main._aw = {"us": us, "sq": sq, "hq": hq, "ph": 0, "qm0": st.qm_auto, "t0": main.test_t}
		return
	var us2: Array = main._aw["us"]
	var sq2 = main._aw["sq"]
	var h = main._aw["hq"]
	var ph: int = main._aw["ph"]
	if ph == 0 and main.test_t - main._aw["t0"] > 3.0:
		st.toggle_away()
		main._aw["ph"] = 1
		main._aw["on"] = st.away.on
	elif ph == 1 and main.test_t - main._aw["t0"] > 35.0:
		var far := 0.0
		for u in us2:
			if is_instance_valid(u) and u.alive:
				far = maxf(far, u.position.distance_to(h.position))
		main._aw["range_ok"] = far <= st.away.RANGE + 6.0
		main._aw["far"] = far
		main._aw["ph"] = 2
	elif ph == 2 and main.test_t - main._aw["t0"] > 40.0:
		var lead = us2[0]
		main._aw["p0"] = lead.position
		G.issue(G.PLAYER, {"type": "move", "units": [lead], "pos": h.position + Vector3(60.0, 0.0, 0.0)})
		main._aw["ph"] = 3
	elif ph == 3 and main.test_t - main._aw["t0"] > 46.0:
		var lead2 = us2[0]
		var moved: bool = lead2.position.distance_to(main._aw["p0"]) > 3.0
		main._aw["cancel_ok"] = sq2.locked and (lead2.order == "move" or moved)
		h.hp = h.max_hp * 0.3
		main._aw["ph"] = 4
	elif ph == 4 and main.test_t - main._aw["t0"] > 54.0:
		main._aw["trouble_ok"] = st.away.trouble and G.paused
		if G.paused and G.hud.main != null:
			G.hud.main._toggle_pause()
		h.hp = h.max_hp
		st.toggle_away()
		var restored: bool = st.qm_auto == main._aw["qm0"] and not sq2.locked and not st.away.on
		var ok: bool = main._aw["on"] and main._aw["range_ok"] and main._aw["cancel_ok"] and main._aw["trouble_ok"] and restored
		print("AWAY %s on=%s range=%s(far %.1f) cancel=%s trouble_pause=%s restore=%s" % [
			"PASS" if ok else "FAIL", main._aw["on"], main._aw["range_ok"], main._aw["far"], main._aw["cancel_ok"],
			main._aw["trouble_ok"], restored])
		main.get_tree().quit()
