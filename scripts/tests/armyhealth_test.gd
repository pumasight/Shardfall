# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=armyhealth: hurt soldiers show over the Barracks; clicking selects them; a healthy army shows nothing.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var bar = G.nearest_building(G.PLAYER, "barracks", Vector3.ZERO)
	if bar == null:
		bar = main.spawn_building("barracks", G.PLAYER, G.cell_of(hq.position) + Vector2i(8, 0), true)
	for u in G.units_of(G.PLAYER):
		if u.team == G.PLAYER:
			u.hp = u.max_hp
	var H = main.hud.army_health
	H.refresh()
	var quiet: bool = not H.boxes["barracks"].visible and not H.boxes["factory"].visible
	var a = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0, 0.0, 8.0))
	var b = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(10.0, 0.0, 8.0))
	a.hp = a.max_hp * 0.5
	b.hp = b.max_hp * 0.2
	H.refresh()
	var box: Button = H.boxes["barracks"]
	var shows: bool = box.visible and box.text.begins_with("2 hurt, 1 badly") and not H.boxes["factory"].visible
	box.pressed.emit()
	var picks: bool = main.selected.size() == 2 and main.selected.has(a) and main.selected.has(b)
	a.hp = a.max_hp
	b.hp = b.max_hp
	H.refresh()
	var gone: bool = not box.visible
	var ok := quiet and shows and picks and gone
	print("armyhealth: quiet %s shows %s picks %s gone %s" % [quiet, shows, picks, gone])
	print("armyhealth: PASS" if ok else "armyhealth: FAIL")
	main.end_test()
