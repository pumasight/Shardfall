# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=patrol. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## Job change #82, SHARDFALL_TEST=patrol: a trooper loops a 3-point route (visits 0,1,2,0,1,2,0), a contact
## on the route makes it fight and then resume the patrol, a stop order ends it, a harvester refuses patrol.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	G.rebuild_hash()
	G.issue(G.PLAYER, {"type": "patrol", "units": [t], "points": [Vector3(24.0, 0.0, 153.0), Vector3(40.0, 0.0, 153.0), Vector3(40.0, 0.0, 140.0)], "loop": true})
	var seq: Array = [t.patrol_i]
	var steps := 0
	while steps < 3000 and seq.size() < 7:
		t._physics_process(0.1)
		steps += 1
		if t.patrol_i != seq.back():
			seq.append(t.patrol_i)
	var loop_ok: bool = seq.slice(0, 7) == [0, 1, 2, 0, 1, 2, 0]
	# Contact mid-route: an enemy trooper shoots it; it fights, the enemy dies, the patrol resumes.
	var e = main.spawn_unit("trooper", G.ENEMY, t.position + Vector3(3.0, 0.0, 0.0))
	G.rebuild_hash()
	t._on_damaged(e)
	var reacted: bool = t.order == "react" or (t.order == "amove" and t.target == e)   # #167: an amove leg fights directly
	e.take_damage(9999.0, "", null)
	var resumed := false
	for i in 80:
		t._physics_process(0.1)
		if t.order == "amove" and not t.patrol.is_empty():
			resumed = true
			break
	# Job change #167: patrol legs are attack-moves. An idle enemy that never fires, 7 m off the route,
	# is engaged and killed by the patrol pair (no reaction needed), then the route goes on.
	for k in G.units.duplicate():
		if k.team == G.ENEMY:
			k.cmd_stop()
	var p1 = main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	var p2 = main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 154.5))
	var idle_e = main.spawn_unit("trooper", G.ENEMY, Vector3(32.0, 0.0, 160.0))
	idle_e.think_t = 1e9   # a sleeper: it never acquires a target, so it never shoots first
	G.rebuild_hash()
	G.issue(G.PLAYER, {"type": "patrol", "units": [p1, p2], "points": [Vector3(24.0, 0.0, 153.0), Vector3(44.0, 0.0, 153.0)], "loop": true})
	var never_shot := true
	var killed := false
	var back_on_route := false
	for i in 900:
		p1._physics_process(0.1)
		p2._physics_process(0.1)
		if is_instance_valid(idle_e):
			idle_e.think_t = 1e9
			idle_e.target = null
			idle_e.visible = true   # headless: the fog pass does not run
		if p1.order == "react" or p2.order == "react" or p1.hp < p1.max_hp or p2.hp < p2.max_hp:
			never_shot = false
		if not killed and (not is_instance_valid(idle_e) or not idle_e.alive):
			killed = true
		elif killed and p1.order == "amove" and not p1.patrol.is_empty() and p1.goal.distance_to(Vector3(44.0, 0.0, 153.0)) < 0.1:
			back_on_route = true
			break
	# A hurt patroller drops the patrol at the end of a leg.
	var hurt = main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 130.0))
	G.issue(G.PLAYER, {"type": "patrol", "units": [hurt], "points": [Vector3(20.0, 0.0, 130.0), Vector3(30.0, 0.0, 130.0)], "loop": true})
	hurt.hp = hurt.max_hp * 0.1
	for i in 200:
		hurt._physics_process(0.1)
		if hurt.patrol.is_empty():
			break
	var hurt_drops: bool = hurt.patrol.is_empty()
	var fights_ok: bool = never_shot and killed and back_on_route and hurt_drops
	print("PATROL_FIGHT never_shot=%s killed=%s back_on_route=%s hurt_drops=%s" % [never_shot, killed, back_on_route, hurt_drops])
	# A stop order ends the patrol.
	G.issue(G.PLAYER, {"type": "stop", "units": [t]})
	var stop_ok: bool = t.patrol.is_empty() and t.order == "idle"
	var h = main.spawn_unit("harvester", G.PLAYER, Vector3(18.0, 0.0, 170.0))
	var refuses: bool = not h.can_patrol()
	var ok: bool = loop_ok and reacted and resumed and stop_ok and refuses and fights_ok
	print("PATROL %s loop_seq=%s reacted=%s resumed=%s stop_ends=%s harvester_refuses=%s" % [
		"PASS" if ok else "FAIL", str(seq.slice(0, 7)), reacted, resumed, stop_ok, refuses])
	main.get_tree().quit()
