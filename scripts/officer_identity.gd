# Shardfall - GPL-3.0-or-later
## Job change #199 (stage B1 of docs/design/CARDS-AND-UPGRADES.md): who the officer is.
## Pure text rules, display only: a one-line blurb per trait, the service record and rule-based medals.
## Medals are DERIVED from the work record every time (no new saved state, no RNG), so saves and replays are untouched.
extends RefCounted

## One line in the game's voice for each trait (first trait leads, the second colours it).
const BLURB := {
	"Bold": "Leads from the front and asks forgiveness later.",
	"Careful": "Counts the enemy twice before the first shot.",
	"Stubborn": "Once he plants his boots, only an order from you moves them, slowly.",
	"Loyal": "Does what you say, even when it hurts.",
	"Proud": "Remembers every word said in front of the squad.",
	"Anxious": "Worries aloud, and is right more often than he is thanked for.",
	"Cunning": "Always finds the back door and the nearest wall.",
	"Reckless": "Sees a retreating enemy and forgets everything else.",
	"Steady": "The same man on a bad day and a good one.",
	"Ambitious": "Wants the hard job, and wants you to notice.",
}

## Medal rules: [name, what earns it, needs]. A medal appears once the record meets it. Numbers are first guesses.
const HELD_MEDAL := 3        # posts held
const KILL_MEDAL := 10       # kills
const CLEAN_KILLS := 5       # kills with no man lost


## "Bold, Careful: Leads from the front... Counts the enemy twice..."
static func blurb(o: Dictionary) -> String:
	var parts: PackedStringArray = []
	for t in o.get("traits", []):
		parts.append(String(BLURB.get(t, "")))
	return " ".join(parts).strip_edges()


## Medals earned so far, as short strings. Order is fixed so the card does not jump around.
static func medals(o: Dictionary) -> Array:
	var out: Array = []
	if int(o.get("held", 0)) >= HELD_MEDAL:
		out.append("Held the line (%d posts)" % HELD_MEDAL)
	if int(o.get("kills", 0)) >= KILL_MEDAL:
		out.append("Marksman's cross (%d kills)" % KILL_MEDAL)
	if int(o.get("lost", 0)) == 0 and int(o.get("kills", 0)) >= CLEAN_KILLS:
		out.append("Clean record (no man lost)")
	return out


## The service record lines: held / lost / kills (the leader's own battles come from rank.gd when known).
static func record(o: Dictionary, leader = null) -> String:
	var s := "Held %d, lost %d, kills %d" % [int(o.get("held", 0)), int(o.get("lost", 0)), int(o.get("kills", 0))]
	if leader != null and is_instance_valid(leader) and leader.get("battles") != null:
		s += ", battles %d" % int(leader.battles)
	return s


## The whole Identity tab text.
static func text_for(o: Dictionary, name: String, leader = null) -> String:
	var lines: Array = [name, blurb(o), "Record: " + record(o, leader)]
	var m := medals(o)
	lines.append("Medals: " + (", ".join(m) if not m.is_empty() else "none yet"))
	return "\n".join(lines)
