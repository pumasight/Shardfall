# Shardfall - GPL-3.0-or-later
extends RefCounted
const LevelsScript = preload("res://scripts/levels.gd")
## Feature switches + the "steward" (Job change #53).
## Every optional feature is listed in REGISTRY. Code asks `Features.on("air_scout")`; off = the feature behaves as if
## it did not exist (not buildable, not trained). All are ON by default.
## The steward reads simple numbers after each finished game and may switch a feature off, but only after the SAME bad
## verdict in STREAK games in a row, never during a running game, and never against the player's FORCE ON.
## It judges from numbers, not from fun: reasons say "numbers suggest...". Tim still plays and decides.
## Files (all in `dir`): features.json (player states + disables, editable by hand), telemetry.json, steward-log.md.

const STREAK := 3               # same bad verdict in this many games before a disable
const DOMINANT_SHARE := 0.35    # one feature causing more than this share of all losses = DETRACTS
const MIN_LOSSES := 8           # ignore the share test in games with fewer losses than this
const KEEP_GAMES := 20          # telemetry history length

## id -> name + what it switches. "kinds" are unit/building kinds in G.UNITS / G.BUILDINGS that need the feature.
const REGISTRY := {
	"popup_weapons": {"name": "Popup turret (#38)", "kinds": ["popup"]},
	"air_scout": {"name": "Air scout (#40)", "kinds": ["airscout"]},
	"news_delay": {"name": "Intel news delay (#66)", "kinds": []},
	"fatigue": {"name": "War fatigue (#67)", "kinds": []},
	"glow": {"name": "Glow / bloom (#162)", "kinds": []},
	"flash_cues": {"name": "Flash cues on hit (#162)", "kinds": []},
	"power_bar_status": {"name": "Power bar on status card (#161)", "kinds": []},
"bldpanel": {"name": "Building command panels (#68)", "kinds": []},
	"squadpanel": {"name": "Squad officer panel (#36)", "kinds": []},
	"squad_roles": {"name": "Squad roles (#41)", "kinds": []},
	"point_man": {"name": "One man looks before a squad chases", "kinds": []},
	"officers_lead": {"name": "Officers run their squads on their own", "kinds": []},
	"squad_leaders": {"name": "Squad leaders request support (#78)", "kinds": []},
	"suicide_bomber": {"name": "Suicide bomber (#42)", "kinds": ["bomber"]},
	"artillery": {"name": "Mortar crawler (#15)", "kinds": ["mortar"]},
	"medic": {"name": "Medic (#27)", "kinds": ["medic"]},
	"ranged_counters": {"name": "Ranged counters (#119)", "kinds": []},
	"spot_hints": {"name": "Placement suggestions (#112)", "kinds": []},
	"music": {"name": "Music (#123)", "kinds": []},
	"hit_arcs": {"name": "Hit direction arcs (#121)", "kinds": []},
	"sensor": {"name": "Sensor drone (#13)", "kinds": ["sensor"]},
	"sensor_beam": {"name": "Sensor rotating beam (#114)", "kinds": []},
	"ieds": {"name": "Hidden IEDs (#43)", "kinds": []},
	"sniper": {"name": "Sniper (#44)", "kinds": ["sniper"]},
	"harvester_routing": {"name": "Harvester routing (#173c)", "kinds": []},
	"harvester_scrap": {"name": "Harvesters salvage scrap (#28)", "kinds": []},
	"hunter_killer": {"name": "Hunter-killer (#19)", "kinds": ["hunter"]},
	"lure": {"name": "Lure decoy (#46)", "kinds": ["lure"]},
	"canopy": {"name": "Road canopy (#47b)", "kinds": []},
	"bunkers": {"name": "Bunkers (#55)", "kinds": ["bunker"]},
	"spies": {"name": "Spies (#56)", "kinds": ["spy"]},
	"auto_spies": {"name": "Spies head out by themselves (#113)", "kinds": []},
	"auto_scouts": {"name": "Scouts head out by themselves (#113)", "kinds": []},
	"truce": {"name": "Truces (#51)", "kinds": []},
	"prisoners": {"name": "Surrender and prisoners (#90)", "kinds": []},
	"idle_assign": {"name": "Idle units: remind, then assign (#74)", "kinds": []},
	"playtest": {"name": "Playtest checklist (#79)", "kinds": []},
	"breakthrough": {"name": "Tech breakthroughs (#52)", "kinds": []},
	"events": {"name": "Random events (#85)", "kinds": []},
	"allegations": {"name": "Claims about prisoner treatment (#91)", "kinds": []},
	"conscience": {"name": "Conscience record: your choices scored at the end (#92)", "kinds": []},
	"officer_conscience": {"name": "Officers judge your decisions by their conscience (#93)", "kinds": []},
	"reputation": {"name": "Reputation: your campaign record nudges surrenders (#92b)", "kinds": []},
	"choicepoints": {"name": "Designed choice points in campaign levels (#92b)", "kinds": []},
	"director": {"name": "Game director: comeback help in a blowout (#89)", "kinds": []},
	"director_strong": {"name": "Game director: strong help (#89)", "kinds": []},
	"unknowns": {"name": "Forest Unknowns (#50)", "kinds": []},
	"roads": {"name": "Buildable roads (#49)", "kinds": []},
	"levelling": {"name": "Levelling ridges (#23)", "kinds": []},
	"highground": {"name": "High-ground plateaus (#57)", "kinds": []},
	"crystal_bars": {"name": "Crystal field quantity bars (#173)", "kinds": []},
	"high_ground_view": {"name": "High-ground markers, hover line, damage tag (#172)", "kinds": []},
	"shroud": {"name": "Rolling fog: dark unseen ground (#110)", "kinds": []},
	"mission_memory": {"name": "Remember settings per mission (#135)", "kinds": []},
	"slow_for_fights": {"name": "Slow down for fights (#168)", "kinds": []},
	"title_screen": {"name": "Title screen at launch (#156)", "kinds": []},
	"briefing_screen": {"name": "Mission briefing screen (#156)", "kinds": []},
	"tutorial_guide": {"name": "Guided first level overlay (#156)", "kinds": []},
	"contextual_tips": {"name": "One-time contextual tips (#156)", "kinds": []},
	"battle_exact": {"name": "Exact balance: BATTLE card uses hidden enemy info (#134, testing)", "kinds": []},
	"new_layout": {"name": "New layout: top bar + left panel (#116)", "kinds": []},
	"leader_auto": {"name": "Leaders act if unanswered (#111)", "kinds": []},
	"reactive_move": {"name": "Reactive move (#71)", "kinds": []},
	"groups_ui": {"name": "Group flags and bar (#72)", "kinds": []},
	"protect_harvesters": {"name": "Squads protect harvesters (#171)", "kinds": []},
	"reinforce": {"name": "Reinforce thin forward squads first, base last (#188)", "kinds": []},
	"mixed_companies": {"name": "Mixed companies: tanks with infantry (#181)", "kinds": []},
	"ai_orders": {"name": "AI defenders work an orders list: go, then defend until clear (#187b)", "kinds": []},
	"hill_garrison": {"name": "Squads garrison high ground (#174)", "kinds": []},
	"squad_reinforce": {"name": "Reinforce squads under attack that get no answer (#180)", "kinds": []},
	"click_squad": {"name": "Click selects the whole squad (#180)", "kinds": []},
	"squad_view": {"name": "Squad rings, leader lines, roll call (#170)", "kinds": []},
	"truce_border": {"name": "Truce / war frame (#73)", "kinds": []},
	"truce_rules": {"name": "Truce no-go zone rules (#65)", "kinds": []},
	"away": {"name": "Away mode (#75)", "kinds": []},
	"patrol": {"name": "Patrol orders (#82)", "kinds": []},
	"guard": {"name": "Guard orders (#83)", "kinds": []},
	"autorepair": {"name": "Auto-repair (#77)", "kinds": []},
	"repeat": {"name": "Repeat production (#84)", "kinds": []},
	"daynight": {"name": "Day and night sight (#81)", "kinds": []},
	"weather": {"name": "Weather states and forecast (#81)", "kinds": []},
	"heavy_fog": {"name": "Heavy fog in the weather", "kinds": []},
	"mud": {"name": "Road mud in rain (#81 step 5)", "kinds": []},
	"phantom": {"name": "Night phantom sounds (#81 step 6)", "kinds": []},
	"recap": {"name": "Game recap file and panel (#88)", "kinds": []},
	"illness": {"name": "Illness among the troops (#86)", "kinds": []},
	"enemy_squads": {"name": "The enemy sends whole squads", "kinds": []},
	"officer_keys": {"name": "Number keys pick officers", "kinds": []},
	"auto_turrets": {"name": "Engineers build turrets on their own (trial)", "kinds": []},
	"one_commander": {"name": "One commander is yours, the rest run themselves (trial)", "kinds": []},
	"officer_grades": {"name": "Officer grades after a mission (trial)", "kinds": []},
	"officer_stories": {"name": "Officer stories: conscience, prisoners, claims", "kinds": []},
	"supply": {"name": "Supply lines (stage 1)", "kinds": []},
	"rank": {"name": "Unit rank (#34)", "kinds": []},
	"morale": {"name": "Army morale (#33)", "kinds": []},
	"surprise": {"name": "Surprise attacks: neglected route (#85 amendment)", "kinds": []},
}

## Where the files live. Tests point this at a scratch folder.
## SHARDFALL_DATA_DIR (a folder path) moves everything for one run, so tests never touch the player's files.
static var dir := _default_dir()
## In-memory copy of features.json. Re-read only after our own writes, or when the file's
## modified time changes (checked at most once per second), so per-frame callers cost nothing.
static var _cache := {}
static var _cache_path := ""
static var _cache_mtime := -1
static var _cache_check_ms := -1000000


static func _default_dir() -> String:
	var e := OS.get_environment("SHARDFALL_DATA_DIR")
	if e == "":
		return "user://"
	DirAccess.make_dir_recursive_absolute(e)
	return e.rstrip("/") + "/"


## Forget the cached copy (tests that edit the file by hand call this).
static func invalidate() -> void:
	_cache_path = ""
## Lab only: SHARDFALL_FEATURES_OFF=spies,bunkers forces those ids off for one run without
## touching the player's features.json. Empty in normal play.
## Switches that stay off until the player turns them on (F4 shows them as off).
const DEFAULT_OFF := ["flash_cues", "power_bar_status", "battle_exact", "mission_memory", "director_strong", "reputation", "supply", "officer_stories",
	"daynight", "heavy_fog", "one_commander", "auto_turrets"]   # Tim 2026-12-30: reduced visibility adds nothing to the game
## Tim 2026-12-26: Standard is the core game (officers, supply, ground). Random extras belong to Chaos; a level built
## around one keeps it. The officer stories hang on one switch. FORCE ON in F4 still turns on any single one.
const CHAOS_ONLY := {"events": [], "illness": [], "phantom": [], "breakthrough": [], "unknowns": [8]}   # id -> levels that keep it
const STORIES := {"prisoners": true, "allegations": true, "conscience": true, "officer_conscience": true, "choicepoints": true, "reputation": true}
static var FORCED_ON: PackedStringArray = OS.get_environment("SHARDFALL_FEATURES_ON").split(",", false)   # tests
static var FORCED_OFF: PackedStringArray = OS.get_environment("SHARDFALL_FEATURES_OFF").split(",", false)
## States and disables as they were when the current game started (never changes mid-game).
static var _snap := {}
static var _snap_loaded := false


static func feature_of(kind: String) -> String:
	for id in REGISTRY:
		if kind in REGISTRY[id]["kinds"]:
			return id
	return ""


## True if the feature exists in this game. Unknown ids count as on.
static func on(id: String) -> bool:
	if not REGISTRY.has(id):
		return true
	if id in FORCED_OFF:
		return false
	if not _snap_loaded:
		snapshot()
	# Hot path (called many times per unit per tick): no temporary {} allocations, and no memo,
	# because tests and savegame edit _snap in place.
	var states = _snap.get("states")
	var st: String = states.get(id, "auto") if states != null else "auto"
	if st == "off":
		return false
	if st == "on" or id in FORCED_ON:
		return true
	if CHAOS_ONLY.has(id) and _snap.get("preset", "standard") != "chaos" and not LevelsScript.chosen in CHAOS_ONLY[id]:
		return false
	if STORIES.has(id) and not on("officer_stories"):
		return false
	if id in DEFAULT_OFF:
		return false
	var dis = _snap.get("disabled")
	return dis == null or not dis.has(id)


static func kind_on(kind: String) -> bool:
	var id := feature_of(kind)
	return id == "" or on(id)


## Call at game start: freezes the switches for the whole game.
static func snapshot() -> void:
	_snap = load_state()
	var p := effective_preset()
	if p != preset():
		# Tutorial level: Classic for this game only; the saved preset is untouched.
		_apply_preset(_snap, p)
	_snap_loaded = true


static func load_state() -> Dictionary:
	var path := dir + "features.json"
	var now := Time.get_ticks_msec()
	if path != _cache_path:
		_cache = {}
		_cache_path = path
		_cache_mtime = -2
		_cache_check_ms = -1000000
	if now - _cache_check_ms >= 1000:
		_cache_check_ms = now
		var mt := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else -1
		if mt != _cache_mtime:
			var parsed = _read_or_null(path)
			# A missing file is a valid empty state; an empty or half-written one keeps the last good copy.
			if parsed != null:
				_cache = parsed
				_cache_mtime = mt
			elif mt == -1:
				_cache = {}
				_cache_mtime = mt
	var d: Dictionary = _cache.duplicate(true)
	if not d.has("states"):
		d["states"] = {}
	if not d.has("disabled"):
		d["disabled"] = {}
	return d


static func save_state(d: Dictionary) -> void:
	var path := dir + "features.json"
	_write(path, d)
	_cache = d.duplicate(true)
	_cache_path = path
	_cache_mtime = FileAccess.get_modified_time(path)
	_cache_check_ms = Time.get_ticks_msec()


## Player override: "auto", "on" or "off". Applies from the next game.
static func set_state(id: String, st: String) -> void:
	var d := load_state()
	d["states"][id] = st
	save_state(d)


## Difficulty (Job change #62): 0 Easy, 1 Normal, 2 Hard. Stored in features.json; SHARDFALL_DIFFICULTY=0-2 overrides.
## It only narrows the enemy's intelligence roll (see AiScript.roll_intel); no resource or vision cheats.
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]


static func difficulty() -> int:
	var e := OS.get_environment("SHARDFALL_DIFFICULTY")
	if e != "":
		return clampi(int(e), 0, 2)
	return clampi(int(load_state().get("difficulty", 1)), 0, 2)


static func set_difficulty(v: int) -> void:
	var d := load_state()
	d["difficulty"] = clampi(v, 0, 2)
	save_state(d)


## Autosave (#151): "off" (default) / "phase" (at bunker phase changes) / "timed" (every 5 minutes). Only the player sets it.
const AUTOSAVE_MODES := ["off", "phase", "timed"]


static func autosave() -> String:
	var e := OS.get_environment("SHARDFALL_AUTOSAVE")
	if e in AUTOSAVE_MODES:
		return e
	var v := str(load_state().get("autosave", "off"))
	return v if v in AUTOSAVE_MODES else "off"


static func set_autosave(v: String) -> void:
	var d := load_state()
	d["autosave"] = v
	save_state(d)


static func next_autosave(cur: String) -> String:
	return AUTOSAVE_MODES[(AUTOSAVE_MODES.find(cur) + 1) % AUTOSAVE_MODES.size()]


## Testing mode (#151): every save goes to user://testing-saves/, never the normal folder. SHARDFALL_TESTING=1 forces it on.
static func testing() -> bool:
	if OS.get_environment("SHARDFALL_TESTING") == "1":
		return true
	return bool(load_state().get("testing", false))


static func set_testing(v: bool) -> void:
	var d := load_state()
	d["testing"] = v
	save_state(d)


## UI scale (Job change #63 step 1): 1.0 / 1.25 / 1.5 / 2.0, stored in features.json, applied to the window at start.
## SHARDFALL_UI_SCALE overrides. Larger text and buttons for small or high-resolution screens.
const UI_SCALES := [1.0, 1.25, 1.5, 2.0]


static func ui_scale() -> float:
	var e := OS.get_environment("SHARDFALL_UI_SCALE")
	if e != "":
		return clampf(float(e), 0.75, 3.0)
	return clampf(float(load_state().get("ui_scale", 1.0)), 0.75, 3.0)


static func set_ui_scale(v: float) -> void:
	var d := load_state()
	d["ui_scale"] = v
	save_state(d)


static func next_ui_scale(cur: float) -> float:
	for i in UI_SCALES.size():
		if absf(UI_SCALES[i] - cur) < 0.01:
			return UI_SCALES[(i + 1) % UI_SCALES.size()]
	return 1.0


## Colourblind palette + minimap shapes (#63 step 2). Applies to units/buildings created after the change.
static func colourblind() -> bool:
	var e := OS.get_environment("SHARDFALL_COLOURBLIND")
	if e != "":
		return e == "1"
	return bool(load_state().get("colourblind", false))


static func set_colourblind(v: bool) -> void:
	var d := load_state()
	d["colourblind"] = v
	save_state(d)


## End-of-level fanfare (Job change #105 step 5). "on" = banner + cue, "quiet" = banner only, "off" = neither.
const FANFARE_MODES := ["on", "quiet", "off"]


static func fanfare() -> String:
	var v := str(load_state().get("fanfare", "on"))
	return v if v in FANFARE_MODES else "on"


static func set_fanfare(v: String) -> void:
	var d := load_state()
	d["fanfare"] = v
	save_state(d)


static func next_fanfare(cur: String) -> String:
	var i := FANFARE_MODES.find(cur)   # unknown value -> -1 -> wraps to "on"
	return FANFARE_MODES[(i + 1) % FANFARE_MODES.size()]


## Terrain look (Job change #103 step 5). "3d" = relief terrain (default), "flat" = the old plane, for slow PCs.
## Step 5 only stores the choice; the drawing change comes in later steps.
const TERRAIN_MODES := ["3d", "flat"]


static func terrain_look() -> String:
	var v := str(load_state().get("terrain_look", "3d"))
	return v if v in TERRAIN_MODES else "3d"


static func set_terrain_look(v: String) -> void:
	var d := load_state()
	d["terrain_look"] = v
	save_state(d)


static func next_terrain_look(cur: String) -> String:
	var i := TERRAIN_MODES.find(cur)   # unknown value -> -1 -> wraps to "3d"
	return TERRAIN_MODES[(i + 1) % TERRAIN_MODES.size()]


## Art look (Job change #122). "classic" = the original models (default); "new" = the upgraded CC-BY packs.
## Only changes models built after the switch; units already on the map keep their look.
const ART_MODES := ["classic", "new"]


static func art_look() -> String:
	var v := str(load_state().get("art_look", "classic"))
	return v if v in ART_MODES else "classic"


static func set_art_look(v: String) -> void:
	var d := load_state()
	d["art_look"] = v
	save_state(d)


static func next_art_look(cur: String) -> String:
	var i := ART_MODES.find(cur)   # unknown value -> -1 -> wraps to "classic"
	return ART_MODES[(i + 1) % ART_MODES.size()]


## Game feel (#156): strength of display-only feedback (camera shake, +$ floats, selection pulse). Never touches the sim.
const FEEL_MODES := ["off", "light", "full"]


static func feel() -> String:
	var v := str(load_state().get("game_feel", "full"))
	return v if v in FEEL_MODES else "full"


static func feel_scale() -> float:
	return {"off": 0.0, "light": 0.5, "full": 1.0}[feel()]


static func set_feel(v: String) -> void:
	var d := load_state()
	d["game_feel"] = v
	save_state(d)


static func next_feel(cur: String) -> String:
	return FEEL_MODES[(FEEL_MODES.find(cur) + 1) % FEEL_MODES.size()]


## Hover info (Job change #104 option). "tag" = name tag after a short rest (default), "off" = none.
## A "panel only" mode is not built yet (it needs the right-panel info area).
const HOVER_MODES := ["tag", "off"]


static func hover_mode() -> String:
	var v := str(load_state().get("hover_mode", "tag"))
	return v if v in HOVER_MODES else "tag"


static func set_hover_mode(v: String) -> void:
	var d := load_state()
	d["hover_mode"] = v
	save_state(d)


static func next_hover_mode(cur: String) -> String:
	var i := HOVER_MODES.find(cur)   # unknown value -> -1 -> wraps to "tag"
	return HOVER_MODES[(i + 1) % HOVER_MODES.size()]


## Heavy-fog look (Job change #101 step 3). "patchy" = soft fog banks on the ground (default),
## "classic" = the older plain heavy haze with no banks. Visual only: the sim never reads it.
const FOG_LOOKS := ["patchy", "classic"]


static func fog_look() -> String:
	var v := str(load_state().get("fog_look", "patchy"))
	return v if v in FOG_LOOKS else "patchy"


static func set_fog_look(v: String) -> void:
	var d := load_state()
	d["fog_look"] = v
	save_state(d)


static func next_fog_look(cur: String) -> String:
	var i := FOG_LOOKS.find(cur)   # unknown value -> -1 -> wraps to "patchy"
	return FOG_LOOKS[(i + 1) % FOG_LOOKS.size()]


## Presets (Job change #94): one choice sets many switches at once.
## Classic = original rules only; Standard = the core game (the default); Chaos = everything built, events High.
## Tutorial levels (TUTORIAL_LEVELS) always run Classic, for that game only.
const PRESET_NAMES := ["classic", "standard", "chaos"]
const PRESET_INFO := {
	"classic": "Classic: original rules only. No events, surprises, illness, weather or recap.",
	"standard": "Standard: the core game. Officers, ground, weather, surprise attacks.",
	"chaos": "Chaos: everything built, with events High and the officer stories.",
}
## Switches that Classic turns off. Later systems join this list as they are built.
const CLASSIC_OFF := ["allegations", "director", "events", "surprise", "illness", "weather", "mud", "phantom", "recap"]
const PRESET_EVENTS := {"classic": "off", "standard": "low", "chaos": "high"}
## Events multiplier per level (events.gd uses it in normal play; tests keep events at 0 unless the env is set).
const EVENT_MULT := {"off": 0.0, "low": 0.5, "normal": 1.0, "high": 2.0}
const TUTORIAL_LEVELS := [1, 2, 3]   # First Steps, Keep the Lights On, Iron


## The saved preset name (default Standard).
static func preset() -> String:
	var p := str(load_state().get("preset", "standard"))
	return p if p in PRESET_NAMES else "standard"


## "classic"/"standard"/"chaos" when every switch matches that preset, else "custom".
static func preset_status() -> String:
	var d := load_state()
	var p := preset()
	for id in REGISTRY:
		if d["states"].get(id, "auto") != _preset_state(p, id):
			return "custom"
	if str(d.get("events_level", PRESET_EVENTS[p])) != PRESET_EVENTS[p]:
		return "custom"
	return p


static func preset_info() -> String:
	var s := preset_status()
	if s == "custom":
		return "Custom: some switches differ from the %s preset." % preset().capitalize()
	return PRESET_INFO[s]


static func next_preset() -> String:
	var i := PRESET_NAMES.find(preset())
	return PRESET_NAMES[(i + 1) % PRESET_NAMES.size()]


## Sets every switch to the preset (overwrites FORCE ON/OFF choices). Applies from the next game.
static func set_preset(p: String) -> void:
	var d := load_state()
	d["preset"] = p
	_apply_preset(d, p)
	save_state(d)


static func _preset_state(p: String, id: String) -> String:
	if p == "chaos" and id == "officer_stories":
		return "on"
	return "off" if (p == "classic" and id in CLASSIC_OFF) else "auto"


static func _apply_preset(d: Dictionary, p: String) -> void:
	for id in REGISTRY:
		d["states"][id] = _preset_state(p, id)
	d["events_level"] = PRESET_EVENTS[p]


## The preset the next game really uses: tutorial levels force Classic.
static func effective_preset() -> String:
	if LevelsScript.chosen in TUTORIAL_LEVELS:
		return "classic"
	return preset()


## Events multiplier for the running game (from the frozen snapshot).
static func events_mult() -> float:
	if not _snap_loaded:
		snapshot()
	return EVENT_MULT.get(str(_snap.get("events_level", PRESET_EVENTS["standard"])), 1.0)


static func state_of(id: String) -> String:
	return load_state()["states"].get(id, "auto")


## One line for the menu: "Steward notes: N features switched off".
static func notes_line() -> String:
	var off := 0
	var d := load_state()
	for id in REGISTRY:
		if d["states"].get(id, "auto") == "off" or (d["states"].get(id, "auto") == "auto" and d["disabled"].has(id)):
			off += 1
	return "Steward notes: %d feature%s switched off" % [off, "" if off == 1 else "s"]


## Plain-English verdict for one feature in one game. rec = {used, loss_caused, loss_total}.
## Returns {"v": "adds"|"neutral"|"detracts", "why": String}.
static func verdict(rec: Dictionary) -> Dictionary:
	var used: int = rec.get("used", 0)
	var caused: int = rec.get("loss_caused", 0)
	var total: int = rec.get("loss_total", 0)
	if used == 0 and caused == 0:
		return {"v": "neutral", "why": "never used in this game"}
	if total >= MIN_LOSSES and float(caused) / float(total) > DOMINANT_SHARE:
		return {"v": "detracts", "why": "numbers suggest it caused %d%% of all losses (%d of %d)" % [int(100.0 * caused / total), caused, total]}
	return {"v": "adds", "why": "used %d times, %d of %d losses" % [used, caused, total]}


## Add one finished game. games_rec = {feature_id: {used, loss_caused, loss_total}}.
## Appends to telemetry, then runs the steward. Returns the list of ids switched off by this call.
static func record_game(games_rec: Dictionary, date: String) -> Array:
	var tel: Array = _read(dir + "telemetry.json", {"games": []}).get("games", [])
	var row := {}
	for id in REGISTRY:
		row[id] = verdict(games_rec.get(id, {}))
	tel.append(row)
	while tel.size() > KEEP_GAMES:
		tel.pop_front()
	_write(dir + "telemetry.json", {"games": tel})
	return steward(tel, date)


## The steward: a feature in AUTO state with the same DETRACTS verdict in the last STREAK games gets disabled.
static func steward(tel: Array, date: String) -> Array:
	var d := load_state()
	var done := []
	if tel.size() < STREAK:
		return done
	for id in REGISTRY:
		if d["states"].get(id, "auto") != "auto" or d["disabled"].has(id):
			continue
		var bad := true
		var why := ""
		for i in range(tel.size() - STREAK, tel.size()):
			var v: Dictionary = tel[i].get(id, {"v": "neutral"})
			if v["v"] != "detracts":
				bad = false
				break
			why = v.get("why", "")
		if bad:
			d["disabled"][id] = {"date": date, "reason": why, "games": STREAK}
			done.append(id)
			_log("## %s - %s switched off\nReason: %s in each of the last %d games.\nUndo: set it to FORCE ON in the Features screen (F4) or edit features.json.\n" \
				% [date, REGISTRY[id]["name"], why, STREAK])
	if not done.is_empty():
		save_state(d)
	return done


## For the Features screen: id, name, state, last verdict text, disabled reason.
static func rows() -> Array:
	var d := load_state()
	var tel: Array = _read(dir + "telemetry.json", {"games": []}).get("games", [])
	var out := []
	for id in REGISTRY:
		var last: Dictionary = tel[-1].get(id, {}) if not tel.is_empty() else {}
		var dis: Dictionary = d["disabled"].get(id, {})
		out.append({"id": id, "name": REGISTRY[id]["name"], "state": d["states"].get(id, "auto"),
			"verdict": last.get("v", "no data"), "why": dis.get("reason", last.get("why", "")), "disabled": not dis.is_empty()})
	return out


static func _log(text: String) -> void:
	var p := dir + "steward-log.md"
	var old := ""
	if FileAccess.file_exists(p):
		old = FileAccess.get_file_as_string(p)
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(old + text + "\n")


## Parsed dictionary, or null when the file is missing, empty, half written or not an object. Never prints.
static func _read_or_null(path: String):
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges() == "":
		return null
	var j := JSON.new()
	if j.parse(text) != OK or not (j.data is Dictionary):
		return null
	return j.data


static func _read(path: String, fallback: Dictionary) -> Dictionary:
	var v = _read_or_null(path)
	return v if v != null else fallback.duplicate(true)


## Atomic: write a temp file, then rename over the real one, so a reader never sees half a file.
static func _write(path: String, d: Dictionary) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
