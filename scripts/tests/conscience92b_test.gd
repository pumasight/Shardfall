# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=conscience92b. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=conscience92b (#92b): choice points (options, default after 30 s, credits + record), per-level score into the
## campaign record, reputation switch (off = no effect), Record lines.
func tick(_delta: float) -> void:
	var C = G.Conscience
	var CP = G.ChoicePoints
	var ok := {}
	C.force_mode = 1
	CP.force_mode = 1
	C.campaign_path = "user://conscience_campaign_test.json"
	if FileAccess.file_exists(C.campaign_path):
		DirAccess.remove_absolute(C.campaign_path)
	main.level = {"id": 3}
	C.reset()
	CP.reset()
	G.money = [1000, 1000]
	# data: every option key is in the table, option 1 is neutral, every row explains itself
	var data_ok := true
	for lid in CP.POINTS:
		for p in CP.POINTS[lid]:
			data_ok = data_ok and p["options"].size() >= 2 and p["options"].size() <= 3 and str(p["options"][0]["key"]) == "" and int(p["options"][0]["credits"]) == 0
			for o in p["options"]:
				if str(o["key"]) != "":
					data_ok = data_ok and C.TABLE.has(o["key"]) and str(C.TABLE[o["key"]]["gained"]) != "" and str(C.TABLE[o["key"]]["later"]) != ""
	ok["data_wellformed"] = data_ok
	G.time = 100.0
	CP.tick(0.1)
	ok["nothing_early"] = CP.open_point.is_empty()
	G.time = 181.0
	CP.tick(0.1)
	ok["opens_on_time"] = CP.open_point.get("id", "") == "l3_truce"
	ok["savage_pays_and_costs"] = CP.choose(2) and G.money[0] == 1300 and C.parts[0]["integrity"] == -3 and CP.open_point.is_empty()
	CP.tick(0.1)
	ok["only_once"] = CP.open_point.get("id", "") != "l3_truce"
	# humane option: costs credits, earns record
	CP.reset(); C.reset(); G.money = [1000, 1000]; G.time = 400.0
	CP.tick(0.1)
	var first: String = CP.open_point.get("id", "")
	CP.choose(0)   # first one answered neutral
	CP.tick(0.1)
	ok["second_point"] = first != "" and CP.open_point.get("id", "") == "l3_bridge"
	ok["humane_costs_now"] = CP.choose(1) and G.money[0] == 900 and C.parts[0]["care"] == 2
	# default after 30 s = neutral
	CP.reset(); C.reset(); G.money = [1000, 1000]; G.time = 181.0
	CP.tick(0.1)
	G.time = 181.0 + CP.TIMEOUT - 1.0
	CP.tick(0.1)
	var still_open: bool = not CP.open_point.is_empty()
	G.time = 181.0 + CP.TIMEOUT + 0.5
	CP.tick(0.1)
	ok["default_after_30s"] = still_open and CP.open_point.is_empty() and CP.done.get("l3_truce", -1) == 0 and G.money[0] == 1000 and C.ledger.is_empty()
	# off: no prompts on a skirmish (level id 0) or with the switch off
	CP.reset(); main.level = {}; G.time = 500.0
	CP.tick(0.1)
	ok["sandbox_none"] = CP.open_point.is_empty()
	main.level = {"id": 3}
	CP.force_mode = 0
	CP.tick(0.1)
	ok["switch_off_none"] = CP.open_point.is_empty()
	CP.force_mode = 1
	# per-level score joins the campaign record, a retry replaces the old try
	C.reset(); C.record(G.PLAYER, "truce_break"); C.record(G.PLAYER, "medic_heal")
	C.campaign_save(3)
	C.reset(); C.record(G.PLAYER, "surrender_accept")
	C.campaign_save(2)
	var tot: Dictionary = C.campaign_total()
	ok["campaign_adds"] = int(tot["levels"]) == 2 and tot["integrity"] == -4 and tot["humanity"] == 2 and tot["care"] == 1
	C.reset(); C.campaign_save(3)
	ok["retry_replaces"] = int(C.campaign_total()["integrity"]) == 0 and int(C.campaign_total()["levels"]) == 2
	ok["campaign_line"] = C.campaign_line().contains("2 levels")
	ok["live_line"] = C.live_line(0).begins_with("Record: ") and C.live_line(0).contains("Humanity")
	# reputation: off = exactly 1.0, on = capped nudge, AI side unaffected
	C.rep_force = 0
	var off_f: float = C.surrender_factor(G.PLAYER)
	C.rep_force = 1
	var humane: float = C.surrender_factor(G.PLAYER)
	C.reset(); C.record(G.PLAYER, "truce_break"); C.campaign_save(5); C.campaign_save(6)
	C.reset(); C.record(G.PLAYER, "snipe_medic"); C.campaign_save(7); C.campaign_save(8); C.campaign_save(9)
	var harsh: float = C.surrender_factor(G.PLAYER)
	ok["rep_off_exact"] = off_f == 1.0
	ok["rep_humane_nudge"] = humane >= 1.0 and humane <= 1.0 + C.REP_SURRENDER + 0.001
	ok["rep_ruthless_nudge"] = harsh < 1.0 and harsh >= 1.0 - C.REP_SURRENDER - 0.001
	ok["rep_ai_none"] = C.surrender_factor(G.ENEMY) == 1.0
	C.rep_force = -1
	ok["rep_default_off"] = not G.Features.on("reputation")
	# the recap and scoreboard carry the lines
	C.reset(); C.record(G.PLAYER, "cp_strike_truce")
	var md: String = C.markdown_section()
	ok["recap_lines"] = md.contains("This level (3)") and md.contains("Campaign record") and md.contains("Reputation effects")
	ok["scoreboard_line"] = G.Scoreboard.collect(G, true, main.level)["record"].contains("Record:")
	DirAccess.remove_absolute(C.campaign_path)
	CP.force_mode = -1; C.force_mode = -1
	C.campaign_path = C.CAMPAIGN_FILE
	main.level = {}
	var good := true
	for k in ok:
		good = good and ok[k]
	print("CONSCIENCE92B %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
