# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=conscience. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=conscience (#92): points per decision, caps, parts add up, words, why lines, recap section, save/load, off = none.
func tick(_delta: float) -> void:
	var C = G.Conscience
	var ok := {}
	C.force_mode = 1
	C.reset()
	G.time = 100.0
	ok["truce_break"] = C.record(G.PLAYER, "truce_break") == -4 and C.parts[G.PLAYER]["integrity"] == -4 and C.parts[G.ENEMY]["integrity"] == 0
	ok["cap"] = C.record(G.PLAYER, "truce_break") == -4 and C.record(G.PLAYER, "truce_break") == 0 and C.parts[G.PLAYER]["integrity"] == -8
	ok["unknown"] = C.record(G.PLAYER, "nonsense") == 0
	C.record(G.PLAYER, "bomb_harvester")
	C.record(G.PLAYER, "snipe_medic")
	C.record(G.PLAYER, "squad_wiped")
	ok["sum"] = C.total(G.PLAYER) == -8 - 2 - 1 - 2 and C.parts[G.PLAYER]["humanity"] == -3 and C.parts[G.PLAYER]["care"] == -2
	ok["word_bad"] = C.word(G.PLAYER) == "Ruthless"
	ok["word_start"] = C.word(G.ENEMY) == "Fair"
	for i in 8:
		C.record(G.ENEMY, "surrender_accept")
		C.record(G.ENEMY, "truce_kept")
		C.record(G.ENEMY, "policy_good")
	ok["word_good"] = C.word(G.ENEMY) == "Merciful" and C.total(G.ENEMY) == 6 + 4 + 4
	var gr: Array = C.grouped(G.PLAYER)
	ok["grouped"] = gr.size() == 4 and gr[0]["key"] == "truce_break" and int(gr[0]["count"]) == 2
	var every := true
	for k in C.TABLE:
		var row: Dictionary = C.TABLE[k]
		if String(row["what"]) == "" or String(row["gained"]) == "" or String(row["later"]) == "":
			every = false
		if C.why({"key": k, "count": 1, "pts": row["pts"], "first_t": 0.0}) == "":
			every = false
	ok["why_all"] = every
	var md: String = G.Recap.markdown("won")
	ok["recap"] = md.contains("## Conscience record") and md.contains("Ruthless") and md.contains("Broke a truce") and md.contains("historian")
	# prisoner policy over time: 2 held under Poor for 2 minutes = 2 points of humanity lost
	C.reset()
	G.Prisoners.reset()
	G.Prisoners.held[G.PLAYER] = 2
	G.Prisoners.set_policy(G.PLAYER, "poor")
	for i in 120:
		C.tick(1.0)
	ok["policy_time"] = C.parts[G.PLAYER]["humanity"] == -2 and C.parts[G.ENEMY]["humanity"] == 0
	G.Prisoners.reset()
	# medics: 400 hp healed = 2 care points
	C.healed(G.PLAYER, 400.0)
	ok["heal"] = C.parts[G.PLAYER]["care"] == 2
	# casualties at the end
	var lost_before: Array = G.lost.duplicate()
	G.lost = [2, 12]
	C.finish()
	G.lost = lost_before
	ok["casualties"] = C.parts[G.PLAYER]["care"] == 3
	# per-part cap
	C.reset()
	for k in ["truce_break", "deny_true", "correct_false", "truce_kept"]:
		for i in 5:
			C.record(G.PLAYER, k)
	ok["part_cap"] = absi(int(C.parts[G.PLAYER]["integrity"])) <= C.PART_CAP
	# same ledger = same markdown (no randomness)
	var m1: String = C.markdown_section()
	var m2: String = C.markdown_section()
	ok["deterministic"] = m1 == m2
	# truce hooks
	C.reset()
	G.Truce.active = true
	G.Truce.stop(G.PLAYER, "test break")
	G.Truce.active = true
	G.Truce.stop(-1, "test end")
	ok["truce_hooks"] = C.parts[G.PLAYER]["integrity"] == -4 + 2 and C.parts[G.ENEMY]["integrity"] == 2
	G.Truce.active = false
	# off = nothing recorded and no section
	C.reset()
	C.force_mode = 0
	ok["off"] = C.record(G.PLAYER, "truce_break") == 0 and C.ledger.is_empty() and C.markdown_section() == ""
	C.force_mode = 1
	# save and load keeps the score
	C.reset()
	C.record(G.PLAYER, "bomb_harvester")
	C.record(G.ENEMY, "surrender_accept")
	var snap: Dictionary = {"ledger": C.ledger.duplicate(true), "used": C.used.duplicate(true), "parts": C.parts.duplicate(true)}
	var js: Dictionary = JSON.parse_string(JSON.stringify(snap))
	var back: Array = []
	for e in js["ledger"]:
		back.append(String(e["key"]))
	ok["save_shape"] = back == ["bomb_harvester", "surrender_accept"] and int(js["parts"][0]["humanity"]) == -2 and int(js["parts"][1]["humanity"]) == 2
	C.force_mode = -1
	C.reset()
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("CONSCIENCE %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
