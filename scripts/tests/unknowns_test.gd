# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=unknowns. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ENEMY_BASE := Vector2(157, 39)  # cell (78,19): exact cell mirror of PLAYER_BASE cell (17,76)
const PATH_COST_NA := 99.0
const PLAYER_BASE := Vector2(34, 152)

## SHARDFALL_TEST=unknowns SHARDFALL_MAP=forest (change #50): 3-5 territories, both bases and all fields still
## reachable by a safe road; a trooper outside is safe; one inside is warned, then killed; the cooldown holds;
## the kill reveals the territory (and raises its path cost); a sensor reveals another one; aerial scouts cannot
## see a canopied one; three mortar shells destroy one and the cost goes back to normal. Steps the rules by hand.
func tick(_delta: float) -> void:
	var bad: Array = []
	var us: Array = G.unknowns
	if us.size() < 3 or us.size() > 5:
		print("UNKNOWNS FAIL: %d territories (run with SHARDFALL_MAP=forest)" % us.size())
		main.get_tree().quit()
		return
	var open: PackedByteArray = main.forest_info["open"]
	var pb := G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))
	var eb := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
	var spots: Array = []
	for t in us:
		spots.append({"c": t["c"], "r": t["r"]})
	if not G.Unknowns.connected(open, G.N, spots, [pb, eb]):
		bad.append("bases not safely connected")
	var a: Dictionary = us[0]
	var r_m: float = a["r"] * G.CELL
	var spin := func(secs: float) -> void:
		for i in int(secs / 0.25):
			G.time += 0.25
			G.rebuild_hash()
			G.Unknowns.step()
	G.time = 100.0
	# 1. outside: safe
	var out_t = main.spawn_unit("trooper", G.PLAYER, a["pos"] + Vector3(r_m + 5.0, 0, 0))
	spin.call(10.0)
	if not out_t.alive:
		bad.append("unit outside was killed")
	out_t.die()
	# 2. inside: warned then killed; second one waits for the cooldown
	var t1 = main.spawn_unit("trooper", G.PLAYER, main._road_in(a, 0))
	var t2 = main.spawn_unit("trooper", G.PLAYER, main._road_in(a, 1))
	var known0: bool = a["known"][G.PLAYER]
	G.rebuild_hash()
	G.Unknowns.step()
	var warned: bool = a["warn"] >= 0.0
	if t1.alive == false or t2.alive == false:
		bad.append("struck without a warning")
	spin.call(2.0)
	var dead_after: int = int(not t1.alive) + int(not t2.alive)
	if not warned or dead_after != 1:
		bad.append("expected warning then exactly one kill (warned=%s dead=%d)" % [warned, dead_after])
	spin.call(4.0)
	if int(not t1.alive) + int(not t2.alive) != 1:
		bad.append("cooldown broken")
	spin.call(6.0)
	if int(not t1.alive) + int(not t2.alive) != 2:
		bad.append("second kill missing after cooldown (warn=%s next=%s time=%s d1=%.1f d2=%.1f alive=%s,%s r=%.1f)" % [a["warn"], a["next"], G.time, t1.position.distance_to(a["pos"]), t2.position.distance_to(a["pos"]), t1.alive, t2.alive, r_m])
	# 3. reveal by the kill, path cost
	var w: float = G.astar.get_point_weight_scale(a["c"]) if G.is_open(a["c"]) else PATH_COST_NA
	if known0 or not a["known"][G.PLAYER] or (G.is_open(a["c"]) and w < 2.0):
		bad.append("kill did not reveal (known0=%s)" % known0)
	# 4. sensor reveals another territory; aerial scout cannot see a canopied one
	var b: Dictionary = us[1]
	var c: Dictionary = us[2]
	c["canopied"] = true
	var air = main.spawn_unit("airscout", G.PLAYER, c["pos"] + Vector3(3, 0, 0))
	var sen = main.spawn_unit("sensor", G.PLAYER, b["pos"] + Vector3(r_m + 3.0, 0, 0))
	spin.call(1.0)
	if c["known"][G.PLAYER]:
		bad.append("air scout revealed a canopied territory")
	if not b["known"][G.PLAYER]:
		bad.append("sensor did not reveal")
	air.die()
	sen.die()
	# 5. mortar damage kills one; weights return to normal
	for i in 3:
		G.Unknowns.hit_at(a["pos"], 55.0)
	if a["alive"]:
		bad.append("territory survived 3 shells")
	if G.is_open(a["c"]) and G.astar.get_point_weight_scale(a["c"]) > 1.01:
		bad.append("path cost not restored")
	var t3 = main.spawn_unit("trooper", G.PLAYER, main._road_in(a, 0))
	spin.call(12.0)
	if not t3.alive:
		bad.append("dead territory still kills")
	print("UNKNOWNS %s territories=%d%s" % ["PASS" if bad.is_empty() else "FAIL", us.size(), "" if bad.is_empty() else " " + "; ".join(bad)])
	main.get_tree().quit()
