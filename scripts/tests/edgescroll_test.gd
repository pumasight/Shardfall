# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=edgescroll. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var ok := {}
	# Step 2: blocked while a panel or drag is up, free again after it closes.
	var help_was: bool = main.hud.help_panel.visible
	var drag_was: bool = main.mouse_down
	main.hud.help_panel.visible = false
	main.mouse_down = false
	ok["free_when_idle"] = not main._edge_blocked() and not main.cam.edge_blocked()
	main.hud.help_panel.visible = true
	ok["blocked_by_help"] = main._edge_blocked() and main.cam.edge_blocked()
	main.hud.help_panel.visible = false
	main.mouse_down = true
	ok["blocked_by_drag"] = main._edge_blocked()
	main.mouse_down = drag_was
	main.hud.help_panel.visible = help_was
	var vs := Vector2(800.0, 600.0)
	var tl: Vector2 = main.cam.edge_pan(Vector2(2.0, 2.0), vs)
	var br: Vector2 = main.cam.edge_pan(Vector2(798.0, 598.0), vs)
	ok["corner_top_left"] = tl.x < 0.0 and tl.y > 0.0
	ok["corner_bottom_right"] = br.x > 0.0 and br.y < 0.0
	ok["centre_still"] = main.cam.edge_pan(vs * 0.5, vs) == Vector2.ZERO
	ok["outside_window"] = main.cam.edge_pan(Vector2(-5.0, 300.0), vs) == Vector2.ZERO
	var inner: float = absf(main.cam.edge_pan(Vector2(main.cam.edge_band - 1.0, 300.0), vs).x)
	var border: float = absf(main.cam.edge_pan(Vector2(0.5, 300.0), vs).x)
	ok["ramp_inner_slow"] = inner > 0.0 and inner < 0.5
	ok["ramp_border_full"] = border > inner and border <= 1.0
	ok["band_edge_zero"] = main.cam.edge_pan(Vector2(main.cam.edge_band, 300.0), vs).x == 0.0
	# Job #98b: right and top borders pan the right way; a lost release must not block the pan for good.
	ok["right_edge_pans"] = main.cam.edge_pan(Vector2(798.0, 300.0), vs).x > 0.0
	ok["top_edge_pans"] = main.cam.edge_pan(Vector2(400.0, 2.0), vs).y > 0.0
	main.mouse_down = true
	main.dragging = true
	main._clear_stuck_mouse()
	ok["stuck_release_cleared"] = not main.mouse_down and not main.dragging
	# Step 5a: the feature switch turns edge pan off even when nothing blocks it, and comes back on.
	var sw_was: bool = main.cam.edge_scroll_on
	main.cam.edge_scroll_on = false
	ok["switch_off_no_pan"] = not main.cam.edge_active()
	main.cam.edge_scroll_on = true
	ok["switch_on_pans"] = main.cam.edge_active() == (not main._edge_blocked())
	main.cam.edge_scroll_on = sw_was
	main.cam.edge_dwell = 0.0
	var first: Vector2 = main.cam.edge_step(tl, 0.1)
	var second: Vector2 = main.cam.edge_step(tl, 0.1)
	ok["dwell_holds_then_moves"] = first == Vector2.ZERO and second == tl
	main.cam.edge_step(Vector2.ZERO, 0.1)
	ok["dwell_resets_outside"] = main.cam.edge_dwell == 0.0
	# Job #98c map-edge cue: the flag needs the clamp to have held AND the cursor to push.
	ok["clamp_cue"] = main.cam.edge_cue_due(true, tl) and not main.cam.edge_cue_due(false, tl) and not main.cam.edge_cue_due(true, Vector2.ZERO)
	# Over the side panel only the thin strip at the border scrolls (Tim 2026-12-24).
	var real := main.get_viewport().get_visible_rect().size
	ok["no_panel_without_page"] = not main.hud.side_panel.visible and not (main.cam.panel_rect.call() as Rect2).has_area()
	main.hud.toggle_help()
	var panel: Rect2 = main.cam.panel_rect.call()
	ok["scrollbar_does_not_pan"] = panel.has_point(Vector2(real.x - 14.0, real.y * 0.5)) and main.cam.edge_pan(Vector2(real.x - 14.0, real.y * 0.5), real) == Vector2.ZERO
	ok["frame_strip_pans"] = main.cam.edge_pan(Vector2(real.x - 2.0, real.y * 0.5), real).x > 0.0
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("EDGESCROLL %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
