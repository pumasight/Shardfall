# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sidepage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._sp_started:   # the test loop calls this each frame; run it once
		return
	main._sp_started = true
	var h = G.hud
	h.close_mission_page()
	h.toggle_features_panel()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var fp: Control = h.features_panel
	var ok: bool = h.features_page.visible and not h.side_cards.visible and fp != null and fp.get_parent() == h.features_page
	var pr: Rect2 = h.features_page.get_global_rect()
	var fr: Rect2 = fp.get_global_rect()
	var fits: bool = fr.position.x >= pr.position.x - 1.0 and fr.end.x <= pr.end.x + 1.0
	ok = ok and fits
	print("sidepage: features open %s cards_hidden %s fits %s (page %.0f, panel %.0f px)" % [
		str(h.features_page.visible), str(not h.side_cards.visible), str(fits), pr.size.x, fr.size.x])
	h.toggle_level_panel()   # the mission page takes the right panel and the features page closes
	await main.get_tree().process_frame
	var swapped: bool = not h.features_page.visible and h.features_panel == null and h.mission_page.visible
	ok = ok and swapped
	print("sidepage: mission page replaces features %s" % str(swapped))
	h.toggle_level_panel()   # back to the cards
	await main.get_tree().process_frame
	h.toggle_features_panel()   # open, close, open again: a rebuild must not stack two panels
	await main.get_tree().process_frame
	h.toggle_features_panel()
	await main.get_tree().process_frame
	h.toggle_features_panel()
	await main.get_tree().process_frame
	var one: bool = h.features_page.get_child_count() == 1
	ok = ok and one
	print("sidepage: rebuild keeps one panel %s (children %d)" % [str(one), h.features_page.get_child_count()])
	h.toggle_features_panel()   # F4 closes it
	await main.get_tree().process_frame
	var back: bool = not h.features_page.visible and h.side_cards.visible and h.features_panel == null
	ok = ok and back
	print("sidepage: F4 closes, cards back %s" % str(back))
	print("sidepage: PASS" if ok else "sidepage: FAIL")
	main.get_tree().quit()
