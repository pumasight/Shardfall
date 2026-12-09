# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=cover. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=cover: a rocket trooper is shot from 14 m by an enemy (the enemy has no gun, so it only
## marks the rocket as hit). A player tank stands 3 m to the side. PASS if the rocket moves behind the tank
## (the tank sits on the line from the enemy to the rocket) within 4 s.
func tick(_delta: float) -> void:
	if main._cov.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var rk = main.spawn_unit("rocket", G.PLAYER, bp + Vector3(30.0, 0.0, 0.0))
		var tk = main.spawn_unit("tank", G.PLAYER, bp + Vector3(30.0, 0.0, 3.0))
		var e = main.spawn_unit("tank", G.ENEMY, bp + Vector3(44.0, 0.0, 0.0))
		# spawn_unit jitters and snaps positions; the tank must sit off the rocket-enemy line and closer to the enemy.
		rk.position = bp + Vector3(30.0, 0.0, 0.0)
		tk.position = bp + Vector3(36.0, 0.0, 3.0)
		e.position = bp + Vector3(44.0, 0.0, 0.0)
		e.weapon = ""
		e.cmd_stop()
		tk.cmd_stop()   # the shield must stay put; an idle tank would chase the enemy out of the line
		rk.take_damage(0.001, "", e)
		main._cov = {"rk": rk, "tk": tk, "e": e, "t0": main.test_t}
		print("COVER start rocket=(%.1f,%.1f) tank=(%.1f,%.1f) enemy=(%.1f,%.1f)" % [rk.position.x, rk.position.z, tk.position.x, tk.position.z, e.position.x, e.position.z])
		return
	var rk = main._cov["rk"]
	var tk = main._cov["tk"]
	var e = main._cov["e"]
	if not is_instance_valid(rk) or not rk.alive or not is_instance_valid(tk) or not tk.alive or not is_instance_valid(e) or not e.alive:
		print("COVER FAIL unit died")
		main.get_tree().quit()
		return
	if main.test_t - main._cov["t0"] < 4.0:
		return
	var seg: Vector2 = rk._seg_dist(e.position, rk.position, tk.position)
	var shielded: bool = seg.x < tk.radius + 0.5 and seg.y > 0.02 and seg.y < 0.98 \
		and tk.position.distance_to(e.position) < rk.position.distance_to(e.position)
	var moved: bool = rk.cover_moves > 0
	var ok: bool = moved and shielded
	print("COVER %s moved=%s shielded=%s | rocket=(%.1f,%.1f) order=%s moves=%d | tank=(%.1f,%.1f) line_dist=%.2f" % ["PASS" if ok else "FAIL", moved, shielded, rk.position.x, rk.position.z, rk.order, rk.cover_moves, tk.position.x, tk.position.z, seg.x])
	main.get_tree().quit()
