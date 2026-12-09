# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officer. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #36 SHARDFALL_TEST=officer (part 1, names): 64 squad officer names are unique, and a
## real squad created by join_squad gets a name. Instant, no game time needed.
func tick(_delta: float) -> void:
	var seen := {}
	for n in 64:
		seen[G.SquadScript.officer_name(n)] = true
	var unique: bool = seen.size() == 64
	G.squads[G.PLAYER] = []
	var u = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	G.join_squad(u)
	var sq = G.squads[G.PLAYER][0]
	var named: bool = sq.officer.split(" ").size() == 2
	print("OFFICER %s unique=%d sample=%s squad_officer=%s" % ["PASS" if unique and named else "FAIL", seen.size(), G.SquadScript.officer_name(0), sq.officer])
	main._officer_record_test()
	main._officer_panel_test()
	main.get_tree().quit()
