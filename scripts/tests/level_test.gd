# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=level. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Hills = preload("res://scripts/hills.gd")

func _init() -> void:
	falls_through = true


## SHARDFALL_TEST=level (change #23): three tanks shelling a ridge open it after about LEVEL_SECONDS; a lone tank
## or ten troopers do nothing; with the tanks killed halfway the ridge stops and regrows; a pinned ridge never falls.
## Steps the rules by hand (no frames between), so it is fast and exact.
func tick(_delta: float) -> void:
	var bad: Array = []
	if G.hills.size() < 3:
		print("LEVEL FAIL: need plateaus (got %d)" % G.hills.size())
		main.get_tree().quit()
		return
	var L = G.Levelling
	var crew := func(p: Dictionary, kind: String, n: int) -> Array:
		var out: Array = []
		var at: Vector3 = G.cell_center(p["hill"])
		for i in n:
			var u = main.spawn_unit(kind, G.PLAYER, at + Vector3(0, 0, -(G.CELL * Hills.RING + 8.0)) + Vector3(i * 2.0, 0, 0))
			u.order = "idle"
			u.level_job = p
			out.append(u)
		return out
	var spin := func(secs: float, units: Array) -> void:
		var home: Array = []
		for u in units:
			home.append(u.position)
		for i in int(secs / 0.5):
			G.time += 0.5
			for k in units.size():
				if units[k].alive:
					units[k].position = home[k]
					units[k].order = "idle"
					units[k].target = null
			L.tick(0.5)
	# 1. three tanks level the first ridge in 60..140 s, and the breach is open ground.
	var p1: Dictionary = G.hills[0]
	var ring_closed: int = p1["ring"].filter(func(c): return not G.is_open(c)).size()
	var tanks: Array = crew.call(p1, "tank", 3)
	var t0: float = G.time
	var wrecks0: int = G.crystals.filter(func(c): return c.is_wreck).size()
	spin.call(60.0, tanks)
	var mid: float = p1["integrity"]
	if not (mid < 100.0 and mid > 0.0):
		bad.append("after 60 s integrity should be partial (got %.0f)" % mid)
	spin.call(100.0, tanks)
	var took: float = G.time - t0
	var opened: int = p1.get("opened", []).size()
	print("LEVEL ridge1 stage=%d took<=%.0fs opened_cells=%d closed_before=%d" % [L.stage(p1), took, opened, ring_closed])
	if L.stage(p1) != 3 or opened < 2:
		bad.append("ridge 1 not levelled by 160 s")
	for c in p1.get("opened", []):
		if not G.is_open(c) or G.terrain_level.get(c, -1) != Hills.RAMP_LEVEL:
			bad.append("breach cell not open ground")
			break
	if G.crystals.filter(func(c): return c.is_wreck).size() <= wrecks0:
		bad.append("no ore rubble left")
	# the time to fall must be inside the tuned window (60-140 s)
	var fell_at := -1.0
	var p2: Dictionary = G.hills[1]
	var tanks2: Array = crew.call(p2, "tank", 3)
	var t1: float = G.time
	for i in 400:
		spin.call(0.5, tanks2)
		if L.stage(p2) == 3:
			fell_at = G.time - t1
			break
	print("LEVEL ridge2 fell after %.0f s with 3 tanks" % fell_at)
	if fell_at < 60.0 or fell_at > 140.0:
		bad.append("fall time %.0f s outside 60-140" % fell_at)
	# 2. interrupted: kill the tanks halfway, it stops and regrows
	var p3: Dictionary = G.hills[2]
	var tanks3: Array = crew.call(p3, "tank", 3)
	spin.call(40.0, tanks3)
	var half: float = p3["integrity"]
	for u in tanks3:
		u.die()
	spin.call(30.0, [])
	var after: float = p3["integrity"]
	print("LEVEL interrupted: integrity %.0f -> %.0f after the tanks died" % [half, after])
	if not (half < 100.0 and after > half and after < 100.0 and L.stage(p3) < 3):
		bad.append("interrupted ridge should regrow slowly")
	# 3. too little firepower: one tank or ten troopers do nothing
	for p in G.hills.slice(3):
		var one: Array = crew.call(p, "tank", 1) + crew.call(p, "trooper", 10)
		spin.call(60.0, one)
		if p["integrity"] < 100.0:
			bad.append("weak force made progress")
		break
	# 4. pinned ridge never falls
	if G.hills.size() > 3:
		var p4: Dictionary = G.hills[G.hills.size() - 1]
		p4["levelable"] = false
		var big: Array = crew.call(p4, "tank", 6)
		spin.call(200.0, big)
		if p4["integrity"] < 100.0 or L.stage(p4) == 3:
			bad.append("pinned ridge fell")
	print("LEVEL: %s %s" % ["PASS" if bad.is_empty() else "FAIL", "; ".join(bad)])
	main.get_tree().quit()
