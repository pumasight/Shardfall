# Shardfall - GPL-3.0-or-later
extends RefCounted
## Info box on hover (Job change #58). Hold the mouse over a unit or building and press I: a small box says what it is
## for and what beats it. All text lives in TABLE (kind -> one or two plain sentences), so a new unit/building adds ONE entry.
## `text_for` returns "" when the thing is hidden by fog or its feature is switched off (nothing is leaked).

const Features = preload("res://scripts/features.gd")
const Prisoners = preload("res://scripts/prisoners.gd")   # #90 slice 2b: held-prisoner line for holding buildings

## Guard steps shown in the info box of units that can guard (#83).
const GUARD_HINT := "Guard: 1 Select units. 2 Press A. 3 Click a friendly unit or building."

const TABLE := {
	# units
	"trooper": "Cheap rifle infantry. Good against other infantry, weak against vehicles and rockets. Keep behind tanks.",
	"rocket": "Rocket infantry. Cracks vehicles and buildings from farther than a trooper, but fragile up close.",
	"buggy": "Fast light raider. Hunts harvesters and mortars, loses to rockets and tanks.",
	"tank": "Main battle tank. Strong armour, shells hurt vehicles and buildings, weak against rocket troopers in numbers.",
	"scout": "Fast, unarmed explorer with little sight. Reveals the map; flees from enemies.",
	"airscout": "Flying scout with big sight. Cannot see under forest canopy; dies fast.",
	"sensor": "Sensor Drone: huge sight shared with all your units, so tanks and mortars can fire at what it spots. Cannot fight.",
	"medic": "Medic: heals nearby infantry (not vehicles, not itself), two medics per patient at most. Cannot fight; splash damage and raiders kill it.",
	"spy": "Endgame only. Walks into the enemy Command Center once to map their buildings, then is spent.",
	"mortar": "Mortar Crawler: very long range, splash damage, cannot hit close targets. Needs a spotter. Raiders beat it.",
	"sniper": "Kills infantry from far away, one slow shot at a time. Vehicles shrug it off; helpless up close.",
	"hunter": "Hunter Skimmer: fast, fragile raider that hunts sensors, medics, artillery and harvesters by itself. E picks its target type. Guard soft targets; turrets and tanks kill it.",
	"lure": "Unarmed decoy. Enemy fighters that see it chase it: lead them into a trap.",
	"bomber": "Suicide Bomber: big blast that hurts friend and foe. Keep your own troops back.",
	"harvester": "Collects crystals and returns them to a Refinery: your income. Defend it, the enemy hunts it.",
	# buildings
	"hq": "Command Center: your base heart. Lose every building and you lose the game.",
	"power": "Power Plant: other buildings need power. Low power slows production.",
	"refinery": "Refinery: harvesters unload crystals here. Gives a first harvester.",
	"barracks": "Barracks: trains infantry. Right-click ground for a rally point.",
	"factory": "War Factory: builds vehicles and repairs damaged ones parked nearby.",
	"turret": "Gun Turret: fixed defence. Strong against vehicles, out-ranged by mortars.",
	"bunker": "Bunker: sturdy gun on a road, one per phase per side. Weak to mortars and bombers.",
	"popup": "Popup Turret: hidden until enemies are close, then fires. Great against rushes; sensors can spot it.",
	# weather and day/night: not units, shown on the HUD line under the idle count (see env_text)
	"sky_clear": "Clear sky: normal sight for everyone.",
	"sky_rain": "Rain: ground sight is a little shorter and bombers are grounded.",
	"sky_heavy_fog": "Heavy fog: ground units see far less; sensor drones keep full sight.",
	"sky_storm": "Storm: rain rules apply and bombers stay grounded.",
	"day": "Day: full sight for every unit.",
	"dusk": "Dusk: ground sight shrinks for a while; sensor drones are not affected.",
	"night": "Night: ground units see about 60% as far; sensor drones keep full sight.",
	"dawn": "Dawn: sight returns to normal over the next minutes.",
	"phantom": "Night: units may hear things and freeze for a few seconds. Harmless.",
	# scenery (#104): terrain objects, named on hover. Keys match main.gd scenery_kind and crystal nodes.
	"tree": "Tree: an obstacle that blocks movement. Units path around the woods.",
	"rock": "Rock: an obstacle that blocks movement. Units path around it.",
	"crystal": "Shard crystals: harvesters mine them for credits. They slowly grow back.",
	"wreck": "Scrap wreck: a destroyed vehicle. Harvesters salvage part of its cost.",
}

## Hover tag (#104): the mouse rests this long before a tag shows (no key needed).
const HOVER_DWELL := 0.4
const SCENERY_NAMES := {"tree": "Tree", "rock": "Rock", "crystal": "Shard crystals", "wreck": "Scrap wreck"}

## Text for a weather/day-night key (TABLE key, not a unit or building), or "" if unknown.
static func env_text(key: String) -> String:
	return TABLE.get(key, "")

static func has_entry(kind: String) -> bool:
	return TABLE.has(kind)

## Text for a scenery object (tree, rock, crystal, wreck), or "" if the kind is unknown.
## `amount` < 0 means "no amount line" (trees and rocks have none).
static func scenery_text(kind: String, amount: float = -1.0) -> String:
	if not TABLE.has(kind) or not SCENERY_NAMES.has(kind):
		return ""
	var lines: Array = [SCENERY_NAMES[kind], TABLE[kind]]
	if amount >= 0.0:
		lines.append("About %d crystals left" % int(amount))
	var out := ""
	for i in lines.size():
		out += ("" if i == 0 else "\n") + str(lines[i])
	return out

## #161: "Power: 140 used / 200 made (this plant +100)", plus what is short. Own plants only.
static func power_line(e) -> String:
	var made: int = G.power_made(e.team)
	var used: int = G.power_used(e.team)
	var s := "Power: %d used / %d made (this plant +%d)" % [used, made, int(e.stats["power"])]
	if used > made:
		s += " - SHORT by %d, build another plant" % (used - made)
	return s

## Short hover tag from a full info text: the name line plus the first sentence of the next line.
## Keeps the tag to two lines so it does not cover the map.
static func tag_text(full: String) -> String:
	if full == "":
		return ""
	var lines := full.split("\n")
	if lines.size() < 2:
		return lines[0]
	var s: String = lines[1]
	if s.begins_with("Power:"):
		return lines[0] + "\n" + s   # the power line is the point of a plant's tag
	var cut := s.find(". ")
	if cut >= 0:
		s = s.substr(0, cut + 1)
	return lines[0] + "\n" + s

## Text for the thing under the mouse, or "" if nothing may be shown.
static func text_for(e) -> String:
	if e == null or not is_instance_valid(e) or not e.visible:
		return ""
	var k: String = e.kind
	if not TABLE.has(k) or not Features.kind_on(k):
		return ""
	var spec: Dictionary = G.UNITS[k] if G.UNITS.has(k) else G.BUILDINGS[k]
	var own: bool = e.team == G.PLAYER
	var lines: Array = ["%s%s" % [spec["name"], "" if own else " (enemy)"], TABLE[k]]
	if own and k == "power":
		lines.insert(1, power_line(e))   # #161: the power meter lives here, not on the status card
	if own:
		lines.append("HP %d / %d" % [int(e.hp), int(e.max_hp)])
		# Change modefeedback 2: the guard steps, shown for units that can guard (#83).
		if e.has_method("can_guard") and e.can_guard():
			lines.append(GUARD_HINT)
	else:
		lines.append("HP: %s" % ("damaged" if e.hp < e.max_hp * 0.5 else "healthy"))
	if spec.has("range") and float(spec["range"]) > 0.0:
		lines.append("Range %d m, sight %d m" % [int(spec["range"]), int(spec.get("sight", 0))])
	# Job change #90 slice 2b: holding buildings show how many prisoners they keep and what that costs.
	if own and Prisoners.HOLD_CAPACITY.has(k):
		var held: int = Prisoners.held[e.team]
		var per_min := int(round(float(held) * Prisoners.UPKEEP_PER_SEC * Prisoners.upkeep_scale(e.team) * 60.0))
		lines.append("Prisoners held: %d of %d, upkeep %d credits/min" % [held, G.prisoner_capacity(e.team), per_min])
		lines.append("Treatment: %s (how you treat prisoners)" % String(Prisoners.policy[e.team]).capitalize())
		var claim_s: float = G.Allegations.strength(e.team)
		if claim_s > 0.02:
			lines.append("Claims against you: %d%% (fading)" % int(round(claim_s * 100.0)))
		if G.Conscience.enabled():
			lines.append(G.Conscience.live_line(e.team))   # #92b: the running record, only where prisoners are kept
		if G.OfficerScript.conscience_on():
			var lean := G.OfficerScript.leaning_summary(e.team)   # #93f: how many officers lean each way
			if lean != "":
				lines.append("Officers: " + lean)
	var out := ""
	for i in lines.size():
		out += ("" if i == 0 else "\n") + str(lines[i])
	return out
