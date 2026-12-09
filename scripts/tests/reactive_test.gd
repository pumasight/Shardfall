# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=reactive. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=reactive (job change #71): a trooper on a plain move that is shot at by a visible enemy stops,
## fights it, and after the enemy dies resumes its move and the queued waypoint. A harvester keeps moving.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var goal := Vector3(52.0, 0.0, 153.0)
	var wp := Vector3(52.0, 0.0, 140.0)
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	var e = main.spawn_unit("trooper", G.ENEMY, Vector3(24.0, 0.0, 156.0))
	G.rebuild_hash()   # spawned units are only hashed on the next tick; team_sees needs them now
	t.cmd_move(goal)
	t.cmd_move(wp, true)
	t._on_damaged(e)
	var reacted: bool = t.order == "react" and t.target == e and t.react_resume != null
	var held := true
	for i in 10:   # 1 s of fighting with the attacker alive: must stay in the fight state
		t._physics_process(0.1)
		if t.order != "react":
			held = false
	e.take_damage(9999.0, "", null)   # the attacker dies
	var resumed := false
	for i in 80:   # up to 8 s: REACT_CALM is 3 s
		t._physics_process(0.1)
		if t.order == "move":
			resumed = true
			break
	var restored: bool = resumed and t.goal.distance_to(goal) < 0.1 and t.waypoints.size() == 1
	# A harvester shot at on a move keeps its move order.
	var h = main.spawn_unit("harvester", G.PLAYER, Vector3(18.0, 0.0, 170.0))
	var e2 = main.spawn_unit("trooper", G.ENEMY, Vector3(22.0, 0.0, 172.0))
	h.cmd_move(goal)
	h._on_damaged(e2)
	var harvester_ok: bool = h.order == "move"
	var ok: bool = reacted and held and restored and harvester_ok
	print("REACTIVE %s reacted=%s held=%s resumed=%s restored=%s harvester_keeps_moving=%s order=%s" % [
		"PASS" if ok else "FAIL", reacted, held, resumed, restored, harvester_ok, t.order])
	main.get_tree().quit()
