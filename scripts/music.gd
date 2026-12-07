# Shardfall - GPL-3.0-or-later
extends Node
## #123 music player. Audio only: the simulation never reads anything from here.
## Moods: "menu" (mission page), "calm" (normal play), "combat" (your units or buildings were hit
## recently). Moods crossfade over CROSSFADE seconds; combat returns to calm after QUIET_BEFORE_CALM s
## without a hit. Tracks are optional files in assets/music/ (see assets/CREDITS.txt); a missing file is
## simply silent, and nothing plays in headless runs, so tests stay quiet.

const CROSSFADE := 3.0
const QUIET_BEFORE_CALM := 20.0
const DEFAULT_VOLUME := 0.25   # starts LOW; the options page changes it
const TRACK_DIR := "res://assets/music/"
const TRACKS := {"menu": "menu.ogg", "calm": "calm.ogg", "combat": "combat.ogg"}
const STINGS := {"victory": "victory.ogg", "defeat": "defeat.ogg"}
const VOLUMES := [0.1, 0.25, 0.5, 0.75, 1.0]
## Shown under the Music button in the Esc menu (the licence asks for a visible credit).
const CREDIT_SHORT := "Music: Kevin MacLeod (incompetech.com), CC BY 4.0"
const CREDIT_FULL := "\"Heroic Age\", \"Heart of Nowhere\", \"Crusade\", \"Fanfare for Space\", \"Mourning Song\"\nKevin MacLeod (incompetech.com)\nLicensed under Creative Commons: By Attribution 4.0 License\nhttp://creativecommons.org/licenses/by/4.0/"
const SETTINGS_PATH := "user://music.cfg"

static var enabled := true
static var volume := DEFAULT_VOLUME
static var duck := 1.0   # voice lines lower the music a little (#153)

var mood := "calm"
var mix := {"menu": 0.0, "calm": 0.0, "combat": 0.0}   # current level of each track, 0..1
var quiet_t := 0.0
var last_sting := ""
var _players := {}   # mood or sting name -> AudioStreamPlayer (only for tracks that exist)
var _can_play := false


func _ready() -> void:
	load_settings()
	_can_play = DisplayServer.get_name() != "headless"
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, "Music")
	if _can_play:
		_load_players()


func _load_players() -> void:
	var all := TRACKS.duplicate()
	all.merge(STINGS)
	for k in all:
		var p: String = TRACK_DIR + all[k]
		if not ResourceLoader.exists(p):
			continue
		var pl := AudioStreamPlayer.new()
		pl.stream = load(p)
		pl.bus = "Music"
		pl.volume_db = -80.0
		if pl.stream is AudioStreamOggVorbis and TRACKS.has(k):
			pl.stream.loop = true
		add_child(pl)
		_players[k] = pl


## Game code calls this when something of `team` was hit. Only the player's side matters.
func note_hit(team: int) -> void:
	if team != G.PLAYER:
		return
	quiet_t = 0.0
	if mood == "calm":
		mood = "combat"


func set_menu(open: bool) -> void:
	if open:
		mood = "menu"
	elif mood == "menu":
		mood = "calm"
		quiet_t = 0.0


## Victory / defeat sting; the tracks fade out underneath it.
func sting(win: bool) -> void:
	last_sting = "victory" if win else "defeat"
	for k in mix:
		mix[k] = minf(mix[k], 0.2)
	if audible() and _players.has(last_sting):
		# The result sting is a short event, not background music: it plays well above the (deliberately low) music
		# level so it is heard, but a music volume of 0 still silences it.
		var sv := 0.0 if volume <= 0.001 else clampf(maxf(volume * 3.0, 0.7), 0.0, 1.0)
		_players[last_sting].volume_db = linear_to_db(maxf(sv, 0.0001))
		_players[last_sting].play()


## True if music should be heard right now (switch on, feature on, not muted with F9).
func audible() -> bool:
	if not enabled or not G.Features.on("music"):
		return false
	return G.sfx == null or not G.sfx.muted


## Advance the state machine by dt seconds (also called by the test with fake time).
func tick(dt: float) -> void:
	if mood == "combat":
		quiet_t += dt
		if quiet_t >= QUIET_BEFORE_CALM:
			mood = "calm"
	for k in mix:
		var target := 1.0 if (k == mood and last_sting == "") else 0.0
		mix[k] = move_toward(mix[k], target, dt / CROSSFADE)


func _process(dt: float) -> void:
	tick(dt)
	if not _can_play:
		return
	var on := audible()
	for k in TRACKS:
		if not _players.has(k):
			continue
		var pl: AudioStreamPlayer = _players[k]
		var lin: float = mix[k] * volume * duck if on else 0.0
		pl.volume_db = linear_to_db(maxf(lin, 0.0001))
		if lin > 0.001 and not pl.playing:
			pl.play()
		elif lin <= 0.001 and pl.playing:
			pl.stop()


func new_game() -> void:
	mood = "calm"
	quiet_t = 0.0
	last_sting = ""


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	save_settings()


func next_volume() -> float:
	var i := 0
	for j in VOLUMES.size():
		if absf(VOLUMES[j] - volume) < 0.01:
			i = j + 1
	set_volume(VOLUMES[i % VOLUMES.size()])
	return volume


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("music", "enabled", enabled)
	cf.set_value("music", "volume", volume)
	cf.save(SETTINGS_PATH)


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		enabled = bool(cf.get_value("music", "enabled", true))
		volume = clampf(float(cf.get_value("music", "volume", DEFAULT_VOLUME)), 0.0, 1.0)
