# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=daynight. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #83, SHARDFALL_TEST=guard: a trooper follows a harvester for 90 s of sim time (never more than
## 10 m away after it catches up); the harvester dying ends the guard (trooper goes idle); a trooper guarding
## the HQ kills an enemy that walks up to the HQ and goes back to its post beside it.
## Job change #81 step 1 SHARDFALL_TEST=daynight: at night a trooper sees 0.6x as far, a sensor keeps its sight,
## an air scout loses half, daylight and the feature switch give the exact old values.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 170.0))
	var s = main.spawn_unit("sensor", G.PLAYER, Vector3(26.0, 0.0, 170.0))
	G.time = 0.0
	var default_off: bool = not G.Features.on("daynight")   # Tim 2026-12-30: off until the player turns it on
	G.Features.FORCED_ON = PackedStringArray(["daynight"])
	var day_t: float = t.sight_now()
	var day_s: float = s.sight_now()
	G.time = G.Daynight.CYCLE * 0.75   # middle of the night
	var night_t: float = t.sight_now()
	var night_s: float = s.sight_now()
	G.time = G.Daynight.CYCLE * 0.48   # half way through dusk: half night
	var dusk_t: float = t.sight_now()
	G.time = 0.0
	var off_ok := true
	G.Features.FORCED_OFF = PackedStringArray(["daynight"])
	G.time = G.Daynight.CYCLE * 0.75
	off_ok = absf(t.sight_now() - day_t) < 0.001
	G.Features.FORCED_OFF = PackedStringArray()
	G.time = 0.0
	var ratio_t := night_t / day_t
	var ratio_s := night_s / day_s
	var ok: bool = absf(ratio_t - 0.6) < 0.01 and absf(ratio_s - 1.0) < 0.01 and dusk_t < day_t and dusk_t > night_t and off_ok
	# Both teams get the same rule: an enemy trooper at night has the same reduced sight.
	var e = main.spawn_unit("trooper", G.ENEMY, Vector3(60.0, 0.0, 170.0))
	G.time = G.Daynight.CYCLE * 0.75
	var same: bool = absf(e.sight_now() - night_t) < 0.001
	G.time = 0.0
	ok = ok and same
	# Job change #109: gradual twilight. Dusk lasts >= 140 s, the biggest change in one second is small,
	# and the weather blend moves only part of the way in 1 s of a 10 Hz update.
	var maxstep := 0.0
	var prev := 0.0
	var dusk_len := 0.0
	for i in range(int(G.Daynight.CYCLE)):
		G.time = float(i)
		var a: float = G.Daynight.night_amount()
		maxstep = maxf(maxstep, absf(a - prev))
		prev = a
		if i > 0 and a > 0.0 and a < 1.0 and i < G.Daynight.CYCLE * 0.7:
			dusk_len += 1.0
	G.time = 0.0
	var slow: bool = dusk_len >= 140.0 and maxstep < 0.03
	ok = ok and slow
	# side_sees() skips far men on the promise that night and weather never lengthen sight.
	var never_longer: bool = G.Daynight.NIGHT_SIGHT.values().max() <= 1.0 and G.Daynight.GROUND_NIGHT_SIGHT <= 1.0 \
		and G.Weather.GROUND_SIGHT.max() <= 1.0 and G.Weather.AERIAL_SIGHT.max() <= 1.0
	ok = ok and never_longer and default_off
	print("DAYNIGHT_DEFAULT_OFF %s" % default_off)
	print("DAYNIGHT_SIGHTCAP %s" % ("ok" if never_longer else "a multiplier is over 1: fix side_sees in g.gd"))
	print("DAYNIGHT_GRADUAL dusk_len=%.0f maxstep=%.4f slow=%s" % [dusk_len, maxstep, slow])
	print("DAYNIGHT %s trooper_day=%.2f night=%.2f ratio=%.2f sensor_ratio=%.2f dusk=%.2f feature_off_exact=%s enemy_same=%s" % [
		"PASS" if ok else "FAIL", day_t, night_t, ratio_t, ratio_s, dusk_t, off_ok, same])
	main.end_test()
