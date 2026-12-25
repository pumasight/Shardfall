# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=garrison. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #174 SHARDFALL_TEST=garrison: with a hill by the base, free men climb it (3 at most) while the base keeps
## its home guard; a man the player ordered is not taken and a later order ends a post; foes at the hill raise the
## "garrison is under attack" line and send help; when the garrison is gone the hill is "taken" and retaken; off switch.
func tick(_delta: float) -> void:
	G.Features._snap["states"]["officers_lead"] = "off"   # this check needs squads that wait for orders
	for u in G.units.duplicate():
		if u.team == G.PLAYER and (u.kind == "harvester" or u.weapon != ""):
			u.alive = false
			G.units.erase(u)
	G.HarvGuard.reset()
	G.HillGarrison.reset()
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var hc: Vector3 = base + Vector3(30.0, 0.0, 0.0)
	var hcell: Vector2i = G.cell_of(hc)
	G.hills = [{"hill": hcell, "field": hcell + Vector2i(10, 0), "top": [], "ramp": [], "ring": []}]
	var men: Array = []
	for i in 9:
		men.append(main.spawn_unit("trooper", G.PLAYER, base + Vector3(-6.0 + i * 2.0, 0.0, 8.0)))
	var ordered = men[8]
	G.issue(G.PLAYER, {"type": "move", "units": [ordered], "pos": ordered.position + Vector3(1.0, 0.0, 0.0)})
	var was_st = G.Features._snap.get("states", {}).get("hill_garrison", "auto")
	G.Features._snap["states"]["hill_garrison"] = "off"
	for i in 80:
		G.tick(0.1)
	var off_ok: bool = G.HillGarrison.posted_count == 0
	G.Features._snap["states"]["hill_garrison"] = "on"
	for i in 400:
		G.tick(0.1)
	var post: Array = G.HillGarrison.men_on(G.PLAYER, 0)
	var there: int = post.filter(func(u): return u.goal.distance_to(G.cell_center(hcell)) <= 8.0).size()   # units only walk with frames; the order is what counts
	for u in post:
		u.position = G.cell_center(hcell)   # ...so stand them on the hill for the attack checks
	var home_n := 0
	for u in G.units:
		if u.team == G.PLAYER and u.alive and u.weapon != "" and u.hill_post < 0 and u.position.distance_to(base) <= G.HarvGuard.HOME_RADIUS:
			home_n += 1
	var post_ok: bool = post.size() >= 1 and post.size() <= G.HillGarrison.GARRISON and there >= 1
	var home_ok: bool = home_n >= G.HarvGuard.MIN_HOME
	var order_ok: bool = ordered.hill_post < 0
	var said_ok: bool = G.HillGarrison.last_text.find("holds the") >= 0
	# a foe climbs the hill: message + help
	var foe = main.spawn_unit("trooper", G.ENEMY, G.cell_center(hcell) + Vector3(4.0, 0.0, 0.0))
	foe.max_hp = 9999.0
	foe.hp = 9999.0
	G.HillGarrison._alert = [{}, {}]
	G.rebuild_hash()
	for i in 40:
		G.tick(0.1)
	var alert_ok: bool = G.HillGarrison.last_text.find("under attack") >= 0
	# the garrison dies: "took the ridge"
	for u in G.HillGarrison.men_on(G.PLAYER, 0):
		u.alive = false
		G.units.erase(u)
	G.HillGarrison._alert = [{}, {}]
	G.rebuild_hash()
	for i in 40:
		G.tick(0.1)
	var took_ok: bool = G.HillGarrison.last_text.find("took the") >= 0
	# a player order ends a post
	var keep: Array = G.HillGarrison.men_on(G.PLAYER, 0)
	if keep.is_empty():
		keep = [men[0]]
		keep[0].hill_post = 0
	G.issue(G.PLAYER, {"type": "move", "units": [keep[0]], "pos": base})
	var clear_ok: bool = keep[0].hill_post < 0
	G.Features._snap["states"]["hill_garrison"] = was_st
	var ok: bool = off_ok and post_ok and home_ok and order_ok and said_ok and alert_ok and took_ok and clear_ok
	print("GARRISON %s off=%s posted=%d there=%d home=%d said=%s order=%s alert=%s took=%s clear=%s last='%s'" % ["PASS" if ok else "FAIL", off_ok, post.size(), there, home_n, said_ok, order_ok, alert_ok, took_ok, clear_ok, G.HillGarrison.last_text])
	main.end_test(0 if ok else 1)
