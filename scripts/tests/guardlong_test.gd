# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=guardlong. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._gl.is_empty():
		var h = null
		for u in G.units:
			if u.team == G.PLAYER and u.kind == "harvester":
				h = u
				break
		if h == null:
			print("GUARDLONG FAIL no player harvester")
			main.get_tree().quit()
			return
		var gs: Array = []
		for i in 2:
			gs.append(main.spawn_unit("trooper", G.PLAYER, h.position + Vector3(4.0 + i * 2.0, 0.0, 3.0)))
		G.rebuild_hash()
		G.issue(G.PLAYER, {"type": "guard", "units": gs, "target": h})
		main._gl = {"h": h, "gs": gs, "t0": G.time, "broken": "", "states": {}, "end": "survived"}
		return
	var h = main._gl["h"]
	var gs: Array = main._gl["gs"]
	if G.game_over:   # the base fell before 10 minutes: judged on what happened until then
		print("GUARDLONG %s game over at %.0fs broken=%s" % ["PASS" if main._gl["broken"] == "" else "FAIL", G.time - main._gl["t0"], main._gl["broken"]])
		main.get_tree().quit()
		return
	for u in G.units:   # job #166: no unit position may ever be NaN or infinite
		var up: Vector3 = u.position
		if not (is_finite(up.x) and is_finite(up.y) and is_finite(up.z)) and main._gl["broken"] == "":
			main._gl["broken"] = "non-finite position: %s team %d at %.0fs" % [u.kind, u.team, G.time - main._gl["t0"]]
	var h_alive: bool = is_instance_valid(h) and h.alive
	if h_alive:
		h.hp = h.max_hp   # the enemy may not decide the test: the harvester is kept alive for the full 10 minutes
	main._gl["states"][h.hstate if h_alive else "dead"] = true
	for g in gs:
		var g_alive: bool = is_instance_valid(g) and g.alive
		if h_alive and g_alive and g.guard_of != h and main._gl["broken"] == "":
			main._gl["broken"] = "guard ended at %.0fs (order=%s)" % [G.time - main._gl["t0"], g.order]
	if not h_alive and main._gl["end"] == "survived":
		main._gl["end"] = "harvester died at %.0fs (guard ending then is fine)" % (G.time - main._gl["t0"])
	var done: bool = G.time - main._gl["t0"] >= 600.0 or (not h_alive and main._gl["broken"] == "")
	if main._gl["broken"] != "" or done:
		var trips: bool = main._gl["states"].has("unload") or main._gl["states"].has("to_ref") or not h_alive
		var ok: bool = main._gl["broken"] == "" and trips
		print("GUARDLONG %s %s broken=%s states=%s" % ["PASS" if ok else "FAIL", main._gl["end"], main._gl["broken"], str(main._gl["states"].keys())])
		main.get_tree().quit()
