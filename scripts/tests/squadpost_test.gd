# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadpost: "Send to a spot" holds a squad at the clicked spot, or garrisons a clicked building.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var a = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	G.join_squad(a)
	var sq = a.squad
	sq.add(main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 20.0)))
	sq._pick_leader()
	var P = main.hud.commander_panel
	var armed: bool = P.order(sq, "post") and main.mode == "post" and main.selected.size() == 2
	var spot := Vector3(40.0, 0.0, 40.0)
	main.post_click(null, spot)
	var held: bool = main.mode == "" and sq.holding and sq.hold_pos.distance_to(spot) < 1.0 and sq.defend_b == null
	P.order(sq, "post")
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	main.post_click(hq, hq.position)
	var garrison: bool = sq.holding and sq.defend_b == hq
	var ok := armed and held and garrison
	print("squadpost: armed %s held %s garrison %s" % [armed, held, garrison])
	print("squadpost: PASS" if ok else "squadpost: FAIL")
	main.end_test()
