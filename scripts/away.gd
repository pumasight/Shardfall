# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #75: AWAY MODE. F6 hands the base to the staff while you are away:
##   - idle squads hold near the Command Center (never further than RANGE from it),
##   - the Quartermaster keeps building on a "defence, cautious" doctrine,
##   - a trouble alarm (HQ low, half the army gone, power lost) pauses the game once,
##   - any order you give a unit takes its squad back (the squad is locked, like a takeover),
##   - F6 again returns control and prints "While you were away".
## Tactical pause is not used, and the staff never sends units to attack.

const RANGE := 35.0           # metres from the HQ that defenders may hold
const THINK_EVERY := 4.0      # seconds between hold checks
const TROUBLE_HQ := 0.4       # HQ hp fraction that raises the alarm
const PAUSE_ON_TROUBLE := true
const MAX_EVENTS := 30

var team: int
var on := false
var trouble := false
var _t := 0.0
var _t0 := 0.0               # game time when away mode started
var _start := {}             # counts when it started (credits, army, harvesters, buildings, power)
var _events: Array = []      # short notes for the return summary
var _taken: Array = []       # squads this mode locked because you gave them an order
var _saved := {}             # Quartermaster and doctrine settings to restore on return


func _init(t: int) -> void:
	team = t


## The Command Center of this team, or null.
func hq():
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == team and b.kind == "hq":
			return b
	return null


func enter(st) -> void:
	if not G.Features.on("away"):
		G.hud.message("Away mode is switched off (feature switches, F4).", Color(0.8, 0.8, 0.8))
		return
	if hq() == null:
		G.hud.message("Away mode needs a Command Center.", Color(0.8, 0.8, 0.8))
		return
	on = true
	trouble = false
	_t = 0.0
	_t0 = G.time
	_events = []
	_taken = []
	_saved = {"qm": st.qm_auto, "priority": st.priority, "risk": st.risk}
	st.qm_auto = true
	st.priority = "defence"
	st.risk = "cautious"
	_start = _snapshot()
	G.hud.set_chip("AWAY MODE - staff in command")
	G.hud.message("AWAY MODE on: the staff holds the base. Press F6 to come back.", Color(0.6, 0.9, 1.0))


## Returns the summary lines ("While you were away ...") and gives control back.
func leave(st) -> Array:
	on = false
	for sq in _taken:
		sq.locked = false
	_taken = []
	st.qm_auto = _saved["qm"]
	st.priority = _saved["priority"]
	st.risk = _saved["risk"]
	var secs := int(G.time - _t0)
	var now := _snapshot()
	var lines: Array = ["While you were away (%d:%02d):" % [secs / 60, secs % 60]]
	lines.append("  credits %+d, army %+d, harvesters %+d, buildings %+d" % [
		now["money"] - _start["money"], now["units"] - _start["units"],
		now["harv"] - _start["harv"], now["bld"] - _start["bld"]])
	for e in _events:
		lines.append("  " + e)
	if _events.is_empty():
		lines.append("  nothing needed you")
	for l in lines:
		G.hud.message(l, Color(0.6, 0.9, 1.0))
	return lines


func think(delta: float, st) -> void:
	_t += delta
	var h = hq()
	if h == null:
		return
	if _t < THINK_EVERY:
		return
	_t = 0.0
	_check_trouble(h)
	for sq in G.squads[team]:
		var list: Array = sq.living()
		if sq.locked or list.is_empty():
			continue
		var c := _centre(list)
		var near: bool = c.distance_to(h.position) <= RANGE
		if sq.holding and near and sq.hold_pos.distance_to(h.position) <= RANGE:
			continue
		# Pull the squad back inside the defence radius (or hold where it stands if it is already there).
		var p: Vector3 = h.position + (c - h.position).limit_length(RANGE * 0.6)
		sq.hold(p)


## A player order to units takes their squads off the staff until they are given back.
func player_order(units: Array) -> void:
	if not on:
		return
	for u in units:
		var sq = u.squad
		if sq == null or sq.locked:
			continue
		sq.locked = true
		sq.holding = false
		_taken.append(sq)
		_note("%s: your order took it off the staff." % sq.name)


func _check_trouble(h) -> void:
	if trouble:
		return
	var why := ""
	if h.hp < h.max_hp * TROUBLE_HQ:
		why = "the Command Center is at %d%%" % int(100.0 * h.hp / h.max_hp)
	else:
		var now := _snapshot()
		if int(_start["units"]) > 0 and int(now["units"]) * 2 < int(_start["units"]):
			why = "more than half the army is gone"
		elif bool(_start["power"]) and not bool(now["power"]):
			why = "power is lost"
	if why == "":
		return
	trouble = true
	var msg := "AWAY ALERT: base in trouble, %s." % why
	_note(msg)
	G.hud.set_chip("AWAY MODE - BASE IN TROUBLE")
	G.hud.message(msg, Color(1.0, 0.35, 0.3))
	var main = G.hud.main
	if PAUSE_ON_TROUBLE and main != null and not G.paused:
		main._toggle_pause()


func _note(text: String) -> void:
	if _events.size() < MAX_EVENTS:
		_events.append(text)


func _snapshot() -> Dictionary:
	var units := 0
	var harv := 0
	var bld := 0
	for u in G.units:
		if is_instance_valid(u) and u.alive and u.team == team:
			if u.kind == "harvester":
				harv += 1
			else:
				units += 1
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == team:
			bld += 1
	return {"money": G.money[team], "units": units, "harv": harv, "bld": bld, "power": G.has_power(team)}


func _centre(list: Array) -> Vector3:
	var c := Vector3.ZERO
	for m in list:
		c += m.position
	return c / float(list.size())
