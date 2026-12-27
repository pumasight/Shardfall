# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelcards. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

var _n := 0


## Job change #106 step 1 SHARDFALL_TEST=panelcards: each side-panel section (STRUCTURES, UNITS, GAME)
## is a card: a PanelContainer whose panel style has a border and rounded corners, and it wraps buttons.
func tick(_delta: float) -> void:
	main.get_window().size = Vector2i(1280, 720)   # headless starts at 64x64 when it runs alone
	_n += 1
	if _n < 10:
		return
	var titles := []
	var styled := 0
	var wraps := 0
	for entry in main.hud.section_cards:
		var card: PanelContainer = entry[1]
		titles.append(entry[0])
		var st = card.get_theme_stylebox("panel")
		if st is StyleBoxFlat and st.border_width_top > 0 and st.corner_radius_top_left > 0:
			styled += 1
		if not card.find_children("*", "Button", true, false).is_empty():
			wraps += 1
	# Job change #100 step 1: the MESSAGES log card joins the four cards. Every card has a fold head button, so 5.
	var ok: bool = titles == ["STATUS", "OBJECTIVE", "STRUCTURES", "UNITS", "GAME", "MESSAGES", "COMMANDERS", "OFFICER", "ORDERS"] and styled == 9 and wraps == 9
	# Tim 2026-12-24: no TO TEST card; the count is on an Esc menu button (F10 opens the list as before).
	main.hud.set_playtest_badge(3)
	main._open_menu()
	var pt_btns: Array = main.pause_menu.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("To test"))
	var pt_ok: bool = pt_btns.size() == 1 and pt_btns[0].text == "To test: 3  (F10)"
	main._menu_action("playtest")
	pt_ok = pt_ok and not main.pause_menu.is_open() and main.hud.playtest_panel != null and main.hud.playtest_panel.visible
	main.hud.toggle_playtest_panel(main.playtest_list())
	main.hud.set_playtest_badge(0)
	print("panelcards: TO TEST menu %s" % str(pt_ok))
	ok = ok and pt_ok
	# Tim 2026-12-24: no UNITS side card; the buildings that make units have the buttons.
	ok = ok and not main.hud.card_bodies["UNITS"].is_visible_in_tree() and not main.hud.card_bodies["STRUCTURES"].is_visible_in_tree()
	# Tim 2026-12-24: the mini map is the one card on screen, top right; a saved layout cannot bring the column back.
	var pl = main.hud.panel_layout
	pl.saved = {"dock:GAME": [3], "dock:MESSAGES": [3], "dock:STRUCTURES": [3], "dock:UNITS": [4]}
	pl._apply_all()
	main.hud._process(0.0)
	var box: Control = main.hud.map_box
	var one_ok: bool = not main.hud.side_panel.visible and box.visible and box.get_global_rect().end.x <= main.get_viewport().get_visible_rect().size.x and main.hud.side_width() == 0.0
	main.hud.toggle_map_size()
	one_ok = one_ok and main.hud.minimap.custom_minimum_size.x != 230.0
	main.hud.toggle_map_size()
	one_ok = one_ok and main.hud.minimap.custom_minimum_size.x == 230.0
	main.hud.toggle_help()
	one_ok = one_ok and main.hud.side_panel.visible and not box.visible
	main.hud.toggle_help()
	main.hud._process(0.0)
	one_ok = one_ok and not main.hud.side_panel.visible and box.visible
	print("panelcards: one card %s" % str(one_ok))
	ok = ok and one_ok
	# Job change #106 step 2: the power readout is a bar, and its label sits on the bar.
	var bar_ok: bool = main.hud.power_bar != null and main.hud.power_lbl.get_parent() == main.hud.power_bar
	bar_ok = bar_ok and main.hud.power_bar.max_value >= 1.0
	ok = ok and bar_ok
	# Tim 2026-12-24: STATUS sits in one row with the mini map, at the top of the side panel.
	ok = ok and main.hud.card_bodies["STATUS"].get_parent().get_parent().get_parent() == main.hud.minimap.get_parent()
	var row: Array = main.hud.minimap.get_parent().get_children()
	ok = ok and row.size() == 3 and row[1] == main.hud.minimap and main.hud.minimap.custom_minimum_size == Vector2(230, 230)
	# Job change #106 step 3: a unit button has a bordered normal box and a hover box that differs from it.
	var btn_ok := false
	var sample: Button = main.hud.unit_btns.values()[0] if not main.hud.unit_btns.is_empty() else null
	if sample != null:
		var n = sample.get_theme_stylebox("normal")
		var h = sample.get_theme_stylebox("hover")
		btn_ok = n is StyleBoxFlat and h is StyleBoxFlat and n.border_width_top > 0 and h.bg_color != n.bg_color
	ok = ok and btn_ok
	# Job change #106 step 4: folding a card hides its body; unfolding shows it again.
	main.hud.set_card_folded("UNITS", true)
	var fold_ok: bool = not main.hud.card_bodies["UNITS"].visible
	# Job change #106 step 4 (default): the GAME card starts folded.
	fold_ok = fold_ok and main.hud.card_bodies.has("GAME") and not main.hud.card_bodies["GAME"].visible
	main.hud.set_card_folded("UNITS", false)
	fold_ok = fold_ok and main.hud.card_bodies["UNITS"].visible
	# Job change #106 step 5: the STATUS card folds too (its body holds the money and power bar).
	main.hud.set_card_folded("STATUS", true)
	fold_ok = fold_ok and not main.hud.card_bodies["STATUS"].visible
	main.hud.set_card_folded("STATUS", false)
	fold_ok = fold_ok and main.hud.card_bodies["STATUS"].visible
	ok = ok and fold_ok
	print("panelcards: fold %s" % str(fold_ok))
	print("panelcards: button look %s" % str(btn_ok))
	print("panelcards: sections %s styled %d with buttons %d power_bar %s" % [str(titles), styled, wraps, str(bar_ok)])
	print("panelcards: PASS" if ok else "panelcards: FAIL")
	main.end_test()
