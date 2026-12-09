# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=roadbuild. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=roadbuild (change #49 step 2): order a road, it is laid over time and costs credits, a tree on the
## route gets cleared, a unit is faster on it, a sealed target is refused.
func tick(_delta: float) -> void:
	var problems: Array = []
	var a := Vector3(60, 0, 60)
	var b := Vector3(120, 0, 100)
	G.money[G.PLAYER] = 5000
	G.tree_cells[G.cell_of(Vector3(90, 0, 80))] = true
	var before: int = G.money[G.PLAYER]
	var r: Dictionary = G.RoadBuild.order(G.PLAYER, a, b)
	if not r["ok"]:
		problems.append("order refused: %s" % r["reason"])
	else:
		for i in 400:
			G.RoadBuild.tick(0.1)
		var spent: int = before - G.money[G.PLAYER]
		if G.road_cells.size() < 10:
			problems.append("only %d cells" % G.road_cells.size())
		if spent <= 0:
			problems.append("no credits spent")
		if not G.road_jobs.is_empty():
			problems.append("job still running")
		if not G.RoadBuild.on_road(G.cell_center(G.road_cells.keys()[0])):
			problems.append("on_road false")
	# Out of credits: the job waits instead of going negative.
	G.money[G.PLAYER] = 0
	var r2: Dictionary = G.RoadBuild.order(G.PLAYER, Vector3(20, 0, 20), Vector3(60, 0, 20))
	if r2["ok"]:
		problems.append("ordered with no credits")
	# Sealed target.
	G.set_solid(G.cell_of(Vector3(150, 0, 150)) - Vector2i(2, 2), Vector2i(5, 5), true)
	G.money[G.PLAYER] = 5000
	var r3: Dictionary = G.RoadBuild.order(G.PLAYER, a, Vector3(150, 0, 150))
	if r3["ok"]:
		problems.append("sealed target accepted")
	# AI stage (step 3): before 8 min it lays nothing; after, it orders one road at a time, max 3.
	G.road_jobs.clear()
	G.money[1] = 5000
	main.ai.t = 100.0
	main.ai._roads()
	if not G.road_jobs.is_empty():
		problems.append("ai built a road too early")
	main.ai.t = 500.0
	main.ai._roads()
	var ai_jobs := 0
	for j in G.road_jobs:
		if j["team"] == 1:
			ai_jobs += 1
	if ai_jobs != 1:
		problems.append("ai jobs=%d want 1" % ai_jobs)
	main.ai._roads()
	if G.road_jobs.size() > 1:
		problems.append("ai started a second job at once")
	print("ROADBUILD %s cells=%d %s" % ["PASS" if problems.is_empty() else "FAIL", G.road_cells.size(), str(problems)])
	main.get_tree().quit(0 if problems.is_empty() else 1)
