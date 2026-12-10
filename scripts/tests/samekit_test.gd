# Shardfall - GPL-3.0-or-later
extends "res://scripts/tests/test_base.gd"
## SHARDFALL_TEST=samekit (#205): the enemy never has a building or unit kind the player cannot build in that mission.
## Static part: every enemy start building/unit and timed plan entry of missions 1-9 is in the mission's "unlocks"
## (hq and bridges aside). Dynamic part: G.unlocked_for / can_build / can_train give both teams the same answer.
const LevelsS = preload("res://scripts/levels.gd")
const OK_ALWAYS := ["hq", "bridge"]


func tick(_delta: float) -> void:
	var problems: Array = []
	var saved: Dictionary = main.level
	for id in range(1, 10):
		var lv: Dictionary = LevelsS.get_level(id)
		var unl: Array = lv.get("unlocks", [])
		var seen: Array = []
		for b in lv["start"]["buildings"]:
			if int(b[1]) == 1:
				seen.append(b[0])
		for u in lv["start"]["units"]:
			if int(u[1]) == 1:
				seen.append(u[0])
		for e in lv.get("enemy_plan", []):
			seen.append(e[0])
		for k in seen:
			if not (k in unl) and not (k in OK_ALWAYS):
				problems.append("m%d enemy has %s, player cannot" % [id, k])
		main.level = lv
		for k in ["turret", "popup", "bunker", "mortar", "sensor", "scout", "spy", "tank", "rocket"]:
			var want: bool = k in unl
			if G.unlocked_for(0, k) != want or G.unlocked_for(1, k) != want:
				problems.append("m%d unlocked_for(%s) not equal for both teams" % [id, k])
		if id < 5 and (G.can_build(1, "turret") or G.can_build(1, "popup")):
			problems.append("m%d enemy can build a turret" % id)
		if id != 8 and G.can_build(1, "bunker"):
			problems.append("m%d enemy can build a bunker" % id)
	main.level = {}
	for k in ["turret", "popup", "bunker", "mortar", "sensor"]:   # Skirmish: one shared list (everything)
		if not G.unlocked_for(0, k) or not G.unlocked_for(1, k):
			problems.append("skirmish %s not shared" % k)
	main.level = saved
	var ok := problems.is_empty()
	print("SAMEKIT %s problems=%s" % ["PASS" if ok else "FAIL", str(problems)])
	main.end_test(0 if ok else 1)
