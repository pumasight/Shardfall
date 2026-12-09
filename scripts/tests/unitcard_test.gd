# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=unitcard (#198): the UNIT card shows rank/officer/orders of the selection and follows it.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var a = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var b = main.spawn_unit("tank", G.PLAYER, Vector3(24.0, 0.0, 20.0))
	G.join_squad(a)
	a.rank = 2
	a.battles = 6
	a.rank_kills = 9
	a.hp = 35.0
	var UC = main.hud.unit_panel.get_script()
	var t1: String = UC.text_for([a])
	var ok: bool = t1.contains("Trooper") and t1.contains("HP 35/") and t1.contains("Morale:") and t1.contains("Role:") and t1.contains("no posts")
	ok = ok and (not G.Rank.on() or t1.contains("6 battles, 9 kills") or not G.Rank.eligible(a))
	ok = ok and a.squad != null and t1.contains(a.squad.officer)
	var t2: String = UC.text_for([a, b])
	ok = ok and t2.contains("2 units") and t2.contains("1 x Battle Tank")
	b.retreating = true
	ok = ok and UC.text_for([b]).contains("Retreating")
	# the live card: shown for a player selection, hidden when empty, hideable through the layout
	main.selected = [a]
	main.hud._process(0.0)
	var live: bool = main.hud.unit_card.visible and main.hud.unit_panel._lbl.text.contains("Trooper")
	main.selected = [b]
	main.hud.unit_panel._t = 0.0
	main.hud._process(0.0)
	live = live and main.hud.unit_panel._lbl.text.contains("Battle Tank")
	main.selected = []
	main.hud._process(0.0)
	live = live and not main.hud.unit_card.visible
	print("unitcard: text %s live %s" % [str(ok), str(live)])
	print("unitcard: PASS" if ok and live else "unitcard: FAIL")
	main.end_test()
