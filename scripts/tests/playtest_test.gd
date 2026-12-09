# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=playtest. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Playtest = preload("res://scripts/playtest.gd")       # Job change #79: playtest checklist table + export

## SHARDFALL_TEST=playtest (job change #79): the checklist table is valid, a result survives a save/load round trip
## (in a test folder), and the export file lists a broken item with its note.
func tick(_delta: float) -> void:
	var p = Playtest.new()
	p.dir = "user://playtest_test"
	p.results = {}
	var problems: Array = p.validate()
	var table_ok: bool = problems.is_empty() and Playtest.ITEMS.size() > 0 and Playtest.ITEMS.size() <= 60
	p.mark_tried("idle74")
	p.set_result("truce73", "broken", "frame stays red in truce")
	p.save_results()
	var q = Playtest.new()
	q.dir = "user://playtest_test"
	q.load_results()
	var trip_ok: bool = q.results.get("truce73", {}).get("result", "") == "broken" and q.results.get("idle74", {}).get("tried", false)
	var path: String = p.export_md("user://playtest_test")
	var text: String = FileAccess.get_file_as_string(path) if path != "" else ""
	var export_ok: bool = text.contains("truce73") and text.contains("frame stays red in truce") and text.contains("## Untested")
	var ok: bool = table_ok and trip_ok and export_ok
	# The F10 panel must build and close without errors (it only runs when the test has a HUD).
	var panel_ok := true
	if main.hud != null:
		main.hud.toggle_playtest_panel(p)
		panel_ok = main.hud.playtest_panel != null
		# Keys: Down moves the focus to item 2, key 2 marks it broken, Up goes back; key 1 marks item 1 works.
		main.hud.playtest_key(p, KEY_DOWN)
		main.hud.playtest_key(p, KEY_2)
		var keys_ok: bool = p.results.get(Playtest.ITEMS[1].id, {}).get("result", "") == "broken" and main.hud.playtest_focus == 1
		main.hud.playtest_key(p, KEY_UP)
		main.hud.playtest_key(p, KEY_1)
		keys_ok = keys_ok and p.results.get(Playtest.ITEMS[0].id, {}).get("result", "") == "works" and main.hud.playtest_focus == 0
		panel_ok = panel_ok and keys_ok
		main.hud.toggle_playtest_panel(p)
		panel_ok = panel_ok and main.hud.playtest_panel == null
	ok = ok and panel_ok
	print("PLAYTEST79 %s panel=%s items=%d table=%s roundtrip=%s export=%s %s" % ["PASS" if ok else "FAIL", panel_ok, Playtest.ITEMS.size(), table_ok, trip_ok, export_ok, "; ".join(problems)])
	main.get_tree().quit(0 if ok else 1)
