# Shardfall - GPL-3.0-or-later
## Tim 2026-12-24: the player's officers run their own squads by default. They act on their own hold proposals and
## nobody stands idle while the base is under attack; attacks stay the player's call. Tim 2026-12-26: the first three
## guard the base until the player orders them, officers 4-10 also choose their own jobs (officers_auto.gd). A squad the player orders is his until Enter hands it back; an Enter-taken squad is never moved.
extends RefCounted

const PointMan = preload("res://scripts/point_man.gd")
const THREAT_RANGE := 20.0   # an enemy this close to one of our buildings is an attack on the base
const CALM_SECS := 8.0       # this long without one = the attack is over
const EVERY := 1.0
const IDLE_SECS := 10.0    # one of the first three stands about this long before he goes on guard at the base
const POST_THREAT := 20.0  # an enemy this close to a squad on its post is attacking it

var team: int
var auto = null
var crew = null              # one_commander.gd: who joins the player's attack, who is home for supplies
var called := {}             # squad -> what it was doing: {"holding": bool, "pos": Vector3, "defend": building}
var _t := 0.0
var _calm := 0.0
var _idle := {}             # squad -> seconds with nothing to do
var _post_calm := {}        # squad -> {"left": set off on the player's order, "calm": seconds done and safe}


func _init(t: int) -> void:
	team = t
	auto = preload("res://scripts/officers_auto.gd").new(t)
	crew = preload("res://scripts/one_commander.gd").new(t)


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
	_guard_home(step)
	_posts(step)
	PointMan.think(team)
	var at = _attacked_spot()
	if at != null:
		_calm = 0.0
		_call_out(at)
	elif not called.is_empty() and not called.keys().any(func(q): return q.look.has("man")):   # he looks first, then they go back
		_calm += step
		if _calm >= CALM_SECS:
			_stand_down()
	crew.think(step, auto, called)
	var away := called.duplicate()
	away.merge(crew.joined)
	away.merge(crew.refill)
	auto.think(at != null or not called.is_empty(), away)


## One of the first three with nothing to do guards the base or a harvester: he waits there for the player.
func _guard_home(step: float) -> void:
	for sq in G.squads[team]:
		if not _at_a_loose_end(sq):
			_idle.erase(sq)
			continue
		_idle[sq] = _idle.get(sq, 0.0) + step
		if _idle[sq] >= IDLE_SECS:
			_idle.erase(sq)
			sq.set_role(_guard_role(sq))
			sq.auto_job = "free"


## The biggest guards the Command Center, the next a harvester (without income there is no base), the rest the base.
func _guard_role(sq) -> String:
	if crew.on():
		return "defense"   # the player's own squad waits at the base; harvesters are the others' work
	var taken := func(r: String) -> bool:
		return G.squads[team].any(func(q): return q != sq and q.role == r and not q.living().is_empty())
	var bigger: bool = G.squads[team].any(func(q): return q != sq and _at_a_loose_end(q) and q.living().size() > sq.living().size())
	if (taken.call("defense") or bigger) and not taken.call("escort") and not G.units_of(team, "harvester").is_empty():
		return "escort"
	return "defense"


func _at_a_loose_end(sq) -> bool:
	if sq.auto_job != "free" or sq.is_automatic() or sq.role != "none" or sq.holding or sq.defend_b != null \
			or not sq.objective.is_empty() or sq.locked or sq.yours or sq.patrolling or not sq.post.is_empty() or called.has(sq):
		return false
	var men: Array = sq.living()
	# Most of them, not all: in a mixed company somebody is always stepping back into place.
	return men.filter(func(m): return m.is_free_for_staff()).size() * 2 > men.size() and not men.any(func(m): return m.target != null) \
		and not G.Reinforce.is_forward(sq, sq._home())   # one standing far out waits there


## Squads with a post: go back after the player's push, and warn once when one is about to be overrun.
func _posts(step: float) -> void:
	for sq in G.squads[team]:
		var men: Array = sq.living()
		if men.is_empty() or sq.locked:
			_post_calm.erase(sq)
			continue
		if not sq.post.is_empty():
			var st: Dictionary = _post_calm.get_or_add(sq, {"left": false, "calm": 0.0})
			var busy: bool = not men.all(func(m): return m.order == "idle" and m.target == null)
			st["left"] = st["left"] or busy
			var safe: bool = not busy and G.find_enemy(team, sq._centre(), POST_THREAT, true) == null
			st["calm"] = st["calm"] + step if safe and st["left"] else 0.0
			if st["calm"] >= CALM_SECS:
				_post_calm.erase(sq)
				sq.return_to_post()
		elif sq.on_post():
			_post_calm.erase(sq)
			if G.find_enemy(team, sq._centre(), POST_THREAT, true) == null:
				sq.post_warned = false
			elif not sq.post_warned and men.size() * 2 <= sq._peak:
				sq.post_warned = true
				G.hud.alert("%s: we are about to lose our post." % sq.name, Color(1.0, 0.55, 0.4), sq._centre())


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
		if crew.has(sq) or (crew.on() and sq.yours and sq == crew.commander()):
			continue   # attacking or refilling; and the commander stands where the player put him
		var men: Array = sq.living()
		# On the march to a job he chose himself: the base comes first.
		var own_march: bool = not called.has(sq) and not sq.yours and sq.auto_job in ["escort", "high", "forward"]
		if men.is_empty() or sq.locked or sq.look.has("man") or not men.all(func(m): return m.target == null and (m.order == "idle" or own_march)):
			continue   # taken with Enter, or already marching or fighting
		if men.filter(func(m): return G.level_at(m.position) > 0).size() * 2 >= men.size():
			continue   # the hill guard stays on its hill
		if not called.has(sq):
			called[sq] = {"holding": sq.holding, "pos": sq.hold_pos, "defend": sq.defend_b, "auto": sq.auto_job}
			G.hud.alert("%s: the base is under attack, moving to help." % sq.name, Color(1.0, 0.8, 0.5))
		sq._go_attack(at)


func _stand_down() -> void:
	for sq in called:
		var was: Dictionary = called[sq]
		sq.look.erase("man")
		if sq.living().is_empty() or sq.locked or not sq.post.is_empty():
			continue   # a squad the player has since ordered goes back by _posts, not here
		if sq.auto_job != was["auto"]:
			continue   # the player gave it another job meanwhile
		if was["defend"] != null and is_instance_valid(was["defend"]) and was["defend"].alive:
			sq.defend(was["defend"])
		elif was["holding"]:
			sq._go_hold(was["pos"])
		else:
			sq._go_hold(sq._home())
		sq.auto_job = was["auto"]
	called = {}
	_calm = 0.0
