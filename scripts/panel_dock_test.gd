# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=paneldock (#128): a card dropped on the right column becomes its child and stays; it can float
# again; Reset returns it to its original home; the dock slot is saved and restored.
extends RefCounted


static func run(main: Node) -> void:
	var pl = G.hud.panel_layout
	pl.window_size = func(): return Vector2(1600, 900)
	var r := {}
	var card: Control = null
	for e in G.hud.section_cards:
		if e[0] == "UNITS":
			card = e[1]
	var home: Node = card.get_parent()
	var col: Control = pl.dock_target
	r["target"] = col != null and col == G.hud.side_cards
	pl.move_card("UNITS", Vector2(200, 100))   # floating first, like a drag
	r["floating"] = pl.is_free("UNITS") and not pl.is_docked("UNITS")
	# a drop over the column rectangle docks it at the slot under the pointer
	pl.dock_rect = func(): return Rect2(1300, 0, 300, 900)
	r["over"] = pl._drop_over_dock(Vector2(1400, 300)) and not pl._drop_over_dock(Vector2(200, 300))
	pl.update_drop_indicator(Vector2(1400, 300), true)
	r["line_on"] = pl.drop_indicator_visible()
	pl.update_drop_indicator(Vector2(200, 300), true)
	r["line_off_outside"] = not pl.drop_indicator_visible()
	pl.update_drop_indicator(Vector2(1400, 300), true)
	pl.update_drop_indicator(Vector2.ZERO, false)
	r["line_off_release"] = not pl.drop_indicator_visible()
	pl.dock_card("UNITS", 1)
	var landed := card.get_index() == 1   # read at once: later frames may re-arrange the OTHER cards
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	r["child"] = card.get_parent() == col and pl.is_docked("UNITS") and landed
	r["saved"] = pl.saved.has("dock:UNITS") and not pl.saved.has("UNITS")
	# stays put: the column re-flowing must not push it out
	G.hud.message("dock test", Color.WHITE)
	await main.get_tree().process_frame
	r["stays"] = card.get_parent() == col
	pl.float_card("UNITS")
	r["float"] = pl.is_free("UNITS") and not pl.is_docked("UNITS") and not pl.saved.has("dock:UNITS")
	pl.dock_card("UNITS", 0)
	pl.move_card("UNITS", Vector2.INF)   # lifted out of the column keeps the ORIGINAL home
	r["home_kept"] = pl.cards["UNITS"]["home"] == home
	pl.dock_card("UNITS", 0)
	pl.reset_card("UNITS")
	r["reset"] = card.get_parent() == home and not pl.saved.has("dock:UNITS")
	pl.persist = false
	var ok := true
	for k in r:
		ok = ok and r[k]
	print("paneldock: %s" % str(r))
	print("paneldock: PASS" if ok else "paneldock: FAIL")
	main.end_test()
