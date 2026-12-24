# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=objective. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const LevelsScript = preload("res://scripts/levels.gd")

## SHARDFALL_TEST=objective (#69): every level + skirmish gets text, progress changes, collapse toggles.
func tick(_delta: float) -> void:
	var Obj = load("res://scripts/objective.gd")
	var ok := true
	var ids: Array = [0] + LevelsScript.ids()
	for id in ids:
		var lv: Dictionary = {} if id == 0 else LevelsScript.get_level(id)
		var d: Dictionary = Obj.describe(lv, G)
		var bad: bool = d["goal"] == "Complete the mission" or d["lose"] == "Do not lose everything" or d["title"] == ""
		if bad:
			ok = false
		print("objective: level %d | %s | %s | %s %s" % [id, d["title"], d["goal"], d["lose"], "BAD" if bad else ""])
	var lv1: Dictionary = LevelsScript.get_level(1)
	var a: String = Obj.win_text(lv1.win, G)
	G.earned[0] += 100
	var b: String = Obj.win_text(lv1.win, G)
	G.earned[0] -= 100
	var changed: bool = a != b
	var was: bool = main.hud.obj_collapsed
	main.hud.toggle_objective()
	var toggled: bool = main.hud.obj_collapsed != was
	main.hud.toggle_objective()
	# Tim 2026-12-24: off the side panel; Alt+O shows it on the main screen and hides it again.
	var key := InputEventKey.new()
	key.pressed = true
	key.alt_pressed = true
	key.keycode = KEY_O
	main._key(key)
	main.hud._update_objective(0.0)
	toggled = toggled and main.hud.obj_panel.visible and main.hud.obj_panel.get_parent() == main.hud
	main._key(key)
	main.hud._update_objective(0.0)
	toggled = toggled and not main.hud.obj_panel.visible
	print("objective: progress changes %s, collapse toggles %s" % [changed, toggled])
	# #177: every mission has >= 3 "Next:" steps; walking them in order shows each one, then the calm line.
	var NS = load("res://scripts/next_steps.gd")
	var steps_ok := true
	for id in LevelsScript.ids():
		var steps: Array = NS.steps_for(id)
		var snap: Dictionary = NS.snapshot(G)
		snap["b"] = {}
		snap["ba"] = {}
		snap["u"] = {}
		snap["earned"] = 0
		snap["harv_hurt"] = false
		snap["power_low"] = false
		var seen: Array = []
		var bad_m: String = "" if steps.size() >= 3 else "fewer than 3 steps"
		for i in steps.size():
			var want: String = NS.step_text(steps[i], snap, G)
			var got: String = NS.line_from(steps, snap, G)
			if got != want or want in seen or got == "" or got.length() > 90:
				bad_m += " step %d '%s' != '%s'" % [i, got, want]
			seen.append(want)
			var st: Dictionary = steps[i]
			if st.has("build"):
				snap["b"][st["build"]] = 1
			elif st.has("train"):
				snap["u"][st["train"]] = int(st.get("n", 1))
			elif st.has("earn"):
				snap["earned"] = int(st["earn"])
		if NS.line_from(steps, snap, G) != (NS.ALL_SET if steps.back().has("earn") else NS.step_text(steps.back(), snap, G)) and not steps.is_empty():
			bad_m += " end line wrong"
		if bad_m != "":
			steps_ok = false
		print("objective: mission %d steps=%d %s" % [id, steps.size(), bad_m if bad_m != "" else "ok"])
	ok = ok and steps_ok
	print("objective: PASS" if ok and changed and toggled else "objective: FAIL")
	main.end_test()
