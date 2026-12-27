# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officergrades: a grade is suggested for the job given, losses against long odds do not count, kills do
# not raise it, no enemies = no grade, and the player's choice is what is saved (docs/design/OFFICER-GRADES.md).
extends "res://scripts/tests/test_base.gd"

const O = preload("res://scripts/officer_grades.gd")
var hq


func _squad(at: Vector3, n := 6):
	var sq = G._new_squad(G.PLAYER)
	for i in n:
		var u = main.spawn_unit("trooper", G.PLAYER, at + Vector3(i, 0.0, 0.0))
		if u.squad != null:
			u.squad.remove(u)
		sq.add(u)
	return sq


func _foes(at: Vector3, n: int) -> Array:
	var out: Array = []
	for i in n:
		var f = main.spawn_unit("trooper", G.ENEMY, at + Vector3(i, 0.0, 4.0))
		f.visible = true
		out.append(f)
	return out


func _kill(list: Array, n: int) -> void:
	for i in n:
		list[i].alive = false


func _secs(n: int) -> void:
	for i in n:
		G.rebuild_hash()
		O.second()


## One officer, one job: enemies come for 30 s, `die` of his 6 men fall, then it is quiet.
func _story(job: String, foes: int, die: int, extra := Callable()) -> Dictionary:
	for t in 2:
		for u in G.units_of(t):
			if u.weapon != "":
				u.alive = false
	G.squads[G.PLAYER] = []
	O.reset()
	O._bld = G.stats["bldgs_lost"][G.PLAYER]
	var at: Vector3 = hq.position + Vector3(12.0, 0.0, 12.0)
	var sq = _squad(at)
	if job == "base":
		sq.role = "defense"
	sq.holding = true
	sq.hold_pos = at
	_secs(2)
	var f: Array = _foes(at, foes)
	_secs(15)
	_kill(sq.living(), die)
	if extra.is_valid():
		extra.call(sq)
	_secs(15)
	_kill(f, foes)
	_secs(10)
	var r: Array = O.rows()
	return r[0] if r.size() == 1 else {"suggest": "rows %d" % r.size(), "facts": ""}


func tick(_delta: float) -> void:
	hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var res := {}
	var a := _story("post", 3, 1)
	res["held_well"] = a["suggest"] == "A" and a["facts"].contains("Won 1 of 1") and a["facts"].contains("Lost 1 of 6")
	res["costly"] = _story("post", 3, 3)["suggest"] == "B"
	res["beaten"] = _story("post", 3, 5)["suggest"] == "D"
	var odds := _story("post", 14, 3)
	res["long_odds"] = odds["suggest"] == "A" and odds["facts"].contains("outnumbered")
	res["wiped"] = _story("post", 3, 6)["suggest"] == "D"
	var quiet := _story("post", 0, 0)
	res["no_enemy"] = quiet["suggest"] == "" and quiet["facts"].contains("Hardly saw")
	var guard := _story("base", 3, 0)
	res["guard"] = guard["suggest"] == "A" and guard["facts"].contains("Nothing got through")
	res["let_through"] = _story("base", 3, 0, func(_q): G.stats["bldgs_lost"][G.PLAYER] += 2)["suggest"] == "C" \
		or O.rows()[0]["facts"].contains("2 buildings lost")
	res["kills"] = _story("post", 3, 5, func(q): q.rec["kills"] = 40)["suggest"] == "D"

	# the page: the suggestion is chosen, the player's change is what is saved
	O.missions_file = "user://officer-grades-test.json"
	if FileAccess.file_exists(O.missions_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(O.missions_file))
	_story("post", 3, 1)
	var list: Array = O.rows() + [quiet]
	var page: Control = O.build({"grades": list, "level_id": 7, "win": true})
	main.hud.add_child(page)
	var buttons: Array = page.find_children("*", "Button", true, false)
	res["suggested"] = buttons.filter(func(b): return b.button_pressed).map(func(b): return b.text.strip_edges()) == ["A (suggested)"]
	buttons.filter(func(b): return b.text.strip_edges() == "D")[0].pressed.emit()
	var got: Array = JSON.parse_string(FileAccess.get_file_as_string(O.missions_file))
	res["yours"] = got.size() == 1 and got[0]["officers"][0]["grade"] == "D" and got[0]["officers"][0]["suggest"] == "A" and got[0]["how"] == "changed"
	res["unfair_note"] = page.find_children("*", "Label", true, false).any(func(l): return l.text.contains("unfair"))
	buttons.filter(func(b): return b.text == "Accept all")[0].pressed.emit()
	got = JSON.parse_string(FileAccess.get_file_as_string(O.missions_file))
	res["accept"] = got.size() == 1 and got[0]["officers"][0]["grade"] == "A" and got[0]["how"] == "accepted all"
	O.missions_file = ""
	page.queue_free()
	var ok: bool = res.values().all(func(v): return v)
	print("officergrades: %s" % res)
	print("officergrades: example: %s | %s | %s" % [a["facts"], odds["facts"], guard["facts"]])
	print("officergrades: PASS" if ok else "officergrades: FAIL")
	main.end_test()
