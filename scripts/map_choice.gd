# Shardfall - GPL-3.0-or-later
## Job change #143: which skirmish map to play. Desert (the plain map), Forest, or Forest + river with a bridge, a ferry or both.
## Applies to the Sandbox/skirmish only; campaign levels keep their own map. Env vars still work (tests, scripts):
##   SHARDFALL_MAP_CHOICE=desert|forest|river   SHARDFALL_CROSSING=bridge|ferry|both
##   and the older SHARDFALL_MAP=forest SHARDFALL_RIVER=1 SHARDFALL_BRIDGE=1 SHARDFALL_FERRY=1.
extends RefCounted

const KINDS := ["desert", "forest", "river"]
const CROSSINGS := ["bridge", "ferry", "both"]
const KIND_NAMES := {"desert": "Desert", "forest": "Forest", "river": "Forest + river"}
const CROSSING_NAMES := {"bridge": "Bridge", "ferry": "Ferry", "both": "Both"}
const KIND_INFO := {
	"desert": "Open sand with rocks. The classic map.",
	"forest": "Dense woods. Units move along roads and clearings; tall trees hide what is inside.",
	"river": "The forest with a river across the middle. You must cross by bridge or ferry.",
}
const CROSSING_INFO := {
	"bridge": "One bridge over the river. Easy to cross, easy to defend or attack.",
	"ferry": "Rafts carry units over, a few at a time. Slow, and the rafts can be sunk.",
	"both": "A bridge and ferry rafts, so there are two ways across.",
}

static var kind_now := "desert"       # the menu choice (survives the scene reload)
static var crossing_now := "both"
static var notice_pending := false   # #148: show the "missions use their own map" message once after a campaign start

const MISSIONS_OWN_MAP := "Missions use their own map unless you pick one on the mission page. Start a Skirmish to use your Skirmish map."


## Text for the map controls while a campaign mission is pointed at.
static func mission_map_text(lv: Dictionary) -> String:
	var own := own_kind_of(lv)
	return "%s has its own map (%s). Pick another below, or keep it." % [str(lv.get("name", "This mission")), {"forest": "a forest", "river": "a forest with a river"}.get(own, "desert")]


## #149: a campaign mission can be played on another map. "" = the mission's own map (the default).
## Only terrain changes: bases, crystal fields, objectives, enemy plan, money stay as the mission sets them.
static var picks := {}          # mission id -> kind ("" or missing = own map)
static var cur_id := 0          # the mission now loaded (set by begin_level), 0 = skirmish
static var cur_own := "desert"  # that mission's own kind

## Choices a mission cannot use, with the reason (kept by the mission-map test: it greys them, never silently).
## A lesson about trees makes no sense on bare sand.
static func blocked(lv: Dictionary, k: String) -> String:
	var own := own_kind_of(lv)
	if own == "forest" and k == "desert":
		return "this lesson is about the forest"
	if int(lv.get("id", 0)) in [9, 111] and k != "river":
		return "this lesson is about crossing the river"
	return str(BLOCKED.get("%d:%s" % [int(lv.get("id", 0)), k], ""))

const BLOCKED := {}   # "<mission id>:<kind>" -> reason, filled from the mission-map test findings


static func own_kind_of(lv: Dictionary) -> String:
	return preload("res://scripts/levels.gd").map_of(lv)


## The choices to show for a mission: [{kind, label, ok, why}] with "own" first.
static func mission_choices(lv: Dictionary) -> Array:
	var out := [{"kind": "", "label": "Mission's own map (%s)" % KIND_NAMES[own_kind_of(lv)], "ok": true, "why": ""}]
	for k in KINDS:
		if k == own_kind_of(lv):
			continue   # same as the own map (the own entry already covers it)
		var why := blocked(lv, k)
		out.append({"kind": k, "label": KIND_NAMES[k], "ok": why == "", "why": why})
	return out


## Next allowed pick after `cur` ("" = own) for this mission; greyed ones are skipped.
static func next_pick(lv: Dictionary, cur: String) -> String:
	var ch := mission_choices(lv)
	var i := 0
	for j in ch.size():
		if ch[j]["kind"] == cur:
			i = j
	for step in range(1, ch.size() + 1):
		var c: Dictionary = ch[(i + step) % ch.size()]
		if c["ok"]:
			return c["kind"]
	return ""


static func pick_label(lv: Dictionary, pick: String) -> String:
	return "Mission's own map (%s)" % KIND_NAMES[own_kind_of(lv)] if pick == "" else KIND_NAMES[pick]


## Called by main before the map is made. Sets which mission is loaded and its own kind.
static func begin_level(lv: Dictionary) -> void:
	cur_id = int(lv.get("id", 0))
	cur_own = own_kind_of(lv)


static func pick_of(id: int) -> String:
	var k: String = str(picks.get(id, ""))
	return k if k in KINDS else ""


## True when the loaded mission is on a map other than its own ("custom map" on the result).
static func is_custom() -> bool:
	return cur_id > 0 and pick_of(cur_id) != "" and pick_of(cur_id) != cur_own


## Effective kind for this game. `skirmish` = no campaign level. Env vars win (tests).
static func kind(skirmish: bool = true) -> String:
	var e := OS.get_environment("SHARDFALL_MAP_CHOICE")
	if e in KINDS:
		return e
	if OS.get_environment("SHARDFALL_MAP") == "forest":
		return "river" if OS.get_environment("SHARDFALL_RIVER") == "1" else "forest"
	if skirmish:
		return kind_now
	var pk := pick_of(cur_id)   # #149: the player's override for this mission
	return pk if pk != "" else cur_own


static func forest(skirmish: bool = true) -> bool:
	return kind(skirmish) != "desert"


static func river(skirmish: bool = true) -> bool:
	return kind(skirmish) == "river"


## Crossing mode of this game: bridge / ferry / both / none (older env route with neither flag).
static func crossing(skirmish: bool = true) -> String:
	if not river(skirmish):
		return "none"
	if not skirmish and OS.get_environment("SHARDFALL_CROSSING") == "":   # #149: missions always keep a walkable bridge
		return "bridge" if crossing_now == "bridge" else "both"
	var e := OS.get_environment("SHARDFALL_CROSSING")
	if e in CROSSINGS or e == "none":   # "none" is for tests: a river with no way over
		return e
	if OS.get_environment("SHARDFALL_MAP_CHOICE") == "" and OS.get_environment("SHARDFALL_MAP") == "forest":
		var b := OS.get_environment("SHARDFALL_BRIDGE") == "1"
		var f := OS.get_environment("SHARDFALL_FERRY") == "1"
		return "both" if b and f else ("bridge" if b else ("ferry" if f else "none"))
	return crossing_now


static func bridge(skirmish: bool = true) -> bool:
	return crossing(skirmish) in ["bridge", "both"]


static func ferry(skirmish: bool = true) -> bool:
	return crossing(skirmish) in ["ferry", "both"]


## Short text for save files and replays: "desert", "forest", "river:bridge".
static func tag(skirmish: bool = true) -> String:
	if not skirmish:   # #149: "m:own" or "m:river:both" for a mission
		return "m:own" if not is_custom() else "m:" + _plain_tag(kind(false), crossing(false))
	return _plain_tag(kind(skirmish), crossing(skirmish))


static func _plain_tag(k: String, c: String) -> String:
	return "river:" + c if k == "river" else k


static func next_kind(cur: String) -> String:
	return KINDS[(KINDS.find(cur) + 1) % KINDS.size()]   # unknown -> first


static func next_crossing(cur: String) -> String:
	return CROSSINGS[(CROSSINGS.find(cur) + 1) % CROSSINGS.size()]


## #149: apply the tag of a mission save/replay ("m:own", "m:forest"; older files have no "m:" = own map).
static func apply_mission_tag(id: int, t: String) -> void:
	if t.begins_with("m:") and t.substr(2).split(":")[0] in KINDS:
		picks[id] = t.substr(2).split(":")[0]
		var parts := t.substr(2).split(":")
		if parts.size() > 1 and parts[1] in CROSSINGS:
			crossing_now = parts[1]
	else:
		picks.erase(id)


## Apply a saved/recorded tag (from a save or replay) to the menu state.
static func apply_tag(t: String) -> void:
	var parts := t.split(":")
	if parts.size() > 0 and parts[0] in KINDS:
		kind_now = parts[0]
	if parts.size() > 1 and parts[1] in CROSSINGS:
		crossing_now = parts[1]
