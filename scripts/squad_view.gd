# Shardfall - GPL-3.0-or-later
## Job change #170: display-only helpers that make squads and officers readable (log lines, roll call,
## selection text). Nothing here changes the simulation, so saves and replays are unaffected.
const NEWS_GAP := 8.0   # seconds between two "joins" lines for the same squad (no log spam)
static var last_line := ""   # the latest news line (tests read it)
static var _last_news := {}   # squad -> game time of its last join line


static func on(team: int) -> bool:
	return team == G.PLAYER and G.hud != null and G.Features.on("squad_view")


static func _who(sq) -> String:
	return sq.officer if sq.officer != "" else "Squad " + sq.name


## A unit's kind in plain words ("Trooper", "Tank").
static func kind_name(u) -> String:
	return str(u.stats["name"]) if "stats" in u else "unit"


## What one member is doing, in words (guard target, patrol, harvest, order).
static func job_words(u) -> String:
	if u.guard_of != null and is_instance_valid(u.guard_of):
		return "guarding the %s" % kind_name(u.guard_of)
	if u.patrol is Array and not u.patrol.is_empty():
		return "on patrol (%d points)" % u.patrol.size()
	match u.order:
		"move": return "moving"
		"amove": return "attack-moving"
		"attack": return "attacking"
		"harvest": return "harvesting"
		"react": return "fighting back"
	return "idle"


## "3 troopers, 1 tank" for a squad's living members.
static func make_up(sq) -> String:
	var counts := {}
	for m in sq.living():
		counts[kind_name(m)] = int(counts.get(kind_name(m), 0)) + 1
	var parts := PackedStringArray()
	for k in counts:
		parts.append("%d %s" % [counts[k], k])
	return ", ".join(parts)


## Log line when a unit joins a squad (new squad = "forms"). Rate limited per squad.
static func joined(sq, u, formed: bool) -> void:
	if not on(sq.team):
		return
	var now: float = G.time
	if not formed and now - float(_last_news.get(sq, -INF)) < NEWS_GAP:
		return
	_last_news[sq] = now
	var n: int = sq.living().size()
	var txt := "%s forms %s squad with a %s" % [_who(sq), sq.name, kind_name(u)] if formed \
			else "%s: %s joins %s squad (%d men)" % [_who(sq), kind_name(u), sq.name, n]
	last_line = txt
	G.hud.alert(txt, Color(0.75, 0.85, 1.0), u.position, "report")


## "Squad Bravo" or, for a mixed company, "Company Bravo".
static func squad_word(sq) -> String:
	return ("Company " if G.Company.kind_of(sq.living()) == "mixed" else "Squad ") + sq.name


## "Bravo company: 4 tanks, 5 infantry, officer Wren Varga" (mixed companies, #181).
static func company_line(sq) -> String:
	var c: Dictionary = G.Company.counts(sq.living())
	return "%s company: %d vehicle%s, %d infantry, officer %s" % [sq.name, c["veh"], "" if c["veh"] == 1 else "s", c["inf"], sq.officer]


## "3 of 5 here" for a gathering squad.
static func here_text(sq) -> String:
	var list: Array = sq.living()
	var here := 0
	for m in list:
		if m.position.distance_to(sq.gather_pos) <= 7.0:
			here += 1
	return "%d of %d here" % [here, list.size()]


## The officer calls the squad together (leader_goals.take) or reports it is ready (_launch).
static func gathering(sq, label: String) -> void:
	if on(sq.team):
		last_line = "%s is gathering %s squad for %s: %s" % [_who(sq), sq.name, label, here_text(sq)]
		G.hud.alert(last_line, Color(0.75, 0.85, 1.0), sq.gather_pos, "report")


static func gathered(sq) -> void:
	if on(sq.team):
		last_line = "%s: %s squad is gathered (%s), moving out" % [_who(sq), sq.name, here_text(sq)]
		G.hud.alert(last_line, Color(0.75, 0.85, 1.0), sq._centre(), "report")


## Roll call lines for one squad: header, then one line per member (men and vehicles) with its job.
static func roll_call(sq) -> PackedStringArray:
	var out := PackedStringArray()
	var list: Array = sq.living()
	var state: String = "gathering (%s)" % here_text(sq) if sq.gathering else (sq.last_decision if sq.last_decision != "" else "standing by")
	out.append("Squad %s, officer %s: %d members (%s) - %s" % [sq.name, sq.officer, list.size(), make_up(sq), state])
	for m in list:
		var tag := "  * " if m == sq.leader else "  - "
		out.append("%s%s: %s (HP %d%%)" % [tag, kind_name(m), job_words(m), int(100.0 * m.hp / m.max_hp)])
	return out


## Roll call for the squads of the selection, or one line per squad when nothing with a squad is selected.
static func roll_call_selection(selected: Array) -> PackedStringArray:
	var squads := []
	for e in selected:
		if is_instance_valid(e) and not e.is_building and e.squad != null and not squads.has(e.squad):
			squads.append(e.squad)
	var out := PackedStringArray()
	if squads.is_empty():
		for sq in G.squads[G.PLAYER]:
			if not sq.living().is_empty():
				out.append("Squad %s, officer %s: %d (%s)" % [sq.name, sq.officer, sq.living().size(), make_up(sq)])
		if out.is_empty():
			out.append("No squads yet: troopers and tanks form squads when they are built.")
		return out
	for sq in squads:
		out.append_array(roll_call(sq))
	return out


## One line for a mixed selection: which squads the units belong to.
static func squads_of(selected: Array) -> String:
	var names := PackedStringArray()
	var loose := 0
	for e in selected:
		if e.is_building:
			continue
		if e.squad == null:
			loose += 1
		elif not names.has(e.squad.name):
			names.append(e.squad.name)
	var s := ""
	if not names.is_empty():
		s = "Squads: " + ", ".join(names)
	if loose > 0:
		s += ("; " if s != "" else "") + "%d not in a squad" % loose
	return s
