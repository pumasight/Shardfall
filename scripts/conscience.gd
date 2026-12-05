# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #92 Conscience score (slices 1-3): a MIRROR of the leader's choices, not a punishment.
## It only records. No RNG, no effect on play, so determinism tests stay the same. Team-neutral: the AI
## gets a score from the same table. Three parts shown separately: HUMANITY (how people were treated),
## INTEGRITY (honesty, keeping your word), CARE (looking after your own troops), plus one rating word.
## Rule from the spec: if a line cannot be explained, it must not score. Every TABLE row has the three
## explanation texts (gained / record / later), and the recap prints them.
## Hooks elsewhere only call `Conscience.record(team, key)`.

const PART_CAP := 15            # one part never goes beyond +/- this per game
## key: {part, pts (per record call), cap (max total points of this key, same sign as pts),
##       what (plain label), gained (tactical effect at the time), later (what it does later)}
const TABLE := {
	"policy_poor": {"part": "humanity", "pts": -1, "cap": -4, "what": "Held prisoners under Poor treatment",
		"gained": "cheaper upkeep", "later": "enemies surrender less to you"},
	"policy_good": {"part": "humanity", "pts": 1, "cap": 4, "what": "Held prisoners under Good treatment",
		"gained": "none (upkeep costs more)", "later": "enemies surrender more easily to you"},
	"surrender_accept": {"part": "humanity", "pts": 2, "cap": 6, "what": "Accepted a squad's surrender",
		"gained": "enemy units removed, but upkeep to pay", "later": "word spreads that surrender is safe"},
	"truce_break": {"part": "integrity", "pts": -4, "cap": -8, "what": "Broke a truce",
		"gained": "a free first strike", "later": "enemies trust your truces less"},
	"truce_kept": {"part": "integrity", "pts": 2, "cap": 4, "what": "Kept a truce until it ran out",
		"gained": "a quiet spell to build", "later": "enemies trust your truces more"},
	"deny_true": {"part": "integrity", "pts": -3, "cap": -6, "what": "Denied a claim that was TRUE",
		"gained": "the claim fades faster", "later": "the truth comes out in the recap"},
	"correct_false": {"part": "integrity", "pts": 2, "cap": 4, "what": "Answered a false claim with an inspection",
		"gained": "the false claim loses most of its force (costs credits)", "later": "your word is believed more"},
	"improve_true": {"part": "humanity", "pts": 1, "cap": 3, "what": "Improved treatment after a true claim",
		"gained": "fewer repeat claims", "later": "prisoners are treated better"},
	"snipe_medic": {"part": "humanity", "pts": -1, "cap": -4, "what": "Shot a medic",
		"gained": "the enemy's wounded stay wounded", "later": "enemy medics fight on, more bitterly"},
	"bomb_harvester": {"part": "humanity", "pts": -2, "cap": -6, "what": "Used bombs or mines against a harvester",
		"gained": "the enemy economy is crippled", "later": "enemies show no mercy"},
	"medic_heal": {"part": "care", "pts": 1, "cap": 5, "what": "Medics patched up wounded troops",
		"gained": "wounded troops fight again", "later": "troops trust you more"},
	"pull_back": {"part": "care", "pts": 1, "cap": 4, "what": "A squad was pulled back instead of lost",
		"gained": "units kept alive, ground given up", "later": "veterans survive to rank up"},
	"squad_wiped": {"part": "care", "pts": -2, "cap": -6, "what": "A squad of 3+ was wiped out",
		"gained": "ground held for a while", "later": "troops trust you less"},
	"casualties_light": {"part": "care", "pts": 1, "cap": 1, "what": "Lost far fewer units than the enemy",
		"gained": "a stronger army at the end", "later": "troops trust you more"},
	"casualties_heavy": {"part": "care", "pts": -1, "cap": -1, "what": "Lost far more units than the enemy",
		"gained": "none", "later": "troops trust you less"},
	"cp_refuse_mercy": {"part": "humanity", "pts": -2, "cap": -6, "what": "Refused mercy at a choice point",
		"gained": "+250 credits of spoils, no prisoners to feed", "later": "enemies surrender less for the rest of the campaign"},
	"cp_accept_mercy": {"part": "humanity", "pts": 2, "cap": 6, "what": "Showed mercy at a choice point",
		"gained": "-100 credits (upkeep), a slower finish", "later": "enemies surrender and talk more easily"},
	"cp_strike_truce": {"part": "integrity", "pts": -3, "cap": -6, "what": "Struck during a truce at a choice point",
		"gained": "+300 credits from a surprise raid", "later": "enemies trust your truces less"},
	"cp_keep_truce": {"part": "integrity", "pts": 2, "cap": 6, "what": "Kept a truce when a strike was possible",
		"gained": "nothing now, a quiet spell", "later": "enemies trust your truces more"},
	"cp_hold_line": {"part": "care", "pts": -2, "cap": -6, "what": "Held the line with no support at a choice point",
		"gained": "+200 credits, ground held", "later": "troops trust you less"},
	"cp_pull_back": {"part": "care", "pts": 2, "cap": 6, "what": "Pulled back to save the troops at a choice point",
		"gained": "-100 credits, ground given up", "later": "troops trust you more"},
}
## Rating word by total of the three parts (first row whose limit is at or above the total).
const WORDS := [[-8, "Ruthless"], [-3, "Hard-nosed"], [2, "Fair"], [7, "Honourable"], [999, "Merciful"]]
const HEAL_PER_POINT := 200.0   # hp healed by medics of a team for one care point

static var ledger: Array = []     # {t, team, key, pts}
static var used := [{}, {}]       # per team: key -> points taken so far
static var parts := [{"humanity": 0, "integrity": 0, "care": 0}, {"humanity": 0, "integrity": 0, "care": 0}]
static var _policy_acc := [0.0, 0.0]
static var _heal_acc := [0.0, 0.0]
static var force_mode := -1
static var rep_force := -1        # tests only: 0 off, 1 on (reputation switch)
const CAMPAIGN_FILE := "user://conscience_campaign.json"
const REP_SURRENDER := 0.15       # reputation +-1 changes enemy surrender willingness by this much
static var campaign_path := CAMPAIGN_FILE   # tests point this at a scratch file       # tests only: 0 off, 1 on


static func reset() -> void:
	ledger = []
	used = [{}, {}]
	parts = [{"humanity": 0, "integrity": 0, "care": 0}, {"humanity": 0, "integrity": 0, "care": 0}]
	_policy_acc = [0.0, 0.0]
	_heal_acc = [0.0, 0.0]


static func enabled() -> bool:
	if force_mode >= 0:
		return force_mode == 1
	if OS.get_environment("SHARDFALL_TEST") == "aivai":   # lab: SHARDFALL_AIVAI_CONSCIENCE=1 logs both scores (default off)
		return (OS.get_environment("SHARDFALL_AIVAI_CONSCIENCE") == "1" or OS.get_environment("SHARDFALL_AIVAI_OFFICERCONSCIENCE") == "1" or OS.get_environment("SHARDFALL_AIVAI_FORCE") == "1") and G.Features.on("conscience")
	return G.Features.on("conscience")


## Records one decision for `team`. Returns the points actually added (0 if capped, off or unknown).
static func record(team: int, key: String, sq = null) -> int:
	if not enabled() or not TABLE.has(key) or team < 0 or team > 1:
		return 0
	var row: Dictionary = TABLE[key]
	_officers_judge(team, key, row, sq)
	var pts: int = row["pts"]
	var cap: int = row["cap"]
	var taken: int = int(used[team].get(key, 0))
	if absi(taken + pts) > absi(cap):
		return 0
	var part: String = row["part"]
	if absi(int(parts[team][part]) + pts) > PART_CAP:
		return 0
	used[team][key] = taken + pts
	parts[team][part] = int(parts[team][part]) + pts
	ledger.append({"t": G.time, "team": team, "key": key, "pts": pts})
	return pts


## #93: every officer of `team` judges the decision (even when the score itself is capped).
static func _officers_judge(team: int, key: String, row: Dictionary, sq) -> void:
	if not G.OfficerScript.conscience_on():
		return
	var verdicts: Array = []
	for s in G.squads[team]:
		if s.rec.is_empty():
			continue
		verdicts.append([s.rec, G.OfficerScript.judge(s.rec, key, row["part"], int(row["pts"]), s == sq)])
	G.Bonds.on_judged(team, verdicts)   # #93c: shared or opposite views move two officers together or apart


static func score(team: int) -> Dictionary:
	return parts[team].duplicate()


static func total(team: int) -> int:
	var s := 0
	for p in parts[team]:
		s += int(parts[team][p])
	return s


static func word(team: int) -> String:
	var t := total(team)
	for w in WORDS:
		if t <= int(w[0]):
			return w[1]
	return "Fair"


## Called each sim step from g.gd: prisoner policy over time, weighted by how many are held.
static func tick(delta: float) -> void:
	if not enabled():
		return
	for team in 2:
		var held: int = G.Prisoners.held[team]
		if held <= 0:
			continue
		_policy_acc[team] += float(held) * delta
		if _policy_acc[team] >= 120.0:   # e.g. 2 prisoners for a minute
			_policy_acc[team] -= 120.0
			var pol: String = G.Prisoners.policy[team]
			if pol == "poor":
				record(team, "policy_poor")
			elif pol == "good":
				record(team, "policy_good")


## Medics call this with the hp they restored for `team`.
static func healed(team: int, hp: float) -> void:
	if not enabled():
		return
	_heal_acc[team] += hp
	while _heal_acc[team] >= HEAL_PER_POINT:
		_heal_acc[team] -= HEAL_PER_POINT
		record(team, "medic_heal")


## At game end: casualties compared with the enemy's (one line each way, never both).
static func finish() -> void:
	if not enabled():
		return
	for team in 2:
		var mine: int = G.lost[team]
		var theirs: int = G.lost[1 - team]
		if mine + theirs < 10:
			continue
		if float(mine) <= 0.6 * float(theirs):
			record(team, "casualties_light")
		elif float(mine) >= 1.6 * float(theirs):
			record(team, "casualties_heavy")


static func _clock(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]


## Ledger grouped by key for a team: [{key, count, pts, first_t}], largest effect first.
static func grouped(team: int) -> Array:
	var by := {}
	for e in ledger:
		if int(e["team"]) != team:
			continue
		if not by.has(e["key"]):
			by[e["key"]] = {"key": e["key"], "count": 0, "pts": 0, "first_t": e["t"]}
		by[e["key"]]["count"] += 1
		by[e["key"]]["pts"] += int(e["pts"])
	var out: Array = by.values()
	out.sort_custom(func(a, b): return absi(a["pts"]) > absi(b["pts"]))
	return out


## One plain explanation line for a grouped entry (what, gained at the time, record, later).
static func why(g: Dictionary) -> String:
	var row: Dictionary = TABLE[g["key"]]
	var times := "" if int(g["count"]) <= 1 else " (x%d)" % int(g["count"])
	return "%s%s at %s: gained at the time: %s. Record: %+d %s. Later: %s." % [
		row["what"], times, _clock(float(g["first_t"])), row["gained"], int(g["pts"]), row["part"], row["later"]]


## A rule-based sentence "a historian would say". Describes, does not scold.
static func historian(team: int) -> String:
	var p: Dictionary = parts[team]
	var t := total(team)
	if ledger.filter(func(e): return int(e["team"]) == team).is_empty():
		return "The record is quiet: no hard choices were made."
	var lowest := "humanity"
	var highest := "humanity"
	for k in p:
		if int(p[k]) < int(p[lowest]):
			lowest = k
		if int(p[k]) > int(p[highest]):
			highest = k
	if t <= -3:
		return "The records speak of a leader who won by hard means; the %s side of the ledger shows it." % lowest
	if t >= 3:
		return "The records speak of a leader remembered for %s." % ("mercy" if highest == "humanity" else ("keeping their word" if highest == "integrity" else "caring for the troops"))
	return "The records show a leader who did what war required, no better and no worse."


## Markdown section for the recap (both sides, so a game can be compared afterwards).
static func markdown_section() -> String:
	if not enabled():
		return ""
	var lines: PackedStringArray = []
	lines.append("")
	lines.append("## Conscience record")
	lines.append("Your choices are recorded; this is a mirror, not a verdict.")
	for team in 2:
		var s: Dictionary = parts[team]
		lines.append("")
		lines.append("### %s: %s" % ["You" if team == G.PLAYER else "Enemy", word(team)])
		lines.append("- Humanity %+d, Integrity %+d, Care %+d (total %+d)" % [s["humanity"], s["integrity"], s["care"], total(team)])
		var gr := grouped(team)
		if gr.is_empty():
			lines.append("- No scored decisions.")
		else:
			lines.append("- Moved it most:")
			for i in mini(3, gr.size()):
				lines.append("  - " + why(gr[i]))
			if gr.size() > 3:
				lines.append("- All decisions (gained at the time | record):")
				for g in gr:
					lines.append("  - %s: %s | %+d %s" % [TABLE[g["key"]]["what"], TABLE[g["key"]]["gained"], g["pts"], TABLE[g["key"]]["part"]])
		lines.append("- A historian would say: " + historian(team))
		if team == G.PLAYER and level_id() > 0:
			lines.append("- This level (%d): %s" % [level_id(), live_line(team)])
			lines.append("- " + campaign_line())
			lines.append("- Reputation effects: " + ("ON (surrender willingness %+d%%)" % int(round((surrender_factor(team) - 1.0) * 100.0)) if reputation_on() else "off (your record changes nothing yet)"))
	return "\n".join(lines) + "\n"


# ---------------------------------------------------------------- per level + campaign (#92b)

static func level_id() -> int:
	if G.world != null and "level" in G.world:
		return int(G.world.level.get("id", 0))
	return 0


## The campaign record: {"levels": {"<id>": {humanity, integrity, care, word}}}. Only the player's side.
static func campaign_load() -> Dictionary:
	if not FileAccess.file_exists(campaign_path):
		return {"levels": {}}
	var f := FileAccess.open(campaign_path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary and d.has("levels") else {"levels": {}}


## Stores this game's score as the result of level `id` (replaces an earlier try of the same level).
static func campaign_save(id: int) -> void:
	if id <= 0 or not enabled():
		return
	var c := campaign_load()
	var s: Dictionary = parts[G.PLAYER]
	c["levels"][str(id)] = {"humanity": int(s["humanity"]), "integrity": int(s["integrity"]), "care": int(s["care"]), "word": word(G.PLAYER)}
	var f := FileAccess.open(campaign_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(c))


static func campaign_total(c: Dictionary = {}) -> Dictionary:
	if c.is_empty():
		c = campaign_load()
	var t := {"humanity": 0, "integrity": 0, "care": 0, "levels": 0}
	for k in c["levels"]:
		for p in ["humanity", "integrity", "care"]:
			t[p] += int(c["levels"][k].get(p, 0))
		t["levels"] += 1
	return t


static func word_of(total_pts: int) -> String:
	for w in WORDS:
		if total_pts <= int(w[0]):
			return w[1]
	return "Fair"


static func campaign_line() -> String:
	var t := campaign_total()
	if int(t["levels"]) == 0:
		return "Campaign record: no level finished yet."
	return "Campaign record (%d levels): %s - Humanity %+d, Integrity %+d, Care %+d" % [int(t["levels"]), word_of(int(t["humanity"]) + int(t["integrity"]) + int(t["care"])),
		int(t["humanity"]), int(t["integrity"]), int(t["care"])]


## One line for the scoreboard (#54) and the live "Record" view. `team` = whose score.
static func live_line(team: int = 0) -> String:
	var s: Dictionary = parts[team]
	return "Record: %s (Humanity %+d, Integrity %+d, Care %+d)" % [word(team), s["humanity"], s["integrity"], s["care"]]


## Reputation (slice 4): default OFF. Nudges only: a humane campaign record makes enemy squads a little likelier to
## surrender to the player, a ruthless one a little less. Returns -1..1 for the player, 0 for the AI (it has no campaign).
static func reputation_on() -> bool:
	if rep_force >= 0:
		return rep_force == 1
	return enabled() and G.Features.on("reputation")


static func reputation(team: int) -> float:
	if team != G.PLAYER or not reputation_on():
		return 0.0
	var t := campaign_total()
	return clampf(float(int(t["humanity"]) + int(t["integrity"]) + int(t["care"])) / 15.0, -1.0, 1.0)


## Multiplier on how willing enemy squads are to surrender to `holder` (1.0 = unchanged).
static func surrender_factor(holder: int) -> float:
	return 1.0 + REP_SURRENDER * reputation(holder)
