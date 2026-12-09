# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=quit. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=quit: the pause menu has a Quit game button; the confirm asks only for an unsaved game in progress;
## the quit itself exits with code 0.
func tick(_delta: float) -> void:
	var ok := {}
	main._open_menu()
	var labels := []
	for c in main.pause_menu.panel.find_children("*", "Button", true, false):
		labels.append(c.text)
	ok["menu_button"] = "Quit game" in labels
	main._close_menu(true)
	G.hud.level_panel.visible = true
	ok["menu_no_ask"] = not main._needs_quit_confirm()
	G.hud.level_panel.visible = false
	G.game_over = false
	G.time = 5.0
	main._last_save_t = -1.0
	ok["ask_unsaved"] = main._needs_quit_confirm()
	main._last_save_t = G.time
	ok["no_ask_saved"] = not main._needs_quit_confirm()
	# Close box (#125): opens, pauses, Keep playing restores, a second request does nothing.
	main._last_save_t = -1.0
	G.paused = false
	main._request_quit()
	ok["box_open"] = main._quit_dialog != null and main._quit_dialog.visible and G.paused
	var btns := []
	for c in main._quit_dialog.find_children("*", "Button", true, false):
		btns.append(c.text)
	ok["box_buttons"] = "Save and quit" in btns and "Quit without saving" in btns and "Keep playing" in btns
	main._request_quit()
	ok["second_noop"] = main._quit_dialog.visible and main._quit_was_paused == false
	main._quit_dialog.canceled.emit()
	ok["keep_restores"] = not main._quit_dialog.visible and not G.paused
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("QUIT %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
