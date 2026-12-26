extends Node
## Global game state, rules data and helpers (autoloaded as G).

const CELL := 2.0
## Job change #185: a unit the player sent somewhere stays "posted" this long (game s): the helpers (hill garrison,
## harvester guard, idle auto-assign, company escort-follow) leave it where the player put it.
const POSTED_SECS := 600.0
const N := 96
const MAP := CELL * N
const HASH := 8.0
const PLAYER := 0
const ENEMY := 1
# Lab only (SHARDFALL_AIVAI_FAIR_TURRETS=1): turrets of BOTH teams need a visible target, like the
# player's turrets always did. Off by default so normal play is unchanged. See reports/aivai-findings.md.
var FAIR_TURRETS := OS.get_environment("SHARDFALL_AIVAI_FAIR_TURRETS") != "0"   # #205: ON by default (team-neutral vision); "0" = old cheat, lab only
# Lab only (SHARDFALL_AIVAI_FAIR_AI=1): the AI picks targets only from what its own team can see
# (ai.gd _player_target and the defender count). Off by default. See reports/aivai-findings.md.
var FAIR_AI := OS.get_environment("SHARDFALL_AIVAI_FAIR_AI") != "0"   # #205: ON by default (team-neutral vision); "0" = old cheat, lab only
# Lab only (SHARDFALL_AIVAI_FAIR_UNITS=1): AI units pick targets only from what their own team sees
# (unit.gd auto-acquire). Without it, team B's units shoot through fog while team A's cannot (the team-B edge).
var FAIR_UNITS := OS.get_environment("SHARDFALL_AIVAI_FAIR_UNITS") != "0"   # #205: ON by default (team-neutral vision); "0" = old cheat, lab only
# Lab only: the AI-vs-AI test mirrors team A's buildings, so their dock/exit sides mirror too (building.gd).
var LAB_MIRROR := OS.get_environment("SHARDFALL_TEST") == "aivai"
# Visual-only random draws (puffs, shake, sounds, wreck smoke) use this RNG, so they never
# shift the seeded gameplay stream (global randf). Same seed then gives the same game.
var vis_rng := _new_vis_rng()
static func _new_vis_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r
# Job change #96b: the gameplay stream. Sim draws (AI, unit timers, spacing) use this RNG, not the global one,
# so its state can be saved and restored (savegame.gd "grng"). Seeded by seed_game() from SHARDFALL_SEED.
var grng := _new_vis_rng()
func seed_game(n: int) -> void:
	grng.seed = n
const TEAM_COLORS_NORMAL := [Color(0.22, 0.5, 1.0), Color(0.95, 0.24, 0.16)]
# Colourblind palette (#63): blue vs orange stays distinct for red-green colour blindness.
const TEAM_COLORS_CB := [Color(0.1, 0.45, 0.95), Color(1.0, 0.65, 0.05)]
var TEAM_COLORS: Array = TEAM_COLORS_NORMAL

## Share of a vehicle's price left in its wreck for harvesters to salvage.
const SALVAGE := 0.4
## Share of a building's price left as rubble when it is destroyed.
const RUBBLE := 0.25
## War Factory repair: health per second (share of max) and credits per point of health.
const REPAIR_RATE := 0.06
# High ground: direct fire from a lower level does this much damage (tunable).
const HIGH_GROUND_DAMAGE := 0.6
# High ground: range and sight bonuses (tunable). Range applies when standing above the target.
const HIGH_GROUND_RANGE := 1.4
const HIGH_GROUND_SIGHT := 1.3
# Change #47 step 2: units standing in forest (within 2 cells of a tree) are seen only this close.
const FOREST_SIGHT := 10.0
const REPAIR_COST := 0.5
const REPAIR_RANGE := 11.0

const UNITS := {
	"trooper": {"name": "Trooper", "cost": 100, "time": 4.0, "hp": 70, "speed": 4.5, "range": 11.0, "sight": 15.0,
		"dmg": 8.0, "rof": 0.7, "weapon": "bullet", "armor": "infantry", "radius": 0.5, "from": "barracks", "hint": "cheap, shreds infantry, barely hurts vehicles or buildings. Tanks, turrets and mortar splash beat it"},
	"rocket": {"name": "Rocket Trooper", "cost": 250, "time": 6.0, "hp": 55, "speed": 4.0, "range": 15.0, "sight": 17.0,
		"dmg": 34.0, "rof": 2.2, "weapon": "rocket", "armor": "infantry", "radius": 0.5, "from": "barracks", "hint": "cracks armour, weak against infantry. Rifle troopers and buggies close in on it"},
	"buggy": {"name": "Raider Buggy", "cost": 300, "time": 6.0, "hp": 150, "speed": 12.0, "range": 11.0, "sight": 18.0,
		"dmg": 3.5, "rof": 0.22, "weapon": "bullet", "armor": "vehicle", "radius": 1.1, "from": "factory", "hint": "fast raider, fragile. Any turret or tank kills it; good for harvester raids"},
	"tank": {"name": "Battle Tank", "cost": 600, "time": 9.0, "hp": 380, "speed": 6.5, "range": 15.0, "sight": 17.0,
		"dmg": 36.0, "rof": 1.7, "weapon": "shell", "armor": "vehicle", "radius": 1.5, "from": "factory", "hint": "strong vs vehicles and buildings, weak vs infantry. Rockets and hunters beat it", "siege": true},
	"scout": {"name": "Scout", "cost": 60, "time": 3.0, "hp": 35, "speed": 11.0, "range": 0.0, "sight": 11.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "barracks", "hint": "cheap, quiet, sees little. Does not fight; armed units that spot it kill it"},
	# Change #40 aerial scout: flies over everything, no weapon, big sight, dies fast, avoids armed enemies.
	"airscout": {"name": "Air Scout", "cost": 40, "time": 3.0, "hp": 18, "speed": 16.0, "range": 0.0, "sight": 28.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "factory", "air": true,
		"hint": "sees far, can't fight, dies fast"},
	# Change #13 sensor: no weapon, far sight. Its sight reveals enemies to every friendly unit (shared vision).
	"sensor": {"name": "Sensor Drone", "cost": 150, "time": 5.0, "hp": 45, "speed": 9.0, "range": 0.0, "sight": 34.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.9, "from": "factory",
		"hint": "sees far, can't fight"},
	# Change #27 medic: no weapon, heals friendly infantry (scripts/medics.gd). Fragile, keep it behind the troops.
	"medic": {"name": "Medic", "cost": 90, "time": 4.0, "hp": 30, "speed": 7.0, "range": 0.0, "sight": 14.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "barracks",
		"hint": "heals nearby infantry, can't fight. Splash and raiders kill it; keep it behind the line. Two medics max per patient"},
	# Change #56 spy: endgame only, one per side. Walks into the enemy Command Center once, records the
	# enemy buildings as ghosts, then is spent (see scripts/spies.gd). No weapon, sees only 6 m.
	"spy": {"name": "Spy", "cost": 120, "time": 6.0, "hp": 30, "speed": 8.0, "range": 0.0, "sight": 6.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "barracks",
		"hint": "endgame only: maps the enemy base once, then is spent"},
	# Change #15 ranged: artillery. Very long range, arcing shell with splash, cannot fire inside minrange,
	# slow reload, fragile, short own sight (it needs a spotter such as the Sensor Drone's shared vision).
	"mortar": {"name": "Mortar Crawler", "cost": 700, "time": 10.0, "hp": 90, "speed": 4.0, "range": 46.0, "minrange": 12.0,
		"sight": 12.0, "dmg": 55.0, "rof": 5.0, "weapon": "mortar", "armor": "vehicle", "radius": 1.3, "from": "factory",
		"hint": "outranges everything, needs a spotter, blind up close. Beaten by fast raiders and anything that reaches it", "siege": true},
	# Change #44 sniper: long reach, one heavy shot per few seconds, only hurts infantry, must stand still to aim.
	"sniper": {"name": "Sniper", "cost": 300, "time": 8.0, "hp": 40, "speed": 3.5, "range": 34.0, "minrange": 6.0,
		"sight": 36.0, "dmg": 120.0, "rof": 3.5, "weapon": "sniper", "armor": "infantry", "radius": 0.5, "from": "barracks",
		"hint": "kills infantry at long range, helpless up close, vehicles shrug it off"},
	# Change #19 hunter-killer: fast and fragile, hunts sensors, medics, artillery and harvesters by itself
	# (scripts/hunters.gd). Its rockets are weak against anything armoured, so it picks soft targets.
	"hunter": {"name": "Hunter Skimmer", "cost": 300, "time": 6.0, "hp": 70, "speed": 14.0, "range": 10.0, "sight": 20.0,
		"dmg": 14.0, "rof": 0.7, "weapon": "rocket", "armor": "vehicle", "radius": 0.9, "from": "factory",
		"hint": "hunts sensors, medics, artillery and harvesters by itself. Dies to anything that catches it; guard what it hunts, kill it with turrets or tanks"},
	# Change #46 lure: a cheap, fast, unarmed decoy. Enemy fighters that can see it drop their target and chase it.
	"lure": {"name": "Lure", "cost": 80, "time": 3.0, "hp": 40, "speed": 9.0, "range": 0.0, "sight": 12.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "barracks",
		"hint": "bait: enemies chase it, lead them into a trap"},
	# Change #42 suicide bomber: cheap, fragile, runs at the nearest enemy and blows up on contact or when killed.
	# Its blast hits EVERY unit and building near it (friend and foe), like the mortar splash.
	"bomber": {"name": "Suicide Bomber", "cost": 120, "time": 4.0, "hp": 30, "speed": 7.0, "range": 0.0, "sight": 16.0,
		"dmg": 90.0, "rof": 1.0, "weapon": "", "armor": "infantry", "radius": 0.5, "from": "barracks",
		"hint": "big blast, hits friend and foe, keep your own troops back"},
	"harvester": {"name": "Harvester", "cost": 900, "time": 10.0, "hp": 600, "speed": 5.0, "range": 0.0, "sight": 10.0,
		"dmg": 0.0, "rof": 1.0, "weapon": "", "armor": "vehicle", "radius": 1.7, "from": "factory", "hint": "your income. Tough but unarmed, and the main raid target; guard its field and keep two"},
}

const BUILDINGS := {
	"hq": {"name": "Command Center", "cost": 0, "time": 1.0, "hp": 2000, "size": Vector2i(4, 4), "power": 20, "req": "", "sight": 18.0, "hint": "your base; lose it and the game is lost. Guard it with turrets"},
	"power": {"name": "Power Plant", "cost": 300, "time": 6.0, "hp": 700, "size": Vector2i(3, 3), "power": 100, "req": "", "sight": 10.0, "hint": "low power slows production and turns off turrets. Raiding plants is a cheap way to cripple a base"},
	"refinery": {"name": "Refinery", "cost": 1400, "time": 12.0, "hp": 1000, "size": Vector2i(4, 3), "power": -40, "req": "power", "sight": 10.0, "hint": "turns crystals into credits. Losing it stops income; raiders and mortars hunt it"},
	"barracks": {"name": "Barracks", "cost": 300, "time": 7.0, "hp": 700, "size": Vector2i(3, 3), "power": -20, "req": "power", "sight": 10.0, "hint": "trains infantry, snipers and medics. Destroy it and the enemy loses its cheap troops"},
	"factory": {"name": "War Factory", "cost": 1000, "time": 12.0, "hp": 1100, "size": Vector2i(4, 4), "power": -30, "req": "refinery", "sight": 10.0, "hint": "trains vehicles and repairs them. The key target of any tank or mortar raid"},
	"turret": {"name": "Gun Turret", "cost": 500, "time": 8.0, "hp": 650, "size": Vector2i(2, 2), "power": -20, "req": "barracks", "sight": 20.0,
		"range": 18.0, "dmg": 30.0, "rof": 1.3, "weapon": "shell",
		"hint": "strong vs vehicles, weak vs infantry rushes. Mortars and bombers out-trade it; needs power"},
	# Job change #38: hidden until an enemy walks inside its range, then pops up (0.5 s) and fires.
	# Retracts after POPUP_HIDE_AFTER seconds with nobody near. Cheap, short range, fragile.
	# Change #55: a bunker is a cheap-ish gun on a road; limited to one per phase per side.
	"bunker": {"name": "Bunker", "cost": 350, "time": 9.0, "hp": 600, "size": Vector2i(2, 2), "power": -15, "req": "barracks", "sight": 18.0,
		"range": 16.0, "dmg": 30.0, "rof": 1.2, "weapon": "shell",
		"hint": "one per phase per side. Weak to mortars and bombers, short range"},
	"popup": {"name": "Popup Turret", "cost": 400, "time": 6.0, "hp": 320, "size": Vector2i(2, 2), "power": -15, "req": "barracks", "sight": 14.0,
		"range": 15.0, "dmg": 40.0, "rof": 1.0, "weapon": "bullet", "popup": true,
		"hint": "hidden until enemies come close, great against rushes. Out-ranged by mortars and rockets, and a sensor can spot it"},
}
const POPUP_RISE_TIME := 0.5
const POPUP_HIDE_AFTER := 5.0

const BUILD_ORDER := ["power", "refinery", "barracks", "factory", "turret", "popup", "bunker"]
const UNIT_ORDER := ["trooper", "rocket", "scout", "airscout", "sensor", "medic", "spy", "buggy", "tank", "mortar", "bomber", "sniper", "lure", "hunter", "harvester"]

## Damage multiplier by weapon, then by armor: rifles shred infantry, rockets crack armor.
const DAMAGE := {
	"bullet": {"infantry": 1.0, "vehicle": 0.3, "building": 0.2},
	"shell": {"infantry": 0.45, "vehicle": 1.0, "building": 0.8},
	"mortar": {"infantry": 1.0, "vehicle": 0.7, "building": 0.9},
	"rocket": {"infantry": 0.3, "vehicle": 1.25, "building": 1.0},
	# Change #44: sniper rifle, a heavy shot that barely scratches armour or buildings.
	"sniper": {"infantry": 1.0, "vehicle": 0.1, "building": 0.05},
}

## Change #15: mortar shell splash radius (full damage at the centre, 40% at the edge) and arc height.
const MORTAR_SPLASH := 5.0
const MORTAR_ARC := 9.0
## Change #42: suicide bomber blast radius, trigger distance (edge to edge) and cap per team (alive + queued).
const BOMB_SPLASH := 4.5
const BOMB_TRIGGER := 1.5
const BOMB_MAX := 3
## Change #43: hidden IEDs. Cost per mine, max active per team.
const IED_COST := 60
const IED_MAX := 6
const IedScript := preload("res://scripts/ied.gd")
## Scouts are small and quiet: enemy units only notice them inside this distance (change #20).
const SCOUT_STEALTH := 7.0
## Change #46 lure: seconds an AI fighter keeps chasing a lure it can no longer see.
const LURE_LEASH := 15.0
## Change #13: a player unit with a weapon also picks targets that any friendly eye can see, up to this range.
const SHARED_REACH := 24.0
## Change #13: a deployed sensor (key V) sees this many times farther, and cannot move.
const SENSOR_DEPLOY_SIGHT := 2.0
## Coarse "last seen" grid for the player's side (XC x XC cells, time of last sight, -1 = never). The scout reads it.
const XC := 12
const XCELL := MAP / XC
var explored := PackedFloat32Array()

func reset_explored() -> void:
	explored = PackedFloat32Array()
	explored.resize(XC * XC)
	explored.fill(-1.0)


## Marks coarse cells near any of the given [pos, sight] eyes as seen now.
func stamp_explored(eyes: Array) -> void:
	if explored.size() != XC * XC:
		reset_explored()
	for e in eyes:
		var p: Vector3 = e[0]
		var r: float = e[1]
		for cz in range(maxi(0, int((p.z - r) / XCELL)), mini(XC, int((p.z + r) / XCELL) + 1)):
			for cx in range(maxi(0, int((p.x - r) / XCELL)), mini(XC, int((p.x + r) / XCELL) + 1)):
				var c := Vector3((cx + 0.5) * XCELL, 0.0, (cz + 0.5) * XCELL)
				if c.distance_to(p) <= r + XCELL * 0.3:
					explored[cz * XC + cx] = time


var units: Array[Unit] = []
var buildings: Array = []
var player_orders := 0   # Job change #135: counts the player's unit orders (skip-ahead stops on one); not part of the sim hash
## Change #49: finished road cells, tree cells that can be cleared, running road jobs.
var road_cells := {}
var tree_cells := {}
var tree_mm: MultiMesh = null   # tree cones, so a cleared tree can be hidden
var tree_idx := {}             # cell -> instance index in tree_mm
var road_jobs: Array = []
var ieds: Array = []   # change #43: planted IEDs (armed, not yet triggered)
## Squads per team (Job change #35). Each entry is a squad.gd object.
const RoadBuild = preload("res://scripts/road_build.gd")
const SquadScript = preload("res://scripts/squad.gd")
const SquadView = preload("res://scripts/squad_view.gd")
const HighView = preload("res://scripts/high_ground_view.gd")
const CrystalBars = preload("res://scripts/crystal_bars.gd")   # Job change #173
const HarvGuard = preload("res://scripts/harvester_guard.gd")   # Job change #171
const Stragglers = preload("res://scripts/stragglers.gd")
const Wounded = preload("res://scripts/wounded.gd")
const HarvesterRouting = preload("res://scripts/harvester_routing.gd")   # Job change #173c
const SquadAttack = preload("res://scripts/squad_attack.gd")   # Job change #180
const Company = preload("res://scripts/company.gd")   # Job change #181
const Reinforce = preload("res://scripts/reinforce.gd")   # Job change #188 part B
const Discipline = preload("res://scripts/discipline.gd")   # Job change #188
const OrdersList = preload("res://scripts/orders_list.gd")   # Job change #187
const HillGarrison = preload("res://scripts/hill_garrison.gd")   # Job change #174
const OfficerScript = preload("res://scripts/officer.gd")
const Features = preload("res://scripts/features.gd")
const Counters = preload("res://scripts/counters.gd")
const Slots = preload("res://scripts/slots.gd")
const Unknowns = preload("res://scripts/unknowns.gd")
const Truce = preload("res://scripts/truce.gd")
const Replay = preload("res://scripts/replay.gd")   # Job change #95: records player orders for replays
const Daynight = preload("res://scripts/daynight.gd")
const Weather = preload("res://scripts/weather.gd")
const Phantom = preload("res://scripts/phantom.gd")
const Breakthrough = preload("res://scripts/breakthrough.gd")
const Events = preload("res://scripts/events.gd")
const Registry = preload("res://scripts/features/registry.gd")   # feature modules (#189d)
const Director = preload("res://scripts/director.gd")
const Allegations = preload("res://scripts/allegations.gd")  # #91
const Illness = preload("res://scripts/illness.gd")  # #86 slice 1
const Prisoners = preload("res://scripts/prisoners.gd")  # #90 surrender and holding
const Recap = preload("res://scripts/recap.gd")
const Fatigue = preload("res://scripts/fatigue.gd")
const Rank = preload("res://scripts/rank.gd")      # #34
const OfficerIdentity = preload("res://scripts/officer_identity.gd")   # #199
const Morale = preload("res://scripts/morale.gd")  # #33
const Conscience = preload("res://scripts/conscience.gd")  # #92
const Bonds = preload("res://scripts/bonds.gd")  # #93c
const Defection = preload("res://scripts/defection.gd")  # #93c
const ChoicePoints = preload("res://scripts/choicepoints.gd")  # #92b
const Levelling = preload("res://scripts/levelling.gd")
const Info = preload("res://scripts/info.gd")
const Bunkers = preload("res://scripts/bunkers.gd")
const LevelsData = preload("res://scripts/levels.gd")
const Scoreboard = preload("res://scripts/scoreboard.gd")
var squads: Array = [[], []]
## Accessor for new code: the squad list of one team (use this, not G.squads[team], so storage can change later).
func squads_for(team: int) -> Array:
	return squads[team]
## Staff per team (Job change #35 session B): Operations proposals. Created in main.gd _ready.
var staff: Array = [null, null]
var crystals: Array = []
var crystal_cells := {}
var money: Array = [0, 0]
var lost: Array = [0, 0]
## Steward telemetry (Job change #53): feature id -> times used / enemy losses it caused this game.
var feat_used := {}
var feat_loss := {}
## Scoreboard counters per team [player, enemy] (Job change #54): see scoreboard.gd.
var stats := Scoreboard.new_stats()
var earned: Array = [0, 0]  # credits brought in by harvesters (level win checks)
var queues: Array = []
## Job change #84: per team and producer ('barracks'/'factory'), the unit kind kept queued ("" = off).
var repeat_kind: Array = []
var repeat_waiting: Array = []   # true while repeat waits for credits (one HUD note)
var progress: Array = []
var astar: AStarGrid2D
var solid_map := PackedByteArray()   # mirror of astar's solid cells (1 = solid); keep in sync via set_cell_solid
var world
var fx
var sfx
var music   # #123, see music.gd
var voice   # #153, see voice.gd
var hud
var cam
var paused := false
var menu_world_hidden := false   # menus show bare ground: crystals check this when they refresh
var sim_speed := 1.0
var game_over := false
var time := 0.0
var _hash := {}
var _alert_t := -100.0
var _trickle := [0.0, 0.0]
# Terrain level per cell (0 = flat). Units on a higher level than their attacker take less direct fire.
var terrain_level := {}
# Change #57 step 1: plateau plans placed at game start (scripts/hills.gd); empty unless SHARDFALL_HILLS=1.
var hills: Array = []
# Change #103: true while the plateaus are drawn raised. Drawing only; the sim never reads heights.
var relief := false
const Lift = preload("res://scripts/lift.gd")
var _hills_script: GDScript
## Change #50: forest Unknown territories (dictionaries, see unknowns.gd). Empty off the forest map.
var unknowns: Array = []


func reset() -> void:
	incoming.clear()
	hitarcs.clear()
	incoming_msg_t = -100.0
	units.clear()
	buildings.clear()
	crystals.clear()
	crystal_cells.clear()
	terrain_level.clear()
	road_cells.clear()
	tree_cells.clear()
	tree_mm = null
	tree_idx.clear()
	road_jobs.clear()
	hills.clear()
	relief = false
	unknowns.clear()
	ieds.clear()
	Registry.reset_one("truce")
	HarvGuard.reset()
	SquadAttack.reset()
	HillGarrison.reset()
	Company.reset()
	Reinforce.reset()
	Fatigue.reset()
	Breakthrough.reset()
	Events.reset()
	Director.reset()
	Allegations.reset()
	ChoicePoints.reset()
	Conscience.reset()
	Bonds.reset()
	Defection.reset()
	Illness.reset()
	Rank.reset()
	free_officers = SquadScript.START_OFFICERS
	Morale.reset()
	Prisoners.reset()
	Registry.reset_one("weather")   # still here, before time = 0 below, as it always was
	Recap.reset()   # game recap timeline (#88)
	Phantom.reset()
	forest_cover = PackedByteArray()
	canopy = PackedByteArray()
	_hash.clear()
	money = [2500, 1500]
	lost = [0, 0]
	feat_used = {}
	feat_loss = {}
	stats = Scoreboard.new_stats()
	Features.snapshot()
	earned = [0, 0]
	queues = [{"barracks": [], "factory": []}, {"barracks": [], "factory": []}]
	repeat_kind = [{"barracks": "", "factory": ""}, {"barracks": "", "factory": ""}]
	repeat_waiting = [{"barracks": false, "factory": false}, {"barracks": false, "factory": false}]
	bunker_used = [[false, false, false], [false, false, false]]
	spy_used = [false, false]
	progress = [{"barracks": 0.0, "factory": 0.0}, {"barracks": 0.0, "factory": 0.0}]
	game_over = false
	time = 0.0
	reset_explored()
	_alert_t = -100.0
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, N, N)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	solid_map = PackedByteArray()
	solid_map.resize(N * N)


## Job #189 step 2: everything a fresh process starts with, for tools/batch.tscn (many test modes in ONE process).
## reset() clears the game; this also clears the settings-like state a previous mode may have changed.
func reset_for_test() -> void:
	reset()
	paused = false
	sim_speed = 1.0
	player_orders = 0
	squads = [[], []]
	staff = [null, null]
	Engine.time_scale = 1.0
	get_tree().paused = false
	preload("res://scripts/map_choice.gd").picks.clear()
	preload("res://scripts/levels.gd").chosen = 0
	preload("res://scripts/levels.gd").chosen_set = false
	preload("res://scripts/replay.gd").launch_seed = OS.get_environment("SHARDFALL_SEED")
	TEAM_COLORS = TEAM_COLORS_NORMAL


# ---------------------------------------------------------------- grid

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x / CELL), 0, N - 1), clampi(floori(p.z / CELL), 0, N - 1))


func cell_center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, 0.0, (c.y + 0.5) * CELL)


## Change #47 step 2: 1 per cell that lies in forest (forest maps only; empty on other maps).
var forest_cover := PackedByteArray()
## Change #47b: canopy flag per cell (1 = a road cell under tree canopy; aerial scouts cannot see into it).
## Empty unless the forest map generated it (feature "canopy").
var canopy := PackedByteArray()

## Change #48: water cells (Vector2i -> true). Empty on maps without a river.
var water := {}
## Change #48 step 2: standing bridges (bridge.gd). Empty unless a bridge was placed.
var bridges: Array = []
## Change #48 step 4: ferry rafts (ferry.gd). Empty unless SHARDFALL_FERRY=1.
var ferries: Array = []


func in_forest(p: Vector3) -> bool:
	if forest_cover.is_empty():
		return false
	var c := cell_of(p)
	return forest_cover[c.y * N + c.x] == 1


func in_canopy(p: Vector3) -> bool:
	if canopy.is_empty():
		return false
	var c := cell_of(p)
	return canopy[c.y * N + c.x] == 1


func is_open(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and solid_map[c.y * N + c.x] == 0


## The one way to open/close a cell for walking (keeps astar and solid_map the same).
func set_cell_solid(c: Vector2i, solid: bool) -> void:
	astar.set_point_solid(c, solid)
	solid_map[c.y * N + c.x] = 1 if solid else 0


# Raise (or lower) a rectangle of cells to a terrain level. Flat map = nothing set = level 0.
func set_level(c0: Vector2i, size: Vector2i, level: int) -> void:
	for x in range(c0.x, c0.x + size.x):
		for y in range(c0.y, c0.y + size.y):
			var c := Vector2i(x, y)
			if astar.is_in_boundsv(c):
				terrain_level[c] = level


## Drawn ground height under p (0 unless the relief is shown).
func ground_y(p: Vector3) -> float:
	if not relief:
		return 0.0
	if _hills_script == null:
		_hills_script = load("res://scripts/hills.gd")
	return _hills_script.height_at(hills, p)


## A flat sim point moved up to where it is drawn.
func lifted(p: Vector3) -> Vector3:
	return p + Vector3(0.0, ground_y(p), 0.0)


func level_at(p: Vector3) -> int:
	return int(terrain_level.get(cell_of(p), 0))


func set_solid(c0: Vector2i, size: Vector2i, solid: bool) -> void:
	for x in range(c0.x, c0.x + size.x):
		for y in range(c0.y, c0.y + size.y):
			var c := Vector2i(x, y)
			if astar.is_in_boundsv(c):
				set_cell_solid(c, solid)
	# Cells hugging an obstacle cost more, so routes keep a gap from walls when they can.
	for x in range(c0.x - 1, c0.x + size.x + 1):
		for y in range(c0.y - 1, c0.y + size.y + 1):
			var c := Vector2i(x, y)
			if astar.is_in_boundsv(c):
				astar.set_point_weight_scale(c, 1.0 + 1.5 * float(_solid_neighbors(c) > 0))


func _solid_neighbors(c: Vector2i) -> int:
	var n := 0
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var o := c + Vector2i(dx, dy)
			if (dx != 0 or dy != 0) and astar.is_in_boundsv(o) and astar.is_point_solid(o):
				n += 1
	return n


func area_free(c0: Vector2i, size: Vector2i) -> bool:
	for x in range(c0.x, c0.x + size.x):
		for y in range(c0.y, c0.y + size.y):
			var c := Vector2i(x, y)
			if not is_open(c) or crystal_cells.has(c):
				return false
	return true


func nearest_open(c: Vector2i, max_r: int = 14) -> Vector2i:
	if is_open(c):
		return c
	for r in range(1, max_r + 1):
		for d in range(-r, r + 1):
			for e in [-r, r]:
				var a := Vector2i(c.x + d, c.y + e)
				if is_open(a):
					return a
				var b := Vector2i(c.x + e, c.y + d)
				if is_open(b):
					return b
	return c


## True if a straight strip from a to b, r wide on each side, touches no solid cell.
func clear_line(a: Vector3, b: Vector3, r: float = 0.0) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / 0.8) + 1
	var side := Vector3.ZERO
	if r > 0.0 and d > 0.01:
		side = Vector3(b.z - a.z, 0.0, a.x - b.x) / d * r
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if not is_open(cell_of(p)):
			return false
		if r > 0.0 and (not is_open(cell_of(p + side)) or not is_open(cell_of(p - side))):
			return false
	return true


## True if a ground route exists. find_path() always returns something (a partial path to the
## closest point when there is no route), so use this to test reachability.
func has_route(from: Vector3, to: Vector3) -> bool:
	var a: Vector2i = nearest_open(cell_of(from))
	var b: Vector2i = nearest_open(cell_of(to))
	return a == b or astar.get_id_path(a, b).size() > 1


## Grid A* path, then trimmed so units walk in straight lines where they can.
func find_path(from: Vector3, to: Vector3, r: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := nearest_open(cell_of(from))
	var b := nearest_open(cell_of(to))
	var ids = astar.get_id_path(a, b, true)
	if ids.is_empty():
		return out
	var pts := PackedVector3Array()
	for c in ids:
		pts.append(cell_center(c))
	if is_open(cell_of(to)) and ids[ids.size() - 1] == b:
		pts[pts.size() - 1] = Vector3(to.x, 0.0, to.z)
	var cur := Vector3(from.x, 0.0, from.z)
	var k := 0
	while k < pts.size():
		var best := k
		var j := mini(k + 14, pts.size() - 1)
		while j > k:
			if clear_line(cur, pts[j], r):
				best = j
				break
			j -= 1
		out.append(pts[best])
		cur = pts[best]
		k = best + 1
	return out


# ---------------------------------------------------------------- spatial lookup

## Drop every cell's units (the scene is going away; the hash must not point at freed units).
func clear_hash() -> void:
	for k in _hash:
		_hash[k].clear()


func rebuild_hash() -> void:
	# Cells keep their Array objects (emptied, not freed) so a rebuild allocates nothing.
	for k in _hash:
		_hash[k].clear()
	for u in units:
		var k: int = _hkey(floori(u.position.x / HASH), floori(u.position.z / HASH))
		var cell = _hash.get(k)
		if cell == null:
			_hash[k] = [u]
		else:
			cell.append(u)


## Int key of a hash cell (cheaper than a Vector2i key). Cells are far inside +-4096.
static func _hkey(x: int, y: int) -> int:
	return (x + 4096) * 8192 + (y + 4096)


func units_near(p: Vector3, r: float) -> Array[Unit]:
	var res: Array[Unit] = []
	units_near_into(p, r, res)
	return res


## Same result and order as units_near, but fills a caller-owned Array (no allocation per call).
## Hot loops keep one scratch Array per call site; never share it between nested callers.
func units_near_into(p: Vector3, r: float, out: Array[Unit]) -> void:
	out.clear()
	var r2 := r * r
	var y0 := floori((p.z - r) / HASH)
	var y1 := floori((p.z + r) / HASH) + 1
	for x in range(floori((p.x - r) / HASH), floori((p.x + r) / HASH) + 1):
		var kx := (x + 4096) * 8192 + 4096
		for y in range(y0, y1):
			var cell = _hash.get(kx + y)
			if cell != null:
				for u in cell:
					# a unit can die and be freed after the grid was built this frame
					if is_instance_valid(u) and p.distance_squared_to(u.position) <= r2:
						out.append(u)


## True if any live unit or finished building of `team` has p within its sight (+ extra).
## Team-neutral: used only by the lab check (FAIR_AI), so the AI sees what its own side sees.
func side_sees(team: int, p: Vector3, extra: float) -> bool:
	for u in units:
		if u.team == team and u.alive:
			# Cheap reject first: sight_now() is costly and most men are far off. Night and weather only
			# ever shorten sight (daynight_test checks that), so this is the longest it can be.
			var most: float = u.sight * (SENSOR_DEPLOY_SIGHT if u.deployed else 1.0) * HIGH_GROUND_SIGHT + extra
			var d2: float = p.distance_squared_to(u.position)
			if d2 > most * most:
				continue
			var r: float = u.sight_now() + extra
			if d2 <= r * r:
				return true
	for b in buildings:
		if b.team == team and not b.constructing:
			var r: float = float(b.stats.get("sight", 0.0)) + b.radius + extra
			if p.distance_squared_to(b.position) <= r * r:
				return true
	return false


## Closest enemy within r. Units first, then buildings. Player units only see what is visible.
func find_enemy(team: int, p: Vector3, r: float, need_seen: bool):
	if Truce.active:
		return null   # Job change #51: nobody picks targets during a truce
	var best = null
	var bd := INF
	for u in units_near(p, r + 2.0):
		if u.team == team or not u.alive:
			continue
		var d: float = u.edge_dist(p)
		if u.kind == "scout" and d > SCOUT_STEALTH:
			continue
		if d > r or d >= bd:
			continue   # distance first: side_sees scans the whole army, so only ask for a man who could be picked
		# Team-aware fog: the player checks the player's vision; other teams check their own units/buildings.
		if need_seen and not (u.visible if team == PLAYER and not FAIR_UNITS else side_sees(team, u.position, u.radius)):
			continue
		bd = d
		best = u
	if best != null:
		return best
	for b in buildings:
		if b.team == team or not b.alive or b.concealed():
			continue
		var d: float = b.edge_dist(p)
		if d > r or d >= bd:
			continue
		if need_seen and not (b.seen if team == PLAYER and not FAIR_UNITS else side_sees(team, b.position, b.radius)):
			continue
		if b.kind == "bridge" and not _foe_on_bridge(team, b):
			continue   # #186: idle guns do not pick a bridge by themselves; they shoot it only while the other side crosses it
		bd = d
		best = b
	return best


## True when a unit that is not on `team` stands on the planks of bridge `b` (same rule for both sides).
func _foe_on_bridge(team: int, b) -> bool:
	for u in units_near(b.position, 10.0):
		if u.team != team and u.alive and b.cells.has(cell_of(u.position)):
			return true
	return false


## Change #46 lure: the nearest enemy lure that unit `u` can see with its own eyes, or null.
func lure_in_sight(u):
	if not Features.on("lure"):
		return null
	var best = null
	var bd := INF
	for v in units_near(u.position, u.sight_now() + 2.0):
		if v.team == u.team or not v.alive or v.kind != "lure":
			continue
		var d: float = v.edge_dist(u.position)
		if d <= u.sight_now() and d < bd:
			bd = d
			best = v
	return best


## True when a unit of `team` is close enough to see point p with its own eyes (used by AI artillery, same as the player's fog).
func team_sees(team: int, p: Vector3) -> bool:
	var under_canopy := in_canopy(p)
	for u in units_near(p, 40.0):
		if u.team == team and u.alive and p.distance_to(u.position) <= u.sight_now():
			# Change #47b: aerial scouts cannot see a unit under canopy; ground sight still works.
			if under_canopy and u.kind == "airscout":
				continue
			return true
	return false


## Change #43: how many IEDs a team has armed right now.
func active_ieds(team: int) -> int:
	var n := 0
	for d in ieds:
		if d.team == team:
			n += 1
	return n


## Plant an IED. Needs a barracks (engineers), credits and a free slot. Returns true if planted.
func place_ied(team: int, at: Vector3) -> bool:
	if not Features.on("ieds") or count_buildings(team, "barracks") == 0 or money[team] < IED_COST or active_ieds(team) >= IED_MAX:
		return false
	money[team] -= IED_COST
	var d = IedScript.new()
	d.setup(team, at)
	world.add_child(d)
	ieds.append(d)
	return true


func nearest_building(team: int, kind: String, p: Vector3):
	var best = null
	var bd := INF
	for b in buildings:
		if b.team == team and b.alive and not b.constructing and (kind == "" or b.kind == kind):
			var d := p.distance_squared_to(b.position)
			if d < bd:
				bd = d
				best = b
	return best


## All units of a team, optionally one kind (kind "" = any). Accessor: callers need not reach into the raw unit list.
func units_of(team: int, kind: String = "") -> Array[Unit]:
	var out: Array[Unit] = []
	for u in units:
		if u.team == team and (kind == "" or u.kind == kind):
			out.append(u)
	return out


## All buildings of a team (any state). Accessor: callers need not reach into the raw list.
func buildings_of(team: int) -> Array:
	var out: Array = []
	for b in buildings:
		if b.team == team:
			out.append(b)
	return out


func nearest_unit_of(team: int, kind: String, p: Vector3):
	var best = null
	var bd := INF
	for u in units:
		if u.team == team and u.alive and (kind == "" or u.kind == kind):
			var d := p.distance_squared_to(u.position)
			if d < bd:
				bd = d
				best = u
	return best


# ---------------------------------------------------------------- economy and production

func count_buildings(team: int, kind: String, completed_only: bool = true) -> int:
	var n := 0
	for b in buildings:
		if b.team == team and b.alive and (kind == "" or b.kind == kind) and (not completed_only or not b.constructing):
			n += 1
	return n


func producers(team: int, kind: String) -> Array:
	var out: Array = []
	for b in buildings:
		if b.team == team and b.alive and b.kind == kind and not b.constructing:
			out.append(b)
	return out


func power_made(team: int) -> int:
	var p := 0
	for b in buildings:
		if b.team == team and b.alive and not b.constructing and b.stats["power"] > 0:
			p += b.stats["power"]
	return p


func power_used(team: int) -> int:
	var p := 0
	for b in buildings:
		if b.team == team and b.alive and b.stats["power"] < 0:
			p -= b.stats["power"]
	return p


func has_power(team: int) -> bool:
	return power_made(team) >= power_used(team)


## #205: ONE list of what a mission lets either side build or train (levels.gd "unlocks"). The player's HUD and the
## AI both ask this, so the enemy never gets a tool the player cannot have. Skirmish / no level = everything, both sides.
func unlocked_for(_team: int, kind: String) -> bool:
	var lv = world.level if world != null and "level" in world else {}
	return kind == "medic" or lv.is_empty() or not lv.has("unlocks") or kind in lv["unlocks"]


func can_build(team: int, kind: String) -> bool:
	if not Features.kind_on(kind) or not unlocked_for(team, kind):
		return false
	if kind == "bunker" and not bunker_free(team):
		return false
	if count_buildings(team, "hq") == 0:
		return false
	var req: String = BUILDINGS[kind]["req"]
	return req == "" or count_buildings(team, req) > 0


# Change #55: one bunker slot per phase per side. Used slots stay used when the bunker dies.
var bunker_used := [[false, false, false], [false, false, false]]
# Change #56: one spy per side per game. A queued or dead spy uses the slot up; cancelling a queued one frees it.
var spy_used := [false, false]
const Spies = preload("res://scripts/spies.gd")
const Medics = preload("res://scripts/medics.gd")
const Hunters = preload("res://scripts/hunters.gd")
const Incoming = preload("res://scripts/incoming.gd")
const RangedReact = preload("res://scripts/ranged_react.gd")
const HitArc = preload("res://scripts/hitarc.gd")
const Labels = preload("res://scripts/labels.gd")
const Display = preload("res://scripts/display.gd")
# #121: visual hit-direction arcs (hitarc.gd); the sim never reads this.
var hitarcs: Array = []
# #119 step 1: approximate "incoming fire" markers, see incoming.gd.
var incoming: Array = []
var incoming_msg_t := -100.0


func bunker_phase() -> int:
	var par: float = float(LevelsData.get_level(LevelsData.chosen).get("par_minutes", Bunkers.DEFAULT_PAR_MIN))
	return Bunkers.phase_at(time, par)


func bunker_free(team: int) -> bool:
	return not bunker_used[team][bunker_phase()]


func claim_bunker(team: int) -> void:
	bunker_used[team][bunker_phase()] = true


func can_train(team: int, kind: String) -> bool:
	if not Features.kind_on(kind) or not unlocked_for(team, kind):
		return false
	if Breakthrough.locked(team, kind):
		return false   # Job change #52: tech-locked until its time, unless this side has a breakthrough
	if count_buildings(team, UNITS[kind]["from"]) == 0:
		return false
	# Change #42: at most BOMB_MAX bombers per team, counting the ones queued.
	if kind == "spy" and (bunker_phase() != Bunkers.PHASES - 1 or spy_used[team]):
		return false
	if kind == "hunter":
		return Hunters.count(team) < Hunters.MAX_PER_TEAM
	if kind == "bomber":
		var n: int = queues[team]["barracks"].count("bomber")
		for u in units:
			if u.team == team and u.alive and u.kind == "bomber":
				n += 1
		return n < BOMB_MAX
	return true


## Steward telemetry helpers (Job change #53). `kind` is a unit/building kind; non-feature kinds are ignored.
func feat_use(kind: String) -> void:
	var id: String = Features.feature_of(kind)
	if id != "":
		feat_used[id] = feat_used.get(id, 0) + 1


func feat_kill(attacker_kind: String) -> void:
	var id: String = Features.feature_of(attacker_kind)
	if id != "":
		feat_loss[id] = feat_loss.get(id, 0) + 1


## Called once when a real (non-test) game ends: hands the numbers to the steward.
func feat_record_game() -> Array:
	var rec := {}
	var total: int = lost[0] + lost[1]
	for id in Features.REGISTRY:
		rec[id] = {"used": feat_used.get(id, 0), "loss_caused": feat_loss.get(id, 0), "loss_total": total}
	return Features.record_game(rec, Time.get_date_string_from_system())


func unit_cost(team: int, kind: String) -> int:
	return int(round(float(UNITS[kind]["cost"]) * Breakthrough.mult(team, kind)))


func queue_unit(team: int, kind: String) -> bool:
	var cost: int = unit_cost(team, kind)
	if not can_train(team, kind) or money[team] < cost:
		return false
	money[team] -= cost
	Breakthrough.note_queued(team, kind, 1)
	if kind == "spy":
		spy_used[team] = true
	feat_use(kind)
	queues[team][UNITS[kind]["from"]].append(kind)
	return true


func cancel_unit(team: int, kind: String) -> bool:
	var from: String = UNITS[kind]["from"]
	var q: Array = queues[team][from]
	var i := q.rfind(kind)
	if i < 0:
		return false
	q.remove_at(i)
	money[team] += unit_cost(team, kind)
	Breakthrough.note_queued(team, kind, -1)
	if kind == "spy":
		spy_used[team] = false
	if i == 0:
		progress[team][from] = 0.0
	if repeat_kind[team][from] == kind:   # Job change #84: cancelling the repeated unit stops the repeat
		repeat_kind[team][from] = ""
	return true


## Job change #84: REPEAT production. Turns repeat on for a producer, using the LAST queued unit kind.
## Returns a short message for the log. Team-neutral: the player's UI calls it; the AI never does.
func toggle_repeat(team: int, from: String) -> String:
	if not Features.on("repeat"):
		return "Repeat is switched off in the feature list"
	if repeat_kind[team][from] != "":
		repeat_kind[team][from] = ""
		repeat_waiting[team][from] = false
		return "Repeat off"
	var q: Array = queues[team][from]
	if q.is_empty():
		return "Queue a unit first, then press ] to repeat it"
	repeat_kind[team][from] = q.back()
	return "Repeat on: %s" % UNITS[q.back()]["name"]


## Keeps one copy of the repeated unit queued, as soon as the credits allow. Waits quietly otherwise.
func _repeat_tick(team: int) -> void:
	for from in ["barracks", "factory"]:
		var rk: String = repeat_kind[team][from]
		if rk == "" or queues[team][from].has(rk):
			repeat_waiting[team][from] = false
			continue
		if not can_train(team, rk):
			continue   # producer lost or tech-locked: wait
		if queue_unit(team, rk):
			repeat_waiting[team][from] = false
		elif not repeat_waiting[team][from]:
			repeat_waiting[team][from] = true
			if team == PLAYER and hud != null:
				hud.message("%s repeat paused: no credits" % UNITS[rk]["name"], Color(1.0, 0.8, 0.4))


## Job change #90 slice 2: how many prisoners this team's buildings can hold (sum over finished buildings).
func prisoner_capacity(team: int) -> int:
	var cap := 0
	for b in buildings:
		if b.team == team and b.alive and Prisoners.HOLD_CAPACITY.has(b.kind):
			cap += int(Prisoners.HOLD_CAPACITY[b.kind])
	return cap


## Job change #90 slice 2: accepted prisoners leave the map and are held, up to the free capacity.
## Returns how many were held. Units that do not fit stay on the map as unarmed idle units (slice 1).
func take_prisoners(team: int, group: Array) -> int:
	var n := mini(Prisoners.room(prisoner_capacity(team), Prisoners.held[team]), group.size())
	for i in n:
		var u = group[i]
		units.erase(u)
		u.alive = false   # not a death: no loss stats, no recap line
		u.visible = false
		u.process_mode = Node.PROCESS_MODE_DISABLED
		Prisoners.held[team] += 1
	return n


func tick(delta: float) -> void:
	time += delta
	for c in get_tree().get_nodes_in_group("crystals"):
		c.sim_step(delta)
	for w in get_tree().get_nodes_in_group("wrecks"):   # wreck rust timers (wreck.gd sim_step)
		w.sim_step(delta)
	for b in buildings.duplicate():   # duplicate: a building can die (erase itself) mid-loop
		b.sim_step(delta)
	Unknowns.tick(delta)
	Incoming.tick()
	HitArc.tick()
	Registry.tick("truce", delta)
	Fatigue.tick(delta)
	Daynight.tick(hud)
	Registry.tick("weather", delta)
	Phantom.tick(delta, hud)
	Breakthrough.tick(delta)
	Levelling.tick(delta)
	Events.tick(delta)
	Director.tick(delta)
	Allegations.tick(delta)
	ChoicePoints.tick(delta)
	Conscience.tick(delta)
	Bonds.tick(delta)
	Defection.tick(delta)
	Illness.tick(delta)
	Morale.tick(delta)
	for team in 2:   # #90 slice 2: held prisoners cost upkeep
		money[team] = maxi(0, money[team] - Prisoners.upkeep_tick(team, delta))
	if not road_jobs.is_empty():
		RoadBuild.tick(delta)
	for team in 2:
		for sq in squads[team]:
			sq.think(delta)
		if staff[team] != null:
			staff[team].think(delta)
		Reinforce.tick(team, delta)   # Job change #188 part B (forward squads first)
		Company.tick(team, delta)   # Job change #181 (tanks get their infantry before garrisons / escorts take them)
		HillGarrison.tick(team, delta)   # Job change #174 (before the harvester escorts, which take what is left)
		HarvGuard.tick(team, delta)   # Job change #171
		SquadAttack.tick(team)   # Job change #180
		Wounded.tick(team, delta)   # badly hurt men go back to the barracks (Tim 2026-12-24)
		Stragglers.tick(team, delta)   # idle men with no squad join one (Tim 2026-12-24)
	for d in ieds.duplicate():
		d.think(delta)
		if d.triggered:
			ieds.erase(d)
	# Small steady income for EACH team so losing a harvester is never a dead end (team-neutral, #30 rule 3).
	for team in 2:
		_trickle[team] += delta * 2.0 * Fatigue.factor(team)
		if _trickle[team] >= 1.0:
			money[team] += int(_trickle[team])
			_trickle[team] -= int(_trickle[team])
	for team in 2:
		_repeat_tick(team)
		var spd := 1.0 if has_power(team) else 0.5
		for kind in ["barracks", "factory"]:
			var q: Array = queues[team][kind]
			if q.is_empty():
				continue
			var prods := producers(team, kind)
			if prods.is_empty():
				continue
			var s: Dictionary = UNITS[q[0]]
			progress[team][kind] += delta * spd * (1.0 + 0.5 * (prods.size() - 1)) / (float(s["time"]) * Breakthrough.mult(team, q[0]))
			if progress[team][kind] >= 1.0:
				progress[team][kind] = 0.0
				var ukind: String = q.pop_front()
				var b = prods[0]
				world.spawn_unit(ukind, team, b.exit_point(), b.spawn_rally())
				if team == PLAYER and hud != null:
					hud.message("%s ready" % s["name"], Color(0.6, 1.0, 0.6), "", b.position)   # over the one that built it
					hud.bounce_button(ukind)
					if sfx != null:
						sfx.play("bell")


func notify_attacked(victim, attacker) -> void:
	if victim.is_building or victim.kind == "harvester":
		Company.note_attacked(victim.team)   # Job change #181
	SquadAttack.on_hit(victim, attacker)   # Job change #180
	if victim.team == PLAYER:
		if (victim.is_building or victim.kind == "harvester") and time - _alert_t > 15.0 and hud != null:
			_alert_t = time
			hud.message("Our base is under attack!" if victim.is_building else "Harvester under attack!", Color(1.0, 0.5, 0.3))
	# Each brain hears about its own team's losses (team-neutral: the brain's team, not a fixed side).
	# The second brain exists only in the AI-vs-AI lab (#32).
	if world != null:
		for brain in [world.ai, world.ai_player]:
			if brain != null and brain.T == victim.team:
				brain.on_attacked(victim, attacker)


## Single order path (Job change #30). Player input, the AI and tests all give orders here, so
## pause queueing, replays and a second human later have one place to hook into.
## cmd keys: type = "move" | "amove" | "attack" | "stop" | "return" | "harvest"; units = Array;
## pos = Vector3 (move/amove); target = node (attack/return/harvest); append = bool (waypoints).
## Units that are dead or belong to another team are skipped, so an order can only use its own team.
func issue(team: int, cmd: Dictionary) -> void:
	Replay.record_issue(team, cmd)   # Job change #95: player orders are saved for replays
	if cmd.get("type", "") == "base_min":   # Job change #188: how many men the base keeps (delta +1 / -1), no units needed
		Reinforce.base_min[team] = clampi(Reinforce.base_min[team] + int(cmd.get("delta", 0)), 0, Reinforce.BASE_MIN_MAX)
		return
	if cmd.get("type", "") == "alone":   # #188b: a squad the player wants left alone (no reinforcement)
		var sq = cmd.get("squad")
		if sq != null and sq.team == team:
			sq.alone_on_purpose = bool(cmd.get("on", false))
		return
	var list: Array = []
	for u in cmd.get("units", []):
		if is_instance_valid(u) and u.alive and u.team == team:
			list.append(u)
	if list.is_empty():
		return
	# Tim 2026-12-24: a squad is its commander's for as long as he lives. A direct order to him goes to the
	# whole squad, and the squad drops what it was doing and is left to carry it out.
	var led: Array = []
	if not cmd.get("from_squad", false) and not cmd.get("auto", false) and cmd.get("type", "") != "clear_waypoints":
		for u in list:
			if u.away_from != null:
				u.away_from.take_back(u)   # an order to the healing commander: his squad goes with him
		for u in list.duplicate():
			var sq = u.squad
			if sq == null or sq.locked or sq.leader != u:
				continue
			led.append(sq)
			sq.healing = false
			sq.remember_post()
			if cmd.get("type", "") == "guard" and "kind" in cmd.target and cmd.target.kind == "harvester":
				sq.guard_harvester(cmd.target)   # gathers the squad first; he stays with it
				for m in sq.living():
					list.erase(m)
				continue
			sq.set_role("none")
			sq._drop_objective()
			sq.holding = false
			sq.defend_b = null
			sq.ordered_t = time
			sq.patrol_side = ""
			sq.sortie = {}
			sq.patrolling = cmd.get("type", "") == "patrol"
			if sq.patrolling:
				sq.patrol_points = cmd.points.duplicate()
				sq.patrol_loop = cmd.get("loop", true)
				sq.holding = false
			for m in sq.living():
				if not list.has(m):
					list.append(m)
	# Job change #160: a guard order the player gave lasts until the player cancels it: orders from the staff or
	# a squad (from_squad / auto) skip units that are guarding something.
	if cmd.get("from_squad", false) or cmd.get("auto", false):
		list = list.filter(func(u): return u.guard_of == null or u.auto_guard)   # #171: game-given posts may be re-tasked
		if list.is_empty():
			return
	# Job change #187: units working an orders list are not re-tasked by the staff or a squad.
	if (cmd.get("from_squad", false) or cmd.get("auto", false)) and cmd.get("type", "") != "orders":
		list = list.filter(func(u): return u.plan.is_empty())
		if list.is_empty():
			return
	# Job change #65: during a truce, attacks are refused and a combat move into the no-go zone breaks it.
	if Truce.rules_on():
		if cmd.get("type", "") == "attack":
			if team == PLAYER:
				Truce.refuse()
			return
		if cmd.get("type", "") in ["move", "amove"] and Truce.move_breaks(team, list, cmd.pos):
			Truce.stop(team, "Truce broken by you: units moved into the no-go zone." if team == PLAYER else "Truce broken by the enemy!")
	# Job change #75: a player order takes its squad back from away mode (staff orders carry from_squad).
	if team == PLAYER and not cmd.get("from_squad", false) and staff[PLAYER] != null:
		staff[PLAYER].away.player_order(list)
		# Job change #111 step 1: a player order to a squad's members drops its leader's pending bubble (the order wins).
		var st = staff[PLAYER]
		if st != null and not st.pending.is_empty() and st.pending["sq"].living().any(func(m): return list.has(m)):
			st.pending = {}
	if team == PLAYER and not cmd.get("from_squad", false):
		player_orders += 1
		SquadAttack.answered(list)   # Job change #180: an order to a squad answers its "under attack" wait
		if not cmd.get("auto", false):
			for u in list:
				if u.squad != null:
					u.squad.order_from_player()
	var append: bool = cmd.get("append", false)
	# Job change #187: a direct player order drops the orders list (the "orders" command itself edits it).
	if cmd.get("type", "") not in ["orders", "clear_waypoints"] and not cmd.get("from_squad", false) and not cmd.get("auto", false):
		for u in list:
			if not u.plan.is_empty():
				u.plan = []
				u.plan_phase = ""
				u.hold_ground = false
	# Job change #82: any order other than patrol or clear_waypoints ends the patrol of those units.
	if cmd.get("type", "") not in ["patrol", "clear_waypoints", "orders"]:
		for u in list:
			u.patrol.clear()
	# Job change #23: any order except "level" ends a ridge-levelling job.
	if cmd.get("type", "") != "level":
		for u in list:
			u.level_job = null
	# Job change #83: any order except guard or clear_waypoints ends the guard of those units.
	if cmd.get("type", "") not in ["guard", "clear_waypoints", "orders"]:
		for u in list:
			u.guard_of = null
	# Job change #74: the player's own orders are stamped; auto-assign orders ("auto") are not.
	if not cmd.get("auto", false):
		for u in list:
			u.last_order_t = time
			u.hill_post = -1   # Job change #174: the player's order ends a hill post
	# A direct order (not from a squad's own hold logic) takes the unit out of its squad (Job change #35).
	# Clearing a queue does not change squad membership (Job change #71).
	if not cmd.get("from_squad", false) and cmd.get("type", "") != "clear_waypoints":
		for u in list:
			if u.squad != null and not u.squad.locked and not led.has(u.squad):
				u.squad.remove(u)
	match cmd.get("type", ""):
		"squad_hold":   # COMMANDERS card: stay here, at a spot (cmd.pos), or garrison a building (cmd.target)
			for sq in led:
				if team == PLAYER and not cmd.get("from_squad", false):
					sq.order_from_player()
				if cmd.has("target") and is_instance_valid(cmd.target) and cmd.target.alive:
					sq.defend(cmd.target)
				else:
					sq.hold(cmd.get("pos", sq._centre()))
		"move", "amove":
			_spread_order(list, cmd.pos, cmd.type == "amove", append)
		"attack":
			if team == PLAYER and not cmd.get("from_squad", false):
				Truce.break_by(team)   # an explicit attack order ends a truce
			for u in list:
				u.cmd_attack(cmd.target)
		"level":   # Job change #23: siege units shell a plateau's cliff ring (cmd.plan)
			for u in list:
				Levelling.order(u, cmd.plan)
		"stop":
			for u in list:
				u.cmd_stop()
		"return":
			for u in list:
				u.cmd_return(cmd.target)
		"harvest":
			for u in list:
				u.start_harvest(cmd.target)
		"clear_waypoints":
			for u in list:
				u.clear_waypoints()
		"patrol":   # Job change #82
			for u in list:
				u.cmd_patrol(cmd.points, cmd.get("loop", true))
		"orders":   # Job change #187: mode set | append | insert | clear, entries = OrdersList.entry(...)
			for u in list:
				if cmd.get("mode", "set") in ["remove", "reorder"]:
					OrdersList.edit(u, cmd["mode"], int(cmd.get("i", 0)), int(cmd.get("to", 0)))
				else:
					OrdersList.apply(u, cmd.get("mode", "set"), cmd.get("entries", []))
		"guard":   # Job change #83
			for u in list:
				u.cmd_guard(cmd.target)
		_:
			push_warning("G.issue: unknown order type '%s'" % str(cmd.get("type", "")))


## Put a combat unit into a squad of its team (Job change #35). Job change #108 step 1: it joins the nearest
## squad of its own class within JOIN_RADIUS, else the nearest same-class squad anywhere, else an empty squad,
## else a new one, so squads are not scattered over the map or a mix of slow guns and tanks.
## Harvesters and other unarmed units never join.
var free_officers: int = SquadScript.START_OFFICERS   # join-rule tests raise it


func join_squad(u) -> void:
	if u.away_from == null and u.kind == "medic":
		_join_medic(u)
		return
	if u.away_from != null or u.weapon == "" or u.kind == "harvester" or u.kind == "hunter":   # hunters work alone (#19)
		return
	var list: Array = squads[u.team]
	var sq = null
	var needy = null   # #181: a company that misses infantry beats a pure infantry squad
	var needy_d := INF
	var empty = null
	var formed := false
	var best := INF    # distance to the nearest member; anything within JOIN_RADIUS beats anything outside
	for s in list:
		var alive: Array = s.living()
		if alive.is_empty():
			if empty == null:
				empty = s
			continue
		if alive.size() - Company.counts(alive)["med"] >= SquadScript.MAX_MEMBERS or not Company.can_take(alive, u) or Reinforce.skip_join(s, u):
			continue   # (#188: a unit made at the base does not trickle into a far forward squad)
		var d := INF
		for m in alive:
			d = minf(d, m.position.distance_to(u.position))
		if d < best:
			best = d
			sq = s
		if squad_class(u) == "infantry" and Company.need(alive) > 0 and d < needy_d:
			needy_d = d
			needy = s
	if needy != null:
		sq = needy
	if sq == null:
		sq = empty
	if sq == null:
		var officers: int = list.filter(func(s): return not s.living().is_empty()).size()
		if officers >= free_officers:
			# No free officer: he waits loose (stragglers.gd asks again), unless a veteran can be promoted now.
			if officers < SquadScript.MAX_OFFICERS:
				_promote(u.team)
			return
		sq = _new_squad(u.team)
		formed = true
	sq.add(u)
	SquadView.joined(sq, u, formed)


func _new_squad(team: int):
	var list: Array = squads[team]
	var n: int = list.size()
	var nm: String = SquadScript.NAMES[n % SquadScript.NAMES.size()]
	if n >= SquadScript.NAMES.size():
		nm += " %d" % (n / SquadScript.NAMES.size() + 1)
	var sq = SquadScript.new(team, nm)
	sq.officer = SquadScript.officer_name(n)
	sq.rec = OfficerScript.make(n)   # traits, confidence, trust, work record (Job change #36 part 2)
	list.append(sq)
	return sq


## Tim 2026-12-24: officers are earned. A soldier who has survived PROMOTE_BATTLES battles gets a squad of his own
## once every squad is full and at least PROMOTE_MEN loose units are waiting. Team-neutral. With the rank feature
## off battles are not counted, so any soldier may be chosen.
func _promote(team: int) -> void:
	var list: Array = squads[team]
	for s in list:
		if not s.locked and not _is_full(s.living()):
			return
	var loose: Array = units.filter(func(m): return m.team == team and m.alive and m.squad == null and m.away_from == null \
			and m.weapon != "" and m.kind != "harvester" and m.kind != "hunter" and squad_class(m) != "support")
	var vet = null
	for m in units:
		if m.team != team or not m.alive or m.away_from != null or m.weapon == "" or squad_class(m) != "infantry":
			continue
		if Rank.on() and m.battles < SquadScript.PROMOTE_BATTLES:
			continue
		if m.squad != null and (m.squad.locked or m.squad.leader == m):
			continue
		if vet == null or m.battles > vet.battles:
			vet = m
	if vet == null:
		return
	loose.erase(vet)
	if loose.size() < SquadScript.PROMOTE_MEN:
		return
	if vet.squad != null:
		vet.squad.remove(vet)
	var sq = _new_squad(team)
	sq.add(vet)
	SquadView.joined(sq, vet, true)
	loose.sort_custom(func(a, b): return a.position.distance_squared_to(vet.position) < b.position.distance_squared_to(vet.position))
	for m in loose:
		var c: Dictionary = Company.counts(sq.living())
		if (squad_class(m) == "vehicle" and c["veh"] < Company.MAX_VEHICLES) or (squad_class(m) == "infantry" and c["inf"] < Company.INFANTRY_CAP):
			sq.add(m)
			SquadView.joined(sq, m, false)


## A squad that would take no more soldiers: a tank company has its escort, any other has seven men.
func _is_full(alive: Array) -> bool:
	if alive.is_empty():
		return true
	var c: Dictionary = Company.counts(alive)
	if c["sup"] > 0:
		return true
	if c["veh"] > 0:
		return c["inf"] >= Company.want_infantry(c["veh"])
	return c["inf"] >= Company.INFANTRY_CAP


## Tim 2026-12-24: a medic joins the squad with the fewest medics (then the most men). No squad yet: it waits
## loose and stragglers.gd brings it back here.
func _join_medic(u) -> void:
	if u.squad != null:
		return
	var best = null
	var best_score := INF
	for s in squads[u.team]:
		var alive: Array = s.living()
		var c: Dictionary = Company.counts(alive)
		if s.locked or s.alone_on_purpose or alive.size() == c["med"]:
			continue
		var score: float = c["med"] * 100.0 - (alive.size() - c["med"])
		if score < best_score:
			best_score = score
			best = s
	if best != null:
		best.add(u)


## The class a unit squads up with (#108). Long-range guns that need guarding are "support".
func squad_class(u) -> String:
	if u.weapon == "mortar" or u.weapon == "sniper":
		return "support"
	return "vehicle" if UNITS[u.kind].armor == "vehicle" else "infantry"


## Spread a group so each unit gets its own slot around the click (Job change #118, scripts/slots.gd).
func _spread_order(units: Array, p: Vector3, amove: bool, append: bool) -> void:
	var dests: Array = [p] if units.size() == 1 else Slots.assign(self, units, p)
	for i in units.size():
		if amove:
			units[i].cmd_amove(dests[i], append)
		else:
			units[i].cmd_move(dests[i], append)
