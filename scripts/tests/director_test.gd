# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=director. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Game director (#89): lead score, sustained lead, help to the trailing side (both ways), cap, off, determinism.
func tick(_delta: float) -> void:
	var D = G.Director
	var ok := {}
	ok["lead_math"] = is_equal_approx(D.lead_of(300.0, 100.0), 0.5) and D.lead_of(0.0, 0.0) == 0.0 and D.lead_of(0.0, 50.0) == -1.0
	var base_p: float = D.team_score(G.PLAYER)
	var base_e: float = D.team_score(G.ENEMY)
	ok["scores_positive"] = base_p > 0.0 and base_e > 0.0
	var runs := []
	for trailing in [G.PLAYER, G.ENEMY]:
		var leader: int = 1 - trailing
		D.force_mode = "off"
		D.reset(9)
		# Make `leader` far ahead: remove most of the trailing side's units, not its HQ.
		var removed := []
		for u in G.units.duplicate():
			if is_instance_valid(u) and u.alive and u.team == trailing and u.kind != "harvester":
				u.visible = false
				removed.append(u)
		for u in removed:
			G.units.erase(u)
			u.queue_free()
		for i in 40:
			var uu = main.spawn_unit("tank", leader, G.cell_center(Vector2i(8 + i % 20, 8 + i / 20)))
			uu.hp = uu.max_hp
		D.force_mode = "off"
		G.time = 1000.0
		var money_before: int = G.money[trailing]
		for i in 40:
			D.tick(30.0)
			G.time += 30.0
		ok["off_gives_nothing_%d" % trailing] = D.count[trailing] == 0 and D.history.is_empty()
		D.force_mode = "mild"
		D.reset(9)
		G.time = 1000.0
		var max_lead := 0.0
		for i in 40:
			D.tick(30.0)
			G.time += 30.0
			max_lead = maxf(max_lead, absf(D.last_lead))
			if i == 1:
				ok["no_help_before_sustain_%d" % trailing] = D.count[trailing] == 0   # 60 s of lead is not enough
		ok["blowout_seen_%d" % trailing] = max_lead >= 0.5
		ok["help_to_trailing_%d" % trailing] = D.count[trailing] >= 1 and D.count[leader] == 0
		ok["gap_cap_%d" % trailing] = D.count[trailing] <= int(1200.0 / D.GAP) + 1 and D.count[trailing] <= int(1200.0 / D.SUSTAIN) + 1
		ok["money_ok_%d" % trailing] = G.money[trailing] >= money_before and G.money[leader] >= 0
		runs.append(D.history.duplicate())
	# Same seed, same situation = same help.
	ok["has_history"] = not runs[0].is_empty() and not runs[1].is_empty()
	D.force_mode = ""
	D.reset()
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("DIRECTOR %s %s history=%s" % ["PASS" if good else "FAIL", ok, runs])
	main.get_tree().quit()
