# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=report. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #176 SHARDFALL_TEST=report: finishing a report writes every file into a scratch folder; the key and the
## menu entry exist; the note is stored; the replay file loads as JSON.
func tick(_delta: float) -> void:
	if main.report != null:
		return   # the dispatcher runs again while this one waits for the picture
	var Rep = preload("res://scripts/report.gd")
	var scratch := OS.get_environment("TMPDIR") if OS.get_environment("TMPDIR") != "" else "/tmp"
	Rep.dir_override = scratch.path_join("shardfall-report-test-%d" % OS.get_process_id())
	var u = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	main.selected = [u]
	G.hud.message("Tip: report test line")
	if main.report == null:
		main.report = preload("res://scripts/report.gd").new()
		main.add_child(main.report)
	await main.report.start(main)   # windowed: waits one frame for the picture
	var folder: String = main.report.finish("tanks went the wrong way")
	var names := ["replay.json", "messages.txt", "summary.txt", "note.txt", "features.json"]
	var have := {}
	for n in names:
		have[n] = folder != "" and FileAccess.file_exists(folder.path_join(n))
	var note_ok: bool = folder != "" and FileAccess.get_file_as_string(folder.path_join("note.txt")) == "tanks went the wrong way"
	var msg_ok: bool = folder != "" and FileAccess.get_file_as_string(folder.path_join("messages.txt")).contains("report test line")
	var sum: String = FileAccess.get_file_as_string(folder.path_join("summary.txt")) if folder != "" else ""
	var sum_ok: bool = sum.contains("version:") and sum.contains("camera:") and sum.contains("trooper")
	var rp = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("replay.json"))) if folder != "" else null
	var rep_ok: bool = typeof(rp) == TYPE_DICTIONARY and rp.has("cmds")
	var km := preload("res://scripts/keymap.gd")
	var key_ok: bool = km._row("report")[1] == KEY_END
	var menu_ok := false
	for it in preload("res://scripts/pause_menu.gd").ITEMS:
		if it[0] == "report":
			menu_ok = true
	if DisplayServer.get_name() != "headless":
		have["screenshot.png"] = folder != "" and FileAccess.file_exists(folder.path_join("screenshot.png"))
	var all_files: bool = have.values().all(func(x): return x)
	var ok: bool = all_files and note_ok and msg_ok and sum_ok and rep_ok and key_ok and menu_ok
	print("REPORT %s files=%s note=%s messages=%s summary=%s replay=%s key=%s menu=%s folder=%s" % ["PASS" if ok else "FAIL", str(have), note_ok, msg_ok, sum_ok, rep_ok, key_ok, menu_ok, folder])
	if folder != "":
		for n in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(n))
		DirAccess.remove_absolute(folder)
	main.get_tree().quit()
