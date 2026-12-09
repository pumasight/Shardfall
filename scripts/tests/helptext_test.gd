# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=helptext. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._helptext_started:
		return
	main._helptext_started = true
	var OH = preload("res://scripts/options_help.gd")
	var FX = preload("res://scripts/fx_filter.gd")
	var saved_show: bool = FX.load_show_help()
	main.get_window().size = Vector2i(1280, 720)
	await main.get_tree().process_frame
	main.hud.toggle_features_panel()
	await main.get_tree().process_frame
	var problems: Array = []
	# every row on the page must carry a help label (the preset info line is plain text, not an option)
	var rows := 0
	for g in main.hud.fx_groups:
		for it in main.hud.fx_groups[g]["items"]:
			if it[0] is Label:
				continue
			rows += 1
			if it.size() < 3 or it[2] == null or str(it[2].text).strip_edges() == "":
				problems.append("a row in '%s' has no explanation line" % g)
	var ids: Array = main.hud.fx_help.keys()
	for id in G.Features.REGISTRY:
		if not main.hud.fx_help.has(id):
			problems.append("switch '%s' is not on the page with help" % id)
	problems.append_array(OH.problems(ids))
	# show / hide explanations
	var on_ok: bool = main.hud.fx_help["art_look"].visible and main.hud.fx_groups["Display"]["intro"].visible
	FX.save_show_help(false)
	main.hud.fx_show_help = false
	main.hud._fx_apply()
	var off_ok: bool = not main.hud.fx_help["art_look"].visible and not main.hud.fx_groups["Display"]["intro"].visible
	main.hud.fx_show_help = true
	main.hud._fx_apply()
	# the "Now:" prefix follows the choice
	var now_ok: bool = main.hud.fx_help["art_look"].text.begins_with("Now: ")
	# search finds the explanation text, not only the label
	main.hud.fx_search.text_changed.emit("turning beam")
	var hit_ok := false
	var visible_rows := 0
	for g in main.hud.fx_groups:
		for it in main.hud.fx_groups[g]["items"]:
			if it[0].visible and not (it[0] is Label):
				visible_rows += 1
				hit_ok = hit_ok or it[1].contains("sensor_beam")
	main.hud.fx_search.text_changed.emit("")
	# card menu: same item count as the help table, each with a tooltip
	main.hud._open_panel_menu("MESSAGES")
	var menu: PopupMenu = main.hud._panel_menu
	var menu_ok: bool = menu != null and menu.item_count == OH.CARD_MENU.size()
	if menu_ok:
		for i in menu.item_count:
			if menu.get_item_tooltip(i).strip_edges() == "":
				menu_ok = false
		menu.hide()
	# a fake undocumented option is caught
	var fake: Array = OH.problems(ids + ["fake_new_option"])
	var catch_ok: bool = fake.size() > 0
	main.hud.toggle_features_panel()
	FX.save_show_help(saved_show)
	var ok: bool = problems.is_empty() and on_ok and off_ok and now_ok and hit_ok and visible_rows >= 1 and menu_ok and catch_ok
	print("helptext: rows=%d switches=%d on=%s off=%s now=%s search=%s menu=%s catches_missing=%s" % [rows, G.Features.REGISTRY.size(), on_ok, off_ok, now_ok, hit_ok, menu_ok, catch_ok])
	for p in problems:
		print("helptext problem: " + str(p))
	print("helptext: PASS" if ok else "helptext: FAIL")
	main.get_tree().quit()
