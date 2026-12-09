# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadview. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #170 SHARDFALL_TEST=squadview: forming and gathering produce log lines, the roll call lists the
## members with jobs, and the selection text names squad, officer and (for a mixed selection) the squads.
func tick(_delta: float) -> void:
	for u in G.units.duplicate():
		if u.squad != null:
			u.squad.remove(u)
	G.squads[G.PLAYER] = []
	var a = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var forms: bool = G.SquadView.last_line.find("forms") >= 0
	var b = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 20.0))
	var tank = main.spawn_unit("tank", G.PLAYER, Vector3(60.0, 0.0, 60.0))
	var sq = a.squad
	sq.gathering = true
	sq.gather_pos = Vector3(21.0, 0.0, 20.0)
	G.SquadView.gathering(sq, "test")
	var gather: bool = G.SquadView.last_line.find("gathering") >= 0 and G.SquadView.last_line.find("2 of 2 here") >= 0
	var rc: PackedStringArray = G.SquadView.roll_call(sq)
	var roll: bool = rc.size() == 3 and rc[0].find(sq.officer) >= 0 and rc[1].find("Trooper") >= 0
	main.selected = [a]
	var one: String = main.selection_text()
	var one_ok: bool = one.find("Squad %s" % sq.name) >= 0 and one.find(sq.officer) >= 0 and one.find("1 Trooper") < 0 and one.find("2 Trooper") >= 0
	main.selected = [a, tank]
	var many: String = main.selection_text()
	var many_ok: bool = many.find("Squads: ") >= 0 and many.find(sq.name) >= 0 and many.find(tank.squad.name) >= 0
	var ok: bool = forms and gather and roll and one_ok and many_ok
	print("SQUADVIEW %s forms=%s gather=%s roll=%s one=%s many=%s" % ["PASS" if ok else "FAIL", forms, gather, roll, one_ok, many_ok])
	main.get_tree().quit()
