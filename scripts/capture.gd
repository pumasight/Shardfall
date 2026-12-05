# Shardfall - GPL-3.0-or-later
## Job change #152: screenshots and game movies for the player.
## Screenshot: Print Screen -> PNG in ~/Pictures/Shardfall (fallback user://screenshots).
## Movie: Ctrl+Print Screen or Scroll Lock -> MP4 in ~/Videos/Shardfall via ffmpeg (fallback: a PNG frame folder).
## Frames are grabbed at most 30 times a second by real time (not game time, so pause and speed do not matter) and
## handed to a worker thread that feeds ffmpeg, so the game thread only does the GPU read-back.
## Testing mode (#151) writes into a "testing" subfolder. Settings live in features.json (cap_* keys).
extends Node

const ReplayRec = preload("res://scripts/replay.gd")

const FPS := 30                       # frame rate of the finished movie
const SCOPES := ["whole", "game"]     # screenshot: whole screen / game view only (cards hidden for that frame)
const QUALITIES := ["normal", "low"]
const SIZES := ["720p", "native"]
const LIMITS := [5, 10, 30, 60]       # minutes
const MIN_FREE := 2_000_000_000       # bytes: stop recording below this
const MAX_QUEUE := 6                  # frames waiting for the worker; more are dropped (and the capture rate lowered)

## Tests point these at a scratch folder / fake values. Empty / -1 = real behaviour.
static var dir_override := ""
static var free_override := -1
static var limit_override_s := -1.0
static var force_no_ffmpeg := false

var rec := false
var rec_path := ""
var rec_is_frames := false
var capture_fps := FPS
var dropped := 0
var frames_sent := 0
var last_message := ""
var _t0_ms := 0
var _slots_sent := 0
var _next_ms := 0
var _grabbing := false
var _pipe: FileAccess = null
var _err: FileAccess = null   # ffmpeg's error text, read when the file did not come out
var _pid := -1
var _frames_dir := ""
var _w := 0
var _h := 0
var _thread: Thread = null
var _mutex := Mutex.new()
var _sem := Semaphore.new()
var _queue: Array = []
var _quit := false
var _frame_no := 0
var _finishing_pid := -1
var _finishing_path := ""
var _next_disk_ms := 0
var _fps_check_ms := 0
var _tag_layer: CanvasLayer = null
var _tag: Label = null
var _warned_ffmpeg := false
var exporting := false        # #159: replay export run: one frame per game frame (--fixed-fps), no real-time pacing, quits when done
var _export_out := ""
var _export_end := 0          # frames recorded since the game ended


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# ---------- settings ----------

static func _opt(key: String, allowed: Array, def):
	var v = G.Features.load_state().get(key, def)
	return v if v in allowed else def


static func _set_opt(key: String, v) -> void:
	var d: Dictionary = G.Features.load_state()
	d[key] = v
	G.Features.save_state(d)


static func scope() -> String: return _opt("cap_scope", SCOPES, "whole")
static func quality() -> String: return _opt("cap_quality", QUALITIES, "normal")
static func size_mode() -> String: return _opt("cap_size", SIZES, "720p")
static func limit_min() -> int: return int(_opt("cap_limit", LIMITS, 10))
static func audio() -> bool: return bool(G.Features.load_state().get("cap_audio", false))


## Click-to-cycle for the options page. key is scope / quality / size / limit / audio; returns the new value as text.
static func cycle(key: String) -> String:
	match key:
		"scope":
			var v: String = SCOPES[(SCOPES.find(scope()) + 1) % SCOPES.size()]
			_set_opt("cap_scope", v)
			return v
		"quality":
			var v: String = QUALITIES[(QUALITIES.find(quality()) + 1) % QUALITIES.size()]
			_set_opt("cap_quality", v)
			return v
		"size":
			var v: String = SIZES[(SIZES.find(size_mode()) + 1) % SIZES.size()]
			_set_opt("cap_size", v)
			return v
		"limit":
			var v: int = LIMITS[(LIMITS.find(limit_min()) + 1) % LIMITS.size()]
			_set_opt("cap_limit", v)
			return "%d min" % v
		"audio":
			var v := not audio()
			_set_opt("cap_audio", v)
			return "on" if v else "off"
	return ""


# ---------- folders ----------

## Folder for a kind ("Pictures" or "Videos"); created if missing; user:// fallback; "testing" subfolder in Testing mode.
static func folder(kind: String) -> String:
	var base := dir_override if dir_override != "" else OS.get_environment("SHARDFALL_CAPTURE_DIR")
	var d := ""
	if base != "":
		d = base.path_join(kind)
	else:
		var sys := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES if kind == "Pictures" else OS.SYSTEM_DIR_MOVIES)
		if sys != "":
			d = sys.path_join("Shardfall")
	if d != "" and G.Features.testing():
		d = d.path_join("testing")
	if d != "":
		DirAccess.make_dir_recursive_absolute(d)
		if DirAccess.dir_exists_absolute(d):
			return d
	d = "user://" + ("screenshots" if kind == "Pictures" else "movies")
	if G.Features.testing():
		d += "/testing"
	DirAccess.make_dir_recursive_absolute(d)
	return ProjectSettings.globalize_path(d)


static func stamp() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d-%02d-%02d-%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]


static func _unique(dir: String, base: String, ext: String) -> String:
	var p := dir.path_join(base + ext)
	var n := 2
	while FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p):
		p = dir.path_join("%s-%d%s" % [base, n, ext])
		n += 1
	return p


# ---------- screenshot ----------

func _say(text: String, col := Color(0.75, 0.95, 1.0)) -> void:
	last_message = text
	if G.hud != null:
		G.hud.message(text, col)


## Saves a PNG and returns its path ("" on failure). The cards are hidden for one frame in "game view only" mode;
## an open Esc menu is always hidden so it is never in the picture.
func screenshot() -> String:
	var hud = G.hud
	var hide_hud: bool = scope() == "game" and hud != null
	var menu_panel: Control = null
	var main = get_parent()
	if main != null and main.get("pause_menu") != null:
		menu_panel = main.pause_menu.panel
	var menu_was := menu_panel != null and menu_panel.visible
	if hide_hud:
		hud.visible = false
	if menu_was:
		menu_panel.visible = false
	var tag_was := _tag_layer != null and _tag_layer.visible
	if tag_was:
		_tag_layer.visible = false
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if hide_hud:
		hud.visible = true
	if menu_was:
		menu_panel.visible = true
	if tag_was:
		_tag_layer.visible = true
	if img == null or img.is_empty():
		_say("Screenshot failed: no picture (is the window open?).", Color(1, 0.6, 0.5))
		return ""
	var path := _unique(folder("Pictures"), "shardfall-" + stamp(), ".png")
	if img.save_png(path) != OK:
		_say("Screenshot failed: could not write %s" % path, Color(1, 0.6, 0.5))
		return ""
	_say("Screenshot saved: %s" % path)
	return path


# ---------- movie ----------

func toggle_movie() -> void:
	if rec:
		stop_movie()
	else:
		start_movie()


func _have_ffmpeg() -> bool:
	if force_no_ffmpeg:
		return false
	return OS.execute("ffmpeg", ["-version"], [], true) == 0


## H.264 encoder arguments for what this ffmpeg build has: x264 (best), else OpenH264 (Fedora's default build), else MPEG-4.
func _encoder_args() -> Array:
	var out := []
	OS.execute("ffmpeg", ["-hide_banner", "-encoders"], out, true)
	var have := "".join(out)
	var low := quality() == "low"
	if have.contains("libx264 "):
		return ["-c:v", "libx264", "-preset", "veryfast", "-threads", "2", "-crf", "28" if low else "21"]
	if have.contains("libopenh264"):
		return ["-c:v", "libopenh264", "-b:v", "2500k" if low else "6000k", "-allow_skip_frames", "1"]
	return ["-c:v", "mpeg4", "-q:v", "8" if low else "4"]


func _audio_ok() -> bool:
	return OS.execute("pactl", ["info"], [], true) == 0


func start_movie(path_override := "") -> bool:
	if rec:
		return false
	var win := get_viewport().get_visible_rect().size
	_w = int(win.x) - int(win.x) % 2
	_h = int(win.y) - int(win.y) % 2
	if _w < 16 or _h < 16:
		_say("Movie: the window is too small to record.", Color(1, 0.6, 0.5))
		return false
	var dir := folder("Videos")
	var base := "shardfall-" + stamp()
	_quit = false
	_queue.clear()
	dropped = 0
	frames_sent = 0
	_slots_sent = 0
	_frame_no = 0
	capture_fps = FPS
	_pipe = null
	_pid = -1
	rec_is_frames = false
	if _have_ffmpeg():
		rec_path = path_override if path_override != "" else _unique(dir, base, ".mp4")
		DirAccess.make_dir_recursive_absolute(rec_path.get_base_dir())
		var vf := "scale=trunc(iw/2)*2:trunc(ih/2)*2"
		if size_mode() == "720p" and _h > 720:
			vf = "scale=-2:720"
		var args := ["-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
			"-s", "%dx%d" % [_w, _h], "-framerate", str(FPS), "-i", "-"]
		var with_audio := false
		if audio():
			if _audio_ok():
				args.append_array(["-f", "pulse", "-i", "@DEFAULT_MONITOR@"])
				with_audio = true
			else:
				_say("Movie audio is not available (no PulseAudio / PipeWire); recording without sound.", Color(1, 0.85, 0.5))
		args.append_array(["-vf", vf])
		args.append_array(_encoder_args())
		args.append_array(["-pix_fmt", "yuv420p", "-movflags", "+faststart"])
		if with_audio:
			args.append_array(["-c:a", "aac", "-b:a", "128k"])
		args.append(rec_path)
		var r: Dictionary = OS.execute_with_pipe("ffmpeg", args)
		if r.is_empty():
			_say("Movie: ffmpeg could not start; saving a picture folder instead.", Color(1, 0.85, 0.5))
		else:
			_pipe = r["stdio"]
			_err = r.get("stderr")
			_pid = int(r["pid"])
	if _pipe == null:
		if not _warned_ffmpeg:
			_warned_ffmpeg = true
			_say("ffmpeg is not installed, so the movie is saved as a folder of PNG pictures. Install it (for example: sudo dnf install ffmpeg) to get an MP4.", Color(1, 0.85, 0.5))
		_frames_dir = _unique(dir, base + "-frames", "")
		DirAccess.make_dir_recursive_absolute(_frames_dir)
		rec_path = _frames_dir
		rec_is_frames = true
	rec = true
	_t0_ms = Time.get_ticks_msec()
	_next_ms = _t0_ms
	_next_disk_ms = _t0_ms + 20000
	_fps_check_ms = _t0_ms + 3000
	_thread = Thread.new()
	_thread.start(_worker)
	if not exporting:
		_show_tag(true)
		_say("Recording started (Scroll Lock or Ctrl+Print Screen stops it). Saving to %s" % rec_path)
	return true


## #159: record the replay that is playing, frame by frame. Run with `--fixed-fps 30` so game time is 1/30 s per
## picture (tools/export_replay.sh does). Quits the program when the movie file is done.
func start_export(out_path: String) -> void:
	exporting = true
	_export_out = out_path
	_export_end = 0
	if not start_movie(out_path):
		print("EXPORT FAIL: could not start recording")
		get_tree().quit(2)


func _export_step() -> void:
	if _grabbing or not rec:
		return
	var max_frames := limit_min() * 60 * FPS
	if _frame_no % 30 == 0 and OS.get_environment("SHARDFALL_EXPORT_DEBUG") != "":
		printerr("export: movie frame %d, sim frame %d/%d, game time %.1f, paused %s, over %s" % [_frame_no, ReplayRec.frame, ReplayRec.export_frames, G.time, str(G.paused), str(G.game_over)])
	if G.game_over or (ReplayRec.export_frames > 0 and ReplayRec.frame >= ReplayRec.export_frames):   # the replay has run out
		_export_end += 1
	if _export_end > FPS * 5 or _frame_no >= max_frames:   # 5 s of the result screen, or the time limit
		stop_movie()
		return
	_grabbing = true
	_grab_export_frame()


func _grab_export_frame() -> void:
	await RenderingServer.frame_post_draw
	_grabbing = false
	if not rec:
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() != _w or img.get_height() != _h:
		img.resize(_w, _h)
	while true:   # never drop a frame: wait for the writer to catch up
		_mutex.lock()
		var full := _queue.size() >= MAX_QUEUE
		if not full:
			_queue.push_back([img, 1])
		_mutex.unlock()
		if not full:
			break
		OS.delay_msec(5)
	frames_sent += 1
	_sem.post()


## Stops recording. ffmpeg finishes in the background; _process reports when the file is ready.
func stop_movie(reason := "") -> void:
	if not rec:
		return
	rec = false
	_mutex.lock()
	_quit = true
	_mutex.unlock()
	_sem.post()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _pipe != null:
		_pipe.close()
		_pipe = null
		_finishing_pid = _pid
		_finishing_path = rec_path
	_show_tag(false)
	if exporting and rec_is_frames:
		print("EXPORT FAIL: ffmpeg missing (frames in %s)" % rec_path)
		get_tree().quit(1)
	if rec_is_frames:
		var rd := FileAccess.open(rec_path.path_join("README.txt"), FileAccess.WRITE)
		if rd != null:
			rd.store_string("Shardfall movie as PNG frames, about %d per second. Make an MP4 with:\nffmpeg -framerate %d -i frame%%06d.png -c:v libx264 -pix_fmt yuv420p movie.mp4\n" % [capture_fps, capture_fps])
			rd.close()
		_say("Recording stopped%s. %d pictures in %s" % [reason, _frame_no, rec_path])
	else:
		_say("Recording stopped%s. Finishing the file..." % reason)


func elapsed_s() -> float:
	return (Time.get_ticks_msec() - _t0_ms) / 1000.0 if rec else 0.0


func _show_tag(on: bool) -> void:
	if on and _tag_layer == null:
		_tag_layer = CanvasLayer.new()
		_tag_layer.layer = 100
		add_child(_tag_layer)
		_tag = Label.new()
		_tag.add_theme_font_size_override("font_size", 14)
		_tag.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
		_tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_tag.add_theme_constant_override("outline_size", 4)
		_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
		_tag_layer.add_child(_tag)
	if _tag_layer != null:
		_tag_layer.visible = on
		if on:
			_update_tag()


func _update_tag() -> void:
	if _tag == null:
		return
	var s := int(elapsed_s())
	_tag.text = "● REC %02d:%02d" % [s / 60, s % 60]
	_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if _finishing_pid > 0 and not OS.is_process_running(_finishing_pid):
		var sz := FileAccess.open(_finishing_path, FileAccess.READ)
		var ok := sz != null and sz.get_length() > 0
		if not ok and _err != null:
			print("capture: ffmpeg said: ", _err.get_as_text().left(400))
		_say(("Movie saved: %s" % _finishing_path) if ok else "Movie failed: ffmpeg wrote no file (%s)" % _finishing_path,
			Color(0.75, 0.95, 1.0) if ok else Color(1, 0.6, 0.5))
		_finishing_pid = -1
		if exporting:
			print("EXPORT %s %s frames=%d" % ["PASS" if ok else "FAIL", _finishing_path, frames_sent])
			get_tree().quit(0 if ok else 1)
	if not rec:
		return
	if exporting:
		_export_step()
		return
	if _tag != null and now % 500 < 40:
		_update_tag()
	var limit_s: float = limit_override_s if limit_override_s >= 0.0 else limit_min() * 60.0
	if elapsed_s() >= limit_s:
		stop_movie(" (time limit reached)")
		return
	if now >= _next_disk_ms:
		_next_disk_ms = now + 20000
		if _free_bytes(rec_path if not rec_is_frames else rec_path) < MIN_FREE:
			stop_movie(" (less than 2 GB of free disk space left)")
			return
	if now >= _fps_check_ms:   # recording must not make the game choppy: lower the capture rate if it does
		_fps_check_ms = now + 3000
		if (Engine.get_frames_per_second() < 40 or dropped > 0) and capture_fps > 10 and not DisplayServer.get_name() == "headless":
			capture_fps = maxi(10, capture_fps - 5)
			dropped = 0
	if now >= _next_ms and not _grabbing:
		_grabbing = true
		_grab_frame()


func _free_bytes(path: String) -> int:
	if free_override >= 0:
		return free_override
	var out := []
	var dir := path.get_base_dir() if not DirAccess.dir_exists_absolute(path) else path
	if OS.execute("df", ["--output=avail", "-B1", dir], out, true) != 0 or out.is_empty():
		return MIN_FREE + 1   # cannot tell: do not stop a recording for it
	var lines: PackedStringArray = str(out[0]).strip_edges().split("\n")
	return int(lines[lines.size() - 1].strip_edges())


func _grab_frame() -> void:
	await RenderingServer.frame_post_draw
	_grabbing = false
	if not rec:
		return
	var now := Time.get_ticks_msec()
	_next_ms = now + int(1000.0 / capture_fps)
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() != _w or img.get_height() != _h:
		img.resize(_w, _h)
	var target_slot := int((now - _t0_ms) * FPS / 1000.0)
	var n := clampi(target_slot - _slots_sent + 1, 1, FPS)
	_mutex.lock()
	var full := _queue.size() >= MAX_QUEUE
	if not full:
		_queue.push_back([img, n])
	_mutex.unlock()
	if full:
		dropped += 1
		return
	_slots_sent += n
	frames_sent += 1
	_sem.post()


## Worker thread: converts frames and writes them to ffmpeg (or to PNG files). Never touches the scene tree.
func _worker() -> void:
	while true:
		_sem.wait()
		_mutex.lock()
		var item = null if _queue.is_empty() else _queue.pop_front()
		var quit := _quit
		_mutex.unlock()
		if item == null:
			if quit:
				break
			continue
		var img: Image = item[0]
		if _pipe != null:
			img.convert(Image.FORMAT_RGB8)
			var bytes := img.get_data()
			for i in int(item[1]):
				_pipe.store_buffer(bytes)
		else:
			img.save_png(_frames_dir.path_join("frame%06d.png" % _frame_no))
		_frame_no += 1
		if quit:
			_mutex.lock()
			var left := _queue.size()
			_mutex.unlock()
			if left == 0:
				break
	# drain anything queued after the quit flag (rare)


func _exit_tree() -> void:
	if rec:
		stop_movie()


## Key handling, called first from main._unhandled_input. Returns true when the key was used.
func handle_key(ev: InputEvent) -> bool:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return false
	var KM = preload("res://scripts/keymap.gd")
	var k: int = KM.translate(ev.keycode)
	if k == KEY_PRINT and ev.ctrl_pressed:
		toggle_movie()
		return true
	if k == KEY_PRINT:
		screenshot()
		return true
	if k == KEY_SCROLLLOCK:
		toggle_movie()
		return true
	return false
