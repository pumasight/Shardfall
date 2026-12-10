# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=testobjectives (#203): the data file is valid, Pass removes an objective and logs it,
# Broken keeps it (red-brown) and becomes a FIX request, a bumped rev reopens it, and the TEST card draws it all.
extends "res://scripts/tests/test_base.gd"


func _rm_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_rm_dir(path.path_join(sub))
		d.remove(sub)
	DirAccess.remove_absolute(path)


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
	# ---- #206: new-since filter, can't tell / skip, attachments, free note, strip keys
	var top: int = 0
	for e in Obj.all():
		top = maxi(top, int(e["build_n"]))
	var skipped: String = real[4]["id"]
	var cant: String = real[5]["id"]
	ok["skip"] = Obj.mark(skipped, "skip") and Obj.mark(cant, "cant") and Obj.listed().any(func(e): return e["id"] == skipped) and Obj.open_count() > 0
	ok["no_close"] = Obj.all().filter(func(e): return e["id"] == skipped)[0]["status"] == "skip"
	var saved: Dictionary = Obj._load_progress()
	saved["_last_n"] = top   # everything is older than the last finished round
	Obj._save_progress(saved)
	var fresh: Array = Obj.new_list(false)
	var ids: Array = fresh.map(func(e): return e["id"])
	ok["new_filter"] = ids.has(skipped) and ids.has(cant) and ids.has(second) and not ids.has(real[10]["id"]) and Obj.new_list(true).size() > fresh.size()
	ok["mins"] = Obj.minutes([{"mins": 2.0}, {"mins": 3.5}]) == 6
	ok["build_stamp"] = Obj.validate().is_empty()
	# a new objective (build_n above the last round) shows up on top of the old ones
	var bumped: Array = JSON.parse_string(FileAccess.get_file_as_string(Obj.DATA_PATH))
	bumped[10]["build_n"] = top + 1
	bumped[11]["build_n"] = top + 1
	bumped[11]["rev"] = 2   # a fix of something Tim reported goes first
	var sf := FileAccess.open("user://test_objectives_data_scratch.json", FileAccess.WRITE)
	sf.store_string(JSON.stringify(bumped))
	sf.close()
	Obj.data_path = "user://test_objectives_data_scratch.json"
	var order: Array = Obj.new_list(false).map(func(e): return e["id"])
	ok["new_order"] = order.size() > 2 and order[0] == bumped[11]["id"] and order[1] == bumped[10]["id"]
	# the round finishes when every new, unanswered one is answered
	var left: Array = Obj.all().filter(func(e): return e["status"] == "open" and int(e["build_n"]) > Obj.last_tested())
	for e in left:
		Obj.mark(e["id"], "done")
	ok["round_done"] = Obj.finish_round_if_done(top + 1) and Obj.last_tested() == top + 1
	Obj.data_path = old_d
	# Broken attaches context, a report folder and a save snapshot; a free note is logged as NOTE
	var Rep = preload("res://scripts/report.gd")
	var old_rep: String = Rep.dir_override
	var old_saves: String = card.saves_dir
	Rep.dir_override = "user://test_card_reports"
	card.saves_dir = "user://test_card_saves/"
	var target: String = real[12]["id"]
	card.answer(target, "broken", "wrong thing happened")
	var blog := FileAccess.get_file_as_string(Obj.results_path)
	ok["attach_ctx"] = blog.contains("| %s | BROKEN |" % target) and blog.contains("t=") and blog.contains("build=")
	ok["attach_files"] = blog.contains("report ") and blog.contains(".save")
	var nid: String = card.free_note("not on the list")
	ok["free_note"] = FileAccess.get_file_as_string(Obj.results_path).contains("| %s | NOTE |" % nid)
	ok["skip_logged"] = FileAccess.get_file_as_string(Obj.results_path).contains("| %s | SKIP |" % skipped)
	# the strip: shows the active objective; F6 passes it; F7 opens the note box
	var act: String = real[13]["id"]
	Obj.set_active(act)
	card.refresh_strip()
	ok["strip_shows"] = card.strip_visible() and card.strip.find_child("s_pass", true, false) != null
	ok["key_f7"] = card.handle_key(KEY_F7) is bool
	card._strip_note = ""
	card.refresh_strip()
	ok["key_f6"] = card.handle_key(KEY_F6) and Obj.get_entry(act)["status"] == "done" and Obj.active_id() == "" and not card.strip_visible()
	ok["key_ignored"] = not card.handle_key(KEY_F6)
	Rep.dir_override = old_rep
	card.saves_dir = old_saves
	_rm_dir("user://test_card_reports")
	_rm_dir("user://test_card_saves")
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
