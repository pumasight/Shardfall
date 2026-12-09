# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=levelwin. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_LEVEL=1 or 2 with SHARDFALL_TEST=levelwin: L1 is won by earning 1500 credits (harvester income),
## L2 is won when the enemy has no buildings left. Each condition must stay false before it is met.
func tick(_delta: float) -> void:
	var problems: Array = []
	var won := func(): return G.game_over
	if main.level.is_empty():
		problems.append("no level loaded (set SHARDFALL_LEVEL=1 or 2)")
	elif main.level.id == 1:
		if won.call():
			problems.append("won at start")
		G.earned[G.PLAYER] = 1499
		main._check_end()
		if won.call():
			problems.append("won at 1499 credits")
		G.earned[G.PLAYER] = 1500
		main._check_end()
		if not won.call():
			problems.append("not won at 1500 credits")
	elif main.level.id == 2:
		main._check_end()
		if won.call():
			problems.append("won with enemy buildings alive")
		for b in G.buildings:
			if b.team == G.ENEMY:
				b.alive = false  # test shortcut: the building counts as destroyed
		main._check_end()
		if not won.call():
			problems.append("not won with no enemy buildings")
	var ok := problems.is_empty()
	print("LEVELWIN %s level=%s problems=%s" % ["PASS" if ok else "FAIL", str(main.level.get("id", "none")), str(problems)])
	main.get_tree().quit()
