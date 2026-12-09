# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=saveload. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var SG = preload("res://scripts/savegame.gd")
	SG.dir = "user://save_test/"
	var Ev = preload("res://scripts/events.gd")
	var Sur = preload("res://scripts/surprise.gd")
	var Rc = preload("res://scripts/recap.gd")
	var Fa = preload("res://scripts/fatigue.gd")
	var Il = preload("res://scripts/illness.gd")
	var We = preload("res://scripts/weather.gd")
	var Su = preload("res://scripts/supply_drop.gd")
	# Non-default values in every system.
	Ev.count = 3
	Ev.history = ["t=10 surge"]
	Ev._acc = 12.5
	Ev._last_event = 200.0
	Ev._last_lost = 1
	Ev._last_loss_t = 150.0
	Ev.rng.seed = 5
	Ev.rng.randi()
	for c in G.crystals:
		if is_instance_valid(c) and not c.is_wreck:
			c.regrow_mult = 1.5
			Ev.active = [{"field": c, "end": 400.0}]
			break
	Sur.count = {0: 2, 1: 0}
	Sur.decoys = {0: 0, 1: 1}
	Sur.probes = {0: 1, 1: 0}
	Sur.baits = {0: 0, 1: 2}
	Sur._last_t = {0: 90.0, 1: -INF}
	Sur._decoy_last_t = {0: -INF, 1: 70.0}
	Sur._probe_last_t = {0: 60.0, 1: -INF}
	Sur._bait_last_t = {0: -INF, 1: 80.0}
	Rc.seed_label = "77"
	Rc.entries = [{"t": 12.5, "kind": "x", "who": "p", "text": "hello"}]
	Rc.last_text = "# md"
	Fa.level = [0.2, 0.05]
	Fa.carry = [0.3, 0.0]
	Il.count = [1, 2]
	Il.history = ["t=50 side=0 n=2"]
	Il._last = [40.0, -INF]
	Il._acc = 3.0
	Il._spread_left = [1, 0]
	Il.spread_count = [2, 1]
	Il.rng.seed = 4
	We.state = 2
	We.next_state = 3
	We.change_at = 500.0
	We.lead = 25.0
	We.forecast_done = true
	We.forecasts = 2
	We.last_lead = 22.0
	We.mud = 0.4
	We.rng.seed = 9
	Su.drops = 2
	Su.collected = [1, 0]
	Su.history = ["t=312 team0"]
	Su._next_t = 600.0
	Su._k = 1.2
	Su._spawned_at = 100.0
	Su.rng.seed = 3
	# Job change #96 part 2: squads, staff (with a pending proposal and timers), away mode and idle watch.
	var t1 = main.spawn_unit("trooper", G.PLAYER, Vector3(30.0, 0.0, 30.0))
	var t2 = main.spawn_unit("trooper", G.PLAYER, Vector3(31.0, 0.0, 30.0))
	var t3 = main.spawn_unit("trooper", G.PLAYER, Vector3(32.0, 0.0, 30.0))
	var sq0 = t1.squad
	sq0.holding = true
	sq0.hold_pos = Vector3(30.0, 0.0, 30.0)
	sq0.rec["trust"] = 33.0
	sq0.locked = true
	sq0.role = "defense"
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == G.PLAYER:
			sq0.defend_b = b
			break
	var st = G.staff[G.PLAYER]
	st.priority = "economy"
	st.risk = "cautious"
	st.qm_auto = true
	st._qm_t = 7.0
	st.pending = {"sq": sq0, "pos": Vector3(12.0, 0.0, 14.0), "expires": 500.0}
	st._quiet_until = {sq0: 90.0}
	st._idle_since = {sq0: 20.0}
	st.away.on = true
	st.away.trouble = true
	st.away._t = 42.0
	st.away._t0 = 100.0
	st.away._start = {"money": 500, "units": 4}
	st.away._events = ["lost a harvester"]
	st.away._taken = [sq0]
	st.away._saved = {"qm": true}
	var w = main.idle_watch
	w.idle_t = {t1: 12.5}
	w.warned = {t2: 30.0}
	w.assigned = {t1: 40.0}
	w.no_assign = {t2: 300.0}
	w.gone = {t3: 2.0}
	w.last_batch = [t1, t2]
	w.reminded_t = 44.0
	w.assign_runs = 2
	w.reminders = 1
	var d1: Dictionary = SG.capture(main)
	var ok := {"write": SG.write(d1, "sl")}
	# Scramble: every system back to its defaults (reset) or cleared by hand.
	Ev.reset()
	Sur.reset()
	Rc.reset()
	Fa.reset()
	Il.reset()
	We.reset()
	Su.reset()
	G.squads = [[], []]
	G.grng.seed = 99   # job change #96b: scramble the gameplay RNG so a no-op restore FAILs
	st.priority = "balanced"
	st.risk = "normal"
	st.qm_auto = false
	st._qm_t = 0.0
	st.pending = {}
	st._quiet_until = {}
	st._idle_since = {}
	st.away.on = false
	st.away.trouble = false
	st.away._t = 0.0
	st.away._t0 = 0.0
	st.away._start = {}
	st.away._events = []
	st.away._taken = []
	st.away._saved = {}
	w.idle_t = {}
	w.warned = {}
	w.assigned = {}
	w.no_assign = {}
	w.gone = {}
	w.last_batch = []
	w.reminded_t = -1000.0
	w.assign_runs = 0
	w.reminders = 0
	var loaded: Dictionary = SG.read("sl")
	ok["read"] = not loaded.is_empty()
	SG.apply(loaded, main)
	var d2: Dictionary = SG.capture(main)
	var names := ["events", "surprise", "recap", "fatigue", "illness", "weather", "supply_drop",
		"squads", "staff", "away", "idle_watch", "grng", "prisoners", "conscience", "officer_ties", "base_min"]
	var all := true
	var line := ""
	for n in names:
		var same: bool = d2["systems"].has(n) and d2["systems"][n] == d1["systems"][n]
		ok[n] = same
		all = all and same
		line += "%s=%s " % [n, "PASS" if same else "FAIL"]
	ok["all_systems_in_save"] = d1["systems"].keys().size() == names.size()
	all = all and ok["read"] and ok["all_systems_in_save"]
	print("SAVELOAD %s %s" % ["PASS" if all else "FAIL", line.strip_edges()])
	if not all:
		print("SAVELOAD detail %s" % [ok])
	main.end_test()
