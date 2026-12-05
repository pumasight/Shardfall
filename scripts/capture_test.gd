# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=capture (#152): screenshot and movie checks. The picture/movie parts need a window, so they only run
## when there is a display (use tools/offscreen.sh); headless runs check keys, folders, settings and the guards.
extends Node

var main
static var started := false


func run(m) -> void:
	if started:
		return
	started = true
	main = m
	await get_tree().process_frame
	await get_tree().process_frame
	var Cap = preload("res://scripts/capture.gd")
	var KM = preload("res://scripts/keymap.gd")
	var ok := {}
	var scratch := ProjectSettings.globalize_path("user://capture_test")
	DirAccess.make_dir_recursive_absolute(scratch)
	Cap.dir_override = scratch
	var headless := DisplayServer.get_name() == "headless"
	# keys: registered once, no other row uses them, and the help sheet lists them
	var seen := {}
	var clash := false
	for r in KM.ROWS:
		if r[1] != 0:
			if seen.has(r[1]):
				clash = true
			seen[r[1]] = r[0]
	ok["keys_registered"] = not KM._row("screenshot").is_empty() and not KM._row("movie").is_empty()
	ok["keys_no_clash"] = not clash
	# folders: normal and testing subfolder
	G.Features.set_testing(false)
	var pf: String = Cap.folder("Pictures")
	G.Features.set_testing(true)
	var tf: String = Cap.folder("Pictures")
	G.Features.set_testing(false)
	ok["folders"] = pf.begins_with(scratch) and tf == pf.path_join("testing") and DirAccess.dir_exists_absolute(tf)
	# settings cycle and are remembered
	var a: String = Cap.cycle("scope")
	var b: String = Cap.cycle("scope")
	ok["cycle_scope"] = a != b and Cap.scope() == b
	ok["cycle_others"] = Cap.cycle("quality") != "" and Cap.cycle("size") != "" and Cap.cycle("limit").ends_with("min") and Cap.cycle("audio") in ["on", "off"]
	Cap.cycle("audio")   # back to off (default)
	var cap = main.cap
	if headless:
		print("capture: headless, picture and movie parts skipped")
	else:
		# screenshot: valid PNG of the window size, in the testing folder when Testing mode is on
		G.Features.set_testing(true)
		var p: String = await cap.screenshot()
		var img := Image.load_from_file(p) if p != "" else null
		var win := get_viewport().get_visible_rect().size
		ok["shot_png"] = p != "" and p.contains("/testing/") and img != null and img.get_width() == int(win.x) and img.get_height() == int(win.y) and FileAccess.get_file_as_bytes(p).size() > 1000
		# game-view-only: still saves and the HUD is visible again after
		while Cap.scope() != "game":
			Cap.cycle("scope")
		var p2: String = await cap.screenshot()
		ok["shot_game_only"] = p2 != "" and p2 != p and G.hud.visible
		while Cap.scope() != "whole":
			Cap.cycle("scope")
		G.Features.set_testing(false)
		# movie: record 3 s, then ffprobe it
		if cap._have_ffmpeg():
			cap.start_movie()
			ok["rec_started"] = cap.rec and cap.rec_path.ends_with(".mp4") and cap._tag_layer != null and cap._tag_layer.visible
			await get_tree().create_timer(3.0).timeout
			var fr: int = cap.frames_sent
			cap.stop_movie()
			await get_tree().create_timer(2.0).timeout
			var out := []
			var rc := OS.execute("ffprobe", ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=codec_name,width,height:format=duration",
				"-of", "default=nw=1", cap.rec_path], out, true)
			var txt := "".join(out)
			var dur := 0.0
			for line in txt.split("\n"):
				if line.begins_with("duration="):
					dur = float(line.trim_prefix("duration="))
			print("capture: ffprobe rc=%d frames=%d %s" % [rc, fr, txt.replace("\n", " ")])
			ok["movie_playable"] = rc == 0 and txt.contains("codec_name=h264") and dur > 2.0 and dur < 5.0 and not cap.rec and not cap._tag_layer.visible
			# disk guard and time limit
			Cap.free_override = 0
			cap.start_movie()
			await get_tree().create_timer(0.5).timeout
			cap._next_disk_ms = 0
			await get_tree().process_frame
			await get_tree().process_frame
			ok["disk_guard"] = not cap.rec and cap.last_message.contains("2 GB")
			Cap.free_override = -1
			Cap.limit_override_s = 1.0
			cap.start_movie()
			await get_tree().create_timer(1.6).timeout
			ok["time_limit"] = not cap.rec
			Cap.limit_override_s = -1.0
			await get_tree().create_timer(1.0).timeout
		else:
			print("capture: ffmpeg missing, movie file part skipped")
		# no ffmpeg: a PNG frame folder
		Cap.force_no_ffmpeg = true
		cap.start_movie()
		await get_tree().create_timer(1.5).timeout
		cap.stop_movie()
		Cap.force_no_ffmpeg = false
		var d := DirAccess.open(cap.rec_path)
		var pngs := 0
		if d != null:
			for f in d.get_files():
				if f.ends_with(".png"):
					pngs += 1
		ok["frame_folder"] = cap.rec_is_frames and pngs >= 5 and FileAccess.file_exists(cap.rec_path.path_join("README.txt"))
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	# clean the scratch folder
	OS.execute("rm", ["-rf", scratch])
	print("CAPTURE %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	get_tree().quit(0 if all_ok else 1)
