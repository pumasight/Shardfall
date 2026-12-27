# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hunterkiller. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## An enemy medic that stays put: in a squad he would walk home with it and draw the hunter into the enemy base.
func _medic(at: Vector3):
	var m = main.spawn_unit("medic", G.ENEMY, at)
	if m.squad != null:
		m.squad.remove(m)
	m.last_order_t = INF   # stragglers.gd leaves him alone
	return m


## SHARDFALL_TEST=hunterkiller (change #19): a player hunter plus a player sensor (for vision) 60 m from an enemy sensor,
## medic and harvester. (1) Priority: the first pick is the sensor, then the medic, then the harvester. (2) Live: the
## hunter kills the sensor and medic and then damages the harvester and survives. (3) A player move order is
## obeyed. (4) Below 40% HP it flees home. (5) The E key cycles the mission through all five values.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var c: Vector3 = bp + Vector3(24.0, 0.0, -10.0)
		# The hunter's route to the harvester passes the enemy bunkers; a single shell that lands or misses decides
		# whether it flees (a coin-flip test). This test is about the hunter's choices, so remove the enemy guns.
		for b in G.buildings.duplicate():
			if is_instance_valid(b) and b.team == G.ENEMY and b.stats.get("range", 0.0) > 0.0 and b.stats.get("weapon", "") != "":
				b.take_damage(99999.0, "shell", null)
		var h = main.spawn_unit("hunter", G.PLAYER, c)
		main.spawn_unit("sensor", G.PLAYER, c + Vector3(45.0, 0.0, 0.0))   # eyes: sees 34 m around itself
		var es = main.spawn_unit("sensor", G.ENEMY, c + Vector3(62.0, 0.0, 6.0))
		var em = _medic(c + Vector3(62.0, 0.0, -6.0))
		var eh = main.spawn_unit("harvester", G.ENEMY, c + Vector3(70.0, 0.0, 0.0))
		eh.cmd_stop()
		main._scn = {"h": h, "es": es, "em": em, "eh": eh, "t0": G.time, "phase": 0, "c": c}
		return
	var h = main._scn["h"]
	var es = main._scn["es"]
	var em = main._scn["em"]
	var eh = main._scn["eh"]
	if main._scn["phase"] == 0:
		if G.time - main._scn["t0"] < 2.0:
			return   # let the fog catch up so the player's sensor really shows the enemies
		var first = G.Hunters.pick_target(h)
		main._scn["first"] = first == es
		es.take_damage(9999.0, "rocket", h)
		var second = G.Hunters.pick_target(h)
		main._scn["second"] = second == em
		em.take_damage(9999.0, "rocket", h)
		var third = G.Hunters.pick_target(h)
		main._scn["third"] = third == eh
		# Bring the two back for the live run (the damage above only tested the pick order).
		main._scn["es"] = main.spawn_unit("sensor", G.ENEMY, main._scn["c"] + Vector3(62.0, 0.0, 6.0))
		main._scn["em"] = _medic(main._scn["c"] + Vector3(62.0, 0.0, -6.0))
		main._scn["phase"] = 1
		main._scn["t1"] = G.time
		return
	if main._scn["phase"] == 1:
		var done: bool = not is_instance_valid(main._scn["es"]) or not main._scn["es"].alive
		done = done and (not is_instance_valid(main._scn["em"]) or not main._scn["em"].alive) and (not is_instance_valid(eh) or eh.hp < eh.max_hp)
		if not done and G.time - main._scn["t1"] < 70.0:
			return
		main._scn["live"] = done and is_instance_valid(h) and h.alive
		if not main._scn["live"]:
			print("HUNTERKILLER FAIL live: sensor %s medic %s harvester hurt %s hunter alive %s" % [is_instance_valid(main._scn["es"]) and main._scn["es"].alive, is_instance_valid(main._scn["em"]) and main._scn["em"].alive, not is_instance_valid(eh) or eh.hp < eh.max_hp, is_instance_valid(h) and h.alive])
			main.end_test()
			return
		# (3) a player move order wins over hunting
		var here: Vector3 = h.position
		h.cmd_move(here + Vector3(0.0, 0.0, -14.0))
		main._scn["phase"] = 2
		main._scn["t2"] = G.time
		main._scn["move_from"] = here
		return
	if main._scn["phase"] == 2:
		if G.time - main._scn["t2"] < 1.0:
			return
		main._scn["obeyed"] = h.order == "move" or h.position.distance_to(main._scn["move_from"]) > 3.0
		h.hp = h.max_hp * 0.2
		h.order = "idle"
		h.hurt_t = 0.0
		main._scn["phase"] = 3
		main._scn["t3"] = G.time
		return
	if main._scn["phase"] == 3:
		if G.time - main._scn["t3"] < 1.0:
			return
		main._scn["flee"] = h.hk_fleeing and h.retreating
		var seq: Array = []
		for i in 5:
			seq.append(G.Hunters.cycle_mission([h]))
		main._scn["cycle"] = seq == ["sensor", "artillery", "harvester", "medic", "auto"]
		print("HUNTERKILLER %s priority=%s/%s/%s live=%s move_obeyed=%s flees=%s mission_cycle=%s" % [
			"PASS" if (main._scn["first"] and main._scn["second"] and main._scn["third"] and main._scn["live"] and main._scn["obeyed"] and main._scn["flee"] and main._scn["cycle"]) else "FAIL",
			main._scn["first"], main._scn["second"], main._scn["third"], main._scn["live"], main._scn["obeyed"], main._scn["flee"], main._scn["cycle"]])
		main.end_test()
