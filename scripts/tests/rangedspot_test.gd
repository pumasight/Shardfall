# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=rangedspot. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Change #27 SHARDFALL_TEST=medic: a wounded trooper beside a medic recovers; a wounded tank does not; two medics heal no
## faster than the cap allows; a medic that is hit does not heal; a medic walks to a wounded trooper 15 m away.
## Job change #119 step 1: a hit from an unseen shooter makes an approximate marker for the victim's team only,
## a seen shooter makes none, the marker refreshes instead of stacking, expires after TTL, and the switch turns it off.
func tick(_delta: float) -> void:
	var c := Vector3(18.0, 0.0, 120.0)
	for u in G.units.duplicate():   # clear the field so no start unit sees the mortar
		u.queue_free()
		G.units.erase(u)
	var tr = main.spawn_unit("trooper", G.PLAYER, c)
	var mo = main.spawn_unit("mortar", G.ENEMY, c + Vector3(40.0, 0.0, 0.0))
	var seen = main.spawn_unit("trooper", G.ENEMY, c + Vector3(5.0, 0.0, 0.0))
	G.rebuild_hash()
	G.incoming.clear()
	tr.take_damage(5.0, "mortar", mo)
	var made: bool = G.Incoming.for_team(G.PLAYER).size() == 1 and G.Incoming.for_team(G.ENEMY).is_empty()
	var near: bool = made and Vector2(G.incoming[0]["pos"].x - mo.position.x, G.incoming[0]["pos"].z - mo.position.z).length() <= G.Incoming.JITTER + 0.01
	var inexact: bool = made and G.incoming[0]["pos"] != Vector3(mo.position.x, 0.0, mo.position.z)
	tr.take_damage(5.0, "mortar", mo)
	var no_stack: bool = G.incoming.size() == 1
	G.incoming.clear()
	tr.take_damage(5.0, "rifle", seen)   # a seen shooter: no marker
	var seen_none: bool = G.incoming.is_empty()
	tr.take_damage(5.0, "mortar", mo)
	G.time += G.Incoming.TTL + 1.0
	G.Incoming.tick()
	var expired: bool = G.incoming.is_empty()
	var ok: bool = made and near and inexact and no_stack and seen_none and expired
	print("RANGEDSPOT %s made=%s near=%s inexact=%s no_stack=%s seen_none=%s expired=%s" % [
		"PASS" if ok else "FAIL", made, near, inexact, no_stack, seen_none, expired])
	main.get_tree().quit()
