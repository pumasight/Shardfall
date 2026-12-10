# Shardfall - GPL-3.0-or-later
## Job change #203: the in-game TEST checklist for the person play-testing a build. Logic only (no UI): the UI is test_card.gd.
## data/test_objectives.json lists the things to try. Tim's answers live in user://test_objectives.json and are appended
## to reports/test-results.md, which the job reads at the start of every session (broken = a FIX item).
## A passed objective leaves the list for good. Bump an entry's "rev" in the JSON after a fix to put it back to open.
## #206: each entry also has "build_n" (git commit count when it was added or last bumped; tools/stamp_objectives.py
## fills it), "mins" (minutes to test, default 3) and optional "seed". The card opens on the ones NEW since the build
## Tim last finished testing (user://test_objectives.json, key "_last_n"). Answers: done, broken, cant (can't tell),
## skip (later). cant and skip keep the item on the list. Free notes (F8) go to the results file as NOTE lines.
extends RefCounted

const DATA_PATH := "res://data/test_objectives.json"
static var progress_path := "user://test_objectives.json"   # tests point these at scratch files
static var results_path := ""                                # "" = the project's reports/test-results.md
static var data_path := DATA_PATH


## Every objective, with the saved answer merged in: status open | done | broken, and the note.
static func all() -> Array:
	var out: Array = []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
	if not (parsed is Array):
		return out
	var saved := _load_progress()
	for o in parsed:
		if not (o is Dictionary) or str(o.get("id", "")) == "":
			continue
		var e: Dictionary = o.duplicate()
		var s: Dictionary = saved.get(e["id"], {})
		# an answer only counts for the revision it was given on: a fix bumps "rev" and the entry is open again
		if not s.is_empty() and int(s.get("rev", 1)) == int(e.get("rev", 1)):
			e["status"] = s.get("status", "open")
			e["note"] = s.get("note", "")
			e["attach"] = s.get("attach", "")
		else:
			e["status"] = "open"
			e["note"] = ""
			e["attach"] = ""
		e["build_n"] = int(e.get("build_n", 0))
		e["mins"] = float(e.get("mins", 3))
		out.append(e)
	return out


## What the card lists: open and broken ones (done ones are gone).
static func listed() -> Array:
	return all().filter(func(e): return e["status"] != "done")


## The number in the "N to test" badge: the ones still to answer (a broken one waits for a fix).
static func open_count() -> int:
	return all().filter(func(e): return e["status"] in WAITING).size()


const WAITING := ["open", "cant", "skip"]


## The build number the card compares with: how many commits this game has ("" git = 0: then everything counts as new).
static func current_build() -> int:
	var o := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-list", "--count", "HEAD"], o) == 0 and o.size() > 0:
		return int(str(o[0]).strip_edges())
	return 0


## The objective being played right now (the corner strip shows it). Kept in the progress file because Start reloads the scene.
static func active_id() -> String:
	return str(_load_progress().get("_active", ""))


static func set_active(id: String) -> void:
	var saved := _load_progress()
	if id == "":
		saved.erase("_active")
	else:
		saved["_active"] = id
	_save_progress(saved)


static func get_entry(id: String) -> Dictionary:
	for e in all():
		if e["id"] == id:
			return e
	return {}


## "d55d955"-style label for the notes (the commit the running game is on; "unknown" when not a git checkout).
static func build_label() -> String:
	var o := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short", "HEAD"], o) == 0 and o.size() > 0:
		return str(o[0]).strip_edges()
	return "unknown"


static func last_tested() -> int:
	return int(_load_progress().get("_last_n", 0))


## NEW SINCE YOU LAST TESTED: still to answer and added or bumped after the last finished round. Skipped and
## can't-tell ones stay in (they were not answered). Order: fixes of things Tim reported (rev > 1), then new
## features (newest first), then the rest. `everything` = the whole listed set in the same order.
static func new_list(everything := false) -> Array:
	var last := last_tested()
	var out: Array = []
	for e in listed():
		var waiting: bool = e["status"] in WAITING
		if everything or e["status"] == "broken" or (waiting and (int(e["build_n"]) > last or e["status"] != "open")):
			out.append(e)
	out.sort_custom(func(a, b): return _rank(a) < _rank(b) or (_rank(a) == _rank(b) and int(a["build_n"]) > int(b["build_n"])))
	return out


static func _rank(e: Dictionary) -> int:
	var group := 0 if int(e.get("rev", 1)) > 1 else 1
	if e["status"] == "broken":
		group = 3
	elif e["status"] in ["cant", "skip"]:
		group = 2
	return group


## Minutes the given objectives should take, for the header.
static func minutes(list: Array) -> int:
	var m := 0.0
	for e in list:
		m += float(e["mins"])
	return int(ceil(m))


## True when everything new has been answered (done/broken): the round is finished and the build is remembered.
static func finish_round_if_done(build_n: int) -> bool:
	var last := last_tested()
	for e in all():
		if e["status"] == "open" and int(e["build_n"]) > last:
			return false
	var saved := _load_progress()
	saved["_last_n"] = build_n
	_save_progress(saved)
	return true


## Problems in the data file (empty = fine). Used by the test.
static func validate() -> Array:
	var problems: Array = []
	var seen := {}
	for e in all():
		var id: String = e["id"]
		if int(e["build_n"]) <= 0:
			problems.append(id + " has no build_n (run tools/stamp_objectives.py)")
		if seen.has(id):
			problems.append("duplicate id " + id)
		seen[id] = true
		for key in ["title", "how", "expect", "from"]:
			if str(e.get(key, "")) == "":
				problems.append("%s has no %s" % [id, key])
	return problems


## Records Tim's answer: "done" (passed), "broken" (with a note), "cant" or "skip". `attach` = where the job finds the
## screenshot/save of a Broken. Returns false for an unknown id or result.
static func mark(id: String, result: String, note := "", attach := "") -> bool:
	if not (result in ["done", "broken", "cant", "skip"]):
		return false
	var entry := {}
	for e in all():
		if e["id"] == id:
			entry = e
	if entry.is_empty():
		return false
	var saved := _load_progress()
	saved[id] = {"status": result, "note": note, "attach": attach, "rev": int(entry.get("rev", 1)), "date": _today()}
	_save_progress(saved)
	_append_result(entry, result, note, attach)
	return true


## A note about something not on the list (F8). Returns its id (free-<stamp>). The job triages it first thing.
static func add_free_note(note: String, attach := "") -> String:
	var id := "free-" + Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	_append_result({"id": id, "from": "free"}, "note", note, attach)
	return id


## The queue line the job adds for a broken objective (one place, used by the test and tools/broken_to_queue.py).
static func fix_request(e: Dictionary) -> String:
	return "- [ ] FIX test objective %s \"%s\" (from %s) is BROKEN. Tim's note: %s.%s When fixed, bump \"rev\" of this entry in data/test_objectives.json (and run tools/stamp_objectives.py) so it is open again." % [
		e["id"], e["title"], e["from"], e.get("note", "") if str(e.get("note", "")) != "" else "(none)",
		(" Attachments: " + str(e["attach"]) + ".") if str(e.get("attach", "")) != "" else ""]


static func _today() -> String:
	return Time.get_date_string_from_system()


static func _results_file() -> String:
	return results_path if results_path != "" else ProjectSettings.globalize_path("res://reports/test-results.md")


static func _append_result(e: Dictionary, result: String, note: String, attach := "") -> void:
	var path := _results_file()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var fresh := not FileAccess.file_exists(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if not fresh else FileAccess.WRITE)
	if f == null:
		return   # an exported game may not be allowed to write here; the answer is still kept in user://
	if fresh:
		f.store_string("# Test results\nOne line per answer, newest last: date | id | PASS or BROKEN | from | note. The job reads this file.\n\n")
	else:
		f.seek_end()
	var word: String = {"done": "PASS", "broken": "BROKEN", "cant": "CANTTELL", "skip": "SKIP", "note": "NOTE"}[result]
	f.store_string("%s | %s | %s | %s | %s | %s\n" % [_today(), e["id"], word, e["from"], note.replace("\n", " ").replace("|", "/"), attach.replace("|", "/")])


static func _load_progress() -> Dictionary:
	if not FileAccess.file_exists(progress_path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(progress_path))
	return parsed if parsed is Dictionary else {}


static func _save_progress(d: Dictionary) -> void:
	var f := FileAccess.open(progress_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
