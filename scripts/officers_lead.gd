# Shardfall - GPL-3.0-or-later
## Tim 2026-12-24: the player's officers run their own squads by default. They take a standing job (never "strike":
## attacks stay the player's call), act on their own hold proposals, and nobody stands idle while the base is under
## attack. A squad the player orders is his until Enter hands it back; an Enter-taken squad is never moved.
extends RefCounted

const THREAT_RANGE := 20.0   # an enemy this close to one of our buildings is an attack on the base
const CALM_SECS := 8.0       # this long without one = the attack is over
const EVERY := 1.0

var team: int
var called := {}             # squad -> what it was doing: {"holding": bool, "pos": Vector3, "defend": building}
var _t := 0.0
var _calm := 0.0


func _init(t: int) -> void:
	team = t


func on(staff) -> bool:
	return G.Features.on("officers_lead") and not staff.autopilot and not staff.off


func think(delta: float, staff) -> void:
	if not on(staff):
		return
	_t += delta
	if _t < EVERY:
		return
	var step := _t
	_t = 0.0
	var at = _attacked_spot()
	if at != null:
		_calm = 0.0
		_call_out(at)
	elif not called.is_empty():
		_calm += step
		if _calm >= CALM_SECS:
			_stand_down()


## Where an enemy is on one of our buildings, or null.
func _attacked_spot():
	for b in G.buildings_of(team):
		if b.alive and b.kind != "bridge":
			var foe = G.find_enemy(team, b.position, THREAT_RANGE, true)
			if foe != null:
				return foe.position
	return null


func _call_out(at: Vector3) -> void:
	for sq in G.squads[team]:
		var men: Array = sq.living()
		if men.is_empty() or sq.locked or not men.all(func(m): return m.order == "idle" and m.target == null):
			continue   # taken with Enter, or already marching or fighting
		if men.filter(func(m): return G.level_at(m.position) > 0).size() * 2 >= men.size():
			continue   # the hill guard stays on its hill
		if not called.has(sq):
			called[sq] = {"holding": sq.holding, "pos": sq.hold_pos, "defend": sq.defend_b}
			G.hud.alert("%s: the base is under attack, moving to help." % sq.name, Color(1.0, 0.8, 0.5))
		sq._go_attack(at)


func _stand_down() -> void:
	for sq in called:
		var was: Dictionary = called[sq]
		if sq.living().is_empty() or sq.locked:
			continue
		if was["defend"] != null and is_instance_valid(was["defend"]) and was["defend"].alive:
			sq.defend(was["defend"])
		elif was["holding"]:
			sq.hold(was["pos"])
		else:
			sq._go_hold(sq._home())
	called = {}
	_calm = 0.0
