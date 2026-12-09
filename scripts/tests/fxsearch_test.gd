# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fxsearch. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._fxsearch_started:
		return
	main._fxsearch_started = true
	main.get_window().size = Vector2i(1280, 720)
	var FX = preload("res://scripts/fx_filter.gd")
	var saved_folds: Dictionary = FX.load_folds()
	var saved_tab: String = FX.load_tab()
	FX.save_folds({})
	FX.save_tab("")
	await main.get_tree().process_frame
	main.hud.toggle_features_panel()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var ok := true
	var total := 0
	var vis_all := 0
	for g in main.hud.fx_groups:
		for it in main.hud.fx_groups[g]["items"]:
			total += 1
			vis_all += 1 if it[0].visible else 0
	ok = ok and total > 10 and vis_all == total and main.hud.fx_search != null and not main.hud.fx_empty.visible
	# type through the real input path: letters must go to the box, not to the hotkeys
	var focused: bool = main.hud.fx_search.has_focus()
	ok = ok and focused
	for ch in "ar":
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = OS.find_keycode_from_string(ch.to_upper())
		ev.physical_keycode = ev.keycode
		ev.unicode = ch.unicode_at(0)
		main.get_viewport().push_input(ev)
	await main.get_tree().process_frame
	var typed_ok: bool = main.hud.fx_search.text == "ar" and main.mode == "" and main.hud.fx_query == "ar"
	# keyword match: "skin" is only a keyword of the art row
	main.hud.fx_search.text = "skin"
	main.hud.fx_search.text_changed.emit("skin")
	var vis_skin := 0
	var art_vis := false
	for g in main.hud.fx_groups:
		for it in main.hud.fx_groups[g]["items"]:
			if it[0].visible:
				vis_skin += 1
				art_vis = art_vis or (it[0] is Button and it[0].text.begins_with("Art look"))
	var kw_ok: bool = vis_skin == 1 and art_vis and main.hud.fx_groups["Pinned"]["head"].visible and main.hud.fx_groups["Display"]["head"].visible
	main.hud.fx_search.text_changed.emit("zzzzqq")
	var none_ok: bool = main.hud.fx_empty.visible
	main.hud.fx_search.text_changed.emit("")
	var clear_ok: bool = not main.hud.fx_empty.visible
	for g in main.hud.fx_groups:
		for it in main.hud.fx_groups[g]["items"]:
			clear_ok = clear_ok and it[0].visible
	# Esc clears the box
	main.hud.fx_search.text_changed.emit("layout")
	main.hud.fx_search.text = "layout"
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	main.hud.fx_search.gui_input.emit(esc)
	var esc_ok: bool = main.hud.fx_search.text == "" and main.hud.fx_query == ""
	# folding: a folded group hides its rows, is remembered on disk, and opens while searching
	main.hud.fx_groups["Gameplay helpers"]["head"].pressed.emit()
	var fold_ok: bool = not main.hud.fx_groups["Gameplay helpers"]["body"].visible and FX.load_folds().get("Gameplay helpers", false)
	main.hud.fx_search.text_changed.emit("preset")
	fold_ok = fold_ok and main.hud.fx_groups["Gameplay helpers"]["body"].visible
	main.hud.fx_search.text_changed.emit("")
	fold_ok = fold_ok and not main.hud.fx_groups["Gameplay helpers"]["body"].visible
	# tabs: Display shows only that group, remembered on disk; a search still spans all groups; All restores
	main.hud.fx_tab_btns["Display"].pressed.emit()
	var tab_ok: bool = main.hud.fx_groups["Display"]["body"].visible and not main.hud.fx_groups["Pinned"]["body"].visible \
		and not main.hud.fx_groups["Gameplay helpers"]["head"].visible and FX.load_tab() == "Display"
	main.hud.fx_search.text_changed.emit("preset")
	tab_ok = tab_ok and main.hud.fx_groups["Gameplay helpers"]["body"].visible
	main.hud.fx_search.text_changed.emit("")
	main.hud.fx_tab_btns[""].pressed.emit()
	tab_ok = tab_ok and main.hud.fx_groups["Pinned"]["head"].visible and FX.load_tab() == ""
	main.hud.toggle_features_panel()   # close
	FX.save_folds(saved_folds)
	FX.save_tab(saved_tab)
	var line := "fxsearch: total=%d typed=%s kw=%s none=%s clear=%s esc=%s fold=%s tab=%s" % [total, typed_ok, kw_ok, none_ok, clear_ok, esc_ok, fold_ok, tab_ok]
	print(line)
	ok = ok and typed_ok and kw_ok and none_ok and clear_ok and esc_ok and fold_ok and tab_ok
	print("fxsearch: PASS" if ok else "fxsearch: FAIL")
	main.get_tree().quit()
