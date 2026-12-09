# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=scoreboard. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var F = G.Features
	var S = G.Scoreboard
	var real_dir: String = F.dir
	F.dir = "user://scoreboard_test/"
	DirAccess.make_dir_recursive_absolute(F.dir)
	for f in ["features.json", "telemetry.json", "steward-log.md", "scores.json"]:
		DirAccess.remove_absolute(F.dir + f)
	var fails := []
	var lvl := {"id": 2, "name": "Keep the Lights On", "par_minutes": 8}
	# Game 1: a win. Player lost 3 units + 1 building, enemy lost 7 units + 2 buildings.
	G.stats = S.new_stats()
	G.stats["units_built"] = [10, 4]
	G.stats["units_lost"] = [3, 7]
	G.stats["bldgs_built"] = [4, 1]
	G.stats["bldgs_lost"] = [1, 2]
	G.lost = [4, 9]
	G.earned = [2000, 500]
	G.time = 300.0
	G.feat_used = {"ieds": 3, "sensor": 1}
	G.feat_loss = {"ieds": 5}
	var d: Dictionary = S.collect(G, true, lvl)
	if d["side"][0]["kills"] != 9 or d["side"][1]["kills"] != 4:
		fails.append("kills do not match the other side's losses: %s" % [d["side"]])
	if d["side"][0]["units_lost"] + d["side"][0]["bldgs_lost"] != G.lost[0]:
		fails.append("player losses do not add up")
	# 1000 + (480-300)*0.5 + 90 - 15 - 15 + 200 = 1350
	if d["score"] != 1350 or d["stars"] != 1:
		fails.append("score/stars wrong: %d %d" % [d["score"], d["stars"]])
	var ids: Array = d["features"].map(func(f): return f["id"])
	if not ("ieds" in ids and "sensor" in ids) or "artillery" in ids:
		fails.append("feature lines wrong: %s" % [ids])
	S.save_best(d)
	if d["new_best_score"]:
		fails.append("first score announced as new best")
	# Same game again: not better, no new best. Better game: new best.
	var d2: Dictionary = S.collect(G, true, lvl)
	S.save_best(d2)
	if d2["new_best_score"] or d2["new_best_time"]:
		fails.append("equal game shown as new best")
	G.earned = [4000, 500]
	G.time = 200.0
	var d3: Dictionary = S.collect(G, true, lvl)
	S.save_best(d3)
	if not (d3["new_best_score"] and d3["new_best_time"]):
		fails.append("better game not shown as new best")
	# A loss: no victory bonus, zero stars, never negative, loss time does not become best time.
	G.time = 100.0
	var d4: Dictionary = S.collect(G, false, lvl)
	S.save_best(d4)
	if d4["stars"] != 0 or d4["score"] < 0 or d4["new_best_time"]:
		fails.append("loss scoring wrong")
	# Choices change the state file; a forced-on feature survives the steward.
	S.choose("ieds", "add")
	S.choose("sensor", "drop")
	var st: Dictionary = F.load_state()["states"]
	if st.get("ieds") != "on" or st.get("sensor") != "off":
		fails.append("choices not saved: %s" % [st])
	var bad := {"used": 5, "loss_caused": 6, "loss_total": 10}
	for i in 3:
		F.record_game({"ieds": bad, "artillery": bad}, "2026-11-28")
	var dis: Dictionary = F.load_state()["disabled"]
	if dis.has("ieds"):
		fails.append("steward overrode Force on")
	if not dis.has("artillery"):
		fails.append("steward sanity: artillery should be disabled")
	S.choose("ieds", "keep")
	if F.load_state()["states"].get("ieds") != "auto":
		fails.append("Keep did not return to auto")
	# Text dump and the panel can be built without a screen.
	var txt: String = S.text(d3)
	print(txt)
	var panel: Control = S.build_panel(d3, {})
	if panel.get_child_count() == 0 or not ("VICTORY" in txt):
		fails.append("panel/text empty")
	panel.free()
	F.dir = real_dir
	F.snapshot()
	print("SCOREBOARD ", "PASS" if fails.is_empty() else "FAIL " + str(fails))
	main.get_tree().quit()
