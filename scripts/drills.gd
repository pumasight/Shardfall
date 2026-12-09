# Shardfall - GPL-3.0-or-later
## Tactics drills (#182): twelve short single missions (4-8 min), each teaching one warfare idea.
## They are level dictionaries like levels.gd (ids 101+), picked from the New game list under "Tactics drills".
## They are never locked and not part of the campaign order. Extra keys:
##   "card"   the principle, shown once on the briefing (remembered in tips.cfg)
##   "waves"  scripted enemy waves: {"t": game seconds, "units": [[kind, x, z, n], ...], "to": [x, z] | "base" | "hill"}
##   "steps"  next_steps.gd lines (extra shapes: {"wave": true}, {"say": text, "until": secs} where {left} = seconds left)
##   "tip_win" / "tip_lose"  one line for the score screen
## Win/lose types handled here (cond): waves_cleared, hold_high, convoy, company_home, enemy_army_dead,
## hq_lost, no_army, unit_count_below, convoy_lost, company_dead.
## Rules are team-neutral; the waves are only a source of commands for team 1.
extends RefCounted

const FIRST := 101
const HOLD_SECS := 50.0         # hold_high: seconds the force must stay up
const WAVE_WINDOW := 5.0        # a wave not spawned within this many seconds of its time is skipped (loading a save)

static var main = null
static var level_id := 0
static var spawned := {}        # wave index -> true
static var tagged := {}         # tag -> Array of units
static var lost_kinds := {}     # kind -> player units lost this game
static var hold_t := 0.0
static var wave_total := 0
static var _data := {}


static func _base(extra := []) -> Array:
	var b := [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]]]
	b.append_array(extra)
	return b


static func _g(kind: String, team: int, x: float, z: float, n: int, tag := "") -> Array:
	var out: Array = []
	for i in n:
		out.append([kind, team, [x + (i % 4) * 2.0, z + (i / 4) * 2.0], tag])
	return out


static func _all() -> Dictionary:
	if not _data.is_empty():
		return _data
	var ehq := ["hq", 1, [78, 18]]
	var d := {}
	d[101] = {"id": 101, "name": "Hold the Gate", "drill": true, "par_minutes": 7,
		"lesson": "Defend: they come down one road. Stand where your guns cover it and let them walk in.",
		"card": "Attackers choose when and where, so you must read the approach. Put turrets and the long-range men behind a building or on the high ground beside the road, and keep your army together near them instead of spread around the base.",
		"unlocks": ["power", "refinery", "barracks", "turret", "harvester", "trooper", "rocket"], "money": [800, 0],
		"start": {"buildings": _base([["turret", 0, [28, 62]]]) + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 132, 5) + _g("rocket", 0, 52, 132, 1)},
		"waves": [{"t": 45, "units": [["trooper", 150, 64, 5]], "to": "base"},
			{"t": 130, "units": [["trooper", 150, 64, 4], ["tank", 156, 66, 1]], "to": "base"},
			{"t": 230, "units": [["trooper", 150, 64, 6], ["rocket", 156, 66, 2], ["tank", 158, 70, 1]], "to": "base"}],
		"win": {"type": "waves_cleared"}, "lose": {"type": "hq_lost"},
		"steps": [{"build": "turret"}, {"train": "trooper", "n": 7}, {"wave": true}],
		"hints": ["The enemy walks the same road every wave. Build a Gun Turret where that road meets your base.",
			"Keep troopers next to the turret, not in front of it. A tank outranges nothing here: let it come to you.",
			"A rocket trooper behind a building hits tanks safely. Spend spare credits on more troopers between waves."],
		"tip_win": "Next: try a second turret on the other side of the road.", "tip_lose": "Next: keep the army beside the turret and build before wave 2."}
	d[102] = {"id": 102, "name": "Field Guard", "drill": true, "par_minutes": 6,
		"lesson": "Defend the harvesters: raiders hunt the money line, not the base.",
		"card": "Fast raiders ignore your guns and go for the harvesters because that stops your income. Park a small squad at the crystal field, and send the harvesters home the moment a raider shows up.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper", "rocket", "tank"], "money": [600, 0],
		"start": {"buildings": _base() + [ehq],
			"units": _g("harvester", 0, 46, 146, 2) + _g("trooper", 0, 40, 140, 3) + _g("tank", 0, 52, 138, 1)},
		"waves": [{"t": 40, "units": [["buggy", 150, 64, 2]], "to": [46, 146]},
			{"t": 120, "units": [["buggy", 150, 64, 3], ["trooper", 152, 66, 2]], "to": [46, 146]},
			{"t": 200, "units": [["buggy", 150, 64, 3], ["tank", 156, 66, 1]], "to": [46, 146]}],
		"win": {"type": "waves_cleared"}, "lose": {"type": "unit_count_below", "kind": "harvester", "min": 1},
		"steps": [{"train": "trooper", "n": 5}, {"wave": true}],
		"hints": ["Raider Buggies are fast and weak. Troopers and a tank at the field kill them before they reach the harvesters.",
			"Right-click the refinery with a harvester to pull it back to safety while the raiders are around.",
			"Put a squad on Hold (J) at the field so you do not have to watch it."],
		"tip_win": "Next: keep one squad at the field even in calm minutes.", "tip_lose": "Next: station guards at the field before the first raid."}
	var out_b := [["hq", 1, [62, 40]], ["barracks", 1, [56, 44]], ["turret", 1, [58, 50]], ["turret", 1, [66, 50]], ["bunker", 1, [60, 54]]]
	d[103] = {"id": 103, "name": "Break the Outpost", "drill": true, "par_minutes": 8,
		"lesson": "Attack: scout first, infantry in front, tanks behind, mortar from the hill.",
		"card": "Walking tanks into turrets loses them. Find the guns with a scout, let infantry draw fire, then bring the tanks in behind them and use the mortar from out of the turrets' reach.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank", "scout", "mortar"], "money": [600, 0],
		"start": {"buildings": _base([["factory", 0, [24, 72]]]) + out_b,
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 130, 6) + _g("tank", 0, 54, 132, 2) + _g("rocket", 0, 50, 136, 1) + _g("scout", 0, 48, 128, 1) + _g("mortar", 0, 56, 136, 1)
				+ _g("trooper", 1, 120, 88, 3)},
		"win": {"type": "destroy_enemy_buildings"}, "lose": {"type": "no_army"},
		"steps": [{"train": "scout"}, {"say": "Next: send the Scout toward the outpost to find its guns, then come back.", "until": 60}, {"destroy": true}],
		"hints": ["The outpost has two turrets and a bunker. Their range is short: a Mortar outranges them.",
			"Send troopers first to make the guns fire, then move the tanks in while the guns are busy.",
			"Kill the turrets before the barracks. A dead turret cannot hurt your tanks."],
		"tip_win": "Next: try it with fewer losses by shelling the turrets first.", "tip_lose": "Next: scout first and keep tanks behind the infantry."}
	d[104] = {"id": 104, "name": "Strike Back", "drill": true, "par_minutes": 6,
		"lesson": "Counterattack: when their wave breaks, hit back at once, before they regroup.",
		"card": "After a failed attack the enemy is at its weakest for a short time. Go now with everything that is healthy, hit the nearest buildings, and stop before the turrets: do not chase single units into guns.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper", "rocket", "tank"], "money": [500, 0],
		"start": {"buildings": _base([["turret", 0, [28, 62]]]) + [["hq", 1, [62, 40]], ["barracks", 1, [56, 44]], ["turret", 1, [58, 50]]],
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 132, 6) + _g("tank", 0, 54, 132, 2) + _g("rocket", 0, 50, 136, 2)},
		"waves": [{"t": 15, "units": [["trooper", 150, 64, 5], ["tank", 156, 66, 1]], "to": "base"},
			{"t": 150, "units": [["trooper", 122, 84, 5], ["rocket", 126, 86, 2]], "to": [120, 82]}],
		"win": {"type": "destroy_enemy_buildings"}, "lose": {"type": "hq_lost"},
		"steps": [{"say": "Next: beat the wave at your base, then attack. They regroup in {left} s.", "until": 150}, {"destroy": true}],
		"hints": ["Fight the first wave near your turret. Do not leave the base until it is broken.",
			"When it breaks, send every healthy unit at the outpost. Speed matters more than numbers now.",
			"Stop at the turret's range. Kill the barracks and the Command Center from just outside it with rockets."],
		"tip_win": "Next: reach the outpost before the second group forms.", "tip_lose": "Next: leave the base the moment the wave breaks."}
	d[105] = {"id": 105, "name": "Take the Hill", "drill": true, "par_minutes": 6,
		"lesson": "High ground: units on it shoot farther, take less damage and see more. Take it and keep it.",
		"card": "Raised ground gives the force on top longer range, less damage taken and a wider view. Climb a ramp with infantry and a rocket trooper, stay together, and let the enemy come uphill.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper", "rocket", "tank"], "money": [500, 0],
		"start": {"buildings": _base() + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 132, 6) + _g("rocket", 0, 50, 132, 2) + _g("tank", 0, 54, 134, 1)},
		"waves": [{"t": 70, "units": [["trooper", 150, 64, 4]], "to": "hill"},
			{"t": 140, "units": [["trooper", 150, 64, 5], ["tank", 156, 66, 1]], "to": "hill"},
			{"t": 210, "units": [["trooper", 150, 64, 6], ["rocket", 156, 66, 2]], "to": "hill"}],
		"win": {"type": "hold_high", "units": 4}, "lose": {"type": "hq_lost"},
		"steps": [{"say": "Next: walk four armed units up a hill (raised ground with a ramp), then keep them there.", "until": 60}, {"wave": true}],
		"hints": ["Look for raised ground near your base. Units climb by the ramp; the cliffs are solid.",
			"Keep four armed units on the hill while all three waves walk up to you. Stay put and let them come.",
			"Rocket troopers on the hill reach even farther. Keep a tank at the foot of the ramp."],
		"tip_win": "Next: try holding the hill with fewer units.", "tip_lose": "Next: get up the hill before the first wave."}
	d[106] = {"id": 106, "name": "Tanks Alone", "drill": true, "par_minutes": 5,
		"lesson": "Combined arms: tanks alone die to rockets in cover; tanks with infantry in front win.",
		"card": "Tanks are tough in the open but rockets in cover kill them fast, and the tanks cannot see them. Infantry in front spot and soak the first shots, so the tanks hit from behind. Try both: send the tanks alone once, then the whole company.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank"], "money": [300, 0],
		"start": {"buildings": _base([["factory", 0, [24, 72]]]) + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("tank", 0, 54, 126, 3) + _g("trooper", 0, 44, 128, 6) + _g("rocket", 0, 50, 132, 1)
				+ _g("rocket", 1, 104, 96, 4) + _g("trooper", 1, 108, 100, 4)},
		"win": {"type": "enemy_army_dead"}, "lose": {"type": "no_army"},
		"steps": [{"say": "Next: a hidden enemy force waits ahead. Move the infantry first, tanks behind them.", "until": 90}, {"destroy": true}],
		"hints": ["Rockets in cover hit tanks hard. Your troopers are cheap, let them find and absorb the first shots.",
			"Keep the tanks one screen behind the infantry, then move in together.",
			"Tanks alone lose the fight: try it once to see why, then replay with the company."],
		"tip_win": "Next: win without losing a tank.", "tip_lose": "Next: put the infantry in front and the tanks behind."}
	d[107] = {"id": 107, "name": "Two to One", "drill": true, "par_minutes": 7,
		"lesson": "Base under attack: build two tanks per harvester, pull the nearest squads in, drop back after.",
		"card": "When the base is hit, the army mix shifts to armour: two tanks per harvester until it is calm again. Order the nearest squads to defend the hit building (D, then click it) and send them back to their posts afterwards.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank"], "money": [2500, 0],
		"start": {"buildings": _base([["factory", 0, [24, 72]], ["turret", 0, [28, 62]]]) + [ehq],
			"units": _g("harvester", 0, 46, 146, 2) + _g("trooper", 0, 44, 134, 4) + _g("tank", 0, 52, 134, 2)},
		"waves": [{"t": 30, "units": [["trooper", 150, 64, 6], ["tank", 156, 66, 1]], "to": "base"},
			{"t": 100, "units": [["tank", 150, 64, 2], ["trooper", 154, 66, 4]], "to": "base"},
			{"t": 170, "units": [["tank", 150, 64, 3], ["trooper", 154, 66, 5]], "to": "base"}],
		"win": {"type": "waves_cleared"}, "lose": {"type": "hq_lost"},
		"steps": [{"train": "tank", "n": 4}, {"train": "trooper", "n": 7}, {"wave": true}],
		"hints": ["With 2 harvesters the build target is 2 tanks each while you are under attack. Queue tanks at the War Factory.",
			"Select the nearest squad, press D and click the hit building to pull it in.",
			"After the wave is broken the target drops to 1 tank per harvester again: spend on infantry."],
		"tip_win": "Next: have the tanks queued before the second wave.", "tip_lose": "Next: queue tanks the moment the first shots land."}
	d[108] = {"id": 108, "name": "Push to the HQ", "drill": true, "par_minutes": 9,
		"lesson": "Take ground: economy first, then production, then the Command Center. Leave a guard behind.",
		"card": "A full push wins the game but a bare base loses it to a raid. Leave a home guard and the harvester escorts behind, send a full company with its tanks, kill the harvester and refinery first, then the barracks and factory, and the Command Center last.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank", "mortar", "turret"], "money": [2000, 600],
		"start": {"buildings": _base([["factory", 0, [24, 72]], ["turret", 0, [28, 62]]]) + [ehq, ["power", 1, [73, 18]], ["refinery", 1, [79, 25]], ["barracks", 1, [72, 22]], ["factory", 1, [84, 22]], ["turret", 1, [74, 30]], ["turret", 1, [84, 30]]],
			"units": _g("harvester", 0, 46, 146, 2) + _g("trooper", 0, 44, 132, 7) + _g("trooper", 0, 44, 124, 4) + _g("tank", 0, 54, 132, 4) + _g("rocket", 0, 50, 136, 2) + _g("mortar", 0, 58, 138, 1)
				+ _g("harvester", 1, 156, 50, 1) + _g("tank", 1, 156, 66, 2) + _g("trooper", 1, 150, 64, 4)},
		"win": {"type": "destroy_enemy_buildings"}, "lose": {"type": "no_buildings_left"},
		"steps": [{"say": "Next: leave a home guard and harvester escorts, send the company, hit the economy first.", "until": 60}, {"destroy": true}],
		"hints": ["Leave one squad at the base and one at the field. They are not part of the attack.",
			"Hit the harvester and refinery first: with no income the enemy cannot rebuild.",
			"Then the barracks and factory, and the Command Center last. Attack from two directions if you can."],
		"tip_win": "Next: try to win with no harvester lost.", "tip_lose": "Next: keep a guard at home while the company is away."}
	d[109] = {"id": 109, "name": "Safe Passage", "drill": true, "par_minutes": 6,
		"lesson": "Escort duty: scout ahead, infantry on the flanks, tanks front and rear, keep the convoy moving.",
		"card": "A convoy has to arrive, not win fights. Send the Scout ahead to find the ambush, put infantry on the flanks, tanks at the front and rear, and keep the harvesters moving. Do not stop to chase what you meet.",
		"unlocks": ["harvester", "trooper", "rocket", "tank", "scout"], "money": [0, 0],
		"start": {"buildings": [["hq", 0, [14, 74]], ehq],
			"units": _g("harvester", 0, 40, 146, 4, "convoy") + _g("tank", 0, 48, 140, 2) + _g("trooper", 0, 44, 136, 6) + _g("scout", 0, 36, 138, 1)
				+ _g("rocket", 1, 100, 100, 3) + _g("trooper", 1, 104, 104, 3) + _g("buggy", 1, 128, 78, 2)},
		"win": {"type": "convoy", "kind": "harvester", "n": 3, "to": [146, 62], "r": 16.0},
		"lose": {"type": "convoy_lost", "kind": "harvester", "n": 3},
		"steps": [{"train": "scout"}, {"say": "Next: Scout ahead, infantry on the flanks. Move the harvesters to the north-east corner of the map.", "until": 90}, {"wave": true}],
		"hints": ["Three of the four harvesters must reach the north-east, the open ground near the enemy side.",
			"An ambush waits mid-map. The Scout shows it: go around it or let the infantry draw it out.",
			"Do not stop to fight everything. Tanks at the front and rear, keep the harvesters moving."],
		"tip_win": "Next: bring all four harvesters.", "tip_lose": "Next: scout ahead and keep the convoy behind the tanks."}
	d[110] = {"id": 110, "name": "Bring Them Home", "drill": true, "par_minutes": 7,
		"lesson": "Cut-off company: break out and withdraw in stages, cover each other, do not abandon the wounded.",
		"card": "A company behind enemy lines cannot fight its way home alone. Send a relief force to break the ring from outside while the company moves out in short steps: one half covers while the other moves. Bring the wounded first.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper", "rocket", "tank"], "money": [300, 0],
		"start": {"buildings": _base() + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 132, 4) + _g("tank", 0, 54, 132, 1) + _g("rocket", 0, 50, 136, 1)
				+ _g("trooper", 0, 112, 84, 5, "company") + _g("tank", 0, 116, 88, 2, "company") + _g("rocket", 0, 114, 92, 1, "company")
				+ _g("trooper", 1, 96, 100, 4) + _g("rocket", 1, 100, 104, 2) + _g("trooper", 1, 124, 72, 3)},
		"win": {"type": "company_home", "tag": "company", "foot": 4, "veh": 1, "to": [40, 140], "r": 22.0},
		"lose": {"type": "company_dead", "tag": "company"},
		"steps": [{"say": "Next: send the relief force to the ring, then pull the company out toward your base in stages.", "until": 120}, {"destroy": true}],
		"hints": ["The company is at the middle of the map with enemies on the home side. Four men and one tank must get back.",
			"Attack the ring from outside with the relief force. When the ring is open, order the company home (move, or D + base).",
			"Move half the company, then the other half. Wounded first, and never leave a unit behind."],
		"tip_win": "Next: bring every unit home.", "tip_lose": "Next: break the ring from outside before the company moves."}
	d[111] = {"id": 111, "name": "Hold the Bridge", "drill": true, "par_minutes": 7, "map": "river",
		"lesson": "River choke point: tanks cover the bridge head, infantry hold the bank, a scout watches the ferry landing.",
		"card": "A river forces the enemy through the bridge and the ferry, so they arrive in a thin line you can shoot as it comes. Put the tanks where they cover the bridge head, the infantry on the bank beside them, and the Scout at the ferry landing so no one lands unseen. Do not cross to fight: let them come across.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank", "scout"], "money": [700, 0],
		"start": {"buildings": _base() + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("tank", 0, 102, 90, 2) + _g("trooper", 0, 104, 84, 5) + _g("rocket", 0, 98, 92, 1) + _g("scout", 0, 96, 94, 1)},
		"waves": [{"t": 45, "units": [["trooper", 150, 64, 5]], "to": [106, 88]},
			{"t": 130, "units": [["trooper", 150, 64, 4], ["tank", 156, 66, 1], ["buggy", 152, 70, 2]], "to": [106, 88]},
			{"t": 230, "units": [["trooper", 150, 64, 6], ["rocket", 156, 66, 2], ["tank", 158, 70, 2]], "to": [106, 88]}],
		"win": {"type": "waves_cleared"}, "lose": {"type": "no_army"},
		"steps": [{"say": "Next: put the tanks where they cover the bridge head, infantry on the bank, the Scout at the ferry landing.", "until": 40}, {"wave": true}],
		"hints": ["Every attacker must use the bridge or the ferry. Keep your guns pointed at the bridge head and let them come to you.",
			"Tanks a little back from the bank, infantry in front of them. Rockets behind both hit the tanks that cross.",
			"Stay on your side of the river. A company that crosses to chase them is split, and the next wave finds it in the water."],
		"tip_win": "Next: try holding with no loss, then build a turret at the bridge head.", "tip_lose": "Next: keep the tanks together beside the bridge head, and rebuild troopers between waves."}
	d[112] = {"id": 112, "name": "Orders List", "drill": true, "par_minutes": 6,
		"lesson": "Give a squad a list of posts: A take the high ground, B defend the crossing, C guard the harvester.",
		"card": "A list of posts lets one tank or squad work a plan without you. Press { to pick the kind of post, right-click to add it: A is worked first, then B, then C. Hold, Defend and Guard stay until the post ends (key } sets how); a plain right-click order drops the list. The ORDERS card lets you drag posts to reorder and delete them.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper", "rocket", "tank"], "money": [500, 0],
		"start": {"buildings": _base() + [ehq],
			"units": _g("harvester", 0, 46, 146, 1) + _g("trooper", 0, 44, 132, 5) + _g("rocket", 0, 50, 132, 2) + _g("tank", 0, 54, 134, 2)},
		"waves": [{"t": 70, "units": [["trooper", 150, 64, 4]], "to": [46, 140]},
			{"t": 150, "units": [["trooper", 150, 64, 5], ["tank", 156, 66, 1]], "to": [46, 140]},
			{"t": 230, "units": [["trooper", 150, 64, 6], ["rocket", 156, 66, 2]], "to": [46, 140]}],
		"win": {"type": "waves_cleared"}, "lose": {"type": "no_army"},
		"steps": [{"say": "Next: select the tanks, press { and right-click three posts (High ground, Defend, Guard). Watch them work A, B, C.", "until": 60}, {"wave": true}],
		"hints": ["{ cycles the kind of post (see the ORDERS card). Right-click adds it; Alt or Insert at top puts it first.",
			"Guard: pick Guard with {, then click the harvester. The unit follows and defends it until the harvester is gone.",
			"Open the ORDERS card to drag posts into a new order or delete one. Any plain right-click order drops the list."],
		"tip_win": "Next: try the same with the rocket troopers behind the tanks.", "tip_lose": "Next: set posts before the first wave and keep a unit on Guard."}
	_data = d
	return _data


static func ids() -> Array:
	var k := _all().keys()
	k.sort()
	return k


static func is_drill(id: int) -> bool:
	return id >= FIRST and _all().has(id)


static func get_level(id: int) -> Dictionary:
	return _all().get(id, {})


## Called when a level loads (statics survive the scene reload, so reset here).
static func begin(world, level: Dictionary) -> void:
	main = world
	level_id = int(level.get("id", 0))
	spawned = {}
	tagged = {}
	lost_kinds = {}
	hold_t = 0.0
	wave_total = level.get("waves", []).size()


static func note_loss(team: int, kind: String) -> void:
	if team == 0:
		lost_kinds[kind] = int(lost_kinds.get(kind, 0)) + 1


static func tag_unit(tag: String, u) -> void:
	if not tagged.has(tag):
		tagged[tag] = []
	tagged[tag].append(u)


static func alive_tagged(tag: String) -> Array:
	return tagged.get(tag, []).filter(func(u): return is_instance_valid(u) and u.alive)


static func _w(p) -> Vector3:
	return Vector3(float(p[0]), 0.0, float(p[1]))


static func _hill_centre() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for u in G.units:
		if u.team == 0 and u.alive and u.weapon != "" and G.level_at(u.position) >= 1:
			c += u.position
			n += 1
	return c / n if n > 0 else _w([36, 140])


## Spawns due waves; counts the hold timer. Runs once per sim frame from main.gd (game time only: replay safe).
static func tick(delta: float) -> void:
	if main == null or main.level.is_empty() or not main.level.has("waves"):
		if main != null and main.level.get("win", {}).get("type", "") == "hold_high":
			_hold(delta)
		return
	var waves: Array = main.level["waves"]
	for i in waves.size():
		var w: Dictionary = waves[i]
		if spawned.has(i) or G.time < float(w["t"]):
			continue
		spawned[i] = true
		if G.time - float(w["t"]) > WAVE_WINDOW:
			continue
		var list: Array = []
		for e in w["units"]:
			for k in int(e[3]):
				list.append(main.spawn_unit(str(e[0]), 1, Vector3(float(e[1]) + k * 2.0, 0.0, float(e[2]))))
		var to = w["to"]
		var pos: Vector3 = _hill_centre() if to is String and to == "hill" else (_w([36, 140]) if to is String else _w(to))
		G.issue(1, {"type": "amove", "units": list, "pos": pos})
		if G.hud != null:
			G.hud.alert("Enemy wave %d of %d is coming" % [i + 1, waves.size()], Color(1.0, 0.7, 0.4), pos)
	_hold(delta)


static func _hold(delta: float) -> void:
	var c: Dictionary = main.level.get("win", {})
	if c.get("type", "") != "hold_high":
		return
	if _high_count() >= int(c.get("units", 4)):
		hold_t += delta
	else:
		hold_t = 0.0


static func _high_count() -> int:
	var n := 0
	for u in G.units:
		if u.team == 0 and u.alive and u.weapon != "" and G.level_at(u.position) >= 1:
			n += 1
	return n


static func waves_left() -> int:
	return maxi(0, wave_total - spawned.size())


static func enemy_armed() -> int:
	var n := 0
	for u in G.units:
		if u.team == 1 and u.alive and u.weapon != "":
			n += 1
	return n


static func _count_near(units: Array, p: Vector3, r: float, vehicles: bool) -> int:
	var n := 0
	for u in units:
		if (G.squad_class(u) == "vehicle") == vehicles and u.position.distance_to(p) <= r:
			n += 1
	return n


static func count_kind(kind: String) -> int:
	var n := 0
	for u in G.units:
		if u.team == 0 and u.alive and u.kind == kind:
			n += 1
	return n


## One win/lose condition of the types above. Unknown types never fire.
static func cond(c: Dictionary) -> bool:
	match c.get("type", ""):
		"waves_cleared":
			return wave_total > 0 and spawned.size() >= wave_total and enemy_armed() == 0
		"hold_high":
			return hold_t >= HOLD_SECS and wave_total > 0 and spawned.size() >= wave_total and enemy_armed() == 0
		"enemy_army_dead":
			return enemy_armed() == 0
		"hq_lost":
			return G.count_buildings(0, "hq", false) == 0
		"no_army":
			return not G.units.any(func(u): return u.team == 0 and u.alive and u.weapon != "")
		"unit_count_below":
			return count_kind(str(c["kind"])) < int(c["min"])
		"convoy":
			var p := _w(c["to"])
			return G.units.filter(func(u): return u.team == 0 and u.alive and u.kind == c["kind"] and u.position.distance_to(p) <= float(c["r"])).size() >= int(c["n"])
		"convoy_lost":
			return count_kind(str(c["kind"])) < int(c["n"])
		"company_home":
			var list := alive_tagged(str(c["tag"]))
			var p := _w(c["to"])
			return _count_near(list, p, float(c["r"]), false) >= int(c["foot"]) and _count_near(list, p, float(c["r"]), true) >= int(c["veh"])
		"company_dead":
			return alive_tagged(str(c["tag"])).is_empty()
	return false


## Plain-English progress for the OBJECTIVE panel.
static func win_text(c: Dictionary) -> String:
	match c.get("type", ""):
		"waves_cleared":
			return "Beat every enemy wave: wave %d of %d, %d enemy units left" % [mini(spawned.size() + 1, wave_total), wave_total, enemy_armed()]
		"hold_high":
			return "Hold the high ground with %d armed units and beat every wave (wave %d of %d): %d s held (%d up now)" % [int(c.get("units", 4)), mini(spawned.size() + 1, wave_total), wave_total, int(hold_t), _high_count()]
		"enemy_army_dead":
			return "Destroy the enemy force: %d left" % enemy_armed()
		"convoy":
			var p := _w(c["to"])
			var n := G.units.filter(func(u): return u.team == 0 and u.alive and u.kind == c["kind"] and u.position.distance_to(p) <= float(c["r"])).size()
			return "Get %d harvesters to the north-east corner (open ground by the enemy side): %d there" % [int(c["n"]), n]
		"company_home":
			var list := alive_tagged(str(c["tag"]))
			var p := _w(c["to"])
			return "Bring the cut-off company home: %d of %d men and %d of %d vehicle back at base" % [_count_near(list, p, float(c["r"]), false), int(c["foot"]), _count_near(list, p, float(c["r"]), true), int(c["veh"])]
	return ""


static func lose_text(c: Dictionary) -> String:
	match c.get("type", ""):
		"hq_lost": return "You lose if your Command Center falls"
		"no_army": return "You lose if you have no armed units left"
		"unit_count_below": return "You lose if you have no %ss left" % str(c["kind"])
		"convoy_lost": return "You lose if fewer than %d %ss survive" % [int(c["n"]), str(c["kind"])]
		"company_dead": return "You lose if the whole company is destroyed"
	return ""


## The "Next:" shapes added for drills. Returns "" for a step that is not mine.
static func step_text(step: Dictionary, g) -> String:
	if step.has("wave"):
		if wave_total > 0 and spawned.size() < wave_total:
			return "Next: hold out. Wave %d of %d comes at %d:%02d." % [spawned.size() + 1, wave_total, int(main.level["waves"][spawned.size()]["t"]) / 60, int(main.level["waves"][spawned.size()]["t"]) % 60]
		return "Next: finish the last enemy units (%d left)." % enemy_armed()
	if step.has("say"):
		return str(step["say"]).replace("{left}", str(maxi(0, int(step["until"] - g.time))))
	return ""


static func card_key(id: int) -> String:
	return "drill_card_%d" % id


## What went well / what to try, from the real game stats (score screen).
static func advice(win: bool, level: Dictionary, time: float) -> Array:
	var out: Array = []
	if not int(level.get("id", 0)) >= FIRST:
		return out
	var par: float = float(level.get("par_minutes", 6)) * 60.0
	if win:
		out.append("Went well: the objective is done%s." % (" in under par time" if time <= par else ""))
	var h := int(lost_kinds.get("harvester", 0))
	if h > 0:
		out.append("You lost %d harvester%s: keep a squad at the field." % [h, "s" if h > 1 else ""])
	var t := int(lost_kinds.get("tank", 0))
	if t > 0:
		out.append("You lost %d tank%s: keep infantry in front so rockets and guns hit them first." % [t, "s" if t > 1 else ""])
	var r := int(lost_kinds.get("rocket", 0)) + int(lost_kinds.get("mortar", 0))
	if r > 0:
		out.append("You lost %d long-range unit%s: keep them behind the line or on the high ground." % [r, "s" if r > 1 else ""])
	if lost_kinds.is_empty() and win:
		out.append("Nothing was lost. Try the same drill faster than par (%d min)." % int(par / 60.0))
	out.append(str(level.get("tip_win" if win else "tip_lose", "")))
	return out.filter(func(s): return s != "")
