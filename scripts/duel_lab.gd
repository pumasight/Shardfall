# Shardfall - GPL-3.0-or-later
extends RefCounted
## Balance lab (#178): SHARDFALL_TEST=duel plays cost-matched unit-vs-unit fights on open ground, no bases.
## Env: DUEL_KINDS="trooper tank ..." DUEL_BUDGET=1200 DUEL_REPS=6 DUEL_HILL=0|1 (side A stands on a hill) DUEL_OUT=file.tsv
## One row per pair: kind_a kind_b n_a n_b wins_a wins_b draws mean_survivor_hp_share. Team A = PLAYER, B = ENEMY.
var main
var kinds: Array = []
var budget := 1200.0
var reps := 6
var pairs: Array = []
var pi := 0
var rep := 0
var phase := 0   # 0 = need to set up a game, 1 = fighting
var t0 := 0.0
var a: Array = []
var b: Array = []
var res := {}    # pair index -> [wa, wb, draw, hp_share_sum]
var out := ""
var hill := false
const LIMIT := 90.0


func _init(m) -> void:
	main = m
	G.seed_game(int(OS.get_environment("SEED") if OS.get_environment("SEED") != "" else "1"))
	var ks := OS.get_environment("DUEL_KINDS")
	kinds = (ks if ks != "" else "trooper rocket tank buggy mortar sniper hunter").split(" ", false)
	budget = float(OS.get_environment("DUEL_BUDGET") if OS.get_environment("DUEL_BUDGET") != "" else "1200")
	reps = int(OS.get_environment("DUEL_REPS") if OS.get_environment("DUEL_REPS") != "" else "6")
	hill = OS.get_environment("DUEL_HILL") == "1"
	out = OS.get_environment("DUEL_OUT")
	for i in kinds.size():
		for j in range(i if OS.get_environment("DUEL_MIRROR") == "1" else i + 1, kinds.size()):
			if OS.get_environment("DUEL_MIRROR") == "1" and j != i:
				continue
			pairs.append([kinds[i], kinds[j]])
	G.sim_speed = 3.0


func _clear() -> void:
	for u in G.units.duplicate():
		if is_instance_valid(u) and u.alive:
			u.die()


func _squad(kind: String, team: int, c: Vector3, dirx: float, n: int) -> Array:
	var us: Array = []
	for i in n:
		var p := c + Vector3(0.0, 0.0, (i - n / 2.0) * 2.4 + G.grng.randf_range(-0.5, 0.5))
		var u = main.spawn_unit(kind, team, p)
		u.visible = true
		us.append(u)
	return us


func _alive(us: Array) -> Array:
	return us.filter(func(u): return is_instance_valid(u) and u.alive)


func _hp(us: Array) -> float:
	var s := 0.0
	for u in _alive(us):
		s += u.hp / u.max_hp
	return s


func tick(_delta: float) -> bool:
	if pi >= pairs.size():
		_finish()
		return true
	var pr: Array = pairs[pi]
	if phase == 0:
		_clear()
		var c := Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
		if hill:
			G.set_level(Vector2i(int(c.x / G.CELL) - 6, int(c.z / G.CELL) - 6), Vector2i(8, 12), 2)
		var gap := 7.0
		var na := maxi(1, roundi(budget / float(G.UNITS[pr[0]]["cost"])))
		var nb := maxi(1, roundi(budget / float(G.UNITS[pr[1]]["cost"])))
		# Alternate which side is on the left so any map bias cancels.
		a = _squad(pr[0], G.PLAYER, c - Vector3(gap, 0, 0), 1.0, na)
		b = _squad(pr[1], G.ENEMY, c + Vector3(gap + 8.0, 0, 0), -1.0, nb)
		for u in a:
			u.position.x = c.x - gap
		for u in b:
			u.position.x = c.x + gap + (4.0 if hill else 0.0)
		G.issue(G.PLAYER, {"type": "amove", "units": a, "pos": c + Vector3(gap + 6.0, 0, 0), "sim": true})
		G.issue(G.ENEMY, {"type": "amove", "units": b, "pos": c - Vector3(gap + 6.0, 0, 0), "sim": true})
		t0 = G.time
		phase = 1
		return false
	var la := _alive(a)
	var lb := _alive(b)
	if la.is_empty() or lb.is_empty() or G.time - t0 > LIMIT:
		var r: Array = res.get(pi, [0, 0, 0, 0.0])
		if la.is_empty() and lb.is_empty():
			r[2] += 1
		elif lb.is_empty():
			r[0] += 1
			r[3] += _hp(a) / float(a.size())
		elif la.is_empty():
			r[1] += 1
			r[3] -= _hp(b) / float(b.size())
		else:
			r[2] += 1
			print("DUEL draw %s x%d hp %.1f vs %s x%d hp %.1f, gap %.1f" % [pairs[pi][0], la.size(), _hp(a), pairs[pi][1], lb.size(), _hp(b), la[0].position.distance_to(lb[0].position)])
		res[pi] = r
		phase = 0
		rep += 1
		if rep >= reps:
			rep = 0
			pi += 1
	return false


func _finish() -> void:
	var lines: Array = ["kind_a\tkind_b\twins_a\twins_b\tdraws\tmean_margin"]
	for i in pairs.size():
		var r: Array = res.get(i, [0, 0, 0, 0.0])
		lines.append("%s\t%s\t%d\t%d\t%d\t%.2f" % [pairs[i][0], pairs[i][1], r[0], r[1], r[2], r[3] / maxf(1.0, r[0] + r[1])])
	for l in lines:
		print("DUEL ", l)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
