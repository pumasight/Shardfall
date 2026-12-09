# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=general. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const AiScript = preload("res://scripts/ai.gd")

## Change #31 SHARDFALL_TEST=general: at legacy intel, a group of 4 faces 9 defenders. Cautious (ratio ~2.1)
## holds, Brash (ratio ~4.3) does not, Suicidal never holds. Also checks the hold-once rule. Pure logic, instant.
func tick(_delta: float) -> void:
	var ok := true
	var rows := []
	for key in ["cautious", "brash", "suicidal"]:
		var b = AiScript.new()
		b.general = key
		var ratio: float = b._hold_ratio()
		var holds_now: bool = AiScript.hold_decision(b._gen()["hold_allowed"], 9, 4, ratio, 0)
		var expect: bool = key == "cautious"
		var fine: bool = holds_now == expect
		ok = ok and fine
		rows.append("%s ratio=%.2f holds=%s %s" % [key, ratio, str(holds_now), "ok" if fine else "BAD"])
		b.free()
	# Hold only once in a row: a second hold in a row must not happen.
	var once: bool = AiScript.hold_decision(true, 9, 4, 2.0, 1) == false
	ok = ok and once
	print("\n".join(rows))
	print("GENERAL %s hold_once=%s" % ["PASS" if ok else "FAIL", str(once)])
	main.get_tree().quit()
