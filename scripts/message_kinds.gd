# Shardfall - GPL-3.0-or-later
# ONE table for every kind of message the game shows: id -> importance (1-5) and category.
# The MESSAGES card (colours, bars, filters) and the voice lines (#153) both read this, so they always agree.
#   1 critical  - base attacked, building lost, defeat, objective done
#   2 important - under fire, retreat, support request, enemy sighted, promotion, decisions waiting
#   3 routine   - reports, completions, news
#   4 orders    - acknowledgement of what you asked
#   5 chatter   - tips, mode changes, small talk
# Messages are plain text at the call sites, so a kind is found by its words: first matching row wins.
# A pattern "a&b" needs both words. Patterns are lower case. No match = "other" (3, system); the test
# message_kinds fails on any literal message in the scripts that would land there, so add a row instead.
extends RefCounted

const CATEGORIES := ["combat", "economy", "intel", "orders", "staff", "system"]
const CATEGORY_LABELS := {"combat": "Combat", "economy": "Economy", "intel": "Intel", "orders": "Orders", "staff": "Staff and officers", "system": "System"}

## Words for the legend and the F4 help line (same words in both places).
const LEGEND := [
	[1, "!!", "Critical: base attacked, building lost, defeat, objective done. Red bar, bold."],
	[2, "!", "Important: under fire, retreat, request for support, enemy seen, promotion. Orange bar, bold."],
	[3, "", "Routine: reports and news. White."],
	[4, "", "Order acknowledged. Grey."],
	[5, "", "Chatter: tips and small changes. Dim grey."],
]

## Kinds that mean "something is happening to you": they stop skip-to-the-action and the slow-down for fights.
## Routine news (dusk, idle reminders, staff decisions, tips) never does.
const FIGHT_KINDS := ["base_attacked", "building_lost", "wave_warning", "enemy_sighted", "support_request", "harvester_lost"]

static func is_fight_kind(kind_id: String) -> bool:
	return kind_id in FIGHT_KINDS


## id -> [importance, category, [patterns]]. Order matters: specific rows first.
const KINDS := {
	"enemy_building_down": [2, "combat", ["enemy&destroyed", "unknown was destroyed"]],
	"base_attacked": [1, "combat", ["under attack", "away alert", "base attacked:"]],
	"building_lost": [1, "combat", ["destroyed", "breaking"]],
	"objective": [1, "system", ["objective complete", "objective failed", "victory", "defeat", "level complete"]],
	"save_failed": [1, "system", ["save failed", "report failed"]],
	"wave_warning": [2, "combat", ["attack wave", "is coming", "leveling the", "has been leveled", "wearing down", "incoming fire", "killed our", "trees rustle", "shelling the ridge"]],
	"enemy_sighted": [2, "intel", ["spotted", "enemy units in the", "intel report", "unknowns located", "heard something", "unusual activity"]],
	"promotion": [2, "staff", ["promoted", "fell after", "has fallen"]],
	"support_request": [2, "staff", ["requests", "outnumbered", "counter-attacking", "pulling back", "is in contact", "surrendered", "hesitates", "refuse", "about to lose our post"]],
	"decision": [2, "staff", ["decision -", "yes, n = no", "y = yes", "(press the number"]],
	"defection": [2, "staff", ["has quit", "has deserted", "has gone over", "a new officer"]],
	"harvester_lost": [2, "economy", ["harvester lost", "harvester destroyed", "harvester killed"]],
	"comeback": [3, "economy", ["comeback", "help is on the way"]],
	"unit_ready": [3, "economy", [" ready", "complete", "airdrop", "salvaged", "crystal surge", "crystal blight", "no credits", "claim:"]],
	"weather": [3, "intel", ["dusk", "dawn", "forecast", "roads are turning", "weather", "fever", "sky:", "storm", "fog", "rain"]],
	"report": [3, "staff", ["is your commander", "joining your attack", "low on supply, going home", "back to my own work", "engineers:", "goes to look", "nobody there, going back", "(squad ", "is escorting", "operations:", "quartermaster: queued", "enemy holds back", "away mode", "while you were away", "nothing needed you", "general", "morale", "battles", "scout:", "objective", "truce starts", "truce"]],
	"staff_setting": [4, "staff", ["doctrine:", "quartermaster:", "autopilot", "authority now", "understood", "noted.", "proposal", "no answer", "reply to the claim", "you chose", "(no answer)", "prisoner", "reserves stay"]],
	"order_ack": [4, "orders", ["orders list cleared", "orders list: ", "men gather behind it", "pulls back to merge", "reinforcing ", "heavy units sent", "patrol set", "patrol moving", "road ordered", "planted", "hold ground", "hunter mission", "deployed", "packed up", "repeat", "group flags", "waypoints cleared", "group ", "undoes", "spy on the way", "scout heading", "to test", "new things to test", "assigned", "saved (", "saved.", "autosaved", "loaded", "ordered", "exported", "report written", "game speed", "skipping to the action", "back to normal speed", "paused:", "attacking.", "defending the building", "handed back", "direct control", "role:", "holding position", "squad "]],
	"order_fail": [4, "orders", ["can't", "cannot", "not enough", "requires ", "already built", "no idle", "no earlier camera", "no squads", "needs a ", "no saved replay", "needs the development folder", "no usable save", "no save in", "that save is from", "needs selected squad", "no attacks during", "nobody reached", "failed", "cancelled", "skipped", "no claim"]],
	"tip": [5, "system", ["tip:", "report saved", "hint:", "click ", "press ", "numbered rings", "follow selection", "sound ", "map edge", "mode cancelled", "squad attack", "defend:", "guard:", "build road", "plant ied", "patrol:", "options:", "art look", "dock test", "build up", "away mode is switched", "show ", "switched off", "idle unit", "idle units"]],
}

const OTHER := [3, "system"]


## Kind id for a message text, "" when no row matches.
static func kind_of(text: String) -> String:
	var low := text.to_lower()
	for id in KINDS:
		for pat in KINDS[id][2]:
			var ok := true
			for part in String(pat).split("&"):
				if not low.contains(part):
					ok = false
					break
			if ok:
				return id
	return ""


static func importance_of_kind(id: String) -> int:
	return int(KINDS[id][0]) if KINDS.has(id) else int(OTHER[0])


static func category_of_kind(id: String) -> String:
	return String(KINDS[id][1]) if KINDS.has(id) else String(OTHER[1])


## [importance, category, kind id] for a message; `kind` forces a row (call sites that know better).
static func classify(text: String, kind: String = "") -> Array:
	var id := kind if KINDS.has(kind) else kind_of(text)
	return [importance_of_kind(id), category_of_kind(id), id]


# ---------- look ----------

## Bar colour per importance: normal palette, then a colour-blind one that also differs in brightness.
static func bar_colour(imp: int, cb: bool) -> Color:
	if cb:
		return [Color(1.0, 0.95, 0.25), Color(0.45, 0.75, 1.0), Color(0.9, 0.9, 0.9), Color(0.6, 0.6, 0.6), Color(0.45, 0.45, 0.45)][clampi(imp, 1, 5) - 1]
	return [Color(1.0, 0.25, 0.2), Color(1.0, 0.62, 0.15), Color(0.92, 0.92, 0.92), Color(0.62, 0.62, 0.64), Color(0.46, 0.46, 0.48)][clampi(imp, 1, 5) - 1]


## Text colour: 1-2 and 4-5 use the ramp, 3 keeps the colour the call site chose (green news stays green).
static func text_colour(imp: int, call_col: Color, cb: bool) -> Color:
	if imp == 3:
		return call_col
	var c := bar_colour(imp, cb)
	return c.lightened(0.25) if imp <= 2 else c


static func bar_width(imp: int) -> int:
	return 6 if imp == 1 else (4 if imp == 2 else 0)


static func symbol(imp: int) -> String:
	return "!! " if imp == 1 else ("! " if imp == 2 else "")


static func is_bold(imp: int) -> bool:
	return imp <= 2


static func legend_text() -> String:
	var lines: PackedStringArray = []
	for row in LEGEND:
		lines.append(("%s " % row[1] if row[1] != "" else "") + String(row[2]))
	return "\n".join(lines)


## Same words as the legend, one line for the F4 help.
const LEGEND_SHORT := "Red bar, bold, !!: critical. Orange bar, bold, !: important. White: routine. Grey: order answers and chatter."


static func legend_short() -> String:
	return LEGEND_SHORT


# ---------- settings (features.json) ----------

static func colours_on() -> bool:
	return bool(G.Features.load_state().get("msg_colours", true))


static func set_colours(v: bool) -> void:
	var d: Dictionary = G.Features.load_state()
	d["msg_colours"] = v
	G.Features.save_state(d)


## Filter: highest importance number shown (5 = all, 2 = important only) and a category ("" = any).
static func filter_max() -> int:
	return 2 if int(G.Features.load_state().get("msg_filter_max", 5)) == 2 else 5


static func filter_cat() -> String:
	var c := String(G.Features.load_state().get("msg_filter_cat", ""))
	return c if c in CATEGORIES else ""


static func set_filter(max_imp: int, cat: String) -> void:
	var d: Dictionary = G.Features.load_state()
	d["msg_filter_max"] = max_imp
	d["msg_filter_cat"] = cat
	G.Features.save_state(d)


static func passes(imp: int, cat: String, max_imp: int, want_cat: String) -> bool:
	return imp <= max_imp and (want_cat == "" or cat == want_cat)
