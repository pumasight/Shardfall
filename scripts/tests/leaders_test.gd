# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leaders. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## Job change #78 SHARDFALL_TEST=leaders: a 3-trooper squad with 6 foes close by is outnumbered, so its
## leader asks for support; the 2 idle reserve troopers nearby get an attack-move order; a second request
## inside the cooldown is refused.
func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var p := Vector3(60.0, 0.0, 60.0)
	for i in 3:
		G.join_squad(main.spawn_unit("trooper", G.PLAYER, p + Vector3(i * 1.5, 0.0, 0.0)))
	var sq = G.squads[G.PLAYER][0]
	var reserve: Array = []
	for i in 2:
		reserve.append(main.spawn_unit("trooper", G.PLAYER, p + Vector3(12.0 + i * 1.5, 0.0, 6.0)))
	for r in reserve:   # spawned units may join the nearby squad: these two are reserves
		if r.squad != null:
			r.squad.remove(r)
	for i in 6:
		main.spawn_unit("trooper", G.ENEMY, p + Vector3(6.0 + i * 1.0, 0.0, -6.0))
	G.rebuild_hash()   # the spatial hash is refreshed in the sim tick; this test runs before any tick
	sq.members = sq.living()
	# Slice 2/4: a Cautious squad withdraws too, with a longer cooldown than a Balanced one.
	var foe_c := Vector3(68.5, 0.0, 54.0)   # the six foes spawned above
	var before_d: float = sq._centre().distance_to(foe_c)
	sq.authority = 0
	sq._check_outnumbered(1.0)
	var caut_quiet: float = float(sq._support_quiet.get("pullback", 0.0)) - G.time
	var cautious_ok: bool = caut_quiet > 85.0 and sq.hold_pos.distance_to(foe_c) > before_d + 5.0
	# Job change #78 Y/N: the outnumbered squad now ASKS (reserves stay idle until Y or doctrine decides).
	var sent_ok: bool = reserve[0].order == "idle" and reserve[1].order == "idle" and G.staff[G.PLAYER].pending.get("kind", "") == "reinforce"
	var cooled: bool = sq.request_support("reinforcements") == 0
	sq._support_quiet.erase("pullback")
	sq.authority = 1
	sq._check_outnumbered(1.0)
	var bal_quiet: float = float(sq._support_quiet.get("pullback", 0.0)) - G.time
	var fell_back: bool = bal_quiet > 40.0 and bal_quiet < caut_quiet and sq.hold_pos.distance_to(foe_c) > before_d + 5.0
	# Job change #78 slice 5: the authority button cycles 0 -> 1 -> 2 -> 0 and sets the squad's authority.
	sq.authority = 0
	var cyc: Array = [sq.cycle_authority(), sq.cycle_authority(), sq.cycle_authority()]
	var wrap_ok: bool = cyc == [1, 2, 0] and sq.authority == 0 and sq.authority_name() == "Cautious"
	# Job change #78 slice 6: the pull-back writes a "Last decision" line the panel can show.
	var decided: bool = sq.last_decision.find("falling back") >= 0
	# Job change #78 slice 8: a Bold squad counter-attacks a foe group it outnumbers; the cooldown then blocks a repeat.
	sq.authority = 2
	sq._support_quiet.erase("counter")
	sq._counter_attack(foe_c, 2)
	var countered: bool = sq.last_decision.find("counter-attacking") >= 0 and sq.members.size() > 0 and sq.members[0].order != "idle"
	var counter_t1: float = float(sq._support_quiet.get("counter", 0.0))
	sq._counter_attack(foe_c, 2)
	countered = countered and float(sq._support_quiet.get("counter", 0.0)) == counter_t1
	# Job change #78 slice 7: the panel's "Go there" button centres the camera on the squad.
	var pnl = load("res://scripts/squadpanel.gd").new()
	pnl.main = main
	pnl.squad = sq
	main.cam.position = Vector3(0.0, 0.0, 0.0)
	pnl.go_there()
	var goto_ok: bool = main.cam.position.distance_to(sq._centre()) < 0.5
	pnl.free()
	# Job change #78 trait-weighted choices: a Bold leader counter-attacks one extra foe, a Careful one
	# gives up ground earlier, a steady leader gets neither bonus.
	sq.rec = {"traits": ["Bold", "Steady"]}
	var bold_slack: int = sq._counter_slack()
	var bold_early: bool = sq._pulls_back_early()
	sq.rec = {"traits": ["Careful", "Steady"]}
	var careful_early: bool = sq._pulls_back_early()
	var careful_slack: int = sq._counter_slack()
	sq.rec = {"traits": ["Steady", "Loyal"]}
	var steady_ok: bool = sq._counter_slack() == 0 and not sq._pulls_back_early()
	var traits_ok: bool = bold_slack == 1 and not bold_early and careful_early and careful_slack == 0 and steady_ok
	print("LEADER_TRAITS %s bold_slack=%d careful_early=%s steady_neutral=%s" % ["PASS" if traits_ok else "FAIL", bold_slack, careful_early, steady_ok])
	# Job change #78 medic request: a squad with a badly wounded trooper asks for a medic; with none in the
	# army the staff refuses (the decision says so), and a second request inside the cooldown is ignored.
	sq._support_quiet.erase("medic")
	var hurt_m = sq.members[0]
	var hp_was: float = hurt_m.hp
	hurt_m.hp = hurt_m.max_hp * 0.1
	sq._medic_t = 1.0
	sq._check_wounded(0.0)
	var medic_refused: bool = sq.last_decision.find("medic refused") >= 0 and sq._support_quiet.has("medic")
	var medic_t1: float = float(sq._support_quiet.get("medic", 0.0))
	sq._medic_t = 1.0
	sq._check_wounded(0.0)
	var medic_cooled: bool = float(sq._support_quiet.get("medic", 0.0)) == medic_t1
	hurt_m.hp = hp_was
	var medic_ok: bool = medic_refused and medic_cooled
	print("MEDIC_REQUEST %s refused=%s cooldown_held=%s" % ["PASS" if medic_ok else "FAIL", medic_refused, medic_cooled])
	# Job change #78 repair request: a squad with no badly hurt vehicle (or no War Factory) is refused with a
	# reason, and a second request inside the cooldown is ignored.
	sq._support_quiet.erase("repair")
	var rep_first: bool = sq.request_repair()
	var repair_refused: bool = not rep_first and sq.last_decision.find("repair refused") >= 0
	var repair_t1: float = float(sq._support_quiet.get("repair", 0.0))
	var rep_second: bool = sq.request_repair()
	var repair_cooled: bool = not rep_second and float(sq._support_quiet.get("repair", 0.0)) == repair_t1
	var repair_ok: bool = repair_refused and repair_cooled
	print("REPAIR_REQUEST %s refused=%s cooldown_held=%s decision=%s" % ["PASS" if repair_ok else "FAIL", repair_refused, repair_cooled, sq.last_decision])
	# Job change #78 artillery request: with no free mortar the outnumbered squad is refused with a reason,
	# and a second request inside the cooldown is ignored.
	sq._support_quiet.erase("artillery")
	var art_first: bool = sq.request_artillery(sq._centre(), 4)
	var artillery_refused: bool = not art_first and sq.last_decision.find("artillery refused") >= 0
	var art_t1: float = float(sq._support_quiet.get("artillery", 0.0))
	var art_second: bool = sq.request_artillery(sq._centre(), 4)
	var artillery_cooled: bool = not art_second and float(sq._support_quiet.get("artillery", 0.0)) == art_t1
	var artillery_ok: bool = artillery_refused and artillery_cooled
	print("ARTILLERY_REQUEST %s refused=%s cooldown_held=%s decision=%s" % ["PASS" if artillery_ok else "FAIL", artillery_refused, artillery_cooled, sq.last_decision])
	# Job change #78 Y/N: N refuses the reserves; a timeout hands the call to doctrine (Balanced = send).
	var yn_staff = G.staff[G.PLAYER]
	sq._support_quiet.erase("reinforcements")
	yn_staff.pending = {}
	var yn_ret: int = sq.request_support("reinforcements", 4)
	var yn_asked: bool = yn_ret == 0 and yn_staff.pending.get("kind", "") == "reinforce" and reserve[0].order == "idle"
	yn_staff.reject()
	var yn_rejected: bool = yn_staff.pending.is_empty() and reserve[0].order == "idle" and sq.last_decision.find("refused") >= 0
	sq._support_quiet.erase("reinforcements")
	yn_staff.pending = {}
	sq.request_support("reinforcements", 4)
	yn_staff.pending["doctrine_at"] = G.time - 1.0
	yn_staff.think(0.0)
	var yn_timeout: bool = yn_staff.pending.is_empty() and reserve[0].order != "idle" and sq.last_decision.find("doctrine") >= 0
	# Away mode (#75): the reserves question is answered at once by doctrine, with nothing pending.
	var away_was_on: bool = yn_staff.away.on
	var away_risk: String = yn_staff.risk
	sq._support_quiet.erase("reinforcements")
	yn_staff.pending = {}
	reserve[0].order = "idle"
	yn_staff.away.on = true
	yn_staff.risk = "normal"
	sq.request_support("reinforcements", 4)
	var away_answered: bool = yn_staff.pending.is_empty() and reserve[0].order != "idle" and sq.last_decision.find("away") >= 0
	yn_staff.away.on = away_was_on
	yn_staff.risk = away_risk
	yn_timeout = yn_timeout and away_answered
	var yn_ok: bool = yn_asked and yn_rejected and yn_timeout
	print("YN_PROMPT %s asked=%s rejected=%s doctrine_timeout=%s away_at_once=%s decision=%s" % ["PASS" if yn_ok else "FAIL", yn_asked, yn_rejected, yn_timeout, away_answered, sq.last_decision])
	var ok: bool = sent_ok and cooled and sq._support_quiet.has("reinforcements") and cautious_ok and fell_back and wrap_ok and decided and goto_ok and countered and traits_ok and medic_ok and repair_ok and artillery_ok and yn_ok
	print("LEADERS %s sent_ok=%s cooldown_refused=%s reserve_orders=%s,%s cautious_withdraws=%s cautious_cooldown=%.0f balanced_cooldown=%.0f authority_wrap=%s decision=%s goto=%s countered=%s" % ["PASS" if ok else "FAIL", sent_ok, cooled, reserve[0].order, reserve[1].order, cautious_ok, caut_quiet, bal_quiet, wrap_ok, sq.last_decision, goto_ok, countered])
	main.get_tree().quit()
