# Shardfall - GPL-3.0-or-later
extends RefCounted
## Officer grades, the trial (docs/design/OFFICER-GRADES.md): watches the player's officers during a mission, suggests a
## grade A-D for the job each was given, and lets the player decide on the results page. NO effects: it only reads the
## game, and writes officer-grades.json. Not in saves: after loading a game he is judged from there on.

const FOE_RANGE := 25.0        # m: enemies this close to the squad are "about"
const QUIET := 8.0             # s without any: the fight is over
const THIN := 20.0             # s with enemies about, below which there is no grade
const ODDS := 2.0              # this many times his men: losses do not count
const FEW_LOST := 0.34         # share of his men he may lose and still have "brought them home"
const LETTERS := ["D", "C", "B", "A"]
const JOBS := {"base": "Guarded the base", "harvester": "Guarded a harvester", "post": "Held a post", "attack": "Led an attack"}

static var _log := {}          # squad -> see _new()
static var _bld := 0
static var missions_file := ""   # tests set it


static func reset() -> void:
	_log = {}
	_bld = 0


static func on() -> bool:
	return G.Features.on("officer_grades")


static func _new(sq) -> Dictionary:
	return {"jobs": {}, "men": 0, "served": 0, "fight": {}, "answered": 0, "called": false, "officer": sq.officer, "harv": null}


static func _new_job() -> Dictionary:
	return {"secs": 0.0, "foe": 0.0, "own": 0.0, "lost": 0, "excused": 0, "won": 0, "beaten": 0, "gone": 0}


static func tick(delta: float) -> void:
	if fposmod(G.time, 1.0) < delta and on():
		second()


static func job_of(sq) -> String:
	if sq.role == "escort":
		return "harvester"
	if sq.role == "defense" or sq.defend_b != null:
		return "base"
	if sq.holding or sq.role == "highground":
		return "post"
	return "attack" if sq.living().any(func(m): return m.order in ["amove", "attack"]) else ""


static func second() -> void:
	var gone: int = G.stats["bldgs_lost"][G.PLAYER] - _bld
	_bld += gone
	for sq in G.squads_for(G.PLAYER):
		var s: Dictionary = _log.get_or_add(sq, _new(sq))
		_watch(sq, s, gone)


static func _watch(sq, s: Dictionary, buildings_gone: int) -> void:
	var men: int = sq.living().size()
	var lead = G.staff[G.PLAYER].lead if G.staff[G.PLAYER] != null else null
	var called: bool = lead != null and lead.called.has(sq)
	if called and not s["called"]:
		s["answered"] += 1
	s["called"] = called
	var c: Vector3 = sq._centre() if men > 0 else s.get("at", Vector3.ZERO)
	s["at"] = c
	var foes: int = G.units_near(c, FOE_RANGE).filter(func(u): return u.team == G.ENEMY and u.alive and u.visible and u.weapon != "").size()
	var job := "base" if called else job_of(sq)
	if job == "" or (men == 0 and s["men"] > 0):
		job = s.get("last", job)   # wiped out, or between two orders: it belongs to what he was doing
	if job == "":
		s["men"] = men
		return
	s["last"] = job
	var j: Dictionary = s["jobs"].get_or_add(job, _new_job())
	j["secs"] += 1.0
	if foes > 0:
		j["foe"] += 1.0
	if not sq.yours and (called or sq.auto_job != ""):
		j["own"] += 1.0
	if men > s["men"]:
		s["served"] += men - int(s["men"])
	elif men < s["men"]:
		var out: bool = foes >= ODDS * maxi(1, s["men"])
		j["excused" if out else "lost"] += int(s["men"]) - men
	s["men"] = men
	if job == "base" and foes > 0:
		j["gone"] += buildings_gone
	if job == "harvester":
		if s["harv"] != null and (not is_instance_valid(s["harv"]) or not s["harv"].alive):
			j["gone"] += 1
			s["harv"] = null
		if sq.role_target != null and is_instance_valid(sq.role_target) and sq.role_target.alive:
			s["harv"] = sq.role_target
	_fight(s, j, men, foes)


## A fight is won when the enemies are gone and at least half of the men who started it still stand.
static func _fight(s: Dictionary, j: Dictionary, men: int, foes: int) -> void:
	var f: Dictionary = s["fight"]
	if foes > 0 and men > 0:
		if f.is_empty():
			s["fight"] = {"men": men, "quiet": 0.0}
		else:
			f["quiet"] = 0.0
	elif not f.is_empty():
		f["quiet"] += 1.0
		if men == 0 or f["quiet"] >= QUIET:
			j["won" if men * 2 >= f["men"] and men > 0 else "beaten"] += 1
			s["fight"] = {}


## One row per officer: {"officer", "squad", "facts", "suggest": "A".."D" or "", "grade"}.
static func rows() -> Array:
	var out: Array = []
	for sq in _log:
		var s: Dictionary = _log[sq]
		if s["served"] == 0:
			continue
		var job := ""
		for k in s["jobs"]:   # the job he spent longest on while enemies were about
			if job == "" or s["jobs"][k]["foe"] > s["jobs"][job]["foe"]:
				job = k
		if job == "":
			continue
		var j: Dictionary = s["jobs"][job]
		var g := _suggest(job, j, s)
		out.append({"officer": s["officer"] if s["officer"] != "" else sq.name, "squad": sq.name, "facts": _facts(job, j, s), "suggest": g, "grade": g})
	return out


static func _suggest(job: String, j: Dictionary, s: Dictionary) -> String:
	if j["foe"] < THIN:
		return ""
	var done := 0   # 2 = did the job, 1 = in part, 0 = failed
	if job in ["base", "harvester"]:
		done = 2 if j["gone"] == 0 else (1 if j["won"] > 0 else 0)
	else:
		done = 2 if j["beaten"] == 0 else (1 if j["won"] > 0 else 0)
	if s["men"] == 0 and j["excused"] == 0:
		done = mini(done, 1)   # nobody came back, and he was not outnumbered
	return LETTERS[done + (1 if float(j["lost"]) / maxi(1, s["served"]) <= FEW_LOST else 0)]


static func _facts(job: String, j: Dictionary, s: Dictionary) -> String:
	var t: String = JOBS[job] + (" (his own choice). " if j["own"] * 2.0 > j["secs"] else ". ")
	if j["foe"] < THIN:
		return t + "Hardly saw the enemy."
	match job:
		"base": t += "Nothing got through. " if j["gone"] == 0 else "%d building%s lost. " % [j["gone"], "" if j["gone"] == 1 else "s"]
		"harvester": t += "It is safe. " if j["gone"] == 0 else "The harvester was lost. "
		_: t += "Won %d of %d fights. " % [j["won"], j["won"] + j["beaten"]] if j["won"] + j["beaten"] > 0 else "Still fighting at the end. "
	var all: int = j["lost"] + j["excused"]
	t += "Lost %d of %d men" % [all, s["served"]] if all > 0 else "Brought everyone back"
	t += ", outnumbered: %s not counted. " % ("that is" if j["excused"] == all else "%d" % j["excused"]) if j["excused"] > 0 else ". "
	if s["answered"] > 0 and job != "base":
		t += "Came to help the base."
	return t.strip_edges()


# ---- the player decides

static func save(list: Array, info: Dictionary, how: String) -> void:
	var path: String = missions_file if missions_file != "" else G.Features.dir + "officer-grades.json"
	var all: Array = []
	if FileAccess.file_exists(path):
		var got = JSON.parse_string(FileAccess.get_file_as_string(path))
		if got is Array:
			all = got
	if not all.is_empty() and all[-1].get("id", "") == info["id"]:
		all.pop_back()   # the same mission: the player changed his mind
	all.append(info.merged({"how": how, "officers": list}))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "  "))


## The section on the results page. Officers without a grade share one line.
static func build(d: Dictionary) -> Control:
	var list: Array = d["grades"]
	var info := {"id": Time.get_datetime_string_from_system(), "level": d["level_id"], "won": d["win"]}
	var box := VBoxContainer.new()
	var head := Label.new()
	head.text = "Your officers: the staff suggests, you decide (trial, no effect yet)"
	box.add_child(head)
	var rest: Array = []
	var said := Label.new()
	var redo: Array = []
	for r in list:
		if r["suggest"] == "":
			rest.append(r["officer"])
			continue
		var t := Label.new()
		t.text = "%s, %s: %s" % [r["officer"], r["squad"], r["facts"]]
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_theme_font_size_override("font_size", 13)
		box.add_child(t)
		var row := HBoxContainer.new()
		var group := ButtonGroup.new()
		var note := Label.new()
		for g in ["A", "B", "C", "D"]:
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.text = " %s%s " % [g, " (suggested)" if g == r["suggest"] else ""]
			b.button_pressed = g == r["suggest"]
			b.tooltip_text = "Give %s this grade." % r["officer"]
			b.pressed.connect(func():
				r["grade"] = g
				note.text = "He would find this unfair." if LETTERS.find(r["suggest"]) - LETTERS.find(g) >= 2 else ("The others would notice." if LETTERS.find(g) - LETTERS.find(r["suggest"]) >= 2 else "")
				save(list, info, "changed")
				said.text = "Saved.")
			row.add_child(b)
			if g == r["suggest"]:
				redo.append(func(): b.button_pressed = true; r["grade"] = g; note.text = "")
		row.add_child(note)
		box.add_child(row)
	if not rest.is_empty():
		var q := Label.new()
		q.text = "Nothing to report: %s" % ", ".join(rest)
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.add_theme_font_size_override("font_size", 12)
		box.add_child(q)
	if not redo.is_empty():
		var bar := HBoxContainer.new()
		var all := Button.new()
		all.text = "Accept all"
		all.tooltip_text = "Take the staff's suggestion for every officer."
		all.pressed.connect(func():
			for f in redo:
				f.call()
			save(list, info, "accepted all")
			said.text = "Saved.")
		bar.add_child(all)
		bar.add_child(said)
		box.add_child(bar)
	save(list, info, "not looked at")
	return box
