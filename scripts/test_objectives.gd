# Shardfall - GPL-3.0-or-later
## Job change #203: the in-game TEST checklist for the person play-testing a build. Logic only (no UI): the UI is test_card.gd.
## data/test_objectives.json lists the things to try. Tim's answers live in user://test_objectives.json and are appended
## to reports/test-results.md, which the job reads at the start of every session (broken = a FIX item).
## A passed objective leaves the list for good. Bump an entry's "rev" in the JSON after a fix to put it back to open.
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
		else:
			e["status"] = "open"
			e["note"] = ""
		out.append(e)
	return out


## What the card lists: open and broken ones (done ones are gone).
static func listed() -> Array:
	return all().filter(func(e): return e["status"] != "done")


## The number in the "N to test" badge: only the open ones (a broken one waits for a fix).
static func open_count() -> int:
	return all().filter(func(e): return e["status"] == "open").size()


## Problems in the data file (empty = fine). Used by the test.
static func validate() -> Array:
	var problems: Array = []
	var seen := {}
	for e in all():
		var id: String = e["id"]
		if seen.has(id):
			problems.append("duplicate id " + id)
		seen[id] = true
		for key in ["title", "how", "expect", "from"]:
			if str(e.get(key, "")) == "":
				problems.append("%s has no %s" % [id, key])
	return problems


## Records Tim's answer: result "done" (passed) or "broken" (with a note). Returns false for an unknown id or result.
static func mark(id: String, result: String, note := "") -> bool:
	if result != "done" and result != "broken":
		return false
	var entry := {}
	for e in all():
		if e["id"] == id:
			entry = e
	if entry.is_empty():
		return false
	var saved := _load_progress()
	saved[id] = {"status": result, "note": note, "rev": int(entry.get("rev", 1)), "date": _today()}
	_save_progress(saved)
	_append_result(entry, result, note)
	return true


## The queue line the job adds for a broken objective (one place, used by the test and tools/broken_to_queue.py).
static func fix_request(e: Dictionary) -> String:
	return "- [ ] FIX test objective %s \"%s\" (from %s) is BROKEN. Tim's note: %s. When fixed, bump \"rev\" of this entry in data/test_objectives.json so it is open again." % [
		e["id"], e["title"], e["from"], e.get("note", "") if str(e.get("note", "")) != "" else "(none)"]


static func _today() -> String:
	return Time.get_date_string_from_system()


static func _results_file() -> String:
	return results_path if results_path != "" else ProjectSettings.globalize_path("res://reports/test-results.md")


static func _append_result(e: Dictionary, result: String, note: String) -> void:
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
	f.store_string("%s | %s | %s | %s | %s\n" % [_today(), e["id"], "PASS" if result == "done" else "BROKEN", e["from"], note.replace("\n", " ").replace("|", "/")])


static func _load_progress() -> Dictionary:
	if not FileAccess.file_exists(progress_path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(progress_path))
	return parsed if parsed is Dictionary else {}


static func _save_progress(d: Dictionary) -> void:
	var f := FileAccess.open(progress_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
