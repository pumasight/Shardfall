# Shardfall - GPL-3.0-or-later
# Plays the recorded radio line for a message (#153). Display only: never touches game state, saves or replays.
# Own audio bus "Voice". Lines queue (never overlap), busy => less important ones are dropped, the same line
# is not repeated within REPEAT_SECS, nothing plays while paused (except a line the player clicked).
# Quiet - Noisy level: 0 off, 1 critical, 2 important (default), 3 + routine, 4 + order answers, 5 everything.
extends Node

const VL = preload("res://scripts/voice_lines.gd")
const MK = preload("res://scripts/message_kinds.gd")
const OfficerS = preload("res://scripts/officer.gd")
const MusicS = preload("res://scripts/music.gd")

const REPEAT_SECS := 20.0
const QUEUE_MAX := 3
const STALE_SECS := 8.0   # a queued line older than this is dropped, never spoken late
const DUCK := 0.6   # music volume factor while a voice speaks
const LEVEL_NAMES := ["Off", "Critical only", "Important", "+ routine reports", "+ order answers", "Everything"]
const DEFAULT_LEVEL := 2
const DEFAULT_VOLUME := 0.8
const SILENT := ["promotion", "defection"]   # Tim 2026-12-30: no spoken news about promotions and commanders; a click still plays it

var player: AudioStreamPlayer
var queue: Array = []        # [importance, path, line id]
var now_playing := ""        # line id while speaking
var played: Array = []       # line ids in the order they started (the test reads this)
var _last_t := {}            # line id -> real seconds of the last start
var _end := 0.0              # real seconds when the current line ends
var _clock := 0.0


func _ready() -> void:
	if AudioServer.get_bus_index("Voice") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, "Voice")
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	add_child(player)
	apply_volume()


# ---------- settings (features.json) ----------

static func is_on() -> bool:
	return bool(G.Features.load_state().get("voice_on", true))


static func level() -> int:
	return clampi(int(G.Features.load_state().get("voice_level", DEFAULT_LEVEL)), 0, 5)


static func volume() -> float:
	return clampf(float(G.Features.load_state().get("voice_vol", DEFAULT_VOLUME)), 0.0, 1.0)


static func _put(key: String, v) -> void:
	var d: Dictionary = G.Features.load_state()
	d[key] = v
	G.Features.save_state(d)


static func set_on(v: bool) -> void: _put("voice_on", v)
static func set_level(v: int) -> void: _put("voice_level", clampi(v, 0, 5))
static func set_volume(v: float) -> void: _put("voice_vol", clampf(v, 0.0, 1.0))


func apply_volume() -> void:
	var i := AudioServer.get_bus_index("Voice")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volume(), 0.0001)))


## True when a line of this importance is allowed by the switch and the slider.
static func allowed(imp: int) -> bool:
	return is_on() and level() > 0 and imp <= level()


# ---------- events ----------

## A message was raised. Plays it when the slider allows (not while paused).
## `shown` = the line is visible in the MESSAGES log; voice never speaks what the log does not show (#165).
func on_message(text: String, kind: String = "", shown: bool = true) -> void:
	if G.paused or not is_on() or not shown:
		return
	var lid := VL.line_for(text, kind)
	if lid == "" or VL.LINES[lid][1] in SILENT or not allowed(VL.importance_of(lid)):
		return
	if _enqueue(lid, text, false):
		_trace(lid, text, kind)


## One line per spoken line in user://voice.log: game time, line id, kind, the message text (for tracing #165).
func _trace(lid: String, text: String, kind: String) -> void:
	var f := FileAccess.open("user://voice.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://voice.log") else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("t=%.1f line=%s kind=%s text=%s" % [G.time, lid, kind, text.replace("\n", " ")])
	f.close()


## The player clicked a message: plays regardless of level (and of the switch, and of pause). False = no recording.
func play_clicked(text: String, kind: String = "") -> bool:
	var lid := VL.line_for(text, kind)
	if lid == "":
		return false
	var p := _path(lid, text)
	if not ResourceLoader.exists(p):
		return false
	queue.clear()
	_start(lid, p)
	return true


func has_voice(text: String, kind: String = "") -> bool:
	return VL.line_for(text, kind) != ""


func _path(lid: String, text: String) -> String:
	var n := VL.squad_of(text)
	return VL.path_for(lid, n, String(OfficerS.make(n)["traits"][0]))


## True when the line was started or queued.
func _enqueue(lid: String, text: String, force: bool) -> bool:
	if not force and _clock - float(_last_t.get(lid, -1000.0)) < REPEAT_SECS:
		return false
	var p := _path(lid, text)
	if not ResourceLoader.exists(p):
		return false
	var imp := VL.importance_of(lid)
	if now_playing == "" and queue.is_empty():
		_start(lid, p)
		return true
	for q in queue:
		if q[2] == lid:
			return false
	queue.append([imp, p, lid, _clock])
	queue.sort_custom(func(a, b): return a[0] < b[0])   # stable enough: most urgent first
	while queue.size() > QUEUE_MAX:
		queue.pop_back()   # least important goes
	return true


func _start(lid: String, p: String) -> void:
	var st = load(p)
	if st == null:
		return
	player.stream = st
	player.play()
	now_playing = lid
	played.append(lid)
	_last_t[lid] = _clock
	_end = _clock + float(st.get_length())
	MusicS.duck = DUCK


func _process(delta: float) -> void:
	_clock += delta
	if now_playing != "" and _clock >= _end:
		now_playing = ""
		MusicS.duck = 1.0
	if now_playing == "" and not queue.is_empty():
		if G.paused:
			queue.clear()   # a line that waited through a pause is stale
			return
		var q: Array = queue.pop_front()
		if _clock - float(q[3]) > STALE_SECS:
			return   # waited too long: its text has scrolled away (#165)
		_start(q[2], q[1])
