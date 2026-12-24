# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=battle. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=battle (#134): scripted states give the expected sign, the marker is smoothed, unseen enemy = unknown,
## the "Exact balance" switch changes the answer and is off by default, and the strip changes nothing in the sim.
func tick(_delta: float) -> void:
	const B = preload("res://scripts/battle.gd")
	var mk := func(army: float, base: float, harv: int) -> Dictionary:
		return {"army": army, "base": base, "harvesters": harv, "known_army": true, "known_base": true, "known_harvesters": true}
	var lead: Dictionary = B.evaluate(mk.call(3000.0, 4000.0, 3), mk.call(1000.0, 2000.0, 1), 1.5, [1, 6])
	var behind: Dictionary = B.evaluate(mk.call(500.0, 1500.0, 1), mk.call(2500.0, 4000.0, 3), 0.6, [7, 1])
	var even: Dictionary = B.evaluate(mk.call(1500.0, 3000.0, 2), mk.call(1500.0, 3000.0, 2), 1.0, [2, 2])
	var unseen: Dictionary = B.evaluate(mk.call(1500.0, 3000.0, 2), {"army": 0.0, "base": 0.0, "harvesters": 0, "known_army": false, "known_base": false, "known_harvesters": false}, 1.0, [0, 0])
	var signs: bool = lead["raw"] > 0.3 and behind["raw"] < -0.3 and absf(even["raw"]) < 0.05
	var unk_ok: bool = unseen["unknown"].has("army") and unseen["unknown"].has("base") and absf(unseen["raw"]) < 0.05 \
		and B.advice(unseen["factors"], unseen["unknown"], 0.0, 120.0).contains("scout")
	var words: bool = B.word(-0.6) == "LOSING" and B.word(0.0) == "EVEN" and B.word(0.7) == "WINNING"
	var advice_ok: bool = B.advice(behind["factors"], behind["unknown"], -0.5, 120.0).contains("income") \
		and B.advice({"power": -0.8}, [], 0.0, 120.0).contains("Power Plant")
	# live part: bump the clock (headless test game is thrown away), give the player a big army
	var money0: Array = G.money.duplicate()
	var n_units0: int = G.units.size()
	var t0: float = G.time
	for i in 6:
		main.spawn_unit("tank", G.PLAYER, Vector3(18.0 + i * 3.0, 0.0, 150.0))
	n_units0 = G.units.size()
	G.time = 100.0
	var fog = B.new()
	var exact = B.new()
	fog.update(G, main.last_seen, false)
	exact.update(G, main.last_seen, true)
	var differs: bool = exact.factors["army"] > 0.2 and fog.unknown.has("army") and fog.factors["army"] == 0.0
	var s1: float = exact.score
	G.time += B.STEP
	exact.update(G, main.last_seen, true)
	var s2: float = exact.score
	G.time += B.STEP
	exact.update(G, main.last_seen, true)
	var s3: float = exact.score
	var smooth: bool = s1 > 0.0 and s2 > s1 and s3 > s2 and s3 < 1.0 and (s2 - s1) < s1 + 0.3
	var default_off: bool = not G.Features.on("battle_exact")
	var untouched: bool = G.money == money0 and G.units.size() == n_units0
	G.time = t0
	main.hud._update_battle()
	var bar = main.hud.battle_bar   # Tim 2026-12-24: a strip above the mini map, no card
	main.hud.battle.update(G, main.last_seen, false)
	bar.refresh()
	var card_ok: bool = not main.hud.card_bodies.has("BATTLE") and bar.get_parent() == main.hud.minimap.get_parent().get_parent() and bar.label != "" and bar.tooltip_text.contains(":")
	var ok: bool = signs and unk_ok and words and advice_ok and differs and smooth and default_off and untouched and card_ok
	print("BATTLE %s signs=%s (lead %.2f behind %.2f even %.2f) unknown=%s words=%s advice=%s exact_vs_fog=%s smooth=%s (%.2f %.2f %.2f) default_off=%s sim_untouched=%s card=%s" % [
		"PASS" if ok else "FAIL", signs, lead["raw"], behind["raw"], even["raw"], unk_ok, words, advice_ok, differs, smooth, s1, s2, s3, default_off, untouched, card_ok])
	main.end_test()
