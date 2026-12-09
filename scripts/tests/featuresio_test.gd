# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=featuresio. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## features.json robustness (Job change #146): empty, corrupt and half-written files are treated quietly,
## the last good state is kept, writes leave no temp file, and per-frame callers do not read the disk.
func tick(_delta: float) -> void:
	var F = G.Features
	var real_dir: String = F.dir
	F.dir = "user://featuresio_test/"
	DirAccess.make_dir_recursive_absolute(F.dir)
	var path: String = F.dir + "features.json"
	DirAccess.remove_absolute(path)
	F.invalidate()
	var fails := []
	if F.art_look() != "classic":
		fails.append("missing file should give the default look")
	F.set_art_look("new")
	if F.art_look() != "new":
		fails.append("set then read")
	if FileAccess.file_exists(path + ".tmp"):
		fails.append("temp file left behind")
	# Garbage written behind our back: no error, last good state kept (even after a reload attempt).
	for junk in ["", "   ", "{\"states\": {\"x\":", "[1,2", "not json"]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		F.invalidate()
		F._cache = {"art_look": "new"}   # stand-in for the last good copy
		F._cache_path = path
		F._cache_mtime = -2
		F._cache_check_ms = -1000000
		if F.art_look() != "new":
			fails.append("junk %s lost the last good state" % JSON.stringify(junk))
	# Cache: changing the file inside the same second is not re-read (no disk work per call).
	F.set_art_look("classic")
	var f2 := FileAccess.open(path, FileAccess.WRITE)
	f2.store_string(JSON.stringify({"art_look": "new"}))
	f2.close()
	if F.art_look() != "classic":
		fails.append("per-frame call re-read the file")
	F.invalidate()
	var t0 := Time.get_ticks_usec()
	for i in 20000:
		F.art_look()
	var per_call := float(Time.get_ticks_usec() - t0) / 20000.0
	if per_call > 20.0:
		fails.append("art_look costs %.1f us per call" % per_call)
	DirAccess.remove_absolute(path)
	F.invalidate()
	F.dir = real_dir
	F.invalidate()
	print("featuresio: %.2f us per art_look call" % per_call)
	print("FEATURESIO PASS" if fails.is_empty() else "FEATURESIO FAIL: %s" % str(fails))
	main.get_tree().quit()
