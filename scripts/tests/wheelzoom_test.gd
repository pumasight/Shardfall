# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=wheelzoom. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=wheelzoom: the wheel goes through the real input pipeline (push_input, so GUI controls get
## their turn first). It must zoom over the open field and over the minimap, and must NOT zoom while the
## pointer is over an open scrolling panel (the F1 help sheet), because that panel scrolls instead.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var ok := {}
	var vp := main.get_viewport()
	main.get_window().size = Vector2i(1280, 720)   # the headless window is 64x64; the side column and top bar need room
	await main.get_tree().process_frame   # let the layout settle, or the rects below are still zero
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var field := vp.get_visible_rect().size * Vector2(0.4, 0.45)
	var mm: Rect2 = main.hud.minimap.get_global_rect()
	ok["minimap_laid_out"] = mm.size.x > 0.0
	ok["zoom_open_field"] = main._wheel_moves_cam(field)
	ok["zoom_over_minimap"] = main._wheel_moves_cam(mm.get_center())
	# Open F1 the way the game does (the panel and the sheet inside it), then put both back as they were.
	var was_panel: bool = main.hud.help_panel.visible
	var was_sheet: bool = main.hud.help_sheet.visible
	var was_min: Vector2 = main.hud.help_sheet.custom_minimum_size
	main.hud.help_panel.visible = true
	main.hud.help_sheet.visible = true
	main.hud.help_sheet.custom_minimum_size = Vector2(400.0, 300.0)   # the test window is tiny; give the sheet room
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var hs: Rect2 = main.hud.help_sheet.get_global_rect()
	ok["help_sheet_laid_out"] = hs.size.x > 0.0 and hs.size.y > 0.0
	ok["help_scroll_blocks_zoom"] = not main._wheel_moves_cam(hs.get_center())
	main.hud.help_sheet.custom_minimum_size = was_min
	main.hud.help_panel.visible = was_panel
	main.hud.help_sheet.visible = was_sheet
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("WHEELZOOM %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
