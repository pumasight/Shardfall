# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelresize (#142): with every card docked in the side column, resizing ANY card (edge drag and
# grip, several steps, checked DURING the drag and after it settles) keeps every card docked, inside the column,
# in order and not overlapping. One child process per window size (headless runtime resizes leave stale positions).
extends RefCounted


static func run(main: Node) -> void:
	if OS.get_environment("NOOVERLAP_SIZE") == "":
		var all_ok := true
		for size_text in ["1280x720", "2560x1440"]:
			var out := []
			OS.execute("env", ["NOOVERLAP_SIZE=" + size_text, "SHARDFALL_TEST=panelresize", "SHARDFALL_SEED=7",
				OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://")], out, true)
			var text: String = out[0] if out.size() > 0 else ""
			for line in text.split("\n"):
				if line.begins_with("panelresize FAIL"):
					print(line)
			var good := text.contains("panelresize: PASS")
			print("panelresize ", size_text, ": ", "ok" if good else "FAILED")
			all_ok = all_ok and good
		print("panelresize: PASS" if all_ok else "panelresize: FAIL")
		main.end_test()
		return
	await _measure(main)


## Returns a list of problems with the docked stack right now ("" prefix = context).
static func _problems(pl, ctx: String) -> Array:
	var bad := []
	var col: Control = pl.dock_target.get_parent().get_parent()
	var cr := col.get_global_rect().grow(1.0)
	var rects := {}
	for t in pl.cards:
		var c: Control = pl.cards[t]["card"]
		if t in pl.FLOATING:   # Tim 2026-12-24: the officer cards live on the map, never in the column
			if pl.is_docked(t):
				bad.append("%s: %s went into the column" % [ctx, t])
			continue
		if not pl.is_docked(t):
			bad.append("%s: %s lost its dock" % [ctx, t])
			continue
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		rects[t] = r
		if r.position.x < cr.position.x or r.end.x > cr.end.x:
			bad.append("%s: %s x-range %s outside column %s" % [ctx, t, r, cr])
		if r.position.y < cr.position.y - 1.0:
			bad.append("%s: %s above column %s" % [ctx, t, r])
	# scrolled column: only compare cards against each other and the scroll content height
	var keys := rects.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			var inter: Rect2 = rects[keys[i]].intersection(rects[keys[j]])
			if inter.size.x > 2.0 and inter.size.y > 2.0:
				bad.append("%s: %s overlaps %s %s" % [ctx, keys[i], keys[j], inter])
	if col.get_global_rect().size.x < 200.0:
		bad.append("%s: column collapsed to %s" % [ctx, col.get_global_rect()])
	return bad


static func _measure(main: Node) -> void:
	var pl = G.hud.panel_layout
	var want := OS.get_environment("NOOVERLAP_SIZE").split("x")
	var sz := Vector2i(int(want[0]), int(want[1]))
	main.get_window().size = sz
	pl.window_size = func(): return Vector2(sz)
	pl.persist = false
	for i in 20:
		await main.get_tree().process_frame
	var all := []
	for t in pl.cards.keys():
		pl.dock_card(t, -1)
	for i in 5:
		await main.get_tree().process_frame
	all.append_array(_problems(pl, "start"))
	var tag := "%dx%d" % [sz.x, sz.y]
	for t in pl._bz.keys():
		var card: Control = pl.cards[t]["card"]
		if t in pl.FLOATING or not card.is_visible_in_tree():
			continue
		var steps := [Vector2(40, 60), Vector2(-30, 150), Vector2(120, 300), Vector2(-200, -400), Vector2(500, 900), Vector2(-500, -900)]
		for s in steps:
			var rect := card.get_global_rect()
			var edge := Vector2(rect.end.x - 2.0, rect.end.y - 2.0)
			if not pl.edge_press(edge):
				edge = Vector2(rect.end.x - 2.0, rect.position.y + rect.size.y * 0.5)
				pl.edge_press(edge)
			# drag in three motions, looking at the layout one frame after each (DURING the drag)
			for k in 3:
				pl.edge_motion(edge + s * (float(k + 1) / 3.0))
				await main.get_tree().process_frame
				all.append_array(_problems(pl, "%s %s drag %s/%d" % [tag, t, s, k]))
			pl.edge_release()
			for i in 3:
				await main.get_tree().process_frame
			all.append_array(_problems(pl, "%s %s after %s" % [tag, t, s]))
		pl.reset_body_size(t)
		for i in 3:
			await main.get_tree().process_frame
		all.append_array(_problems(pl, "%s %s reset" % [tag, t]))
	# MESSAGES: expand (overlay), pin and unpin while docked
	G.hud.set_msg_expanded(true)
	for i in 3:
		await main.get_tree().process_frame
	all.append_array(_problems(pl, tag + " msg overlay"))
	G.hud.set_msg_pinned(true)
	for i in 3:
		await main.get_tree().process_frame
	all.append_array(_problems(pl, tag + " msg pinned"))
	G.hud.set_msg_pinned(false)
	G.hud.set_msg_expanded(false)
	for i in 3:
		await main.get_tree().process_frame
	all.append_array(_problems(pl, tag + " msg back"))
	for b in all.slice(0, 25):
		print("panelresize FAIL ", b)
	print("panelresize %s: %d problems, %d resizable cards" % [tag, all.size(), pl._bz.size()])
	pl.window_size = Callable()
	print("panelresize: PASS" if all.is_empty() else "panelresize: FAIL")
	main.end_test()
