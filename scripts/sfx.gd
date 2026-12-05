extends Node
## Sound effects synthesized in code at startup (no audio files needed).
## Volume falls off with distance from the camera.

const RATE := 22050
const VOICES := 20

var _streams := {}
var _players: Array = []
var _next := 0
var _recent := {}
# Volume and mute (Job change #60). master * effects is applied to every sound.
# Mute is F9 (M is the level panel). Not saved yet.
var master := 1.0
var effects := 1.0
var muted := false
var ambient := 0.5       # #156: level of the quiet wind bed (0 = off)
var _amb: AudioStreamPlayer
var from_file := {}      # cue name -> true when a real sound file replaced the generated one
var last_played := ""   # name of the last sound that actually started (tests read it)


func _ready() -> void:
	_streams["gun"] = _make(0.11, 45.0, 0.55, 0.0, 0.0, 0.5)
	_streams["cannon"] = _make(0.55, 8.0, 0.13, 95.0, 40.0, 0.8)
	_streams["rocket"] = _make(0.5, 5.0, 0.3, 0.0, 0.0, 0.45, true)
	_streams["thud"] = _make(0.45, 9.0, 0.08, 70.0, 35.0, 0.6)
	_streams["boom"] = _make(1.3, 3.5, 0.05, 65.0, 25.0, 1.0)
	_streams["blip"] = _tone([880.0, 1320.0], 0.06, 0.25)
	# Added in #60: short generated cues for truces, breakthroughs, warnings, UI.
	_streams["bell"] = _tone([660.0, 990.0], 0.22, 0.3)
	_streams["chime"] = _tone([523.0, 659.0, 784.0], 0.12, 0.25)
	_streams["warn"] = _tone([440.0, 330.0], 0.15, 0.3)
	_streams["click"] = _tone([1800.0], 0.012, 0.2)
	_streams["rustle"] = _make(0.4, 6.0, 0.2, 0.0, 0.0, 0.35)
	_streams["mortar"] = _make(0.7, 6.0, 0.1, 50.0, 30.0, 0.8)
	# Job change #105 step 2: end-of-level cues. Victory = rising major fanfare, defeat = low falling sting.
	_streams["victory"] = _tone([523.0, 659.0, 784.0, 1046.0], 0.2, 0.25)
	_streams["defeat"] = _tone([392.0, 311.0], 0.3, 0.3)
	_load_files()
	var st: Dictionary = G.Features.load_state()   # #156: saved loudness
	master = clampf(float(st.get("sfx_master", 1.0)), 0.0, 1.0)
	effects = clampf(float(st.get("sfx_effects", 1.0)), 0.0, 1.0)
	ambient = clampf(float(st.get("sfx_ambient", 0.5)), 0.0, 1.0)
	_start_ambient()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## #156: quiet looping wind bed (generated, so no licence or file). Display/feel only.
func _start_ambient() -> void:
	var w := _make(6.0, 0.0, 0.03, 0.0, 0.0, 0.5, false)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(6.0 * RATE)
	_amb = AudioStreamPlayer.new()
	_amb.stream = w
	add_child(_amb)
	_apply_ambient()
	_amb.play()


func _apply_ambient() -> void:
	if _amb == null:
		return
	var v := 0.0 if muted else ambient * master
	_amb.volume_db = linear_to_db(maxf(0.0001, v * 0.35))


## Job change #137: real CC0 sounds (Kenney) replace the generated cue of the same name.
## Missing or unloadable file = the generated cue stays (fallback). Files: assets/sfx/<cue>.ogg.
func _load_files() -> void:
	for cue in _streams.keys():
		var path := "res://assets/sfx/%s.ogg" % cue
		if ResourceLoader.exists(path):
			var st = load(path)
			if st is AudioStream:
				_streams[cue] = st
				from_file[cue] = true


## Noise burst with an exponential decay, low-passed (lp: 0..1, lower = deeper),
## plus an optional sine "body" sweeping from f0 to f1 Hz.
func _make(dur: float, decay: float, lp: float, f0: float, f1: float, gain: float, swell: bool = false) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var y := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay)
		if swell:
			env = sin(PI * t / dur) * 0.9
		y += lp * (G.vis_rng.randf_range(-1.0, 1.0) - y)
		var s := y * 2.2
		if f0 > 0.0:
			var f := lerpf(f0, f1, t / dur)
			phase += TAU * f / RATE
			s += sin(phase) * 0.9
		var v := clampf(s * env * gain, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	return _wav(data)


func _tone(freqs: Array, each: float, gain: float) -> AudioStreamWAV:
	var per := int(each * RATE)
	var data := PackedByteArray()
	data.resize(per * freqs.size() * 2)
	var i := 0
	for f in freqs:
		for j in per:
			var t := float(j) / RATE
			var env := minf(1.0, t * 200.0) * exp(-t * 18.0)
			data.encode_s16(i * 2, int(sin(TAU * f * t) * env * gain * 32000.0))
			i += 1
	return _wav(data)


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## True when a named cue exists (tests use this; avoids reaching into _streams).
func has_cue(name: String) -> bool:
	return _streams.has(name)


## Length in seconds of a generated cue (0 if missing). Tests check it is not silent.
func cue_length(name: String) -> float:
	var s = _streams.get(name)
	return s.get_length() if s != null else 0.0


## Sets and saves "sfx_master" or "sfx_effects" (0..1). Audio only.
func set_level(key: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if key == "sfx_master":
		master = v
	elif key == "sfx_ambient":
		ambient = v
	else:
		effects = v
	var d: Dictionary = G.Features.load_state()
	d[key] = v
	G.Features.save_state(d)
	_apply_ambient()


func toggle_mute() -> bool:
	muted = not muted
	_apply_ambient()
	return muted


func play(name: String, pos = null, vol_db: float = 0.0) -> void:
	if muted or not _streams.has(name):
		return
	var db := vol_db + linear_to_db(maxf(0.0001, master * effects))
	if pos != null and G.cam != null:
		var d: float = Vector2(pos.x - G.cam.position.x, pos.z - G.cam.position.z).length()
		d = maxf(0.0, d - G.cam.dist * 0.4)
		if d > 110.0:
			return
		db -= d * 0.28
	# Don't stack too many copies of the same sound in one moment.
	var now := Time.get_ticks_msec()
	var last: Array = _recent.get(name, [0, 0])
	if now - last[0] < 60:
		if last[1] >= 3:
			return
		last[1] += 1
	else:
		last = [now, 1]
	_recent[name] = last
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[name]
	p.volume_db = db
	p.pitch_scale = G.vis_rng.randf_range(0.88, 1.12)
	p.play()
	last_played = name
