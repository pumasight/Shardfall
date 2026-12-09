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
	main.get_tree().quit()
