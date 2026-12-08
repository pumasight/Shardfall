# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=drill1NN with SHARDFALL_LEVEL=1NN (#182): one tactics drill loads, shows its first "Next:" line,
## spawns its waves, and both its win and its lose condition can fire. tools/check.sh runs it once per drill.
extends RefCounted
const Drills = preload("res://scripts/drills.gd")


static func _kill(list: Array) -> void:
	for u in list:
		u.alive = false


static func run(main) -> void:
	var p: Array = []
	var lv: Dictionary = main.level
	var id := int(lv.get("id", 0))
	if id < 101 or not Drills.is_drill(id):
		p.append("level %d is not a drill" % id)
		_done(main, id, p)
		return
	for k in ["name", "lesson", "card", "win", "lose", "start", "hints", "par_minutes", "steps", "tip_win", "tip_lose"]:
		if not lv.has(k):
			p.append("missing " + k)
	if lv.get("hints", []).size() != 3:
		p.append("needs 3 hints")
	var want: int = lv.start.units.size()
	var mine := G.units.filter(func(u): return u.alive).size()
	if mine != want:
		p.append("units %d of %d spawned" % [mine, want])
	var bwant: int = lv.start.buildings.size()
	var bnow := G.buildings.filter(func(b): return b.alive and b.kind != "bridge").size()   # the river bridge is a building too
	if bnow != bwant:
		p.append("buildings %d of %d spawned" % [bnow, bwant])
	if lv.get("map", "") == "river" and G.water.is_empty():
		p.append("river drill but no river")
	var hills := 0
	for c in G.terrain_level:
		if int(G.terrain_level[c]) >= 1:
			hills += 1
	print("drill info: id=%d high-ground cells=%d" % [id, hills])
	var d: Dictionary = preload("res://scripts/objective.gd").describe(lv, G)
	if not str(d["next"]).begins_with("Next:"):
		p.append("first line is '%s'" % str(d["next"]))
	if str(d["goal"]) == "Complete the mission" or str(d["lose"]) == "Do not lose everything":
		p.append("no objective text")
	var win: Dictionary = lv.win
	var lose: Dictionary = lv.lose
	if main._level_cond(win):
		p.append("won at start")
	if main._level_cond(lose):
		p.append("lost at start")
	# scripted waves arrive and head somewhere
	if lv.has("waves"):
		var before := Drills.enemy_armed()
		G.time = float(lv["waves"][0]["t"]) + 0.1
		Drills.tick(0.1)
		if Drills.enemy_armed() <= before:
			p.append("wave 1 did not spawn")
		if Drills.spawned.size() != 1:
			p.append("spawned %d" % Drills.spawned.size())
	# win condition fires
	match win["type"]:
		"waves_cleared":
			for i in lv["waves"].size():
				Drills.spawned[i] = true
			_kill(G.units.filter(func(u): return u.team == 1))
		"hold_high":
			Drills.hold_t = Drills.HOLD_SECS
			for i in lv["waves"].size():
				Drills.spawned[i] = true
			_kill(G.units.filter(func(u): return u.team == 1))
		"enemy_army_dead":
			_kill(G.units.filter(func(u): return u.team == 1))
		"destroy_enemy_buildings":
			for b in G.buildings:
				if b.team == 1:
					b.alive = false
		"convoy", "company_home":
			var dest := Vector3(float(win["to"][0]), 0.0, float(win["to"][1]))
			var list: Array = Drills.alive_tagged("company") if win["type"] == "company_home" else G.units.filter(func(u): return u.team == 0 and u.alive and u.kind == win["kind"])
			for u in list:
				u.position = dest
	if not main._level_cond(win):
		p.append("win did not fire (%s)" % win["type"])
	# lose condition fires
	match lose["type"]:
		"hq_lost":
			for b in G.buildings:
				if b.team == 0 and b.kind == "hq":
					b.alive = false
		"no_army":
			_kill(G.units.filter(func(u): return u.team == 0 and u.weapon != ""))
		"unit_count_below", "convoy_lost":
			_kill(G.units.filter(func(u): return u.team == 0 and u.kind == lose["kind"]))
		"company_dead":
			_kill(Drills.alive_tagged(str(lose["tag"])))
		"no_buildings_left":
			for b in G.buildings:
				if b.team == 0:
					b.alive = false
	if not main._level_cond(lose):
		p.append("lose did not fire (%s)" % lose["type"])
	if Drills.advice(true, lv, 100.0).is_empty() or Drills.advice(false, lv, 100.0).is_empty():
		p.append("no advice")
	_done(main, id, p)


static func _done(main, id: int, p: Array) -> void:
	print("DRILL %d %s %s" % [id, "PASS" if p.is_empty() else "FAIL", str(p)])
	main.get_tree().quit()
