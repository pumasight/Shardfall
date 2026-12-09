# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=allegations. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=allegations (#91): true vs false claims, capped fading effects, replies with prices, off = none, determinism.
func tick(_delta: float) -> void:
	var A = G.Allegations
	var P = G.Prisoners
	var ok := {}
	# Runs checks every 10 s of game time until a claim has been announced (or 3000 s have passed).
	var run := func(seed: int, policy: String, incident: bool, mode: int) -> Array:
		A.force_mode = mode
		A.reset(seed)
		G.Recap.entries = []
		P.reset()
		P.set_policy(G.PLAYER, policy)
		P.held[G.PLAYER] = 2
		P.held[G.ENEMY] = 0
		if incident:
			A.incidents[G.PLAYER] = 1
		G.money[G.PLAYER] = 1000
		G.time = 130.0
		for i in 300:
			A.tick(10.0)
			G.time += 10.0
			if not A.history.is_empty() and A.claims.size() > 0:
				break
		return A.history.duplicate()
	var h_off: Array = run.call(5, "poor", true, 0)
	ok["off_none"] = h_off.is_empty() and A.claims.is_empty()
	var h_true: Array = run.call(5, "poor", true, 1)
	ok["true_claim"] = not h_true.is_empty() and A.count_true >= 1 and String(h_true[0]).contains("claim true")
	ok["claim_active"] = A.claims.size() >= 1 and A.strength(G.PLAYER) > 0.9
	var mor_a: float = G.Morale.value[G.PLAYER]
	ok["surrender_cut_capped"] = A.surrender_factor(G.PLAYER) >= 1.0 - A.SURRENDER_CUT - 0.001 and A.surrender_factor(G.PLAYER) < 1.0
	ok["other_side_untouched"] = is_equal_approx(A.surrender_factor(G.ENEMY), 1.0)
	var recap_true := false
	for e in G.Recap.entries:
		if e["kind"] == "allegation" and String(e["text"]).contains("TRUE"):
			recap_true = true
	ok["truth_in_recap"] = recap_true
	# Decay: after DECAY seconds nothing is left.
	G.time += A.DECAY + 1.0
	ok["decays"] = is_equal_approx(A.strength(G.PLAYER), 0.0)
	# False claims: a Fair side with no incident is only ever accused falsely.
	var h_false: Array = run.call(8, "fair", false, 1)
	ok["false_claim"] = A.count_false >= 1 and A.count_true == 0 and String(h_false[0]).contains("claim false")
	# Replies. Denial costs 20 and weakens a false claim by half; inspection clears it; unaffordable = ignore.
	var pend := {"truth": false}
	G.money[G.PLAYER] = 1000
	A.claims = [{"accused": G.PLAYER, "strength": 1.0, "start": G.time}]
	A.respond(G.PLAYER, "denial", pend)
	ok["denial"] = G.money[G.PLAYER] == 980 and is_equal_approx(A.strength(G.PLAYER), 0.5)
	A.claims = [{"accused": G.PLAYER, "strength": 1.0, "start": G.time}]
	A.respond(G.PLAYER, "inspect", pend)
	ok["inspect_clears_false"] = G.money[G.PLAYER] == 900 and is_equal_approx(A.strength(G.PLAYER), 0.2)
	A.claims = [{"accused": G.PLAYER, "strength": 1.0, "start": G.time}]
	A.respond(G.PLAYER, "inspect", {"truth": true})
	ok["inspect_confirms_true"] = is_equal_approx(A.strength(G.PLAYER), 1.0)
	P.set_policy(G.PLAYER, "poor")
	A.incidents[G.PLAYER] = 2
	A.respond(G.PLAYER, "improve", {"truth": true})
	ok["improve"] = P.policy[G.PLAYER] == "fair" and A.incidents[G.PLAYER] == 0
	G.money[G.PLAYER] = 10
	A.claims = [{"accused": G.PLAYER, "strength": 1.0, "start": G.time}]
	A.respond(G.PLAYER, "inspect", pend)
	ok["no_negative_credits"] = G.money[G.PLAYER] == 10 and is_equal_approx(A.strength(G.PLAYER), 1.0)
	ok["auto_choice"] = A.auto_choice(G.PLAYER, true) == "improve" and A.auto_choice(G.PLAYER, false) == "ignore"
	G.money[G.PLAYER] = 500
	ok["auto_choice_pays"] = A.auto_choice(G.PLAYER, false) == "denial"
	# The player's key cycles the pending reply.
	A.pending = [{"accused": G.PLAYER, "truth": false, "start": 0.0, "respond_at": 1e9, "choice": ""}]
	ok["cycle"] = A.cycle_choice(G.PLAYER) == "ignore" and A.cycle_choice(G.PLAYER) == "denial" and A.cycle_choice(G.ENEMY) == ""
	# The timer sends the chosen reply on its own.
	A.pending[0]["respond_at"] = G.time - 1.0
	var before_money: int = G.money[G.PLAYER]
	A.force_mode = 1
	A.tick(0.1)
	ok["auto_reply_sent"] = A.pending.is_empty() and G.money[G.PLAYER] == before_money - 20
	# Determinism: same seed, same history.
	var d1: Array = run.call(11, "poor", true, 1)
	var d2: Array = run.call(11, "poor", true, 1)
	ok["same_seed_same_history"] = d1 == d2 and not d1.is_empty()
	ok["morale_in_range"] = mor_a >= 0.0 and mor_a <= 100.0
	A.force_mode = -1
	P.reset()
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("ALLEGATIONS %s %s history=%s" % ["PASS" if good else "FAIL", ok, d1])
	main.get_tree().quit()
