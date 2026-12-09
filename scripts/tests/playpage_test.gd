# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=playpage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._pp_started:
		return
	main._pp_started = true
	var h = G.hud
	var pt = main.playtest_list()
	h.close_side_pages()
	h.toggle_playtest_panel(pt)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var in_page: bool = h.playtest_page.visible and h.playtest_panel != null and h.playtest_panel.get_parent() == h.playtest_page and not h.side_cards.visible
	var fits: bool = h.playtest_panel.size.x <= h.playtest_page.size.x + 1.0
	print("playpage: F10 in page %s cards_hidden %s fits %s (page %.0f, panel %.0f px)" % [
		str(in_page), str(not h.side_cards.visible), str(fits), h.playtest_page.size.x, h.playtest_panel.size.x])
	var ok: bool = in_page and fits
	# Step 7: while the page is open, edge scroll is off (the mouse at the right edge does not move the map).
	var edge_off: bool = main.cam.edge_blocked() and not main.cam.edge_active() and main._edge_block_reason() == "side page open"
	print("playpage: edge scroll off while page open %s" % str(edge_off))
	ok = ok and edge_off
	h.toggle_level_panel()   # the mission list replaces the checklist
	await main.get_tree().process_frame
	var swapped: bool = h.mission_page.visible and not h.playtest_page.visible and h.playtest_panel == null
	print("playpage: mission replaces checklist %s" % str(swapped))
	ok = ok and swapped
	h.toggle_level_panel()   # back to the cards
	await main.get_tree().process_frame
	h.toggle_playtest_panel(pt)   # F10 opens again
	await main.get_tree().process_frame
	h.toggle_playtest_panel(pt)   # F10 closes
	await main.get_tree().process_frame
	var closed: bool = not h.playtest_page.visible and h.side_cards.visible and h.playtest_panel == null
	print("playpage: F10 closes, cards back %s" % str(closed))
	ok = ok and closed and not main.cam.edge_blocked()
	h.toggle_playtest_panel(pt)
	await main.get_tree().process_frame
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	main._key(ev)
	await main.get_tree().process_frame
	var menu_shut: bool = main.pause_menu == null or not main.pause_menu.is_open()
	var esc_closed: bool = not h.any_side_page_open() and h.side_cards.visible and menu_shut and h.playtest_panel == null
	print("playpage: Esc closes checklist %s (menu stayed shut %s)" % [str(esc_closed), str(menu_shut)])
	ok = ok and esc_closed
	print("playpage: PASS" if ok else "playpage: FAIL")
	main.get_tree().quit()
