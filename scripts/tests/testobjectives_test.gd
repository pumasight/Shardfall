# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=testobjectives (#203): the data file is valid, Pass removes an objective and logs it,
# Broken keeps it (red-brown) and becomes a FIX request, a bumped rev reopens it, and the TEST card draws it all.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var Obj = preload("res://scripts/test_objectives.gd")
	var old_p: String = Obj.progress_path
	var old_r: String = Obj.results_path
	var old_d: String = Obj.data_path
	Obj.progress_path = "user://test_objectives_scratch.json"
	Obj.results_path = "user://test-results-scratch.md"
	DirAccess.remove_absolute(Obj.progress_path)
	DirAccess.remove_absolute(Obj.results_path)
	var ok := {}
	var real: Array = Obj.all()
	ok["data"] = real.size() >= 20 and Obj.validate().is_empty()
	var n0: int = Obj.open_count()
	# Pass one: gone from the list, logged
	var first: String = real[0]["id"]
	ok["pass"] = Obj.mark(first, "done", "") and Obj.open_count() == n0 - 1 and Obj.listed().size() == real.size() - 1
	var log := FileAccess.get_file_as_string(Obj.results_path)
	ok["logged"] = log.contains("| %s | PASS |" % first)
	# Broken: stays listed, note kept, logged, becomes a FIX line
	var second: String = real[1]["id"]
	ok["broken"] = Obj.mark(second, "broken", "tanks wander | off")
	var b: Dictionary = {}
	for e in Obj.listed():
		if e["id"] == second:
			b = e
	ok["broken_listed"] = b.get("status", "") == "broken" and b.get("note", "") == "tanks wander | off"
	ok["broken_logged"] = FileAccess.get_file_as_string(Obj.results_path).contains("| %s | BROKEN |" % second)
	ok["fix"] = Obj.fix_request(b).begins_with("- [ ] FIX") and Obj.fix_request(b).contains("tanks wander")
	ok["bad"] = not Obj.mark("no-such-id", "done") and not Obj.mark(first, "maybe")
	# a fix bumps rev in the data file: the answer no longer counts and the objective is open again
	var parsed: Array = JSON.parse_string(FileAccess.get_file_as_string(Obj.DATA_PATH))
	parsed[1]["rev"] = 2
	var scratch := FileAccess.open("user://test_objectives_data_scratch.json", FileAccess.WRITE)
	scratch.store_string(JSON.stringify(parsed))
	scratch.close()
	Obj.data_path = "user://test_objectives_data_scratch.json"
	var reopened: String = ""
	for e in Obj.all():
		if e["id"] == second:
			reopened = e["status"]
	ok["rev_reopens"] = reopened == "open"
	Obj.data_path = old_d
	# the card: lists the objectives, answers through its buttons
	var card = preload("res://scripts/test_card.gd").new()
	main.add_child(card)
	card.main = main
	card.toggle()
	ok["card_open"] = card.is_open() and card.panel.find_child("row_" + second, true, false) != null and card.panel.find_child("row_" + first, true, false) == null
	var third: String = real[2]["id"]
	card.panel.find_child("row_" + third, true, false).find_child("pass", true, false).pressed.emit()
	ok["card_pass"] = card.panel.find_child("row_" + third, true, false) == null and Obj.open_count() == n0 - 3
	card.panel.find_child("row_" + real[3]["id"], true, false).find_child("broken", true, false).pressed.emit()
	ok["card_note"] = card.panel.find_child("note", true, false) != null
	card.answer(real[3]["id"], "broken", "x")
	ok["card_broken"] = Obj.listed().any(func(e): return e["id"] == real[3]["id"] and e["status"] == "broken")
	card.hide_card()
	ok["card_closed"] = not card.is_open()
	card.queue_free()
	Obj.progress_path = old_p
	Obj.results_path = old_r
	DirAccess.remove_absolute("user://test_objectives_scratch.json")
	DirAccess.remove_absolute("user://test-results-scratch.md")
	DirAccess.remove_absolute("user://test_objectives_data_scratch.json")
	var all_ok := true
	for k in ok:
		if not ok[k]:
			all_ok = false
			print("testobjectives: %s FAILED" % k)
	print("testobjectives: PASS" if all_ok else "testobjectives: FAIL")
	main.end_test()
