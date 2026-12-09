# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=trucerules. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=trucerules (Job change #65): during a truce attacks are refused, a combat move into the enemy
## half breaks it, moves on our own side and non-combat moves (harvester) are allowed, and the AI check blocks
## combat orders into our half.
func tick(_delta: float) -> void:
	G.Truce.force = true
	G.Truce.reset(1)
	G.Truce.next_start = INF
	var own = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var far = G.nearest_building(G.ENEMY, "hq", Vector3.ZERO)
	var geo_ok: bool = own != null and far != null and not G.Truce.in_no_go(G.PLAYER, own.position) and G.Truce.in_no_go(G.PLAYER, far.position)
	var home: Vector3 = (own.position if own != null else Vector3(18.0, 0.0, 153.0)) + Vector3(30.0, 0.0, -10.0)
	var mid: Vector3 = (own.position + far.position) * 0.5 if geo_ok else home
	var dir: Vector3 = (far.position - own.position).normalized() if geo_ok else Vector3.RIGHT
	var cross: Vector3 = mid + dir * 10.0   # past the mid-line, clear of the enemy HQ
	var tank = main.spawn_unit("tank", G.PLAYER, home)
	var hv = main.spawn_unit("harvester", G.PLAYER, home + Vector3(0.0, 0.0, 6.0))
	var foe = main.spawn_unit("trooper", G.ENEMY, home + Vector3(8.0, 0.0, 0.0))
	G.Truce.start(120.0)
	G.issue(G.PLAYER, {"type": "attack", "units": [tank], "target": foe})
	var attack_refused: bool = G.Truce.active and tank.order != "attack"
	G.issue(G.PLAYER, {"type": "move", "units": [tank], "pos": home + Vector3(0.0, 0.0, -6.0)})
	var own_side_ok: bool = G.Truce.active and tank.order == "move"
	G.issue(G.PLAYER, {"type": "move", "units": [hv], "pos": cross})
	var harvester_ok: bool = G.Truce.active
	var ai_refuses: bool = not G.Truce.ai_allows(G.ENEMY, {"type": "amove", "units": [foe], "pos": home}) \
		and G.Truce.ai_allows(G.ENEMY, {"type": "amove", "units": [foe], "pos": far.position + Vector3(-6.0, 0.0, 0.0)})
	G.issue(G.PLAYER, {"type": "move", "units": [tank], "pos": cross})
	var crossing_breaks: bool = not G.Truce.active and G.Truce.breaker == G.PLAYER
	var ok: bool = geo_ok and attack_refused and own_side_ok and harvester_ok and ai_refuses and crossing_breaks
	print("TRUCERULES %s geo=%s attack_refused=%s own_side_move=%s harvester_cross_ok=%s ai_refuses_cross=%s cross_breaks=%s" % [
		"PASS" if ok else "FAIL", geo_ok, attack_refused, own_side_ok, harvester_ok, ai_refuses, crossing_breaks])
	G.Truce.force = false
	main.get_tree().quit()
