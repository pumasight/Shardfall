# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=ordertext (Tim 2026-12-27): the officer's orders in plain words, on the map, in the list and on the card.
extends "res://scripts/tests/test_base.gd"

const T = preload("res://scripts/order_text.gd")
var n := 0
var sq
var ok := {}


func tick(_delta: float) -> void:
	n += 1
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	if n == 1:
		for i in 4:
			main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0 + i, 0.0, 6.0))
		sq = G.squads_for(G.PLAYER)[0]
		sq.set_role("defense")
		sq.auto_job = "free"
		ok["base"] = T.of(sq) == "guarding the base" and T.card(sq) == "Orders: guarding the base (own choice)"
		sq.set_role("escort")
		ok["escort"] = T.of(sq) == "guarding the harvester"
		sq.set_role("none")
		sq.patrolling = true
		sq.auto_job = ""
		ok["patrol"] = T.card(sq).begins_with("Orders: patrolling the ") and T.card(sq).ends_with("(your order)")
		sq.patrolling = false
		sq.set_role("defense")
	if n < 60:
		return
	var mark = sq.leader._lead_mark
	ok["map"] = mark != null and mark.get_node("Job").text == T.of(sq) and mark.get_node("Job").offset.y < mark.get_node("Tag").offset.y
	print("ordertext: %s now '%s'" % [ok, T.card(sq)])
	print("ordertext: PASS" if not ok.values().has(false) else "ordertext: FAIL")
	main.end_test()
