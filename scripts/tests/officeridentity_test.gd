# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officeridentity (#199): the Identity tab shows blurb, record and rule-based medals.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var a = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	G.join_squad(a)
	var sq = a.squad
	var o: Dictionary = sq.rec
	var t0: String = G.OfficerIdentity.text_for(o, sq.officer, a)
	var ok: bool = t0.contains(sq.officer) and t0.contains("Record: Held 0, lost 0, kills 0") and t0.contains("Medals: none yet")
	ok = ok and G.OfficerIdentity.blurb(o) != ""
	o["held"] = 3
	o["kills"] = 12
	var m: Array = G.OfficerIdentity.medals(o)
	ok = ok and m.size() == 3
	o["lost"] = 1
	ok = ok and G.OfficerIdentity.medals(o).size() == 2
	# the live tab: hidden by default, shown after the toggle
	main.selected = [a]
	main.hud._process(0.0)
	var sp = main.hud.squad_panel
	var live: bool = not sp._ident.visible
	sp._tab_btn.pressed.emit()
	live = live and sp._ident.visible and sp._ident.text.contains("Medals:")
	sp._tab_btn.pressed.emit()
	live = live and not sp._ident.visible
	print("officeridentity: text %s live %s" % [str(ok), str(live)])
	print("officeridentity: PASS" if ok and live else "officeridentity: FAIL")
	main.end_test()
