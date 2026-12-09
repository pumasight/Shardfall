# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=startpaths. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const LevelsScript = preload("res://scripts/levels.gd")

## SHARDFALL_TEST=startpaths (#147): every way to start a game ends in a running game, never the mission list.
## Phase 1 (first scene) drives each path with the scene reload switched off and checks the mission it chose, then
## does one real New game; phase 2 (the reloaded scene) checks that mission is really running.
func tick(_delta: float) -> void:
	var MM = preload("res://scripts/mission_memory.gd")
	if LevelsScript.chosen_set and LevelsScript.chosen == 2:   # phase 2: after the real reload
		if main.test_t < 1.0:
			return
		var ok2 := {"level_2": int(main.level.get("id", 0)) == 2, "no_menu": not G.hud.level_panel.visible, "running": G.time > 0.5 and not G.paused}
		var all2 := true
		for k in ok2:
			all2 = all2 and ok2[k]
		print("STARTPATHS %s %s" % ["PASS" if all2 else "FAIL", str(ok2)])
		DirAccess.remove_absolute(MM.path)
		main._quit_now()
		return
	if main.test_t < 0.5 or main._startpaths_done:
		return
	main._startpaths_done = true
	var ok := {}
	MM.path = "user://test_startpaths.cfg"
	DirAccess.remove_absolute(MM.path)
	G.game_over = false
	G.time = 5.0
	main._last_save_t = G.time   # saved: no confirm dialog
	main.no_reload_for_test = true
	# New game with nothing remembered: the first mission
	LevelsScript.chosen_set = false
	main._new_game()
	ok["new_default_L1"] = main.started_id == 1 and LevelsScript.chosen == 1 and LevelsScript.chosen_set
	# every entry of the mission list starts that mission, and New game then repeats the last one
	var entries_ok := true
	var n := 0
	for b in G.hud.find_children("*", "Button", true, false):
		if b.has_meta("level_entry"):
			main.started_id = -1
			b.pressed.emit()
			entries_ok = entries_ok and main.started_id == int(LevelsScript.chosen) and (n != 0 or main.started_id == 0)
			n += 1
	ok["list_entries"] = entries_ok and n >= 5
	G.hud._pick_level(3)
	main.started_id = -1
	main._new_game()
	ok["new_remembers_L3"] = main.started_id == 3 and MM.get_last(1) == 3
	# Skirmish (Sandbox) with a map choice, then New game repeats it with the choice kept
	var MC = preload("res://scripts/map_choice.gd")
	var old_kind: String = MC.kind_now
	MC.kind_now = "river"
	G.hud._pick_level(0)
	main.started_id = -1
	main._new_game()
	ok["new_remembers_skirmish"] = main.started_id == 0 and LevelsScript.chosen == 0 and LevelsScript.chosen_set and MC.kind_now == "river"
	MC.kind_now = old_kind
	# Restart keeps the mission and skips the list
	main.level = LevelsScript.get_level(4)
	main.started_id = -1
	LevelsScript.chosen_set = false
	main._restart_now()
	ok["restart"] = main.started_id == 4 and LevelsScript.chosen_set
	# Continue (load a slot) goes through the same start path
	MM.put_last(2)
	main._quicksave("quick")
	var lvl_id := int(main.level.get("id", 0))
	main.started_id = -1
	G.hud._load_slot("quick")
	ok["continue"] = main.started_id == lvl_id and LevelsScript.pending_load == "quick"
	LevelsScript.pending_load = ""
	# unsaved running game: New game asks first and starts nothing
	main._last_save_t = -1.0
	main.started_id = -1
	main._new_game()
	ok["asks_when_unsaved"] = main.started_id == -1 and main._new_dialog != null and main._new_dialog.visible
	main._new_dialog.hide()
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("STARTPATHS phase1 %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	if not all_ok:
		DirAccess.remove_absolute(MM.path)
		main._quit_now()
		return
	# phase 2: a real New game with L2 remembered
	MM.put_last(2)
	main.no_reload_for_test = false
	main._last_save_t = G.time
	LevelsScript.chosen_set = false
	LevelsScript.chosen = 0
	main.start_new_game()
