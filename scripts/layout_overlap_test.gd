# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=nooverlap (#132 follow-up): in the shipped Default layout no two visible cards overlap at
# 1280x720, 1600x900 and 2560x1440, and in a real Classic game at 1280x720/1600x900 (docked cards are checked against floating cards, the column and the top bar).
extends RefCounted


static func _visible_rects(pl, hud) -> Dictionary:
	var out := {}
	for t in pl.cards:
		var c: Control = pl.cards[t]["card"]
		if c.is_visible_in_tree() and c.size.x > 1.0 and c.size.y > 1.0:
			out[t] = c.get_global_rect()
	# the objective banner / alerts are not cards but must not cover them either
	for n in ["obj_banner", "banner_lbl"]:
		var b = hud.get(n)
		if b is Control and b.is_visible_in_tree():
			out[n] = (b as Control).get_global_rect()
	return out


## Parent run: one child process per window size (a second runtime resize leaves stale card positions in headless).
static func run(main: Node) -> void:
	if OS.get_environment("NOOVERLAP_SIZE") == "":
		var all_ok := true
		# "c" suffix = a real Classic game (new_layout switched off for that process), column must stay narrow.
		for size_text in ["1280x720", "1600x900", "2560x1440", "1280x720c", "1600x900c"]:
			var out := []
			var classic: bool = size_text.ends_with("c")
			OS.execute("env", ["NOOVERLAP_SIZE=" + size_text.trim_suffix("c"), "SHARDFALL_FEATURES_OFF=" + ("new_layout" if classic else ""),
				"SHARDFALL_TEST=nooverlap", "SHARDFALL_SEED=7",
				OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://")], out, true)
			var text: String = out[0] if out.size() > 0 else ""
			for line in text.split("\n"):
				if line.begins_with("nooverlap FAIL"):
					print(line)
			var good := text.contains("nooverlap: PASS")
			print("nooverlap ", size_text, ": ", "ok" if good else "FAILED")
			all_ok = all_ok and good
		print("nooverlap: PASS" if all_ok else "nooverlap: FAIL")
		main.get_tree().quit()
		return
	await _measure(main)


static func _measure(main: Node) -> void:
	var pl = G.hud.panel_layout
	var ok := true
	# Godot's runtime window resizes leave stale card positions in headless runs, so the three sizes are three
	# processes (tools/check.sh passes --resolution); here we only measure the size this process started with.
	var want := OS.get_environment("NOOVERLAP_SIZE").split("x")   # e.g. 1280x720
	for sz in [Vector2i(int(want[0]), int(want[1]))]:
		main.get_window().size = sz
		pl.window_size = func(): return Vector2(sz)
		if OS.get_environment("NOOVERLAP_LAYOUT") != "":   # default: no call, so the game's own start-up layout is what we measure
			pl.choose_layout(OS.get_environment("NOOVERLAP_LAYOUT"))
		for i in 20:   # the window resize and the column refit settle over a few frames
			await main.get_tree().process_frame
		var vp: Vector2 = main.get_viewport().get_visible_rect().size
		var side: Control = G.hud.panel_layout.dock_target.get_parent().get_parent()
		print("nooverlap viewport ", vp, " wanted ", sz, " side ", side.get_global_rect(), " win ", main.get_window().size)
		var rects := _visible_rects(pl, G.hud)
		var keys := rects.keys()
		var col: Control = pl.dock_target.get_parent().get_parent()
		var cs: ScrollContainer = pl.dock_target.get_parent()
		print("nooverlap scroll_h ", cs.scroll_horizontal, " vb pos ", pl.dock_target.position, " vb size ", pl.dock_target.size)
		var bad := []
		if not G.Features.on("new_layout") and side.get_global_rect().size.x > 0.3 * sz.x + 40.0:
			bad.append("classic column too wide: %s" % side.get_global_rect())
		var win := Rect2(Vector2.ZERO, Vector2(sz)).grow(1.0)
		for i in keys.size():
			if not win.encloses(rects[keys[i]]) and not pl.is_docked(keys[i]):
				bad.append("%s outside window %s" % [keys[i], rects[keys[i]]])
			if pl.is_docked(keys[i]) and (rects[keys[i]].position.x < col.get_global_rect().position.x - 1.0 or rects[keys[i]].end.x > col.get_global_rect().end.x + 1.0):
				bad.append("%s not inside the column %s" % [keys[i], col.get_global_rect()])
			for j in range(i + 1, keys.size()):
				var inter: Rect2 = rects[keys[i]].intersection(rects[keys[j]])
				if inter.size.x > 2.0 and inter.size.y > 2.0:
					bad.append("%s x %s %s" % [keys[i], keys[j], inter])
		print("nooverlap %dx%d: cards=%s" % [sz.x, sz.y, rects])
		for b in bad:
			print("nooverlap FAIL %dx%d: %s" % [sz.x, sz.y, b])
		if not bad.is_empty():
			ok = false
	pl.window_size = Callable()
	print("nooverlap: PASS" if ok else "nooverlap: FAIL")
	main.get_tree().quit()
