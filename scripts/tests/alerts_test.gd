# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=alerts. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._al_done:
		return
	main._al_done = true
	var h = G.hud
	var problems: Array = []
	h.old_places = true   # the calm list is an old on-map place; Job change #100 hides it by default
	h.digest_items.clear()
	var at := Vector3(12.0, 0.0, -30.0)
	var m0: int = h.msgs.get_child_count()
	h.alert("Enemy attack wave 1 incoming from the north!", Color.WHITE, at)
	h.alert("Enemy attack wave 1 incoming from the north!", Color.WHITE, at)
	if h.digest_items.size() != 1 or h.digest_items[0]["n"] != 2:
		problems.append("grouping: items=%d" % h.digest_items.size())
	if h.msgs.get_child_count() != m0:
		problems.append("calm alert leaked into the message log")
	h.message("Our base is under attack!", Color(1.0, 0.5, 0.3))
	if h.msgs.get_child_count() != m0 + 1:
		problems.append("urgent message missing")
	h.digest_tick(21.0)
	if h.digest_items.size() != 0:
		problems.append("alert did not fade after 21 s")
	h.alert("Truce starts: 2 minutes.", Color.WHITE)
	h.digest_items[0]["pinned"] = true
	h.digest_tick(60.0)
	if h.digest_items.size() != 1:
		problems.append("pinned alert faded")
	h.digest_items[0]["pinned"] = false
	h.digest_tick(60.0)
	# click: the camera jumps to the alert's place
	h.alert("Unknowns located: marked in red.", Color.WHITE, at)
	h.digest_jump(h.digest_items[h.digest_items.size() - 1])
	if G.cam == null or absf(G.cam.position.x - at.x) > 0.01 or absf(G.cam.position.z - at.z) > 0.01:
		problems.append("click did not jump the camera")
	# quiet mode: calm alerts hidden, urgent still shown
	h.digest_items.clear()
	h.digest_mode = 1
	h.alert("Enemy holds back.", Color.WHITE)
	if h.digest_items.size() != 0:
		problems.append("quiet mode showed a calm alert")
	h.message("Harvester under attack!", Color(1.0, 0.5, 0.3))
	if h.msgs.get_child_count() < m0 + 2:
		problems.append("quiet mode hid an urgent message")
	# F12 cycle: 1 -> 2 -> 0; old pop-up mode sends calm alerts to the log
	h.digest_mode = 0
	h.cycle_digest_mode()
	h.cycle_digest_mode()
	if h.digest_mode != 2:
		problems.append("F12 cycle wrong: mode %d" % h.digest_mode)
	var m1: int = h.msgs.get_child_count()
	h.alert("Old style notice.", Color.WHITE)
	if h.msgs.get_child_count() != m1 + 1 or h.digest_items.size() != 0:
		problems.append("old pop-up mode did not use the log")
	h.cycle_digest_mode()
	if h.digest_mode != 0:
		problems.append("F12 did not return to the calm list")
	h.digest_items.clear()
	print("ALERTS %s %s (items after tests=%d)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), h.digest_items.size()])
	main.get_tree().quit()
