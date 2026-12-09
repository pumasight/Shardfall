# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officerconscience. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=officerconscience (#93 slices 1-2): leaning fixed by number, judging adjusts trust and confidence,
## involvement doubles it, same code for both teams, troubled line, switch off = no effect.
func tick(_delta: float) -> void:
	var O = G.OfficerScript
	var C = G.Conscience
	var ok := {}
	C.force_mode = 1
	C.reset()
	G.time = 100.0
	var again := true
	var seen := {}
	for n in 12:
		var a: Dictionary = O.make(n)
		var b: Dictionary = O.make(n)
		again = again and a["leaning"] == b["leaning"] and a["strength"] == b["strength"]
		seen[a["leaning"]] = true
		again = again and int(a["strength"]) >= 1 and int(a["strength"]) <= 3
	ok["fixed_by_number"] = again
	ok["all_three"] = seen.size() == 3
	# find one officer of each leaning, build fake squads for both teams
	var saved: Array = G.squads.duplicate(true)
	G.squads = [[], []]
	var by := {}
	for n in 40:
		var r: Dictionary = O.make(n)
		if not by.has(r["leaning"]) and not O.has(r, "Loyal") and not O.has(r, "Proud"):
			by[r["leaning"]] = n
	var sqs := {}
	for team in 2:
		for lean in by:
			var sq = G.SquadScript.new(team, "T")
			sq.rec = O.make(int(by[lean]))
			G.squads[team].append(sq)
			sqs[[team, lean]] = sq
	var hum = sqs[[G.PLAYER, "Humane"]]
	var rut = sqs[[G.PLAYER, "Ruthless"]]
	var pra = sqs[[G.PLAYER, "Pragmatic"]]
	var t0h := float(hum.rec["trust"])
	var t0r := float(rut.rec["trust"])
	var t0p := float(pra.rec["trust"])
	C.record(G.PLAYER, "snipe_medic")   # a harsh act (humanity -1)
	ok["humane_troubled"] = float(hum.rec["trust"]) < t0h and hum.rec["troubled"].has("snipe_medic")
	ok["ruthless_pleased"] = float(rut.rec["trust"]) > t0r and rut.rec["pleased"].has("snipe_medic")
	ok["pragmatic_neutral"] = float(pra.rec["trust"]) == t0p
	var enemy_hum = sqs[[G.ENEMY, "Humane"]]
	ok["team_only"] = float(enemy_hum.rec["trust"]) == 50.0
	# the amount: strength steps times 1.5 (Humane has no Loyal/Proud here)
	var expect := 50.0 - 1.5 * float(hum.rec["strength"])
	ok["amount"] = is_equal_approx(float(hum.rec["trust"]), expect)
	ok["confidence_moves"] = float(hum.rec["confidence"]) < 50.0
	# the AI side uses the same code: an enemy truce break troubles its Humane officer
	C.record(G.ENEMY, "truce_break")
	ok["ai_same_code"] = float(enemy_hum.rec["trust"]) < 50.0
	# involvement doubles the effect
	var a1: Dictionary = O.make(int(by["Humane"]))
	var a2: Dictionary = O.make(int(by["Humane"]))
	O.judge(a1, "squad_wiped", "care", -2, false)
	O.judge(a2, "squad_wiped", "care", -2, true)
	ok["involved_doubles"] = is_equal_approx(50.0 - float(a2["trust"]), 2.0 * (50.0 - float(a1["trust"])))
	# a capped record still moves officers (they judge the act, not the score)
	var before := float(hum.rec["trust"])
	for i in 6:
		C.record(G.PLAYER, "snipe_medic")
	ok["capped_still_judged"] = float(hum.rec["trust"]) < before and int(hum.rec["troubled"]["snipe_medic"]) == 7
	ok["lines"] = O.leaning_line(hum.rec).begins_with("Humane (") and O.troubled_line(hum.rec).begins_with("Troubled: shot a medic (x7)")
	ok["trust_floor"] = float(hum.rec["trust"]) >= 0.0
	# switch off = no effect
	var feats = G.Features
	var t_off := float(hum.rec["trust"])
	feats.FORCED_OFF.append("officer_conscience")
	C.record(G.PLAYER, "snipe_medic")
	ok["off"] = float(hum.rec["trust"]) == t_off
	feats.FORCED_OFF.remove_at(feats.FORCED_OFF.find("officer_conscience"))
	# --- slices 3-4: effects and warning stages ---
	var hq: Dictionary = O.make(int(by["Humane"]))
	hq["trust"] = 50.0
	ok["calm_level0"] = O.level(hq) == 0 and O.order_delay(hq, "attack") == 0.0 and O.stage_now(hq) == 0
	hq["troubled"]["snipe_medic"] = 3        # unease 3 x strength factor
	var u3: float = O.unease(hq)
	ok["unease_scaled"] = u3 > 2.0 and u3 <= 3.0 * 1.5
	ok["mild_delay"] = O.level(hq) >= 1 and O.order_delay(hq, "attack") > 0.0 and O.order_delay(hq, "move") == 0.0
	ok["leadership_drops"] = O.leadership(hq, 0) < O.leadership(O.make(int(by["Humane"])), 0)
	ok["pragmatic_never_delays"] = O.order_delay(pra.rec, "attack") == 0.0
	hq["troubled"]["snipe_medic"] = 12
	ok["hard_refuses_strike_only"] = O.refuses(hq, "strike") and not O.refuses(hq, "attack") and not O.refuses(hq, "move") and not O.refuses(O.make(int(by["Ruthless"])), "strike")
	ok["firm_pullback_bias"] = O.pullback_bias(hq) == 1 and O.morale_offset(hq) < 0.0
	# stage ladder: Troubled -> Disillusioned -> Considering, announced once each, by unease AND trust
	var sq_st: Dictionary = O.make(int(by["Humane"]))
	var seen_st: Array = []
	sq_st["troubled"]["snipe_medic"] = 1
	for i in 40:
		sq_st["troubled"]["snipe_medic"] = int(sq_st["troubled"]["snipe_medic"]) + 1
		sq_st["trust"] = maxf(0.0, 50.0 - 2.5 * i)
		var r: int = O.advance_stage(sq_st)
		if r > 0:
			seen_st.append(r)
		if O.advance_stage(sq_st) > 0:
			seen_st.append(-99)     # a second call must not announce again
	ok["stages_once_in_order"] = seen_st == [1, 2, 3]
	ok["stage_line"] = O.stage_line(sq_st).contains("Considering")
	sq_st["trust"] = 80.0
	sq_st["troubled"] = {}
	O.advance_stage(sq_st)
	ok["calms_down"] = int(sq_st["stage"]) == 0
	# the squad: delayed attack, refusal and insisting
	var hs = hum
	hs.rec["troubled"] = {"snipe_medic": 12}
	hs.rec["trust"] = 50.0
	hs.members = []
	var t_tr: float = hs.rec["trust"]
	G.time = 500.0
	hs.attack(Vector3(10, 0, 10))
	ok["attack_delayed"] = hs.hesitations == 1 and not hs._pending_order.is_empty()
	G.time = 520.0
	hs._conscience_think(0.1)
	ok["delayed_runs"] = hs._pending_order.is_empty() and not hs.holding
	hs.set_role("strike")
	ok["strike_refused"] = hs.refusals == 1 and hs.role != "strike"
	hs.set_role("strike")
	ok["insist_obeys_costs_trust"] = hs.role == "strike" and float(hs.rec["trust"]) < t_tr
	hs.role = "none"
	G.time = 600.0
	hs.set_role("strike")
	hs._refused_t = G.time - 100.0
	hs._conscience_think(0.1)
	ok["accept_restores"] = hs._refused_t == -INF
	# AI side runs the same code
	var ehs = enemy_hum
	ehs.rec["troubled"] = {"truce_break": 12}
	ehs.rec["trust"] = 20.0
	ehs.hold(Vector3.ZERO)
	ehs.attack(Vector3(5, 0, 5))
	ok["ai_same"] = ehs.hesitations == 1
	# switch off = no effects
	feats.FORCED_OFF.append("officer_conscience")
	ok["off_no_effects"] = O.level(hq) == 0 and O.order_delay(hq, "attack") == 0.0 and O.stage_now(hq) == 0 and O.conflict_leadership(hq) == 0.0
	feats.FORCED_OFF.remove_at(feats.FORCED_OFF.find("officer_conscience"))
	# --- #93c: bonds and defection ---
	var Bd = G.Bonds
	var Df = G.Defection
	Bd.reset()
	Df.reset()
	G.squads = [[], []]
	var bsq := []
	for team in 2:
		for lean in ["Humane", "Humane", "Ruthless"]:
			var sq2 = G.SquadScript.new(team, "B")
			var nn := 0
			var want: String = lean
			for n in 60:
				var r2: Dictionary = O.make(n)
				if r2["leaning"] == want and not O.has(r2, "Proud") and not O.has(r2, "Loyal"):
					var taken := false
					for q in G.squads[team]:
						if q.rec["num"] == n:
							taken = true
					if not taken:
						nn = n
						break
			sq2.rec = O.make(nn)
			sq2.officer = G.SquadScript.officer_name(nn)
			G.squads[team].append(sq2)
			bsq.append(sq2)
	var h1 = bsq[0]
	var h2 = bsq[1]
	var r1 = bsq[2]
	var b0: float = Bd.get_val(G.PLAYER, h1.rec, h2.rec)
	var b1: float = Bd.get_val(G.PLAYER, h1.rec, r1.rec)
	ok["bond_start_same_leaning_warmer"] = b0 > b1 and b1 < 0.0
	ok["bond_start_deterministic"] = b0 == Bd.base(h1.rec, h2.rec)
	C.record(G.PLAYER, "snipe_medic")    # Humane x2 troubled, Ruthless pleased
	ok["shared_view_closer"] = Bd.get_val(G.PLAYER, h1.rec, h2.rec) > b0
	ok["opposite_view_apart"] = Bd.get_val(G.PLAYER, h1.rec, r1.rec) < b1
	ok["bond_team_only"] = Bd.get_val(G.ENEMY, bsq[3].rec, bsq[4].rec) == Bd.base(bsq[3].rec, bsq[4].rec)
	for i in 10:
		C.record(G.PLAYER, "snipe_medic")
	ok["bond_capped"] = Bd.get_val(G.PLAYER, h1.rec, h2.rec) <= 3.0 and Bd.get_val(G.PLAYER, h1.rec, r1.rec) >= -3.0
	var before_bond: float = Bd.get_val(G.PLAYER, h1.rec, r1.rec)
	Bd.tick(10.0)
	Bd.add(G.PLAYER, h1.rec, r1.rec, -1.0)
	Bd.tick(300.0 * 4)
	ok["bond_decays_to_neutral"] = absf(Bd.get_val(G.PLAYER, h1.rec, r1.rec)) < absf(before_bond - 1.0) or Bd.get_val(G.PLAYER, h1.rec, r1.rec) == 0.0
	var snap: float = Bd.get_val(G.PLAYER, h1.rec, h2.rec)
	Bd.on_undeserved_praise(G.PLAYER, h1.rec)
	ok["undeserved_praise_sours"] = Bd.get_val(G.PLAYER, h1.rec, h2.rec) < snap
	ok["bond_line"] = Bd.line(G.PLAYER, h1) != "" or Bd.get_val(G.PLAYER, h1.rec, h2.rec) < Bd.CLOSE_AT
	# --- #93d: bond effects, Bring together, going over, recap section ---
	var stub_src := GDScript.new()
	stub_src.source_code = "extends Node3D\nvar alive := true\n"
	stub_src.reload()
	var stubs := []
	for q in [h1, h2, r1]:
		var st = stub_src.new()
		q.members = [st]
		stubs.append(st)
		main.add_child(st)
	stubs[0].position = Vector3(0, 0, 0)
	stubs[1].position = Vector3(10, 0, 0)
	stubs[2].position = Vector3(300, 0, 0)
	Bd.reset()
	Bd.add(G.PLAYER, h1.rec, h2.rec, 6.0)    # Close (clamped to +3)
	Bd.add(G.PLAYER, h1.rec, r1.rec, -6.0)   # Rival
	Bd.add(G.PLAYER, h2.rec, r1.rec, -6.0)
	G.time += 2.0
	ok["near_close_morale"] = is_equal_approx(Bd.morale_for(h1), Bd.NEAR_MORALE) and Bd.cohesion(h1) == 0.0 and Bd.support_delay(h1)[0] == 0.0
	ok["close_support_faster"] = is_equal_approx(Bd.support_cooldown_scale(h1), Bd.CLOSE_COOLDOWN)
	stubs[2].position = Vector3(20, 0, 0)
	G.time += 2.0
	ok["rival_cohesion"] = Bd.cohesion(h1) == Bd.RIVAL_COHESION and Bd.morale_for(h1) == 0.0
	ok["rival_support_delay"] = Bd.support_delay(h1)[0] == Bd.RIVAL_DELAY and Bd.support_delay(h1)[1] == r1
	# the request is late, not refused: held now, goes out after the delay
	h1._support_quiet = {}
	h1._pending_support = {}
	ok["request_held"] = h1.request_support("test", 5) == 0 and not h1._pending_support.is_empty() and not h1._support_quiet.has("test")
	G.time += Bd.RIVAL_DELAY + 1.0
	h1._conscience_think(0.1)
	ok["request_goes_out_late"] = h1._pending_support.is_empty() and h1._support_quiet.has("test")
	var enemy_far = bsq[3]   # other team: no neighbours
	ok["team_only_effects"] = Bd.morale_for(enemy_far) == 0.0 and Bd.cohesion(enemy_far) == 0.0
	# Bring together: +1 on the worst bond, free, once per pair per cooldown
	var rv0: float = Bd.get_val(G.PLAYER, h1.rec, r1.rec)
	var met = Bd.bring_together(h1)
	ok["bring_together_plus_one"] = met != null and is_equal_approx(Bd.get_val(G.PLAYER, h1.rec, met.rec), (rv0 if met == r1 else Bd.get_val(G.PLAYER, h1.rec, met.rec)) + (Bd.TOGETHER_GAIN if met == r1 else 0.0))
	var met2 = Bd.bring_together(h1)
	ok["bring_together_cooldown"] = met2 != met
	G.time += Bd.TOGETHER_COOLDOWN + 1.0
	ok["bring_together_again_later"] = Bd.bring_together(h1) != null
	# switch off = no neighbour effects
	feats.FORCED_OFF.append("officer_conscience")
	G.time += 2.0
	ok["bond_effects_off"] = Bd.morale_for(h1) == 0.0 and Bd.cohesion(h1) == 0.0 and Bd.bring_together(h1) == null
	feats.FORCED_OFF.remove_at(feats.FORCED_OFF.find("officer_conscience"))
	for st in stubs:
		st.queue_free()
	for q in [h1, h2, r1]:
		q.members = []
	# going over: reputation on, 3+ units, the other side's record fits his leaning
	var C2 = G.Conscience
	C2.rep_force = 0
	C2.parts[G.ENEMY]["humanity"] = 10
	ok["over_needs_reputation"] = not Df.can_go_over(G.PLAYER, h1.rec, 4)
	C2.rep_force = 1
	ok["over_humane_to_kinder"] = Df.can_go_over(G.PLAYER, h1.rec, 4)
	ok["over_needs_units"] = not Df.can_go_over(G.PLAYER, h1.rec, 2)
	ok["over_ruthless_not_to_kinder"] = not Df.can_go_over(G.PLAYER, r1.rec, 4)
	ok["over_not_to_worse_side"] = not Df.can_go_over(G.ENEMY, bsq[3].rec, 4)
	var units_before: Array = G.units.duplicate()
	var crew := []
	for i in 4:
		crew.append(main.spawn_unit("trooper", G.PLAYER, Vector3(60 + i, 0, 60)))
	h1.members = crew
	h1.rec["stage"] = 3
	G.time = 900.0
	var en0 := 0
	for u in G.units:
		if is_instance_valid(u) and u.team == G.ENEMY and u.kind == "trooper":
			en0 += 1
	var way: String = Df.leave(G.PLAYER, h1, 0.3)
	var en1 := 0
	for u in G.units:
		if is_instance_valid(u) and u.team == G.ENEMY and u.kind == "trooper":
			en1 += 1
	ok["went_over_way"] = way == "went over" and Df.over_count[G.PLAYER] == 1 and Df.count[G.PLAYER] >= 1
	ok["went_over_units_cross"] = en1 - en0 == Df.OVER_MAX_UNITS or en1 - en0 >= 1
	ok["over_lab_counts"] = Bd.pair_counts(G.PLAYER).size() == 2
	ok["recap_officers"] = G.Recap.officers_section().contains("## Officers") and G.Recap.officers_section().contains("went over")
	C2.rep_force = -1
	C2.parts[G.ENEMY]["humanity"] = 0
	for u in G.units.duplicate():   # the test's own troopers (and any that crossed over): remove cleanly
		if is_instance_valid(u) and not units_before.has(u):
			G.units.erase(u)
			if u.squad != null:
				u.squad.remove(u)
			u.queue_free()
	for q in G.squads[G.PLAYER] + G.squads[G.ENEMY]:
		q.members = q.members.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion())
	h1.members = []
	Df.reset()
	Bd.reset()
	h1.rec["stage"] = 0
	# defection: needs the Considering stage, the stay time, 3 minutes, no truce, and the cooldown
	h1.rec["stage"] = 3
	G.time = 100.0
	ok["no_defect_first_3min"] = not Df.allowed(G.PLAYER)
	G.time = 400.0
	G.Truce.active = true
	ok["no_defect_in_truce"] = not Df.allowed(G.PLAYER)
	G.Truce.active = false
	ok["allowed_later"] = Df.allowed(G.PLAYER)
	var old_name: String = h1.officer
	ok["quit_way"] = Df.leave(G.PLAYER, h1, 0.9) == "quit"
	ok["replacement_new_name"] = int(h1.rec["num"]) >= 100 and int(h1.rec["stage"]) == 0 and float(h1.rec["trust"]) == 40.0
	ok["cooldown_blocks"] = not Df.allowed(G.PLAYER) and Df.allowed(G.ENEMY)
	G.time += Df.COOLDOWN + 1.0
	ok["cooldown_ends"] = Df.allowed(G.PLAYER)
	ok["defect_logged"] = Df.count[G.PLAYER] == 1 and Df.log.size() == 1 and Df.log[0]["how"] == "quit"
	# tick does nothing without the Considering stage (no surprise defection)
	Df.reset()
	for i in 60:
		Df.tick(10.0)
		G.time += 10.0
	ok["no_stage_no_defection"] = Df.count[0] == 0 and Df.count[1] == 0
	# AI team uses the same path
	bsq[3].rec["stage"] = 3
	ok["ai_same_path"] = Df.leave(G.ENEMY, bsq[3], 0.9) == "quit" and Df.count[G.ENEMY] == 1
	# switch off = no defection allowed
	feats.FORCED_OFF.append("officer_conscience")
	Df.reset()
	ok["off_no_defection"] = not Df.allowed(G.PLAYER)
	feats.FORCED_OFF.remove_at(feats.FORCED_OFF.find("officer_conscience"))
	Bd.reset()
	Df.reset()
	# #93e: a Close partner steadies a troubled officer; a Rival does not; pool unchanged without reputation
	var ba: Dictionary = O.make(1)
	var bb: Dictionary = O.make(2)
	var bc: Dictionary = O.make(3)
	Bd.reset()
	Bd.add(G.PLAYER, ba, bb, 3.0)
	Bd.add(G.PLAYER, ba, bc, -3.0)
	var t0: float = ba["trust"]
	Bd._share_burden(G.PLAYER, [[ba, -1], [bb, 1]])
	ok["burden_close_helps"] = float(ba["trust"]) > t0
	var t1: float = ba["trust"]
	Bd._share_burden(G.PLAYER, [[ba, -1], [bc, 1]])
	ok["burden_rival_no_help"] = is_equal_approx(float(ba["trust"]), t1)
	ok["pool_unchanged_off"] = Df.pool_number(G.PLAYER, 107) == 107
	# #93f slice 6 with a stubbed campaign record: very humane -> mostly Humane applicants, very harsh -> mostly Ruthless;
	# the AI side never changes.
	var cp_old: String = C.campaign_path
	C.campaign_path = "user://conscience_pool_test.json"
	C.rep_force = 1
	var stub_total := func(h: int) -> void:
		var f := FileAccess.open(C.campaign_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"levels": {"1": {"humanity": h, "integrity": 0, "care": 0}}}))
		f.close()
	var tally := func() -> Dictionary:
		var c := {"Humane": 0, "Pragmatic": 0, "Ruthless": 0}
		for i in 60:
			c[O.make(Df.pool_number(G.PLAYER, 100 + i * 12))["leaning"]] += 1
		return c
	stub_total.call(15)
	var kind: Dictionary = tally.call()
	stub_total.call(-15)
	var harsh: Dictionary = tally.call()
	ok["pool_humane_record"] = kind["Humane"] > kind["Ruthless"] + 10
	ok["pool_harsh_record"] = harsh["Ruthless"] > harsh["Humane"] + 10
	ok["pool_ai_unchanged"] = Df.pool_number(1 - G.PLAYER, 107) == 107
	DirAccess.remove_absolute(C.campaign_path)
	C.campaign_path = cp_old
	C.rep_force = -1
	Bd.reset()
	# older records without a leaning are ignored
	ok["old_rec"] = O.judge({"traits": []}, "snipe_medic", "humanity", -1, false) == 0
	G.squads = saved
	C.reset()
	C.force_mode = -1
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("OFFICERCONSCIENCE %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
