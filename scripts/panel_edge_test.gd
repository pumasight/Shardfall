# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=paneledge (#128): the right/bottom 6 px of every resizable card and the top bar's right edge
# resize it by a synthesised drag; grips are at least 16 px; a press in the middle does nothing.
extends RefCounted


static func run(main: Node) -> void:
	var pl = G.hud.panel_layout
	pl.unretire()
	pl.window_size = func(): return Vector2(1600, 900)
	main.get_window().size = Vector2i(1600, 900)   # headless windows start at 64x64, which makes cards overlap
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var r := {}
	var n := 0
	for t in pl._bz.keys():
		var z: Dictionary = pl._bz[t]
		var grip: Control = z["grip"]
		r["grip16_" + t] = grip.custom_minimum_size.x >= 16.0 and grip.custom_minimum_size.y >= 16.0
		var c: Control = pl._edges[t]["ctrl"]
		if not c.is_visible_in_tree():
			continue
		n += 1
		var rect := c.get_global_rect()
		var before: Vector2 = pl.body_size_of(t)
		var mid := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.5)
		r["mid_" + t] = not pl.edge_press(mid)   # centre is not an edge
		var edge := Vector2(rect.end.x - 2.0, rect.position.y + rect.size.y * 0.5)
		var ok: bool = pl.edge_press(edge)
		pl.edge_motion(edge + Vector2(60, 0))
		var after_x: Vector2 = pl.body_size_of(t)
		pl.edge_release()
		r["right_" + t] = ok and after_x.x > before.x + 20.0
		if z["use_h"]:
			var b := Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y - 2.0)
			var ok2: bool = pl.edge_press(b)
			var s0: Vector2 = pl.body_size_of(t)
			pl.edge_motion(b + Vector2(0, 50))
			var s1: Vector2 = pl.body_size_of(t)
			pl.edge_release()
			r["bottom_" + t] = ok2 and s1.y > s0.y + 20.0
		pl.reset_body_size(t)
		await main.get_tree().process_frame
	r["cards_found"] = n >= 2
	pl.window_size = Callable()
	var ok := true
	for k in r:
		if not r[k]:
			ok = false
			print("paneledge FAIL ", k)
	print("paneledge: ", r)
	print("paneledge: PASS" if ok else "paneledge: FAIL")
	main.end_test()
