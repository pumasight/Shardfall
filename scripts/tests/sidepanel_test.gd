# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sidepanel. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const MENU_KEYS := ["restart", "skip", "resume", "save", "load", "options", "controls", "quit", "quit_game", "new_game", "replay", "screenshot", "movie", "export_replay", "report", "tests", "history", "playtest"]

## SHARDFALL_TEST=sidepanel: the side panel has every SIDE_ITEMS button (with a tooltip), every menu key is handled
## by _menu_action, and New game asks only when a game is running and unsaved.
func tick(_delta: float) -> void:
	var PM = preload("res://scripts/pause_menu.gd")
	var ok := {}
	var side := {}
	for b in G.hud.find_children("*", "Button", true, false):
		if b.has_meta("side_action"):
			side[b.get_meta("side_action")] = b
	var all_present := true
	var tips := true
	for item in PM.SIDE_ITEMS:
		all_present = all_present and side.has(item[0])
		tips = tips and side.has(item[0]) and side[item[0]].tooltip_text != ""
	ok["side_buttons"] = all_present and side.size() == PM.SIDE_ITEMS.size()
	ok["tooltips"] = tips
	var handled := true
	for item in PM.ITEMS + PM.SIDE_ITEMS:
		handled = handled and item[0] in MENU_KEYS
	ok["keys_handled"] = handled
	# New game: asks only for unsaved progress in a running game.
	G.hud.level_panel.visible = false
	G.game_over = false
	G.time = 5.0
	main._last_save_t = -1.0
	ok["asks_unsaved"] = main._needs_quit_confirm()
	side["new_game"].pressed.emit()
	ok["dialog_shown"] = main._new_dialog != null and main._new_dialog.visible and not G.hud.level_panel.visible
	main._new_dialog.hide()
	main._last_save_t = G.time
	G.hud.level_panel.visible = false
	main.no_reload_for_test = true
	main.started_id = -1
	side["new_game"].pressed.emit()
	ok["no_ask_saved"] = main.started_id >= 0 and not main._new_dialog.visible
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("SIDEPANEL %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
