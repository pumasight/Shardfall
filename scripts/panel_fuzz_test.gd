# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelfuzz: random mouse drags / resizes / right-clicks over every panel, grip and menu,
# then checks nothing else changed (no pause, no mission page, no hidden card, everything on screen).
extends RefCounted



static func _btn(pos: Vector2, idx: int, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = idx
	e.pressed = down
	e.button_mask = (1 << (idx - 1)) if down else 0
	return e


static func _move(pos: Vector2, rel: Vector2, held: bool) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return e


## Returns a list of problems (empty = fine).
static func problems(h, paused0: bool, hidden0: int) -> Array:
	var out := []
	if G.paused != paused0:
		out.append("paused changed to %s" % G.paused)
	if h.mission_page.visible:
		out.append("mission page opened")
	if h.panel_layout.hidden_titles().size() != hidden0:
		out.append("a card got hidden")
	var win: Vector2 = h.get_viewport().get_visible_rect().size
	for t in h.panel_layout.cards.keys():
		var c: Control = h.panel_layout.cards[t]["card"]
		if not c.visible or h.panel_layout.is_docked(t):   # docked cards scroll with the column (#129 step 7)
			continue
		var r := c.get_global_rect()
		if r.position.y < -1.0 or r.position.y > win.y - 20.0 or r.end.x < 30.0 or r.position.x > win.x - 30.0:
			out.append("card %s off screen %s" % [t, r])
	# #129 step 2: the top bar is only a see-through holder now; the per-card on-screen check above is what matters.
	var side: Control = h.side_panel   # the whole panel; its contents keep a margin inside it
	var sr: Rect2 = side.get_global_rect()
	if side.is_visible_in_tree() and (absf(sr.end.x - win.x) > 1.0 or sr.size.x > 480.0):   # hidden since the map-first screen (2026-12-24)
		var wide := []
		for ch in h.side_cards.get_children():
			if ch is Control and ch.get_combined_minimum_size().x > 240.0:
				wide.append("%s min=%s title=%s" % [ch.name, ch.get_combined_minimum_size(), str(h.panel_layout.cards.keys().filter(func(t): return h.panel_layout.cards[t]["card"] == ch))])
		out.append("side panel moved/grew %s wide children: %s" % [sr, str(wide)])
	# no two big cards may fully cover each other beyond reach: each header must stay clickable (top-most at its point)
	return out


const DRAG_FRAME_BUDGET_MS := 50.0   # the lag Tim saw while dragging panels


static func run(main: Node) -> void:
	var h = G.hud
	var pl = h.panel_layout
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SHARDFALL_FUZZ_SEED")) if OS.get_environment("SHARDFALL_FUZZ_SEED") != "" else 12345
	var paused0: bool = G.paused
	var hidden0: int = pl.hidden_titles().size()
	main.get_window().size = Vector2i(1600, 900)   # headless windows start at 64x64
	await main.get_tree().process_frame
	var win: Vector2 = h.get_viewport().get_visible_rect().size
	var bad := []
	var worst_ms := 0.0
	var quit_boxes := 0
	var total_ms := 0.0
	var n_ms := 0
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	# targets: every card header + grip, the top bar (empty parts), its handle, the objective box, random spots
	for i in 400:
		var pts := []
		for t in pl.cards.keys():
			var c: Control = pl.cards[t]["card"]
			if c.visible and c.is_inside_tree():
				var hd: Control = pl.cards[t]["head"]
				pts.append(hd.get_global_rect().get_center())
		if h.top_bar != null:
			var r: Rect2 = h.top_bar.get_global_rect()
			pts.append(r.position + Vector2(8, 8))
			pts.append(r.end - Vector2(6, 6))
		for t in pl._bz.keys():
			var g = pl._bz[t].get("grip")
			if g != null and g.is_visible_in_tree():
				pts.append(g.get_global_rect().get_center())
		if h.obj_panel != null:
			pts.append(h.obj_panel.get_global_rect().get_center())
		pts.append(Vector2(rng.randf() * win.x, rng.randf() * win.y))
		var p: Vector2 = pts[rng.randi() % pts.size()]
		var kind := rng.randi() % 5
		var q := p + Vector2(rng.randf_range(-700, 700), rng.randf_range(-400, 400))
		if kind <= 2:   # left drag, maybe released far away or outside the window
			Input.parse_input_event(_btn(p, MOUSE_BUTTON_LEFT, true))
			for s in 6:
				var t0 := Time.get_ticks_usec()
				Input.parse_input_event(_move(p.lerp(q, (s + 1) / 6.0), (q - p) / 6.0, true))
				if s % 2 == 1:
					await main.get_tree().process_frame
					var ms := (Time.get_ticks_usec() - t0) / 1000.0   # time for the events + the frame that handled them
					worst_ms = maxf(worst_ms, ms)
					total_ms += ms
					n_ms += 1
			Input.parse_input_event(_btn(q, MOUSE_BUTTON_LEFT, false))
		elif kind == 3:   # right click, then a random menu item (or click elsewhere)
			Input.parse_input_event(_btn(p, MOUSE_BUTTON_RIGHT, true))
			Input.parse_input_event(_btn(p, MOUSE_BUTTON_RIGHT, false))
			await main.get_tree().process_frame
			if h._panel_menu != null and rng.randf() < 0.7:
				h._panel_menu.id_pressed.emit(rng.randi() % 6)
		else:   # plain click
			Input.parse_input_event(_btn(p, MOUSE_BUTTON_LEFT, true))
			Input.parse_input_event(_btn(p, MOUSE_BUTTON_LEFT, false))
		await main.get_tree().process_frame
		await main.get_tree().process_frame   # the HUD re-clamps in _process, layout settles a frame later
		# a hidden card (menu "Hide") is legal; bring it back so later checks stay meaningful
		pl.show_all()
		# A click on the side panel's "Quit game" button legally opens the quit box, which pauses the sim and
		# swallows later clicks (seen once under heavy load). Answer "Keep playing" so the fuzz goes on.
		if main._quit_dialog != null and main._quit_dialog.visible:
			main._quit_dialog.hide()
			main._quit_dialog.canceled.emit()
			quit_boxes += 1
		var pr := problems(h, paused0, hidden0)
		if not pr.is_empty():
			bad.append("step %d kind %d at %s: %s" % [i, kind, p, str(pr)])
			if bad.size() >= 400:
				break
		await main.get_tree().process_frame
	for b in bad:
		print("panelfuzz FAIL ", b)
	print("panelfuzz drag frames: avg %.1f ms, worst %.1f ms (budget %.0f)" % [total_ms / maxf(n_ms, 1), worst_ms, DRAG_FRAME_BUDGET_MS])
	if worst_ms > DRAG_FRAME_BUDGET_MS:
		bad.append("drag frame took %.1f ms" % worst_ms)
	print("panelfuzz: PASS" if bad.is_empty() else "panelfuzz: FAIL (%d)" % bad.size())
	main.end_test()
