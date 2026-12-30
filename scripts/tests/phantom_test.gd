# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=phantom. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=phantom (Job change #81 step 6): night false alarms. No phantom in daylight; at night some come;
## a frozen unit stops for its stop time, keeps its order and then resumes; no damage; same seed, same sequence;
## the feature switch off gives none; units in a fight are never picked.
func tick(_delta: float) -> void:
	var P = G.Phantom
	var D = G.Daynight
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 170.0))
	main.spawn_unit("trooper", G.ENEMY, Vector3(60.0, 0.0, 170.0))
	G.rebuild_hash()
	G.Weather.state = G.Weather.CLEAR
	G.time = D.CYCLE * 0.2
	P.reset(9)
	var day_hits := 0
	for i in 300:
		if P.roll_now() != null:
			day_hits += 1
	G.time = D.CYCLE * 0.75
	# Night is off by default (Tim 2026-12-30): then nothing is heard, whatever the clock says.
	var no_night_hits := 0
	for v in main._phantom_seq(P, 9, 300):
		if v >= 0:
			no_night_hits += 1
	G.Features.FORCED_ON = G.Features.FORCED_ON + PackedStringArray(["daynight"])
	var seq1 := main._phantom_seq(P, 9, 300)
	var night_hits := 0
	for v in seq1:
		if v >= 0:
			night_hits += 1
	var seq_same: bool = seq1 == main._phantom_seq(P, 9, 300)
	# Freeze: stop for 3 s (six 0.5 s steps), then move again with the order intact.
	var hp0: float = t.hp
	t.cmd_move(Vector3(40.0, 0.0, 170.0))
	t.phantom_stop = 3.0
	var p0: Vector3 = t.position
	for i in 6:
		t._physics_process(0.5)
	var frozen: bool = t.position.distance_to(p0) < 0.001 and t.order == "move"
	t._physics_process(0.5)
	var resumed: bool = t.position.distance_to(p0) > 0.01
	# Off switch: no phantom at all, even at night.
	G.Features.FORCED_OFF = PackedStringArray(["phantom"])
	var off_hits := 0
	for v in main._phantom_seq(P, 9, 300):
		if v >= 0:
			off_hits += 1
	G.Features.FORCED_OFF = PackedStringArray()
	# A unit in a real fight is never picked.
	t.order = "attack"
	var fighting_excluded: bool = not P._eligible(t)
	t.order = "move"
	var no_damage: bool = t.hp == hp0
	P.reset(-1)
	var ok: bool = day_hits == 0 and night_hits > 0 and frozen and resumed and no_damage and seq_same \
		and off_hits == 0 and no_night_hits == 0 and fighting_excluded
	print("PHANTOM %s day_hits=%d night_hits=%d frozen=%s resumed=%s no_damage=%s same_seed=%s off_hits=%d no_night_hits=%d fighting_excluded=%s" % [
		"PASS" if ok else "FAIL", day_hits, night_hits, frozen, resumed, no_damage, seq_same, off_hits, no_night_hits, fighting_excluded])
	main.end_test()
