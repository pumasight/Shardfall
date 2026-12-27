# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officersauto: officers 4-10 choose their own jobs from the battle (docs/design/OFFICERS-6-10.md);
# the first three wait, and a job the player gave is never touched until Enter.
extends "res://scripts/tests/test_base.gd"

var st
var hq
var fourth
var first


func _secs(n: int) -> void:
	for i in n:
		G.time += 1.0
		G.rebuild_hash()
		st.lead._t = 1.0
		st.lead.think(0.0, st)


func _foes(n: int, at: Vector3) -> Array:
	var out: Array = []
	for i in n:
		var f = main.spawn_unit("tank", G.ENEMY, at + Vector3((i % 4) * 3.0, 0.0, (i / 4) * 3.0))
		f.visible = true
		out.append(f)
	return out


## Four full squads by hand; everyone else on the player's side is removed from the count.
func _setup() -> void:
	for team in 2:
		for u in G.units_of(team):
			if u.weapon != "":
				u.alive = false
	G.squads[G.PLAYER] = []
	for i in 4:
		var sq = G._new_squad(G.PLAYER)
		for k in 3:
			var u = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0 + k * 2.0, 0.0, 6.0 + i * 2.0))
			if u.squad != null:
				u.squad.remove(u)
			sq.add(u)
	first = G.squads[G.PLAYER][0]
	fourth = G.squads[G.PLAYER][3]


func _reset_job() -> void:
	for m in fourth.living():
		m.target = null
		m.order = "idle"
	fourth.give_back()
	fourth.auto_t = -INF


func tick(_delta: float) -> void:
	st = G.staff[G.PLAYER]
	hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var was_truce: bool = G.Truce.active
	G.Truce.active = false
	_setup()
	var res := {}
	var base = G.nearest_building(G.ENEMY, "hq", hq.position)
	for b in G.buildings_of(G.ENEMY):
		b.seen = b == base

	# quiet: the fourth moves up, the first three stay
	_secs(9)
	res["steady"] = fourth.auto_job == "free"
	_secs(3)
	var want: Vector3 = hq.position.lerp(base.position, 0.4)
	res["quiet"] = fourth.auto_job == "forward" and (fourth.hold_pos.distance_to(want) <= 8.0 or G.level_at(fourth.hold_pos) > 0) \
		and fourth.hold_pos.distance_to(base.position) >= hq.position.distance_to(base.position) * 0.5
	res["wait"] = G.squads[G.PLAYER].slice(0, 3).all(func(q): return q.role in ["defense", "escort"] and q.auto_job == "free")

	# limit: a bigger army inside the minute changes nothing, after it the squad goes for high ground
	var foes: Array = _foes(30, base.position + Vector3(6.0, 0.0, 6.0))
	_secs(20)
	res["limit"] = fourth.auto_job == "forward"
	_secs(45)
	res["high"] = fourth.auto_job == "high" and fourth.holding or fourth.role == "highground"
	for f in foes:
		f.visible = false
	_reset_job()
	_secs(12)
	res["fog"] = fourth.auto_job == "forward"   # an army nobody sees gives nothing away

	# flicker: seen for five seconds only
	_reset_job()
	_secs(12)
	fourth.auto_t = -INF
	for f in foes:
		f.visible = true
	_secs(5)
	for f in foes:
		f.visible = false
	_secs(12)
	res["flicker"] = fourth.auto_job == "forward"

	# mine: the player's own hold and role are left alone until Enter
	fourth.hold(hq.position + Vector3(20.0, 0.0, 0.0))
	_secs(80)
	res["mine"] = fourth.auto_job == "" and fourth.hold_pos == hq.position + Vector3(20.0, 0.0, 0.0)
	fourth.cycle_role()
	var r: String = fourth.role
	_secs(80)
	res["role"] = fourth.role == r and r != "none"
	fourth.set_role("none")
	_reset_job()
	_secs(12)
	res["enter"] = fourth.auto_job == "forward"

	# post: a push from an officer's own hill, then back to it, still his own job
	fourth.set_role("highground")
	fourth.auto_job = "high"
	fourth.remember_post()
	fourth.order_from_player()
	fourth.return_to_post()
	res["post"] = fourth.auto_job == "high" and fourth.role == "highground"
	fourth.set_role("none")

	# escort: a harvester that was hit
	var harv = main.spawn_unit("harvester", G.PLAYER, hq.position + Vector3(-20.0, 0.0, 12.0))
	_reset_job()
	harv.hurt_t = 3.0
	_secs(12)
	res["escort"] = fourth.auto_job == "escort" and fourth.role == "escort" and fourth.escort_pref == harv
	harv.hurt_t = 0.0
	st.lead.auto._hits.clear()

	# an escort called to the base stays with that until the base is safe
	harv.position = Vector3(hq.position.x, 0.0, hq.position.z - 90.0)   # far from the base and from any enemy
	var thief: Array = _foes(1, hq.position + Vector3(-10.0, 0.0, 0.0))
	for m in fourth.living():
		m.order = "idle"
		m.target = null
	_secs(1)
	fourth._role_think(5.0)
	res["called_escort"] = st.lead.called.has(fourth) and not fourth.holding
	thief[0].alive = false
	harv.position = hq.position + Vector3(-20.0, 0.0, 12.0)
	_secs(10)

	# front: the nearest known enemy building changes, so the forward post moves (after the minute)
	st.lead.auto._hits.clear()
	_reset_job()
	_secs(12)
	var old_post: Vector3 = fourth.hold_pos
	base.seen = false
	_secs(75)
	res["front"] = fourth.auto_job == "forward" and (fourth.hold_pos != old_post or base.position.distance_to(Vector3(G.MAP, 0.0, G.MAP) * 0.5) <= 30.0)
	base.seen = true
	harv.hurt_t = 3.0
	fourth.auto_t = -INF
	_secs(12)
	harv.hurt_t = 0.0
	st.lead.auto._hits.clear()

	# attacked: a marching officer is called to the base at once
	_reset_job()
	_secs(28)
	for m in fourth.living():
		m.order = "move"
	var raider: Array = _foes(1, hq.position + Vector3(-10.0, 0.0, 0.0))
	_secs(1)
	res["attacked"] = st.lead.called.has(fourth) and fourth.living().all(func(m): return m.order == "amove")
	raider[0].alive = false
	for m in fourth.living():
		m.order = "idle"
	_secs(10)
	res["returned"] = st.lead.called.is_empty() and fourth.auto_job == "forward"

	# lost: no harvester, no known enemy building
	harv.alive = false
	for b in G.buildings_of(G.ENEMY):
		b.seen = false
	_reset_job()
	_secs(12)
	res["lost"] = fourth.auto_job == "forward"

	# loaded in the middle of a call-out: on a forward job but not standing anywhere, so he is sent again
	fourth.holding = false
	fourth.auto_t = -INF
	_secs(12)
	res["stranded"] = fourth.auto_job == "forward" and fourth.holding

	# a harvester under fire is answered at once, even just after a march
	var harv2 = main.spawn_unit("harvester", G.PLAYER, hq.position + Vector3(-20.0, 0.0, 12.0))
	fourth.auto_t = G.time
	harv2.hurt_t = 3.0
	_secs(2)
	res["quick_escort"] = fourth.auto_job == "escort" and fourth.escort_pref == harv2
	harv2.alive = false
	st.lead.auto._hits.clear()

	# one of the first three on harvester guard, called to the base: his guard duty waits
	first.set_role("escort")
	first.auto_job = "free"
	first.holding = false
	st.lead.called[first] = {"holding": false, "pos": hq.position, "defend": null, "auto": "free"}
	first._role_think(5.0)
	res["called_first"] = not first.holding
	st.lead.called.clear()

	# a push the player ordered is not turned into a hold when it meets the enemy
	first.set_role("none")
	first.holding = false
	first.defend_b = null
	first.order_from_player()
	first.post = {}
	var wall: Array = _foes(1, first._centre() + Vector3(6.0, 0.0, 0.0))
	G.rebuild_hash()
	st.pending = {}
	st._t = 100.0
	st.think(0.0)
	res["push_goes_on"] = first.yours and not first.holding
	wall[0].alive = false

	# squad members are their officer's business, not the idle reminder's
	var man = first.living()[0]
	man.order = "idle"
	man.last_order_t = -1000.0
	res["not_idle_watch"] = not main.idle_watch.is_idle(man)

	# a plain move means stay there; a push means come back to the post afterwards
	first.hold(first._centre())
	var there: Vector3 = first._centre() + Vector3(12.0, 0.0, 0.0)
	G.issue(G.PLAYER, {"type": "amove", "units": [first.leader], "pos": there})
	res["push_returns"] = not first.post.is_empty()
	G.issue(G.PLAYER, {"type": "move", "units": [first.leader], "pos": there})
	res["move_stays"] = first.post.is_empty() and first.yours

	# ordering one man takes him alone; the officer keeps his job. Ordering most of the men, or him, takes the squad
	fourth.yours = false
	fourth.auto_job = "forward"
	var one = fourth.living().filter(func(m): return m != fourth.leader)[0]
	G.issue(G.PLAYER, {"type": "move", "units": [one], "pos": there})
	res["one_man"] = fourth.auto_job == "forward" and not fourth.yours and one.squad != fourth
	G.issue(G.PLAYER, {"type": "move", "units": [fourth.leader], "pos": there})
	res["his_officer"] = fourth.auto_job == "" and fourth.yours

	G.Truce.active = was_truce
	var ok: bool = res.values().all(func(v): return v)
	print("officersauto: %s" % res)
	print("officersauto: PASS" if ok else "officersauto: FAIL")
	main.end_test()
