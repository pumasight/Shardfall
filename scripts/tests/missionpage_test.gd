# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=missionpage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._mp_started:   # the test loop calls this each frame; run it once
		return
	main._mp_started = true
	var h = G.hud
	h.close_mission_page()
	h.toggle_level_panel()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var lp: Control = h.level_panel
	var ok: bool = h.mission_page.visible and not h.side_cards.visible and lp.get_parent() == h.mission_page
	var pr: Rect2 = h.mission_page.get_global_rect()
	var lr: Rect2 = lp.get_global_rect()
	var fits: bool = lr.position.x >= pr.position.x - 1.0 and lr.end.x <= pr.end.x + 1.0
	ok = ok and fits
	print("missionpage: open page %s cards_hidden %s fits %s (panel %.0f, list %.0f px)" % [
		str(h.mission_page.visible), str(not h.side_cards.visible), str(fits), pr.size.x, lr.size.x])
	h.toggle_level_panel()
	await main.get_tree().process_frame
	ok = ok and not h.mission_page.visible and h.side_cards.visible and not lp.visible
	print("missionpage: closed, cards back %s" % str(h.side_cards.visible))
	print("missionpage: PASS" if ok else "missionpage: FAIL")
	main.get_tree().quit()
