# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadunderfire. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## Job change #180 SHARDFALL_TEST=squadunderfire: a hit on a squad gives one pulse then a steady marker (no repeat
## within CALM), with no answer free squads are sent after the wait, an order/selection cancels it, and a click
## selects the whole squad while an Alt-style single click selects one.
func tick(_delta: float) -> void:
	for u in G.units.duplicate():
		if u.squad != null:
			u.squad.remove(u)
	G.squads[G.PLAYER] = []
	G.SquadAttack.reset()
	G.SquadAttack.wait_override = 5.0
	var A = G.SquadAttack
	var a1 = main.spawn_unit("trooper", G.PLAYER, Vector3(40.0, 0.0, 40.0))
	var a2 = main.spawn_unit("trooper", G.PLAYER, Vector3(42.0, 0.0, 40.0))
	var sqa = a1.squad
	var foe = main.spawn_unit("tank", G.ENEMY, Vector3(48.0, 0.0, 40.0))
	var b1 = main.spawn_unit("trooper", G.PLAYER, Vector3(60.0, 0.0, 60.0))
	var b2 = main.spawn_unit("trooper", G.PLAYER, Vector3(62.0, 0.0, 60.0))
	var sqb = b1.squad
	if sqb == sqa:
		sqb = null
	for u in [b1, b2]:
		u.last_order_t = -1000.0
	var n0: int = G.hud.alert_count
	a1.take_damage(1.0, "cannon", foe)
	var one_alert: bool = G.hud.alert_count == n0 + 1
	var p0: float = A.pulse_progress(sqa)
	G.time += 2.0
	a1.take_damage(1.0, "cannon", foe)   # still in contact: no second pulse, no second alert
	var no_repeat: bool = G.hud.alert_count == n0 + 1 and A.pulse_progress(sqa) >= 1.0 and A.in_contact(sqa)
	# no answer: after the wait the helper squad is sent
	G.time += 4.0
	a1.take_damage(1.0, "cannon", foe)
	A.tick(G.PLAYER)
	var sent: bool = A.state[sqa]["sent"] and (sqb == null or b1.order == "amove")
	# an answer cancels it: a new attack, then a player order to the squad
	G.time += 40.0
	a1.take_damage(1.0, "cannon", foe)
	G.issue(G.PLAYER, {"type": "move", "units": [a1, a2], "pos": Vector3(30.0, 0.0, 30.0)})
	G.time += 6.0
	a1.take_damage(1.0, "cannon", foe)
	A.tick(G.PLAYER)
	var cancelled: bool = A.state.has(sqa) and A.state[sqa]["answered"] and not A.state[sqa]["sent"]
	# click selects the squad
	G.Features._snap["states"]["click_squad"] = "on"
	var c1 = main.spawn_unit("trooper", G.PLAYER, Vector3(80.0, 0.0, 80.0))
	var c2 = main.spawn_unit("trooper", G.PLAYER, Vector3(82.0, 0.0, 80.0))
	var same: bool = c1.squad == c2.squad and c1.squad != null
	main._clear_sel()
	main._add_sel(c1)
	if main.click_selects_squad() and c1.squad != null:
		for m in c1.squad.living():
			main._add_sel(m)
	var whole: bool = main.selected.has(c2)
	G.Features._snap["states"]["click_squad"] = "off"
	var off: bool = not main.click_selects_squad()
	G.Features._snap["states"]["click_squad"] = "auto"
	A.wait_override = -1.0
	var ok: bool = one_alert and p0 < 1.0 and no_repeat and sent and cancelled and same and whole and off
	print("SQUADUNDERFIRE %s alert=%s pulse=%s norepeat=%s sent=%s cancelled=%s squad=%s whole=%s off=%s" % ["PASS" if ok else "FAIL", one_alert, p0 < 1.0, no_repeat, sent, cancelled, same, whole, off])
	main.get_tree().quit()
