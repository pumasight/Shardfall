# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=bldpanel. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=bldpanel (Job change #68): a panel for each of your building kinds, the cancel / rally /
## repeat buttons work (they go through G.cancel_unit, G.toggle_repeat and set_rally_at), an enemy building gets no panel.
func tick(_delta: float) -> void:
	var P = main.hud.bld_panel
	var ok := {}
	var cells := {"power": Vector2i(30, 70), "barracks": Vector2i(34, 70), "factory": Vector2i(38, 70), "bunker": Vector2i(44, 70)}
	var made := {}
	for k in ["hq", "power", "refinery", "barracks", "factory", "bunker"]:
		var b = G.nearest_building(G.PLAYER, k, Vector3(18.0, 0.0, 153.0))
		if b == null and cells.has(k):
			b = main.spawn_building(k, G.PLAYER, cells[k], true)
		made[k] = b
		main.selected = [b]
		P.show_for(b)
		ok["panel_%s" % k] = b != null and P.visible and P._box.get_child_count() > 0
	# Tim 2026-12-24: the Command Center offers only what this mission allows (no dead Bunker button).
	var was_level: Dictionary = main.level
	main.level = {"unlocks": ["power", "barracks"]}
	P._sig = ""
	main.selected = [made["hq"]]
	P.show_for(made["hq"])
	ok["hq_only_unlocked"] = main._find_btn(P._box, "1  Build Power") != null and main._find_btn(P._box, "2  Build Barracks") != null and P._box.find_children("*", "Button", true, false).filter(func(x): return not x.is_queued_for_deletion() and x.text.contains("Bunker")).is_empty()
	main.level = was_level
	P._sig = ""
	var bar = made["barracks"]
	G.money[G.PLAYER] = 5000
	ok["queued"] = G.queue_unit(G.PLAYER, "trooper")
	P.show_for(bar)
	var cb = main._find_btn(P._box, "Cancel ")
	ok["cancel_button"] = cb != null
	if cb != null:
		cb.pressed.emit()
	ok["cancel_works"] = not G.queues[G.PLAYER]["barracks"].has("trooper")
	var ex: Vector3 = bar.exit_point()
	main.selected = [bar]
	main.mode = "rally"
	main.set_rally_at(ex + Vector3(9.0, 0.0, 0.0))
	ok["rally_set"] = bar.rally.distance_to(ex + Vector3(9.0, 0.0, 0.0)) < 0.01
	P.show_for(bar)
	main._find_btn(P._box, "Reset rally").pressed.emit()
	ok["rally_reset"] = bar.rally.distance_to(ex) < 0.01
	G.queue_unit(G.PLAYER, "trooper")
	P.show_for(bar)
	main._find_btn(P._box, "Repeat:").pressed.emit()
	ok["repeat_on"] = G.repeat_kind[G.PLAYER]["barracks"] == "trooper"
	P.show_for(bar)
	main._find_btn(P._box, "Repeat:").pressed.emit()
	ok["repeat_off"] = G.repeat_kind[G.PLAYER]["barracks"] == ""
	# Tim 2026-12-24: the panel floats beside the building and Alt+keys work its commands.
	main.selected = [bar]
	P.show_for(bar)
	var sz := Vector2(350.0, 120.0)
	var mid: Vector2 = P.spot(Vector2(600.0, 400.0), sz, 40.0, 1340.0, 900.0)
	var edge: Vector2 = P.spot(Vector2(1900.0, 2000.0), sz, 40.0, 1340.0, 900.0)
	ok["floats_on_map"] = P.get_parent() == main.hud and mid == Vector2(425.0, 445.0) and edge == Vector2(990.0, 774.0)
	var alt := InputEventKey.new()
	alt.pressed = true
	alt.alt_pressed = true
	alt.keycode = KEY_P
	main._key(alt)
	ok["alt_p_repeats"] = G.repeat_kind[G.PLAYER]["barracks"] == "trooper"
	P.show_for(bar)
	main._key(alt)
	var queued: int = G.queues[G.PLAYER]["barracks"].size()
	P.show_for(bar)
	alt.keycode = KEY_1
	main._key(alt)
	ok["alt_1_builds"] = G.queues[G.PLAYER]["barracks"].size() == queued + 1
	P.show_for(bar)
	ok["build_buttons"] = main._find_btn(P._box, "1  Trooper $") != null
	alt.shift_pressed = true
	main._key(alt)
	ok["alt_shift_1_cancels"] = G.queues[G.PLAYER]["barracks"].size() == queued
	alt.shift_pressed = false
	alt.keycode = KEY_R
	P.show_for(bar)
	main._key(alt)
	ok["alt_r_rally"] = main.mode == "rally"
	main.mode = ""
	var eb = main.spawn_building("barracks", G.ENEMY, Vector2i(60, 90), true)
	main.selected = [eb]
	P.show_for(eb)
	ok["enemy_no_panel"] = not P.visible
	main.selected = []
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("BLDPANEL %s %s" % ["PASS" if good else "FAIL", ok])
	main.end_test()
