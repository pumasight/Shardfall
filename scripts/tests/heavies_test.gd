# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=heavies: Alt+H picks armed vehicles only, Alt+N hides names, picking an officer centres on him.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	for u in G.units_of(G.PLAYER):
		if u.team == G.PLAYER:
			u.team = G.ENEMY
	var man = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var tank = main.spawn_unit("tank", G.PLAYER, Vector3(24.0, 0.0, 20.0))
	main.spawn_unit("harvester", G.PLAYER, Vector3(28.0, 0.0, 20.0))
	main.select_heavies()
	var picked: bool = main.selected == [tank]
	G.join_squad(man)
	var sq = man.squad
	sq._pick_leader()
	man._update_lead_mark()
	var tag = man._lead_mark.get_node("Tag")
	main.toggle_names()
	var off: bool = not tag.visible
	main.toggle_names()
	var on_again: bool = tag.visible
	main.cam.position = Vector3(60.0, main.cam.position.y, 60.0)
	main.hud.commander_panel._look(sq)
	var found: bool = Vector2(main.cam.position.x - man.position.x, main.cam.position.z - man.position.z).length() < 1.0
	var ok := picked and off and on_again and found
	print("heavies: picked %s off %s on %s found %s" % [picked, off, on_again, found])
	print("heavies: PASS" if ok else "heavies: FAIL")
	main.end_test()
