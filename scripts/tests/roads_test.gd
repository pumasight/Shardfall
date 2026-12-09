# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=roads. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=roads (change #49 step 1): the planner on synthetic maps (flat, cliff wall, river, sealed) and
## on the real map grid. Roads bend (no run over MAX_RUN), go round cliffs, need a bridge over water, say "no route" when sealed.
func tick(_delta: float) -> void:
	const Roads = preload("res://scripts/roads.gd")
	var n := 96
	var a := Vector2i(5, 5)
	var b := Vector2i(80, 70)
	var problems: Array = []
	var flat := func(_c): return 1.0
	var r1: Dictionary = Roads.plan(n, a, b, flat)
	if not r1["ok"]:
		problems.append("flat: no road")
	else:
		if Roads.longest_straight(r1["path"]) > Roads.MAX_RUN:
			problems.append("flat: straight run %d" % Roads.longest_straight(r1["path"]))
	# Straight along a row (no height difference): the forced bend must still happen.
	var r1b: Dictionary = Roads.plan(n, Vector2i(5, 40), Vector2i(90, 40), flat)
	if not r1b["ok"] or Roads.longest_straight(r1b["path"]) > Roads.MAX_RUN:
		problems.append("row: not bent (%d)" % (Roads.longest_straight(r1b["path"]) if r1b["ok"] else -1))
	# Cliff wall at x=40 with one gap at y=60: the road must pass through the gap.
	var wall := func(c: Vector2i): return -1.0 if (c.x == 40 and c.y != 60) else 1.0
	var r2: Dictionary = Roads.plan(n, Vector2i(10, 10), Vector2i(70, 20), wall)
	var through_gap := false
	if r2["ok"]:
		for c in r2["path"]:
			if c.x == 40 and c.y == 60:
				through_gap = true
	if not r2["ok"] or not through_gap:
		problems.append("cliff: ok=%s gap=%s" % [r2["ok"], through_gap])
	# River band x in 40..43: no route without a bridge, with a bridge the road uses 4 water cells.
	var river := func(c: Vector2i): return c.x >= 40 and c.x <= 43
	var r3: Dictionary = Roads.plan(n, Vector2i(10, 10), Vector2i(70, 20), flat, river, false)
	var r4: Dictionary = Roads.plan(n, Vector2i(10, 10), Vector2i(70, 20), flat, river, true)
	if r3["ok"]:
		problems.append("river: crossed without bridge")
	if not r4["ok"] or r4["bridges"].size() != 4:
		problems.append("river: bridge cells %d" % (r4["bridges"].size() if r4["ok"] else -1))
	# Sealed target: no route and a reason.
	var sealed := func(c: Vector2i): return -1.0 if (absi(c.x - 70) <= 2 and absi(c.y - 20) <= 2 and c != Vector2i(70, 20)) else 1.0
	var r5: Dictionary = Roads.plan(n, Vector2i(10, 10), Vector2i(70, 20), sealed)
	if r5["ok"] or r5["reason"] != "no route":
		problems.append("sealed: ok=%s" % r5["ok"])
	# Real map: base to base over the real grid (solid = blocked, water = bridge).
	var pb := main._free_cell_near(G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)))
	var eb := main._free_cell_near(G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y)))
	var real_cost := func(c: Vector2i): return -1.0 if G.astar.is_point_solid(c) else 1.0
	var r6: Dictionary = Roads.plan(G.N, pb, eb, real_cost)
	var real_info := "none"
	if r6["ok"]:
		var straight := Vector2(pb - eb).length()
		real_info = "len=%d x%.2f run=%d" % [r6["path"].size(), r6["path"].size() / straight, Roads.longest_straight(r6["path"])]
		if Roads.longest_straight(r6["path"]) > Roads.MAX_RUN:
			problems.append("real: straight run")
	else:
		problems.append("real: no road between bases")
	var t0 := Time.get_ticks_msec()
	Roads.plan(G.N, pb, eb, real_cost)
	print("ROADS %s %s (flat len=%d, real %s, plan %d ms)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), r1["path"].size(), real_info, Time.get_ticks_msec() - t0])
	main.get_tree().quit()
