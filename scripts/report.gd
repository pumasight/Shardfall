# Shardfall - GPL-3.0-or-later
## Job change #176: "Report a problem" (End key, or the Esc menu). Saves a folder with everything needed to see what
## went wrong: ~/Documents/Shardfall Reports/<date-time>/ (outside the game's data dir so it is easy to find).
## Nothing is sent anywhere. Display and files only: the simulation, saves and replays are never changed, and the
## game keeps running (no pause) while the note box is open. Files: replay.json (the whole game so far; the recorder
## keeps orders from the start, so it cannot cut a window), messages.txt, voice.log, godot.log, summary.txt (version,
## screen, camera, selection, map, money), features.json (F4 switches), screenshot.png, note.txt.
## tools/read-report.sh <folder> turns the folder into plain words.
extends Node

const ReplayRec = preload("res://scripts/replay.gd")

## Tests point this at a scratch folder. Empty = ~/Documents/Shardfall Reports.
static var dir_override := ""

var box: PanelContainer = null
var edit: LineEdit = null
var _pending := {}      # what was captured when the key was pressed (the note box may stay open a while)
var last_folder := ""


static func root() -> String:
	if dir_override != "":
		return dir_override
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs == "":
		docs = OS.get_environment("HOME").path_join("Documents")
	return docs.path_join("Shardfall Reports")


static func stamp() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d_%02d%02d%02d" % [d.year, d.month, d.day, d.hour, d.minute, d.second]


## The log of this run's messages, newest last, as plain text (from the on-screen log box).
static func messages_text() -> String:
	var out := PackedStringArray()
	var box_node = G.hud.log_box if G.hud != null else null
	if box_node != null:
		var n: int = box_node.get_child_count()
		for i in range(n - 1, -1, -1):   # the box holds the newest on top
			var c = box_node.get_child(i)
			if c is Label and not c.is_queued_for_deletion():
				out.append(c.text)
	return "\n".join(out) + "\n"


static func version_text() -> String:
	var root_dir := ProjectSettings.globalize_path("res://")
	var o := []
	var hash := "unknown"
	if OS.execute("git", ["-C", root_dir, "rev-parse", "--short", "HEAD"], o) == 0 and o.size() > 0:
		hash = str(o[0]).strip_edges()
	var gd := Engine.get_version_info()
	return "git %s, Godot %s" % [hash, str(gd.get("string", "?"))]


static func summary_text(main) -> String:
	var lines := PackedStringArray()
	lines.append("version: " + version_text())
	lines.append("saved: " + stamp())
	lines.append("screen: %s" % str(main.get_viewport().get_visible_rect().size))
	lines.append("camera: %s" % str(main.cam.position))
	lines.append("paused: %s  speed: %s  game time: %.1f s  sim frames: %d" % [G.paused, G.sim_speed, G.time, ReplayRec.frame])
	lines.append("level: %s  game over: %s" % [str(main.level.get("id", "skirmish")), G.game_over])
	lines.append("replay mode: %s  seed: %s" % [ReplayRec.mode, OS.get_environment("SHARDFALL_SEED")])
	lines.append("money: player %d, enemy %d" % [int(G.money[G.PLAYER]), int(G.money[G.ENEMY])])
	var counts := {}
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			var key := "%s %s" % ["player" if u.team == G.PLAYER else "enemy", u.kind]
			counts[key] = int(counts.get(key, 0)) + 1
	for b in G.buildings:
		if is_instance_valid(b) and b.alive:
			var key2 := "%s %s" % ["player" if b.team == G.PLAYER else "enemy", b.kind]
			counts[key2] = int(counts.get(key2, 0)) + 1
	var keys := counts.keys()
	keys.sort()
	lines.append("things alive:")
	for k in keys:
		lines.append("  %s x%d" % [k, counts[k]])
	lines.append("selected:")
	for u in main.selected:
		if is_instance_valid(u):
			lines.append("  %s hp %d/%d at (%.0f, %.0f) order %s" % [u.kind, int(u.hp), int(u.max_hp),
				u.position.x, u.position.z, str(u.get("order")) if u.get("order") != null else "-"])
	return "\n".join(lines) + "\n"


static func _copy(from: String, to: String) -> bool:
	if not FileAccess.file_exists(from):
		return false
	var f := FileAccess.open(from, FileAccess.READ)
	var data := f.get_as_text()
	f.close()
	var w := FileAccess.open(to, FileAccess.WRITE)
	if w == null:
		return false
	w.store_string(data)
	return true


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)


## Writes the folder. `img` may be null (no window / headless). Returns the folder path ("" on failure).
static func write(main, note: String, img: Image) -> String:
	var folder := root().path_join(stamp())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return ""
	ReplayRec.save_file(main, folder.path_join("replay.json"))
	_write(folder.path_join("messages.txt"), messages_text())
	_write(folder.path_join("summary.txt"), summary_text(main))
	_write(folder.path_join("note.txt"), note if note != "" else "(no note)")
	_copy("user://voice.log", folder.path_join("voice.log"))
	_copy(OS.get_user_data_dir().path_join("logs/godot.log"), folder.path_join("godot.log"))
	# No saved file yet (never changed an F4 switch) is a valid state: write the current one.
	_write(folder.path_join("features.json"), JSON.stringify(G.Features.load_state(), "\t"))
	if img != null and not img.is_empty():
		img.save_png(folder.path_join("screenshot.png"))
	return folder


## Key pressed: grab the picture and the game state now (no pause, no flash), then ask for the note.
func start(main) -> void:
	if box != null and box.visible:
		return
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		img = main.get_viewport().get_texture().get_image()
	_pending = {"main": main, "img": img}
	_build_box()
	box.visible = true
	edit.text = ""
	edit.grab_focus()


func _build_box() -> void:
	if box != null:
		return
	box = PanelContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.35
	box.anchor_bottom = 0.35
	box.offset_left = -240
	box.offset_right = 240
	var v := VBoxContainer.new()
	box.add_child(v)
	var l := Label.new()
	l.text = "Report a problem: what happened? (optional)  Enter = save, Esc = save without a note"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	edit = LineEdit.new()
	edit.placeholder_text = "e.g. my tanks all went to the base"
	edit.text_submitted.connect(func(t): finish(t))
	edit.gui_input.connect(func(ev):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			finish("")
			edit.accept_event())
	v.add_child(edit)
	G.hud.add_child(box)


func finish(note: String) -> String:
	if box != null:
		box.visible = false
	if _pending.is_empty():
		return ""
	var folder := write(_pending["main"], note, _pending["img"])
	_pending = {}
	last_folder = folder
	if G.hud != null:
		if folder == "":
			G.hud.message("Report failed: could not write the folder.", Color(1, 0.6, 0.5), "save_failed")
		else:
			G.hud.message("Report saved: %s" % folder, Color(0.7, 1.0, 0.7), "tip")
	return folder
