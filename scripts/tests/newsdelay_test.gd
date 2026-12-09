# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=newsdelay. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=newsdelay (Job change #66): an AI breakthrough reaches the player only after 30-90 s,
## a player sensor shortens that to about 8 s, and nothing is reported before the report time.
func tick(_delta: float) -> void:
	var B = G.Breakthrough
	var E: int = G.ENEMY
	var ok := {}
	B.force = true
	B.reset(1)
	B.next_start = INF
	var eyes0 := 0
	for u in G.units:
		if u.alive and u.team == G.PLAYER and u.kind in ["sensor", "scout", "airscout", "spy"]:
			eyes0 += 1
	ok["no_eyes_at_start"] = eyes0 == 0
	G.time = 10.0
	B.start(E, "sniper", 300.0)
	var rep: float = float(B.slot[E].get("report_at", -1.0))
	ok["delay_bounds"] = rep - 10.0 >= B.NEWS_MIN and rep - 10.0 <= B.NEWS_MAX
	G.time = rep - 1.0
	B.tick(0.1)
	ok["silent_before"] = not bool(B.slot[E]["told"])
	G.time = rep + 0.1
	B.tick(0.1)
	ok["told_after"] = bool(B.slot[E]["told"])
	# case 2: a player sensor shortens the delay
	B.slot = [{}, {}]
	B.history = []
	G.time = 200.0
	B.start(E, "sniper", 300.0)
	var rep2: float = float(B.slot[E]["report_at"])
	main.spawn_unit("sensor", G.PLAYER, Vector3.ZERO)
	G.time = 201.0
	B.tick(0.1)
	ok["sensor_shortens"] = float(B.slot[E]["report_at"]) <= 201.0 + B.NEWS_EYES + 0.01 and float(B.slot[E]["report_at"]) < rep2
	G.time = 201.0 + B.NEWS_EYES + 0.1
	B.tick(0.1)
	ok["sensor_report_early"] = bool(B.slot[E]["told"])
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("NEWSDELAY %s %s (report at %.1f s, sensor case %.1f s)" % ["PASS" if good else "FAIL", ok, rep, rep2])
	B.force = false
	B.reset()
	main.get_tree().quit()
