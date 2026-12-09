extends "res://scripts/game/game_sim.gd"
class_name ShardfallMain
## Builds the level, handles the player's mouse and keyboard, fog of war, and win/lose.


func _exit_tree() -> void:
	G.clear_hash()   # units die with this scene; other units must not query freed ones before the next rebuild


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
		"tests":   # #203: the card sits above the title, which stays
			toggle_test_card()
			return
	if what == "options" or what == "skirmish":   # the page opens over bare ground; closing it returns to the title
		title.suspend()
		G.hud.title_hold = true
		return
	title.close()


# ---------------------------------------------------------------- world building
