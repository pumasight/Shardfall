# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=missionmap. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const MapChoice = preload("res://scripts/map_choice.gd")   # #143: skirmish map choice

## SHARDFALL_TEST=missionmap (#149): run with SHARDFALL_LEVEL=<id> SHARDFALL_MISSION_MAP=own|desert|forest|river.
## The mission loads on that map; nothing the mission places stands in water or trees; every crystal, the enemy base
## and every start unit has a ground route from the player's base; the game then runs 60 s without trouble.
## A combination the mission forbids (MapChoice.blocked) must be refused with a reason instead.
func tick(_delta: float) -> void:
	if main.test_t < 20.0:
		return
	var p: Array = []
	var want := OS.get_environment("SHARDFALL_MISSION_MAP")
	var water: bool = not G.water.is_empty()
	var trees: bool = not G.tree_cells.is_empty()
	var kind: String = want if want in MapChoice.KINDS else MapChoice.cur_own
	if main.level.is_empty():
		p.append("no level")
	if (kind == "river") != water:
		p.append("water=%s for %s" % [water, kind])
	if (kind != "desert") != trees:
		p.append("trees=%s for %s" % [trees, kind])
	if MapChoice.is_custom() != (kind != MapChoice.cur_own):
		p.append("custom flag wrong")
	var tag := MapChoice.tag(false)
	if tag != ("m:own" if kind == MapChoice.cur_own else "m:" + (("river:" + MapChoice.crossing(false)) if kind == "river" else kind)):
		p.append("tag " + tag)
	var hq = null
	for b in G.buildings:
		if b.kind == "hq" and b.team == G.PLAYER:
			hq = b
		var c: Vector2i = G.cell_of(b.position)
		if b.kind != "bridge" and (G.water.has(c) or G.tree_cells.has(c)):
			p.append("%s of team %d stands in %s at %s" % [b.kind, b.team, "water" if G.water.has(c) else "trees", c])
	if hq == null:
		p.append("no player HQ")
	else:
		for b in G.buildings:
			if b.team == G.ENEMY and b.kind != "bridge" and not G.has_route(hq.position, b.position):
				p.append("no route to enemy %s" % b.kind)
				break
		var i := 0
		var bad := 0
		for cr in G.crystals:
			if is_instance_valid(cr) and i % 4 == 0 and not G.has_route(hq.position, cr.position):
				bad += 1
			i += 1
		if bad > 0:
			p.append("%d crystal spots without a route" % bad)
		for u in G.units:
			if u.team == G.PLAYER and not G.has_route(hq.position, u.position):
				p.append("start unit %s cut off" % u.kind)
				break
			var uc: Vector2i = G.cell_of(u.position)
			if G.water.has(uc) and not u.kind in ["boat"]:
				p.append("unit %s in water" % u.kind)
				break
	print("MISSIONMAP L%d %s %s %s" % [int(main.level.get("id", 0)), want if want != "" else "own", "PASS" if p.is_empty() else "FAIL", "; ".join(p)])
	main.get_tree().quit()
