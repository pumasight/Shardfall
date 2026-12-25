# Shardfall - GPL-3.0-or-later
# Member variables and constants of the game scene (no logic). (layer of the main scene script, see docs/ARCHITECTURE.md)
extends Node3D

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


var title = null
var menu_backdrop := false   # true while the title / Options / mission list are up: units, buildings and crystals stay hidden


## Job visual #156 (2): once-a-second contextual tips and the guided first level (normal play only).
var _tip_t := 0.0
## Change #48 step 1: a river (water band) from edge to edge between the two bases, forest maps only.
## It runs along the diagonal x = y, bent aside near the map centre so the middle crystal field stays dry.
## Water cells are solid for ground units and are listed in G.water. No bridge yet: the bases are cut apart.
const RIVER_HALF := 3.0       # half width in cells (measured along x - y)
const RIVER_BEND := 20.0      # how far the river shifts away from the diagonal at the centre
## Change #48 step 2: a bridge across the river at the map centre (water cells with x+y in N..N+2).
## Opt-in with SHARDFALL_BRIDGE=1 until the bridge is buildable.
const BridgeScript = preload("res://scripts/bridge.gd")
## Change #48 step 4: a ferry raft across the river, at the crossing nearest the map centre.
## Opt-in with SHARDFALL_FERRY=1 (needs the river). See scripts/ferry.gd.
const FerryScript = preload("res://scripts/ferry.gd")
const TREES := ["tree_default", "tree_oak", "tree_detailed", "tree_fat", "tree_pineRoundA", "tree_pineRoundC", "tree_pineTallA", "tree_pineDefaultA", "tree_default_dark", "tree_oak_dark"]
const ROCKS := ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_largeE", "rock_largeF"]


## AI-vs-AI lab (#32): the enemy's start, point-mirrored onto the player's side. Cell mirror is
## (92 - x, 92 - y) for a building's top-left cell (corrected for its size); world mirror is (194 - x, 192 - z).
const ENEMY_START_BUILDINGS := [["hq", 78, 18], ["power", 73, 18], ["power", 88, 18], ["refinery", 79, 25],
	["barracks", 72, 22], ["factory", 84, 22], ["turret", 74, 30], ["turret", 84, 30], ["popup", 79, 31]]

var info_on := false   # change #58: key I toggles the hover info box
var scenery_kind := {}   # #104: obstacle cell -> "tree" or "rock" (filled by _cluster)
var hover_pos := Vector2(-99999.0, -99999.0)
var hover_t := 0.0
var hover_shown := false

const RESULT_DELAY := 2.0   # Job change #105 step 4: seconds between the outcome line and the result page
var _end_tween: Tween = null

## Job change #187: { cycles the armed post kind (none -> Hold -> High ground -> Defend -> Move -> Attack-move -> Wait -> none).
## While a kind is armed, a right-click on the ground adds that post to the end of the list (Alt+right-click: top).
const ORDERS_ARM := ["", "hold", "high", "defend", "move", "amove", "wait", "guard", "patrol", "retreat"]
const ORDERS_END := ["", "timer", "clear", "hp"]
const ORDERS_END_HINT := {"": "never", "timer": "after 20 s", "clear": "when the area is clear", "hp": "when hurt below 50%"}
var orders_arm := ""
var orders_end := ""         # end condition for the next post (see ORDERS_END)
var orders_top := false      # the card's "Insert at top" toggle (same as holding Alt)
var orders_first = null      # first point of a Patrol post (Vector3) while the second click is pending


var post_squad = null   # the squad waiting for its "Send to a spot" click
const MODE_BANNERS := {
	"place": "BUILD: click to place, right-click cancels",
	"rally": "RALLY POINT: click the ground",
	"post": "SEND SQUAD: click a spot, or one of your buildings to garrison it (Esc cancels)",
	"squad_attack": "ATTACK SQUAD: click the target (Shift keeps the mode)",
	"squad_defend": "DEFEND: click the building or area to guard",
	"road_a": "ROAD MODE: click the first point. Esc/right-click cancels",
	"road_b": "ROAD MODE: click the second point. Esc/right-click cancels",
	"ied": "MINE: click where to plant it",
	"amove": "ATTACK-MOVE: click the ground (Shift queues)",
}


## Change #43: plant an IED at the clicked spot, or say why not.
var _road_from := Vector3.ZERO


var _test_obj = null          # the loaded scripts/tests/<mode>_test.gd object (job #189)
var _test_obj_tried := false


## Runs scripts/tests/<mode>_test.gd if it exists. True = handled (the caller returns); false = no file, or the test
## asks for main's default tail (falls_through).
## Ends a SHARDFALL_TEST run. Alone: quits the process with `code`. Inside tools/batch.tscn (job #189 step 2) the
## batch runner connects `test_finished` and runs the next mode in the same process instead.
signal test_finished(code: int)
var _steer := {}


## Drives a tank and a harvester around the player's HQ and power plant, and measures
## sideways sliding (movement direction vs. the way the vehicle points).
var _wp := {}
var _ps := {}
var _sur := {}
var pause_label: Label = null
var replay_bar: HBoxContainer = null   # Session 253 (#95c): pause and speed buttons while watching a replay
var report = null   # #176: "Report a problem" (scripts/report.gd)
var cap = null   # #152: screenshots and movies (scripts/capture.gd)
var _strip_checked := false
var test_card = null   # Job change #203: the TEST card (scripts/test_card.gd), built on first use
var pause_menu = null   # Job change #97: Esc menu, built on first use (scripts/pause_menu.gd)


## fix: quit game. The one way out of the program: menu button, Ctrl+Q, the window X and the start screen.
## A game in progress with progress since the last save asks first; the menu screen and finished games never ask.
var _last_save_t := -1.0
var _quit_dialog: ConfirmationDialog = null


var _quit_was_paused := false


## One table for the Esc menu (pause_menu.gd ITEMS) and the side panel (SIDE_ITEMS). The sidepanel test checks both lists.
const MENU_KEYS := ["restart", "skip", "resume", "save", "load", "options", "controls", "quit", "quit_game", "new_game", "replay", "screenshot", "movie", "export_replay", "report"]


var _new_dialog: ConfirmationDialog = null
var _replay_dialog: ConfirmationDialog = null
var _replay_file := ""
var _replaymenu_started := false   # replaymenu test: the first scene only starts the replay


var started_id := -1          # test hook: the mission the last start path chose
var no_reload_for_test := false


## Space: freeze the simulation (units, AI, production, timers, projectiles). Camera, HUD and orders keep working.
## F5 / F8 and the automatic save when the bunker phase changes (slot "auto"). Loading needs the same level.
var _last_phase := -1


var lab_on := false   # Job change #124: SHARDFALL_LAB=1 opens the Playtest Lab (lab_session.gd) once, after the first tick

var _auto_written := false     # #151: an autosave was written in THIS session
var _auto_prev_text := ""      # what the "auto" slot held before this session's first autosave ("" = nothing)
var _auto_next_t := 300.0      # timed mode: next autosave (game seconds)


## Game speed selector (#133). One clock: the speed only scales G.sim_speed, which the replay already records
## per frame, so a replay of a sped-up game stays identical. While watching a replay the watch buttons own it.
const SPEED_STEPS := [0.5, 1.0, 2.0, 4.0]
var speed_label: Label = null

## Job change #135 (b): skip to the action. 4x until the first enemy in sight / alert / hit / player order, then back.
var skip = preload("res://scripts/skip_ahead.gd").new()
var _skip_look := 0.0

var _skip_seen := false


## Job change #168: option "Slow down for fights" (default off). Above 1x, the first hit / alert / newly seen enemy drops
## to 1x. Same decision maths as skip-to-the-action. Re-arms only after the player picks a speed above 1x again.
## Slow motion (below 1x) is never touched. Goes through _set_speed, so replays record it like any speed change.
var fight = preload("res://scripts/skip_ahead.gd").new()
var _fight_seen0 := false

## Job change #135 (a): restart this skirmish (same map, same seed). Asks first when progress is unsaved.
var _restart_dialog: ConfirmationDialog = null

var _jam := {}

var _scn := {}

var _cov := {}
var _cmd := {}
var _sq := {}
var _st := {}

var _panelstate_started := false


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


## SHARDFALL_TEST=guardlong (Job change #160): the whole game runs (staff, squads, enemy) for 10 simulated minutes
## while two troopers guard a harvester on its refinery trips. The player's guard must not be ended by the staff.
## Run with --fixed-fps 60 --headless (faster than real time).
var _gl := {}
var _sv := {}


## SHARDFALL_TEST=defend: a squad defending a building holds beside it; when an enemy hits the
## building the squad fights, and it goes back to holding afterwards.
var _df := {}
var _sa := {}


## Squad retreat test (S6): a holding squad keeps holding while one hurt member (below RETREAT_HP,
## under attack) pulls back to repair. PASS if that member is retreating and the squad still holds.
var _sr := {}
var _sc := {}
var _hl := {}
var _garrison: Array = []   # Change #57 step 3b: enemy troopers placed on a plateau at start

var _ap := {}
var _aw := {}


## Job change #75 SHARDFALL_TEST=away: F6 hands the base to the staff. Four troopers at the HQ stay within
## RANGE of it, a player order takes one squad back, a low HQ raises the alarm and pauses, and leaving restores.
## Job change #76 SHARDFALL_TEST=alerts: calm list groups repeats, urgent news stays in the log, alerts fade
## (pinned ones stay), click jumps the camera, quiet mode hides calm alerts, F12 cycles the three modes.
var _al_done := false
var _ar := {}   # Job change #77 autorepair test state


## SHARDFALL_TEST=roles (Job change #41): each role does its defining thing.
## defense: reacts to a hit on a building; escort: follows its harvester when it moves;
## strike: attack-moves onto the enemy base; highground: ends on higher terrain (a hill is made if the map is flat).
var _ro := {}

const PATH_COST_NA := 99.0


## Job change #84 SHARDFALL_TEST=repeat: a barracks keeps one trooper queued while repeat is on, waits without
## credits (money never negative), resumes when credits return, stops when switched off, and cancelling clears it.
var _rp := {}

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

## Job change #103 step 5 SHARDFALL_TEST=terrain3d: the Terrain look option cycles 3d -> flat -> 3d and is saved.
## Uses a scratch features folder so the player's features.json is never touched.
var _terrain3d_done := false

## Job change #132 SHARDFALL_TEST=fxsearch: the F4 page search box. Filter narrows, matches by keyword, clears,
## headings stay, typing letters does not fire hotkeys, folds are remembered. Restores the saved folds.
var _fxsearch_started := false


## Job change #136 SHARDFALL_TEST=helptext: every F4 row and card-menu item has a plain explanation.
## FAILS when an option is added to the page (or the switch list) without an entry in options_help.gd.
var _helptext_started := false


var _startpaths_done := false
var _mappage_shot_open := false
