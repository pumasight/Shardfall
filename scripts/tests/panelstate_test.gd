# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelstate. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._panelstate_started:   # awaiting below lets the dispatcher call us again
		return
	main._panelstate_started = true
	main.hud.panel_layout.unretire()   # the column as it was, so there are cards that could move
	main.hud.left_panel.visible = true   # Esc > Message history: where the MESSAGES card lives now
	var ok := true
	main.get_window().size = Vector2i(1280, 720)   # headless window is 64x64; the overlay needs room
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var base: float = main.hud.log_scroll.custom_minimum_size.y
	# #131: a transient expand is an overlay: the other cards in the column do not move at all.
	main.hud._process(0.0)   # the mini map box places itself for this window size before the snapshot
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var snap := main._panel_positions()
	main.hud.set_msg_expanded(true)
	var over_ok: bool = main.hud.msg_expanded and main.hud.msg_overlay and main.hud.log_scroll.top_level and is_equal_approx(main.hud.log_scroll.custom_minimum_size.y, base)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	main.hud._tick_msg_state(0.0)
	over_ok = over_ok and main.hud.log_scroll.size.y > base + 50.0 and snap == main._panel_positions()
	for i in 120:   # mouse over the overlay: no flicker, stays expanded
		main.hud.test_mouse = main.hud.log_scroll.global_position + Vector2(20, main.hud.log_scroll.size.y - 20.0)   # below the slot, over the overlay only
		main.hud._tick_msg_state(0.016)
	var a: bool = over_ok and main.hud.msg_expanded
	main.hud._tick_msg_state(0.5)
	a = a and main.hud.msg_expanded
	main.hud.test_mouse = Vector2(5000, 5000)   # mouse leaves
	main.hud._tick_msg_state(1.2)
	await main.get_tree().process_frame
	a = a and not main.hud.msg_expanded and not main.hud.log_scroll.top_level and is_equal_approx(main.hud.log_scroll.custom_minimum_size.y, base) and snap == main._panel_positions()
	main.hud.set_msg_pinned(true)   # pinned: grows in place (min size grows, no overlay)
	var b: bool = main.hud.msg_expanded and not main.hud.msg_overlay and main.hud.log_scroll.custom_minimum_size.y > base
	main.hud._tick_msg_state(5.0)
	b = b and main.hud.msg_expanded
	main.hud.set_msg_pinned(false)
	main.hud._tick_msg_state(1.2)
	b = b and not main.hud.msg_expanded and is_equal_approx(main.hud.log_scroll.custom_minimum_size.y, base)
	# pin while a transient overlay is open converts it to an in-place expansion
	main.hud.set_msg_expanded(true)
	main.hud.set_msg_pinned(true)
	b = b and main.hud.msg_expanded and not main.hud.msg_overlay and not main.hud.log_scroll.top_level and main.hud.msg_spacer == null
	main.hud.set_msg_pinned(false)
	main.hud.set_msg_expanded(false)
	main.hud.set_card_folded("MESSAGES", true)
	main.hud.log_line("one")
	main.hud.log_line("two")
	main.hud.log_line("three")
	var c: bool = main.hud.msg_unread == 3 and main.hud.card_heads["MESSAGES"].text.contains("(3 new)")
	main.hud.set_msg_expanded(true)   # expanding a folded card unfolds it and clears the counter
	c = c and not main.hud.card_folded["MESSAGES"] and main.hud.msg_unread == 0 and not main.hud.card_heads["MESSAGES"].text.contains("new")
	main.hud.set_msg_expanded(false)
	# Frame budget: 1000 state ticks must be cheap (well under a frame each).
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		main.hud._tick_msg_state(0.016)
	var per_us := float(Time.get_ticks_usec() - t0) / 1000.0
	var e: bool = per_us < 200.0
	ok = a and b and c and e
	print("panelstate: expand/collapse %s pin %s unread %s tick %.1f us %s" % [str(a), str(b), str(c), per_us, str(e)])
	print("panelstate: PASS" if ok else "panelstate: FAIL")
	main.end_test()
