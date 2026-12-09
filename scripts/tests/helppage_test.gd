# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=helppage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


func tick(_delta: float) -> void:
	if main._hp_started:
		return
	main._hp_started = true
	var h = G.hud
	h.close_side_pages()
	h.toggle_help()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var pr: Rect2 = h.help_page.get_global_rect()
	var hr: Rect2 = h.help_sheet.get_global_rect()
	var fits: bool = hr.position.x >= pr.position.x - 1.0 and hr.end.x <= pr.end.x + 1.0
	var ok: bool = h.help_page.visible and not h.side_cards.visible and h.help_panel.get_parent() == h.help_page and fits
	print("helppage: F1 in page %s cards_hidden %s fits %s (page %.0f, sheet %.0f px)" % [
		str(h.help_panel.get_parent() == h.help_page), str(not h.side_cards.visible), str(fits), pr.size.x, hr.size.x])
	h.toggle_level_panel()   # the mission page takes the right panel and help closes
	await main.get_tree().process_frame
	var swapped: bool = h.mission_page.visible and not h.help_page.visible and h.help_panel.get_parent() != h.help_page
	ok = ok and swapped
	print("helppage: mission replaces help %s" % str(swapped))
	h.toggle_level_panel()   # back to the cards
	await main.get_tree().process_frame
	h.toggle_help()   # F1 opens help again (the mission page closed it)
	await main.get_tree().process_frame
	h.toggle_help()   # F1 again closes
	await main.get_tree().process_frame
	var back: bool = not h.help_page.visible and h.side_cards.visible and h.help_panel.get_parent() == h
	ok = ok and back
	print("helppage: F1 closes, cards back %s" % str(back))
	h.show_controls()   # Controls stays a floating panel on the map
	await main.get_tree().process_frame
	var floats: bool = h.help_panel.visible and h.help_panel.get_parent() == h and not h.help_page.visible
	h.close_controls()
	ok = ok and floats
	print("helppage: Controls floats %s" % str(floats))
	# Step 5: Esc closes an open side page and does not open the pause menu.
	h.toggle_help()
	await main.get_tree().process_frame
	var esc_open: bool = h.any_side_page_open()
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	main._key(ev)
	await main.get_tree().process_frame
	var menu_shut: bool = main.pause_menu == null or not main.pause_menu.is_open()
	var esc_closed: bool = esc_open and not h.any_side_page_open() and h.side_cards.visible and menu_shut
	ok = ok and esc_closed
	print("helppage: Esc closes page %s (page was open %s, menu stayed shut %s)" % [str(esc_closed), str(esc_open), str(menu_shut)])
	print("helppage: PASS" if ok else "helppage: FAIL")
	main.get_tree().quit()
