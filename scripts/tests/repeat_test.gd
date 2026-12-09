# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=repeat. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var P: int = G.PLAYER
	if main._rp.is_empty():
		var hq = G.nearest_building(P, "hq", Vector3.ZERO)
		if hq == null:
			print("REPEAT FAIL no HQ")
			main.get_tree().quit()
			return
		var bs: Vector2i = G.BUILDINGS["barracks"]["size"]
		for off in [Vector2i(-9, 0), Vector2i(9, 0), Vector2i(0, -9), Vector2i(0, 9), Vector2i(-12, 4)]:
			var c: Vector2i = hq.cell0 + off
			if G.area_free(c - Vector2i.ONE, bs + Vector2i(2, 2)):
				main.spawn_building("barracks", P, c, true)
				break
		G.money[P] = 2000
		G.queue_unit(P, "trooper")
		main._rp = {"ph": 0, "t": main.test_t, "log": [], "bad": []}
		return
	var ph: int = main._rp["ph"]
	var el: float = main.test_t - main._rp["t"]
	var q: Array = G.queues[P]["barracks"]
	var bad: Array = main._rp["bad"]
	if ph == 0 and el > 0.5:
		main._rp["log"].append(G.toggle_repeat(P, "barracks"))
		if G.repeat_kind[P]["barracks"] != "trooper":
			bad.append("toggle did not store trooper")
		q.clear()   # pretend the trooper finished
		main._rp["ph"] = 1
		main._rp["t"] = main.test_t
	elif ph == 1 and el > 0.5:
		if not q.has("trooper"):
			bad.append("repeat did not requeue after finish")
		G.money[P] = 0
		q.clear()
		main._rp["ph"] = 2
		main._rp["t"] = main.test_t
	elif ph == 2 and el > 1.5:
		if q.has("trooper"):
			bad.append("queued without credits")
		if G.money[P] < 0:
			bad.append("money went negative")
		if not G.repeat_waiting[P]["barracks"]:
			bad.append("not marked waiting for credits")
		G.money[P] = 1000
		main._rp["ph"] = 3
		main._rp["t"] = main.test_t
	elif ph == 3 and el > 0.5:
		if not q.has("trooper"):
			bad.append("did not resume when credits returned")
		main._rp["log"].append(G.toggle_repeat(P, "barracks"))
		q.clear()
		main._rp["ph"] = 4
		main._rp["t"] = main.test_t
	elif ph == 4 and el > 0.8:
		if q.has("trooper"):
			bad.append("repeat still on after switch off")
		G.queue_unit(P, "trooper")
		main._rp["log"].append(G.toggle_repeat(P, "barracks"))
		G.cancel_unit(P, "trooper")
		if G.repeat_kind[P]["barracks"] != "":
			bad.append("cancel did not clear repeat")
		main._rp["ph"] = 5
		main._rp["t"] = main.test_t
	elif ph == 5 and el > 0.3:
		print("REPEAT %s log=%s" % ["PASS" if bad.is_empty() else "FAIL " + str(bad), str(main._rp["log"])])
		main.get_tree().quit()
