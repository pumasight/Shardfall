# Shardfall - GPL-3.0-or-later
extends RefCounted

const GroupTools = preload("res://scripts/group_tools.gd")
## Job change #74: idle units. A player unit that has been standing idle for IDLE_REMIND seconds gets a reminder
## (message + HUD count, the "." key selects them). If it is STILL idle ASSIGN_AFTER seconds later, the game gives it
## a defensive job, as a quartermaster would: combat units move to a point in front of the HQ, harvesters go back to
## the nearest crystal field with stock. Nothing attacks, nothing travels far. Backspace undoes the last batch.
## All orders go through G.issue with "auto": true, so they do not count as the player's orders.

const IDLE_REMIND := 45.0      # s idle before the first reminder
const REMIND_GAP := 60.0       # s between reminders
const ASSIGN_AFTER := 60.0     # s after the reminder before auto-assign
const UNDO_TIME := 120.0       # s an undone unit stays idle, with no auto-assign
const GAP_OK := 5.0            # s a unit may be busy (order flicker) before its idle timers reset
const RECENT_ORDER := G.POSTED_SECS     # s after a player order during which a unit is not idle
const DEFEND_DIST := 10.0      # m in front of the HQ, toward the enemy HQ
const REMIND_KINDS_ONLY := ["bomber", "spy", "lure"]   # one-use or special: remind only, never assign

var start_after := 120.0       # no reminders in the first 2 minutes of a game (tests set 0)
var assign_runs := 0           # auto-assign batches made (tests / debug)
var reminders := 0             # reminders shown (tests / debug)
var idle_t := {}               # unit -> seconds idle (only units idle right now)
var warned := {}               # unit -> game time of the reminder it was in
var assigned := {}             # unit -> game time it was auto-assigned
var no_assign := {}            # unit -> game time before which it is not auto-assigned again
var last_batch: Array = []     # units from the most recent auto-assign (for undo)
var reminded_t := -1000.0
var gone := {}                 # unit -> seconds it has been away from idle (see tick)


## True when the unit is idle in the sense of #74: standing still with no job the player set.
func is_idle(u) -> bool:
	return is_instance_valid(u) and u.alive and u.team == G.PLAYER and u.order == "idle" \
		and u.waypoints.is_empty() and not u.hold_ground and not u.garrison and u.riding == null \
		and u.ferry_goal == null and not u.deployed and not u.convalescing \
		and not (u.squad != null and (u.squad.holding or u.squad.locked or u.squad.led())) \
		and G.time - u.last_order_t >= RECENT_ORDER


## Call once per simulated step (not while paused). dt is game seconds.
func tick(dt: float, groups: Dictionary) -> void:
	if not G.Features.on("idle_assign"):
		return
	var now: float = G.time
	var idle_now := {}
	for u in G.units:
		if is_idle(u):
			idle_now[u] = true
	# A unit that is busy for a moment keeps its timers (squad and base logic can flicker the order); it loses them
	# after GAP_OK seconds away from idle.
	for u in idle_t.keys():
		if idle_now.has(u):
			gone.erase(u)
		else:
			gone[u] = gone.get(u, 0.0) + dt
			if gone[u] > GAP_OK or not is_instance_valid(u):
				idle_t.erase(u)
				warned.erase(u)
				gone.erase(u)
	for u in idle_now:
		idle_t[u] = idle_t.get(u, 0.0) + dt
	# A player order given after an auto-assign takes the unit back from auto-assign.
	for u in assigned.keys():
		if not is_instance_valid(u) or not u.alive or u.last_order_t > assigned[u]:
			assigned.erase(u)
	# Reminder: units idle long enough that are not already doing an auto job.
	var remind: Array = []
	for u in idle_now:
		if not assigned.has(u) and idle_t[u] >= IDLE_REMIND:
			remind.append(u)
	G.hud.set_idle_count(remind.size())
	if now >= start_after and not remind.is_empty() and now - reminded_t >= REMIND_GAP:
		reminded_t = now
		reminders += 1
		for u in remind:
			if not warned.has(u):   # keep the first reminder time: the assign clock runs from it
				warned[u] = now
		G.hud.alert("%d idle unit%s waiting for orders. Press . to find them." % [remind.size(), "" if remind.size() == 1 else "s"], Color(1.0, 0.85, 0.4))
	# Auto-assign: warned units still idle after ASSIGN_AFTER seconds.
	var due: Array = []
	for u in warned.keys():
		if idle_now.has(u) and not assigned.has(u) and now - warned[u] >= ASSIGN_AFTER \
				and now >= no_assign.get(u, -1.0) and not REMIND_KINDS_ONLY.has(u.kind):
			due.append(u)
	if not due.is_empty():
		_assign(due, groups)


## Selects every idle player unit (for the "." key). Returns the list; main.gd selects it and centres the camera.
func find_idle() -> Array:
	var out: Array = []
	for u in idle_t.keys():
		if is_instance_valid(u) and u.alive:
			out.append(u)
	return out


## Backspace: give the last auto-assigned units back. They stay idle and are not auto-assigned for UNDO_TIME.
func undo(groups: Dictionary) -> String:
	var now: float = G.time
	var n := 0
	for u in last_batch:
		if is_instance_valid(u) and u.alive and assigned.has(u):
			G.issue(G.PLAYER, {"type": "stop", "units": [u], "auto": true, "from_squad": true})
			no_assign[u] = now + UNDO_TIME
			assigned.erase(u)
			n += 1
			for g in groups.keys():
				groups[g].erase(u)
	for g in groups.keys():
		if groups[g].is_empty():
			groups.erase(g)
	last_batch = []
	if n == 0:
		return "Nothing to undo."
	return "Auto-assign undone: %d unit%s stay idle for 2 minutes." % [n, "" if n == 1 else "s"]


func _assign(units: Array, groups: Dictionary) -> void:
	assign_runs += 1
	var now: float = G.time
	var combat: Array = []
	var miners := 0
	last_batch = []
	for u in units:
		if u.kind == "harvester":
			var c = _nearest_crystal(u.position)
			if c != null:
				G.issue(G.PLAYER, {"type": "harvest", "units": [u], "target": c, "auto": true, "from_squad": true})
				miners += 1
				_mark(u, now)
		else:
			combat.append(u)
	var base := _defend_point()
	for i in combat.size():
		var u = combat[i]
		var off := Vector3(float(i % 3) * 2.5 - 2.5, 0.0, float(i / 3) * 2.5)
		G.issue(G.PLAYER, {"type": "move", "units": [u], "pos": base + off, "auto": true, "from_squad": true})
		_mark(u, now)
	var g := 0
	for n in range(1, 10):
		if not groups.has(n):
			g = n
			break
	if g > 0 and not combat.is_empty():
		GroupTools.assign(groups, g, combat, false)
	var total: int = miners + combat.size()
	var where := ""
	if not combat.is_empty():
		where = " to defend the base%s" % (" (Group %d)" % g if g > 0 else "")
	var txt := "Assigned %d idle unit%s" % [total, "" if total == 1 else "s"]
	if miners > 0:
		txt += ", %d back to the crystals" % miners
	G.hud.message(txt + where + ". U / Backspace undoes it.", Color(0.6, 1.0, 0.7))


func _mark(u, now: float) -> void:
	assigned[u] = now
	warned.erase(u)
	last_batch.append(u)


## A point DEFEND_DIST in front of the player HQ, toward the enemy HQ (flat ground).
func _defend_point() -> Vector3:
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	if hq == null:
		return Vector3.ZERO
	var dir := Vector3(1.0, 0.0, 0.0)
	var eh = G.nearest_building(G.ENEMY, "hq", hq.position)
	if eh != null:
		dir = Vector3(eh.position.x - hq.position.x, 0.0, eh.position.z - hq.position.z).normalized()
	var p: Vector3 = hq.position + dir * DEFEND_DIST
	return Vector3(p.x, 0.0, p.z)


func _nearest_crystal(from: Vector3):
	var best = null
	var best_d := INF
	for c in G.crystals:
		if is_instance_valid(c) and c.amount > 0.0:
			var d: float = c.position.distance_to(from)
			if d < best_d:
				best_d = d
				best = c
	return best
