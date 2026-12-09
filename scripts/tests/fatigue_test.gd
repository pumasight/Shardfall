# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fatigue. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var F = G.Fatigue
	var ok := {}
	G.Truce.force = false
	G.Truce.active = false
	F.reset()
	G.lost = [0, 0]
	G.time = 200.0
	F.tick(60.0)
	ok["no_fatigue_before_mid"] = F.level[0] == 0.0 and F.level[1] == 0.0
	G.time = F.MID_START
	F.tick(60.0)
	ok["one_percent_a_min"] = absf(F.level[0] - 0.01) < 0.0005 and absf(F.level[1] - 0.01) < 0.0005
	F.reset()
	G.lost = [10, 0]
	G.time = F.MID_START
	F.tick(60.0)
	ok["loser_drifts_faster"] = absf(F.level[0] - 0.015) < 0.0005 and absf(F.level[1] - 0.01) < 0.0005
	F.reset()
	G.lost = [0, 0]
	G.time = F.MID_START
	for i in 40:
		G.time += 60.0
		F.tick(60.0)
	ok["capped"] = is_equal_approx(F.level[0], F.CAP) and is_equal_approx(F.level[1], F.CAP)
	G.Truce.active = true
	F.tick(60.0)
	ok["truce_recovers"] = absf(F.level[0] - (F.CAP - F.RECOVER_PER_MIN)) < 0.0005
	G.Truce.active = false
	F.reset()
	F.level[0] = 0.5
	var got := 0
	for i in 10:
		got += F.income(0, 1.0)
	ok["income_scaled_whole"] = got == 5 and F.income(1, 3.0) == 3
	ok["hud_percent"] = F.percent(0) == 50
	F.reset()
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("FATIGUE %s %s (cap %.2f)" % ["PASS" if good else "FAIL", ok, F.CAP])
	F.reset()
	main.get_tree().quit()
