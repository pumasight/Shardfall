# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=modefeedback. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const MODE_BANNER := {
	"guard": "GUARD - click a friendly unit or building (Esc cancels)",
	"patrol": "PATROL - click points, right-click starts; fights on the way (Esc cancels)",
	"amove": "ATTACK-MOVE - click a point (Shift = several)",
	"squad_attack": "SQUAD ATTACK - click a point (Shift = several)",
	"squad_defend": "DEFEND - click one of your buildings",
	"road_a": "ROAD - click the start",
	"road_b": "ROAD - click the end",
	"ied": "IED - click open ground",
	"rally": "RALLY - click where new units should go",
	"place": "BUILD - click to place (Esc cancels)",
}

## Change #13 SHARDFALL_TEST=sensor: a tank 25 m away is beyond its own sight (17 m). A deployed sensor 6 m
## from the tank sees the enemy (shared vision), so the tank must fire at it. Also checks deploy (sight x2, no move).
## SHARDFALL_TEST=modefeedback: every mode has a banner; A with nothing selected, or only harvesters, says why;
## a bad guard click keeps the mode and shows the reason; a friendly click gives the order, a green line, and ends the mode.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var ok := {}
	var banner_ok := true
	for m in MODE_BANNER:
		main.mode = m
		main._refresh_mode_banner()
		banner_ok = banner_ok and main.hud.mode_banner.visible and main.hud.mode_banner.text.begins_with(MODE_BANNER[m])
	main.mode = ""
	main._refresh_mode_banner()
	ok["banner_per_mode"] = banner_ok and not main.hud.mode_banner.visible
	var bp := Vector3(18.0, 0.0, 153.0)
	var tank = main.spawn_unit("tank", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
	var t2 = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(14.0, 0.0, -6.0))
	var hv = main.spawn_unit("harvester", G.PLAYER, bp + Vector3(4.0, 0.0, -4.0))
	var en = main.spawn_unit("trooper", G.ENEMY, bp + Vector3(30.0, 0.0, -6.0))
	main.selected = []
	main._start_guard_mode()
	ok["nothing_selected"] = main.mode == "" and main.hud.mode_feedback.text == "Select units first, then press A."
	main.selected = [hv]
	main._start_guard_mode()
	ok["harvester_says_why"] = main.mode == "" and main.hud.mode_feedback.text.contains("harvesters")
	main.selected = [tank]
	main._start_guard_mode()
	main._refresh_mode_banner()
	ok["starts"] = main.mode == "guard" and main.hud.mode_banner.text.begins_with("GUARD")
	ok["bad_click_empty"] = not main._guard_click(null) and main.mode == "guard" and main.mode_reason.contains("Not a friendly")
	main._refresh_mode_banner()
	ok["banner_shows_reason"] = main.hud.mode_banner.text.contains("Not a friendly")
	ok["bad_click_enemy"] = not main._guard_click(en) and main.mode == "guard"
	ok["good_click"] = main._guard_click(t2) and main.mode == "" and main.hud.mode_feedback.text.begins_with("Guarding")
	# Change modefeedback 2: the info box has the guard steps for units that can guard.
	const IB := preload("res://scripts/info.gd")
	ok["info_has_guard_steps"] = IB.text_for(tank).contains("Press A") and not IB.text_for(en).contains("Press A")
	main._refresh_mode_banner()
	ok["banner_cleared"] = not main.hud.mode_banner.visible and main.mode_reason == ""
	var OV := preload("res://scripts/overlay.gd")   # guard feedback: shield on the target, group names it
	ok["shield_on_target"] = OV.guard_targets(G.units).has(t2)
	ok["group_names_guard"] = OV.guard_target_of([tank]) == t2
	# A squad leader told to guard a harvester takes the squad and keeps command (Tim 2026-12-24).
	var men := []
	for i in 3:
		men.append(main.spawn_unit("trooper", G.PLAYER, bp + Vector3(6.0 + i * 2.0, 0.0, 4.0)))
	var sq = men[0].squad
	var lead = sq.leader if sq != null else null
	var before: int = sq.living().size() if sq != null else 0
	main.selected = [lead]
	main.mode = "guard"
	ok["leader_guard_click"] = lead != null and main._guard_click(hv)
	ok["leader_keeps_squad"] = sq != null and lead.squad == sq and sq.leader == lead and sq.living().size() >= before
	ok["squad_has_the_job"] = sq != null and sq.objective.get("target") == hv
	# A plain order to the commander moves the whole squad and keeps it his.
	if sq != null:
		G.issue(G.PLAYER, {"type": "move", "units": [lead], "pos": bp + Vector3(0.0, 0.0, 12.0)})
	ok["move_keeps_squad"] = sq != null and lead.squad == sq and sq.leader == lead and sq.living().size() >= before
	ok["squad_moves_too"] = sq != null and sq.living().all(func(m): return m.order == "move")
	# COMMANDERS card: each button gives the whole squad its order.
	var cp = G.hud.commander_panel
	cp.open_sq = sq
	cp.refresh(1.0)
	ok["card_lists_squad"] = cp.shown and cp._rows.has(sq)
	var str_: Dictionary = cp.strength_of(sq)
	ok["card_strength"] = str_["foot"] >= 1 and str_["health"] > 0 and str_["health"] <= 100 and cp._rows[sq]["strength"].text.contains("Soldiers")
	var full_hp: float = sq.leader.hp
	sq.leader.hp = sq.leader.max_hp * 0.3
	cp.refresh(10.0)
	sq.leader._update_lead_mark()
	ok["card_commander_hurt"] = sq.leader._lead_mark.get_node("Tag").text.contains("BADLY HURT") and cp._rows[sq]["cond"].text.contains("BADLY HURT")
	sq.leader.hp = full_hp
	var mate = sq.living().filter(func(u): return u != sq.leader)
	if not mate.is_empty():
		var old_rank = mate[0].rank
		mate[0].rank = 2
		ok["card_ranks"] = cp.ranks_of(sq).contains("Sergeant") and cp._rows[sq]["cond"].text.begins_with("Rank: ")
		mate[0].rank = old_rank
	ok["card_patrol"] = cp.order(sq, "patrol") and sq.living().all(func(m): return not m.patrol.is_empty()) and lead.squad == sq
	var hq = G.nearest_building(G.PLAYER, "hq", bp)
	var front: Vector3 = (G.nearest_building(G.ENEMY, "", hq.position).position - hq.position).normalized()
	ok["patrol_faces_enemy"] = lead.patrol.size() == 5 and lead.patrol[2].distance_to(hq.position) > 20.0 and (lead.patrol[2] - hq.position).normalized().dot(front) > 0.8
	var ne := Vector3(1.0, 0.0, -1.0)
	for m in sq.living():   # a fight or automatic move knocks the patrol off
		m.patrol.clear()
		m.order = "idle"
		m.target = null
	sq._resume_patrol()
	ok["patrol_resumes"] = sq.living().all(func(m): return not m.patrol.is_empty())
	lead.patrol.clear()
	ok["wave_shifts_patrol"] = sq.patrol_toward(ne, "north-east") and (sq.sortie["front"] - hq.position).normalized().dot(ne.normalized()) > 0.7 and lead.order == "amove" and lead.squad == sq
	sq.sortie["t0"] = G.time - sq.SORTIE_GATHER
	sq._sortie_think(1.0)
	ok["sortie_advances"] = sq.sortie["stage"] == "front"
	sq.sortie["t0"] = G.time - sq.SORTIE_MAX
	sq._sortie_think(1.0)
	ok["sortie_returns_to_patrol"] = sq.sortie.is_empty() and lead.patrol.size() == 5
	ok["card_hold"] = cp.order(sq, "hold") and sq.holding and lead.squad == sq
	ok["card_guard"] = cp.order(sq, "guard") and sq.objective.get("kind", "") == "harvester" and lead.squad == sq
	ok["card_attack"] = not cp.order(sq, "attack") or sq.living().all(func(m): return m.order == "amove")
	# A second patrolling squad takes a lane further out.
	cp.order(sq, "patrol")
	var other = G.squads[G.PLAYER].filter(func(q): return q != sq and not q.living().is_empty())
	if other.is_empty():
		var extra = G.SquadScript.new(G.PLAYER, "Zulu")
		extra.add(main.spawn_unit("trooper", G.PLAYER, bp + Vector3(0.0, 0.0, 20.0)))
		G.squads[G.PLAYER].append(extra)
		other = [extra]
	cp.order(other[0], "patrol")
	ok["second_patrol_farther"] = other[0].patrol_ring > sq.patrol_ring and other[0].leader.patrol[2].distance_to(hq.position) > lead.patrol[2].distance_to(hq.position) + 8.0
	# An idle man with no squad is taken into one.
	var loner = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(8.0, 0.0, 8.0))
	if loner.squad != null:
		loner.squad.remove(loner)
	loner.order = "idle"
	G.Stragglers.tick(G.PLAYER, 10.0)
	G.Stragglers.tick(G.PLAYER, 10.0)
	ok["loner_joins_squad"] = loner.squad != null and loner.squad.living().size() <= G.SquadScript.MAX_MEMBERS
	# A badly hurt soldier (not the commander) goes back to the barracks and leaves a free place.
	var man = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(10.0, 0.0, 10.0))
	man.hp = man.max_hp * 0.3
	var was_leader: bool = man.squad != null and man.squad.leader == man
	G.Wounded.tick(G.PLAYER, 5.0)
	ok["wounded_goes_back"] = was_leader or (man.squad == null and man.convalescing and man.order == "move")
	var spot_ok: bool = was_leader or man.goal.distance_to(man._home_base().position) <= 9.0
	ok["wounded_spot_heals"] = spot_ok
	ok.merge(_acting_commander(bp + Vector3(-4.0, 0.0, 22.0)))
	ok.merge(_medics_and_boxes(bp))
	for med in G.units_of(G.PLAYER, "medic"):
		med.alive = false
	main._add_start_medics()
	ok["start_medic"] = G.units_of(G.PLAYER, "medic").size() == 1
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("MODEFEEDBACK %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()


## Tim 2026-12-24: a badly hurt commander goes to heal and an acting one keeps the squad on its job.
func _acting_commander(at: Vector3) -> Dictionary:
	var ok := {}
	var sq = G.SquadScript.new(G.PLAYER, "Yankee")
	sq.officer = "Test Officer"
	G.squads[G.PLAYER].append(sq)
	var men := []
	for i in 4:
		var u = main.spawn_unit("trooper", G.PLAYER, at + Vector3(i * 1.5, 0.0, 0.0))
		if u.squad != null:
			u.squad.remove(u)
		sq.add(u)
		men.append(u)
	var boss = sq.leader
	var second = men.filter(func(u): return u != boss)[1]
	second.rank = 2
	sq._go_hold(at)
	boss.hp = boss.max_hp * 0.3
	boss.hurt_t = 0.0
	G.Wounded.tick(G.PLAYER, 5.0)
	ok["acting_takes_over"] = sq.away == boss and sq.leader == second and boss.squad == null and boss.order == "move"
	ok["acting_keeps_job"] = sq.holding and sq.hold_pos == at
	var cp = G.hud.commander_panel
	cp.open_sq = sq
	cp.refresh(10.0)
	ok["card_says_acting"] = cp._rows[sq]["cond"].text.contains("Acting") and cp._rows[sq]["cond"].text.contains("healing")
	second._update_lead_mark()
	ok["map_says_acting"] = second._lead_mark.get_node("Tag").text.contains("Acting")
	G.join_squad(boss)
	ok["away_not_recruited"] = boss.squad == null
	boss.hp = boss.max_hp
	boss.position = sq.leader.position
	G.Wounded.tick(G.PLAYER, 5.0)
	ok["commander_returns"] = sq.away == null and sq.leader == boss and boss.squad == sq and not boss.convalescing
	# A direct order to the healing commander: the whole squad goes with him.
	boss.hp = boss.max_hp * 0.3
	G.Wounded.tick(G.PLAYER, 5.0)
	G.issue(G.PLAYER, {"type": "move", "units": [boss], "pos": at + Vector3(0.0, 0.0, -8.0)})
	ok["order_recalls_commander"] = sq.away == null and sq.leader == boss and second.order == "move"
	# Most of the squad badly hurt: they all go back together.
	for u in sq.living():
		u.hp = u.max_hp * 0.3
		u.hurt_t = 0.0
	G.Wounded.tick(G.PLAYER, 5.0)
	ok["whole_squad_heals"] = sq.healing and sq.away == null and sq.leader == boss and sq.living().size() == 4
	ok["card_says_healing"] = cp.task_of(sq) == "healing at base"
	for u in sq.living():
		u.hp = u.max_hp
	G.Wounded.tick(G.PLAYER, 5.0)
	ok["squad_done_healing"] = not sq.healing
	return ok

## Tim 2026-12-24: new medics join a squad without taking a soldier's place; only one commander box is open.
func _medics_and_boxes(at: Vector3) -> Dictionary:
	var ok := {}
	var med = main.spawn_unit("medic", G.PLAYER, at + Vector3(2.0, 0.0, 26.0))
	var sq = med.squad
	ok["medic_joins_squad"] = sq != null and sq.leader != med
	if sq == null:
		return ok
	var live: Array = sq.living()
	ok["medic_takes_no_place"] = G.Company.foot(live) + G.Company.counts(live)["med"] + G.Company.counts(live)["veh"] == live.size()
	med.order = "idle"
	med.position = sq.leader.position + Vector3(40.0, 0.0, 0.0)
	sq.medics_follow()
	ok["medic_follows"] = med.order == "move" and med.squad == sq
	ok["squad_has_own_medic"] = sq.request_medic()
	var foe = main.spawn_unit("trooper", G.ENEMY, sq.leader.position + Vector3(10.0, 0.0, 0.0))
	main._update_fog()
	foe.visible = true
	G.rebuild_hash()
	med.position = sq.leader.position + Vector3(3.0, 0.0, 0.0)
	med.order = "idle"
	G.Medics.think(med)
	ok["medic_backs_away"] = med.order == "move" and med.goal.distance_to(foe.position) > med.position.distance_to(foe.position)
	med.position = sq.leader.position
	med.order = "idle"
	sq.medics_follow()
	ok["medic_stays_behind"] = med.order == "move" and med.goal.distance_to(foe.position) > sq.leader.position.distance_to(foe.position) + 4.0
	foe.alive = false
	var boss = sq.leader
	boss.visible = true
	var on_ring: Vector2 = main.cam.cam.unproject_position(G.lifted(boss.position) + main.cam.cam.global_transform.basis.x * 1.0)
	ok["ring_selects_commander"] = main.commander_at(on_ring) != null and main.commander_at(Vector2(-4000.0, -4000.0)) == null
	# The panel is on the map beside the selected commander; a strip of names jumps between them.
	main.selected = [sq.leader]
	G.hud.commander_panel.refresh(10.0)
	G.hud._process(0.0)
	ok["panel_beside_commander"] = G.hud.cmd_float.visible and G.hud.commander_card.get_parent() == G.hud.cmd_float and G.hud.officer_card.get_parent() == G.hud.cmd_float
	G.hud.set_card_folded("OFFICER", false)
	ok["officer_beside_orders"] = G.hud.cmd_float.get_combined_minimum_size().y <= maxf(G.hud.officer_card.get_combined_minimum_size().y, G.hud.commander_card.get_combined_minimum_size().y) + 1.0
	G.hud.set_card_folded("OFFICER", true)
	for t in ["COMMANDERS", "OFFICER", "ORDERS"]:   # Tim's saved layout docks COMMANDERS
		G.hud.panel_layout.dock_card(t, 3)
		G.hud.panel_layout.move_card(t, Vector2(20, 20))
	ok["layout_leaves_panel_alone"] = G.hud.commander_card.get_parent() == G.hud.cmd_float and G.hud.officer_card.get_parent() == G.hud.cmd_float
	ok["strip_lists_commanders"] = G.hud.cmd_strip.get_child_count() >= 2
	sq.holding = false
	var alt := InputEventKey.new()
	alt.pressed = true
	alt.alt_pressed = true
	alt.keycode = KEY_3
	main._key(alt)
	ok["alt_3_holds"] = sq.holding
	main.selected = []
	G.hud._process(0.0)
	ok["panel_hides"] = not G.hud.cmd_float.visible
	var cp = G.hud.commander_panel
	main.selected = []
	cp.open_sq = sq
	cp.refresh(10.0)
	var shut: Array = cp._rows.keys().filter(func(q): return q != sq)
	ok["one_box_open"] = cp._rows[sq]["buttons"].visible and not shut.is_empty() and shut.all(func(q): return not cp._rows[q]["buttons"].visible)
	cp._look(shut[0])
	cp.refresh(10.0)
	ok["click_opens_that_box"] = cp._rows[shut[0]]["buttons"].visible and not cp._rows[sq]["buttons"].visible
	return ok
