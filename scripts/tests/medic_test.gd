# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=medic. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		G.Features._snap["states"]["officers_lead"] = "off"   # one lone unit: no officer may take it on guard duty
		var c := Vector3(18.0, 0.0, 120.0)
		var tr = main.spawn_unit("trooper", G.PLAYER, c)
		var tk = main.spawn_unit("tank", G.PLAYER, c + Vector3(6.0, 0.0, 0.0))
		var m = main.spawn_unit("medic", G.PLAYER, c + Vector3(0.0, 0.0, 2.5))
		var far = main.spawn_unit("trooper", G.PLAYER, c + Vector3(-15.0, 0.0, 0.0))
		for u in [tr, tk, far]:
			u.hp = u.max_hp * 0.4
		main._scn = {"tr": tr, "tk": tk, "m": m, "far": far, "t0": G.time, "tr0": tr.hp, "tk0": tk.hp, "far0": far.hp, "m_hp": m.hp}
		print("MEDIC start trooper hp %.1f tank hp %.1f" % [tr.hp, tk.hp])
		return
	if G.time - main._scn["t0"] < 20.0:
		return
	var m = main._scn["m"]
	var healed: bool = main._scn["tr"].hp > main._scn["tr0"] + 10.0
	var tank_same: bool = absf(main._scn["tk"].hp - main._scn["tk0"]) < 0.01
	var far_healed: bool = main._scn["far"].hp > main._scn["far0"] + 5.0
	var self_same: bool = m.hp == main._scn["m_hp"]
	# A hit medic stops healing for HURT_PAUSE seconds.
	var u = main._scn["tr"]
	u.hp = u.max_hp * 0.4
	var h0: float = u.hp
	m.hurt_t = 3.0
	G.Medics.think(m)
	var paused_ok: bool = u.hp == h0
	m.hurt_t = 0.0
	# Two medics heal at most MAX_MEDICS at once: a third one adds nothing in the same instant.
	var extra: Array = []
	for i in 3:
		extra.append(main.spawn_unit("medic", G.PLAYER, u.position + Vector3(1.0 + i, 0.0, 1.0)))
	u.hp = u.max_hp * 0.4
	u.set_meta("healers", [])   # forget the first medic so only the three new ones compete
	h0 = u.hp
	for e in extra:
		G.Medics.think(e)
	var gain: float = u.hp - h0
	var cap_ok: bool = absf(gain - G.Medics.HEAL_RATE * G.Medics.TICK * G.Medics.MAX_MEDICS) < 0.01
	var ok: bool = healed and tank_same and far_healed and self_same and paused_ok and cap_ok
	print("MEDIC %s healed=%s tank_untouched=%s walked_to_far=%s no_self_heal=%s hit_pauses=%s cap_ok=%s(gain %.2f)" % [
		"PASS" if ok else "FAIL", healed, tank_same, far_healed, self_same, paused_ok, cap_ok, gain])
	main.end_test()
