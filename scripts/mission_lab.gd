# Shardfall - GPL-3.0-or-later
extends RefCounted
## Balance lab (#178): SHARDFALL_TEST=mission SHARDFALL_LEVEL=n SEED=s plays the mission with a simple scripted
## "competent player": builds power/refinery/barracks/factory, keeps 2 harvesters, trains a mix, and sends the army
## at the enemy in waves of ARMY_SEND units. Prints one MISSION line: win/lose, game seconds, harvesters lost,
## time money first reached 1500 earned, losses. Env MAX_TIME (game s, default 1500).
const ORDER := ["power", "refinery", "barracks", "factory", "power", "turret"]
const ARMY_SEND := 10
var main
var max_time := 1500.0
var next_think := 1.0
var next_send := 120.0
var harv_lost := 0
var harv_seen := 0
var t1500 := -1.0
var ring_spot := {}


func _init(m) -> void:
	main = m
	G.seed_game(int(OS.get_environment("SEED") if OS.get_environment("SEED") != "" else "1"))
	if OS.get_environment("MAX_TIME") != "":
		max_time = float(OS.get_environment("MAX_TIME"))
	G.sim_speed = 4.0
	if main.level.is_empty():   # skirmish: roll the enemy brain like a normal game (main.gd does this only outside tests)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(OS.get_environment("SEED") if OS.get_environment("SEED") != "" else "1")
		main.ai.intel = main.AiScript.roll_intel(rng, G.Features.difficulty())
		main.ai.general = main.AiScript.roll_general(rng)


func _count(kind: String, team := 0) -> int:
	var n := 0
	for u in G.units:
		if u.team == team and u.alive and u.kind == kind:
			n += 1
	return n


func _spot(kind: String, hq) -> Variant:
	var size: Vector2i = G.BUILDINGS[kind]["size"]
	var base: Vector2i = hq.cell0
	for r in range(4, 20, 2):
		for dx in range(-r, r + 1, 2):
			for dz in range(-r, r + 1, 2):
				if absi(dx) != r and absi(dz) != r:
					continue
				var c := base + Vector2i(dx, dz)
				if G.area_free(c, size):
					return c
	return null


func _unlocked(kind: String) -> bool:
	var lv: Dictionary = main.level
	return lv.is_empty() or kind in lv.get("unlocks", [])


func _think() -> void:
	var hq = null
	for b in G.buildings:
		if b.team == 0 and b.kind == "hq" and b.alive:
			hq = b
	if hq == null:
		return
	# Build order: first missing item from ORDER (second "power" means two plants).
	var have := {}
	for entry in ORDER:
		have[entry] = have.get(entry, 0) + 1
	var seen := {}
	for kind in ORDER:
		seen[kind] = seen.get(kind, 0) + 1
		if not _unlocked(kind) or G.count_buildings(0, kind, false) >= seen[kind]:
			continue
		if G.money[0] >= G.BUILDINGS[kind]["cost"] and G.can_build(0, kind):
			var c = _spot(kind, hq)
			if c != null:
				G.money[0] -= G.BUILDINGS[kind]["cost"]
				G.world.spawn_building(kind, 0, c, false)
		break   # one building at a time, in order
	var harv := _count("harvester")
	if harv < harv_seen:
		harv_lost += harv_seen - harv
	harv_seen = maxi(harv_seen, harv) if harv >= harv_seen else harv
	if harv < 2 and _unlocked("harvester") and G.can_train(0, "harvester") and G.queues[0]["factory"].count("harvester") == 0 and G.money[0] >= 900:
		G.queue_unit(0, "harvester")
	var mix_b := ["trooper", "trooper", "rocket"]
	var mix_f := ["tank", "tank", "buggy"]
	if G.queues[0]["barracks"].size() < 2:
		var k: String = mix_b[G.grng.randi() % mix_b.size()]
		if _unlocked(k) and G.can_train(0, k):
			G.queue_unit(0, k)
	if G.queues[0]["factory"].size() < 2:
		var k2: String = mix_f[G.grng.randi() % mix_f.size()]
		if _unlocked(k2) and G.can_train(0, k2):
			G.queue_unit(0, k2)
	if G.time >= next_send:
		var army: Array = G.units.filter(func(u): return u.team == 0 and u.alive and u.weapon != "")
		if army.size() >= ARMY_SEND:
			var tgt = null
			for b in G.buildings:
				if b.team == 1 and b.alive:
					tgt = b
					if b.kind == "hq":
						break
			if tgt != null:
				G.issue(0, {"type": "amove", "units": army, "pos": tgt.position, "sim": true})
			next_send = G.time + 45.0


var _trace_t := 0.0


func tick(_delta: float) -> bool:
	if OS.get_environment("MISSION_TRACE") == "1" and G.time >= _trace_t:
		_trace_t = G.time + 30.0
		print("TRACE t=%d money=%d earned=%d bld=%d harv=%d army=%d" % [G.time, G.money[0], G.earned[0], G.count_buildings(0, "", false), _count("harvester"), G.units.filter(func(u): return u.team == 0 and u.weapon != "").size()])
	if t1500 < 0.0 and G.earned[0] >= 1500:
		t1500 = G.time
	if G.time >= next_think:
		next_think = G.time + 2.0
		_think()
	if G.game_over or G.time >= max_time:
		var win: bool = G.game_over and main._level_cond(main.level.get("win", {"type": "destroy_enemy_buildings"}))
		var res := "win" if win else ("lose" if G.game_over else "timeout")
		print("MISSION level=%s seed=%s diff=%s result=%s game_s=%d harv_lost=%d t1500=%d lost=%s earned=%d" % [
			str(main.level.get("id", 0)), OS.get_environment("SEED"), str(G.Features.difficulty()), res,
			int(G.time), harv_lost, int(t1500), str(G.lost), G.earned[0]])
		return true
	return false
