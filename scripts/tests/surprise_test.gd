# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=surprise. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var S = preload("res://scripts/surprise.gd")
	var ok := {}
	# 1) Least-watched pick: lowest count wins, ties go to the first, empty gives -1.
	ok["pick_min"] = S.pick_neglected([3, 0, 1]) == 1
	ok["pick_tie_first"] = S.pick_neglected([2, 0, 0]) == 1
	ok["pick_empty"] = S.pick_neglected([]) == -1
	var pts := [Vector3(0, 0, 0), Vector3(100, 0, 0)]
	var defs := [Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(99, 0, 0)]
	ok["watch_counts"] = S.watch_values(pts, defs) == [2, 1]
	# 2) Seeded: same seed, same call times -> same roll history; both answers happen.
	S.force_on = true
	G.Features.FORCED_OFF = PackedStringArray()
	var seq := [[], []]
	for run in 2:
		S.reset(7)
		for k in 60:
			seq[run].append(S.roll(0, 301.0 * k))
	ok["seed_same"] = seq[0] == seq[1]
	ok["seed_mixed"] = seq[0].has(true) and seq[0].has(false)
	# 3) Cooldown: after a surprise, nothing for COOLDOWN seconds.
	S.reset(3)
	var t0 := -1.0
	for k in 5000:
		if S.roll(0, float(k)):
			t0 = float(k)
			break
	ok["found_one"] = t0 >= 0.0
	var quiet := true
	for k in int(S.COOLDOWN) - 1:
		if S.roll(0, t0 + 1.0 + float(k)):
			quiet = false
	ok["cooldown_holds"] = quiet
	# 4) Fair: each side gets its own roll stream, both roll surprises.
	S.reset(9)
	var n := [0, 0]
	for k in 3000:
		for team in 2:
			if S.roll(team, 400.0 * float(k)):
				n[team] += 1
	ok["both_sides_roll"] = n[0] > 0 and n[1] > 0 and n[0] <= 3 * n[1] and n[1] <= 3 * n[0]
	# 5) Switch off: nothing rolls at all.
	G.Features.FORCED_OFF = PackedStringArray(["surprise"])
	S.reset(3)
	var any_off := false
	for k in 2000:
		if S.roll(0, 400.0 * float(k)):
			any_off = true
	ok["switch_off"] = not any_off
	# 6) Decoy feint (B1): seeded, cooldown holds, switch off gives nothing.
	G.Features.FORCED_OFF = PackedStringArray()
	var dseq := [[], []]
	for run in 2:
		S.reset(5)
		for k in 40:
			dseq[run].append(S.roll_decoy(1, 300.0 * k))
	ok["decoy_seed_same"] = dseq[0] == dseq[1] and dseq[0].has(true)
	S.reset(5)
	var dt := -1.0
	for k in 400:
		if S.roll_decoy(1, float(k)):
			dt = float(k)
			break
	var dquiet := dt >= 0.0
	for k in int(S.DECOY_COOLDOWN) - 1:
		if S.roll_decoy(1, dt + 1.0 + float(k)):
			dquiet = false
	ok["decoy_cooldown"] = dquiet
	G.Features.FORCED_OFF = PackedStringArray(["surprise"])
	S.reset(5)
	var dany := false
	for k in 500:
		if S.roll_decoy(1, 400.0 * float(k)):
			dany = true
	ok["decoy_switch_off"] = not dany
	# 5) Probe feint (B2): seeded, same answers twice, cooldown holds, switch off gives none.
	G.Features.FORCED_OFF = PackedStringArray()
	var pa := []
	var pb := []
	for run in 2:
		S.reset(9)
		var seqp = pa if run == 0 else pb
		for k in 200:
			seqp.append(S.roll_probe(0, 100.0 * float(k)))
	ok["probe_seed_same"] = pa == pb and pa.has(true)
	S.reset(9)
	var pt := -1.0
	for k in 300:
		if S.roll_probe(1, float(k)):
			pt = float(k)
			break
	var pquiet := pt >= 0.0
	for k in int(S.PROBE_COOLDOWN) - 1:
		if S.roll_probe(1, pt + 1.0 + float(k)):
			pquiet = false
	ok["probe_cooldown"] = pquiet
	G.Features.FORCED_OFF = PackedStringArray(["surprise"])
	S.reset(5)
	var pany := false
	for k in 500:
		if S.roll_probe(1, 400.0 * float(k)):
			pany = true
	ok["probe_switch_off"] = not pany
	# 6) Bait feint (B3): seeded, same answers twice, cooldown holds, switch off gives none.
	G.Features.FORCED_OFF = PackedStringArray()
	var ba := []
	var bb := []
	for run in 2:
		S.reset(9)
		var seqb = ba if run == 0 else bb
		for k in 200:
			seqb.append(S.roll_bait(0, 100.0 * float(k)))
	ok["bait_seed_same"] = ba == bb and ba.has(true)
	S.reset(9)
	var bt := -1.0
	for k in 300:
		if S.roll_bait(1, float(k)):
			bt = float(k)
			break
	var bquiet := bt >= 0.0
	for k in int(S.BAIT_COOLDOWN) - 1:
		if S.roll_bait(1, bt + 1.0 + float(k)):
			bquiet = false
	ok["bait_cooldown"] = bquiet
	G.Features.FORCED_OFF = PackedStringArray(["surprise"])
	S.reset(5)
	var bany := false
	for k in 500:
		if S.roll_bait(1, 400.0 * float(k)):
			bany = true
	ok["bait_switch_off"] = not bany
	G.Features.FORCED_OFF = PackedStringArray()
	S.force_on = false
	S.reset()
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("SURPRISE %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
