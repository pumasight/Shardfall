# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=events. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var E = G.Events
	var ok := {}
	ok["has_fields"] = main.get_tree().get_nodes_in_group("crystals").size() > 0
	E.force_k = 0.0
	E.reset(5)
	G.time = 0.0
	G.lost = [0, 0]
	ok["off_no_events"] = main._events_run(E, 3000.0)[0] == 0
	ok["quiet_start"] = main._events_quiet_start(E)
	E.force_k = 1.0
	E.reset(5)
	G.time = 0.0
	G.lost = [0, 0]
	var r1 := main._events_run(E, 3000.0)
	var h1: Array = E.history.duplicate()
	E.reset(5)
	G.time = 0.0
	G.lost = [0, 0]
	var r2 := main._events_run(E, 3000.0)
	ok["same_seed_same_events"] = r1[0] == r2[0] and r1[0] > 0 and h1 == E.history
	ok["gap_respected"] = r1[0] <= 50
	ok["field_changed"] = r1[1]
	E.force_k = 0.0
	G.time = 0.0
	main._events_run(E, 200.0)
	var back: bool = E.active.is_empty()
	for c in main.get_tree().get_nodes_in_group("crystals"):
		if c.regrow_mult != 1.0:
			back = false
	ok["fields_back_to_normal"] = back
	ok["stalemate_rate_up"] = is_equal_approx(E.current_rate(true), E.current_rate(false) * E.STALE_MULT)
	E.force_k = -1.0
	E.reset()
	G.time = 0.0
	G.lost = [0, 0]
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("EVENTS %s %s (events in a 3000 s seeded run: %d)" % ["PASS" if good else "FAIL", ok, r1[0]])
	main.get_tree().quit()
