# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=layouts (#126): named panel layouts switch, clamp inside the window at two sizes, survive bad files.
extends RefCounted


static func run(main: Node) -> void:
	var pl = G.hud.panel_layout
	var PL = preload("res://scripts/panel_layout.gd")
	var ok := true
	var res := {}
	# 0. #129 step 4: the shipped Default docks STRUCTURES, SELECTED, UNITS in the column in that order
	pl.choose_layout("Default")
	var order := []
	for ch in G.hud.side_cards.get_children():
		for t in pl.cards:
			if pl.cards[t]["card"] == ch:
				order.append(t)
	print("layouts: column order ", order)
	var iS: int = order.find("STRUCTURES")
	res["default_order"] = iS >= 0 and order.find("SELECTED") == iS + 1 and order.find("UNITS") == iS + 2
	# 1. corrupt / out-of-range text falls back to a clean dictionary
	res["corrupt"] = PL.parse("{not json").is_empty() and PL.parse("[1,2]").is_empty()
	var clamped: Dictionary = PL.parse('{"STRUCTURES":[9,-9],"bad":"x","one":[1]}')
	res["clamp_values"] = clamped.size() == 1 and clamped["STRUCTURES"] == [2.0, -1.0]
	# 2. the shipped default file exists and parses
	res["default_file"] = FileAccess.file_exists("res://data/layouts/default.json")
	# 3. switching: a custom layout is placed inside the window at two sizes
	for sz in [Vector2(1280, 720), Vector2(2560, 1440)]:
		pl.window_size = func(): return sz
		pl.choose_layout("Default")
		pl.saved = {"STRUCTURES": [0.95, 0.95], "UNITS": [-1.0, 0.5]}   # edge cases: far corner, off the left
		pl._apply_all()
		var inside := true
		for t in ["STRUCTURES", "UNITS"]:
			var c: Control = pl.cards[t]["card"]
			var r := Rect2(c.position, c.size)
			if not pl.is_free(t) or r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > sz.x + 1.0 or r.end.y > sz.y + 1.0:
				inside = false
		res["inside_%d" % int(sz.x)] = inside
	# 4. Classic and Default put the cards back home and drop the custom values
	pl.choose_layout("Classic")
	res["classic_home"] = pl.active == "Classic" and not pl.is_free("STRUCTURES") and pl.saved.is_empty()
	pl.move_card("STRUCTURES", Vector2(200, 200))
	pl.choose_layout("Default")
	res["default_home"] = pl.active == "Default" and not pl.is_free("STRUCTURES")
	# 5. export writes the current layout as JSON
	pl.export_path = "user://test_layout_export.json"
	pl.saved = {"UNITS": [0.25, 0.5]}
	var dest: String = pl.export_layout()
	var back: Dictionary = PL.parse(FileAccess.get_file_as_string(dest))
	res["export"] = back.has("UNITS") and back["UNITS"] == [0.25, 0.5]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dest))
	pl.window_size = Callable()
	pl.choose_layout("Default")
	for k in res:
		if not res[k]:
			ok = false
	print("layouts: ", res)
	print("layouts: PASS" if ok else "layouts: FAIL")
	main.get_tree().quit()
