# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=ied. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Change #43 SHARDFALL_TEST=ied: an enemy walks onto a player IED (it triggers and hurts it); a friend walks onto
## another (friend and foe both set it off); an enemy sensor parked next to a third reveals it to the enemy.
## The IED starts hidden from the enemy.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var c1: Vector3 = bp + Vector3(30.0, 0.0, -10.0)
		var c2: Vector3 = bp + Vector3(30.0, 0.0, 15.0)
		var c3: Vector3 = bp + Vector3(-20.0, 0.0, 20.0)
		var i1 = main._ied_at(c1)
		var i2 = main._ied_at(c2)
		var i3 = main._ied_at(c3)
		var hidden0: bool = i1 != null and not i1.visible_to(G.ENEMY)
		var e = main.spawn_unit("trooper", G.ENEMY, c1 + Vector3(3.0, 0.0, 0.0))
		e._begin(c1, false)
		var f = main.spawn_unit("trooper", G.PLAYER, c3 + Vector3(6.0, 0.0, 0.0))
		f._begin(c3, false)
		var s = main.spawn_unit("sensor", G.ENEMY, c2 + Vector3(5.0, 0.0, 0.0))
		main._scn = {"i1": i1, "i2": i2, "i3": i3, "e": e, "f": f, "s": s, "hidden0": hidden0, "t0": G.time, "revealed": false}
		print("IED start hidden_from_enemy=%s" % hidden0)
		return
	var i1 = main._scn["i1"]
	var i2 = main._scn["i2"]
	var i3 = main._scn["i3"]
	var e = main._scn["e"]
	var f = main._scn["f"]
	if not main._scn["revealed"] and is_instance_valid(i2) and i2.visible_to(G.ENEMY):
		main._scn["revealed"] = true
	if G.time - main._scn["t0"] < 12.0:
		return
	var e_hit: bool = not is_instance_valid(e) or not e.alive or e.hp < e.max_hp
	var f_hit: bool = not is_instance_valid(f) or not f.alive or f.hp < f.max_hp
	var t1: bool = i1 != null and i1.triggered
	var t3: bool = i3 != null and i3.triggered
	var ok: bool = main._scn["hidden0"] and t1 and e_hit and t3 and f_hit and main._scn["revealed"]
	print("IED %s hidden0=%s enemy_triggered=%s enemy_hit=%s friend_triggered=%s friend_hit=%s sensor_revealed=%s" % ["PASS" if ok else "FAIL", main._scn["hidden0"], t1, e_hit, t3, f_hit, main._scn["revealed"]])
	main.get_tree().quit()
