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
}
## Rating word by total of the three parts (first row whose limit is at or above the total).
const WORDS := [[-8, "Ruthless"], [-3, "Hard-nosed"], [2, "Fair"], [7, "Honourable"], [999, "Merciful"]]
const HEAL_PER_POINT := 200.0   # hp healed by medics of a team for one care point

static var ledger: Array = []     # {t, team, key, pts}
static var used := [{}, {}]       # per team: key -> points taken so far
static var parts := [{"humanity": 0, "integrity": 0, "care": 0}, {"humanity": 0, "integrity": 0, "care": 0}]
static var _policy_acc := [0.0, 0.0]
static var _heal_acc := [0.0, 0.0]
static var force_mode := -1       # tests only: 0 off, 1 on


static func reset() -> void:
	ledger = []
	used = [{}, {}]
	parts = [{"humanity": 0, "integrity": 0, "care": 0}, {"humanity": 0, "integrity": 0, "care": 0}]
	_policy_acc = [0.0, 0.0]
	_heal_acc = [0.0, 0.0]


static func enabled() -> bool:
	if force_mode >= 0:
		return force_mode == 1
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
	for s in G.squads[team]:
		if s.rec.is_empty():
			continue
		G.OfficerScript.judge(s.rec, key, row["part"], int(row["pts"]), s == sq)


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
	return "\n".join(lines) + "\n"
