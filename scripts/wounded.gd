# Shardfall - GPL-3.0-or-later
extends RefCounted
## Tim 2026-12-24: after a fight, badly hurt soldiers leave their squad and go to be healed (War Factory, else
## Command Center: the game's own healing spot), which frees
## their place for a fresh man. Once healed he may be taken into a squad.
## A badly hurt commander goes too: the highest-ranked fit soldier acts for him until he is back (the squad
## keeps its patrol / hold / guard job). If most of the squad is badly hurt, they all go back together.
## Same rule for both teams.

const EVERY := 2.0
const HURT := 0.5         # below this share of health he goes back
const HEALED := 0.9       # at or above this he is fit again 
const FOE_RANGE := 22.0   # m: an enemy this close means the fight is not over
const REJOIN := 9.0       # m from the acting commander: the healed one takes over again
const POST := 7.5         # m from the building: inside the 9 m where idle units heal (unit.gd)
static var _t := [0.0, 0.0]


static func tick(team: int, delta: float) -> void:
	_t[team] += delta
	if _t[team] < EVERY:
		return
	_t[team] = 0.0
	for q in G.squads[team]:
		_commander(team, q)
	for u in G.units_of(team):
		if not u.alive or u.armor != "infantry" or u.weapon == "" or u.flying:
			continue
		if u.away_from != null:
			continue   # a commander away healing: _commander looks after him
		if u.convalescing:
			if u.hp >= u.max_hp * HEALED:
				u.convalescing = false   # fit again: stragglers.gd takes him back into a squad
			continue
		if u.hp >= u.max_hp * HURT or u.hurt_t > 0.0 or u.garrison or u.riding != null:
			continue
		var sq = u.squad
		if sq != null and (sq.locked or sq.healing or sq.leader == u):
			continue
		if G.find_enemy(team, u.position, FOE_RANGE, true) != null:
			continue
		var home = u._home_base()
		if home == null:
			continue
		if sq != null:
			sq.remove(u)
		u.convalescing = true
		_send_home(team, [u], home)


static func _send_home(team: int, units: Array, home) -> void:
	var away: Vector3 = units[0].position - home.position
	away.y = 0.0
	var spot: Vector3 = home.position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * POST
	G.issue(team, {"type": "move", "units": units, "pos": G.cell_center(G.nearest_open(G.cell_of(spot))), "auto": true, "from_squad": true})


static func _badly(u) -> bool:
	return u.hp < u.max_hp * HURT


static func _needs_walk(u, home) -> bool:
	return u.order == "idle" and u.target == null and u.hp < u.max_hp * HEALED and u.position.distance_to(home.position) > 9.0


static func _commander(team: int, sq) -> void:
	var list: Array = sq.living()
	if sq.away != null:
		_away_commander(team, sq, list)
		return
	if list.is_empty():
		sq.healing = false
		return
	if sq.healing:
		var foot: Array = list.filter(func(u): return u.armor == "infantry")
		if foot.all(func(u): return u.hp >= u.max_hp * HEALED):
			sq.healing = false   # fit again: the squad goes back to its job
			return
		for u in foot:
			var base = u._home_base()
			if base != null and _needs_walk(u, base):
				_send_home(team, [u], base)
		return
	var lead = sq.leader
	if sq.locked or lead == null or not is_instance_valid(lead) or not _badly(lead) or lead.garrison or lead.riding != null:
		return
	for u in list:   # wait until the fighting has stopped
		if u.hurt_t > 0.0 or G.find_enemy(team, u.position, FOE_RANGE, true) != null:
			return
	var home = lead._home_base()
	if home == null:
		return
	if list.filter(_badly).size() * 2 > list.size():
		sq.healing = true
		sq.sortie = {}
		_send_home(team, list, home)
		return
	var acting = null
	for u in list:
		if u == lead or u.armor != "infantry" or u.weapon == "" or _badly(u):
			continue
		if acting == null or u.rank > acting.rank or (u.rank == acting.rank and u.hp > acting.hp):
			acting = u
	if acting == null:
		return
	sq.hand_over(acting)
	_send_home(team, [lead], home)


static func _away_commander(team: int, sq, list: Array) -> void:
	var c = sq.away
	if not is_instance_valid(c) or not c.alive:
		sq.away = null   # the acting commander keeps the squad
		return
	if c.hp < c.max_hp * HEALED:
		var home = c._home_base()
		if home != null and _needs_walk(c, home):
			_send_home(team, [c], home)
	elif list.is_empty() or c.position.distance_to(sq.leader.position) <= REJOIN:
		sq.take_back(c)
	else:
		G.issue(team, {"type": "move", "units": [c], "pos": sq.leader.position, "auto": true, "from_squad": true})
