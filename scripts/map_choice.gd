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

const MISSIONS_OWN_MAP := "Missions use their own map. Start a Skirmish to use your map choice."


## Text for the map controls while a campaign mission is pointed at.
static func mission_map_text(lv: Dictionary) -> String:
	var forest_m := str(lv.get("map", "")) == "forest"
	return "This mission has its own map (%s is %s)." % [str(lv.get("name", "it")), "a forest" if forest_m else "desert"]


## Effective kind for this game. `skirmish` = no campaign level. Env vars win (tests).
static func kind(skirmish: bool = true) -> String:
	var e := OS.get_environment("SHARDFALL_MAP_CHOICE")
	if e in KINDS:
		return e
	if OS.get_environment("SHARDFALL_MAP") == "forest":
		return "river" if OS.get_environment("SHARDFALL_RIVER") == "1" else "forest"
	return kind_now if skirmish else "desert"


static func forest(skirmish: bool = true) -> bool:
	return kind(skirmish) != "desert"


static func river(skirmish: bool = true) -> bool:
	return kind(skirmish) == "river"


## Crossing mode of this game: bridge / ferry / both / none (older env route with neither flag).
static func crossing(skirmish: bool = true) -> String:
	if not river(skirmish):
		return "none"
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
	var k := kind(skirmish)
	return "river:" + crossing(skirmish) if k == "river" else k


static func next_kind(cur: String) -> String:
	return KINDS[(KINDS.find(cur) + 1) % KINDS.size()]   # unknown -> first


static func next_crossing(cur: String) -> String:
	return CROSSINGS[(CROSSINGS.find(cur) + 1) % CROSSINGS.size()]


## Apply a saved/recorded tag (from a save or replay) to the menu state.
static func apply_tag(t: String) -> void:
	var parts := t.split(":")
	if parts.size() > 0 and parts[0] in KINDS:
		kind_now = parts[0]
	if parts.size() > 1 and parts[1] in CROSSINGS:
		crossing_now = parts[1]
