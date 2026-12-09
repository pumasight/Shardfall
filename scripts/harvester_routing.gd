# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #173c: smarter harvester choices (switch: harvester_routing). Team-neutral, the same for both sides.
## Field score = distance x crowding x danger (lower wins); refinery score = distance + a queue penalty.

const CROWD_PER_WORKER := 0.35   # each other harvester already working a field adds this share to its cost
const DANGER_MULT := 2.0         # a field with a seen enemy fighter near it counts this many times farther
const CLUSTER_R := 20.0         # shards this close count as one field
const DANGER_RADIUS := 22.0      # m from the field centre
const QUEUE_PENALTY := 18.0      # m of "distance" per harvester already waiting at a refinery
const DANGER_KINDS_OFF := ["harvester", "scout", "sensor", "medic", "collector"]


## Score for harvester `h` heading to field `c` (distance in metres, then scaled). `others` = harvesters of the team.
static func field_score(h, c, dist: float, others: Array) -> float:
	var workers := 0
	for o in others:
		if o != h and o.alive and (o.hstate == "to_field" or o.hstate == "mining") \
				and o.crystal != null and is_instance_valid(o.crystal) \
				and o.crystal.position.distance_squared_to(c.position) < CLUSTER_R * CLUSTER_R:
			workers += 1
	var s := dist * (1.0 + CROWD_PER_WORKER * workers)
	if not c.is_wreck and danger(h.team, c.position):
		s *= DANGER_MULT
	return s


## True when a fighter this team can see is close to p.
static func danger(team: int, p: Vector3) -> bool:
	for u in G.units_near(p, DANGER_RADIUS):
		if u.team != team and u.alive and not DANGER_KINDS_OFF.has(u.kind):
			if G.side_sees(team, u.position, u.radius):
				return true
	return false


## Nearest own refinery, but each harvester already heading there or unloading adds a penalty.
static func pick_refinery(h, others: Array):
	var best = null
	var bs := INF
	for b in G.buildings:
		if b.team != h.team or not b.alive or b.constructing or b.kind != "refinery":
			continue
		var waiting := 0
		for o in others:
			if o != h and o.alive and o.refinery == b and (o.hstate == "to_ref" or o.hstate == "unload"):
				waiting += 1
		var s: float = h.position.distance_to(b.position) + QUEUE_PENALTY * waiting
		if s < bs:
			bs = s
			best = b
	return best


static func team_harvesters(team: int) -> Array:
	var out: Array = []
	for u in G.units:
		if u.team == team and u.kind == "harvester":
			out.append(u)
	return out
