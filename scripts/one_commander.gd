# Shardfall - GPL-3.0-or-later
## Tim 2026-12-30 (docs/design/ONE-COMMANDER.md): "i cant control more than one, so perhaps only 1 commander and the
## rest are just automated". The first squad is the player's; the others find their own work (officers_auto.gd). They
## still never start an attack: squads near him join HIS attack and go back to their work when it is over. Any of them
## goes home to refill by itself. A squad the player sends somewhere runs itself again once it has stood there a while.
extends RefCounted

const JOIN_RANGE := 45.0    # m from the commander: squads this near join, also those he passes on the way
const JOIN_SUPPLY := 50.0   # a squad below this does not join
const CALM_SECS := 8.0      # his men idle this long: the attack is over
const BESIDE := 9.0         # m to his left and right, so the squads do not walk through each other
const CATCH_UP := 6.0       # m he moves before the others get a new order
const FULL := 95.0          # refilled
const REFILL_AT := 20.0     # m from the Command Center, on the side the squad came from
const HAND_BACK := 30.0     # s idle after the player's move order
const THREAT := 20.0        # m: an enemy this near is no moment to leave
const BUSY_JOBS := ["base", "harvester", "escort"]   # these stay behind

var team: int
var push = null        # the commander's squad while he attacks
var joined := {}       # squad -> what it did before (note)
var refill := {}       # the same, for squads on the way home for supplies
var _calm := 0.0
var _spot := {}        # joined squad -> where it was last sent
var _idle := {}        # squad -> seconds idle after a player order
var _told := false


func _init(t: int) -> void:
	team = t


static func on() -> bool:
	return G.Features.on("one_commander")


## The player's squad: the first one with anybody left, so the next takes over when it is wiped out.
func commander():
	for sq in G.squads[team]:
		if not sq.living().is_empty():
			return sq
	return null


func has(sq) -> bool:
	return joined.has(sq) or refill.has(sq)


## Once a second from officers_lead.gd. `called`: squads out helping the base.
func think(step: float, auto, called: Dictionary) -> void:
	if not on():
		return
	var boss = commander()
	if not _told and boss != null and team == G.PLAYER:
		_told = true
		G.hud.message("%s is your commander. The others run themselves and join when he attacks." % boss.name, Color(1.0, 0.85, 0.4))
	_push(step, boss, auto, called)
	_supplies(auto, called)
	_hand_back(step)


## G.issue: the player gave this squad an order.
func ordered(sq, type: String) -> void:
	if not on():
		return
	if has(sq):   # his now
		joined.erase(sq)
		refill.erase(sq)
	if sq != commander():
		return
	if type in ["attack", "amove"]:
		push = sq
		_calm = 0.0
	else:
		_end()


func _push(step: float, boss, auto, called: Dictionary) -> void:
	if push == null:
		return
	if boss != push or not (push.yours or push.locked):   # wiped out, or handed back
		_end()
		return
	var men: Array = push.living()
	_calm = _calm + step if men.all(func(m): return m.order == "idle" and m.target == null) else 0.0
	if _calm >= CALM_SECS:
		_end()
		return
	for sq in G.squads[team]:
		if _can_join(sq, auto, called):
			joined[sq] = _note(sq)
			_free(sq, "join")
			G.hud.message("%s: joining your attack." % sq.name, Color(0.7, 0.9, 1.0))
	var foe = null
	for m in men:
		if m.target != null and is_instance_valid(m.target):
			foe = m.target
			break
	var i := 0
	for sq in joined.keys():
		var own: Array = sq.living()
		if own.is_empty() or sq.locked or sq.yours:
			joined.erase(sq)
			continue
		i += 1
		if own.any(func(m): return m.target != null):
			continue
		var to: Vector3 = foe.position if foe != null else push._centre() + _side(i)
		var idle: bool = own.all(func(m): return m.order == "idle")
		if sq._centre().distance_to(to) > BESIDE and (idle or _spot.get(sq, Vector3.INF).distance_to(to) > CATCH_UP):
			_spot[sq] = to
			sq._go_attack(G.cell_center(G.nearest_open(G.cell_of(to))))


## First left of him, then right, then further out.
func _side(i: int) -> Vector3:
	var foe := G.nearest_building(1 - team, "", push._centre()) as Node3D
	var dir: Vector3 = (foe.position - push._centre()) * Vector3(1, 0, 1) if foe != null else Vector3.RIGHT
	return dir.normalized().cross(Vector3.UP) * BESIDE * float((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0)


func _can_join(sq, auto, called: Dictionary) -> bool:
	return sq != push and not has(sq) and not sq.auto_job in BUSY_JOBS and auto._free(sq, called) \
		and sq._centre().distance_to(push._centre()) <= JOIN_RANGE \
		and not (G.Supply.on() and G.Supply.of_squad(sq) >= 0.0 and G.Supply.of_squad(sq) < JOIN_SUPPLY)


func _end() -> void:
	push = null
	_calm = 0.0
	_spot = {}
	var was := joined
	joined = {}
	for sq in was:
		if not sq.living().is_empty() and not sq.locked and not sq.yours:
			_back(sq, was[sq])


## A lull and low on supply: home, refill, back to what he was doing. Never the player's own squad: he is only warned.
func _supplies(auto, called: Dictionary) -> void:
	if not G.Supply.on():
		return
	for sq in G.squads[team]:
		if refill.has(sq) or called.has(sq) or not (joined.has(sq) or auto._free(sq, called)):
			continue
		var s: float = G.Supply.of_squad(sq)
		var hq = G.nearest_building(team, "hq", sq._centre())
		if s < 0.0 or s >= G.Supply.LOW or hq == null or sq.living().any(func(m): return m.target != null):
			continue
		var out: Vector3 = (sq._centre() - hq.position) * Vector3(1, 0, 1)
		if out.length() <= G.Supply.BASE_RADIUS * 0.8:
			continue   # already refilling
		refill[sq] = joined[sq] if joined.has(sq) else _note(sq)
		joined.erase(sq)
		_free(sq, "refill")
		sq._go_hold(G.cell_center(G.nearest_open(G.cell_of(hq.position + out.normalized() * REFILL_AT))))
		G.hud.message("%s: low on supply, going home to refill." % sq.name, Color(0.7, 0.9, 1.0))
	for sq in refill.keys():
		if sq.living().is_empty() or sq.locked or sq.yours:
			refill.erase(sq)
		elif G.Supply.of_squad(sq) >= FULL or G.nearest_building(team, "hq", sq._centre()) == null:
			var was: Dictionary = refill[sq]
			refill.erase(sq)
			_back(sq, was)


## Sent somewhere by the player and nothing more to do there. Hold, patrol, guard and Enter are standing orders: kept.
func _hand_back(step: float) -> void:
	for sq in G.squads[team]:
		var men: Array = sq.living()
		if not sq.yours or sq.locked or sq.holding or sq.patrolling or sq.defend_b != null or sq.role != "none" \
				or not sq.post.is_empty() or not sq.objective.is_empty() or men.is_empty() or not sq.is_automatic() \
				or not men.all(func(m): return m.order == "idle" and m.target == null and m.guard_of == null and m.plan.is_empty()) \
				or G.find_enemy(team, sq._centre(), THREAT, true) != null:
			_idle.erase(sq)
			continue
		_idle[sq] = _idle.get(sq, 0.0) + step
		if _idle[sq] >= HAND_BACK:
			_idle.erase(sq)
			sq.yours = false
			sq.auto_job = "free"
			G.hud.message("%s: done here, back to my own work." % sq.name, Color(0.7, 0.9, 1.0))


func _note(sq) -> Dictionary:
	return {"holding": sq.holding, "pos": sq.hold_pos, "defend": sq.defend_b, "auto": sq.auto_job, "role": sq.role}


func _free(sq, job: String) -> void:
	sq.set_role("none")
	sq._drop_objective()
	sq.defend_b = null
	sq.auto_job = job   # last: the lines above clear it


func _back(sq, was: Dictionary) -> void:
	if was["defend"] != null and is_instance_valid(was["defend"]) and was["defend"].alive:
		sq.defend(was["defend"])
	elif was["role"] != "none":
		sq.set_role(was["role"])
	elif was["holding"]:
		sq._go_hold(was["pos"])
	else:
		sq._go_hold(sq._home())
	sq.auto_job = was["auto"]
