# Shardfall - GPL-3.0-or-later
extends RefCounted
## Playtest Lab logic (#124): ratings store, "what changed since rated" order, scene setup, PROVING.md export.
## No UI here (lab_panel.gd draws it). Ratings: "good", "needs", "broken". An idea is just a note.
## Ratings are saved with the scene's rev and the date; if the scene's rev changes later, the old rating shows
## as "older build" and the scene comes back to the front of the Quick check.

const Scenes = preload("res://scripts/lab_scenes.gd")
const QUICK_MAX := 12
const RATINGS := ["good", "needs", "broken"]

var dir := "user://"
var export_path := OS.get_environment("SHARDFALL_PROVING_OUT")   # file to write; empty = reports/PROVING.md in the project
var results := {}            # id -> {"rating", "note", "rev", "date"}
var spawn := Callable()      # (kind, team, Vector3) -> node
var spawn_building := Callable()  # (kind, team, Vector2i) -> node
var spawned: Array = []      # nodes made by the current scene (cleared on the next set up)


func validate() -> Array:
	var problems: Array = []
	var seen := {}
	for s in Scenes.all():
		var id: String = s.get("id", "")
		if id == "" or seen.has(id):
			problems.append("bad or duplicate id '%s'" % id)
		seen[id] = true
		for key in ["title", "look", "rev", "group", "setup"]:
			if not s.has(key) or str(s[key]) == "":
				problems.append("%s has no %s" % [id, key])
		for u in s.get("setup", {}).get("units", []):
			if not G.UNITS.has(u[0]):
				problems.append("%s: unknown unit %s" % [id, u[0]])
		for b in s.get("setup", {}).get("buildings", []):
			if not G.BUILDINGS.has(b[0]):
				problems.append("%s: unknown building %s" % [id, b[0]])
	return problems


## "new" (never rated), "changed" (rated on an older rev), or the rating name.
func state_of(scene: Dictionary) -> String:
	var r: Dictionary = results.get(scene.id, {})
	if r.is_empty():
		return "new"
	if r.get("rev", "") != scene.rev:
		return "changed"
	return r.get("rating", "new")


## Quick check: changed first, then never rated, at most QUICK_MAX; scenes rated good on this rev are skipped.
func quick_list() -> Array:
	var changed: Array = []
	var fresh: Array = []
	for s in Scenes.SCENES:
		var st := state_of(s)
		if st == "changed":
			changed.append(s)
		elif st == "new":
			fresh.append(s)
	for s in Scenes.all().slice(Scenes.SCENES.size()):   # generated cards: only when their numbers changed
		if state_of(s) == "changed":
			changed.append(s)
	var out: Array = changed + fresh
	return out.slice(0, QUICK_MAX)


func rate(id: String, rating: String, note: String = "") -> void:
	var rev := ""
	for s in Scenes.all():
		if s.id == id:
			rev = s.rev
	results[id] = {"rating": rating, "note": note, "rev": rev, "date": Time.get_date_string_from_system()}


func save() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("proving.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(results, "\t"))


func load_results() -> void:
	results = {}
	var path := dir.path_join("proving.json")
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			results = parsed


func clear_scene() -> void:
	for n in spawned:
		if is_instance_valid(n):
			n.queue_free()
			if "is_building" in n and n.is_building:
				G.buildings.erase(n)
			else:
				G.units.erase(n)
	spawned = []


## Spawns the scene around `centre` (world x, z). Returns the nodes in setup order (units first).
func setup_scene(scene: Dictionary, centre: Vector3) -> Array:
	clear_scene()
	var made: Array = []
	var st: Dictionary = scene.setup
	for u in st.get("units", []):
		var n = spawn.call(u[0], u[1], centre + Vector3(u[2][0], 0.0, u[2][1]))
		made.append(n)
	for key in st.get("hurt", {}):
		var i := int(key)
		if i < made.size() and made[i] != null:
			made[i].hp = made[i].max_hp * float(st.hurt[key])
	for b in st.get("buildings", []):
		var c := G.cell_of(centre + Vector3(b[2][0], 0.0, b[2][1]))
		made.append(spawn_building.call(b[0], b[1], c))
	spawned = made.duplicate()
	return made


## Writes the PROVING.md table. Returns the path ("" on failure). `where` overrides the target file (tests).
func export_md(where: String = "") -> String:
	var path := where
	if path == "":
		path = export_path if export_path != "" else ProjectSettings.globalize_path("res://reports").path_join("PROVING.md")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var lines: Array = ["# PROVING (Playtest Lab ratings)", "", "Written %s. Rating keys in the lab: 1 good, 2 needs work, 3 broken." % Time.get_date_string_from_system(), "",
		"## TO-DO FROM TIM (worst first)"]
	var todo := 0
	for rating in ["broken", "needs"]:
		for s in Scenes.all():
			var r: Dictionary = results.get(s.id, {})
			if r.get("rating", "") == rating:
				todo += 1
				lines.append("- %s: %s (%s)%s" % [rating.to_upper(), s.title, s.id, (" - " + str(r.get("note", ""))) if str(r.get("note", "")) != "" else ""])
	for s in Scenes.all():
		var r: Dictionary = results.get(s.id, {})
		if r.get("note", "") != "" and r.get("rating", "") == "good":
			todo += 1
			lines.append("- IDEA: %s (%s) - %s" % [s.title, s.id, r.note])
	if todo == 0:
		lines.append("- nothing")
	lines += ["", "## All scenes", "", "| scene | rating | note | date |", "|---|---|---|---|"]
	for s in Scenes.all():
		if s.get("card", false) and state_of(s) == "new":
			continue   # unrated cards stay out of the table (the Full list shows them)
		var st := state_of(s)
		var r: Dictionary = results.get(s.id, {})
		var label: String = "not tried" if st == "new" else ("older build (%s)" % r.get("rating", "")) if st == "changed" else st
		lines.append("| %s | %s | %s | %s |" % [s.title, label, str(r.get("note", "")).replace("|", "/"), r.get("date", "")])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string("\n".join(lines) + "\n")
	return path
