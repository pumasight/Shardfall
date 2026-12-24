# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelcards. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #106 step 1 SHARDFALL_TEST=panelcards: each side-panel section (STRUCTURES, UNITS, GAME)
## is a card: a PanelContainer whose panel style has a border and rounded corners, and it wraps buttons.
func tick(_delta: float) -> void:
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
	var ok: bool = titles == ["STATUS", "OBJECTIVE", "BATTLE", "STRUCTURES", "UNITS", "GAME", "MESSAGES", "SELECTED", "TO TEST", "COMMANDERS", "OFFICER", "ORDERS", "UNIT"] and styled == 13 and wraps == 13
	# SELECTED card hides when nothing is selected. A building shows its own panel on the map instead (Tim 2026-12-24);
	# a unit shows the card.
	main.selected = []
	main.hud._process(0.0)
	var sel_ok: bool = not main.hud.sel_card.visible
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3(18.0, 0.0, 153.0))
	main.selected = [hq]
	main.hud._process(0.0)
	sel_ok = sel_ok and not main.hud.sel_card.visible and main.hud.bld_panel.visible and main.hud.bld_panel.get_parent() == main.hud
	main.selected = [main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0, 0.0, 8.0))]
	main.hud._process(0.0)
	sel_ok = sel_ok and main.hud.sel_card.visible and not main.hud.bld_panel.visible
	main.selected = []
	ok = ok and sel_ok
	# Job change #130 step 1: TO TEST card shows with items, hides at 0, "keep visible" switch overrides, hide works.
	main.hud.set_playtest_badge(3)
	var pt_ok: bool = main.hud.pt_card.visible and main.hud.pt_btn.text.begins_with("3 to test")
	main.hud.set_playtest_badge(0)
	pt_ok = pt_ok and not main.hud.pt_card.visible
	main.hud.panel_layout.saved["showempty:TO TEST"] = [1.0, 0.0]
	main.hud._update_pt_card()
	pt_ok = pt_ok and main.hud.pt_card.visible
	main.hud.panel_layout.saved.erase("showempty:TO TEST")
	main.hud.set_playtest_badge(2)
	main.hud.panel_layout.set_hidden("TO TEST", true)
	main.hud._update_pt_card()
	pt_ok = pt_ok and not main.hud.pt_card.visible
	main.hud.panel_layout.set_hidden("TO TEST", false)
	main.hud.set_playtest_badge(0)
	print("panelcards: TO TEST card %s" % str(pt_ok))
	ok = ok and pt_ok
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
