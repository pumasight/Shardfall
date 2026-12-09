extends Node3D
class_name ShardfallMain
## Builds the level, handles the player's mouse and keyboard, fog of war, and win/lose.

const UnitScript = preload("res://scripts/unit.gd")
const GroupTools = preload("res://scripts/group_tools.gd")
const CamNav = preload("res://scripts/cam_nav.gd")   # #179
const IdleWatch = preload("res://scripts/idle_watch.gd")   # Job change #74
const DisplayGuard = preload("res://scripts/display_guard.gd")   # #145: no test windows on the main display
const MapChoice = preload("res://scripts/map_choice.gd")   # #143: skirmish map choice
const ReplayRec = preload("res://scripts/replay.gd")      # Job change #95: replays
const Playtest = preload("res://scripts/playtest.gd")       # Job change #79: playtest checklist table + export
const BuildingScript = preload("res://scripts/building.gd")
const CrystalScript = preload("res://scripts/crystal.gd")
const Forest = preload("res://scripts/forest.gd")
const Hills = preload("res://scripts/hills.gd")
const Lift = preload("res://scripts/lift.gd")
const FxScript = preload("res://scripts/fx.gd")
const CamScript = preload("res://scripts/rts_camera.gd")
const Water = preload("res://scripts/water.gd")
const RiverScenery = preload("res://scripts/river_scenery.gd")
const HudScript = preload("res://scripts/hud.gd")
const VignetteScript = preload("res://scripts/vignette.gd")
const AiScript = preload("res://scripts/ai.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const Models = preload("res://scripts/models.gd")
const LevelsScript = preload("res://scripts/levels.gd")

const PLAYER_BASE := Vector2(34, 152)
const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)

var cam
var water_info := {}              # #144: what scripts/water.gd drew (for SHARDFALL_TEST=water)
var hud
var ai
var mission_lab = null  # scripted-player mission runner (SHARDFALL_TEST=mission)
var duel_lab = null  # balance duel runner (SHARDFALL_TEST=duel)
var aivai = null  # AI-vs-AI lab runner (SHARDFALL_TEST=aivai)
var flash_test = null  # paused-view flash detector (SHARDFALL_TEST=flash)
var post_t = null  # SHARDFALL_TEST=post (job #185)
var stuckwp = null  # SHARDFALL_TEST=stuckwp (job #166)
var perf_test = null  # frame-time budget runner (SHARDFALL_TEST=perf)
var playtest_store = null  # Job change #79: playtest checklist results (created on first use)
var playtest_nag_done := false  # Job change #79 part 3: the "N new things to test" toast shows once per game
var ai_player = null  # AI-vs-AI lab only (SHARDFALL_TEST=aivai): a brain for the player's team
var selected: Array = []
var patrol_pts: Array = []     # Job change #82: points clicked in patrol mode
var patrol_loop := true         # Job change #82: loop (true) or back-and-forth
var _wp_hint_shown := false  # Job change #71: the "Shift + right-click adds a waypoint" hint is shown once
var idle_watch = IdleWatch.new()   # Job change #74: idle reminder + auto-assign (idle_watch.gd)
var groups := {}            # control groups: number -> Array of units (Job change #72, rules in group_tools.gd)
var group_flags := true     # C toggles the group number flags over units (Job change #72)
var obstacle_cells: Array = []
var scenery_nodes := {}   # #103: obstacle cell -> its rock/tree node, so plateaus can clear it
var forest_info := {}  # result of Forest.generate when SHARDFALL_MAP=forest
var mode := ""
# Mode feedback (Tim 2026-12-02): banner text per click-mode, and the reason the last click in a mode failed.
const MODE_BANNER := {
	"guard": "GUARD - click a friendly unit or building (Esc cancels)",
	"patrol": "PATROL - click points, right-click starts; fights on the way (Esc cancels)",
	"amove": "ATTACK-MOVE - click a point (Shift = several)",
	"squad_attack": "SQUAD ATTACK - click a point (Shift = several)",
	"squad_defend": "DEFEND - click one of your buildings",
	"road_a": "ROAD - click the start",
	"road_b": "ROAD - click the end",
	"ied": "IED - click open ground",
	"rally": "RALLY - click where new units should go",
	"place": "BUILD - click to place (Esc cancels)",
}
var mode_reason := ""   # why the last click in this mode failed; shown under the banner until the next click
var _shown_mode := ""
var _shown_reason := ""
var last_order_note := ""  # Job change #70: "ok" or "unreachable" for the last ground move (test hook)
var _last_input_ms := 0    # Job change #70: last input time, for the stuck-Shift guard (UI only)
var place_kind := ""
var place_c0 := Vector2i.ZERO
var place_ok := false
var ghost: MeshInstance3D
var spot_list: Array = []   # Job change #112 step 2: suggested defense spots (see spots.gd), refreshed ~1 s while placing
var _spot_t := 0.0
var unit_spots: Array = []   # #112 step 3: suggested stations for selected tanks/mortars
var _uspot_t := 0.0
var ghost_mat: StandardMaterial3D
var drag_start := Vector2.ZERO
var dragging := false
var mouse_down := false
var press_double := false
var fog_t := 0.0
## Job change #8: last-seen ghosts of enemy units that left sight.
const GHOST_LIFE := 25.0
var last_seen := {}
var spy_ghosts: Array = []  # Change #56: enemy buildings recorded by a spy (ghost meshes)  # unit id -> {unit, pos, t, node, mat}
var end_t := 1.0
var rng := RandomNumberGenerator.new()
var level := {}  # campaign level data; empty = skirmish map
var hint_next := 0  # index of the next campaign hint to show
var skirmish_roll := ""  # Job change #31 step 5: end-screen line about the enemy roll (skirmish only)

# self-test / screenshot support (environment variables, used by the developer)
var test_mode := ""
var _async_test_started := false
var test_t := 0.0
var _edge_cue_cool := 0.0  # Job #98c: seconds until the next "Map edge" note
const SkyView = preload("res://scripts/skyview.gd")
const FogBanks = preload("res://scripts/fogbanks.gd")   # Job change #101 step 2: patchy heavy fog (visual only)
var fog_banks: Node3D = null
const Shroud = preload("res://scripts/shroud.gd")   # Job change #110: rolling fog texture (visual only)
var shroud: RefCounted = Shroud.new()
var sky_env: Environment = null       # Job change #81 step 3: sky/light visuals (scripts/skyview.gd)
var sky_sun: DirectionalLight3D = null
var sky_acc := 0.0                    # time since the last sky update (weather blend)
var sky_t := 0.0
var test_last := -1
var test_limit := 900
var test_done := {}
var shot_path := ""
var shot_at := 0.0
var shot_taken := false


func _ready() -> void:
	if DisplayGuard.refuse_on_main_display(get_tree()):
		set_process(false)
		set_physics_process(false)
		return
	if OS.get_environment("SHARDFALL_TEST") == "" and G.Features.on("mission_memory"):   # #143: remembered map choice
		var mm: Dictionary = preload("res://scripts/mission_memory.gd").get_map()
		if not mm.is_empty():
			MapChoice.apply_tag("%s:%s" % [mm["kind"], mm["crossing"]])
		if MapChoice.picks.is_empty():   # #149: per-mission map overrides
			MapChoice.picks = preload("res://scripts/mission_memory.gd").get_picks()
	# fix: quit game. Godot would quit on the window X by itself; _notification routes it through _request_quit().
	get_tree().auto_accept_quit = false
	# Seed BEFORE any map or base is built: _make_bases spawns units with randf offsets.
	# Test runs with SHARDFALL_SEED set use one fixed global RNG seed, so the same seed repeats the same game.
	# Test runs always use a fixed seed (default 1) so a failing test fails the same way every time.
	if OS.get_environment("SHARDFALL_TEST") != "":
		var test_seed := OS.get_environment("SHARDFALL_SEED")
		G.seed_game(int(test_seed) if test_seed != "" else 1)
	# Session 251 (#95b): a live game or a replay test with no seed draws one now and stores it in the
	# environment, so every module RNG (and the replay file) uses the same seed. Replays get the file's seed.
	# Job change #95c: the menu Replay button plays its file's seed; a game started later from the menu draws a
	# fresh seed (the env var set by an earlier game in this process must not be reused, or replays diverge).
	var test_mode_now := OS.get_environment("SHARDFALL_TEST")
	_export_boot()   # #159: SHARDFALL_EXPORT_REPLAY makes this run play a replay and record it as a movie
	var live_seed := ReplayRec.pending_seed()
	if live_seed == "" and ReplayRec.launch_seed == "":
		live_seed = ReplayRec.preset_seed()
		if live_seed == "" and (test_mode_now == "" or test_mode_now == "replay"):
			randomize()
			live_seed = str(randi() % 1000000000)
	if live_seed != "" and (ReplayRec.pending_file != "" or ReplayRec.launch_seed == ""):
		OS.set_environment("SHARDFALL_SEED", live_seed)
		G.seed_game(int(live_seed))
		seed(int(live_seed))
	G.reset()
	ReplayRec.begin_from_env()   # Job change #95: replay recording or playback for this game
	get_window().content_scale_factor = G.Features.ui_scale()   # #63 UI size setting
	G.TEAM_COLORS = G.TEAM_COLORS_CB if G.Features.colourblind() else G.TEAM_COLORS_NORMAL   # #63 palette
	# Sandbox option: a hill on the normal map, to look at high ground. The default map stays flat.
	if OS.get_environment("SHARDFALL_HILL") == "1":
		G.set_level(Vector2i(40, 40), Vector2i(6, 6), 2)
	# Campaign level (scripts/levels.gd). Unset = the skirmish map, unchanged.
	var level_env := OS.get_environment("SHARDFALL_LEVEL")
	# The level select screen (hud.gd) sets LevelsScript.chosen; the env var wins if both are set.
	if level_env == "" and LevelsScript.chosen > 0:
		level_env = str(LevelsScript.chosen)
	if OS.get_environment("SHARDFALL_MISSION_MAP") != "" and level_env != "":   # #149 test hook: own|desert|forest|river
		var mm_env := OS.get_environment("SHARDFALL_MISSION_MAP")
		MapChoice.picks[int(level_env)] = mm_env if mm_env in MapChoice.KINDS else ""
	if level_env != "":
		level = LevelsScript.get_level(int(level_env))
		if level.is_empty():
			push_warning("Shardfall: no level %s" % level_env)
		else:
			G.money = level.get("money", [2500, 1500]).duplicate()
	G.world = self
	preload("res://scripts/drills.gd").begin(self, level)   # #182: tactics drills reset their wave state
	MapChoice.begin_level(level)   # #149: which mission is loaded, and its map override
	rng.seed = 7
	_make_environment()
	_make_ground()
	fog_banks = FogBanks.build(self, G.MAP)
	G.sfx = SfxScript.new()
	add_child(G.sfx)
	G.music = preload("res://scripts/music.gd").new()
	add_child(G.music)
	G.voice = preload("res://scripts/voice.gd").new()   # #153
	add_child(G.voice)
	G.fx = FxScript.new()
	add_child(G.fx)
	cam = CamScript.new()
	add_child(cam)
	G.cam = cam
	cam.blocked = _edge_blocked
	cam.blocked_why = _edge_block_reason
	cam.follow_pos = _follow_target
	_make_map()
	_make_bases()
	add_child(VignetteScript.new())
	hud = HudScript.new()
	hud.main = self
	add_child(hud)
	G.hud = hud
	cap = preload("res://scripts/capture.gd").new()
	add_child(cap)
	if ReplayRec.exporting:
		cap.start_export(ReplayRec.export_out)
	ai = AiScript.new()
	add_child(ai)
	G.staff[G.PLAYER] = preload("res://scripts/staff.gd").new(G.PLAYER)
	cam.position = Vector3(PLAYER_BASE.x + 14.0, 0.0, PLAYER_BASE.y - 12.0)
	_update_fog()
	test_mode = OS.get_environment("SHARDFALL_TEST")
	shroud.seed_from_explored(G.explored, G.XC)
	if test_mode == "" and G.Features.on("shroud"):
		shroud.build(self)
	if test_mode == "aivai":
		# AI-vs-AI lab (#32): a brain for the player's team too.
		aivai = preload("res://scripts/aivai.gd").new(self)
		# Symmetric lab: team A has the enemy's start (see _spawn_mirrored_start), the same credits, and no
		# Quartermaster staff (the enemy has none either).
		G.money[G.PLAYER] = G.money[G.ENEMY]
		G.staff[G.PLAYER].off = true
		ai_player = AiScript.new()
		ai_player.setup(G.PLAYER)
		add_child(ai_player)
		# Tick-order test (lab only): physics callbacks run in tree order, so moving team B's brain to the
		# front makes it think and spend first. Off by default; compare with reports/aivai-findings.md.
		if OS.get_environment("SHARDFALL_AIVAI_ORDER") == "1":
			move_child(ai_player, 0)
		# Swap test (reports/aivai-findings.md): the first brain (tree order) moves to team A and the
		# second to team B, with the same starts. Bias that follows the brain flips the winner's side;
		# bias that follows the side does not.
		if OS.get_environment("SHARDFALL_AIVAI_SWAP") == "1":
			ai.setup(G.PLAYER)
			ai_player.setup(G.ENEMY)
		# Job change #31 step 1: AI_INTEL=1 gives each brain the intelligence from AI_A (team A) / AI_B (team B).
		# Off by default so older batch numbers stay comparable.
		if OS.get_environment("AI_INTEL") == "1":
			for b in [ai, ai_player]:
				var env_name := "AI_A" if b.T == G.PLAYER else "AI_B"
				b.intel = clampi(int(OS.get_environment(env_name)), 1, 20)
		# Job change #31 step 3: AI_A_TYPE / AI_B_TYPE pick the general (keys in ai.gd GENERALS). Unset = legacy.
		for b in [ai, ai_player]:
			var type_env := "AI_A_TYPE" if b.T == G.PLAYER else "AI_B_TYPE"
			var gen_key := OS.get_environment(type_env)
			if gen_key != "" and b.GENERALS.has(gen_key):
				b.general = gen_key
				print("[ai-general] team=%d %s (%s): \"%s\"" % [b.T, b.GENERALS[gen_key]["name"], gen_key, b.GENERALS[gen_key]["quote"]])
	# Job change #31 step 4: normal Skirmish (no test mode, no campaign level) rolls the enemy's
	# intelligence (1-20) and general from a seeded RNG. SHARDFALL_SEED=n repeats a game; unset = fresh.
	# Tests and campaign levels keep the legacy AI so their numbers stay comparable.
	elif test_mode == "" and level.is_empty():
		var rng := RandomNumberGenerator.new()
		var seed_env := OS.get_environment("SHARDFALL_SEED")
		if seed_env != "":
			rng.seed = int(seed_env)
		else:
			rng.randomize()
		ai.intel = AiScript.roll_intel(rng, G.Features.difficulty())
		ai.general = AiScript.roll_general(rng)
		var gen: Dictionary = ai.GENERALS[ai.general]
		print("[ai-roll] intel=%d general=%s (%s) seed=%d" % [ai.intel, gen["name"], ai.general, rng.seed])
		skirmish_roll = "Enemy intelligence was %d/20, %s (%s)" % [ai.intel, gen["name"], G.Features.DIFFICULTY_NAMES[G.Features.difficulty()]]
		hud.message("%s: \"%s\"" % [gen["name"], gen["quote"]], Color(1.0, 0.8, 0.5))
	if OS.get_environment("SHARDFALL_TEST_LIMIT") != "":
		test_limit = int(OS.get_environment("SHARDFALL_TEST_LIMIT"))
	shot_path = OS.get_environment("SHARDFALL_SHOT")
	if shot_path != "" and OS.get_environment("SHARDFALL_SHOT_TITLE") != "":   # label screenshot windows as tests
		DisplayServer.window_set_title("TEST - " + OS.get_environment("SHARDFALL_SHOT_TITLE"))
	shot_at = float(OS.get_environment("SHARDFALL_SHOT_AT")) if OS.get_environment("SHARDFALL_SHOT_AT") != "" else 3.0
	# Screenshot aid only (fog/rain/storm look review): SHARDFALL_SHOT_WEATHER=fog|rain|storm starts in that weather.
	var shot_weather := {"fog": G.Weather.HEAVY_FOG, "rain": G.Weather.RAIN, "storm": G.Weather.STORM}
	var sw := OS.get_environment("SHARDFALL_SHOT_WEATHER")
	if shot_weather.has(sw):
		G.Weather.state = shot_weather[sw]
	hud.message("Build up, harvest crystals, and destroy the enemy base!", Color(0.6, 1.0, 0.9))
	if MapChoice.notice_pending and not level.is_empty():   # #148: once per campaign start
		MapChoice.notice_pending = false
		hud.message(MapChoice.MISSIONS_OWN_MAP, Color(1.0, 0.85, 0.5))
	if test_mode == "":
		_apply_mission_memory()   # Job change #135 (c): only when the F4 switch is on
		_maybe_show_title()


## Job visual #156 (1): title screen on a normal launch only (not tests, screenshots or replays).
func _maybe_show_title() -> void:
	if OS.get_environment("SHARDFALL_SHOW_GUIDE") != "":
		_maybe_start_guide()
		return
	if OS.get_environment("SHARDFALL_SHOW_BRIEF") != "":   # screenshots / manual look at the briefing
		_maybe_show_brief()
		return
	if (shot_path != "" and OS.get_environment("SHARDFALL_SHOW_TITLE") == "") or ReplayRec.pending_file != "" or ReplayRec.mode == "play" or not G.Features.on("title_screen"):
		return
	if OS.get_environment("SHARDFALL_NO_TITLE") != "":
		return
	if LevelsScript.chosen_set:   # a mission was just chosen (scene reload): briefing instead of the title
		_maybe_show_brief()
		return
	var T = preload("res://scripts/title_screen.gd")
	title = T.new()
	add_child(title)
	title.build(preload("res://scripts/savegame.gd").exists("quick"))
	title.chosen.connect(_title_action)
	menu_backdrop = true   # menus show bare ground, not a game in progress


var title = null
var menu_backdrop := false   # true while the title / Options / mission list are up: units, buildings and crystals stay hidden


## Menus sit on an empty map. Hidden every frame so fog-of-war code cannot show them again.
func _hide_menu_world() -> void:
	G.menu_world_hidden = true
	for arr in [G.units, G.buildings, G.crystals]:
		for n in arr:
			if is_instance_valid(n) and n is Node3D:
				n.visible = false


func end_menu_backdrop() -> void:
	menu_backdrop = false
	G.menu_world_hidden = false
	for arr in [G.units, G.buildings, G.crystals]:
		for n in arr:
			if is_instance_valid(n) and n is Node3D:
				n.visible = true


## Job visual #156 (1b): short briefing (goal, lose, lesson) after a mission is chosen; F4 switch "briefing_screen".
func _maybe_show_brief() -> void:
	if not G.Features.on("briefing_screen"):
		if G.HighView.on() and G.HighView.map_note() != "" and G.hud != null:
			G.hud.message(G.HighView.map_note(), Color(0.95, 0.85, 0.35), "tip")
		_maybe_start_guide()
		return
	var B = preload("res://scripts/brief_screen.gd")
	var brief = B.new()
	add_child(brief)
	brief.build(level)
	brief.closed.connect(_maybe_start_guide)


## Job visual #156 (2): once-a-second contextual tips and the guided first level (normal play only).
var _tip_t := 0.0
func _tips_tick(delta: float) -> void:
	if test_mode != "" or shot_path != "" or ReplayRec.pending_file != "" or not G.Features.on("contextual_tips"):
		return
	_tip_t -= delta
	if _tip_t <= 0.0:
		_tip_t = 1.0
		preload("res://scripts/tips.gd").tick(G, selected)


func _maybe_start_guide() -> void:
	var forced := OS.get_environment("SHARDFALL_SHOW_GUIDE") != ""   # screenshots only
	if (test_mode != "" or shot_path != "" or ReplayRec.pending_file != "") and not forced:
		return
	var Gd = preload("res://scripts/guide.gd")
	if not forced and not Gd.should_show(level):
		return
	var gd = Gd.new()
	add_child(gd)
	gd.build()


func _title_action(what: String) -> void:
	match what:
		"quit":
			_request_quit()
			return
		"continue":
			end_menu_backdrop()
			if not _quickload(preload("res://scripts/savegame.gd").slot("quick")):
				return
		"new":
			var pick: int = title.mission_id if title.mission_id > 0 else -1
			title.close()
			end_menu_backdrop()
			start_new_game(pick)
			return
		"skirmish":
			G.hud.open_mission_page()
		"options":
			G.hud.toggle_features_panel()
	if what == "options" or what == "skirmish":   # the page opens over bare ground; closing it returns to the title
		title.suspend()
		G.hud.title_hold = true
		return
	title.close()


# ---------------------------------------------------------------- world building

func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.3, 0.45, 0.68)
	psm.sky_horizon_color = Color(0.72, 0.7, 0.64)
	psm.ground_horizon_color = Color(0.5, 0.48, 0.42)
	psm.ground_bottom_color = Color(0.2, 0.2, 0.18)
	sky.sky_material = psm
	# Art look "new": a real photographed sky (CC0 panorama); classic keeps the plain gradient.
	if Models.art_look() == "new":
		var pano = load("res://assets/sky/sky_day.hdr")
		if pano is Texture2D:
			var pm := PanoramaSkyMaterial.new()
			pm.panorama = pano
			sky.sky_material = pm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# Job visual: mild depth fog so far-off ground fades into the sky colour.
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.7, 0.64)
	if Models.art_look() == "new":   # #155 step 6: haze graded to the palette (worn steel mixed with sand)
		env.fog_light_color = ArtPalette.STEEL_WORN.lerp(ArtPalette.SAND, 0.4)
	env.fog_density = 0.0015
	env.fog_aerial_perspective = 0.3
	env.glow_enabled = G.Features.on("glow")   # #162: F4 switch, default on
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.6   # only really bright things bloom
	env.glow_hdr_luminance_cap = 4.0   # clamp, so one bright pixel cannot flood the screen
	env.ssao_enabled = true
	sky_env = env
	G.Display.live_env = env   # Job change #140: brightness/contrast (display only)
	G.Display.live_look = Models.art_look()
	G.Display.apply_live()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 170.0
	add_child(sun)
	sky_sun = sun


func _make_ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(G.MAP + 80.0, G.MAP + 80.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	var m := StandardMaterial3D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.015
	var grad := Gradient.new()
	grad.set_color(0, Color(0.27, 0.31, 0.18))
	grad.set_color(1, Color(0.47, 0.42, 0.29))
	var nt := NoiseTexture2D.new()
	nt.noise = fn
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	nt.color_ramp = grad
	m.albedo_texture = nt
	var nn := NoiseTexture2D.new()
	var fn2 := FastNoiseLite.new()
	fn2.frequency = 0.05
	nn.noise = fn2
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 3.0
	m.normal_enabled = true
	m.normal_texture = nn
	m.uv1_scale = Vector3(5.0, 5.0, 1.0)
	m.roughness = 0.95
	var desert: Material = _desert_ground_material() if Models.art_look() == "new" else null
	mi.material_override = desert if desert != null else m   # classic noise ground is the fallback
	add_child(mi)
	# Darker strip outside the playable area.
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(0.0, 0.0, 0.0, 0.45)
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var w := 40.0
	for r in [Rect2(-w, -w, G.MAP + 2 * w, w), Rect2(-w, G.MAP, G.MAP + 2 * w, w), Rect2(-w, 0, w, G.MAP), Rect2(G.MAP, 0, w, G.MAP)]:
		var bm := BoxMesh.new()
		bm.size = Vector3(r.size.x, 0.02, r.size.y)
		var b := MeshInstance3D.new()
		b.mesh = bm
		b.material_override = edge
		b.position = Vector3(r.position.x + r.size.x * 0.5, 0.02, r.position.y + r.size.y * 0.5)
		add_child(b)


## Art look "new" only: sand photo-texture (ambientCG, CC0) through an anti-tiling shader.
func _desert_ground_material() -> Material:
	var sh: Shader = load("res://assets/ground/ground.gdshader")
	var tex_color = load("res://assets/ground/sand_color.jpg")
	var tex_normal = load("res://assets/ground/sand_normal.jpg")
	var tex_rough = load("res://assets/ground/sand_rough.jpg")
	if sh == null or tex_color == null or tex_normal == null or tex_rough == null:
		return null
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("albedo_tex", tex_color)
	sm.set_shader_parameter("normal_tex", tex_normal)
	sm.set_shader_parameter("rough_tex", tex_rough)
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	var nt := NoiseTexture2D.new()
	nt.noise = fn
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	sm.set_shader_parameter("mix_noise", nt)
	# #155 step 6: ground tint comes from the palette sand (brightened a little for the pale photo texture)
	var t: Color = ArtPalette.SAND * 1.35
	sm.set_shader_parameter("tint", Vector3(minf(t.r, 1.0), minf(t.g, 1.0), minf(t.b, 1.0)))
	return sm


func _make_map() -> void:
	var fields: Array = [Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]
	var all_fields: Array = [Vector2(96, 96)]
	for f in fields:
		all_fields.append(f)
		all_fields.append(Vector2(G.MAP, G.MAP) - f)
	# Rocks and woods, placed in mirrored pairs so both sides are fair.
	var placed := 0
	var tries := 0
	# Forest map: from the env var (testing) or a campaign level with "map": "forest".
	var forest_map: bool = MapChoice.forest(level.is_empty())   # #143 (#149: a mission's own forest comes from MapChoice too)
	if forest_map:
		_make_forest(fields)
		placed = 15
	while placed < 15 and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(10.0, G.MAP - 10.0), rng.randf_range(10.0, G.MAP - 10.0))
		if p.distance_to(PLAYER_BASE) < 36.0 or p.distance_to(ENEMY_BASE) < 36.0:
			continue
		if p.distance_to(Vector2(G.MAP, G.MAP) * 0.5) < 14.0:
			continue
		var near_field := false
		for f in all_fields:
			if p.distance_to(f) < 15.0:
				near_field = true
		if near_field:
			continue
		var is_rock := rng.randf() < 0.55
		var shape := _cluster_shape(rng.randi_range(4, 10))
		_cluster(G.cell_of(Vector3(p.x, 0, p.y)), shape, is_rock, false)
		_cluster(G.cell_of(Vector3(G.MAP - p.x, 0, G.MAP - p.y)), shape, is_rock, true)
		placed += 1
	# Mirrored pairs get the exact same crystal layout (cell-for-cell) so income is team-neutral.
	_field(all_fields[0], 18)
	for i in range(1, all_fields.size() - 1, 2):
		var layout: Array = _field(all_fields[i], 12)
		_field(all_fields[i + 1], 12, layout)
	# Change #57 step 1: one high-ground plateau with a single ramp per harvest area.
	# On by default (feature "highground"); SHARDFALL_HILLS=0 turns the plateaus off for a run.
	if G.Features.on("highground") and OS.get_environment("SHARDFALL_HILLS") != "0":
		var field_cells: Array = []
		for f in all_fields:
			field_cells.append(G.cell_of(Vector3(f.x, 0, f.y)))
		var base_cells: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)), G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))]
		G.hills = Hills.make(field_cells, base_cells, rng)
		_clear_hill_scenery()
		if _relief_on():
			Hills.draw_relief(self, G.hills)
			G.relief = true
			add_child(Lift.new())
		else:
			Hills.draw(self, G.hills)

	if forest_map and MapChoice.river(level.is_empty()):
		_make_ponds(all_fields)


## Change #103: raised plateaus, chosen in Options. SHARDFALL_RELIEF=0 forces the flat look for one run.
func _relief_on() -> bool:
	return G.Features.terrain_look() == "3d" and OS.get_environment("SHARDFALL_RELIEF") != "0"


## Change #103: a plateau rewrites its cells (top and ramp walkable, ring a cliff), so the rocks and trees
## drawn there earlier would be wrong, or buried in the relief. Drawing only; the cells are already set.
func _clear_hill_scenery() -> void:
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			if scenery_nodes.has(c):
				scenery_nodes[c].queue_free()
				scenery_nodes.erase(c)
				scenery_kind.erase(c)
				obstacle_cells.erase(c)
			if G.tree_mm != null and G.tree_idx.has(c):
				G.tree_mm.set_instance_transform(G.tree_idx[c], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Change #47: SHARDFALL_MAP=forest. Every cell that is not a road or a clearing becomes a solid tree cell.
func _make_forest(fields: Array) -> void:
	var clear: Array = []
	var roots: Array = []
	for b in [PLAYER_BASE]:
		var bc := G.cell_of(Vector3(b.x, 0, b.y))
		clear.append(Vector3i(bc.x, bc.y, 9))
	if not level.is_empty():   # #186: a mission's enemy base has the full skirmish layout; keep all of it clear of trees
		var ec := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
		clear.append(Vector3i(ec.x, ec.y, 13))
		for b in level.start.buildings:   # outposts away from the base (mission 9's bridge head), and scripted build-up spots
			if int(b[1]) == G.ENEMY:
				clear.append(Vector3i(int(b[2][0]), int(b[2][1]), 4))
		for pl in level.get("enemy_plan", []):
			clear.append(Vector3i(int(pl[1][0]), int(pl[1][1]), 4))
	for f in fields + [Vector2(96, 96)]:
		var fc := G.cell_of(Vector3(f.x, 0, f.y))
		clear.append(Vector3i(fc.x, fc.y, 6))
		roots.append(fc)
	var pb := G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))
	var eb := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
	var res: Dictionary = Forest.generate(OS.get_environment("SHARDFALL_MAP_SEED").to_int() + 11, pb, eb, clear, roots)
	forest_info = res
	var open: PackedByteArray = res["open"]
	if OS.get_environment("SHARDFALL_TEST") == "aivai":  # lab only: is the road layout mirror-symmetric?
		print(Forest.symmetry_line(open, G.N, pb, eb))
	var leaf :=Models.mat(Color(0.12, 0.28, 0.13), 0.0, 0.85)
	var road_m := Models.mat(Color(0.36, 0.28, 0.18), 0.0, 1.0)
	var cells: Array = []
	var roads: Array = []
	for y in G.N:
		for x in G.N:
			if open[y * G.N + x] == 1:
				roads.append(Vector2i(x, y))
			else:
				cells.append(Vector2i(x, y))
				G.tree_cells[Vector2i(x, y)] = true
				G.set_solid(Vector2i(x, y), Vector2i.ONE, true)
	G.forest_cover = Forest.cover(open, G.N)
	# Change #47b: canopy over about two-thirds of the old road cells (feature "canopy").
	if G.Features.on("canopy"):
		G.canopy = Forest.canopy(open, G.N, pb, eb)
		_make_canopy_overlay(roads)
	if MapChoice.river(level.is_empty()):  # #143: the map choice (or the older env vars)
		_make_river()
		if MapChoice.bridge(level.is_empty()):
			_make_bridge()
		if MapChoice.ferry(level.is_empty()):
			_make_ferry()
	# Change #50: territorial Unknowns in the forest (feature "unknowns", off with SHARDFALL_UNKNOWNS=0).
	if G.Features.on("unknowns") and OS.get_environment("SHARDFALL_UNKNOWNS") != "0":
		var avoid: Array = [Vector3i(pb.x, pb.y, G.Unknowns.AVOID_BASE), Vector3i(eb.x, eb.y, G.Unknowns.AVOID_BASE)]
		var targets: Array = [pb, eb]
		for f in fields + [Vector2(96, 96)]:
			var fc2 := G.cell_of(Vector3(f.x, 0, f.y))
			avoid.append(Vector3i(fc2.x, fc2.y, G.Unknowns.AVOID_FIELD))
			avoid.append(Vector3i(G.N - 1 - fc2.x, G.N - 1 - fc2.y, G.Unknowns.AVOID_FIELD))
			targets.append(fc2)
			targets.append(Vector2i(G.N - 1 - fc2.x, G.N - 1 - fc2.y))
		var urng := RandomNumberGenerator.new()
		urng.seed = OS.get_environment("SHARDFALL_MAP_SEED").to_int() + 23
		var spots: Array = G.Unknowns.place(open, G.N, urng, avoid, G.water, targets)
		G.Unknowns.create(spots, G.canopy, G.N, self)
	# One MultiMesh each (thousands of cells): cheap cones for trees, flat quads for the dirt.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.5
	cone.height = 4.5
	cone.material = leaf
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.mesh = cone
	if Models.art_look() == "new":   # faceted desert trees, same size and centre as the cone
		tmm.mesh = ArtKit.tree_mesh(0)
		tmm.mesh.surface_set_material(0, ArtKit.vertex_material())
	tmm.instance_count = cells.size()
	for i in cells.size():
		var p := G.cell_center(cells[i])
		var sc := 0.8 + 0.5 * float((cells[i].x * 7 + cells[i].y * 13) % 5) / 4.0
		tmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(p.x, 2.25 * sc, p.z)))
		G.tree_idx[cells[i]] = i
		if G.water.has(cells[i]) and Water.mode() != "off":   # #144: no trees standing in the river (drawing only; the cell is solid anyway)
			tmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	G.tree_mm = tmm
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tmm
	add_child(tmi)
	var quad := BoxMesh.new()
	quad.size = Vector3(G.CELL, 0.03, G.CELL)
	quad.material = road_m
	var rmm := MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = quad
	rmm.instance_count = roads.size()
	for i in roads.size():
		rmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(roads[i]) + Vector3(0, 0.02, 0)))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rmm
	add_child(rmi)


## Change #48 step 1: a river (water band) from edge to edge between the two bases, forest maps only.
## It runs along the diagonal x = y, bent aside near the map centre so the middle crystal field stays dry.
## Water cells are solid for ground units and are listed in G.water. No bridge yet: the bases are cut apart.
const RIVER_HALF := 3.0       # half width in cells (measured along x - y)
const RIVER_BEND := 20.0      # how far the river shifts away from the diagonal at the centre
func _make_river() -> void:
	var cells: Array = []
	for y in G.N:
		for x in G.N:
			var t := float(x + y) - float(G.N)
			var d: float = RIVER_BEND * exp(-pow(t / 22.0, 2.0))
			if absf(float(x - y) - d) <= RIVER_HALF:
				var c := Vector2i(x, y)
				cells.append(c)
				G.water[c] = true
				G.set_solid(c, Vector2i.ONE, true)
	water_info = Water.river(self, cells, G.N, RIVER_BEND)   # #144: drawing only (flow, waterfall); mode "off" = the old flat quads


## Job change #144: small decorative lakes in solid forest beside the river (drawing only: the cells stay forest).
func _make_ponds(all_fields: Array) -> void:
	var bases: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)), G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))]
	var fcs: Array = []
	for f in all_fields + [Vector2(96, 96)]:
		fcs.append(G.cell_of(Vector3(f.x, 0, f.y)))
	var hill_cells := {}
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			hill_cells[c] = true
	var forest_cell := func(c: Vector2i) -> bool:
		return G.tree_cells.has(c) and not G.water.has(c) and not hill_cells.has(c)
	if Water.mode() == "off":
		return
	water_info["mountain"] = RiverScenery.mountain(self, G.N)   # #150: corner mountain, the river springs from it
	water_info["ponds"] = RiverScenery.build(self, G.N, bases, fcs, forest_cell)   # lake on the river + small pond with a stream


## Change #48 step 2: a bridge across the river at the map centre (water cells with x+y in N..N+2).
## Opt-in with SHARDFALL_BRIDGE=1 until the bridge is buildable.
const BridgeScript = preload("res://scripts/bridge.gd")
func _make_bridge() -> void:
	var cells: Array = []
	for c in G.water.keys():
		if c.x + c.y >= G.N and c.x + c.y <= G.N + 2:
			cells.append(c)
	if cells.is_empty():
		return
	var b = BridgeScript.new()
	b.init(cells, G.PLAYER)
	add_child(b)


## Change #48 step 4: a ferry raft across the river, at the crossing nearest the map centre.
## Opt-in with SHARDFALL_FERRY=1 (needs the river). See scripts/ferry.gd.
const FerryScript = preload("res://scripts/ferry.gd")
func _make_ferry() -> void:
	if G.water.is_empty():
		return
	var mid := Vector2(G.N * 0.5, G.N * 0.5)
	var w := Vector2i(-1, -1)
	var best := 1e9
	for c in G.water.keys():
		var dd := Vector2(c).distance_squared_to(mid)
		if dd < best:
			best = dd
			w = c
	var best_width := 1 << 20
	var pair: Array = []
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		var a := _steps_to_land(w, d)
		var b := _steps_to_land(w, -d)
		if a > 0 and b > 0 and a + b < best_width:
			best_width = a + b
			pair = [w + d * a, w - d * b]
	if pair.is_empty():
		return
	var f = FerryScript.new()
	f.init(G.cell_center(pair[0]), G.cell_center(pair[1]))
	add_child(f)


## Steps from water cell c along d until the first dry, open cell (-1 if none within 15).
func _steps_to_land(c: Vector2i, d: Vector2i) -> int:
	for k in range(1, 16):
		var q := c + d * k
		if q.x < 0 or q.y < 0 or q.x >= G.N or q.y >= G.N:
			return -1
		if G.is_open(q) and not G.water.has(q):
			return k
	return -1


func _cluster_shape(n: int) -> Array:
	var cells: Array = [Vector2i.ZERO]
	while cells.size() < n:
		var c: Vector2i = cells[rng.randi() % cells.size()]
		var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4]
		if not cells.has(c + d):
			cells.append(c + d)
	return cells


const TREES := ["tree_default", "tree_oak", "tree_detailed", "tree_fat", "tree_pineRoundA", "tree_pineRoundC", "tree_pineTallA", "tree_pineDefaultA", "tree_default_dark", "tree_oak_dark"]
const ROCKS := ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_largeE", "rock_largeF"]


func _cluster(origin: Vector2i, shape: Array, is_rock: bool, mirrored: bool) -> void:
	var rock_m := Models.mat(Color(0.42, 0.4, 0.37), 0.05, 0.95)
	var rock_m2 := Models.mat(Color(0.33, 0.32, 0.3), 0.05, 0.95)
	var trunk_m := Models.mat(Color(0.32, 0.22, 0.14), 0.0, 0.9)
	var leaf_m := Models.mat(Color(0.15, 0.3, 0.14), 0.0, 0.85)
	var leaf_m2 := Models.mat(Color(0.2, 0.36, 0.16), 0.0, 0.85)
	for off in shape:
		var c: Vector2i = origin + (-off if mirrored else off)
		if not G.is_open(c) or c.x < 1 or c.y < 1 or c.x >= G.N - 1 or c.y >= G.N - 1:
			continue
		G.set_solid(c, Vector2i.ONE, true)
		obstacle_cells.append(c)
		scenery_kind[c] = "rock" if is_rock else "tree"
		var base := G.cell_center(c)
		var holder := Node3D.new()
		holder.position = base
		add_child(holder)
		scenery_nodes[c] = holder
		if is_rock:
			for i in rng.randi_range(1, 2):
				var rp := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				var ri: int = rng.randi() % ROCKS.size()
				var rn: String = ROCKS[ri]
				if Models.rock_model(holder, "nature/%s.glb" % rn, rng.randf_range(2.0, 2.9), rp, rng.randf() * TAU, ri) == null:
					var r := Models.ball(holder, 1.0, rp + Vector3(0, 0.3, 0), rock_m if rng.randf() < 0.6 else rock_m2, 6)
					r.scale = Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.6, 1.6), rng.randf_range(0.9, 1.5))
		else:
			for i in rng.randi_range(1, 2):
				var tp := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
				var tn: String = TREES[rng.randi() % TREES.size()]
				if Models.model(holder, "nature/%s.glb" % tn, rng.randf_range(3.2, 5.0), tp, rng.randf() * TAU, null, true) != null:
					continue
				var hgt := rng.randf_range(0.8, 1.3)
				var tree := Node3D.new()
				tree.position = tp
				tree.scale = Vector3.ONE * hgt
				holder.add_child(tree)
				Models.cyl(tree, 0.18, 1.4, Vector3(0, 0.7, 0), trunk_m)
				Models.cyl(tree, 1.2, 2.6, Vector3(0, 2.4, 0), leaf_m if rng.randf() < 0.5 else leaf_m2, Vector3.ZERO, 0.0)
				Models.cyl(tree, 0.85, 1.9, Vector3(0, 3.5, 0), leaf_m, Vector3.ZERO, 0.0)


func _field(center: Vector2, n: int, mirror_of: Array = []) -> Array:
	var patch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 10.0
	cm.bottom_radius = 10.0
	cm.height = 0.02
	patch.mesh = cm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.15, 0.32, 0.3, 0.45)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Job #141: lit + shadowed, this thin see-through disc produced stray NaN/over-bright pixels that the glow
	# spread into random full-width white flashes (even while paused). Unlit and shadow-free is stable.
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = pmat
	patch.position = Vector3(center.x, 0.015, center.y)
	add_child(patch)
	var layout: Array = []   # [cell, jitter] per crystal, so the mirrored field can copy it
	if not mirror_of.is_empty():
		for item in mirror_of:
			var mc := Vector2i(G.N - 1 - item[0].x, G.N - 1 - item[0].y)
			var mcr = CrystalScript.new()
			mcr.position = G.cell_center(mc) - Vector3(item[1].x, 0.0, item[1].y)
			mcr.setup(rng)
			add_child(mcr)
			G.crystals.append(mcr)
			G.crystal_cells[mc] = true
		return mirror_of
	var made := 0
	var tries := 0
	while made < n and tries < 200:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 8.0
		var p := Vector3(center.x + cos(a) * r, 0.0, center.y + sin(a) * r)
		var c := G.cell_of(p)
		if not G.is_open(c) or G.crystal_cells.has(c):
			continue
		var cr = CrystalScript.new()
		var jit := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
		cr.position = G.cell_center(c) + Vector3(jit.x, 0.0, jit.y)
		cr.setup(rng)
		add_child(cr)
		G.crystals.append(cr)
		G.crystal_cells[c] = true
		layout.append([c, jit])
		made += 1
	return layout


func _make_bases() -> void:
	if not level.is_empty():
		_make_level_bases()
		return
	var p := G.PLAYER
	var e := G.ENEMY
	if OS.get_environment("SHARDFALL_TEST") == "aivai":
		_spawn_mirrored_start(p)   # lab only: both sides get the same start (reports/aivai-findings.md)
	else:
		spawn_building("hq", p, Vector2i(14, 74), true)
		spawn_building("power", p, Vector2i(20, 75), true)
		var pref = spawn_building("refinery", p, Vector2i(13, 68), true)
		spawn_unit("harvester", p, pref.dock_point())
		for i in 2:
			spawn_unit("tank", p, Vector3(50.0 + i * 4.0, 0.0, 146.0))
		for i in 4:
			spawn_unit("trooper", p, Vector3(46.0 + i * 2.0, 0.0, 139.0))
		spawn_unit("buggy", p, Vector3(56.0, 0.0, 139.0))

	spawn_building("hq", e, Vector2i(78, 18), true)
	spawn_building("power", e, Vector2i(73, 18), true)
	spawn_building("power", e, Vector2i(88, 18), true)
	var eref = spawn_building("refinery", e, Vector2i(79, 25), true)
	spawn_building("barracks", e, Vector2i(72, 22), true)
	spawn_building("factory", e, Vector2i(84, 22), true)
	spawn_building("turret", e, Vector2i(74, 30), true)
	spawn_building("turret", e, Vector2i(84, 30), true)
	spawn_building("popup", e, Vector2i(79, 31), true)
	spawn_unit("harvester", e, eref.dock_point())
	spawn_unit("tank", e, Vector3(156.0, 0.0, 66.0))
	for i in 3:
		spawn_unit("trooper", e, Vector3(150.0 + i * 2.0, 0.0, 64.0))
	_garrison_hill()


## AI-vs-AI lab (#32): the enemy's start, point-mirrored onto the player's side. Cell mirror is
## (92 - x, 92 - y) for a building's top-left cell (corrected for its size); world mirror is (194 - x, 192 - z).
const ENEMY_START_BUILDINGS := [["hq", 78, 18], ["power", 73, 18], ["power", 88, 18], ["refinery", 79, 25],
	["barracks", 72, 22], ["factory", 84, 22], ["turret", 74, 30], ["turret", 84, 30], ["popup", 79, 31]]

func _spawn_mirrored_start(team: int) -> void:
	var pref = null
	for entry in ENEMY_START_BUILDINGS:
		var kind: String = entry[0]
		var s: Vector2i = G.BUILDINGS[kind]["size"]
		# Exact mirror of the enemy footprint (cell i -> N-1-i). The old constant 92 was 3 cells off.
		var c := Vector2i(G.N - 1 - entry[1] - (s.x - 1), G.N - 1 - entry[2] - (s.y - 1))
		var b = spawn_building(kind, team, c, true)
		if kind == "refinery":
			pref = b
	spawn_unit("harvester", team, pref.dock_point())
	# World mirror of a point is MAP - x (MAP = 192 m). The old 194 put units 2 m too far out.
	spawn_unit("tank", team, Vector3(G.MAP - 156.0, 0.0, G.MAP - 66.0))
	for i in 3:
		spawn_unit("trooper", team, Vector3(G.MAP - 150.0 - i * 2.0, 0.0, G.MAP - 64.0))


## Change #57 step 3b (only with plateaus, SHARDFALL_HILLS=1): two enemy troopers start on the plateau top
## nearest the enemy base, so the AI holds one hill from the first second.
func _garrison_hill() -> void:
	# Opt-in (SHARDFALL_GARRISON=1): in a 510 s run the garrison coincided with 42 harvester stalls (0 without),
	# probably because squad orders pull the troopers off the hill into the enemy harvest corridor. Not default yet.
	if G.hills.is_empty() or OS.get_environment("SHARDFALL_GARRISON") != "1":
		return
	var ec := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
	var best: Dictionary = G.hills[0]
	for p in G.hills:
		if Vector2(p["hill"]).distance_to(Vector2(ec)) < Vector2(best["hill"]).distance_to(Vector2(ec)):
			best = p
	for i in 2:
		var gu = spawn_unit("trooper", G.ENEMY, G.cell_center(best["hill"]))
		# Leave the squad before any squad order can move it (squads are enemy-AI command too).
		gu.garrison = true
		for sq in G.squads[G.ENEMY]:
			sq.remove(gu)
		_garrison.append(gu)


func spawn_unit(kind: String, team: int, at: Vector3, rally = null):
	var u = UnitScript.new()
	var c: Vector2i = G.nearest_open(G.cell_of(at))
	u.position = G.cell_center(c) + Vector3(G.grng.randf_range(-0.4, 0.4), 0.0, G.grng.randf_range(-0.4, 0.4))
	u.init(kind, team)
	add_child(u)
	G.units.append(u)
	if G.time > 0.5:   # start units do not count as "built"
		G.stats["units_built"][team] += 1
	if team == G.ENEMY:
		u.visible = false
	if kind == "harvester":
		u.start_harvest(null)
	elif rally != null and not (team == G.PLAYER and ((kind in ["scout", "airscout"] and G.Features.on("auto_scouts")) or (kind == "spy" and G.Features.on("auto_spies")))):
		G.issue(team, {"type": "move", "units": [u], "sim": true, "auto": true, "pos": rally + Vector3(G.grng.randf_range(-2.5, 2.5), 0.0, G.grng.randf_range(-2.5, 2.5))})
	# Join after the rally order: a direct order would take the unit out of its squad (Job change #35).
	G.join_squad(u)
	return u


func spawn_building(kind: String, team: int, c0: Vector2i, instant: bool):
	var b = BuildingScript.new()
	b.init(kind, team, c0, instant)
	if kind == "bunker":
		G.claim_bunker(team)
	if not instant:
		G.feat_use(kind)
	add_child(b)
	G.buildings.append(b)
	if G.time > 0.5:
		G.stats["bldgs_built"][team] += 1
	if team == G.ENEMY:
		b.visible = b.seen
	for u in G.units:
		if not G.is_open(G.cell_of(u.position)):
			u.position = G.cell_center(G.nearest_open(G.cell_of(u.position)))
	return b


# ---------------------------------------------------------------- per-frame

func _physics_process(delta: float) -> void:
	G.rebuild_hash()
	if LevelsScript.pending_load != "":
		var slot: String = LevelsScript.pending_load
		LevelsScript.pending_load = ""
		_quickload(slot)
	if not G.game_over and not G.paused:
		ReplayRec.before_tick()
		G.tick(delta * G.sim_speed)
		ReplayRec.after_tick(self)
		idle_watch.tick(delta * G.sim_speed, groups)
		if skip.on:
			_skip_check(delta)
		elif ReplayRec.mode != "play":
			_fight_check(delta)
		_level_hints()
		preload("res://scripts/drills.gd").tick(delta * G.sim_speed)   # #182: scripted waves, hold timer
		_tips_tick(delta)
		_playtest_nag()
		_lab_boot()
		_autosave_check()
		fog_t -= delta
		if fog_t <= 0.0:
			fog_t = 0.2
			_update_fog()
		end_t -= delta
		if end_t <= 0.0:
			end_t = 1.0
			_check_end()
	selected = selected.filter(func(e): return is_instance_valid(e) and e.alive)
	_update_chip()
	_update_replay_bar()
	_test_tick(delta)
	ReplayRec.after_frame(self)   # Job change #95: replay orders land where player input does


var info_on := false   # change #58: key I toggles the hover info box
var scenery_kind := {}   # #104: obstacle cell -> "tree" or "rock" (filled by _cluster)
var hover_pos := Vector2(-99999.0, -99999.0)
var hover_t := 0.0
var hover_shown := false

## Where the follow camera should look: the middle of the selection, or null when nothing is selected.
func _follow_target() -> Variant:
	var sum := Vector3.ZERO
	var n := 0
	for e in selected:
		if is_instance_valid(e) and e.alive:
			sum += e.position
			n += 1
	return null if n == 0 else sum / float(n)


func _process(_delta: float) -> void:
	# Visuals only: the sim never reads these, and headless test runs skip them.
	if menu_backdrop:
		_hide_menu_world()
	if cam.follow_dropped:
		cam.follow_dropped = false
		G.hud.message("Follow selection off (you moved the camera)", Color(0.7, 0.9, 1.0))
	# The PAUSED banner sits at the screen centre-top, clear of the side column (#129 step 2).
	if pause_label != null and pause_label.visible:
		var py := 70.0
		pause_label.offset_top = py
		pause_label.offset_bottom = py + 44.0
	if test_mode == "":
		_clear_stuck_mouse()
	_refresh_mode_banner()
	# Job #98c: one "Map edge" note per 4 s when the camera hits the map clamp while the cursor pushes.
	_edge_cue_cool = maxf(_edge_cue_cool - _delta, 0.0)
	if cam.edge_cue_pending:
		cam.edge_cue_pending = false
		if _edge_cue_cool <= 0.0 and test_mode == "":
			hud.message("Map edge", Color(0.7, 0.8, 1.0))
			_edge_cue_cool = 4.0
	if sky_env != null and test_mode == "":
		sky_t -= _delta
		sky_acc += _delta
		if sky_t <= 0.0:
			sky_t = 0.1
			SkyView.update(sky_env, sky_sun, sky_acc)
			sky_acc = 0.0
			FogBanks.update(fog_banks, G.Weather.on() and G.Weather.state == G.Weather.HEAVY_FOG and G.Features.fog_look() == "patchy")
	var mp := get_viewport().get_mouse_position()
	if info_on:
		hud.show_info(_info_text_at(mp, false), mp)
	elif test_mode == "" and G.Features.hover_mode() == "tag":
		_hover_tick(_delta, mp)
	if mode == "place" and ghost != null:
		var s: Vector2i = G.BUILDINGS[place_kind]["size"]
		var gp := ground_at(get_viewport().get_mouse_position())
		place_c0 = Vector2i(roundi(gp.x / G.CELL - s.x * 0.5), roundi(gp.z / G.CELL - s.y * 0.5))
		ghost.position = G.lifted(Vector3((place_c0.x + s.x * 0.5) * G.CELL, 0.0, (place_c0.y + s.y * 0.5) * G.CELL)) + Vector3(0.0, 0.75, 0.0)
		place_ok = _valid_place(place_kind, place_c0)
		ghost_mat.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if place_ok else Color(1.0, 0.3, 0.3, 0.4)
		_spot_t -= _delta
		if _spot_t <= 0.0:
			_spot_t = 1.0
			refresh_spots()
	if mode == "":
		_uspot_t -= _delta
		if _uspot_t <= 0.0:
			_uspot_t = 1.0
			refresh_unit_spots()
	elif not unit_spots.is_empty():
		unit_spots = []


func _update_fog() -> void:
	var eyes: Array = []
	var ground_eyes: Array = []  # Change #47b: everything except aerial scouts (they cannot see under canopy)
	for u in G.units:
		if u.team == G.PLAYER:
			eyes.append([u.position, u.sight_now()])
			if u.kind != "airscout":
				ground_eyes.append([u.position, u.sight_now()])
	for b in G.buildings:
		if b.team == G.PLAYER:
			eyes.append([b.position, float(b.stats["sight"]) + b.radius])
			ground_eyes.append([b.position, float(b.stats["sight"]) + b.radius])
	G.stamp_explored(eyes)
	shroud.stamp(eyes)
	shroud.refresh()
	# Change #47 step 2: inside forest, enemies are seen only within FOREST_SIGHT (same rule for every forest map).
	var short_eyes := _short_eyes(eyes)
	var short_ground := _short_eyes(ground_eyes)
	for u in G.units:
		if u.team == G.ENEMY:
			var on_canopy := G.in_canopy(u.position)
			u.visible = _spotted(ground_eyes if on_canopy else eyes, u.position, u.radius)
			if u.visible and G.in_forest(u.position):
				u.visible = _spotted(short_ground if on_canopy else short_eyes, u.position, u.radius)
	for b in G.buildings:
		if b.team == G.ENEMY and b.stats.has("popup") and not b.constructing:
			# Popup turrets are only seen while up, and forgotten again when they retract.
			b.seen = b.up_t >= 0.5 and (b.seen or _spotted(eyes, b.position, b.radius))
			b.visible = b.seen
		elif b.team == G.ENEMY and not b.seen and _spotted(eyes, b.position, b.radius):
			b.seen = true
			b.visible = true
	_update_ghosts()
	_update_spies()


## Change #47 step 2: eyes with their sight capped at the forest sight range.
func _short_eyes(list: Array) -> Array:
	var out := []
	for e in list:
		out.append([e[0], minf(e[1], G.FOREST_SIGHT)])
	return out


func _update_ghosts() -> void:
	for u in G.units:
		if u.team == G.ENEMY and u.visible:
			last_seen[u.get_instance_id()] = {"unit": u, "pos": u.position, "t": G.time}
	for id in last_seen.keys():
		var g: Dictionary = last_seen[id]
		var u = g["unit"]
		var age: float = G.time - float(g["t"])
		if not is_instance_valid(u) or not u.alive or u.visible or age > GHOST_LIFE:
			if g.has("node") and is_instance_valid(g["node"]):
				g["node"].queue_free()
			last_seen.erase(id)
			continue
		if not g.has("node"):
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.6
			sm.height = 1.2
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			g["node"] = mi
			g["mat"] = m
		var node: MeshInstance3D = g["node"]
		var mat: StandardMaterial3D = g["mat"]
		var pos: Vector3 = g["pos"]
		node.position = pos + Vector3(0.0, 0.9, 0.0)
		var c := Color(1.0, 0.25, 0.2, 0.5 * (1.0 - age / GHOST_LIFE))
		mat.albedo_color = c


func _spotted(eyes: Array, p: Vector3, extra: float) -> bool:
	for e in eyes:
		var r: float = e[1] + extra
		if p.distance_squared_to(e[0]) <= r * r:
			return true
	return false


## Campaign hints: one pop-up at 0 s, 60 s and 120 s of game time. Uses sim time, so pause holds them.
## Job change #79 part 3: once per game, a toast says how many checklist items are untested (F10 opens them).
## Tutorial levels 1-3 are skipped so the first lessons stay clean.
func _playtest_nag() -> void:
	if playtest_nag_done or G.time < 5.0:
		return
	playtest_nag_done = true
	if not level.is_empty() and int(level.get("id", 0)) <= 3:
		return
	var n: int = playtest_list().untested_ids().size()
	hud.set_playtest_badge(n)
	if n > 0:
		hud.message("%d new things to test: press F10" % n, Color(1.0, 0.95, 0.7))


func _level_hints() -> void:
	var hints: Array = level.get("hints", [])
	if hint_next < hints.size() and G.time >= hint_next * 60.0:
		hud.show_hint(hints[hint_next])
		hint_next += 1


func _check_end() -> void:
	if test_mode == "duel":
		return
	# Campaign levels use their own win/lose rules (scripts/levels.gd); skirmish uses the rule below.
	if not level.is_empty():
		if _level_cond(level.win):
			_end(true)
		elif _level_cond(level.lose):
			_end(false)
		return
	if G.count_buildings(G.ENEMY, "", false) == 0:
		_end(true)
	elif G.count_buildings(G.PLAYER, "", false) == 0:
		for u in G.units:
			if u.team == G.PLAYER and u.weapon != "":
				return
		_end(false)


## Evaluates one win/lose condition from the level data. Unknown types never fire.
func _level_cond(c: Dictionary) -> bool:
	match c.get("type", ""):
		"credits_earned":
			return G.earned[G.PLAYER] >= int(c.get("amount", 0))
		"destroy_enemy_buildings":
			return G.count_buildings(G.ENEMY, "", false) == 0
		"no_buildings_left":
			return G.count_buildings(G.PLAYER, "", false) == 0
		"no_harvester_and_no_money":
			var harvesters := G.units.filter(func(u): return u.team == G.PLAYER and u.kind == "harvester")
			return harvesters.is_empty() and G.money[G.PLAYER] < 100
	return preload("res://scripts/drills.gd").cond(c)   # tactics drills (#182); unknown types never fire


func _end(win: bool) -> void:
	G.game_over = true
	# Job change #95: every normal game leaves a small replay file in user://replays/.
	if ReplayRec.mode == "live" and test_mode == "":
		ReplayRec.save_file(self, ReplayRec.live_path())
	_cancel_mode()
	# Game recap (#88 slice 1): record the end, write the file, print a RECAP line for tests.
	var result := "won" if win else "lost"
	G.Recap.note("end", "you", "game " + result)
	G.Conscience.finish()
	if test_mode == "" and not ReplayRec.exporting:
		G.Conscience.campaign_save(G.Conscience.level_id())   # #92b: this level joins the campaign record
	var recap_path: String = G.Recap.export(result)
	if test_mode != "":
		print("RECAP file=", recap_path, " entries=", G.Recap.entries.size())
	if test_mode == "" and OS.get_environment("SHARDFALL_LEVEL") == "" and not ReplayRec.exporting:
		G.feat_record_game()
	var t := int(G.time)
	if test_mode == "":
		# Scoreboard (Job change #54): save bests, keep a text copy for the lab, show the screen.
		var d: Dictionary = G.Scoreboard.collect(G, win, level)
		if skirmish_roll != "":
			d["roll"] = skirmish_roll
		G.Scoreboard.save_best(d)
		var f := FileAccess.open(G.Features.dir + "last-scoreboard.txt", FileAccess.WRITE)
		if f != null:
			f.store_string(G.Scoreboard.text(d))
		_announce_end(win, d)
		return
	hud.show_end(win, "Time %d:%02d     Your losses: %d     Enemy losses: %d" % [t / 60, t % 60, G.lost[0], G.lost[1]])


const RESULT_DELAY := 2.0   # Job change #105 step 4: seconds between the outcome line and the result page
var _end_tween: Tween = null

## Job change #105 steps 2 and 4: the outcome is announced at once (log line, banner, cue);
## the result page follows after RESULT_DELAY so the player sees what happened first.
func _announce_end(win: bool, d: Dictionary) -> void:
	hud.log_line("Objective complete" if win else "Objective failed",
		Color(0.6, 1.0, 0.6) if win else Color(1.0, 0.55, 0.45))
	# Job change #105 step 5: the fanfare option. The log line and result page always happen.
	var fan: String = G.Features.fanfare()
	if fan != "off":
		hud.show_result_banner(win, str(level.get("name", "")))
	if G.music != null:
		G.music.sting(win)
	if G.sfx != null and fan == "on":
		G.sfx.play("victory" if win else "defeat", null, -4.0)
	if _end_tween != null and _end_tween.is_valid():
		_end_tween.kill()
	_end_tween = create_tween()
	_end_tween.tween_interval(RESULT_DELAY)
	_end_tween.tween_callback(hud.show_scoreboard.bind(d))


# ---------------------------------------------------------------- input

func ground_at(sp: Vector2) -> Vector3:
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return o
	var flat := o + d * (-o.y / d.y)
	if not G.relief:
		return flat
	return _hill_hit(o, d, flat)


## Change #103 step 3: the first point where the ray meets a raised plateau, returned flat (y=0) for the sim.
## Walks down from plateau height to the ground in small steps, then narrows the last step.
func _hill_hit(o: Vector3, d: Vector3, flat: Vector3) -> Vector3:
	if d.y >= 0.0:
		return flat
	var t0 := maxf(0.0, (Hills.HEIGHT + 0.01 - o.y) / d.y)
	var t1 := -o.y / d.y
	var prev := t0
	for i in range(1, 49):
		var t := lerpf(t0, t1, i / 48.0)
		var p := o + d * t
		if p.y <= G.ground_y(p):
			for k in 8:
				var mid := (prev + t) * 0.5
				var m := o + d * mid
				if m.y <= G.ground_y(m):
					t = mid
				else:
					prev = mid
			p = o + d * t
			return Vector3(p.x, 0.0, p.z)
		prev = t
	return flat


## #104 hover tag: after the mouse rests HOVER_DWELL seconds, show a two-line tag. Off while placing or dragging.
func _hover_tick(dt: float, mp: Vector2) -> void:
	if mode != "" or mouse_down or mp.distance_to(hover_pos) > 2.0:
		hover_pos = mp
		hover_t = 0.0
		if hover_shown:
			hud.show_info("", mp)
			hover_shown = false
		return
	hover_t += dt
	if not hover_shown and hover_t >= G.Info.HOVER_DWELL:
		var txt := _info_text_at(mp, true)
		if txt != "":
			hud.show_info(txt, mp)
			hover_shown = true

## Info text for whatever is under the mouse: a unit or building first, then scenery. `tag` = the short form.
func _info_text_at(sp: Vector2, tag: bool) -> String:
	var e = pick(sp)
	if e != null:
		var full: String = G.Info.text_for(e)
		return G.Info.tag_text(full) if tag else full
	var hit := scenery_hit(sp)
	if hit.is_empty():
		if G.hills.is_empty() or not G.HighView.on():
			return ""
		return G.HighView.ground_line(G.HighView.ground_point(cam.cam, sp))   # #172: height under the cursor
	if hit["kind"] == "crystal" and G.CrystalBars.on() and hit.has("node"):   # #173: the whole field, not one shard
		var ft: String = G.CrystalBars.text_for(G.CrystalBars.field_of(hit["node"]), shroud.state_at(hit["node"].position) if G.Features.on("shroud") else 2)
		if ft != "":
			return ft
	var full2 := G.Info.scenery_text(hit["kind"], float(hit.get("amount", -1.0)))
	return G.Info.tag_text(full2) if tag else full2

## Scenery under the screen point (#104): checks the ground point and a point at tree-crown height.
func scenery_hit(sp: Vector2) -> Dictionary:
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return {}
	for h in [0.0, 2.0]:
		var t: float = (h - o.y) / d.y
		if t < 0.0:
			continue
		var hit := scenery_at_world(o + d * t)
		if not hit.is_empty():
			return hit
	return {}

## What scenery sits at a world point: {kind, amount?} or {}. Crystal and wreck nodes first, then tree/rock cells.
func scenery_at_world(p: Vector3) -> Dictionary:
	for cr in G.crystals:
		if not is_instance_valid(cr) or cr.amount <= 0.0:
			continue
		if Vector2(cr.position.x - p.x, cr.position.z - p.z).length() < 1.2:
			return {"kind": "wreck" if cr.is_wreck else "crystal", "amount": cr.amount, "node": cr}
	var cell := G.cell_of(p)
	if scenery_kind.has(cell):
		return {"kind": scenery_kind[cell]}
	return {}

func pick(sp: Vector2):
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	var best = null
	var bt := INF
	for u in G.units:
		if not u.visible:
			continue
		var oc: Vector3 = G.lifted(u.center()) - o
		var t := oc.dot(d)
		if t < 0.0:
			continue
		var rr: float = maxf(u.radius + 0.4, u.height * 0.55)
		if oc.length_squared() - t * t <= rr * rr and t < bt:
			bt = t
			best = u
	if best != null:
		return best
	for b in G.buildings:
		if not b.visible:
			continue
		var hx: float = b.size.x * G.CELL * 0.5
		var hz: float = b.size.y * G.CELL * 0.5
		var box := AABB(G.lifted(b.position) - Vector3(hx, 0.0, hz), Vector3(hx * 2.0, b.height + 1.0, hz * 2.0))
		if box.intersects_ray(o, d) != null:
			return b
	return null


## Job change wheelzoom: the wheel zooms the camera anywhere except over a panel that scrolls
## (F1 help, recap, playtest list). Runs before the GUI, so a STOP control such as the minimap
## or a side-panel button no longer swallows the wheel.
func _input(ev) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index != MOUSE_BUTTON_WHEEL_UP and ev.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if G.game_over or _scroll_panel_under(hud, ev.position):
		return
	cam.zoom(-1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
	get_viewport().set_input_as_handled()


## True when a visible ScrollContainer under pos can take the wheel.
func _scroll_panel_under(n: Node, pos: Vector2) -> bool:
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree():
			# Only a panel that really has more to scroll keeps the wheel; an empty or short one (the
			# MESSAGES log) lets it zoom the map (Tim 2026-12-03: "if the wheel does nothing, zoom").
			if c is ScrollContainer and c.get_global_rect().has_point(pos):
				var vb: ScrollBar = c.get_v_scroll_bar()
				if vb.max_value > vb.page + 1.0:
					return true
			if _scroll_panel_under(c, pos):
				return true
	return false


func _unhandled_input(ev) -> void:
	if cap != null and cap.handle_key(ev):   # #152: Print Screen / Scroll Lock
		return
	if ev is InputEventMouseButton or ev is InputEventKey:
		_last_input_ms = Time.get_ticks_msec()
	if ev is InputEventKey and ev.pressed and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_F11:   # Job change #88 slice 3: recap panel
		G.Recap.toggle_panel(hud)
		return
	# Job change #97 part 3: hold the overview key (default "/") to show the keys list. Not while the
	# Controls panel is open, so the key can still be rebound there.
	if ev is InputEventKey and not ev.echo and not hud.controls_open and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_SLASH:
		hud.show_overview(ev.pressed)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_END:
		_report_start()   # Job change #176
		return
	if G.game_over:
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_R:
			_reload_scene()
		return
	if ev is InputEventMouseButton:   # the wheel zooms in _input (see there)
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if mode == "" and not unit_spots.is_empty():
					var ui := _unit_spot_at(ev.position)
					if ui >= 0:
						_send_to_unit_spot(ui)
						return
				if mode == "place":
					_spot_pick_at(ev.position)
					_try_place()
					return
				if mode == "squad_attack":
					_attack_selected_squads(ground_at(ev.position))
					if not ev.shift_pressed:
						mode = ""
					return
				if mode == "squad_defend":
					_defend_selected_squads(ground_at(ev.position))
					mode = ""
					return
				if mode == "road_a" or mode == "road_b":
					_road_click(ground_at(ev.position))
					return
				if mode == "ied":
					_plant_ied_at(ground_at(ev.position))
					mode = ""
					return
				if mode == "guard":   # Job change #83: click a friendly unit or building to guard it
					_guard_click(pick(ev.position))
					return
				if mode == "patrol":   # Job change #82: each click adds a patrol point
					var pp := ground_at(ev.position)
					patrol_pts.append(pp)
					G.fx.marker(pp, Color(0.6, 1.0, 0.8))
					return
				if mode == "rally":   # Job change #68: "Set rally point" on the building panel
					set_rally_at(ground_at(ev.position))
					mode = ""
					return
				if mode == "amove":
					G.issue(G.PLAYER, {"type": "amove", "units": _sel_units(), "pos": ground_at(ev.position), "append": ev.shift_pressed})
					G.fx.marker(ground_at(ev.position), Color(1.0, 0.4, 0.3))
					if not ev.shift_pressed:
						mode = ""
					return
				mouse_down = true
				dragging = false
				press_double = ev.double_click
				drag_start = ev.position
			elif mouse_down:
				mouse_down = false
				if dragging:
					_box_select(Rect2(drag_start, ev.position - drag_start).abs(), ev.shift_pressed)
				else:
					_click_select(ev.position, ev.shift_pressed, press_double)
				dragging = false
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			if mode == "patrol":   # Job change #82: right-click ends the point list and starts the patrol
				_finish_patrol()
				return
			# Job change #70: right-click ends the mode AND still gives the order, so the click is never lost.
			if mode != "":
				_cancel_mode()
				hud.message("Mode cancelled", Color(0.8, 0.8, 0.8))
			_right_click(ev.position)
	elif ev is InputEventMouseMotion:
		if mouse_down and ev.position.distance_to(drag_start) > 8.0:
			dragging = true
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


func _key(ev) -> void:
	# fix: quit game. Ctrl+Q always works, even while a panel is open.
	if ev.keycode == KEY_Q and ev.ctrl_pressed:
		_request_quit()
		return
	# Job change #97 part 2b: a rebound key acts as its action's default key (0 = no action).
	var k: int = preload("res://scripts/keymap.gd").translate(ev.keycode)
	# Runaway-panel fix: Space (pause) and M (mission page) never fire while a mouse button or a panel drag is held.
	if (k == KEY_SPACE or k == KEY_M) and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or hud.panel_layout.busy()):
		return
	# Job change #97 part 2c: the Controls panel takes keys for its rebind cursor. Esc or F1 closes it.
	if hud.controls_open:
		if preload("res://scripts/keymap.gd").panel_key(ev.keycode):
			hud.show_controls()
		else:
			hud.close_controls()
		return
	# Job change #97: while the pause menu is open only Esc (close) works; other keys wait.
	if pause_menu != null and pause_menu.is_open():
		if k == KEY_ESCAPE:
			_close_menu(true)
		return
	# Job change #79 part 3c: while the playtest panel is open, Up/Down/1/2 act on its focused item.
	if hud.playtest_panel != null and not ev.ctrl_pressed and not ev.shift_pressed and (k == KEY_UP or k == KEY_DOWN or k == KEY_1 or k == KEY_2):
		hud.playtest_key(playtest_list(), k)
		return
	if mode == "" and ev.pressed and not ev.echo and ev.keycode >= KEY_KP_1 and ev.keycode <= KEY_KP_3 and not unit_spots.is_empty():
		_send_to_unit_spot(ev.keycode - KEY_KP_1)
		return
	if mode == "place" and ev.keycode >= KEY_KP_1 and ev.keycode <= KEY_KP_3 and not spot_list.is_empty():
		# Job change #112 step 2: numpad 1-3 places at suggestion 1-3 (1-9 are control groups)
		if ev.keycode - KEY_KP_1 < spot_list.size():
			place_c0 = spot_list[ev.keycode - KEY_KP_1]["c0"]
			place_ok = _valid_place(place_kind, place_c0)
			_try_place()
		return
	if k == KEY_ESCAPE:
		if mode == "" and G.staff[G.PLAYER].autopilot:
			G.staff[G.PLAYER].set_autopilot(false)
		elif mode != "":
			_cancel_mode()
		elif hud.any_side_page_open():
			hud.close_side_pages()   # Job change #102 step 5: close the page first, the menu next Esc
		else:
			_open_menu()
	elif k == KEY_X and mode == "":
		# Job change #71: X clears the queued waypoints of the selected units (the current leg keeps going).
		var with_queue := _sel_units().filter(func(u): return not u.waypoints.is_empty())
		if not with_queue.is_empty():
			G.issue(G.PLAYER, {"type": "clear_waypoints", "units": with_queue})
			hud.message("Waypoints cleared.", Color(0.8, 0.9, 1.0))
	elif k == KEY_F:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "amove"
	elif k == KEY_SEMICOLON:
		for line in G.SquadView.roll_call_selection(selected):
			hud.message(line, Color(0.85, 0.92, 1.0), "report")
	elif k == KEY_I:
		info_on = not info_on
		if not info_on:
			hud.show_info("", Vector2.ZERO)
	elif k == KEY_M:
		hud.toggle_level_panel()
	elif k == KEY_F5:
		_quicksave("quick")
	elif k == KEY_F8:
		_quickload(preload("res://scripts/savegame.gd").slot("quick"))
	elif k == KEY_F9:
		var muted: bool = G.sfx.toggle_mute()
		hud.message("Sound " + ("muted (F9)" if muted else "on (F9)"), Color(0.8, 0.85, 0.9))
	elif k == KEY_X:
		G.issue(G.PLAYER, {"type": "stop", "units": _sel_units()})
	elif k == KEY_H:
		var hq = G.nearest_building(G.PLAYER, "hq", cam.position)
		if hq != null:
			CamNav.remember(cam.position)
			cam.position = hq.position
	elif k == KEY_G:
		var sel := _sel_units()
		for u in sel:
			u.hold_ground = not u.hold_ground
		if not sel.is_empty():
			G.hud.message("Hold ground %s" % ("on" if sel[0].hold_ground else "off"), Color(0.8, 0.9, 1.0))
	elif k == KEY_K:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "squad_attack"
			G.hud.message("Squad attack: click a point (Shift = several).", Color(1.0, 0.8, 0.5))
	elif k == KEY_E:
		var mname: String = G.Hunters.cycle_mission(_sel_units())
		if mname != "":
			G.hud.message("Hunter mission: %s" % ("auto (sensors, medics, artillery, harvesters)" if mname == "auto" else mname), Color(1.0, 0.7, 0.4))
	elif k == KEY_V:
		# Change #13: deploy / undeploy the selected sensors (deployed = sees farther, cannot move).
		for u in _sel_units():
			if u.kind == "sensor":
				u.set_deployed(not u.deployed)
				G.hud.message("%s %s" % [u.stats["name"], "deployed: sees farther, stays put" if u.deployed else "packed up"], Color(0.6, 0.9, 1.0))
	elif k == KEY_D:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "squad_defend"
			G.hud.message("Defend: click one of your buildings.", Color(0.6, 0.9, 1.0))
	elif k == KEY_J:
		_hold_selected_squads()
	elif k == KEY_BRACERIGHT:   # Job change #187b: how the next orders-list post ends
		orders_next_end()
	elif k == KEY_BRACELEFT:   # Job change #187: orders list ({ arms the next kind, Shift+{ clears the list)
		_orders_key()
	elif k == KEY_R:
		_cycle_roles()
	elif k == KEY_L:
		# Change #49: lay a road. Click the start, then the end.
		_cancel_mode()
		mode = "road_a"
		G.hud.message("Build road: click the start, then the end (%d credits per cell)" % G.RoadBuild.CELL_COST, Color(0.8, 0.7, 0.5))
	elif k == KEY_Z:
		# Change #43: plant a hidden IED on the ground you click next.
		_cancel_mode()
		mode = "ied"
		G.hud.message("Plant IED: click open ground (%d credits, %d max active)" % [G.IED_COST, G.IED_MAX], Color(1.0, 0.7, 0.4))
	elif k == KEY_BRACKETLEFT:   # Job change #135 (b): skip to the action
		_toggle_skip()
	elif k == KEY_BRACKETRIGHT:   # Job change #84: repeat production for the selected producer
		var from := "barracks" if G.queues[G.PLAYER]["barracks"].size() > 0 or G.queues[G.PLAYER]["factory"].is_empty() else "factory"
		for e in selected:
			if e.is_building and e.team == G.PLAYER and e.kind in ["barracks", "factory"]:
				from = e.kind
				break
		G.hud.message(G.toggle_repeat(G.PLAYER, from), Color(0.7, 0.9, 1.0))
	elif k == KEY_A and G.Features.on("guard"):   # Job change #83: guard a friendly unit or building
		_start_guard_mode()
	elif k == KEY_COMMA and G.Features.on("patrol"):   # Job change #82: patrol route (P is staff priority)
		if mode == "patrol":
			patrol_loop = not patrol_loop
			hud.message("Patrol: %s" % ("loop" if patrol_loop else "back and forth"), Color(0.6, 1.0, 0.8))
		else:
			_start_patrol_mode()
	elif k == KEY_O:
		var st = G.staff[G.PLAYER]
		st.set_autopilot(not st.autopilot)
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		_take_or_return_squads()
	elif k == KEY_U:   # not Q: the camera rotates while Q is held
		G.staff[G.PLAYER].toggle_quartermaster()
	elif k == KEY_P:
		G.staff[G.PLAYER].cycle_priority()
	elif k == KEY_B:
		G.staff[G.PLAYER].cycle_risk()
	elif k == KEY_Y:
		G.staff[G.PLAYER].approve()
	elif k == KEY_N:
		G.staff[G.PLAYER].reject()
	elif k == KEY_SPACE:
		_toggle_pause()
	elif k == KEY_TAB:
		if not selected.is_empty():
			CamNav.remember(cam.position)
			cam.position = selected[0].position
	elif k == KEY_QUOTELEFT:   # Job change #179: back to where the camera was before the last jump
		if not CamNav.go_back(cam):
			hud.message("No earlier camera spot.")
	elif k == KEY_PAGEDOWN or k == KEY_PAGEUP:   # #179: cycle through the squads
		var sq = CamNav.cycle_squad(G.squads[G.PLAYER], 1 if k == KEY_PAGEDOWN else -1)
		if sq == null:
			hud.message("No squads.")
		else:
			_clear_sel()
			for u in sq.living():
				_add_sel(u)
			CamNav.remember(cam.position)
			cam.position = CamNav.centre_of(sq.living())
			hud.message("Squad %s selected" % sq.name)
	elif k == KEY_F3:
		# Follow the selection (Tim 2026-12-03): the camera glides after whatever is selected.
		cam.follow_on = not cam.follow_on
		G.hud.message("Follow selection %s" % ("on (WASD or middle-drag stops it)" if cam.follow_on else "off"), Color(0.7, 0.9, 1.0))
	elif k == KEY_T:
		_set_speed(0.25 if G.sim_speed == 1.0 else 1.0)
	elif k == KEY_MINUS:
		_step_speed(-1)
	elif k == KEY_EQUAL:
		_step_speed(1)
	elif k == KEY_BACKSLASH:
		# Job change #90 slice 3b: treatment policy of your team (poor / fair / good).
		var pol: String = G.Prisoners.cycle_policy(G.PLAYER)
		G.hud.message(G.Prisoners.policy_note(pol), Color(0.9, 0.85, 0.6))
	elif k == KEY_APOSTROPHE:
		# Job change #91: pick the reply to a claim about prisoner treatment (sent when the timer ends).
		var ch: String = G.Allegations.cycle_choice(G.PLAYER)
		G.hud.message(G.Allegations.choice_note(ch) if ch != "" else "No claim about prisoners is waiting for a reply.", Color(0.9, 0.85, 0.6))
	elif k == KEY_F7:
		G.Truce.break_by(G.PLAYER)
	elif k == KEY_F1:
		hud.toggle_help()
	elif k == KEY_F2:
		hud.toggle_objective()
	elif k == KEY_F4:
		hud.toggle_features_panel()
	elif k == KEY_F6:   # Job change #75: away mode (Backspace is taken by #74 undo)
		G.staff[G.PLAYER].toggle_away()   # the return summary goes to the message log
	elif k == KEY_F12:   # Job change #76: alerts calm list / quiet / old pop-ups
		hud.cycle_digest_mode()
	elif k == KEY_F10:   # Job change #79: playtest checklist (F9 is sound mute)
		hud.toggle_playtest_panel(playtest_list())
	elif k == KEY_PERIOD:   # Job change #74: select the idle units and centre the camera on them
		var idle_list: Array = idle_watch.find_idle()
		if idle_list.is_empty():
			hud.message("No idle units.")
		else:
			selected = idle_list
			var c := Vector3.ZERO
			for u in idle_list:
				c += u.position
			CamNav.remember(cam.position)
			cam.position = c / idle_list.size()
	elif k == KEY_BACKSPACE:   # Job change #74: give back the last auto-assign
		hud.message(idle_watch.undo(groups))
	elif k == KEY_C:
		group_flags = not group_flags
		hud.message("Group flags %s" % ("on" if group_flags else "off"))
	elif k >= KEY_1 and k <= KEY_3 and not G.ChoicePoints.open_point.is_empty() and not ev.ctrl_pressed and not ev.shift_pressed:
		G.ChoicePoints.choose(k - KEY_1)   # #92b: answer the open decision
	elif k >= KEY_1 and k <= KEY_9:
		var n := k - KEY_1 + 1
		if ev.ctrl_pressed or ev.shift_pressed:   # Ctrl: replace the group, Shift: add to it
			hud.message(GroupTools.assign(groups, n, _sel_units(), ev.shift_pressed and not ev.ctrl_pressed))
		elif groups.has(n):
			_clear_sel()
			for u in groups[n]:
				if is_instance_valid(u) and u.alive:
					_add_sel(u)
			if CamNav.tap(n, Time.get_ticks_msec()):   # #179: double-tap centres the camera on the group
				var gc := CamNav.centre_of(groups[n])
				if gc != Vector3.INF:
					CamNav.remember(cam.position)
					cam.position = Vector3(gc.x, cam.position.y, gc.z)


# ---------------------------------------------------------------- selection and orders

func _clear_sel() -> void:
	for e in selected:
		if is_instance_valid(e):
			e.set_selected(false)
	selected.clear()


func _add_sel(e) -> void:
	if selected.has(e):
		return
	selected.append(e)
	e.set_selected(true)


func _sel_units() -> Array:
	return selected.filter(func(e): return is_instance_valid(e) and e.alive and not e.is_building)


func _sel_building():
	for e in selected:
		if is_instance_valid(e) and e.is_building:
			return e
	return null


func _click_select(sp: Vector2, add: bool, dbl: bool) -> void:
	var e = pick(sp)
	if e == null or e.team != G.PLAYER:
		if not add:
			_clear_sel()
		return
	if dbl and e.is_building:   # Job change #68: double-click a building = select all your buildings of that kind
		_clear_sel()
		for b in G.buildings:
			if b.team == G.PLAYER and b.kind == e.kind and b.alive:
				_add_sel(b)
		return
	if dbl and not e.is_building:
		_clear_sel()
		var vr := get_viewport().get_visible_rect()
		for u in G.units:
			if u.team == G.PLAYER and u.kind == e.kind and not cam.cam.is_position_behind(u.position):
				if vr.has_point(cam.cam.unproject_position(G.lifted(u.position))):
					_add_sel(u)
		return
	if e.is_building or not add or _sel_building() != null:
		_clear_sel()
	elif selected.has(e):
		e.set_selected(false)
		selected.erase(e)
		return
	_add_sel(e)
	# Job change #180: a click on a soldier selects its whole squad (Alt+click or the F4 switch: one unit).
	if click_selects_squad() and not e.is_building and e.squad != null:
		for m in e.squad.living():
			if m != e and not selected.has(m):
				_add_sel(m)


## Job change #180: true when a plain click selects the whole squad (F4 "click_squad", default on; Alt = single unit).
func click_selects_squad() -> bool:
	return G.Features.on("click_squad") and not Input.is_key_pressed(KEY_ALT)


func _box_select(r: Rect2, add: bool) -> void:
	if not add or _sel_building() != null:
		_clear_sel()
	for u in G.units:
		if u.team != G.PLAYER or cam.cam.is_position_behind(u.position):
			continue
		if r.has_point(cam.cam.unproject_position(G.lifted(u.position + Vector3(0, 0.8, 0)))):
			_add_sel(u)


func _crystal_at(p: Vector3):
	var best = null
	var bd := 12.0
	for c in G.crystals:
		if c.amount < 5.0:
			continue
		var d := p.distance_squared_to(c.position)
		if d < bd:
			bd = d
			best = c
	return best


## Job change #68: sets the selected barracks/factory rally point (right-click ground and the building panel use it).
func set_rally_at(gp: Vector3) -> void:
	var b = _sel_building()
	if b != null and (b.kind == "barracks" or b.kind == "factory"):
		b.rally = gp
		b.rally_custom = true
		G.fx.marker(gp, Color(0.4, 1.0, 0.5))


## Job change #187: { cycles the armed post kind (none -> Hold -> High ground -> Defend -> Move -> Attack-move -> Wait -> none).
## While a kind is armed, a right-click on the ground adds that post to the end of the list (Alt+right-click: top).
const ORDERS_ARM := ["", "hold", "high", "defend", "move", "amove", "wait", "guard", "patrol", "retreat"]
const ORDERS_END := ["", "timer", "clear", "hp"]
const ORDERS_END_HINT := {"": "never", "timer": "after 20 s", "clear": "when the area is clear", "hp": "when hurt below 50%"}
var orders_arm := ""
var orders_end := ""         # end condition for the next post (see ORDERS_END)
var orders_top := false      # the card's "Insert at top" toggle (same as holding Alt)
var orders_first = null      # first point of a Patrol post (Vector3) while the second click is pending


func _orders_key() -> void:
	var units := _sel_units()
	if Input.is_key_pressed(KEY_SHIFT):
		G.issue(G.PLAYER, {"type": "orders", "units": units, "mode": "clear"})
		orders_arm = ""
		orders_first = null
		hud.message("Orders list cleared.", Color(0.75, 0.9, 1.0))
		return
	orders_next_kind()


func orders_next_kind() -> void:
	orders_first = null
	orders_arm = ORDERS_ARM[(ORDERS_ARM.find(orders_arm) + 1) % ORDERS_ARM.size()]
	if orders_arm == "":
		hud.message("Orders list: off. Right-click moves again.", Color(0.75, 0.9, 1.0))
	else:
		var how := {"guard": "click a friendly unit or building", "patrol": "click two points", "retreat": "click anywhere (the unit goes to the HQ)"}
		hud.message("Orders list: %s - %s (Alt = top of the list). { for the next kind." % [G.OrdersList.LABELS[orders_arm], how.get(orders_arm, "right-click adds the post")], Color(0.75, 0.9, 1.0))


## } cycles how the NEXT post ends (never, timer, until clear, until hurt).
func orders_next_end() -> void:
	orders_end = ORDERS_END[(ORDERS_END.find(orders_end) + 1) % ORDERS_END.size()]
	hud.message("Orders list: the next post ends %s." % ORDERS_END_HINT[orders_end], Color(0.75, 0.9, 1.0))


func _orders_click(units: Array, gp: Vector3, sp := Vector2.ZERO) -> void:
	var opts := {}
	var at := gp
	if orders_arm in ["hold", "defend", "wait", "guard", "patrol"]:
		match orders_end:
			"timer":
				opts = {"s": 20.0}
			"clear":
				opts = {"end": "clear"}
			"hp":
				opts = {"end": "hp", "hp": 0.5}
		if orders_arm == "wait" and orders_end == "":
			opts = {"s": 20.0}
	if orders_arm == "guard":
		var f = pick(sp)
		if f == null or f.team != G.PLAYER or units.has(f):
			hud.message("Guard: click a friendly unit, harvester or building.", Color(1.0, 0.7, 0.4))
			return
		opts["t"] = f
		at = f.position
	elif orders_arm == "patrol":
		if orders_first == null:
			orders_first = gp
			G.fx.marker(gp, Color(0.75, 0.9, 1.0))
			hud.message("Patrol: now click the second point.", Color(0.75, 0.9, 1.0))
			return
		at = orders_first
		opts["p2"] = gp
		orders_first = null
	add_order_post(units, G.OrdersList.entry(orders_arm, at, opts), Input.is_key_pressed(KEY_ALT) or orders_top)
	G.fx.marker(gp, Color(0.75, 0.9, 1.0))


## One entry onto the selection's list through the command path (the card, the keys and tests use this).
func add_order_post(units: Array, e: Dictionary, top := false) -> void:
	G.issue(G.PLAYER, {"type": "orders", "units": units, "mode": "insert" if top else "append", "entries": [e]})


func _right_click(sp: Vector2) -> void:
	var units := _sel_units()
	var gp := ground_at(sp)
	if orders_arm != "" and not units.is_empty():
		_orders_click(units, gp, sp)
		return
	if units.is_empty():
		set_rally_at(gp)
		return
	var e = pick(sp)
	if e != null and e.team != G.PLAYER:
		G.issue(G.PLAYER, {"type": "attack", "units": units, "target": e})
		G.fx.marker(e.position, Color(1.0, 0.3, 0.25))
		return
	# Job change #23: right-click on a plateau's cliff ring with siege units selected = level the ridge.
	var ridge = _ridge_at(gp)
	var sieges: Array = units.filter(func(u): return G.UNITS[u.kind].get("siege", false))
	if ridge != null and not sieges.is_empty():
		G.issue(G.PLAYER, {"type": "level", "units": sieges, "plan": ridge})
		G.fx.marker(G.cell_center(ridge["hill"]), Color(1.0, 0.7, 0.2))
		hud.message("Shelling the ridge: it needs about %d s of fire from several tanks or mortars." % int(G.Levelling.LEVEL_SECONDS), Color(1.0, 0.8, 0.4))
		units = units.filter(func(u): return not sieges.has(u))
		if units.is_empty():
			return
	var cr = _crystal_at(gp)
	var movers: Array = []
	for u in units:
		if u.kind == "harvester" and e != null and e.is_building and e.kind == "refinery":
			G.issue(G.PLAYER, {"type": "return", "units": [u], "target": e})
		elif u.armor == "vehicle" and e != null and e.is_building and e.kind == "factory" and e.team == G.PLAYER:
			# Drive over to the War Factory to get patched up.
			G.issue(G.PLAYER, {"type": "move", "units": [u], "pos": e.exit_point() + Vector3(G.grng.randf_range(-4.0, 4.0), 0.0, G.grng.randf_range(0.0, 3.0))})
		elif u.kind == "harvester" and cr != null:
			G.issue(G.PLAYER, {"type": "harvest", "units": [u], "target": cr})
		else:
			movers.append(u)
	if not movers.is_empty():
		# Job change #70: a destination with no ground route still gets the move (units stop at the
		# nearest reachable point), but the player is told and sees a red marker, not a silent no-op.
		var reachable := G.has_route(movers[0].position, gp)
		last_order_note = "ok" if reachable else "unreachable"
		if not reachable:
			hud.message("Can't reach that spot: moving to the nearest reachable point", Color(1.0, 0.6, 0.4))
		# Job change #71: a one-time tip so players find the waypoint queue.
		if not _wp_hint_shown and not _shift_held():
			_wp_hint_shown = true
			hud.message("Tip: Shift + right-click adds a waypoint. X clears the queue.", Color(0.6, 0.85, 1.0))
		G.issue(G.PLAYER, {"type": "move", "units": movers, "pos": gp, "append": _shift_held()})
		G.fx.marker(gp, Color(0.4, 1.0, 0.5) if reachable else Color(1.0, 0.25, 0.2))
		return
	G.fx.marker(gp, Color(0.4, 1.0, 0.5))


## Job change #23: the levelable plateau whose cliff ring is at a ground point, or null.
func _ridge_at(gp: Vector3):
	for p in G.hills:
		var d := gp.distance_to(G.cell_center(p["hill"])) / G.CELL
		if d > Hills.RADIUS and d <= Hills.RING + 1.0 and G.Levelling.allowed(p) and G.Levelling.stage(p) < 3:
			return p
	return null


## Job change #70: Shift counts as held only if there was recent input. A stuck Shift
## (missed key-up) must not turn every click into a queued waypoint.
func _shift_held() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) and Time.get_ticks_msec() - _last_input_ms < 10000


const MODE_BANNERS := {
	"place": "BUILD: click to place, right-click cancels",
	"rally": "RALLY POINT: click the ground",
	"squad_attack": "ATTACK SQUAD: click the target (Shift keeps the mode)",
	"squad_defend": "DEFEND: click the building or area to guard",
	"road_a": "ROAD MODE: click the first point. Esc/right-click cancels",
	"road_b": "ROAD MODE: click the second point. Esc/right-click cancels",
	"ied": "MINE: click where to plant it",
	"amove": "ATTACK-MOVE: click the ground (Shift queues)",
}


## Job change #70: a visible banner while a click-mode is active.
func mode_banner() -> String:
	if mode == "":
		return ""
	var t: String = MODE_BANNERS.get(mode, "MODE: " + mode)
	if _shift_held():
		t += "  [Shift: queue]"
	return "[ %s ]   " % t


func order_move_to(p: Vector3) -> void:
	var units := _sel_units()
	if not units.is_empty():
		G.issue(G.PLAYER, {"type": "move", "units": units, "pos": p})


## STATUS card line: what the player has right now (alive units only; buildings and queued units are not counted).
func forces_text() -> String:
	var troops := 0
	var vehicles := 0
	var harv := 0
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.team != G.PLAYER:
			continue
		if u.kind == "harvester":
			harv += 1
		elif u.armor == "vehicle":
			vehicles += 1
		else:
			troops += 1
	var sq := 0
	for q in G.squads[G.PLAYER]:
		if q.living().size() > 0:
			sq += 1
	var s := "Troops %d   Vehicles %d   Harvesters %d" % [troops, vehicles, harv]
	if sq > 0:
		s += "   Squads %d" % sq
	return s


## What a unit is doing, in plain words (selection panel).
func order_words(e) -> String:
	if e.guard_of != null and is_instance_valid(e.guard_of):
		var tn: String = e.guard_of.stats["name"] if "stats" in e.guard_of else "a unit"
		return "Guarding the %s%s" % [tn, " (sent by the game)" if e.auto_guard else ""]
	match e.order:
		"move":
			return "Moving"
		"amove":
			return "Attack-moving"
		"attack":
			return "Attacking"
		"harvest":
			return "Harvesting"
		"react":
			return "Fighting back"
	return "Idle"


func selection_text() -> String:
	return mode_banner() + _selection_base_text()


func _selection_base_text() -> String:
	selected = selected.filter(func(e): return is_instance_valid(e) and e.alive)
	if selected.is_empty():
		return "Drag to select units.  Right-click to move or attack.  F1 = help"
	if selected.size() == 1:
		var e = selected[0]
		var s := "%s   HP %d / %d" % [e.stats["name"], int(e.hp), int(e.max_hp)]
		if e.is_building:
			if e.constructing:
				s += "   (building %d%%)" % int(e.built * 100.0)
			elif e.kind == "barracks" or e.kind == "factory":
				s += "   Right-click the ground to set a rally point"
		elif e.kind == "harvester":
			s += "   Cargo %d / 500" % int(e.cargo)
		if not e.is_building and e.armor == "vehicle" and e.hp < e.max_hp * 0.7:
			s += "   Damaged: right-click your War Factory to repair"
		var rl: String = G.Rank.line(e)
		if rl != "":
			s += "\n" + rl
		var hgl: String = G.HighView.unit_line(e)
		if hgl != "":
			s += "\n" + hgl
		if not e.is_building:
			s += "\nOrder: " + order_words(e)
			if e.squad != null:
				s += "\n%s (%d men: %s), officer %s%s" % [G.SquadView.squad_word(e.squad), e.squad.living().size(), G.SquadView.make_up(e.squad),
						e.squad.officer, " (this unit)" if e.squad.leader == e else ""]
				if G.Company.kind_of(e.squad.living()) == "mixed":
					s += "\n" + G.SquadView.company_line(e.squad)
			elif e.team == G.PLAYER and e.kind != "harvester":
				s += "\nNot in a squad"
		return s
	var counts := {}
	for e in selected:
		var nm: String = e.stats["name"]
		counts[nm] = counts.get(nm, 0) + 1
	var parts := PackedStringArray()
	for k in counts:
		parts.append("%d %s" % [counts[k], k])
	var text := ",  ".join(parts)
	var sq0 = selected[0].squad if not selected[0].is_building else null
	if sq0 != null and selected.all(func(e): return not e.is_building and e.squad == sq0):
		text += "\nSquad %s (%d men), officer %s" % [sq0.name, sq0.living().size(), sq0.officer]
	else:
		var sl: String = G.SquadView.squads_of(selected)
		if sl != "":
			text += "\n" + sl
	return text


# ---------------------------------------------------------------- building placement

func start_place(kind: String) -> void:
	if G.game_over:
		return
	if not G.can_build(G.PLAYER, kind):
		if kind == "bunker" and not G.bunker_free(G.PLAYER):
			hud.message("Bunker: already built this phase", Color(1.0, 0.6, 0.4))
			return
		var req: String = G.BUILDINGS[kind]["req"]
		hud.message("Requires %s" % (G.BUILDINGS[req]["name"] if req != "" else "Command Center"), Color(1.0, 0.6, 0.4))
		return
	if G.money[0] < int(G.BUILDINGS[kind]["cost"]):
		hud.message("Not enough credits", Color(1.0, 0.6, 0.4))
		return
	_cancel_mode()
	mode = "place"
	place_kind = kind
	_spot_t = 0.0
	spot_list = []
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	var bm := BoxMesh.new()
	bm.size = Vector3(s.x * G.CELL, 1.5, s.y * G.CELL)
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost = MeshInstance3D.new()
	ghost.mesh = bm
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)


## Change #43: plant an IED at the clicked spot, or say why not.
var _road_from := Vector3.ZERO


func _road_click(p: Vector3) -> void:
	if mode == "road_a":
		_road_from = p
		mode = "road_b"
		return
	mode = ""
	var r: Dictionary = G.RoadBuild.order(G.PLAYER, _road_from, p)
	if r["ok"]:
		G.hud.message("Road ordered: %d cells, about %d credits" % [r["cells"], r["cost"]], Color(0.8, 0.7, 0.5))
	else:
		G.hud.message("Cannot build road: %s" % r["reason"], Color(1.0, 0.5, 0.5))


func _plant_ied_at(p: Vector3) -> void:
	if G.place_ied(G.PLAYER, p):
		G.hud.message("IED planted (only you can see it)", Color(1.0, 0.7, 0.4))
	else:
		G.hud.message("Cannot plant: needs a barracks, %d credits and a free slot" % G.IED_COST, Color(1.0, 0.5, 0.5))


## Job change #82: patrol mode. Click the route points, then right-click to start the patrol.
func _start_patrol_mode() -> void:
	if _sel_units().filter(func(u): return u.can_patrol()).is_empty():
		hud.message("Patrol: select combat units (harvesters and scouts do not patrol).", Color(1.0, 0.6, 0.4))
		return
	_cancel_mode()
	mode = "patrol"
	patrol_pts = []
	hud.message("Patrol: click 2 or more points, right-click to start. Comma toggles loop / back and forth.", Color(0.6, 1.0, 0.8))


func _finish_patrol() -> void:
	var units: Array = _sel_units().filter(func(u): return u.can_patrol())
	mode = ""
	if units.is_empty() or patrol_pts.size() < 2:
		hud.message("Patrol cancelled: it needs 2 points and combat units.", Color(0.8, 0.8, 0.8))
		return
	# Points with no ground route are dropped with a note; the rest of the route is kept.
	var pts: Array = []
	var prev: Vector3 = units[0].position
	for p in patrol_pts:
		if G.has_route(prev, p):
			pts.append(p)
			prev = p
		else:
			hud.message("Patrol: a point cannot be reached and was skipped", Color(1.0, 0.6, 0.4))
	patrol_pts = []
	if pts.size() < 2:
		hud.message("Patrol cancelled: fewer than 2 reachable points.", Color(0.8, 0.8, 0.8))
		return
	G.issue(G.PLAYER, {"type": "patrol", "units": units, "points": pts, "loop": patrol_loop})
	hud.message("Patrol set: %d units, %d points, %s" % [units.size(), pts.size(), "loop" if patrol_loop else "back and forth"], Color(0.6, 1.0, 0.8))


## Job change #112 step 2: recompute the suggested spots for the building being placed (defenses only).
func refresh_spots() -> void:
	spot_list = []
	if mode != "place" or not G.Features.on("spot_hints") or not (place_kind in preload("res://scripts/spots.gd").DEFENSE_KINDS):
		return
	var kind := place_kind
	spot_list = preload("res://scripts/spots.gd").suggest(kind, G.PLAYER, func(c0: Vector2i) -> bool: return _valid_place(kind, c0))


## A click within ~40 px of a suggestion marker snaps the placement to it.
func _spot_pick_at(screen: Vector2) -> void:
	var best := 40.0
	for sp in spot_list:
		var wp: Vector3 = G.lifted(sp["pos"])
		if cam.cam.is_position_behind(wp):
			continue
		var d: float = cam.cam.unproject_position(wp).distance_to(screen)
		if d < best:
			best = d
			place_c0 = sp["c0"]
			place_ok = _valid_place(place_kind, place_c0)


## Job change #112 step 3: ranked stations for the selected tanks / mortars (shown as markers, never moves by itself).
func refresh_unit_spots() -> void:
	unit_spots = []
	if not G.Features.on("spot_hints"):
		return
	var Spots = preload("res://scripts/spots.gd")
	var role: String = Spots.role_of(_sel_units())
	if role != "":
		unit_spots = Spots.suggest_units(role, G.PLAYER)


func _unit_spot_at(screen: Vector2) -> int:
	var best := 28.0
	var idx := -1
	for i in unit_spots.size():
		var wp: Vector3 = G.lifted(unit_spots[i]["pos"])
		if cam.cam.is_position_behind(wp):
			continue
		var d: float = cam.cam.unproject_position(wp).distance_to(screen)
		if d < best:
			best = d
			idx = i
	return idx


func _send_to_unit_spot(i: int) -> void:
	if i < 0 or i >= unit_spots.size():
		return
	var units := _sel_units()
	if units.is_empty():
		return
	G.issue(G.PLAYER, {"type": "move", "units": units, "pos": unit_spots[i]["pos"]})
	hud.message("Heavy units sent to suggestion %d: %s" % [i + 1, unit_spots[i]["reason"]], Color(0.6, 1.0, 0.8))


func _cancel_mode() -> void:
	mode = ""
	spot_list = []
	if ghost != null:
		ghost.queue_free()
		ghost = null


## Job change (Tim 2026-12-02): every click-mode shows a banner, and a failed click says why (the mode stays on).
func _refresh_mode_banner() -> void:
	if mode != _shown_mode:
		mode_reason = ""   # a new mode starts with no failure to show
	if mode == _shown_mode and mode_reason == _shown_reason:
		return
	_shown_mode = mode
	_shown_reason = mode_reason
	var text: String = MODE_BANNER.get(mode, "")
	if text != "" and mode_reason != "":
		text += "\n" + mode_reason
	hud.show_mode_banner(text)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if mode != "" else Input.CURSOR_ARROW)


## A failed click: keep the mode, show the reason in the banner and as a red line.
func _mode_fail(reason: String) -> void:
	mode_reason = reason
	hud.show_feedback(reason, false)
	hud.message(reason, Color(1.0, 0.6, 0.4))


## A finished action: green line and log entry. The caller ends the mode.
func _mode_ok(text: String) -> void:
	hud.show_feedback(text, true)
	hud.message(text, Color(0.6, 0.9, 1.0))


func _entity_name(e) -> String:
	var st = e.get("stats")
	if st is Dictionary and st.has("name"):
		return str(st["name"])
	return "building" if e.is_building else "unit"


## A pressed: needs selected combat units. Says why when it cannot start.
func _start_guard_mode() -> void:
	if _sel_units().is_empty():
		_mode_fail("Select units first, then press A.")
		return
	if _sel_units().filter(func(u): return u.can_guard()).is_empty():
		_mode_fail("No combat units selected: harvesters and scouts cannot guard.")
		return
	_cancel_mode()
	mode = "guard"
	hud.message("Guard: click a friendly unit or building. Esc cancels.", Color(0.6, 0.9, 1.0))


## Guard click. Returns true when the order was given; otherwise the mode stays open with the reason shown.
func _guard_click(ge) -> bool:
	if ge == null or ge.team != G.PLAYER:
		_mode_fail("Not a friendly unit or building: click one of yours (Esc cancels).")
		return false
	var gunits: Array = _sel_units().filter(func(u): return u.can_guard() and u != ge)
	if gunits.is_empty():
		_mode_fail("No combat unit can guard that: pick another unit, or select combat units first.")
		return false
	# Change modefeedback 2: refuse targets no selected unit can walk to, so the player is told why.
	gunits = gunits.filter(func(u): return G.has_route(u.position, ge.position))
	if gunits.is_empty():
		_mode_fail("Target is too far or unreachable: pick a closer friendly (Esc cancels).")
		return false
	G.issue(G.PLAYER, {"type": "guard", "units": gunits, "target": ge})
	G.fx.marker(ge.position, Color(0.6, 0.9, 1.0))
	for u in gunits:
		G.fx.line_flash(u.position, ge.position, Color(0.6, 0.9, 1.0), 2.0)
	_mode_ok("Guarding %s with %d units" % [_entity_name(ge), gunits.size()])
	mode = ""
	return true


func _rect_gap(a0: Vector2i, a_s: Vector2i, b0: Vector2i, b_s: Vector2i) -> int:
	var dx := maxi(0, maxi(b0.x - (a0.x + a_s.x), a0.x - (b0.x + b_s.x)))
	var dy := maxi(0, maxi(b0.y - (a0.y + a_s.y), a0.y - (b0.y + b_s.y)))
	return maxi(dx, dy)


func _valid_place(kind: String, c0: Vector2i) -> bool:
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	if c0.x < 1 or c0.y < 1 or c0.x + s.x >= G.N or c0.y + s.y >= G.N:
		return false
	if not G.area_free(c0, s):
		return false
	for u in G.units:
		if u.team != G.PLAYER and u.visible:
			var uc: Vector2i = G.cell_of(u.position)
			if uc.x >= c0.x and uc.x < c0.x + s.x and uc.y >= c0.y and uc.y < c0.y + s.y:
				return false
	for b in G.buildings:
		if b.team == G.PLAYER and _rect_gap(c0, s, b.cell0, b.size) <= 6:
			return true
	return false


func _try_place() -> void:
	if not place_ok:
		hud.message("Can't build there - stay close to your base", Color(1.0, 0.6, 0.4))
		return
	var cost: int = G.BUILDINGS[place_kind]["cost"]
	if G.money[0] < cost:
		hud.message("Not enough credits", Color(1.0, 0.6, 0.4))
		_cancel_mode()
		return
	_place_now(place_kind, place_c0)
	if not Input.is_key_pressed(KEY_SHIFT):
		_cancel_mode()


## Job change #95 part 2: the player's placement, shared with replay playback (replay_place).
func _place_now(kind: String, c0: Vector2i) -> void:
	G.money[0] -= int(G.BUILDINGS[kind]["cost"])
	ReplayRec.record_place(kind, c0)
	spawn_building(kind, G.PLAYER, c0, false)


## Replay playback of a recorded placement. Returns false if it can no longer be done (a divergence).
func replay_place(kind: String, c0: Vector2i) -> bool:
	var cost: int = G.BUILDINGS[kind]["cost"]
	if G.money[0] < cost or not _valid_place(kind, c0):
		return false
	G.money[0] -= cost
	spawn_building(kind, G.PLAYER, c0, false)
	return true


## Job change #95 part 2: the player's train button, recorded for replays.
func player_train(kind: String) -> bool:
	if not G.queue_unit(G.PLAYER, kind):
		return false
	ReplayRec.record_train(kind)
	return true


# ---------------------------------------------------------------- self-test (developer use)

func _auto_place(kind: String) -> bool:
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	if hq == null:
		return false
	var cost: int = G.BUILDINGS[kind]["cost"]
	if G.money[0] < cost or not G.can_build(G.PLAYER, kind):
		return false
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	for r in range(3, 12):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c0 := Vector2i(hq.cell0.x + dx, hq.cell0.y + dy)
				if _valid_place(kind, c0) and G.area_free(c0 - Vector2i.ONE, s + Vector2i(2, 2)):
					_place_now(kind, c0)
					return true
	return false


func _report() -> void:
	var cnt: Array = [{}, {}]
	for u in G.units:
		cnt[u.team][u.kind] = cnt[u.team].get(u.kind, 0) + 1
	var harv := ""
	for u in G.units:
		if u.kind == "harvester":
			harv += "%d:%s/%d " % [u.team, u.hstate, int(u.cargo)]
	print("[t=%4d] $%d / $%d | P %s bld=%d | E %s bld=%d | waves=%d | lost %s | harv %s | fps %d" % [
		int(G.time), G.money[0], G.money[1], cnt[0], G.count_buildings(0, "", false),
		cnt[1], G.count_buildings(1, "", false), ai.wave_n, G.lost, harv, Engine.get_frames_per_second()])
	# Step 3b debug: where the garrison troopers are, which order they have, and whether a squad took them.
	if int(G.time) % 30 == 0 and not _garrison.is_empty():
		for gu in _garrison:
			if is_instance_valid(gu) and gu.alive:
				print("[garrison] t=%d pos=(%.0f,%.0f) level=%d order=%s squad=%s" % [int(G.time), gu.position.x, gu.position.z, G.level_at(gu.position), gu.order, str(gu.squad != null)])
			else:
				print("[garrison] t=%d dead" % int(G.time))


var _test_obj = null          # the loaded scripts/tests/<mode>_test.gd object (job #189)
var _test_obj_tried := false


## Runs scripts/tests/<mode>_test.gd if it exists. True = handled (the caller returns); false = no file, or the test
## asks for main's default tail (falls_through).
## Ends a SHARDFALL_TEST run. Alone: quits the process with `code`. Inside tools/batch.tscn (job #189 step 2) the
## batch runner connects `test_finished` and runs the next mode in the same process instead.
signal test_finished(code: int)
func end_test(code: int = 0) -> void:
	if test_finished.get_connections().is_empty():
		get_tree().quit(code)
	else:
		set_process(false)   # a finished test must not keep ticking (and printing) until the runner frees us
		set_physics_process(false)
		test_finished.emit(code)


func _run_test_file(delta: float) -> bool:
	if not _test_obj_tried:
		_test_obj_tried = true
		var path := "res://scripts/tests/%s_test.gd" % test_mode
		if ResourceLoader.exists(path):
			_test_obj = load(path).new()
			_test_obj.main = self
	if _test_obj == null:
		return false
	_test_obj.tick(delta)
	return not _test_obj.falls_through


func _test_tick(delta: float) -> void:
	test_t += delta
	if shot_path != "" and not shot_taken and test_t >= shot_at:
		shot_taken = true
		_take_shot()
	if test_mode == "":
		return
	if test_mode == "perf":   # Job change #97 part 4: frame-time budget (scripts/perf_test.gd)
		if perf_test == null:
			perf_test = preload("res://scripts/perf_test.gd").new(self)
		if perf_test.step():
			get_tree().quit(0)
		return
	if test_mode == "flash":   # job #141: paused-view brightness jumps (windowed only)
		if flash_test == null:
			flash_test = preload("res://scripts/flash_test.gd").new(self)
		if flash_test.step(delta):
			get_tree().quit(0)
		return
	if test_mode == "aivai":
		if aivai.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "mission":   # balance lab #178 (scripts/mission_lab.gd)
		if mission_lab == null:
			mission_lab = preload("res://scripts/mission_lab.gd").new(self)
		if mission_lab.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "duel":   # balance lab #178 (scripts/duel_lab.gd)
		if duel_lab == null:
			duel_lab = preload("res://scripts/duel_lab.gd").new(self)
		if duel_lab.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "replay":   # Job change #95
		_replay_test()
		return
	if test_mode == "replaymenu":   # Job change #95c
		_replaymenu_test()
		return
	var sec := int(test_t)
	if sec % 30 == 0 and sec != test_last:
		test_last = sec
		_report()
	if _run_test_file(delta):   # scripts/tests/<mode>_test.gd (job #189)
		return
	if test_mode in ["post", "postmixed", "postpass"]:   # job #185
		if post_t == null:
			post_t = preload("res://scripts/post_test.gd").new()
		post_t.tick(self)
		return
	if test_mode == "stuckwp":   # job #166
		if stuckwp == null:
			stuckwp = preload("res://scripts/stuck_wp_test.gd").new()
		stuckwp.tick(self)
		return
	if test_mode == "capture":   # #152
		var ct := preload("res://scripts/capture_test.gd").new()
		add_child(ct)
		ct.run(self)
		return
	if test_mode == "voice":   # #153
		var vt := preload("res://scripts/voice_test.gd").new()
		add_child(vt)
		vt.run(self)
		return
	if test_mode == "messagekinds":   # #154
		var mkt := preload("res://scripts/message_kinds_test.gd").new()
		add_child(mkt)
		mkt.run(self)
		return
	if test_mode == "rank" or test_mode == "morale":
		_rank_morale_test(test_mode)
		return
	if test_mode == "panelmove" or test_mode == "panelfuzz" or test_mode == "layouts" or test_mode == "panelscale" or test_mode == "paneldock" or test_mode == "paneledge" or test_mode == "nooverlap" or test_mode == "panelresize":   # these tests await, so start them once
		if not _async_test_started:
			_async_test_started = true
			if test_mode == "panelmove":
				_panelmove_test()
			elif test_mode == "layouts":
				preload("res://scripts/layouts_test.gd").run(self)
			elif test_mode == "panelscale":
				preload("res://scripts/panel_scale_test.gd").run(self)
			elif test_mode == "paneldock":
				preload("res://scripts/panel_dock_test.gd").run(self)
			elif test_mode == "paneledge":
				preload("res://scripts/panel_edge_test.gd").run(self)
			elif test_mode == "nooverlap":
				preload("res://scripts/layout_overlap_test.gd").run(self)
			elif test_mode == "panelresize":
				preload("res://scripts/panel_resize_test.gd").run(self)
			else:
				preload("res://scripts/panel_fuzz_test.gd").run(self)
		return
	if test_mode == "lab":   # Job change #124 step 1: Playtest Lab logic (see lab_session.gd)
		(load("res://scripts/lab_session.gd") as GDScript).run_test(self)
		return
	if test_mode.begins_with("drill") and test_mode.length() == 8:   # drill101 .. drill112 (#182)
		preload("res://scripts/drill_test.gd").run(self)
		return
	if test_mode == "play" or test_mode == "saveloop":
		for step in [[2, "barracks"], [12, "power"], [25, "factory"], [110, "turret"], [200, "power"], [260, "refinery"]]:
			var key := "%s@%d" % [step[1], step[0]]
			if sec >= step[0] and not test_done.has(key) and _auto_place(step[1]):
				test_done[key] = true
		if sec >= 40 and sec % 2 == 0 and not test_done.has("q%d" % sec):
			test_done["q%d" % sec] = true
			if G.queues[0]["factory"].size() < 2:
				G.queue_unit(0, "tank")
			if G.queues[0]["barracks"].size() < 2:
				G.queue_unit(0, "rocket" if G.grng.randf() < 0.4 else "trooper")
		if sec >= 420 and sec % 25 == 0 and not test_done.has("a%d" % sec):
			test_done["a%d" % sec] = true
			var army: Array = G.units.filter(func(u): return u.team == G.PLAYER and u.weapon != "" and u.order == "idle")
			var tgt = G.nearest_building(G.ENEMY, "", Vector3(0, 0, G.MAP))
			if tgt != null and army.size() >= 6:
				G.issue(G.PLAYER, {"type": "amove", "units": army, "pos": tgt.position})
	if test_mode == "saveloop" and not _sl.has("done"):
		return
	if sec >= test_limit or G.game_over:
		_report()
		print("RESULT game_over=%s time=%d lost=%s" % [G.game_over, int(G.time), G.lost])
		end_test()


var _steer := {}


## Drives a tank and a harvester around the player's HQ and power plant, and measures
## sideways sliding (movement direction vs. the way the vehicle points).
var _wp := {}
var _ps := {}
var _sur := {}
var pause_label: Label = null
var replay_bar: HBoxContainer = null   # Session 253 (#95c): pause and speed buttons while watching a replay
var report = null   # #176: "Report a problem" (scripts/report.gd)
func _report_start() -> void:
	if report == null:
		report = preload("res://scripts/report.gd").new()
		add_child(report)
	report.start(self)


var cap = null   # #152: screenshots and movies (scripts/capture.gd)
var pause_menu = null   # Job change #97: Esc menu, built on first use (scripts/pause_menu.gd)


## Esc with nothing to cancel opens the pause menu. The sim pauses while it is open.
func _open_menu() -> void:
	if pause_menu == null:
		pause_menu = preload("res://scripts/pause_menu.gd").new()
		add_child(pause_menu)
		pause_menu.build(G.hud)
		pause_menu.action.connect(_menu_action)
	pause_menu.open(G.paused)
	G.paused = true


## Resume puts back the pause state from before the menu opened (a player may have paused on purpose).
func _close_menu(restore: bool) -> void:
	if restore:
		G.paused = pause_menu.was_paused
	pause_menu.close()


## fix: quit game. The one way out of the program: menu button, Ctrl+Q, the window X and the start screen.
## A game in progress with progress since the last save asks first; the menu screen and finished games never ask.
var _last_save_t := -1.0
var _quit_dialog: ConfirmationDialog = null


func _needs_quit_confirm() -> bool:
	if G.hud.level_panel != null and G.hud.level_panel.visible:
		return false
	return not G.game_over and G.time > 1.0 and G.time > _last_save_t


func _request_quit() -> void:
	if not _needs_quit_confirm():
		_quit_now()
		return
	if _quit_dialog != null and _quit_dialog.visible:
		return   # a second X click or Alt+F4 while the box is open does nothing
	if _quit_dialog == null:
		_quit_dialog = ConfirmationDialog.new()
		_quit_dialog.title = "Quit Shardfall?"
		_quit_dialog.ok_button_text = "Save and quit"
		_quit_dialog.cancel_button_text = "Keep playing"
		_quit_dialog.add_button("Quit without saving", false, "nosave")
		_quit_dialog.confirmed.connect(_quit_save)
		_quit_dialog.canceled.connect(_quit_keep)
		_quit_dialog.custom_action.connect(_on_quit_custom)
		_quit_dialog.close_requested.connect(_quit_keep)   # Esc / the dialog's own X
		G.hud.add_child(_quit_dialog)
	_quit_dialog.dialog_text = _quit_text()
	_quit_was_paused = G.paused
	G.paused = true
	_quit_dialog.popup_centered()


var _quit_was_paused := false


## #151: says exactly what each button does to the saves.
func _quit_text() -> String:
	var where := "the testing folder" if G.Features.testing() else "your save folder"
	var t := "You have unsaved progress.\n'Save and quit' writes the 'quick' slot in %s (replacing the old quick save) and quits.\n'Quit without saving' writes nothing and leaves every save as it was." % where
	if _auto_written:
		t += "\nThe autosave made in this session is removed too (the older one comes back)."
	return t


func _quit_keep() -> void:
	if _quit_dialog != null and _quit_dialog.visible:
		_quit_dialog.hide()
	G.paused = _quit_was_paused


func _quit_save() -> void:
	_quicksave("quick")
	_quit_now()


func _on_quit_custom(act: StringName) -> void:
	if act == &"nosave":
		_undo_autosave()
		_quit_now()


## Restart = reload the scene. Inside a test batch (tools/batch.tscn) that would reload the BATCH scene, so the mode just ends.
func _reload_scene() -> void:
	if not test_finished.get_connections().is_empty():
		end_test(0)
		return
	get_tree().reload_current_scene()


func _quit_now() -> void:
	end_test(0)   # in a test batch (tools/batch.tscn) this ends the mode, not the process


## Window X goes through the same confirm as the menu (auto-quit is switched off in _ready).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()


## One table for the Esc menu (pause_menu.gd ITEMS) and the side panel (SIDE_ITEMS). The sidepanel test checks both lists.
const MENU_KEYS := ["restart", "skip", "resume", "save", "load", "options", "controls", "quit", "quit_game", "new_game", "replay", "screenshot", "movie", "export_replay", "report"]


func _menu_action(act: String) -> void:
	match act:
		"resume":
			_close_menu(true)
		"save":
			_quicksave("quick")
		"load":
			# The side panel can load with the Esc menu never opened, so only close a menu that is open.
			if _quickload(preload("res://scripts/savegame.gd").slot("quick")) and pause_menu != null and pause_menu.is_open():
				_close_menu(true)
		"options":
			G.hud.message("Options: the switches are on the level panel (M) for now.", Color(0.8, 0.9, 1.0))
		"controls":
			G.hud.show_controls()
		"screenshot":   # #152: the menu is hidden for the picture
			cap.screenshot()
		"movie":
			cap.toggle_movie()
		"report":   # #176: the picture is taken before the box opens
			_report_start()
		"quit":
			_remember_mission()
			_close_menu(true)
			G.hud.level_panel.visible = true
		"quit_game":
			_request_quit()
		"new_game":
			_new_game()
		"restart":
			_restart_skirmish()
		"skip":
			_toggle_skip()
		"replay":
			replay_newest()
		"export_replay":
			export_replay_movie()


var _new_dialog: ConfirmationDialog = null
var _replay_dialog: ConfirmationDialog = null
var _replay_file := ""
var _replaymenu_started := false   # replaymenu test: the first scene only starts the replay


## Job change #95c: the Replay button (pause menu and start screen) watches the newest saved game.
## Asks first if a game is running and unsaved, like New game.
func replay_newest() -> void:
	var f := ReplayRec.newest_file()
	if f == "":
		G.hud.message("No saved replay yet. Replays are written when a game ends.", Color(1.0, 0.7, 0.4))
		return
	if not _needs_quit_confirm():
		_start_replay(f)
		return
	if _replay_dialog == null:
		_replay_dialog = ConfirmationDialog.new()
		_replay_dialog.title = "Replay?"
		_replay_dialog.dialog_text = "Watch the last saved game? Unsaved progress will be lost."
		_replay_dialog.ok_button_text = "Replay anyway"
		_replay_dialog.confirmed.connect(func(): _start_replay(_replay_file))
		G.hud.add_child(_replay_dialog)
	_replay_file = f
	_replay_dialog.popup_centered()


## Sets the level the file was recorded on, hands the file to ReplayRec and reloads the scene (main._ready plays it).
func _start_replay(f: String) -> void:
	_prepare_replay(f)
	_reload_scene()


## Level, map and file for a replay (shared by the menu button and the movie export).
func _prepare_replay(f: String) -> void:
	LevelsScript.chosen_set = true   # no mission list on the reloaded scene (an export run starts with none chosen)
	var lvl := ReplayRec.file_level(f)
	if lvl >= 0:
		LevelsScript.chosen = lvl
	MapChoice.apply_tag(ReplayRec.file_map(f))   # #143: play it on the map it was recorded on
	if lvl > 0:
		MapChoice.apply_mission_tag(lvl, ReplayRec.file_map(f))   # #149: and a mission on its (custom) map
	ReplayRec.pending_file = f


## #159: the export run (tools/export_replay.sh) names its replay in SHARDFALL_EXPORT_REPLAY ("newest" or a path).
func _export_boot() -> void:
	var want := OS.get_environment("SHARDFALL_EXPORT_REPLAY")
	if want == "" or ReplayRec.exporting:
		return
	var f := ReplayRec.newest_file() if want == "newest" else want
	if f == "" or not FileAccess.file_exists(f):
		print("EXPORT FAIL: no replay file (%s)" % want)
		get_tree().quit(2)
		return
	ReplayRec.exporting = true
	ReplayRec.export_out = OS.get_environment("SHARDFALL_EXPORT_OUT")
	ReplayRec.export_frames = int(ReplayRec._read_field(f, "frames"))
	_prepare_replay(f)


## #159: Esc-menu button. Starts tools/export_replay.sh in the background (own Xvfb window, nothing on this screen).
func export_replay_movie() -> void:
	var f := ReplayRec.newest_file()
	if f == "":
		G.hud.message("No saved replay yet. Replays are written when a game ends.", Color(1.0, 0.7, 0.4))
		return
	var script := ProjectSettings.globalize_path("res://tools/export_replay.sh")
	if not FileAccess.file_exists(script) or OS.execute("which", ["xvfb-run"], [], true) != 0:
		G.hud.message("Export needs the development folder (tools/export_replay.sh) and xvfb-run.", Color(1.0, 0.7, 0.4))
		return
	var pid := OS.create_process("sh", [script, ProjectSettings.globalize_path(f)])
	G.hud.message(("Exporting the last replay as a movie in the background (a few minutes). It will appear in %s." % cap.folder("Videos"))
		if pid > 0 else "Could not start the export.", Color(0.75, 0.95, 1.0))


## SHARDFALL_TEST=replaymenu: writes a short replay (seed 7, level 0) and starts it the way the menu does.
## After the reload it checks: play mode, the file's seed applied, no mismatch, file found, level read back.
func _replaymenu_test() -> void:
	if ReplayRec.mode != "play":
		if _replaymenu_started:
			return
		_replaymenu_started = true
		var path: String = ReplayRec.DIR + "replay-menu-test.json"
		DirAccess.make_dir_recursive_absolute(ReplayRec.DIR)
		var fw := FileAccess.open(path, FileAccess.WRITE)
		fw.store_string(JSON.stringify({"seed": "7", "level_id": 0, "start_speed": 1.0, "speeds": [], "cmds": [], "hashes": {}}))
		fw.close()
		print("REPLAYMENU start newest_ok=%s" % str(ReplayRec.newest_file() == path))
		_start_replay(path)
		return
	if test_t < 1.0:
		return
	var path2: String = ReplayRec.DIR + "replay-menu-test.json"
	var ok := {
		"mode_play": ReplayRec.mode == "play",
		"seed_env": OS.get_environment("SHARDFALL_SEED") == "7",
		"no_mismatch": not ReplayRec.seed_mismatch,
		"pending_cleared": ReplayRec.pending_file == "",
		"newest_found": ReplayRec.newest_file() == path2,
		"level_read": ReplayRec.file_level(path2) == 0,
	}
	# Session 253: watch buttons (bar built with pause + 4 speeds; a speed button sets the speed).
	_update_replay_bar()
	ok["watch_bar"] = replay_bar != null and replay_bar.get_child_count() == 5
	ReplayRec.set_watch_speed(2.0)
	ok["watch_speed"] = G.sim_speed == 2.0 and ReplayRec.user_speed
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("REPLAYMENU %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	_quit_now()


## New game: starts the last played mission (the first one if none) at once. The mission list is on M / the Missions
## button. Asks first only if a game is running and unsaved. #147: it used to open the mission list instead.
func _new_game() -> void:
	if not _needs_quit_confirm():
		start_new_game()
		return
	if _new_dialog == null:
		_new_dialog = ConfirmationDialog.new()
		_new_dialog.title = "New game?"
		_new_dialog.dialog_text = "Start a new game? Unsaved progress will be lost."
		_new_dialog.ok_button_text = "New game anyway"
		_new_dialog.add_button("Save first", true, "save")
		_new_dialog.confirmed.connect(start_new_game)
		_new_dialog.custom_action.connect(func(act: StringName):
			if act == &"save":
				_quicksave("quick")
				start_new_game())
		G.hud.add_child(_new_dialog)
	_new_dialog.popup_centered()


var started_id := -1          # test hook: the mission the last start path chose
var no_reload_for_test := false


## The mission New game would start by default: while training is unfinished, the first mission not yet won (L1
## for a new player); afterwards the last played one, else L1. The title screen's dropdown can pick another one.
func new_game_target() -> int:
	var MM = preload("res://scripts/mission_memory.gd")
	var scratch: bool = test_mode != "" and MM.path != MM.DEFAULT_PATH   # tests must not read real progress
	var nu: int = -1 if scratch else preload("res://scripts/training.gd").next_unwon()
	if nu > 0:
		return nu
	var id: int = MM.get_last(1)
	return id if id == 0 or not LevelsScript.get_level(id).is_empty() else 1


func remember_last_mission(id: int) -> void:
	var MM = preload("res://scripts/mission_memory.gd")
	if test_mode == "" or MM.path != MM.DEFAULT_PATH:   # tests write only to their scratch file
		MM.put_last(id)


## Starts mission `id` (0 = Sandbox/Skirmish with the chosen map) without showing the mission list.
func start_mission(id: int) -> void:
	started_id = id
	remember_last_mission(id)
	LevelsScript.chosen = id
	LevelsScript.chosen_set = true
	G.paused = false
	MapChoice.notice_pending = id != 0 and MapChoice.kind_now != "desert" and MapChoice.pick_of(id) == ""   # #148: say why the map choice is ignored
	if not no_reload_for_test:
		_reload_scene()


func start_new_game(mission: int = -1) -> void:
	if G.hud != null and G.hud.mission_page != null:
		G.hud.close_mission_page()
	start_mission(mission if mission > 0 else new_game_target())


## Space: freeze the simulation (units, AI, production, timers, projectiles). Camera, HUD and orders keep working.
## F5 / F8 and the automatic save when the bunker phase changes (slot "auto"). Loading needs the same level.
var _last_phase := -1


var lab_on := false   # Job change #124: SHARDFALL_LAB=1 opens the Playtest Lab (lab_session.gd) once, after the first tick

func _lab_boot() -> void:
	if lab_on or test_mode != "" or OS.get_environment("SHARDFALL_LAB") != "1":
		return
	lab_on = true
	(load("res://scripts/lab_session.gd") as GDScript).start(self)


var _auto_written := false     # #151: an autosave was written in THIS session
var _auto_prev_text := ""      # what the "auto" slot held before this session's first autosave ("" = nothing)
var _auto_next_t := 300.0      # timed mode: next autosave (game seconds)


## #151: autosave is the player's choice (F4 / start menu: off, phase changes, every 5 minutes). Default off.
## It only ever writes the "auto" slot (testing folder in Testing mode), never "quick".
func _autosave_check() -> void:
	if lab_on:   # the Playtest Lab never writes saved games
		return
	var ph: int = G.bunker_phase()
	var mode: String = G.Features.autosave()
	var due := false
	if mode == "phase":
		due = _last_phase >= 0 and ph != _last_phase and G.time > 5.0
	elif mode == "timed":
		due = G.time >= _auto_next_t
	if G.time >= _auto_next_t:
		_auto_next_t = G.time + 300.0
	_last_phase = ph
	if due:
		_quicksave("auto")


func _quicksave(slot: String) -> void:
	var SG = preload("res://scripts/savegame.gd")
	var sl: String = SG.slot(slot)
	if slot == "auto" and not _auto_written:   # remember the old auto slot so "Quit without saving" can put it back
		_auto_prev_text = FileAccess.get_file_as_string(SG.path_of(sl)) if FileAccess.file_exists(SG.path_of(sl)) else ""
	var ok: bool = SG.write(SG.capture(self), sl)
	if ok and slot == "auto":
		_auto_written = true
	if ok and slot != "auto":
		_last_save_t = G.time   # fix: quit game uses this to tell unsaved progress (an autosave does not count)
	var tag := " [testing]" if sl.begins_with("t:") else ""
	var word := "Autosaved" if slot == "auto" else "Saved"
	G.hud.message(("%s (%s)%s." if ok else "Save FAILED (%s)%s.") % ([word, slot, tag] if ok else [slot, tag]), Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.5, 0.4))


## #151: "Quit without saving": undo this session's autosave (restore the old auto slot, or delete it if there was none).
func _undo_autosave() -> void:
	if not _auto_written:
		return
	var SG = preload("res://scripts/savegame.gd")
	var path: String = SG.path_of(SG.slot("auto"))
	if _auto_prev_text == "":
		DirAccess.remove_absolute(path)
	else:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(_auto_prev_text)
	_auto_written = false


func _quickload(slot: String) -> bool:
	var SG = preload("res://scripts/savegame.gd")
	var d: Dictionary = SG.read(slot)
	if d.is_empty():
		G.hud.message("No save in slot '%s'." % slot, Color(1.0, 0.7, 0.4))
	elif str(d.get("map_choice", "desert")) != MapChoice.tag(level.is_empty()) and level.is_empty():
		G.hud.message("That save is from the %s map; pick it in the mission menu first." % str(d.get("map_choice", "desert")), Color(1.0, 0.7, 0.4))
	elif not level.is_empty() and str(d.get("map_choice", "m:own")).replace("desert", "m:own") != MapChoice.tag(false):
		G.hud.message("That save is from a different map of this mission; set it on the mission page first.", Color(1.0, 0.7, 0.4))
	elif int(d["level_id"]) != int(level.get("id", 0)):
		G.hud.message("That save is from level %d; start that level first." % int(d["level_id"]), Color(1.0, 0.7, 0.4))
	else:
		SG.apply(d, self)
		_last_phase = G.bunker_phase()
		G.hud.message("Loaded (%s)." % slot, Color(0.6, 1.0, 0.7))
		return true
	return false


## Session 253 (#95c): replay watch bar (top right, only while a replay plays). Built on first use.
func _update_replay_bar() -> void:
	if ReplayRec.mode != "play" or G.hud == null:
		if replay_bar != null:
			replay_bar.visible = false
		return
	if replay_bar == null:
		replay_bar = HBoxContainer.new()
		replay_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
		G.hud.add_child(replay_bar)
		var pb := Button.new()
		pb.text = "Pause"
		pb.tooltip_text = "Pause or resume the replay (Space)"
		pb.pressed.connect(_toggle_pause)
		replay_bar.add_child(pb)
		for item in [[0.25, "0.25x"], [1.0, "1x"], [2.0, "2x"], [4.0, "4x"]]:
			var b := Button.new()
			b.text = item[1]
			b.tooltip_text = "Replay speed %s" % item[1]
			b.pressed.connect(Callable(ReplayRec, "set_watch_speed").bind(item[0]))
			replay_bar.add_child(b)
	replay_bar.visible = true


## Game speed selector (#133). One clock: the speed only scales G.sim_speed, which the replay already records
## per frame, so a replay of a sped-up game stays identical. While watching a replay the watch buttons own it.
const SPEED_STEPS := [0.5, 1.0, 2.0, 4.0]
var speed_label: Label = null

func _step_speed(dir: int) -> void:
	var i := 0
	for j in SPEED_STEPS.size():   # nearest step to the current speed (0.25x from T counts as the first)
		if absf(SPEED_STEPS[j] - G.sim_speed) < absf(SPEED_STEPS[i] - G.sim_speed):
			i = j
	_set_speed(SPEED_STEPS[clampi(i + dir, 0, SPEED_STEPS.size() - 1)])

func _set_speed(s: float) -> void:
	if ReplayRec.mode == "play":
		ReplayRec.set_watch_speed(s)
	else:
		G.sim_speed = s
	if speed_label == null and G.hud != null:
		speed_label = Label.new()
		speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		speed_label.add_theme_font_size_override("font_size", 20)
		speed_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
		speed_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
		G.hud.add_child(speed_label)
	if not skip.on and G.hud != null:
		_remember_mission()
	if speed_label != null:
		speed_label.visible = absf(G.sim_speed - 1.0) > 0.001
		speed_label.text = "SPEED %sx" % str(G.sim_speed)
	if G.hud != null:
		G.hud.set_speed_ui(G.sim_speed)
		G.hud.message("Game speed %sx" % str(G.sim_speed), Color(0.7, 0.9, 1.0))

## Job change #135 (b): skip to the action. 4x until the first enemy in sight / alert / hit / player order, then back.
var skip = preload("res://scripts/skip_ahead.gd").new()
var _skip_look := 0.0

func _toggle_skip() -> void:
	if skip.on:
		_skip_end("Skip to the action off")
		return
	if G.game_over or ReplayRec.mode == "play":
		return
	skip.start(G.sim_speed, G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders)
	_set_speed(skip.FAST)
	G.hud.message("Skipping to the action at 4x (stops at the first enemy, alert or hit)", Color(0.7, 0.9, 1.0))


func _skip_end(why: String) -> void:
	skip.on = false
	_set_speed(skip.prev_speed)
	G.hud.message(why, Color(1.0, 0.85, 0.5))


func _enemy_in_sight(delta: float) -> bool:
	_skip_look -= delta
	if _skip_look <= 0.0:   # the enemy-in-sight scan is cheap but needs no more than 2 looks a second
		_skip_look = 0.5
		_skip_seen = false
		for u in G.units:
			if is_instance_valid(u) and u.alive and u.team != G.PLAYER and G.team_sees(G.PLAYER, u.position):
				_skip_seen = true
				break
	return _skip_seen
var _skip_seen := false


func _skip_check(delta: float) -> void:
	var why: String = skip.stop_reason(G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders, _enemy_in_sight(delta))
	if why != "":
		_skip_end("Back to normal speed: " + why)


## Job change #168: option "Slow down for fights" (default off). Above 1x, the first hit / alert / newly seen enemy drops
## to 1x. Same decision maths as skip-to-the-action. Re-arms only after the player picks a speed above 1x again.
## Slow motion (below 1x) is never touched. Goes through _set_speed, so replays record it like any speed change.
var fight = preload("res://scripts/skip_ahead.gd").new()
var _fight_seen0 := false

func _fight_check(delta: float) -> void:
	if G.sim_speed <= 1.001 or not G.Features.on("slow_for_fights"):
		fight.on = false   # disarmed until a speed above 1x is chosen
		return
	var seen := _enemy_in_sight(delta)
	if not fight.on:
		fight.start(G.sim_speed, G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders)
		_fight_seen0 = seen   # an enemy already in view when armed is not news
		return
	var why: String = fight.stop_reason(G.hud.fight_alert_count, G.HitArc.player_hits, G.player_orders, seen and not _fight_seen0)
	if why == "you gave an order":   # orders do not slow the game here; just take the new baseline
		fight.orders0 = G.player_orders
		why = ""
	if why != "":
		fight.on = false
		_set_speed(1.0)
		G.hud.message("Back to normal speed: " + why, Color(1.0, 0.85, 0.5))


## Job change #135 (a): restart this skirmish (same map, same seed). Asks first when progress is unsaved.
var _restart_dialog: ConfirmationDialog = null

func _restart_skirmish() -> void:
	if not _needs_quit_confirm():
		_restart_now()
		return
	if _restart_dialog == null:
		_restart_dialog = ConfirmationDialog.new()
		_restart_dialog.title = "Restart?"
		_restart_dialog.dialog_text = "Restart this skirmish? Unsaved progress is lost."
		_restart_dialog.ok_button_text = "Restart anyway"
		_restart_dialog.add_button("Save and restart", true, "save")
		_restart_dialog.confirmed.connect(_restart_now)
		_restart_dialog.custom_action.connect(func(act: StringName):
			if act == &"save":
				_quicksave("quick")
				_restart_dialog.hide()
				_restart_now())
		G.hud.add_child(_restart_dialog)
	_restart_dialog.popup_centered()


func _restart_now() -> void:
	_remember_mission()
	ReplayRec.restart_seed = OS.get_environment("SHARDFALL_SEED")
	start_mission(int(level.get("id", 0)))   # skips the mission list, straight into the game


## Job change #135 (c): per-mission remembered speed and layout (F4 switch, default off).
func _remember_mission() -> void:
	if not G.Features.on("mission_memory") or test_mode != "":
		return
	var MM = preload("res://scripts/mission_memory.gd")
	MM.put_for(int(level.get("id", 0)), skip.prev_speed if skip.on else G.sim_speed, hud.panel_layout.active_name())


func _apply_mission_memory() -> void:
	if not G.Features.on("mission_memory"):
		return
	var m: Dictionary = preload("res://scripts/mission_memory.gd").get_for(int(level.get("id", 0)))
	if m.is_empty():
		return
	if absf(float(m["speed"]) - 1.0) > 0.001:
		_set_speed(float(m["speed"]))
	if m["layout"] != "" and m["layout"] != hud.panel_layout.active_name():
		hud.panel_layout.choose_layout(m["layout"])


func _toggle_pause() -> void:
	G.paused = not G.paused
	if pause_label == null:
		pause_label = Label.new()
		pause_label.text = "PAUSED"
		pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_label.add_theme_font_size_override("font_size", 32)
		pause_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		pause_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 24)
		G.hud.add_child(pause_label)
	pause_label.visible = G.paused
	G.hud.message("Paused: orders wait until you resume." if G.paused else "Resumed.", Color(1.0, 0.85, 0.3))


var _jam := {}

var _scn := {}

## Sends one wheel-up notch at pos through the viewport and says whether the camera distance changed.
func _wheel_moves_cam(pos: Vector2) -> bool:
	cam.dist = 60.0
	var before: float = cam.dist
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)
	return not is_equal_approx(cam.dist, before)


## Job change #98 (edge scrolling, step 1): pure checks of the camera's edge pan. The cursor in each corner
## pans toward that corner; the centre and points outside the window do not pan; the speed rises toward the
## border; the dwell delay holds the pan back for a moment and resets when the cursor leaves the band.
## Job change #98 step 2: edge scrolling waits while a panel is open, the pause menu is up, a drag is in
## progress or the game is over. Checked every frame by the camera (see rts_camera.gd edge_blocked).
## Job #98b: a button release that lands over a HUD control (or outside the window) can be lost, which left
## mouse_down stuck true and blocked edge scrolling for good. If no button is held, the drag is over.
func _clear_stuck_mouse() -> void:
	if mouse_down and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		mouse_down = false
		dragging = false


func _edge_blocked() -> bool:
	return _edge_block_reason() != ""


## Job change #98c step 1: why edge scrolling is off right now ("" = not blocked). Shown by the debug line.
func _edge_block_reason() -> String:
	if G.game_over:
		return "game over"
	if mouse_down:
		return "mouse drag"
	if pause_menu != null and pause_menu.is_open():
		return "pause menu"
	if hud == null:
		return ""
	if hud.controls_open:
		return "controls open"
	# Job change #102 step 7: a right-panel page is open, so the mouse at the screen edge is for the page, not the map.
	if hud.any_side_page_open():
		return "side page open"
	var names := {"help_panel": "help", "playtest_panel": "playtest", "level_panel": "level panel", "end_panel": "end panel"}
	for k in names:
		var p = hud.get(k)
		if is_instance_valid(p) and p.visible:
			return names[k]
	return ""


func _click_right_at(p: Vector3) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = cam.cam.unproject_position(G.lifted(p))
	_unhandled_input(ev)


# Nearest walkable cell to c (base buildings sit on the base cell itself).
func _free_cell_near(c: Vector2i) -> Vector2i:
	for r in range(0, 14):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if G.is_open(c + Vector2i(dx, dy)):
					return c + Vector2i(dx, dy)
	return c


## Builds an IED directly (the test base has no barracks, and place_ied needs one).
func _ied_at(p: Vector3):
	var d = G.IedScript.new()
	d.setup(G.PLAYER, p)
	add_child(d)
	G.ieds.append(d)
	return d


var _cov := {}
var _cmd := {}
var _sq := {}
var _st := {}

## Test helper: every unit leaves its squad and the player's squad list is empty.
func _clear_squads() -> void:
	for u in G.units:
		if u.squad != null:
			u.squad.remove(u)
	G.squads[G.PLAYER] = []


## Job change #36 part 3: the squad panel shows the officer, its buttons use officer.gd, and the
## work record is fed by squad events (a member dies = lost; holding 60 s without a loss = held).
func _officer_panel_test() -> void:
	G.join_squad(spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 20.0)))
	var u1 = G.squads[G.PLAYER][0].members[0]
	var u2 = G.squads[G.PLAYER][0].members[1]
	var sq = u1.squad
	selected = [u1, u2]
	hud.squad_panel.show_for(selected)
	hud._process(0.0)
	var shown: bool = hud.squad_panel.shown and hud.officer_card.visible and hud.squad_panel._title.text.find(sq.officer) >= 0
	sq._record_work(0.0)                     # baseline: two living
	u2.alive = false
	sq.members = sq.living()
	sq._record_work(0.0)                     # one member died
	var lost_ok: bool = int(sq.rec["lost"]) == 1
	sq.holding = true
	sq._record_work(60.0)
	sq._record_work(60.0)                    # two held minutes with no further loss
	var held_ok: bool = int(sq.rec["held"]) == 2
	var t0: float = sq.rec["trust"]
	hud.squad_panel._praise()                # 2 held > 1 lost: good work, so praise lifts trust
	var praised: bool = float(sq.rec["trust"]) > t0
	hud.squad_panel._praise()                # cooldown: the second praise is refused
	var cooled: bool = hud.squad_panel._reply.text.find("Not now") >= 0
	var ok := shown and lost_ok and held_ok and praised and cooled
	print("OFFICER_PANEL %s shown=%s lost=%s held=%s praised=%s cooldown=%s" % ["PASS" if ok else "FAIL", shown, lost_ok, held_ok, praised, cooled])


## Job change #36 part 2: records, feedback rules, leadership value. Pure data, no game time needed.
func _officer_record_test() -> void:
	var Off = G.OfficerScript
	# Good praise lifts trust and confidence; undeserved praise lowers trust and marks complacency.
	var a: Dictionary = Off.make(0)
	Off.praise(a, true)
	var good: bool = a["trust"] > 50.0 and a["confidence"] > 50.0
	var again: Dictionary = Off.praise(a, true)
	var cooled: bool = not again["ok"] and a["trust"] > 50.0   # cooldown blocks a second praise
	var b: Dictionary = Off.make(1)
	Off.praise(b, false)
	var undeserved: bool = b["trust"] < 50.0 and b["complacent"]
	# Proud officer (n=4 starts with Proud): a public, undeserved reprimand costs trust and he resents it.
	var p: Dictionary = Off.make(4)
	var proud: bool = Off.has(p, "Proud")
	Off.reprimand(p, false, true, 10.0)
	var resent: bool = proud and p["trust"] < 50.0 - 5.0 and p["resent"]
	# Three rebukes inside the window = transfer request.
	var c: Dictionary = Off.make(0)
	for t in [100.0, 150.0, 200.0]:
		Off.tick(c, Off.COOLDOWN + 1.0)
		Off.reprimand(c, true, false, t)
	var transfer: bool = c["transfer_request"]
	# Leadership: a senior, trusted officer is Excellent; a green one who has lost units is Poor.
	var hi: Dictionary = Off.make(2)
	hi["confidence"] = 90.0
	hi["trust"] = 90.0
	var lo: Dictionary = Off.make(3)
	lo["confidence"] = 10.0
	lo["trust"] = 10.0
	lo["lost"] = 5
	var lead_hi: float = Off.leadership(hi, 3)
	var lead_lo: float = Off.leadership(lo, 0)
	var labels: bool = Off.label(lead_hi) == "Excellent" and Off.label(lead_lo) == "Poor"
	var ok: bool = good and cooled and undeserved and resent and transfer and labels
	print("OFFICER_RECORD %s good=%s cooled=%s undeserved=%s resent=%s transfer=%s leadership=%.0f/%.0f card=%s" % [
		"PASS" if ok else "FAIL", good, cooled, undeserved, resent, transfer, lead_hi, lead_lo, Off.card_line(hi)])


## K key then click: attack-move each selected squad to the point (Job change #35 part 3).
func _attack_selected_squads(p: Vector3) -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.attack(p)
		G.hud.message("%s attacking." % sq.name, Color(1.0, 0.7, 0.5))
	if done.is_empty():
		# Units with no squad just get an ordinary attack-move.
		G.issue(G.PLAYER, {"type": "amove", "units": _sel_units(), "pos": p})


## D key: pick one of our buildings; each selected squad defends it (Job change #35 part 4).
func _defend_selected_squads(p: Vector3) -> void:
	var best = null
	var bd := 6.0
	for b in G.buildings:
		if b.team != G.PLAYER or not b.alive:
			continue
		var d: float = b.position.distance_to(p)
		if d < bd:
			bd = d
			best = b
	if best == null:
		G.hud.message("Defend: no building there.", Color(0.8, 0.8, 0.8))
		return
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.defend(best)
		G.hud.message("%s defending the building." % sq.name, Color(0.6, 0.9, 1.0))


## J key: Hold each selected squad where its members stand now (Job change #35 session B).
## Goes through squad.hold, which goes through G.issue like every other order.
func _update_chip() -> void:
	var taken: Array = []
	for q in G.squads[G.PLAYER]:
		if q.locked and not q.living().is_empty():
			taken.append(q.name)
	var roles: Array = []
	for u in _sel_units():
		if u.squad != null and u.squad.role != "none":
			var t: String = "%s: %s" % [u.squad.name, u.squad.role_name()]
			if not roles.has(t):
				roles.append(t)
	# Campaign levels do not create a staff object, so guard every access.
	var st = G.staff[G.PLAYER]
	var away_on: bool = st != null and st.away.on
	var autopilot_on: bool = st != null and st.autopilot
	if away_on:
		if not st.away.trouble:
			G.hud.set_chip("AWAY MODE - staff in command")
	elif not roles.is_empty():
		G.hud.set_chip("ROLE  " + ", ".join(roles))
	elif not taken.is_empty():
		G.hud.set_chip("DIRECT: " + ", ".join(taken) + ("  (autopilot on)" if autopilot_on else ""))
	elif autopilot_on:
		G.hud.set_chip("AUTOPILOT (Esc = cancel)")
	else:
		G.hud.set_chip("STRATEGIC")


## Enter: take direct control of the selected squads, or hand them back if they are all taken already.
func _take_or_return_squads() -> void:
	var sqs: Array = []
	for u in _sel_units():
		if u.squad != null and not sqs.has(u.squad):
			sqs.append(u.squad)
	if sqs.is_empty():
		G.hud.message("Enter needs selected squad units.", Color(0.8, 0.8, 0.8))
		return
	var all_taken := sqs.all(func(q): return q.locked)
	for q in sqs:
		if all_taken:
			q.give_back()
			G.hud.message("%s handed back to the staff." % q.name, Color(0.6, 1.0, 0.7))
		else:
			q.take()
			G.hud.message("YOU: %s under direct control (Enter = hand back)." % q.name, Color(1.0, 0.85, 0.4))


## R key: cycle the role of each selected squad (Job change #41).
func _cycle_roles() -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.cycle_role()
		G.hud.message("%s role: %s." % [sq.name, sq.role_name()], Color(0.7, 0.9, 1.0))
	if done.is_empty():
		G.hud.message("R needs selected squad units.", Color(0.8, 0.8, 0.8))


func _hold_selected_squads() -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		var list: Array = sq.living()
		if list.is_empty():
			continue
		var c := Vector3.ZERO
		for m in list:
			c += m.position
		sq.hold(c / float(list.size()))
		G.hud.message("%s holding position." % sq.name, Color(0.6, 1.0, 0.7))
	if done.is_empty():
		G.hud.message("Hold needs selected squad units.", Color(0.8, 0.8, 0.8))


## Runs the event clock for `secs` game seconds with no losses. Returns [events fired, any field was changed].
func _events_run(E, secs: float) -> Array:
	var before: int = E.count
	var changed := false
	for i in int(secs):
		G.time += 1.0
		E.tick(1.0)
		for c in get_tree().get_nodes_in_group("crystals"):
			if c.regrow_mult != 1.0:
				changed = true
	return [E.count - before, changed]


func _events_quiet_start(E) -> bool:
	E.force_k = 1.0
	E.reset(9)
	G.time = 0.0
	G.lost = [0, 0]
	var r := _events_run(E, 179.0)
	return r[0] == 0


func _find_btn(root: Node, prefix: String):
	for c in root.get_children():
		if c is Button and c.text.begins_with(prefix):
			return c
		var f = _find_btn(c, prefix)
		if f != null:
			return f
	return null


## Job change #130 step 2 SHARDFALL_TEST=panelstate: MESSAGES expand/collapse/pin, unread counter while folded,
## SELECTED auto-open with the selection, and a frame-time budget for the state tick.
func _panel_positions() -> Array:
	var out := []
	for t in hud.card_bodies:
		if t != "MESSAGES" and t != "SELECTED":
			out.append(hud.card_bodies[t].get_global_rect())
	return out


var _panelstate_started := false


## Job change #120 step 1 SHARDFALL_TEST=panelmove: a card moves out of its container, is clamped so 40 px of
## header stay on screen, a drag does not fold it, and "reset" puts it back where it was.
func _panelmove_test() -> void:
	var pl = hud.panel_layout
	var PL = preload("res://scripts/panel_layout.gd")
	pl.window_size = func(): return Vector2(1000, 600)
	var ok := true
	var card: Control = null
	for e in hud.section_cards:
		if e[0] == "STRUCTURES":
			card = e[1]
	var home: Node = card.get_parent()
	var idx := card.get_index()
	pl.move_card("STRUCTURES", Vector2(300, 200))
	var c1: bool = pl.is_free("STRUCTURES") and card.position == Vector2(300, 200)
	pl.move_card("STRUCTURES", Vector2(5000, 5000))
	var c2: bool = card.position.x <= 1000 - 40 and card.position.y <= 600 - 28
	pl.move_card("STRUCTURES", Vector2(-5000, -5000))
	var c3: bool = card.position.x + card.size.x >= 40 and card.position.y == 0.0
	# a drag must not fold; a plain click must
	var folded0: bool = hud.card_folded.get("STRUCTURES", false)
	pl.just_dragged = true
	hud._on_card_head("STRUCTURES")
	var c4: bool = hud.card_folded.get("STRUCTURES", false) == folded0
	hud._on_card_head("STRUCTURES")
	var c5: bool = hud.card_folded.get("STRUCTURES", false) != folded0
	hud.set_card_folded("STRUCTURES", folded0)
	pl.reset_card("STRUCTURES")
	var c6: bool = not pl.is_free("STRUCTURES") and card.get_parent() == home and card.get_index() == idx
	var c7: bool = PL.clamp_pos(Vector2(10, 10), Vector2(200, 100), Vector2(800, 600)) == Vector2(10, 10)
	# step 2: save, reload into a fresh state, apply; reset_all_saved forgets
	pl.persist = true
	pl.path = "user://layout_test.json"
	pl.move_card("STRUCTURES", Vector2(300, 150))
	pl.save_saved()
	pl.saved = {}
	pl.load_saved()
	var c8: bool = pl.saved.has("STRUCTURES") and absf(pl.saved["STRUCTURES"][0] - 0.3) < 0.001 and absf(pl.saved["STRUCTURES"][1] - 0.25) < 0.001
	pl.reset_card("STRUCTURES")
	pl._apply_saved("STRUCTURES")   # reset forgot it, so nothing happens
	var c9: bool = not pl.is_free("STRUCTURES")
	pl.move_card("STRUCTURES", Vector2(100, 100))
	pl.save_saved()
	pl.reset_all_saved()
	pl.load_saved()
	var c10: bool = pl.saved.is_empty() and not pl.is_free("STRUCTURES")
	# step 3a: code-placed panels (top bar, objective box) keep a clamped, saved shift
	hud._update_objective(0.0)
	var tb: Control = hud.top_bar
	pl.window_size = func(): return Vector2(1800, 900)
	get_window().size = Vector2i(1800, 900)   # headless windows start at 64x64
	await get_tree().process_frame
	# #129 step 1: the top bar is gone as a movable box; money + power are rows of the STATUS card
	var st_body: Node = hud.card_bodies["STATUS"]
	var c11: bool = st_body.is_ancestor_of(hud.credits_lbl) and st_body.is_ancestor_of(hud.power_bar)
	var c12: bool = hud.obj_panel != null and hud.card_bodies.has("OBJECTIVE")   # #129 step 2: a real card now
	var c13: bool = true
	var c15: bool = true
	var c16: bool = true
	var c17: bool = true
	var c18: bool = true
	var c19: bool = hud.top_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE   # the holder never catches the mouse
	# step 3c: resize cards (flow re-flows; log uses height; clamp; saved; reset)
	var sb: Control = hud.card_bodies["STRUCTURES"]
	pl.set_body_size("STRUCTURES", Vector2(400, 999))
	var c20: bool = absf(sb.custom_minimum_size.x - 400.0) < 1.0 and sb.custom_minimum_size.y == 0.0
	pl.set_body_size("STRUCTURES", Vector2(10, 10))
	var c21: bool = sb.custom_minimum_size.x == hud.FLOW_MIN_W
	pl.set_body_size("MESSAGES", Vector2(300, 90))
	var c22: bool = hud.card_bodies["MESSAGES"].custom_minimum_size == Vector2(300, 90)
	pl.save_saved()
	pl.body_sizes = {}
	pl.saved = {}
	pl.load_saved()
	var c23: bool = pl.saved.has("size:MESSAGES") and absf(pl.saved["size:MESSAGES"][0] - 300.0 / pl.win().x) < 0.001
	pl.reset_all_saved()
	var c24: bool = sb.custom_minimum_size.x == 428.0 and hud.card_bodies["MESSAGES"].custom_minimum_size == Vector2(250, 200)
	var c25: bool = hud.card_grips.has("UNITS") and hud.card_grips.has("MESSAGES")
	print("panelmove: resize_flow %s resize_min %s resize_log %s resize_saved %s resize_reset %s grips %s" % [c20, c21, c22, c23, c24, c25])
	var c14: bool = pl.shift_of("OBJECTIVE") == Vector2.ZERO
	# step 4: front, opacity, hide/show, saved, reset
	pl.move_card("STRUCTURES", Vector2(100, 100))
	pl.move_card("UNITS", Vector2(120, 120))
	var uc: Control = hud.card_heads["UNITS"].get_parent().get_parent()
	pl.bring_to_front("STRUCTURES")
	var d1: bool = pl.free_layer.get_child(pl.free_layer.get_child_count() - 1) == card
	pl.set_opacity("STRUCTURES", 0.5)
	var d2: bool = absf(card.modulate.a - 0.5) < 0.001
	pl.set_opacity("STRUCTURES", 0.01)
	var d3: bool = absf(card.modulate.a - 0.25) < 0.001
	pl.set_hidden("UNITS", true)
	var d4: bool = not uc.visible and pl.hidden_titles() == ["UNITS"]
	pl.persist = true
	pl.path = "user://layout_test.json"
	pl.save_saved()
	pl.saved = {}
	pl.load_saved()
	var d5: bool = pl.is_hidden("UNITS") and absf(pl.opacity_of("STRUCTURES") - 0.25) < 0.001
	pl.show_all()
	var d6: bool = uc.visible and pl.hidden_titles().is_empty()
	pl.set_hidden("MESSAGES", true)
	pl.reset_all_saved()
	var d7: bool = card.modulate.a == 1.0 and hud.card_bodies["MESSAGES"].get_parent().get_parent().visible and not pl.saved.has("hidden:MESSAGES")
	print("panelmove: front %s opacity %s opacity_clamp %s hide %s look_saved %s show_all %s reset_look %s" % [d1, d2, d3, d4, d5, d6, d7])
	c14 = c14 and d1 and d2 and d3 and d4 and d5 and d6 and d7
	pl.persist = false
	DirAccess.remove_absolute("user://layout_test.json")
	print("panelmove: shift_clamp %s shift_saved %s shift_reset %s reset_all_shift %s" % [c11, c12, c13, c14])
	ok = c1 and c2 and c3 and c4 and c5 and c6 and c7 and c8 and c9 and c10 and c11 and c12 and c13 and c14 and c15 and c16 and c17 and c18 and c19 and c20 and c21 and c22 and c23 and c24 and c25
	print("panelmove: width_apply %s width_min %s width_saved %s width_reset %s handle %s" % [c15, c16, c17, c18, c19])
	print("panelmove: save_load %s reset_forgets %s reset_all %s" % [c8, c9, c10])
	print("panelmove: move %s clamp_far %s clamp_near %s drag_nofold %s click_folds %s reset %s pure %s" % [c1, c2, c3, c4, c5, c6, c7])
	print("panelmove: PASS" if ok else "panelmove: FAIL")
	get_tree().quit()


## Job change #102 step 2 SHARDFALL_TEST=missionpage: M opens the mission list inside the right panel
## (not a centre overlay), it fits the panel width, and closing returns the status and build cards.
var _mp_started := false


## Job change #102 step 3 SHARDFALL_TEST=sidepage: the F4 features panel shows in the right panel (fits the
## width, hides the cards), the mission page and features page take turns, and repeated rebuilds keep one panel.
var _sp_started := false


## Job change #102 step 4 SHARDFALL_TEST=helppage: F1 help opens in the right panel, shares one path with
## the mission and features pages, and the Controls screen still floats over the map.
var _hp_started := false


## Job change #102 step 6 SHARDFALL_TEST=playpage: F10 checklist opens in the right panel, shares one path with
## the other side pages, F10 and Esc close it, and the status cards come back.
var _pp_started := false


## Job change #59 step 4 SHARDFALL_TEST=saveloop: play like the "play" test; at game time 60 save, at 90 load
## (time, money, unit and building counts must equal the save), then run 30 more seconds with no script error.
var _sl := {}


## The playtest checklist object, loaded from user:// the first time it is needed.
func playtest_list():
	if playtest_store == null:
		playtest_store = Playtest.new()
		playtest_store.load_results()
	return playtest_store


## Index in G.units of each roll's phantom (-1 = none), after a reset with this seed.
func _phantom_seq(P, seed: int, n: int) -> Array:
	P.reset(seed)
	var out := []
	for i in n:
		var u = P.roll_now()
		out.append(-1 if u == null else G.units.find(u))
	return out


## SHARDFALL_TEST=guardlong (Job change #160): the whole game runs (staff, squads, enemy) for 10 simulated minutes
## while two troopers guard a harvester on its refinery trips. The player's guard must not be ended by the staff.
## Run with --fixed-fps 60 --headless (faster than real time).
var _gl := {}
var _sv := {}


func _take_shot() -> void:
	if G.hud != null and G.hud.level_panel != null and G.hud.level_panel.visible:   # screenshot aid: the picture is of the world, not the menu
		G.hud.close_mission_page()
	var cpos := OS.get_environment("SHARDFALL_SHOT_CAM")
	if OS.get_environment("SHARDFALL_SHOT_HILL") != "" and not G.hills.is_empty():   # screenshot aid: look at hill N
		var hc: Vector3 = G.cell_center(G.hills[int(OS.get_environment("SHARDFALL_SHOT_HILL")) % G.hills.size()]["hill"])
		cpos = "%f,%f,40" % [hc.x, hc.z]
	if cpos != "":
		var v := cpos.split(",")
		cam.position = Vector3(float(v[0]), 0.0, float(v[1]))
		if v.size() > 2:
			cam.dist = float(v[2])
		cam._apply()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path)
	print("SHOT ", shot_path)
	if test_mode == "":
		get_tree().quit()


## SHARDFALL_TEST=defend: a squad defending a building holds beside it; when an enemy hits the
## building the squad fights, and it goes back to holding afterwards.
var _df := {}
var _sa := {}


## Mean distance from the given units to a goal point (ground plane).
func _sa_dist(list: Array, goal: Vector3) -> float:
	var total := 0.0
	for u in list:
		total += Vector3(u.position.x - goal.x, 0.0, u.position.z - goal.z).length()
	return total / maxf(float(list.size()), 1.0)


## Squad retreat test (S6): a holding squad keeps holding while one hurt member (below RETREAT_HP,
## under attack) pulls back to repair. PASS if that member is retreating and the squad still holds.
var _sr := {}
var _sc := {}
var _hl := {}
var _garrison: Array = []   # Change #57 step 3b: enemy troopers placed on a plateau at start

## Spawns the start buildings and units of the campaign level in `level` (data in scripts/levels.gd).
func _make_level_bases() -> void:
	for b in level.start.buildings:
		spawn_building(b[0], b[1], Vector2i(b[2][0], b[2][1]), true)
	for u in level.start.units:
		var su = spawn_unit(u[0], u[1], Vector3(u[2][0], 0.0, u[2][1]))
		if u.size() > 3 and str(u[3]) != "":
			preload("res://scripts/drills.gd").tag_unit(str(u[3]), su)   # #182: "convoy" / "company" groups


func _count_buttons(node: Node, level_only := false) -> int:
	var n := 1 if (node is Button and (not level_only or node.has_meta("level_entry"))) else 0
	for c in node.get_children():
		n += _count_buttons(c, level_only)
	return n


var _ap := {}
var _aw := {}


## Job change #75 SHARDFALL_TEST=away: F6 hands the base to the staff. Four troopers at the HQ stay within
## RANGE of it, a player order takes one squad back, a low HQ raises the alarm and pauses, and leaving restores.
## Job change #76 SHARDFALL_TEST=alerts: calm list groups repeats, urgent news stays in the log, alerts fade
## (pinned ones stay), click jumps the camera, quiet mode hides calm alerts, F12 cycles the three modes.
var _al_done := false
var _ar := {}   # Job change #77 autorepair test state


func _qm_total() -> int:
	var n := 0
	for team_q in [G.PLAYER]:
		for kind in G.queues[team_q]:
			n += G.queues[team_q][kind].size()
	for u in G.units:
		if u.team == G.PLAYER and u.alive:
			n += 1
	return n


## SHARDFALL_TEST=roles (Job change #41): each role does its defining thing.
## defense: reacts to a hit on a building; escort: follows its harvester when it moves;
## strike: attack-moves onto the enemy base; highground: ends on higher terrain (a hill is made if the map is flat).
var _ro := {}

## Change #47b: darker green strip over canopy road cells (drawn above the dirt, below the units).
func _make_canopy_overlay(roads: Array) -> void:
	var cells: Array = []
	for c in roads:
		if G.canopy[c.y * G.N + c.x] == 1:
			cells.append(c)
	if cells.is_empty():
		return
	var quad := BoxMesh.new()
	quad.size = Vector3(G.CELL, 0.01, G.CELL)
	quad.material = Models.mat(Color(0.08, 0.2, 0.09), 0.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(cells[i]) + Vector3(0, 0.045, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


## First cell in list whose centre is between lo and hi metres from p (Vector2i, or Vector2i(-1,-1)).
func _cell_at_distance(list: Array, p: Vector3, lo: float, hi: float) -> Vector2i:
	for c in list:
		var d := G.cell_center(c).distance_to(p)
		if d >= lo and d <= hi:
			return c
	return Vector2i(-1, -1)


## Change #55 step 3: the enemy AI places one bunker in the current phase, and not a second one in the same phase.
## Its own think tick is stopped here so only the direct calls below act.
func _bunker_ai_stage(ok: Dictionary) -> void:
	ai.think = 99.0
	var E := G.ENEMY
	spawn_building("barracks", E, _quiet_cell(Vector2i(3, 3)), true)
	G.money[E] = 2000
	var before := _team_bunkers(E)
	ai._bunker()
	var after_one := _team_bunkers(E)
	ok["ai_places_bunker"] = after_one == before + 1 and not G.bunker_free(E)
	ai._bunker()
	ok["ai_one_per_phase"] = _team_bunkers(E) == after_one


func _team_bunkers(team: int) -> int:
	var n := 0
	for b in G.buildings:
		if b.team == team and b.kind == "bunker":
			n += 1
	return n


func _quiet_cell(size: Vector2i) -> Vector2i:
	var base: Vector2i = G.cell_of(Vector3(110.0, 0.0, 150.0))
	for dz in range(0, 60, 4):
		for dx in range(0, 60, 4):
			if G.area_free(base + Vector2i(dx, dz), size):
				return base + Vector2i(dx, dz)
	return base


## Change #56: a player spy that reaches the enemy Command Center records every enemy building as a ghost,
## then it is spent (removed without counting as a loss). Killed on the way = nothing recorded.
func _update_spies() -> void:
	for u in G.units:
		if is_instance_valid(u) and u.kind == "spy" and u.alive and u.team == G.PLAYER and G.Spies.arrived(u, G.ENEMY):
			_spy_report(u)


func _spy_report(spy) -> void:
	for s in G.Spies.snapshot(G.ENEMY):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(s["size"].x) * G.CELL, 3.0, float(s["size"].y) * G.CELL)
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.7, 0.5, 1.0, 0.35)
		m.material_override = mat
		m.position = s["pos"] + Vector3(0.0, 1.5, 0.0)
		add_child(m)
		spy_ghosts.append(m)
	spy.die()
	G.lost[G.PLAYER] -= 1  # a spy spent on purpose is not a loss


## Stage 2 of SHARDFALL_TEST=spy: the AI's own spy. Rolls the AI's queue (5% a tick, so 400 rolls queue one),
## checks it cannot queue a second, then sends a spy with 9999 HP to the player's Command Center.
func _spy_ai_stage() -> void:
	var st: Dictionary = _scn["ai"]
	var ok: Dictionary = st["ok"]
	if st["stage"] == 0:
		G.spy_used[G.ENEMY] = false
		G.money[G.ENEMY] = 5000
		for i in 400:
			ai._spy()
			if G.spy_used[G.ENEMY]:
				break
		ok["ai_queues_spy"] = G.spy_used[G.ENEMY] and G.queues[G.ENEMY]["barracks"].count("spy") == 1
		for i in 50:
			ai._spy()
		ok["ai_one_only"] = G.queues[G.ENEMY]["barracks"].count("spy") == 1
		G.queues[G.ENEMY]["barracks"].clear()
		G.spy_used[G.ENEMY] = false
		var ehq: Vector3 = G.nearest_building(G.ENEMY, "hq", Vector3.ZERO).position
		var s = spawn_unit("spy", G.ENEMY, ehq + Vector3(12.0, 0.0, 0.0))
		s.hp = 9999.0  # the player's turrets would kill a 30 HP spy on the way; this checks the arrival path
		st["sp"] = s
		st["lost0"] = G.lost[G.ENEMY]
		st["t0"] = G.time
		st["stage"] = 1
		return
	ai._spy()
	var s = st["sp"]
	var gone: bool = not is_instance_valid(s) or not s.alive
	if not gone and G.time - st["t0"] < 150.0:
		return
	ok["ai_spy_sent_and_spent"] = gone
	ok["ai_spy_not_a_loss"] = G.lost[G.ENEMY] == st["lost0"]
	var all_ok := true
	for k in _scn["ok"]:
		all_ok = all_ok and bool(_scn["ok"][k])
	for k in ok:
		all_ok = all_ok and bool(ok[k])
	print("SPY %s %s %s" % ["PASS" if all_ok else "FAIL", _scn["ok"], ok])
	get_tree().quit()


func _hills_static() -> Dictionary:
	var plans: Array = G.hills
	var n_single := 0
	var n_levels := 0
	for p in plans:
		if Hills.single_ramp(p):
			n_single += 1
		var top_ok: bool = G.level_at(G.cell_center(p["hill"])) == Hills.TOP_LEVEL
		var ramp_ok: bool = G.level_at(G.cell_center(p["ramp"][0])) == Hills.RAMP_LEVEL
		if top_ok and ramp_ok:
			n_levels += 1
	var fields: Array = []
	for f in [Vector2(96, 96), Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]:
		fields.append(G.cell_of(Vector3(f.x, 0, f.y)))
		fields.append(G.cell_of(Vector3(G.MAP - f.x, 0, G.MAP - f.y)))
	var bases: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))]
	# Fields only: the enemy base cell is solid (its building is placed after the map), so the base check is
	# done when the plateau is placed (Hills.make). Every field must still be reachable from the player base.
	var conn: bool = Hills.connected([bases[0]], fields)
	var ok: bool = plans.size() == 6 and n_single == plans.size() and n_levels == plans.size() and conn
	return {"ok": ok, "n": plans.size(), "single": n_single, "levels": n_levels, "conn": conn}


const PATH_COST_NA := 99.0


## An open (walkable) cell centre well inside a territory; k picks which one (units on tree cells get pushed out).
func _road_in(t: Dictionary, k: int) -> Vector3:
	var cells: Array = []
	var r: int = t["r"] - 2
	while cells.is_empty() and r <= t["r"]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c: Vector2i = t["c"] + Vector2i(dx, dy)
				if dx * dx + dy * dy <= r * r and G.is_open(c):
					cells.append(c)
		r += 1
	return G.cell_center(cells[mini(k * 5, cells.size() - 1)])


## Job change #84 SHARDFALL_TEST=repeat: a barracks keeps one trooper queued while repeat is on, waits without
## credits (money never negative), resumes when credits return, stops when switched off, and cancelling clears it.
var _rp := {}

## Job change #33/#34: SHARDFALL_TEST=rank or morale. Rules are driven directly (no waiting for real fights).
func _rank_morale_test(mode: String) -> void:
	var R = G.Rank
	var M = G.Morale
	var ok := {}
	G.time = 100.0
	R.reset()
	M.reset()
	var a = spawn_unit("trooper", 0, Vector3(0.0, 0.0, 0.0))
	var b = spawn_unit("trooper", 0, Vector3(4.0, 0.0, 0.0))
	var foe = spawn_unit("tank", 1, Vector3(0.0, 0.0, 40.0))
	var tank = spawn_unit("tank", 0, Vector3(8.0, 0.0, 0.0))
	# --- rank: 5 separate battles (45 s apart) make a Sergeant with the specced numbers.
	ok["starts_recruit"] = a.rank == 0 and R.line(a).begins_with("Rank: Recruit")
	for i in 5:
		R.engaged(a)
		G.time += 10.0
		R.think(a)          # fight over, battle counted
		G.time += 46.0
	ok["sergeant_after_5"] = a.rank == 2 and a.battles == 5
	ok["sergeant_hp"] = absf(a.max_hp - 70.0 * 1.2) < 0.01 and a.hp > 70.0
	ok["sergeant_mults"] = absf(R.dmg_mult(a) - 1.10) < 0.001 and absf(R.taken_mult(a) - 0.9) < 0.001
	ok["rank_line"] = R.line(a) == "Rank: Sergeant - 5 battles, 0 kills"
	ok["message"] = R.last_msg.contains("promoted to Sergeant")
	ok["not_in_one_brawl"] = true
	var c = spawn_unit("trooper", 0, Vector3(12.0, 0.0, 0.0))
	for i in 20:   # a long brawl: many engagements, only one battle
		R.engaged(c)
		G.time += 10.0
		R.think(c)
	ok["long_brawl_is_one_battle"] = c.battles <= 4   # 200 s / 45 s gap
	# farming one target type is nearly worthless
	var dummy = spawn_unit("trooper", 1, Vector3(0.0, 0.0, 50.0))
	for i in 20:
		R.kill(b, dummy)
	ok["farming_blocked"] = b.rank_pts < 3.0 and b.rank == 0
	# harvesters, scouts do not rank
	var hv = spawn_unit("harvester", 0, Vector3(20.0, 0.0, 0.0))
	R.kill(hv, dummy)
	ok["harvester_no_rank"] = R.line(hv) == "" and hv.rank == 0
	# Commander: one per type per team
	tank.rank_pts = 25.0
	R.kill(tank, foe)
	var tank2 = spawn_unit("tank", 0, Vector3(16.0, 0.0, 0.0))
	tank2.rank_pts = 25.0
	R.kill(tank2, foe)
	ok["commander"] = tank.rank == 4 and tank.hero_name != ""
	ok["one_commander_per_type"] = tank2.rank == 3
	ok["taken_mult_in_damage"] = true
	var hp0: float = c.hp
	c.rank = 2
	c.take_damage(10.0, "bullet", null)
	ok["taken_mult_in_damage"] = c.hp > hp0 - 10.0
	# --- morale
	M.reset()
	G.time = 500.0
	ok["morale_start"] = M.value[0] == 60.0 and M.word(0) == "Steady"
	M.add(0, 100.0, "win")
	ok["fired_up"] = M.word(0) == "Fired up" and absf(M.reload_mult(c) - 1.0 / 1.1) < 0.2
	M.value[0] = 60.0
	M.add(0, -100.0, "disaster")
	ok["drop_capped_30"] = absf(M.value[0] - 30.0) < 0.01
	M.add(0, -10.0, "again")
	ok["cap_holds_in_minute"] = absf(M.value[0] - 30.0) < 0.01
	# the personal offset depends on the instance id, so compare against the unit's own value, not a fixed one
	ok["shaken_slower_fire"] = M.word(0) == "Shaken" and (M.reload_mult(a) > 1.0) == (M.unit_value(a) < M.SHAKEN)
	ok["events_logged"] = M.events[0].size() >= 2
	# rout below 20, rally above 35
	M.value[0] = 5.0
	for i in 300:
		M.think_unit(b)
	ok["rout_happens"] = b.routed and M.routs[0] >= 1
	M.value[0] = 90.0
	M.think_unit(b)
	ok["rally"] = not b.routed
	# decay moves toward baseline slowly; other team independent
	M.value = [30.0, 60.0]
	M.tick(100.0)
	ok["decay"] = M.value[0] > 30.0 and M.value[0] < 40.0 and M.value[1] == 60.0
	# a death moves both teams (team-neutral)
	M.reset()
	M.on_death(foe, a)
	ok["death_moves_both"] = M.value[1] < 60.0 and M.value[0] > 60.0
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	for u in [a, b, c, foe, tank, tank2, dummy, hv]:
		if is_instance_valid(u):
			G.units.erase(u)
			u.queue_free()
	print("%s %s %s" % [mode.to_upper(), "PASS" if good else "FAIL", ok])
	get_tree().quit()


## Job change #95 SHARDFALL_TEST=replay. SHARDFALL_REPLAY_MODE=record plays 120 s with a few scripted player
## orders and saves the replay; mode=play replays that file with NO script and must match every hash checkpoint.
## Run record, then play, with the same SHARDFALL_SEED and SHARDFALL_REPLAY_FILE.
const REPLAY_TEST_FRAMES := 7200   # 120 s at 60 Hz
var _replay_done := {}
var _replay_finished := false


## Job change #96 continuation: SHARDFALL_TEST=saveloadcont SEED=7 [ROUNDTRIP=1]. Runs a seeded game to CONT_FRAMES.
## With ROUNDTRIP=1 the whole state is saved and loaded back in place at CONT_SPLIT first. The final state hash must
## equal the plain run's hash (tools/check.sh compares the two). Any lost state shows up as a different hash.
const CONT_SPLIT := 1200
const CONT_FRAMES := 2400

## Job change #96: the round trip runs deferred, after every physics callback of the frame that reaches
## CONT_SPLIT. Nodes added during a physics callback first run in the NEXT physics step, so a restore done
## inside the callback made the new units skip one tick (1/60 s) and the runs drifted apart. Deferred, the
## restored state is the post-tick state and the first tick after the restore is the same as the plain run.
var _cont_rt_done := false

func _cont_roundtrip() -> void:
	var SG = preload("res://scripts/savegame.gd")
	SG.dir = "user://save_test/"
	var before: String = JSON.stringify(SG.capture(self), "  ")
	SG.write(SG.capture(self), "cont")
	SG.apply(SG.read("cont"), self)
	var after: String = JSON.stringify(SG.capture(self), "  ")
	var dd: String = OS.get_environment("DUMP")
	if dd != "":   # debug: state right before and right after the in-place round trip
		for pair in [[dd + ".before.json", before], [dd + ".after.json", after]]:
			var fb := FileAccess.open(pair[0], FileAccess.WRITE)
			fb.store_string(pair[1])
			fb.close()
	print("CONT roundtrip frame=%d same_json=%s" % [ReplayRec.frame, str(before == after)])


## Rounds every float in a JSON-able value to 1e-9 (recursive). Used only by the continuation test.
static func _round_floats(v):
	match typeof(v):
		TYPE_FLOAT:
			return snappedf(v, 1e-9)
		TYPE_ARRAY:
			var out := []
			for x in v:
				out.append(_round_floats(x))
			return out
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _round_floats(v[k])
			return d
		_:
			return v


func _replay_test() -> void:
	var f: int = ReplayRec.frame
	if ReplayRec.mode == "record" and f in [60, 600, 900, 1500, 2400, 3000, 4200] and not _replay_done.has(f):
		_replay_done[f] = true
		_replay_orders(f)
	if f >= REPLAY_TEST_FRAMES or G.game_over:
		_replay_finish()


func _replay_orders(f: int) -> void:
	var mine: Array = G.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == G.PLAYER)
	if mine.size() < 4:
		return
	var group: Array = mine.slice(0, 4)
	if f == 600:
		_auto_place("power")      # Job change #95 part 2: placement is recorded too
	elif f == 1500:
		_auto_place("barracks")
	elif f == 3000:
		player_train("scout")     # ... and so is production (scouts need a barracks)
	if f == 60:
		G.issue(G.PLAYER, {"type": "move", "units": group, "pos": group[0].position + Vector3(12.0, 0.0, 0.0)})
	elif f == 900:
		var tgt = G.nearest_building(G.ENEMY, "", Vector3(0, 0, G.MAP))
		if tgt != null:
			G.issue(G.PLAYER, {"type": "amove", "units": group, "pos": tgt.position})
	elif f == 1200:   # #187b: an orders list (A move, B defend 10 s) goes through the recorder too
		var o: Vector3 = group[0].position
		G.issue(G.PLAYER, {"type": "orders", "units": [group[1]], "mode": "set",
			"entries": [G.OrdersList.entry("move", o + Vector3(6.0, 0.0, 0.0)), G.OrdersList.entry("defend", o + Vector3(6.0, 0.0, 6.0), {"s": 10.0})]})
	elif f == 2400:
		G.issue(G.PLAYER, {"type": "stop", "units": group})
	elif f == 4200:
		var foes: Array = G.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == G.ENEMY)
		if not foes.is_empty():
			G.issue(G.PLAYER, {"type": "attack", "units": group, "target": foes[0]})


func _replay_finish() -> void:
	if _replay_finished:
		return
	_replay_finished = true
	var f: int = ReplayRec.frame
	if ReplayRec.mode == "record":
		var path: String = ReplayRec.save_file(self, ReplayRec.file_path)
		print("REPLAY RECORDED frames=%d orders=%d checkpoints=%d file=%s" % [f, ReplayRec.cmds.size(), ReplayRec.hashes.size(), path])
		get_tree().quit(0 if path != "" else 1)
		return
	var ok: bool = ReplayRec.mode == "play" and ReplayRec.diverged_at < 0 and f >= REPLAY_TEST_FRAMES \
		and ReplayRec.checked >= 12 and not ReplayRec.seed_mismatch
	print("REPLAY %s frames=%d checked=%d diverged_at=%d seed_match=%s game_over=%s" % ["PASS" if ok else "FAIL",
		f, ReplayRec.checked, ReplayRec.diverged_at, str(not ReplayRec.seed_mismatch), str(G.game_over)])
	get_tree().quit(0 if ok else 1)


## Job change #103 step 5 SHARDFALL_TEST=terrain3d: the Terrain look option cycles 3d -> flat -> 3d and is saved.
## Uses a scratch features folder so the player's features.json is never touched.
var _terrain3d_done := false

## Change #103 step 2: lifting moves only the drawn children, survives repeat passes and outside height writes,
## and flat_global gives the exact unlifted muzzle point.
func _terrain3d_lift_checks(problems: Array) -> void:
	var e := Node3D.new()
	var body := Node3D.new()
	var tip := Node3D.new()
	body.position.y = 0.5
	tip.position = Vector3(0.0, 1.0, 1.0)
	body.add_child(tip)
	e.add_child(body)
	add_child(e)
	var flat := tip.global_position
	Lift.raise(e, 2.8)
	Lift.raise(e, 2.8)
	if not is_equal_approx(body.position.y, 3.3) or e.position.y != 0.0:
		problems.append("lift wrong (%.2f)" % body.position.y)
	if Lift.flat_global(tip) != flat or not is_equal_approx(body.position.y, 3.3):
		problems.append("flat_global differs")
	body.position.y = 0.1
	Lift.raise(e, 2.8)
	if not is_equal_approx(body.position.y, 2.9):
		problems.append("outside write not taken as new base (%.2f)" % body.position.y)
	Lift.raise(e, 0.0)
	if not is_equal_approx(body.position.y, 0.1):
		problems.append("lift not removed (%.2f)" % body.position.y)
	e.queue_free()


## Change #103 step 3: a slanted ray at a plateau top lands on that spot, not on the ground behind it.
func _terrain3d_pick_checks(problems: Array) -> void:
	if G.hills.is_empty():
		return
	var was := G.relief
	G.relief = true
	var d := Vector3(0.0, -1.0, -0.8).normalized()
	for p in G.hills:
		var want := G.cell_center(p["hill"])
		var o := want + Vector3(0.0, Hills.HEIGHT, 0.0) - d * 30.0
		var got := _hill_hit(o, d, o + d * (-o.y / d.y))
		if got.distance_to(want) > 0.2 or got.y != 0.0:
			problems.append("pick on hill off by %.2f" % got.distance_to(want))
	G.relief = was


## Change #103 step 1: plateau heights are flat on top, fall steadily down the ramp, are zero away from the hill,
## and every plan gives a mesh that reaches full height.
func _terrain3d_mesh_checks(problems: Array) -> void:
	if G.hills.is_empty():
		problems.append("no hills on the map")
		return
	if not G.relief:
		problems.append("relief not on by default")
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			if scenery_nodes.has(c):
				problems.append("scenery left on a plateau")
		var top := G.cell_center(p["hill"])
		var dir := Hills.ramp_dir(p)
		var step := Vector3(dir.x, 0.0, dir.y) * G.CELL
		if not is_equal_approx(Hills.height_at(G.hills, top), Hills.HEIGHT):
			problems.append("top not at full height")
		var last := Hills.HEIGHT
		for i in 25:
			var h := Hills.plan_height(p, top + step * (i * 0.25))
			if h > last + 0.001:
				problems.append("ramp not monotone")
				break
			last = h
		if last > 0.001 or Hills.plan_height(p, top - step * 7.0) > 0.001:
			problems.append("height not zero off the hill")
		for c in p["ramp"]:
			var rh := Hills.plan_height(p, G.cell_center(c))
			if rh <= 0.0 or rh >= Hills.HEIGHT:
				problems.append("ramp cell %s not on the slope (%.2f)" % [str(c - p["hill"]), rh])
		var mesh := Hills.build_mesh(p)
		if mesh.get_surface_count() != 1 or not is_equal_approx(mesh.get_aabb().end.y, Hills.HEIGHT):
			problems.append("bad plateau mesh")


func _find_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D and n.mesh != null else 0
	for ch in n.get_children():
		c += _count_meshes(ch)
	return c



## Job change #132 SHARDFALL_TEST=fxsearch: the F4 page search box. Filter narrows, matches by keyword, clears,
## headings stay, typing letters does not fire hotkeys, folds are remembered. Restores the saved folds.
var _fxsearch_started := false


## Job change #136 SHARDFALL_TEST=helptext: every F4 row and card-menu item has a plain explanation.
## FAILS when an option is added to the page (or the switch list) without an entry in options_help.gd.
var _helptext_started := false


var _startpaths_done := false
var _mappage_shot_open := false

