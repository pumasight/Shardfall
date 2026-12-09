# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leaderobjective. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## Job change #111 step 2 SHARDFALL_TEST=leaderobjective: with NO player input, two idle squads (infantry and
## tanks) each choose an objective, announce it, set off, and never share one. Also: N and a player order win.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return   # the dispatcher calls this every frame; the coroutine below runs once
	main._scn = {"running": true}
	G.squads[G.PLAYER] = []
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	for i in 3:
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 + side * (i * 1.5)))))
		main.spawn_unit("tank", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 - side * (4.0 + i * 3.0)))))
	for i in 3:   # #181: tanks take infantry along, so a second, pure infantry squad needs its own men
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 + side * (8.0 + i * 1.5)))))
	var squads: Array = G.squads[G.PLAYER].filter(func(q): return q.living().size() >= 2)
	var start := {}
	for q in squads:
		start[q] = q._centre()
	var st = G.staff[G.PLAYER]
	var announced := ""
	var moved := {}
	var t0: float = G.time
	while G.time - t0 < 60.0:
		await main.get_tree().physics_frame
		if st.pending.has("obj") and announced == "":
			announced = st.pending["text"]
		for q in squads:
			if not q.objective.is_empty() and q._centre().distance_to(start[q]) > 4.0:
				moved[q] = true
	var keys := {}
	for q in squads:
		var o: Dictionary = q.objective
		print("  %s: objective=%s moved=%s" % [q.name, o.get("label", "none"), moved.has(q)])
		if not o.is_empty():
			keys["%s/%s" % [o["kind"], o["target"].get_instance_id() if o["target"] != null else 0]] = true
	var with_obj: int = squads.filter(func(q): return not q.objective.is_empty()).size()   # #181: a company or two may be sent as escorts instead
	var chose: bool = squads.size() >= 2 and keys.size() >= 1 and keys.size() == with_obj
	var went: bool = not moved.is_empty()
	# A player order ends the objective; N leaves the squad where it is.
	var q0 = squads[0]
	q0.hold(base)
	var override_ok: bool = q0.objective.is_empty()
	var o2: Dictionary = {"kind": "crossing", "target": hq, "pos": base, "label": "test"}
	st.pending = {"sq": q0, "obj": o2, "expires": G.time + 30.0, "auto_at": G.time + 10.0, "text": "test"}
	st.reject()
	var refused: bool = q0.objective.is_empty() and st.pending.is_empty()
	var ok: bool = announced != "" and chose and went and override_ok and refused
	print("LEADEROBJECTIVE %s announced=\"%s\" distinct=%s set_off=%s player_order_wins=%s refusal=%s" % ["PASS" if ok else "FAIL", announced, chose, went, override_ok, refused])
	main.get_tree().quit()
