# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=weather. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const SkyView = preload("res://scripts/skyview.gd")

func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 170.0))
	var a = main.spawn_unit("airscout", G.PLAYER, Vector3(26.0, 0.0, 170.0))
	var s = main.spawn_unit("sensor", G.PLAYER, Vector3(30.0, 0.0, 170.0))
	var e = main.spawn_unit("trooper", G.ENEMY, Vector3(60.0, 0.0, 170.0))
	G.time = 0.0
	var W = G.Weather
	W.state = W.CLEAR
	var day_t: float = t.sight_now()
	var day_a: float = a.sight_now()
	var day_s: float = s.sight_now()
	W.state = W.RAIN
	var rain_t: float = t.sight_now() / day_t
	var rain_bomb: bool = W.bombers_grounded()
	W.state = W.HEAVY_FOG
	var fog_t: float = t.sight_now() / day_t
	var fog_a: float = a.sight_now() / day_a
	var fog_s: float = s.sight_now() / day_s
	var fog_same: bool = absf(e.sight_now() / t.sight_now() - 1.0) < 0.001
	W.state = W.CLEAR
	var clear_bomb: bool = not W.bombers_grounded()
	G.Features.FORCED_OFF = PackedStringArray(["weather"])
	W.state = W.HEAVY_FOG
	var off_ok: bool = absf(t.sight_now() - day_t) < 0.001 and absf(a.sight_now() - day_a) < 0.001
	G.Features.FORCED_OFF = PackedStringArray()
	W.state = W.CLEAR
	# Determinism and forecast timing over 25 game minutes, one seed.
	W.reset(5)
	var seq1 := []
	var lead_ok := true
	var fired := 0
	var last_fc := 0
	var t_sim := 0.0
	while t_sim < 1500.0:
		G.time = t_sim
		W.tick(null)
		if W.forecasts != last_fc:
			last_fc = W.forecasts
			fired += 1
			if W.last_lead < 19.5 or W.last_lead > 40.5:
				lead_ok = false
		if seq1.is_empty() or seq1[seq1.size() - 1] != W.state:
			seq1.append(W.state)
		t_sim += 0.5
	G.time = 0.0
	W.reset(5)
	var seq2 := []
	t_sim = 0.0
	while t_sim < 1500.0:
		G.time = t_sim
		W.tick(null)
		if seq2.is_empty() or seq2[seq2.size() - 1] != W.state:
			seq2.append(W.state)
		t_sim += 0.5
	var same_seed: bool = seq1 == seq2
	var changes := seq1.size() - 1
	G.time = 0.0
	W.state = W.CLEAR
	W.reset(-1)
	# Tim 2026-12-30: heavy fog never comes unless its switch is on.
	var fogs := [0, 0]
	for k in 2:
		G.Features.FORCED_ON = PackedStringArray(["heavy_fog"] if k == 1 else [])
		for i in 2000:
			if W._roll(i % 4) == W.HEAVY_FOG:
				fogs[k] += 1
	G.Features.FORCED_ON = PackedStringArray()
	W.reset(5)
	W.next_state = W.HEAVY_FOG   # as from an older save
	W.tick(null)
	var fog_switch: bool = fogs[0] == 0 and fogs[1] > 0 and W.next_state != W.HEAVY_FOG
	print("FOG_SWITCH off=%d on=%d ok=%s" % [fogs[0], fogs[1], fog_switch])
	# Job change #101: heavy fog must stay readable (fog density cap, not a whole-screen wash).
	var fog_env := Environment.new()
	fog_env.sky = Sky.new()
	fog_env.sky.sky_material = ProceduralSkyMaterial.new()
	W.state = W.HEAVY_FOG
	SkyView.update(fog_env, null)
	var fog_density: float = fog_env.fog_density
	var fog_readable: bool = fog_density > 0.0 and fog_density <= 0.006
	W.state = W.CLEAR
	var ok: bool = absf(rain_t - 0.85) < 0.01 and absf(fog_t - 0.4) < 0.01 and absf(fog_a - 0.2) < 0.01 \
		and absf(fog_s - 1.0) < 0.001 and fog_same and rain_bomb and clear_bomb and off_ok \
		and same_seed and changes >= 3 and fired >= 3 and lead_ok and fog_readable and fog_switch
	print("FOG_READABLE density=%.4f ok=%s" % [fog_density, fog_readable])
	print("WEATHER %s rain_ground=%.2f fog_ground=%.2f fog_air=%.2f fog_sensor=%.2f enemy_same=%s bombers_rain=%s bombers_clear=%s feature_off_exact=%s same_seed=%s changes=%d forecasts=%d lead_ok=%s" % [
		"PASS" if ok else "FAIL", rain_t, fog_t, fog_a, fog_s, fog_same, rain_bomb, clear_bomb, off_ok, same_seed, changes, fired, lead_ok])
	main.end_test()
