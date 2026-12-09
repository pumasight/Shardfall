# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=bunker. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Change #55 step 1, SHARDFALL_TEST=bunker: one bunker per phase per side. A second one in the same phase is
## refused (even after the first dies), the slot frees in the next phase, and an unused slot does not carry over.
## Step 2 adds stage 2: a bunker in phase 2 shoots an enemy trooper 10 m away (it must kill it or dent it).
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		G.time = 10.0
		main.ai.think = 99.0  # stop the enemy's own build tick so its bunker slot stays free for the AI check
		var P := G.PLAYER
		main.spawn_building("barracks", P, main._quiet_cell(Vector2i(3, 3)), true)
		var ok := {}
		ok["first"] = G.can_build(P, "bunker")
		var b1 = main.spawn_building("bunker", P, main._quiet_cell(Vector2i(2, 2)), true)
		ok["second_same_phase_refused"] = not G.can_build(P, "bunker")
		b1.die()
		ok["still_refused_after_death"] = not G.can_build(P, "bunker")
		G.time = 320.0   # phase 1 (Midgame) with the default 15 min par
		ok["phase1_allowed"] = G.can_build(P, "bunker")
		main.spawn_building("bunker", P, main._quiet_cell(Vector2i(2, 2)), true)
		ok["phase1_second_refused"] = not G.can_build(P, "bunker")
		# Phase 2 (Endgame): the phase-2 slot is still one slot, and the unused enemy slots did not carry over.
		G.time = 650.0
		ok["phase2_allowed"] = G.can_build(P, "bunker")
		var b3 = main.spawn_building("bunker", P, main._quiet_cell(Vector2i(2, 2)), true)
		ok["phase2_second_refused"] = not G.can_build(P, "bunker")
		ok["no_carry_over"] = G.bunker_free(G.ENEMY) and not G.bunker_used[G.ENEMY][0]
		ok["feature_on"] = G.Features.on("bunkers")
		ok["in_build_order"] = "bunker" in G.BUILD_ORDER
		ok["tooltip_phase"] = G.Bunkers.phase_name(G.bunker_phase()) == "Endgame"
		# Stage 2: the bunker fires at a trooper 10 m away (range 16).
		var e = main.spawn_unit("trooper", G.ENEMY, b3.position + Vector3(10.0, 0.0, 0.0))
		main._scn = {"ok": ok, "b": b3, "e": e, "t0": G.time, "hp0": e.hp}
		return
	# Stage 3 (#55 step 2c): an enemy mortar 33 m away (outside bunker range, inside its own range) shoots the
	# bunker, which is given 100 HP so it can die in the test. A sensor 30 m away gives the enemy the sight.
	if not main._scn.has("m"):
		var e = main._scn["e"]
		var e_alive: bool = is_instance_valid(e) and e.alive
		if e_alive and G.time - main._scn["t0"] < 20.0:
			return
		var ok0: Dictionary = main._scn["ok"]
		ok0["bunker_fires"] = not e_alive or e.hp < main._scn["hp0"]
		ok0["bunker_alive"] = is_instance_valid(main._scn["b"]) and main._scn["b"].alive
		main._bunker_ai_stage(ok0)
		var b = main._scn["b"]
		b.hp = 100.0
		main.spawn_unit("sensor", G.ENEMY, b.position + Vector3(30.0, 0.0, 0.0))
		main.spawn_unit("mortar", G.ENEMY, b.position + Vector3(33.0, 0.0, 0.0))
		main._scn["m"] = G.time
		return
	var bb = main._scn["b"]
	if is_instance_valid(bb) and bb.alive and G.time - main._scn["m"] < 45.0:
		return
	var ok: Dictionary = main._scn["ok"]
	ok["mortar_kills_bunker"] = not (is_instance_valid(bb) and bb.alive)
	var all_ok := true
	for k in ok:
		all_ok = all_ok and bool(ok[k])
	print("BUNKER %s %s" % ["PASS" if all_ok else "FAIL", ok])
	main.get_tree().quit()
