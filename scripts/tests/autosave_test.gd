# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=autosave. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=autosave (#151): default off writes nothing; "phase"/"timed" write only the auto slot; "Quit without saving"
## restores the saves as they were; Save and quit writes quick; Testing mode writes only to its own folder.
func tick(_delta: float) -> void:
	var SG = preload("res://scripts/savegame.gd")
	var ok := {}
	var base := "user://autosave_test/"
	var old_dir: String = SG.dir
	var old_tdir: String = SG.testing_dir
	var old_fdir: String = G.Features.dir
	var da := DirAccess.open("user://")
	for sub in ["n", "t", "f"]:
		var p: String = ProjectSettings.globalize_path(base + sub)
		if DirAccess.dir_exists_absolute(p):
			for fn in DirAccess.get_files_at(p):
				DirAccess.remove_absolute(p + "/" + fn)
	DirAccess.make_dir_recursive_absolute(base + "f")
	SG.dir = base + "n/"
	SG.testing_dir = base + "t/"
	G.Features.dir = base + "f/"
	G.time = 10.0
	var qpath: String = SG.dir + "quick.json"
	var apath: String = SG.dir + "auto.json"
	DirAccess.make_dir_recursive_absolute(SG.dir)
	var f := FileAccess.open(qpath, FileAccess.WRITE)
	f.store_string("PLAYER-QUICK")
	f.close()
	ok["default_off"] = G.Features.autosave() == "off" and not G.Features.testing()
	main._last_phase = 99
	main._autosave_check()
	ok["off_writes_nothing"] = not FileAccess.file_exists(apath) and FileAccess.get_file_as_string(qpath) == "PLAYER-QUICK"
	G.Features.set_autosave("phase")
	main._last_phase = 99
	main._autosave_check()
	ok["phase_writes_auto_only"] = FileAccess.file_exists(apath) and FileAccess.get_file_as_string(qpath) == "PLAYER-QUICK" and SG.exists("auto")
	ok["autosave_not_a_save"] = main._needs_quit_confirm() or G.time <= 1.0 or main._last_save_t < G.time
	main._undo_autosave()
	ok["quit_nosave_removes_auto"] = not FileAccess.file_exists(apath) and FileAccess.get_file_as_string(qpath) == "PLAYER-QUICK"
	# an older auto slot comes back
	var of := FileAccess.open(apath, FileAccess.WRITE)
	of.store_string("OLD-AUTO")
	of.close()
	main._last_phase = 99
	main._autosave_check()
	var wrote_new: bool = FileAccess.get_file_as_string(apath) != "OLD-AUTO"
	main._undo_autosave()
	ok["old_auto_restored"] = wrote_new and FileAccess.get_file_as_string(apath) == "OLD-AUTO"
	ok["quit_text_plain"] = main._quit_text().contains("writes nothing") and not main._quit_text().contains("testing folder")
	# timed mode
	DirAccess.remove_absolute(ProjectSettings.globalize_path(apath))
	G.Features.set_autosave("timed")
	main._auto_next_t = 100.0
	G.time = 50.0
	main._autosave_check()
	var early: bool = FileAccess.file_exists(apath)
	G.time = 101.0
	main._autosave_check()
	ok["timed_5min"] = not early and FileAccess.file_exists(apath) and main._auto_next_t > 300.0
	main._undo_autosave()
	# Save and quit
	G.Features.set_autosave("off")
	main._quicksave("quick")
	ok["save_and_quit_writes"] = SG.exists("quick") and main._last_save_t == G.time
	# Testing mode: own folder, normal folder untouched, corrupt file in one does not break the other
	var normal_before := FileAccess.get_file_as_string(qpath)
	G.Features.set_testing(true)
	main._quicksave("quick")
	G.Features.set_autosave("phase")
	main._last_phase = 99
	main._autosave_check()
	ok["testing_own_folder"] = FileAccess.file_exists(SG.testing_dir + "quick.json") and FileAccess.file_exists(SG.testing_dir + "auto.json") and SG.exists("t:quick")
	ok["testing_leaves_normal"] = FileAccess.get_file_as_string(qpath) == normal_before and not FileAccess.file_exists(apath)
	ok["testing_quit_text"] = main._quit_text().contains("testing folder")
	var cf := FileAccess.open(SG.testing_dir + "auto.json", FileAccess.WRITE)
	cf.store_string("{not json")
	cf.close()
	ok["corrupt_isolated"] = SG.read("t:auto").is_empty() and SG.exists("quick") and SG.exists("t:quick")
	G.Features.set_testing(false)
	var tbefore := FileAccess.get_file_as_string(SG.testing_dir + "quick.json")
	main._quicksave("quick")
	ok["normal_leaves_testing"] = FileAccess.get_file_as_string(SG.testing_dir + "quick.json") == tbefore
	SG.dir = old_dir
	SG.testing_dir = old_tdir
	G.Features.dir = old_fdir
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("AUTOSAVE %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main.get_tree().quit(0 if all_ok else 1)
