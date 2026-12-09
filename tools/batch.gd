# Shardfall - GPL-3.0-or-later
# Batch test runner (job #189 step 2): runs many SHARDFALL_TEST modes in ONE Godot process, one after another.
# Boot costs about 3 s per process, and most modes finish in seconds, so batching is much cheaper than one process each.
#   SHARDFALL_BATCH_ISOLATED=1 XDG_DATA_HOME=<scratch dir> godot --headless --path . res://tools/batch.tscn -- mode1 mode2 ...
# Each mode runs in a fresh instance of main.tscn with G.reset_for_test() and an empty user:// folder. The user://
# wipe ONLY happens when SHARDFALL_BATCH_ISOLATED=1 (tools/check.sh sets it together with its own scratch XDG_DATA_HOME),
# so a careless run can never delete a player's saved games; without it the runner refuses to start.
# Output: the normal game/test output, wrapped in "##BATCH-BEGIN <mode>" and "##BATCH-END <mode> <code|timeout>" lines,
# which tools/check.sh cuts into one log per mode. Modes that do not behave the same here as alone are marked
# "batch": false in tests/manifest.json and keep their own process.
extends Node

const PER_MODE_SECS := 60.0

var _done := false
var _code := 0


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if OS.get_environment("SHARDFALL_BATCH_ISOLATED") != "1":
		print("batch.gd: refusing to run: set SHARDFALL_BATCH_ISOLATED=1 and a scratch XDG_DATA_HOME (user:// is wiped between modes)")
		get_tree().quit(2)
		return
	_run(OS.get_cmdline_user_args())


func _run(modes: PackedStringArray) -> void:
	for mode in modes:
		_wipe_dir("user://")
		OS.set_environment("SHARDFALL_TEST", mode)
		G.reset_for_test()
		print("##BATCH-BEGIN ", mode)
		var m: Node = load("res://main.tscn").instantiate()
		_done = false
		_code = 0
		m.test_finished.connect(func(c: int) -> void:
			_done = true
			_code = c)
		add_child(m)
		var t0 := Time.get_ticks_msec()
		while not _done and (Time.get_ticks_msec() - t0) / 1000.0 < PER_MODE_SECS:
			await get_tree().process_frame
		print("##BATCH-END ", mode, " ", str(_code) if _done else "timeout")
		m.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()


func _wipe_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_wipe_dir(path.path_join(sub))
		d.remove(sub)
