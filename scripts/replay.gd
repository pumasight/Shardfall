# Shardfall - GPL-3.0-or-later
class_name ReplayRec
extends RefCounted
## Job change #95: replays. Records the player's unit orders (G.issue) with the sim frame they were given on,
## plus sim speed changes, and a state hash every CHECK_EVERY frames. Playback re-issues the same orders on the
## same seed; the first hash mismatch is reported as "replay diverged at tick N".
## Only INPUT orders are recorded: squad, idle-watch, AI and sim-side orders carry from_squad / auto / sim and are
## rebuilt by the simulation itself. Player production ("train") and building placement ("place") are recorded too,
## from the player's input paths only (main.player_train, main._place_now). The game has no player sell and no player
## repair command: repair is automatic (building.gd _repair, unit.gd _auto_repair) and squad repair requests come from
## the sim (squad.gd request_repair), so there is nothing to record for them.

const SaveScript = preload("res://scripts/savegame.gd")
const VERSION := 1
const MapChoice = preload("res://scripts/map_choice.gd")
const CHECK_EVERY := 600
const DIR := "user://replays/"

## "" = off, "live" = normal play (records orders, saves at game end), "record" = test recording,
## "play" = test playback from file.
static var mode := ""
static var file_path := ""            # record: where to save; play: where to load from
static var frame := 0                # sim frames completed (G.tick calls) since the start of this game
static var cmds: Array = []           # orders in frame order: {"f", "type", "units", ...}
static var speeds: Array = []         # sim speed changes: [frame, speed]
static var start_speed := 1.0
static var hashes := {}               # str(frame) -> state hash
static var checked := 0              # play mode: hashes compared
static var diverged_at := -1          # play mode: first frame whose hash differed
static var seed_mismatch := false
# Job change #95c: the Replay button (menu) sets pending_file, then reloads the scene; main._ready reads it.
static var pending_file := ""
# The SHARDFALL_SEED the process started with. Games started later from the menu do not inherit a seed.
static var launch_seed := OS.get_environment("SHARDFALL_SEED")
static var _speed_seen := 1.0
## #159: movie export run (tools/export_replay.sh). Nothing is saved to the player's records while this is on.
static var exporting := false
static var export_out := ""
static var export_frames := 0
## Session 253 (#95c): set by the replay watch buttons. Recorded speed changes are then ignored and the hash
## check stops, because a different speed gives different sim deltas (the recording no longer matches).
static var user_speed := false
static var _cmd_i := 0
static var _speed_i := 0


## Called once from main._ready after G.reset(). `file` is used by "play" (input) and "record" (output).
static func begin(new_mode: String, file: String = "") -> void:
	mode = new_mode
	user_speed = false
	file_path = file
	frame = 0
	cmds = []
	speeds = []
	hashes = {}
	checked = 0
	diverged_at = -1
	seed_mismatch = false
	_cmd_i = 0
	_speed_i = 0
	start_speed = G.sim_speed
	_speed_seen = G.sim_speed
	if mode == "play":
		_load(file)


## Session 251: called from main._ready BEFORE G.reset(), so every module RNG seeds from the same value.
## Play mode returns the seed stored in the replay file (so a replay without SHARDFALL_SEED still matches).
## Anything else returns "" and main picks a seed for live games (stored again in the file on save).
static func preset_seed() -> String:
	if OS.get_environment("SHARDFALL_TEST") != "replay" or OS.get_environment("SHARDFALL_REPLAY_MODE") != "play":
		return ""
	var file := OS.get_environment("SHARDFALL_REPLAY_FILE")
	return _read_field(file if file != "" else DIR + "test-replay.json", "seed")


## Job change #95c: the seed of the file chosen from the menu ("" if none chosen).
static var restart_seed := ""   # Job change #135: "Restart this skirmish" replays the same seed once
static func pending_seed() -> String:
	if restart_seed != "":
		var rs := restart_seed
		restart_seed = ""
		return rs
	return _read_field(pending_file, "seed") if pending_file != "" else ""


## Job change #95c: the level a file was recorded on (-1 if unknown).
static func file_level(path: String) -> int:
	var v := _read_field(path, "level_id")
	return int(v) if v != "" else -1


## Job change #143: the map tag a file was recorded on ("desert" for older files).
static func file_map(path: String) -> String:
	var v := _read_field(path, "map_choice")
	return v if v != "" else "desert"


## The field as a string from a replay file ("" if the file or field is missing).
static func _read_field(path: String, key: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var data = JSON.parse_string(f.get_as_text())
	return str(data.get(key, "")) if typeof(data) == TYPE_DICTIONARY else ""


## Job change #95c: the newest replay file in user://replays/ (by modified time), "" if there is none.
static func newest_file() -> String:
	var best := ""
	var best_t := -1
	for name in DirAccess.get_files_at(DIR):
		if not (name.begins_with("replay-") and name.ends_with(".json")):
			continue
		var t := FileAccess.get_modified_time(DIR + name)
		if t > best_t:
			best_t = t
			best = DIR + name
	return best


## Picks the mode from the environment: normal play records "live"; SHARDFALL_TEST=replay uses
## SHARDFALL_REPLAY_MODE (record | play) and SHARDFALL_REPLAY_FILE (default user://replays/test-replay.json).
static func begin_from_env() -> void:
	var test := OS.get_environment("SHARDFALL_TEST")
	var file := OS.get_environment("SHARDFALL_REPLAY_FILE")
	if pending_file != "":   # Job change #95c: the menu Replay button
		var chosen := pending_file
		pending_file = ""
		begin("play", chosen)
	elif test == "replay":
		begin(OS.get_environment("SHARDFALL_REPLAY_MODE"), file if file != "" else DIR + "test-replay.json")
	elif test == "":
		begin("live")
	else:
		begin("")


## Records one order if it was typed by the player. Called first thing in G.issue.
static func record_issue(team: int, cmd: Dictionary) -> void:
	if mode == "" or mode == "play" or team != G.PLAYER:
		return
	if cmd.get("from_squad", false) or cmd.get("auto", false) or cmd.get("sim", false):
		return
	var rec := {"f": frame, "type": cmd.get("type", "")}
	var idx: Array = []
	for u in cmd.get("units", []):
		if is_instance_valid(u):
			var i := G.units.find(u)
			if i >= 0:
				idx.append(i)
	rec["units"] = idx
	if cmd.has("pos"):
		rec["pos"] = _v_out(cmd.pos)
	if cmd.has("points"):
		var pts: Array = []
		for p in cmd.points:
			pts.append(_v_out(p))
		rec["points"] = pts
	if cmd.has("loop"):
		rec["loop"] = cmd.loop
	if cmd.has("append"):
		rec["append"] = cmd.append
	if cmd.has("target"):
		rec["target"] = _target_out(cmd.target)
	if cmd.get("type", "") == "orders":   # #187b: mode, edit indices and the posts
		rec["mode"] = cmd.get("mode", "set")
		rec["i"] = int(cmd.get("i", 0))
		rec["to"] = int(cmd.get("to", 0))
		var ents: Array = []
		for e in cmd.get("entries", []):
			ents.append({"k": e["k"], "p": _v_out(e["p"]), "p2": _v_out(e["p2"]), "s": e["s"], "end": e["end"], "hp": e["hp"], "r": e["r"],
				"t": _target_out(e["t"]) if e["t"] != null else {}})
		rec["entries"] = ents
	cmds.append(rec)


## Job change #95 part 2: player production and placement. Called from main.player_train / main._place_now only
## (the player's input paths), after the action succeeded, so playback re-runs the same successful action.
static func record_train(kind: String) -> void:
	if mode == "" or mode == "play":
		return
	cmds.append({"f": frame, "type": "train", "kind": kind})


static func record_place(kind: String, c0: Vector2i) -> void:
	if mode == "" or mode == "play":
		return
	cmds.append({"f": frame, "type": "place", "kind": kind, "c0": [c0.x, c0.y]})


## Session 253: a watch button (0.25x, 1x, 2x, 4x) during playback. Speed then comes from the buttons only.
static func set_watch_speed(s: float) -> void:
	user_speed = true
	G.sim_speed = s


## Called in the sim branch of main._physics_process, right before G.tick. Applies recorded speed changes.
static func before_tick() -> void:
	if mode == "record" and G.sim_speed != _speed_seen:
		speeds.append([frame, G.sim_speed])
		_speed_seen = G.sim_speed
	if mode != "play" or user_speed:
		return
	while _speed_i < speeds.size() and int(speeds[_speed_i][0]) <= frame:
		G.sim_speed = float(speeds[_speed_i][1])
		_speed_i += 1


## Called at the END of every physics frame, where player input lands (after the spatial-hash rebuild of the
## next frame). Recording stores orders from that same point, so playback must apply them there too.
static func after_frame(main) -> void:
	if mode != "play":
		return
	while _cmd_i < cmds.size() and int(cmds[_cmd_i].f) <= frame:
		_apply(cmds[_cmd_i], main)
		_cmd_i += 1


## Called right after G.tick. Advances the frame counter and checks the state hash every CHECK_EVERY frames.
static func after_tick(main) -> void:
	frame += 1
	if mode != "record" and mode != "play":
		return
	if user_speed:
		return
	if frame % CHECK_EVERY != 0:
		return
	var h := state_hash(main)
	var dump_path: String = OS.get_environment("REPLAY_DUMP")   # debug: write the state at each checkpoint, per mode
	if dump_path != "":
		var fd := FileAccess.open("%s.%s.%d.json" % [dump_path, mode, frame], FileAccess.WRITE)
		fd.store_string(JSON.stringify(SaveScript.capture(main), "  "))
		fd.close()
	if mode == "record":
		hashes[str(frame)] = h
	elif hashes.has(str(frame)):
		checked += 1
		if h != int(hashes[str(frame)]) and diverged_at < 0:
			diverged_at = frame
			print("REPLAY diverged at tick %d" % frame)


## One integer over everything a save file holds (units, buildings, economy, AI state, timers).
static func state_hash(main) -> int:
	return str(JSON.stringify(SaveScript.capture(main))).hash()


## Writes the recording. Returns the path written ("" on failure).
static func save_file(main, path: String) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var data := {
		"version": VERSION,
		"seed": OS.get_environment("SHARDFALL_SEED"),
		"level_id": int(main.level.get("id", 0)),
		"map": OS.get_environment("SHARDFALL_MAP"),
		"map_choice": MapChoice.tag(main.level.is_empty()),   # #143
		"frames": frame,
		"start_speed": start_speed,
		"speeds": speeds,
		"cmds": cmds,
		"hashes": hashes,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Shardfall: could not write replay %s" % path)
		return ""
	f.store_string(JSON.stringify(data, "\t"))
	return path


## Normal play: a file name from the seed and the date, in user://replays/.
static func live_path() -> String:
	var seed_s := OS.get_environment("SHARDFALL_SEED")
	if seed_s == "":
		seed_s = "random"
	var d := Time.get_datetime_dict_from_system()
	var stamp := "%04d-%02d-%02d-%02d%02d%02d" % [d.year, d.month, d.day, d.hour, d.minute, d.second]
	return DIR + "replay-%s-%s.json" % [seed_s, stamp]


static func _load(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("Shardfall: no replay file %s" % path)
		mode = "error"
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Shardfall: bad replay file %s" % path)
		mode = "error"
		return
	cmds = data.get("cmds", [])
	speeds = data.get("speeds", [])
	hashes = data.get("hashes", {})
	start_speed = float(data.get("start_speed", 1.0))
	G.sim_speed = start_speed
	seed_mismatch = str(data.get("seed", "")) != OS.get_environment("SHARDFALL_SEED")


static func _apply(rec: Dictionary, main) -> void:
	if rec.get("type", "") == "train":
		if not G.queue_unit(G.PLAYER, str(rec.get("kind", ""))):
			diverged_at = frame if diverged_at < 0 else diverged_at
		return
	if rec.get("type", "") == "place":
		var c := Vector2i(int(rec.c0[0]), int(rec.c0[1]))
		if not main.replay_place(str(rec.get("kind", "")), c):
			diverged_at = frame if diverged_at < 0 else diverged_at
		return
	var list: Array = []
	for i in rec.get("units", []):
		if int(i) < G.units.size() and is_instance_valid(G.units[int(i)]):
			list.append(G.units[int(i)])
	var cmd := {"type": rec.get("type", ""), "units": list}
	if rec.has("pos"):
		cmd["pos"] = _v_in(rec.pos)
	if rec.has("points"):
		var pts: Array = []
		for p in rec.points:
			pts.append(_v_in(p))
		cmd["points"] = pts
	if rec.has("loop"):
		cmd["loop"] = rec.loop
	if rec.has("append"):
		cmd["append"] = rec.append
	if rec.get("type", "") == "orders":
		cmd["mode"] = rec.get("mode", "set")
		cmd["i"] = int(rec.get("i", 0))
		cmd["to"] = int(rec.get("to", 0))
		var ents: Array = []
		for e in rec.get("entries", []):
			var t2 = _target_in(e["t"]) if not e["t"].is_empty() else null
			ents.append(G.OrdersList.entry(str(e["k"]), _v_in(e["p"]), {"p2": _v_in(e["p2"]), "s": e["s"], "end": e["end"], "hp": e["hp"], "r": e["r"], "t": t2}))
		cmd["entries"] = ents
	if rec.has("target"):
		var t = _target_in(rec.target)
		if t == null:
			diverged_at = frame if diverged_at < 0 else diverged_at
			return
		cmd["target"] = t
	G.issue(G.PLAYER, cmd)


static func _v_out(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _v_in(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Targets are units (by index in G.units), buildings (by index in G.buildings) or grouped nodes such as crystals
## (by group name and position).
static func _target_out(t) -> Dictionary:
	if not is_instance_valid(t):
		return {}
	var ui: int = G.units.find(t) if t is Unit else -1   # a typed Array refuses to search for a building
	if ui >= 0:
		return {"u": ui}
	var bi := G.buildings.find(t)
	if bi >= 0:
		return {"b": bi}
	var groups: Array = t.get_groups()
	return {"p": _v_out(t.position), "g": groups[0] if not groups.is_empty() else ""}


static func _target_in(d: Dictionary):
	if d.has("u"):
		var ui := int(d.u)
		return G.units[ui] if ui < G.units.size() else null
	if d.has("b"):
		var bi := int(d.b)
		return G.buildings[bi] if bi < G.buildings.size() else null
	var want := _v_in(d.get("p", [0, 0, 0]))
	for n in G.get_tree().get_nodes_in_group(d.get("g", "")):
		if n.position.distance_to(want) < 0.01:
			return n
	return null
