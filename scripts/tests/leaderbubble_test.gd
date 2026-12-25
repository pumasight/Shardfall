# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leaderbubble. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #111 step 1 SHARDFALL_TEST=leaderbubble: a pending leader proposal waits for an answer for 10 game
## seconds, then the leader does it (the squad takes the Hold). Instant; uses game time only.
func tick(_delta: float) -> void:
	G.Features._snap["states"]["officers_lead"] = "off"   # this check needs squads that wait for orders
	var a = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	main.spawn_unit("trooper", G.ENEMY, Vector3(26.0, 0.0, 20.0))   # the foe in contact the proposal is about
	var sq = a.squad
	var st = G.staff[G.PLAYER]
	st.pending = {"sq": sq, "pos": Vector3(20.0, 0.0, 20.0), "expires": G.time + 30.0,
		"auto_at": G.time + 10.0, "text": "test"}
	G.time += 5.0
	st.think(0.0)
	var waiting: bool = not st.pending.is_empty()
	G.time += 6.0
	st.think(0.0)
	var acted: bool = st.pending.is_empty() and sq.holding
	# A squad with a man on the march is never planted by an unanswered bubble.
	sq.holding = false
	a.order = "move"
	st.pending = {"sq": sq, "pos": a.position, "expires": G.time + 30.0, "auto_at": G.time + 10.0, "text": "test"}
	G.time += 11.0
	st.think(0.0)
	var march_left_alone: bool = not sq.holding and a.order == "move"
	var ok: bool = waiting and acted and march_left_alone
	print("LEADERBUBBLE %s waiting_at_5s=%s leader_acts_after_10s=%s marching_left_alone=%s" % ["PASS" if ok else "FAIL", waiting, acted, march_left_alone])
	main.end_test()
