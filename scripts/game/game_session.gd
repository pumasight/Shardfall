# Shardfall - GPL-3.0-or-later
# Session: menus, save/load, quit, replay, speed, pause, test hooks (end_test). (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_pointer.gd"

## Menus sit on an empty map. Hidden every frame so fog-of-war code cannot show them again.
func _hide_menu_world() -> void:
	G.menu_world_hidden = true
	for arr in [G.units, G.buildings, G.crystals]:
		for n in arr:
			if is_instance_valid(n) and n is Node3D:
				n.visible = false


func end_menu_backdrop() -> void:
	menu_backdrop = false
	G.menu_world_hidden = false
	for arr in [G.units, G.buildings, G.crystals]:
		for n in arr:
			if is_instance_valid(n) and n is Node3D:
				n.visible = true


func _tips_tick(delta: float) -> void:
	if test_mode != "" or shot_path != "" or ReplayRec.pending_file != "" or not G.Features.on("contextual_tips"):
		return
	_tip_t -= delta
	if _tip_t <= 0.0:
		_tip_t = 1.0
		preload("res://scripts/tips.gd").tick(G, selected)


func end_test(code: int = 0) -> void:
	if test_finished.get_connections().is_empty():
		get_tree().quit(code)
	else:
		set_process(false)   # a finished test must not keep ticking (and printing) until the runner frees us
		set_physics_process(false)
		G.clear_hash()   # main stops rebuilding it, but units keep ticking until freed: no stale (freed) units in it
		test_finished.emit(code)


func _report_start() -> void:
	if report == null:
		report = preload("res://scripts/report.gd").new()
		add_child(report)
	report.start(self)


## Job change #203: Ctrl+T, the Esc menu and the title screen toggle the TEST card (one object, built on first use).
func toggle_test_card() -> void:
	_ensure_test_card()
	test_card.toggle()


func _ensure_test_card() -> void:
	if test_card == null:
		test_card = preload("res://scripts/test_card.gd").new()
		test_card.main = self
		add_child(test_card)


## #206: Start reloads the scene, the objective being played is remembered in user://; bring its strip back (one check).
func _test_strip_boot() -> void:
	if _strip_checked or test_mode != "":
		return
	_strip_checked = true
	if preload("res://scripts/test_objectives.gd").active_id() != "":
		_ensure_test_card()


## Esc with nothing to cancel opens the pause menu. The sim pauses while it is open.
func _open_menu() -> void:
	if pause_menu == null:
		pause_menu = preload("res://scripts/pause_menu.gd").new()
		add_child(pause_menu)
		pause_menu.build(G.hud)
		pause_menu.action.connect(_menu_action)
	pause_menu.open(G.paused)
	G.paused = true


## Resume puts back the pause state from before the menu opened (a player may have paused on purpose).
func _close_menu(restore: bool) -> void:
	if restore:
		G.paused = pause_menu.was_paused
	pause_menu.close()


func _needs_quit_confirm() -> bool:
	if G.hud.level_panel != null and G.hud.level_panel.visible:
		return false
	return not G.game_over and G.time > 1.0 and G.time > _last_save_t


func _request_quit() -> void:
	if not _needs_quit_confirm():
		_quit_now()
		return
	if _quit_dialog != null and _quit_dialog.visible:
		return   # a second X click or Alt+F4 while the box is open does nothing
	if _quit_dialog == null:
		_quit_dialog = ConfirmationDialog.new()
		_quit_dialog.title = "Quit Shardfall?"
		_quit_dialog.ok_button_text = "Save and quit"
		_quit_dialog.cancel_button_text = "Keep playing"
		_quit_dialog.add_button("Quit without saving", false, "nosave")
		_quit_dialog.confirmed.connect(_quit_save)
		_quit_dialog.canceled.connect(_quit_keep)
		_quit_dialog.custom_action.connect(_on_quit_custom)
		_quit_dialog.close_requested.connect(_quit_keep)   # Esc / the dialog's own X
		G.hud.add_child(_quit_dialog)
	_quit_dialog.dialog_text = _quit_text()
	_quit_was_paused = G.paused
	G.paused = true
	_quit_dialog.popup_centered()


## #151: says exactly what each button does to the saves.
func _quit_text() -> String:
	var where := "the testing folder" if G.Features.testing() else "your save folder"
	var t := "You have unsaved progress.\n'Save and quit' writes the 'quick' slot in %s (replacing the old quick save) and quits.\n'Quit without saving' writes nothing and leaves every save as it was." % where
	if _auto_written:
		t += "\nThe autosave made in this session is removed too (the older one comes back)."
	return t


func _quit_keep() -> void:
	if _quit_dialog != null and _quit_dialog.visible:
		_quit_dialog.hide()
	G.paused = _quit_was_paused


func _quit_save() -> void:
	_quicksave("quick")
	_quit_now()


func _on_quit_custom(act: StringName) -> void:
	if act == &"nosave":
		_undo_autosave()
		_quit_now()


## Restart = reload the scene. Inside a test batch (tools/batch.tscn) that would reload the BATCH scene, so the mode just ends.
func _reload_scene() -> void:
	if not test_finished.get_connections().is_empty():
		end_test(0)
		return
	get_tree().reload_current_scene()


func _quit_now() -> void:
	end_test(0)   # in a test batch (tools/batch.tscn) this ends the mode, not the process


## Window X goes through the same confirm as the menu (auto-quit is switched off in _ready).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()


func _menu_action(act: String) -> void:
	if act in ["new_game", "skip"] and pause_menu != null and pause_menu.is_open():
		_close_menu(true)   # also on the Esc menu (Tim 2026-12-24)
	match act:
		"resume":
			_close_menu(true)
		"history":
			_close_menu(true)
			G.hud.left_panel.visible = not G.hud.left_panel.visible
		"save":
			_quicksave("quick")
		"load":
			# The side panel can load with the Esc menu never opened, so only close a menu that is open.
			if _quickload(preload("res://scripts/savegame.gd").slot("quick")) and pause_menu != null and pause_menu.is_open():
				_close_menu(true)
		"options":
			G.hud.message("Options: the switches are on the level panel (M) for now.", Color(0.8, 0.9, 1.0))
		"controls":
			G.hud.show_controls()
		"screenshot":   # #152: the menu is hidden for the picture
			cap.screenshot()
		"movie":
			cap.toggle_movie()
		"playtest":
			_close_menu(true)
			G.hud.toggle_playtest_panel(call("playtest_list"))   # lives further down the script chain
		"tests":   # #203: the pause menu closes, the card opens
			_close_menu(true)
			toggle_test_card()
		"report":   # #176: the picture is taken before the box opens
			_report_start()
		"quit":
			_remember_mission()
			_close_menu(true)
			G.hud.level_panel.visible = true
		"quit_game":
			_request_quit()
		"new_game":
			_new_game()
		"restart":
			_restart_skirmish()
		"skip":
			_toggle_skip()
		"replay":
			replay_newest()
		"export_replay":
			export_replay_movie()


## Job change #95c: the Replay button (pause menu and start screen) watches the newest saved game.
## Asks first if a game is running and unsaved, like New game.
func replay_newest() -> void:
	var f := ReplayRec.newest_file()
	if f == "":
		G.hud.message("No saved replay yet. Replays are written when a game ends.", Color(1.0, 0.7, 0.4))
		return
	if not _needs_quit_confirm():
		_start_replay(f)
		return
	if _replay_dialog == null:
		_replay_dialog = ConfirmationDialog.new()
		_replay_dialog.title = "Replay?"
		_replay_dialog.dialog_text = "Watch the last saved game? Unsaved progress will be lost."
		_replay_dialog.ok_button_text = "Replay anyway"
		_replay_dialog.confirmed.connect(func(): _start_replay(_replay_file))
		G.hud.add_child(_replay_dialog)
	_replay_file = f
	_replay_dialog.popup_centered()


## Sets the level the file was recorded on, hands the file to ReplayRec and reloads the scene (main._ready plays it).
func _start_replay(f: String) -> void:
	_prepare_replay(f)
	_reload_scene()


## Level, map and file for a replay (shared by the menu button and the movie export).
func _prepare_replay(f: String) -> void:
	LevelsScript.chosen_set = true   # no mission list on the reloaded scene (an export run starts with none chosen)
	var lvl := ReplayRec.file_level(f)
	if lvl >= 0:
		LevelsScript.chosen = lvl
	MapChoice.apply_tag(ReplayRec.file_map(f))   # #143: play it on the map it was recorded on
	if lvl > 0:
		MapChoice.apply_mission_tag(lvl, ReplayRec.file_map(f))   # #149: and a mission on its (custom) map
	ReplayRec.pending_file = f


## #159: the export run (tools/export_replay.sh) names its replay in SHARDFALL_EXPORT_REPLAY ("newest" or a path).
func _export_boot() -> void:
	var want := OS.get_environment("SHARDFALL_EXPORT_REPLAY")
	if want == "" or ReplayRec.exporting:
		return
	var f := ReplayRec.newest_file() if want == "newest" else want
	if f == "" or not FileAccess.file_exists(f):
		print("EXPORT FAIL: no replay file (%s)" % want)
		get_tree().quit(2)
		return
	ReplayRec.exporting = true
	ReplayRec.export_out = OS.get_environment("SHARDFALL_EXPORT_OUT")
	ReplayRec.export_frames = int(ReplayRec._read_field(f, "frames"))
	_prepare_replay(f)


## #159: Esc-menu button. Starts tools/export_replay.sh in the background (own Xvfb window, nothing on this screen).
func export_replay_movie() -> void:
	var f := ReplayRec.newest_file()
	if f == "":
		G.hud.message("No saved replay yet. Replays are written when a game ends.", Color(1.0, 0.7, 0.4))
		return
	var script := ProjectSettings.globalize_path("res://tools/export_replay.sh")
	if not FileAccess.file_exists(script) or OS.execute("which", ["xvfb-run"], [], true) != 0:
		G.hud.message("Export needs the development folder (tools/export_replay.sh) and xvfb-run.", Color(1.0, 0.7, 0.4))
		return
	var pid := OS.create_process("sh", [script, ProjectSettings.globalize_path(f)])
	G.hud.message(("Exporting the last replay as a movie in the background (a few minutes). It will appear in %s." % cap.folder("Videos"))
		if pid > 0 else "Could not start the export.", Color(0.75, 0.95, 1.0))


## SHARDFALL_TEST=replaymenu: writes a short replay (seed 7, level 0) and starts it the way the menu does.
## After the reload it checks: play mode, the file's seed applied, no mismatch, file found, level read back.
func _replaymenu_test() -> void:
	if ReplayRec.mode != "play":
		if _replaymenu_started:
			return
		_replaymenu_started = true
		var path: String = ReplayRec.DIR + "replay-menu-test.json"
		DirAccess.make_dir_recursive_absolute(ReplayRec.DIR)
		var fw := FileAccess.open(path, FileAccess.WRITE)
		fw.store_string(JSON.stringify({"seed": "7", "level_id": 0, "start_speed": 1.0, "speeds": [], "cmds": [], "hashes": {}}))
		fw.close()
		print("REPLAYMENU start newest_ok=%s" % str(ReplayRec.newest_file() == path))
		_start_replay(path)
		return
	if test_t < 1.0:
		return
	var path2: String = ReplayRec.DIR + "replay-menu-test.json"
	var ok := {
		"mode_play": ReplayRec.mode == "play",
		"seed_env": OS.get_environment("SHARDFALL_SEED") == "7",
		"no_mismatch": not ReplayRec.seed_mismatch,
		"pending_cleared": ReplayRec.pending_file == "",
		"newest_found": ReplayRec.newest_file() == path2,
		"level_read": ReplayRec.file_level(path2) == 0,
	}
	# Session 253: watch buttons (bar built with pause + 4 speeds; a speed button sets the speed).
	_update_replay_bar()
	ok["watch_bar"] = replay_bar != null and replay_bar.get_child_count() == 5
	ReplayRec.set_watch_speed(2.0)
	ok["watch_speed"] = G.sim_speed == 2.0 and ReplayRec.user_speed
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("REPLAYMENU %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	_quit_now()


## New game: starts the last played mission (the first one if none) at once. The mission list is on M / the Missions
## button. Asks first only if a game is running and unsaved. #147: it used to open the mission list instead.
func _new_game() -> void:
	if not _needs_quit_confirm():
		start_new_game()
		return
	if _new_dialog == null:
		_new_dialog = ConfirmationDialog.new()
		_new_dialog.title = "New game?"
		_new_dialog.dialog_text = "Start a new game? Unsaved progress will be lost."
		_new_dialog.ok_button_text = "New game anyway"
		_new_dialog.add_button("Save first", true, "save")
		_new_dialog.confirmed.connect(start_new_game)
		_new_dialog.custom_action.connect(func(act: StringName):
			if act == &"save":
				_quicksave("quick")
				start_new_game())
		G.hud.add_child(_new_dialog)
	_new_dialog.popup_centered()


## The mission New game would start by default: while training is unfinished, the first mission not yet won (L1
## for a new player); afterwards the last played one, else L1. The title screen's dropdown can pick another one.
func new_game_target() -> int:
	var MM = preload("res://scripts/mission_memory.gd")
	var scratch: bool = test_mode != "" and MM.path != MM.DEFAULT_PATH   # tests must not read real progress
	var nu: int = -1 if scratch else preload("res://scripts/training.gd").next_unwon()
	if nu > 0:
		return nu
	var id: int = MM.get_last(1)
	return id if id == 0 or not LevelsScript.get_level(id).is_empty() else 1


func remember_last_mission(id: int) -> void:
	var MM = preload("res://scripts/mission_memory.gd")
	if test_mode == "" or MM.path != MM.DEFAULT_PATH:   # tests write only to their scratch file
		MM.put_last(id)


## Starts mission `id` (0 = Sandbox/Skirmish with the chosen map) without showing the mission list.
func start_mission(id: int) -> void:
	started_id = id
	remember_last_mission(id)
	LevelsScript.chosen = id
	LevelsScript.chosen_set = true
	G.paused = false
	MapChoice.notice_pending = id != 0 and MapChoice.kind_now != "desert" and MapChoice.pick_of(id) == ""   # #148: say why the map choice is ignored
	if not no_reload_for_test:
		_reload_scene()


func start_new_game(mission: int = -1) -> void:
	if G.hud != null and G.hud.mission_page != null:
		G.hud.close_mission_page()
	start_mission(mission if mission > 0 else new_game_target())


func _lab_boot() -> void:
	if lab_on or test_mode != "" or OS.get_environment("SHARDFALL_LAB") != "1":
		return
	lab_on = true
	(load("res://scripts/lab_session.gd") as GDScript).start(self)


## #151: autosave is the player's choice (F4 / start menu: off, phase changes, every 5 minutes). Default off.
## It only ever writes the "auto" slot (testing folder in Testing mode), never "quick".
func _autosave_check() -> void:
	if lab_on:   # the Playtest Lab never writes saved games
		return
	var ph: int = G.bunker_phase()
	var mode: String = G.Features.autosave()
	var due := false
	if mode == "phase":
		due = _last_phase >= 0 and ph != _last_phase and G.time > 5.0
	elif mode == "timed":
		due = G.time >= _auto_next_t
	if G.time >= _auto_next_t:
		_auto_next_t = G.time + 300.0
	_last_phase = ph
	if due:
		_quicksave("auto")


func _quicksave(slot: String) -> void:
	var SG = preload("res://scripts/savegame.gd")
	var sl: String = SG.slot(slot)
	if slot == "auto" and not _auto_written:   # remember the old auto slot so "Quit without saving" can put it back
		_auto_prev_text = FileAccess.get_file_as_string(SG.path_of(sl)) if FileAccess.file_exists(SG.path_of(sl)) else ""
	var ok: bool = SG.write(SG.capture(self), sl)
	if ok and slot == "auto":
		_auto_written = true
	if ok and slot != "auto":
		_last_save_t = G.time   # fix: quit game uses this to tell unsaved progress (an autosave does not count)
	var tag := " [testing]" if sl.begins_with("t:") else ""
	var word := "Autosaved" if slot == "auto" else "Saved"
	G.hud.message(("%s (%s)%s." if ok else "Save FAILED (%s)%s.") % ([word, slot, tag] if ok else [slot, tag]), Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.5, 0.4))


## #151: "Quit without saving": undo this session's autosave (restore the old auto slot, or delete it if there was none).
func _undo_autosave() -> void:
	if not _auto_written:
		return
	var SG = preload("res://scripts/savegame.gd")
	var path: String = SG.path_of(SG.slot("auto"))
	if _auto_prev_text == "":
		DirAccess.remove_absolute(path)
	else:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(_auto_prev_text)
	_auto_written = false


func _quickload(slot: String) -> bool:
	var SG = preload("res://scripts/savegame.gd")
	var d: Dictionary = SG.read(slot)
	if d.is_empty():
		G.hud.message("No save in slot '%s'." % slot, Color(1.0, 0.7, 0.4))
	elif str(d.get("map_choice", "desert")) != MapChoice.tag(level.is_empty()) and level.is_empty():
		G.hud.message("That save is from the %s map; pick it in the mission menu first." % str(d.get("map_choice", "desert")), Color(1.0, 0.7, 0.4))
	elif not level.is_empty() and str(d.get("map_choice", "m:own")).replace("desert", "m:own") != MapChoice.tag(false):
		G.hud.message("That save is from a different map of this mission; set it on the mission page first.", Color(1.0, 0.7, 0.4))
	elif int(d["level_id"]) != int(level.get("id", 0)):
		G.hud.message("That save is from level %d; start that level first." % int(d["level_id"]), Color(1.0, 0.7, 0.4))
	else:
		SG.apply(d, self)
		_last_phase = G.bunker_phase()
		G.hud.message("Loaded (%s)." % slot, Color(0.6, 1.0, 0.7))
		return true
	return false


## Session 253 (#95c): replay watch bar (top right, only while a replay plays). Built on first use.
func _update_replay_bar() -> void:
	if ReplayRec.mode != "play" or G.hud == null:
		if replay_bar != null:
			replay_bar.visible = false
		return
	if replay_bar == null:
		replay_bar = HBoxContainer.new()
		replay_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
		G.hud.add_child(replay_bar)
		var pb := Button.new()
		pb.text = "Pause"
		pb.tooltip_text = "Pause or resume the replay (Space)"
		pb.pressed.connect(_toggle_pause)
		replay_bar.add_child(pb)
		for item in [[0.25, "0.25x"], [1.0, "1x"], [2.0, "2x"], [4.0, "4x"]]:
			var b := Button.new()
			b.text = item[1]
			b.tooltip_text = "Replay speed %s" % item[1]
			b.pressed.connect(Callable(ReplayRec, "set_watch_speed").bind(item[0]))
			replay_bar.add_child(b)
	replay_bar.visible = true


func _step_speed(dir: int) -> void:
	var i := 0
	for j in SPEED_STEPS.size():   # nearest step to the current speed (0.25x from T counts as the first)
		if absf(SPEED_STEPS[j] - G.sim_speed) < absf(SPEED_STEPS[i] - G.sim_speed):
			i = j
	_set_speed(SPEED_STEPS[clampi(i + dir, 0, SPEED_STEPS.size() - 1)])

func _set_speed(s: float) -> void:
	if ReplayRec.mode == "play":
		ReplayRec.set_watch_speed(s)
	else:
		G.sim_speed = s
	if speed_label == null and G.hud != null:
		speed_label = Label.new()
		speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		speed_label.add_theme_font_size_override("font_size", 20)
		speed_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
		speed_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
		G.hud.add_child(speed_label)
	if not skip.on and G.hud != null:
		_remember_mission()
	if speed_label != null:
		speed_label.visible = absf(G.sim_speed - 1.0) > 0.001
		speed_label.text = "SPEED %sx" % str(G.sim_speed)
	if G.hud != null:
		G.hud.set_speed_ui(G.sim_speed)
		G.hud.message("Game speed %sx" % str(G.sim_speed), Color(0.7, 0.9, 1.0))

func _toggle_skip() -> void:
	if skip.on:
		_skip_end("Skip to the action off")
		return
	if G.game_over or ReplayRec.mode == "play":
		return
	skip.start(G.sim_speed, G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders)
	_set_speed(skip.FAST)
	G.hud.message("Skipping to the action at 4x (stops at the first enemy, alert or hit)", Color(0.7, 0.9, 1.0))


func _skip_end(why: String) -> void:
	skip.on = false
	_set_speed(skip.prev_speed)
	G.hud.message(why, Color(1.0, 0.85, 0.5))


func _enemy_in_sight(delta: float) -> bool:
	_skip_look -= delta
	if _skip_look <= 0.0:   # the enemy-in-sight scan is cheap but needs no more than 2 looks a second
		_skip_look = 0.5
		_skip_seen = false
		for u in G.units:
			if is_instance_valid(u) and u.alive and u.team != G.PLAYER and G.team_sees(G.PLAYER, u.position):
				_skip_seen = true
				break
	return _skip_seen
func _skip_check(delta: float) -> void:
	var why: String = skip.stop_reason(G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders, _enemy_in_sight(delta))
	if why != "":
		_skip_end("Back to normal speed: " + why)


func _fight_check(delta: float) -> void:
	if G.sim_speed <= 1.001 or not G.Features.on("slow_for_fights"):
		fight.on = false   # disarmed until a speed above 1x is chosen
		return
	var seen := _enemy_in_sight(delta)
	if not fight.on:
		fight.start(G.sim_speed, G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders)
		_fight_seen0 = seen   # an enemy already in view when armed is not news
		return
	var why: String = fight.stop_reason(G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders, seen and not _fight_seen0)
	if why == "you gave an order":   # orders do not slow the game here; just take the new baseline
		fight.orders0 = G.player_orders
		why = ""
	if why != "":
		fight.on = false
		_set_speed(1.0)
		G.hud.message("Back to normal speed: " + why, Color(1.0, 0.85, 0.5))


func _restart_skirmish() -> void:
	if not _needs_quit_confirm():
		_restart_now()
		return
	if _restart_dialog == null:
		_restart_dialog = ConfirmationDialog.new()
		_restart_dialog.title = "Restart?"
		_restart_dialog.dialog_text = "Restart this skirmish? Unsaved progress is lost."
		_restart_dialog.ok_button_text = "Restart anyway"
		_restart_dialog.add_button("Save and restart", true, "save")
		_restart_dialog.confirmed.connect(_restart_now)
		_restart_dialog.custom_action.connect(func(act: StringName):
			if act == &"save":
				_quicksave("quick")
				_restart_dialog.hide()
				_restart_now())
		G.hud.add_child(_restart_dialog)
	_restart_dialog.popup_centered()


func _restart_now() -> void:
	_remember_mission()
	ReplayRec.restart_seed = OS.get_environment("SHARDFALL_SEED")
	start_mission(int(level.get("id", 0)))   # skips the mission list, straight into the game


## Job change #135 (c): per-mission remembered speed and layout (F4 switch, default off).
func _remember_mission() -> void:
	if not G.Features.on("mission_memory") or test_mode != "":
		return
	var MM = preload("res://scripts/mission_memory.gd")
	MM.put_for(int(level.get("id", 0)), skip.prev_speed if skip.on else G.sim_speed, hud.panel_layout.active_name())


func _apply_mission_memory() -> void:
	if not G.Features.on("mission_memory"):
		return
	var m: Dictionary = preload("res://scripts/mission_memory.gd").get_for(int(level.get("id", 0)))
	if m.is_empty():
		return
	if absf(float(m["speed"]) - 1.0) > 0.001:
		_set_speed(float(m["speed"]))
	if m["layout"] != "" and m["layout"] != hud.panel_layout.active_name():
		hud.panel_layout.choose_layout(m["layout"])


func _toggle_pause() -> void:
	G.paused = not G.paused
	if pause_label == null:
		pause_label = Label.new()
		pause_label.text = "PAUSED"
		pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_label.add_theme_font_size_override("font_size", 32)
		pause_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		pause_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 24)
		G.hud.add_child(pause_label)
	pause_label.visible = G.paused
	G.hud.message("Paused: orders wait until you resume." if G.paused else "Resumed.", Color(1.0, 0.85, 0.3))
