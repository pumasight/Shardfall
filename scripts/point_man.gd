# Shardfall - GPL-3.0-or-later
## Tim 2026-12-27: raiders ran from the base and an officer chased them with his whole crew, right into a trap. So a
## squad run by its officer no longer follows an enemy away from what it guards. It stops at the edge, ONE soldier (never
## the officer) goes to look, and when he is hit, or sees several of them waiting, the whole squad pulls back; the player hears where. Officers do not
## attack from there on their own: that stays the player's call. Squads the player ordered are not touched.
extends RefCounted

const LINE := 26.0        # m from our nearest building (or the post): an enemy farther out than this has left the base
const EDGE := 16.0        # m: our men follow him this far, then stop
const LOOK := 34.0        # m past the line the point man goes at most
const LOOK_SECS := 20.0   # then he comes back, wherever he is
const LINGER := 4.0       # s he looks around when he is there
const FIGHT_NEAR := 25.0  # m: a friendly squad in a fight this close is helped, not scouted
const SEES := 20.0         # m round him: this many enemies (MANY) and nobody waits for the first shot
const MANY := 3
const MIN_MEN := 3        # a smaller squad does not split up, it just turns back
const REST := 20.0        # s after a look in which the squad turns back at the line without looking again


## His own doing: a job he chose, a standing role, or the call to the base. An attack the player ordered is none of these.
static func on(sq) -> bool:
	return G.Features.on("point_man") and sq.led() and not sq.locked and not sq.yours and not sq.healing \
		and not G.staff[sq.team].lead.crew.has(sq) and (sq.auto_job != "" or sq.role != "none" or G.staff[sq.team].lead.called.has(sq)) \
		and sq.post.is_empty() and not sq.patrolling and sq.sortie.is_empty()


static func think(team: int) -> void:
	for sq in G.squads[team]:
		if sq.look.has("man"):
			_watch(sq)
		elif on(sq):
			var to := _chased(sq)
			if to != Vector3.INF:
				_stop(sq, to)


## What the squad guards: the nearest own building, or its post or harvester when that is nearer.
static func _anchor(sq, p: Vector3) -> Vector3:
	var b = G.nearest_building(sq.team, "", p)
	var best: Vector3 = b.position if b != null else sq._home()
	var h = sq.role_target if sq.role == "escort" else null
	if h != null and is_instance_valid(h) and h.position.distance_to(p) < best.distance_to(p):
		best = h.position
	if sq.hold_pos != Vector3.ZERO and sq.hold_pos.distance_to(p) < best.distance_to(p):
		best = sq.hold_pos
	return best


## Where a member is running to beyond the line: after an enemy he sees, or to where one was seen last. INF = nobody does.
static func _chased(sq) -> Vector3:
	for m in sq.living():
		if m.position.distance_to(_anchor(sq, m.position)) <= EDGE:
			continue
		var to := Vector3.INF
		var t = m.target
		if t != null and is_instance_valid(t):
			if t.is_building or m.in_reach(t):
				continue
			to = t.position
		elif m.order == "amove" and sq.objective.is_empty():
			to = m.goal
		if to != Vector3.INF and to.distance_to(_anchor(sq, to)) > LINE and not _friends_fighting(sq, to):
			return to
	return Vector3.INF


static func _friends_fighting(sq, p: Vector3) -> bool:
	for q in G.squads[sq.team]:
		if q != sq and G.SquadAttack.in_contact(q) and q._centre().distance_to(p) < FIGHT_NEAR:
			return true
	return false


static func _stop(sq, to: Vector3) -> void:
	var from := _anchor(sq, to)
	var dir: Vector3 = (to - from) * Vector3(1.0, 0.0, 1.0)
	var edge: Vector3 = G.cell_center(G.nearest_open(G.cell_of(from + dir.normalized() * EDGE)))
	var man = _pick(sq)
	if man == null or G.time < float(sq.look.get("rest", -INF)):
		_back(sq, edge)
		return
	var rest: Array = sq.living().filter(func(m): return m != man)
	var spot: Vector3 = G.cell_center(G.nearest_open(G.cell_of(from + dir.limit_length(LINE + LOOK))))
	sq.look = {"man": man, "edge": edge, "spot": spot, "t": G.time, "hit": false}
	G.issue(sq.team, {"type": "move", "units": rest, "pos": edge, "auto": true, "from_squad": true})
	G.issue(sq.team, {"type": "move", "units": [man], "pos": spot, "auto": true, "from_squad": true})
	sq.last_decision = "one man looks where they went"
	if G.hud != null:
		G.hud.message("%s: they are running, it may be a trap. One man goes to look." % _who(sq), Color(0.7, 0.9, 1.0))


## The healthiest foot soldier, never the officer or a medic.
static func _pick(sq):
	var men: Array = sq.living()
	if men.size() < MIN_MEN:
		return null
	var best = null
	for m in men:
		if m == sq.leader or m.weapon == "" or m.kind == "medic" or G.squad_class(m) == "vehicle":
			continue
		if best == null or m.hp > best.hp:
			best = m
	return best


## From G.notify_attacked: the first hit on anybody of a squad that is looking.
static func on_hit(victim) -> void:
	if not victim.is_building and victim.squad != null and victim.squad.look.has("man"):
		victim.squad.look["hit"] = true
		victim.squad.look["at"] = victim.position


static func _watch(sq) -> void:
	var l: Dictionary = sq.look
	if not on(sq):   # the player gave an order or took the squad: his word goes
		sq.look = {"rest": G.time + REST}
		return
	var lost: bool = not is_instance_valid(l["man"]) or not l["man"].alive
	if l["hit"] or lost:
		if G.hud != null:
			G.hud.alert("%s: our man in front was hit. It looks like a trap, we are pulling back." % _who(sq), Color(1.0, 0.7, 0.4), l.get("at", l["spot"]))
		sq.last_decision = "point man hit: pulled back"
		_back(sq, l["edge"])
		return
	var seen := 0
	for u in G.units_near(l["man"].position, SEES):
		if u.team != sq.team and u.alive and u.visible and u.weapon != "":
			seen += 1
	if seen >= MANY:
		if G.hud != null:
			G.hud.alert("%s: our man in front sees %d of them waiting. We are pulling back." % [_who(sq), seen], Color(1.0, 0.7, 0.4), l["man"].position)
		sq.last_decision = "point man saw %d enemies: pulled back" % seen
		_back(sq, l["edge"])
		return
	if not l.has("there") and l["man"].position.distance_to(l["spot"]) < 4.0:
		l["there"] = G.time
	if G.time - float(l.get("there", INF)) > LINGER or G.time - float(l["t"]) > LOOK_SECS:
		if G.hud != null:
			G.hud.message("%s: nobody there, going back." % _who(sq), Color(0.7, 0.9, 1.0))
		sq.last_decision = "point man saw nobody"
		_back(sq, l["edge"])


## Everybody to the building (or post) they came from. A plain move: nobody stops to fight on the way.
static func _back(sq, edge: Vector3) -> void:
	sq.look = {"rest": G.time + REST}
	sq.role_state = "set"
	sq._fighting = false
	sq._go_hold(sq.hold_pos if sq.hold_pos != Vector3.ZERO and sq.hold_pos.distance_to(edge) < LINE * 2.0 else G.cell_center(G.nearest_open(G.cell_of(_anchor(sq, edge)))))


static func _who(sq) -> String:
	return sq.officer if sq.officer != "" else "Squad " + sq.name
