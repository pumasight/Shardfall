# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=staff. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=staff: a player squad with an enemy trooper 8 m away. Operations (ADVISE) must propose a
## Hold and must NOT take it by itself; after approve() the squad holds.
func tick(_delta: float) -> void:
	if main._st.is_empty():
		G.squads[G.PLAYER] = []
		for u in G.units:
			if u.team == G.PLAYER:
				u.squad = null
				u.cmd_stop()
		var us: Array = []
		for i in 3:
			us.append(main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 150.0 + i * 2.0)))
		main.spawn_unit("trooper", G.ENEMY, Vector3(36.0, 0.0, 150.0))
		# The staff thinks on sim time (G.time), so the test waits on that too.
		# The enemy starts 17 m away: close enough for contact (20 m), outside trooper fire, so it does not die before the think.
		main._st = {"sq": us[0].squad, "t0": G.time, "phase": 0, "ok": false}
		return
	var sq = main._st["sq"]
	var staff = G.staff[G.PLAYER]
	if sq == null or staff == null:
		print("STAFF FAIL no squad or staff")
		main.get_tree().quit()
		return
	if main._st["phase"] == 0:
		if G.time - main._st["t0"] < 5.0:
			return
		var proposed: bool = not staff.pending.is_empty() and not sq.holding
		print("STAFF propose %s pending=%s holding=%s" % ["PASS" if proposed else "FAIL", not staff.pending.is_empty(), sq.holding])
		main._st["ok"] = proposed
		main._st["phase"] = 1
		main._st["t1"] = G.time
		staff.approve()
		return
	if G.time - main._st["t1"] < 0.5:
		return
	var held: bool = sq.holding and staff.pending.is_empty()
	var ok: bool = main._st["ok"] and held
	print("STAFF %s approve_hold=%s" % ["PASS" if ok else "FAIL", held])
	main.get_tree().quit()
