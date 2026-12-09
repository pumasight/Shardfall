# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=modefeedback. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const MODE_BANNER := {
	"guard": "GUARD - click a friendly unit or building (Esc cancels)",
	"patrol": "PATROL - click points, right-click starts; fights on the way (Esc cancels)",
	"amove": "ATTACK-MOVE - click a point (Shift = several)",
	"squad_attack": "SQUAD ATTACK - click a point (Shift = several)",
	"squad_defend": "DEFEND - click one of your buildings",
	"road_a": "ROAD - click the start",
	"road_b": "ROAD - click the end",
	"ied": "IED - click open ground",
	"rally": "RALLY - click where new units should go",
	"place": "BUILD - click to place (Esc cancels)",
}

## Change #13 SHARDFALL_TEST=sensor: a tank 25 m away is beyond its own sight (17 m). A deployed sensor 6 m
## from the tank sees the enemy (shared vision), so the tank must fire at it. Also checks deploy (sight x2, no move).
## SHARDFALL_TEST=modefeedback: every mode has a banner; A with nothing selected, or only harvesters, says why;
## a bad guard click keeps the mode and shows the reason; a friendly click gives the order, a green line, and ends the mode.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var ok := {}
	var banner_ok := true
	for m in MODE_BANNER:
		main.mode = m
		main._refresh_mode_banner()
		banner_ok = banner_ok and main.hud.mode_banner.visible and main.hud.mode_banner.text.begins_with(MODE_BANNER[m])
	main.mode = ""
	main._refresh_mode_banner()
	ok["banner_per_mode"] = banner_ok and not main.hud.mode_banner.visible
	var bp := Vector3(18.0, 0.0, 153.0)
	var tank = main.spawn_unit("tank", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
	var t2 = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(14.0, 0.0, -6.0))
	var hv = main.spawn_unit("harvester", G.PLAYER, bp + Vector3(4.0, 0.0, -4.0))
	var en = main.spawn_unit("trooper", G.ENEMY, bp + Vector3(30.0, 0.0, -6.0))
	main.selected = []
	main._start_guard_mode()
	ok["nothing_selected"] = main.mode == "" and main.hud.mode_feedback.text == "Select units first, then press A."
	main.selected = [hv]
	main._start_guard_mode()
	ok["harvester_says_why"] = main.mode == "" and main.hud.mode_feedback.text.contains("harvesters")
	main.selected = [tank]
	main._start_guard_mode()
	main._refresh_mode_banner()
	ok["starts"] = main.mode == "guard" and main.hud.mode_banner.text.begins_with("GUARD")
	ok["bad_click_empty"] = not main._guard_click(null) and main.mode == "guard" and main.mode_reason.contains("Not a friendly")
	main._refresh_mode_banner()
	ok["banner_shows_reason"] = main.hud.mode_banner.text.contains("Not a friendly")
	ok["bad_click_enemy"] = not main._guard_click(en) and main.mode == "guard"
	ok["good_click"] = main._guard_click(t2) and main.mode == "" and main.hud.mode_feedback.text.begins_with("Guarding")
	# Change modefeedback 2: the info box has the guard steps for units that can guard.
	const IB := preload("res://scripts/info.gd")
	ok["info_has_guard_steps"] = IB.text_for(tank).contains("Press A") and not IB.text_for(en).contains("Press A")
	main._refresh_mode_banner()
	ok["banner_cleared"] = not main.hud.mode_banner.visible and main.mode_reason == ""
	var OV := preload("res://scripts/overlay.gd")   # guard feedback: shield on the target, group names it
	ok["shield_on_target"] = OV.guard_targets(G.units).has(t2)
	ok["group_names_guard"] = OV.guard_target_of([tank]) == t2
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("MODEFEEDBACK %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
