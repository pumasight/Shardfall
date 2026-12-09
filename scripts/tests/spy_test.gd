# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=spy. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Change #56 SHARDFALL_TEST=spy: refused before the endgame; in the endgame one can be queued, a second is
## refused, cancelling frees the slot; a spy killed on the way records nothing; a spy that reaches the enemy
## Command Center records the enemy buildings as ghosts and is spent.
func tick(_delta: float) -> void:
	var P := G.PLAYER
	if main._scn.is_empty():
		G.time = 10.0
		main.ai.think = 99.0  # keep the enemy's own build tick out of the test
		for u in G.units.duplicate():  # the enemy's starting troops would shoot the spy on its way
			if u.team == G.ENEMY:
				u.die()
		main.spawn_building("barracks", P, main._quiet_cell(Vector2i(3, 3)), true)
		G.money[P] = 5000
		var ok := {}
		ok["feature_on"] = G.Features.on("spies")
		ok["refused_early"] = not G.can_train(P, "spy")
		G.time = 650.0  # endgame with the default 15 min par
		ok["allowed_endgame"] = G.can_train(P, "spy")
		ok["queued"] = G.queue_unit(P, "spy")
		ok["second_refused"] = not G.can_train(P, "spy")
		ok["cancel_frees"] = G.cancel_unit(P, "spy") and G.can_train(P, "spy")
		G.queue_unit(P, "spy")  # the slot is used again
		G.queues[P]["barracks"].clear()  # no production during the test
		var bp: Vector3 = G.nearest_building(P, "hq", Vector3.ZERO).position
		var enemy_hq: Vector3 = G.nearest_building(G.ENEMY, "hq", bp).position
		var n_enemy: int = G.Spies.snapshot(G.ENEMY).size()
		var dead = main.spawn_unit("spy", P, bp + Vector3(12.0, 0.0, 0.0))
		dead.die()
		main._update_spies()
		ok["killed_no_snapshot"] = main.spy_ghosts.is_empty()
		var s = main.spawn_unit("spy", P, bp + Vector3(12.0, 0.0, 0.0))
		s.hp = 9999.0  # enemy turrets would kill a 30 HP spy on the way; this test checks the arrival path
		s.cmd_move(enemy_hq)
		main._scn = {"ok": ok, "s": s, "t0": G.time, "n_enemy": n_enemy}
		return
	# Stage 2 (Change #56 step 2): the enemy AI queues its own spy and sends it at the player's base.
	if main._scn.has("ai"):
		main._spy_ai_stage()
		return
	var sp = main._scn["s"]
	var sp_gone: bool = not is_instance_valid(sp) or not sp.alive
	if not sp_gone and G.time - main._scn["t0"] < 150.0:
		return
	var ok: Dictionary = main._scn["ok"]
	ok["reached_snapshot"] = main.spy_ghosts.size() > 0 and main.spy_ghosts.size() == main._scn["n_enemy"]
	ok["spy_spent"] = sp_gone
	main._scn["ai"] = {"ok": {}, "stage": 0}
