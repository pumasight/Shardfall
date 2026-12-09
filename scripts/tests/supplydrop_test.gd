# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=supplydrop. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var E = G.Events
	var SD = G.Events.SupplyDrop
	var ok := {}
	E.force_k = 0.0
	E.reset(5)
	G.time = 0.0
	for i in 600:
		G.time += 1.0
		SD.tick(1.0, 0.0)
	ok["off_no_crate"] = SD.crate == null and SD.drops == 0
	E.force_k = 1.0
	E.reset(5)
	G.time = 0.0
	var early := false
	for i in 239:
		G.time += 1.0
		SD.tick(1.0, 1.0)
		if SD.crate != null:
			early = true
	ok["quiet_first_4_min"] = not early
	G.time += 2.0
	SD.tick(1.0, 1.0)
	ok["drop_lands"] = SD.crate != null and SD.drops == 1
	var before := 0
	for i in 100:
		G.time += 1.0
		SD.tick(1.0, 1.0)
	ok["one_at_a_time"] = SD.drops == 1
	if SD.crate != null:
		var p: Vector3 = SD.crate.position
		var u = main.spawn_unit("trooper", G.PLAYER, p)
		before = G.money[G.PLAYER]
		G.time += 1.0
		SD.tick(1.0, 1.0)
		ok["pickup_credits"] = G.money[G.PLAYER] == before + SD.AMOUNT
		ok["crate_gone"] = SD.crate == null and SD.collected[G.PLAYER] == 1
		G.units.erase(u)
		u.queue_free()
	# Enemy side picks up the same way (fair: nobody owns the crate).
	E.reset(6)
	G.time = 241.0
	SD.tick(1.0, 1.0)
	if SD.crate != null:
		var p2: Vector3 = SD.crate.position
		var e = main.spawn_unit("trooper", 1 - G.PLAYER, p2)
		var eb: int = G.money[1 - G.PLAYER]
		G.time += 1.0
		SD.tick(1.0, 1.0)
		ok["enemy_pickup"] = G.money[1 - G.PLAYER] == eb + SD.AMOUNT and SD.collected[1 - G.PLAYER] == 1
		G.units.erase(e)
		e.queue_free()
	# Unclaimed crate expires after LIFETIME.
	E.reset(8)
	G.time = 241.0
	SD.tick(1.0, 1.0)
	var had: bool = SD.crate != null
	for i in int(SD.LIFETIME) + 2:
		G.time += 1.0
		SD.tick(1.0, 1.0)
	ok["expires_unclaimed"] = had and SD.crate == null
	E.force_k = -1.0
	E.reset()
	G.time = 0.0
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("SUPPLYDROP %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
