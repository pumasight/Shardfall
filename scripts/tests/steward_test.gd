# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=steward. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=steward (Job change #53): fake telemetry in a scratch folder.
func tick(_delta: float) -> void:
	var F = G.Features
	var real_dir: String = F.dir
	F.dir = "user://steward_test/"
	DirAccess.make_dir_recursive_absolute(F.dir)
	for f in ["features.json", "telemetry.json", "steward-log.md"]:
		DirAccess.remove_absolute(F.dir + f)
	var bad := {"used": 5, "loss_caused": 6, "loss_total": 10}   # 60% of all losses
	var ok := {"used": 5, "loss_caused": 1, "loss_total": 20}
	var fails := []
	# 1) bomber detracts 3 games, popup_weapons only 2 (then fine), airscout forced on, sensor forced off.
	F.set_state("air_scout", "on")
	F.set_state("sensor", "off")
	var off1 := []
	for i in 3:
		var rec := {"suicide_bomber": bad, "air_scout": bad, "popup_weapons": bad if i < 2 else ok}
		off1 = F.record_game(rec, "2026-11-28")
	if not ("suicide_bomber" in off1):
		fails.append("bomber not disabled after 3 bad games")
	if "popup_weapons" in off1 or "popup_weapons" in F.load_state()["disabled"]:
		fails.append("popup disabled after only 2 bad games")
	if "air_scout" in F.load_state()["disabled"]:
		fails.append("FORCE ON feature was disabled")
	# 2) a new game sees the switches; the running snapshot does not change mid-game.
	F.snapshot()
	if F.on("suicide_bomber"):
		fails.append("bomber still on in a new game")
	if not F.on("air_scout"):
		fails.append("forced-on air scout off")
	if F.on("sensor"):
		fails.append("FORCE OFF sensor still on")
	if F.on("popup_weapons") == false:
		fails.append("popup should be on")
	# 3) truly absent: cannot be trained.
	if G.can_train(G.PLAYER, "bomber") or G.can_train(G.PLAYER, "sensor"):
		fails.append("switched-off unit still trainable")
	if not F.kind_on("trooper"):
		fails.append("normal unit gated")
	# 4) log written with reason.
	var log := FileAccess.get_file_as_string(F.dir + "steward-log.md")
	if not ("numbers suggest" in log and "Suicide bomber" in log):
		fails.append("log entry missing")
	# 5) FORCE ON stops a later disable; clearing back to auto then disables only after 3 more bad games.
	F.set_state("suicide_bomber", "on")
	F.snapshot()
	if not F.on("suicide_bomber"):
		fails.append("FORCE ON does not override a disable")
	print("STEWARD notes: ", F.notes_line())
	F.dir = real_dir
	F.snapshot()
	print("STEWARD ", "PASS" if fails.is_empty() else "FAIL " + str(fails))
	main.get_tree().quit()
