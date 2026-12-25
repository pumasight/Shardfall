# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fullsquad: a leader whose squad has all its men wears a green star; one man short, he does not.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var first = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	G.join_squad(first)
	var sq = first.squad
	for i in G.Company.INFANTRY_CAP - 2:
		G.join_squad(main.spawn_unit("trooper", G.PLAYER, Vector3(22.0 + i, 0.0, 20.0)))
	sq._pick_leader()
	sq.leader._update_lead_mark()
	var star = sq.leader._lead_mark.get_node("Full")
	var short_ok: bool = sq.living().size() == G.Company.INFANTRY_CAP - 1 and not star.visible
	sq.add(main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 22.0)))   # directly: a base recruit skips a forward squad
	sq = first.squad
	sq.leader._update_lead_mark()
	var full_ok: bool = sq.living().size() == G.Company.INFANTRY_CAP and star.visible and not sq.leader._lead_mark.get_node("Tag").text.begins_with("\u2605")
	print("fullsquad: short %s full %s" % [short_ok, full_ok])
	print("fullsquad: PASS" if short_ok and full_ok else "fullsquad: FAIL")
	main.end_test()
