# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #111 step 2: what an idle squad leader decides to do on their own. An objective is a
## Dictionary {"kind", "target" (building / harvester / bridge or null), "pos", "label"}. The staff
## proposes it in the leader's bubble; the squad takes it through its normal defend / role / hold orders.
## Two squads never hold the same objective.

const MIN_MEMBERS := 2         # a lone man does not set off by himself
const FIT_HP := 0.9            # hurt units are left alone (they may be waiting for repair)
const ATTACK_RANGE := 25.0     # a foe this close to an own building: it needs help
const HARVESTER_RANGE := 22.0  # a foe this close to a harvester: its route is threatened
const HILL_FORWARD := 0.3      # how far from home toward the enemy the leader looks for a hill
const CALM_SECS := 20.0        # an attacked building with no foe for this long = objective done
const POST_DIST := 10.0        # how far in front of the Command Center the home guard stands
const NO_TARGET := ["home", "hill"]   # objectives that are a place, not a thing; one squad each
const RALLY_RANGE := 20.0      # loose armed units this close to the leader are gathered in (hen and chicks)
const GATHER_RADIUS := 7.0     # everyone this close to the squad centre = gathered
const GATHER_MAX := 15.0       # seconds the leader waits for stragglers (game time)
const SPREAD_RING := 4.0       # step 4: arrived units fan out on a ring this wide around the objective
const SPREAD_STEP := 2.5       # extra ring width per unit, so a big squad does not stack up
const NO_SPREAD := ["harvester", "hill"]   # these roles already place their own units
const ARRIVE_RADIUS := 12.0    # this close to the objective = arrived: the group stops pacing itself
## Job change #119 step 3 HUNTER squad: goes for a mortar / sniper its team has SEEN, from the flank, inside
## the mortar's blind zone. Team-neutral; the enemy side is only slower (RangedReact.delay_for, never 0).
const Ranged = preload("res://scripts/ranged_react.gd")
const SquadView = preload("res://scripts/squad_view.gd")
const HUNT_KINDS := ["mortar", "sniper"]   # weapons a hunter squad answers
const HUNT_FORGET := 30.0      # s a shooter not seen again is forgotten
const HUNT_MAX_DIST := 110.0   # m: not worth a trip farther than this
const HUNT_FLANK := 18.0       # m beside the shooter where the squad turns in (just outside its blind zone of 12 m)
const HUNT_FLANK_NEAR := 10.0  # m: this close to the flank point = turn in
const HUNT_FLANK_MAX := 40.0   # s: give up the side approach and go straight in
const HUNT_GIVE_UP := 0.5      # pull back when this share of the squad is gone (spec B)
static var _seen := {}         # team -> {unit instance id: {"u", "first", "last"}} what each team has really seen


## True when the squad is free, rested and big enough to choose something to do.
static func fit(sq) -> bool:
	var list: Array = sq.living()
	return list.size() >= MIN_MEMBERS and not sq.locked and not sq.patrolling and G.time - sq.ordered_t >= G.POSTED_SECS \
		and list.all(func(m): return m.is_free_for_staff() and m.hp >= m.max_hp * FIT_HP \
			and not m.auto_fixing and not m.retreating)   # never cut a repair trip short


## The most needed objective no other squad has: attacked building, threatened harvester, unguarded
## harvester, a hill facing the enemy, a crossing. The base keeps a guard: one squad takes "home" before
## anyone goes out on a job that is not an emergency. Empty when there is nothing left to do.
static func choose(sq) -> Dictionary:
	if not G.Features.on("squad_roles"):
		return {}
	var c: Vector3 = sq._centre()
	if G.Company.kind_of(sq.living()) == "support":
		return {}   # mortars and snipers are guarded, they do not guard
	var o := _nearest(sq, c, _buildings(sq.team, true), "building", "going to help the %s")
	if o.is_empty():
		o = _nearest(sq, c, _harvesters(sq.team, true), "harvester", "driving them off the %s")
	if o.is_empty():
		o = _hunt(sq, c)
	if o.is_empty():
		o = _nearest(sq, c, _mortars(sq.team), "mortar", "covering the %s")   # step 5
	if o.is_empty():
		o = _home_guard(sq)
	if o.is_empty():
		o = _nearest(sq, c, _harvesters(sq.team, false), "harvester", "guarding the %s on its crystal run")
	if o.is_empty():
		o = _hill(sq)
	if o.is_empty():
		var own: Array = G.bridges.filter(func(b): return b.alive)
		o = _nearest(sq, c, own, "crossing", "watching the %s")
	return o


## True while no other squad of the team holds this objective and its target still exists.
static func unclaimed(sq, o: Dictionary) -> bool:
	if not (o["kind"] in NO_TARGET) and not _exists(o):
		return false
	if o["kind"] == "hunter":   # only ONE hunter squad per team at a time
		for q in G.squads[sq.team]:
			if q != sq and not q.living().is_empty() and q.objective.get("kind", "") == "hunter":
				return false
	for q in G.squads[sq.team]:
		if q == sq or q.living().is_empty() or q.objective.is_empty():
			continue
		if q.objective["kind"] == o["kind"] and (o["kind"] in NO_TARGET or q.objective["target"] == o["target"]):
			return false
	return true


## The leader takes the objective: first gathers the squad and loose units nearby, then goes (step 3).
static func take(sq, o: Dictionary) -> void:
	sq.objective = o   # claimed at once so no other squad picks it while this one gathers
	sq.last_decision = "gathering: %s" % o["label"]
	var list: Array = sq.living()
	var c: Vector3 = sq._centre()
	for u in G.units:
		if u.team == sq.team and u.alive and u.squad == null and u.weapon != "" and u.kind != "harvester" \
				and u.order == "idle" and u.position.distance_to(c) <= RALLY_RANGE \
				and sq.members.size() < sq.MAX_MEMBERS and (list.is_empty() or G.Company.can_take(list, u)):
			sq.add(u)
	list = sq.living()
	sq.gather_pos = G.cell_center(G.nearest_open(G.cell_of(c)))
	sq.gather_t0 = G.time
	sq.gathering = true
	var far: Array = list.filter(func(m): return m.position.distance_to(sq.gather_pos) > 3.0)
	if not far.is_empty():
		G.issue(sq.team, {"type": "move", "units": far, "pos": sq.gather_pos, "from_squad": true})
	SquadView.gathering(sq, str(o["label"]))


## The squad has gathered (or waited long enough): the ordinary orders for this objective.
static func _launch(sq, o: Dictionary) -> void:
	SquadView.gathered(sq)
	sq.gathering = false
	match o["kind"]:
		"building":
			sq.defend(o["target"])
		"hunter":
			sq.holding = false
			o["stage"] = "flank"
			o["t0"] = G.time
			o["start"] = sq.living().size()
			G.issue(sq.team, {"type": "amove", "units": sq.living(), "pos": o["pos"], "from_squad": true})
		"harvester", "mortar":
			sq.set_role("escort")   # the escort role follows any escort_pref unit (a mortar is held ahead of)
			sq.escort_pref = o["target"]
		"hill":
			sq.set_role("highground", o["pos"])
		"home":
			sq.set_role("defense")   # holds at the Command Center and answers any building that is hit
		"crossing":
			sq.hold(o["pos"])
	sq.objective = o   # set last: the orders above clear any earlier objective
	sq.last_decision = o["label"]
	if o["kind"] == "hunter":
		return   # raiders run at full speed
	sq.paced = true
	pace(sq)


## Everyone walks at the slowest member's speed so nobody trails. A deployed unit (speed 0) is left alone.
static func pace(sq) -> void:
	var slow := INF
	var list: Array = sq.living()
	for m in list:
		if m.speed > 0.0:
			slow = minf(slow, float(m.stats["speed"]))
	for m in list:
		if m.speed > 0.0 and slow < INF:
			m.speed = slow


## Back to each unit's own speed (objective done, dropped, or the player gave an order).
static func unpace(units: Array) -> void:
	for m in units:
		if is_instance_valid(m) and m.speed > 0.0:
			m.speed = float(m.stats["speed"])


## Called on the squad tick: report and drop an objective that is finished or gone.
static func check(sq, delta: float) -> void:
	if sq.objective.is_empty():
		return
	var o: Dictionary = sq.objective
	var why := ""
	if not (o["kind"] in NO_TARGET) and not _exists(o):
		why = "is gone"
	elif sq.gathering:
		var c: Vector3 = sq.gather_pos
		var all_here: bool = sq.living().all(func(m): return m.position.distance_to(c) <= GATHER_RADIUS)
		if all_here or G.time - sq.gather_t0 >= GATHER_MAX:
			_launch(sq, o)
		return
	elif o["kind"] == "hunter":
		why = _hunt_step(sq, o)
	elif sq.paced:
		_pace_check(sq, o)
	elif o["kind"] == "building":
		if G.find_enemy(sq.team, o["target"].position, ATTACK_RANGE + 5.0, false) != null:
			sq.calm_t = 0.0
		else:
			sq.calm_t += delta
			if sq.calm_t >= CALM_SECS:
				why = "is safe"
	if why == "":
		return
	sq.objective = {}
	sq.gathering = false
	unpace(sq.members)
	sq.paced = false
	sq.defend_b = null
	sq.holding = false
	if sq.role != "none":
		sq.set_role("none")
	if o["kind"] == "hunter":
		sq._go_hold(sq._home())   # then the raiders return
	sq.last_decision = "objective %s, looking for the next one" % why
	if sq.team == G.PLAYER:
		G.hud.alert("%s: objective %s." % [_speaker(sq), why], Color(0.8, 0.9, 1.0))


## Keep the group's pace while it marches; stop pacing once most of it has arrived.
static func _pace_check(sq, o: Dictionary) -> void:
	var list: Array = sq.living()
	# building / escort objectives carry a target, not a spot
	var spot: Vector3 = o["pos"] if o.has("pos") else o["target"].position
	var near: int = list.filter(func(m): return m.position.distance_to(spot) <= ARRIVE_RADIUS).size()
	if near * 2 >= list.size():
		unpace(list)
		sq.paced = false
		if not (o["kind"] in NO_SPREAD):
			spread(sq, spot)
	else:
		pace(sq)


## Step 4: arrived units take their own post on a ring around the objective (facing away from home first),
## so the squad is not one tight ball (artillery bait). Orders are marked from_squad, so the role stays.
static func spread(sq, centre: Vector3) -> void:
	var list: Array = sq.living().filter(func(m): return m.speed > 0.0)
	if list.size() < 2:
		return
	var home: Vector3 = sq._home()
	var base_a: float = atan2(centre.z - home.z, centre.x - home.x)
	var r: float = SPREAD_RING + SPREAD_STEP * list.size() * 0.3
	for i in list.size():
		var a: float = base_a + (float(i) / list.size() - 0.5) * PI * 1.2   # a forward arc, not a full circle
		var p: Vector3 = centre + Vector3(cos(a), 0.0, sin(a)) * r
		G.issue(sq.team, {"type": "move", "units": [list[i]], "pos": G.cell_center(G.nearest_open(G.cell_of(p))), "from_squad": true})
	sq.last_decision = "%s (spread out)" % sq.last_decision


## "Varga: guarding the harvester on its crystal run"
static func line(sq, o: Dictionary) -> String:
	return "%s: %s" % [_speaker(sq), o["label"]]


static func _speaker(sq) -> String:
	var parts: PackedStringArray = sq.officer.split(" ")
	return parts[parts.size() - 1] if sq.officer != "" else sq.name


static func _home_guard(sq) -> Dictionary:
	# #175: tanks are the mobile force. Only infantry stand the base guard, unless the team has no infantry squad.
	if G.Company.kind_of(sq.living()) in ["vehicle", "mixed"]:
		for q in G.squads[sq.team]:
			if q != sq and not q.living().is_empty() and G.Company.kind_of(q.living()) == "infantry":
				return {}
	# The post is open ground in front of the Command Center, toward the enemy: its middle cannot be stood on.
	var home: Vector3 = sq._home()
	var foe = sq._nearest_enemy_building(home)
	var dir: Vector3 = (foe.position - home).normalized() if foe != null else Vector3(0.0, 0.0, 1.0)
	var post: Vector3 = G.cell_center(G.nearest_open(G.cell_of(home + dir * POST_DIST)))
	var o := {"kind": "home", "target": null, "pos": post, "label": "standing guard at the base"}
	return o if unclaimed(sq, o) else {}


static func _exists(o: Dictionary) -> bool:
	var t = o["target"]
	return t != null and is_instance_valid(t) and t.alive


static func _buildings(team: int, threatened: bool) -> Array:
	return G.buildings.filter(func(b): return b.team == team and b.alive and b.kind != "bridge" \
		and (not threatened or G.find_enemy(team, b.position, ATTACK_RANGE, false) != null))


static func _harvesters(team: int, threatened: bool) -> Array:
	return G.units.filter(func(u): return u.team == team and u.alive and u.kind == "harvester" \
		and (not threatened or G.find_enemy(team, u.position, HARVESTER_RANGE, false) != null) \
		and (threatened or G.HarvGuard.guards_of(u) == 0))   # #171: a harvester that already has guards is not unguarded


## Own Mortar Crawlers (step 5): each one wants a guarding squad.
static func _mortars(team: int) -> Array:
	return G.units.filter(func(u): return u.team == team and u.alive and u.weapon == "mortar")


static func _nearest(sq, c: Vector3, targets: Array, kind: String, text: String) -> Dictionary:
	var best := {}
	var bd := INF
	for t in targets:
		var o := {"kind": kind, "target": t, "pos": t.position, "label": text % str(t.stats.get("name", t.kind)).to_lower()}
		var d: float = c.distance_squared_to(t.position)
		if d < bd and unclaimed(sq, o):
			bd = d
			best = o
	return best


## A real hill part of the way toward the nearest enemy building. Empty when the ground there is flat.
static func _hill(sq) -> Dictionary:
	var home: Vector3 = sq._home()
	var foe = sq._nearest_enemy_building(home)
	if foe == null:
		return {}
	var p: Vector3 = sq._find_high_ground(home.lerp(foe.position, HILL_FORWARD))
	sq.role_note = ""
	if G.level_at(p) <= 0:
		return {}
	var o := {"kind": "hill", "target": null, "pos": p, "label": "taking the %s hill" % _compass(p - home)}
	return o if unclaimed(sq, o) else {}


static func _compass(v: Vector3) -> String:
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return names[posmod(int(roundf(atan2(v.z, v.x) / (PI / 4.0))), 8)]


## Step 3: shooters (mortar / sniper) the team has seen with its own eyes, remembered for HUNT_FORGET seconds.
## Only what team_sees() allows is recorded, so the enemy AI never peeks at the fog.
static func note_shooters(team: int) -> void:
	var mem: Dictionary = _seen.get(team, {})
	for u in G.units:
		if u.team == team or not u.alive or not (u.weapon in HUNT_KINDS):
			continue
		var id: int = u.get_instance_id()
		if G.team_sees(team, u.position):
			if mem.has(id) and mem[id]["last"] <= G.time:
				mem[id]["last"] = G.time
			else:
				mem[id] = {"u": u, "first": G.time, "last": G.time}
	for id in mem.keys():
		var e: Dictionary = mem[id]
		if not is_instance_valid(e["u"]) or not e["u"].alive or G.time - e["last"] > HUNT_FORGET or e["last"] > G.time + 1.0:
			mem.erase(id)
	_seen[team] = mem


## A seen shooter the squad can go after: the nearest one, once the team has noticed it for its reaction delay.
static func _hunt(sq, c: Vector3) -> Dictionary:
	if not G.Features.on("ranged_counters") or sq.living().size() < 2:
		return {}
	note_shooters(sq.team)
	var best := {}
	var bd := INF
	for e in _seen.get(sq.team, {}).values():
		var t = e["u"]
		if G.time - e["first"] < Ranged.delay_for(sq.team) or c.distance_to(t.position) > HUNT_MAX_DIST:
			continue
		var toward: Vector3 = (t.position - c)
		toward.y = 0.0
		toward = toward.normalized()
		var side := Vector3(-toward.z, 0.0, toward.x)
		var home_side: float = signf(side.dot(sq._home() - t.position)) if absf(side.dot(sq._home() - t.position)) > 1.0 else 1.0
		var flank: Vector3 = G.cell_center(G.nearest_open(G.cell_of(t.position + side * home_side * HUNT_FLANK)))
		var o := {"kind": "hunter", "target": t, "pos": flank,
			"label": "hunting the enemy %s" % str(t.stats.get("name", t.kind)).to_lower()}
		var d: float = c.distance_squared_to(t.position)
		if d < bd and unclaimed(sq, o):
			bd = d
			best = o
	return best


## The raid: side approach, then straight onto the shooter, give up at HUNT_GIVE_UP losses. Returns a "why" to end it.
static func _hunt_step(sq, o: Dictionary) -> String:
	var list: Array = sq.living()
	if list.size() <= int(o.get("start", list.size()) * HUNT_GIVE_UP) and list.size() < o.get("start", 0):
		return "failed, pulling back"
	if o["stage"] == "flank":
		var near: int = list.filter(func(m): return m.position.distance_to(o["pos"]) <= HUNT_FLANK_NEAR).size()
		if near * 2 >= list.size() or G.time - o["t0"] >= HUNT_FLANK_MAX:
			o["stage"] = "strike"
			G.issue(sq.team, {"type": "attack", "units": list, "target": o["target"], "from_squad": true})
	elif sq._all_idle():
		G.issue(sq.team, {"type": "attack", "units": list, "target": o["target"], "from_squad": true})
	return ""
