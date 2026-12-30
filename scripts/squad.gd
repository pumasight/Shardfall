extends RefCounted
## Squad (Job change #35, session A): a named group of combat units with a leader and a Hold order.
## Every unit move goes through G.issue(team, cmd) with from_squad = true, so the squad uses the same
## command path as the player and the AI, and a direct player order removes the unit from its squad.
## Team-neutral: no team checks here. The AI is just another caller of hold().

const MAX_OFFICERS := 10   # Tim 2026-12-24: squads per side; men beyond that stay loose until there is room
const MAX_MEMBERS := 11   # 7 infantry (Company.INFANTRY_CAP) + 4 vehicles
const PATROL_ARC_RADIUS := 34.0   # m from the Command Center: outside the base buildings
const SORTIE_RALLY := 24.0      # m from the Command Center: where the patrols join up
const SORTIE_FRONT := 55.0      # m: how far out they go to meet the wave
const SORTIE_GATHER := 12.0     # s at most to wait for each other
const SORTIE_CALM := 15.0       # s with no enemy near before going back to patrol
const SORTIE_MAX := 90.0        # s: go back anyway once the enemy is out of reach
const PATROL_RING_STEP := 16.0    # each further patrolling squad sweeps this much farther out
const PATROL_ARC_HALF := 85.0     # degrees each way from the threatened direction (nearly a half circle)
const PATROL_ARC_POINTS := 5
const HOLD_RADIUS := 4.0      # a member further than this from the hold point (and idle) is pulled back
const OBJECTIVE_RADIUS := 9.0 # the same for a self-chosen objective: a whole squad needs the room (#111)
const THINK_EVERY := 1.0      # seconds of game time between squad decisions
const NAMES := ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]
const OfficerScript = preload("res://scripts/officer.gd")
const Prisoners = preload("res://scripts/prisoners.gd")  # #90 surrender rules
const WORK_HOLD_TIME := 60.0  # a held position with no loss for this long = one "held" point (Job change #36 part 3)
# Officer names (Job change #36, part 1): original names, 8 x 8 = 64 unique "First Surname" pairs.
const OFFICER_FIRST := ["Wren", "Hale", "Dreth", "Ostrander", "Mira", "Kell", "Tobin", "Sable"]
const OFFICER_SURNAME := ["Varga", "Ashby", "Corle", "Fenn", "Quill", "Brandt", "Idris", "Morrow"]

var team: int
var name := ""
var officer := ""            # the named squad leader, e.g. "Wren Varga" (Job change #36)
var rec: Dictionary = {}     # the officer record: traits, confidence, trust, work (officer.gd)
var _peak := 0              # most living members seen (a wiped squad of 3+ goes in the conscience ledger)
var _alive_prev := -1        # living member count at the last work-record check (-1 = unknown)
var _held_t := 0.0           # seconds held with no loss since the last "held" point
var members: Array = []
var leader = null            # first living member for now; the highest rank once #34 exists
var away = null              # the commander while he is away healing; `leader` is then acting (wounded.gd)
var healing := false         # the whole squad is back at base healing (wounded.gd)
var holding := false
var hold_pos := Vector3.ZERO
var _t := 0.0
# Defend (Job change #35 part 4): hold next to a friendly building and react when it is hit.
const DEFEND_RANGE := 25.0    # an enemy this close to the building counts as attacking it
# Cover (Job change #10/#11 as an officer tool): while holding, an enemy this close to the hold point
# makes idle members step behind the heaviest member, so the shield is between them and the enemy.
const COVER_FOE_RANGE := 18.0
var cover_orders := 0         # how many cover moves this squad issued (tests / debug)
var defend_b = null           # the building this squad guards, or null
var _defend_hp := 0.0
var _defend_t := 0.0
var _fighting := false
# Direct control (Job change #37): the player took this squad. Staff/autopilot leave it alone and its
# members stay in the squad even when given direct orders. Handing back resumes with a fresh Hold.
var locked := false
var look := {}         # point_man.gd: who is looking ahead ("man", "edge", "spot"), and until when not to look again
var yours := false   # the player gave this squad an order: its officer waits for Enter before choosing jobs again
## Officers 4-10 (docs/design/OFFICERS-6-10.md): the job the officer himself chose: "escort", "high" or "forward"; "free" =
## none yet. "" = the player gave him something else to do: hands off until Enter (give_back).
const PLAYER_OFFICERS := 3   # the first three squads wait for the player
var auto_job := "free"
var auto_t := -INF           # game time of his last own move
var alone_on_purpose := false   # Job change #188: never reinforced, never counted as under-manned
# Roles (Job change #41): a standing job the staff/autopilot or the player (R key) gives the squad.
# Every behaviour reuses hold / attack-move (_go_hold, _go_attack); nothing here moves units directly.
const POST_HOME_RADIUS := 30.0   # a Hold this close to the Command Center counts as guarding the base
const ROLES := ["none", "defense", "strike", "highground", "escort", "recon"]
const ROLE_NAMES := {"none": "No role", "defense": "Base Defense", "strike": "Strike", "highground": "High Ground",
	"escort": "Harvester Escort", "recon": "Recon"}
const ROLE_THINK := 1.5
const STRIKE_GATHER := 3        # strike squads wait for this many members (or GATHER_MAX seconds)
const GATHER_MAX := 15.0
const STRIKE_RETREAT_HP := 0.4  # average squad HP fraction below which a strike squad falls back
const STRIKE_RESUME_HP := 0.75  # ... and goes back to gathering once it has healed this much
const ESCORT_RANGE := 22.0      # a foe this close to the escorted harvester is engaged
const MORTAR_GUARD_AHEAD := 6.0 # guards of a mortar stand this far toward the enemy
const ESCORT_FOLLOW := 7.0      # the escort re-holds when the harvester moves this far from the hold point
const HIGH_SEARCH := 30.0       # metres around the anchor searched for high ground
# Job change #78: squad leaders ask for support when outnumbered (2 foes per member, at least 3 foes).
const OUTNUMBER_RATIO := 2.0
const OUTNUMBER_MIN := 3
const OUTNUMBER_RANGE := 20.0   # foes this close to the squad centre are counted
const SUPPORT_COOLDOWN := 45.0  # seconds before the same request kind is raised again
const SUPPORT_RANGE := 30.0     # idle reserve units this close to the squad answer a request
const SUPPORT_MAX := 3          # most units the staff sends per request
var _support_quiet := {}        # request kind -> game time before which it is not raised again
# Job change #78 slice 2: how much the leader may do on his own (one table, tunable).
# Cautious: holds, but also withdraws when outnumbered (slower to do it again). Balanced (default): pulls back
# when outnumbered. Bold: also counter-attacks foe groups it outnumbers (slice 8). Never attacks the enemy base
# or spends credits.
const AUTHORITY_NAMES := ["Cautious", "Balanced", "Bold"]
const AUTHORITY_DEFAULT := 1
# Job change #78 slice 4: seconds between withdrawals, per authority (same order as AUTHORITY_NAMES).
const PULLBACK_COOLDOWN := [90.0, 45.0, 45.0]
const COVER_DIST := 15.0         # Job change #78 slice 3: how far a squad looks for a building to hide behind
const COVER_STANDOFF := 2.0      # metres the squad stands off the building wall
const PULLBACK_DIST := 10.0     # metres the squad falls back, directly away from the foes
var authority := AUTHORITY_DEFAULT
# Job change #78 slice 6: the last thing the leader did on his own, shown on the squad panel.
var last_decision := ""
var _support_t := 0.0
var role := "none"
const Goals = preload("res://scripts/leader_goals.gd")
var objective: Dictionary = {}  # Job change #111 step 2: what the leader chose to do (leader_goals.gd)
var escort_pref = null          # the harvester that objective guards
var calm_t := 0.0
var patrol_ring := 0          # which patrol lane: 0 = nearest the base, each next one further out
var sortie: Dictionary = {}    # patrols out meeting a wave: {"rally", "front", "stage", "t0", "calm"}
var patrolling := false        # the commander's standing order; fights and automatic moves do not end it
var patrol_points: Array = []
var patrol_loop := false
var patrol_side := ""         # "north-east" etc. while a base patrol has shifted to face a wave
var ordered_t := -INF        # game time of the last direct order to the commander (g.issue)
var post: Dictionary = {}     # Tim 2026-12-25: the post to go back to after a push the player ordered
var post_warned := false      # the one "about to be overrun" warning has been given
var gathering := false          # #111 step 3: the leader is rallying the squad before setting off
var gather_pos := Vector3.ZERO
var gather_t0 := 0.0
var paced := false              # the group walks at its slowest member's speed (leader_goals.gd)
var role_state := ""            # "", "gather", "assault", "retreat", "fight", "set" (debug / tests)
var role_anchor = null          # optional Vector3 chosen by the player (high ground search centre)
var role_note := ""             # e.g. "no terrain heights: nearest point used"
var role_target = null          # the harvester / building the role currently follows or attacks
var _role_t := 0.0
var _role_t0 := 0.0
var _role_hp := {}              # building -> hp at the last check (Base Defense)


func _init(t: int, n: String) -> void:
	team = t
	name = n


## Unique officer name for the n-th squad of a team (deterministic, no RNG, same for both teams).
static func officer_name(n: int) -> String:
	var i := n % (OFFICER_FIRST.size() * OFFICER_SURNAME.size())
	return "%s %s" % [OFFICER_FIRST[i % OFFICER_FIRST.size()], OFFICER_SURNAME[(i + i / OFFICER_FIRST.size()) % OFFICER_SURNAME.size()]]   # neighbours get different surnames


## The commander goes to heal and `acting` leads. The squad is still his and keeps its job.
func hand_over(acting) -> void:
	away = leader
	members.erase(away)
	Goals.unpace([away])
	away.squad = null
	away.away_from = self
	away.convalescing = true
	leader = acting
	_alive_prev = -1   # gone to heal is not a loss


func take_back(u) -> void:
	away = null
	u.away_from = null
	u.convalescing = false
	add(u)
	leader = u


func add(u) -> void:
	if u.away_from != null or members.has(u):
		return
	if u.squad != null and u.squad != self:
		u.squad.remove(u)   # a unit is in one squad only (#108: it may have auto-joined another)
	members.append(u)
	u.squad = self
	_alive_prev = -1
	_pick_leader()


## Called by G.issue for any direct order (player, AI or test) that is not from a squad.
func remove(u) -> void:
	members.erase(u)
	Goals.unpace([u])   # a unit leaving the squad walks at its own speed again
	_alive_prev = -1   # a unit leaving on an order is not a loss
	if u.squad == self:
		u.squad = null
	if members.is_empty():
		holding = false
		_peak = 0
	_pick_leader()


func living() -> Array:
	var out: Array = []
	for m in members:
		if is_instance_valid(m) and m.alive:
			out.append(m)
	return out


## Tim 2026-12-25: guarding the base or holding high ground. Such an officer runs himself and asks nothing.
## Empty when he has no post.
func post_now() -> Dictionary:
	var men := living()
	if locked or men.is_empty():
		return {}
	if defend_b != null and is_instance_valid(defend_b) and defend_b.alive:
		return {"b": defend_b}
	if objective.get("kind", "") in ["home", "hill"]:
		return {"pos": objective["pos"]}
	if role == "defense" or role == "highground":
		return {"role": role}
	if holding and (hold_pos.distance_to(_home()) <= POST_HOME_RADIUS \
			or men.filter(func(m): return G.level_at(m.position) > 0).size() * 2 >= men.size()):
		return {"pos": hold_pos}
	return {}


func on_post() -> bool:
	return team == G.PLAYER and not post_now().is_empty()


## Called before an order from the player takes a squad off its post, so that it can go back afterwards.
func remember_post() -> void:
	if team == G.PLAYER and post.is_empty():
		post = post_now()
		if not post.is_empty():
			post["auto"] = auto_job   # an officer on his own job gets it back with his post


## Go back to the remembered post and hand the squad back to its officer.
func return_to_post() -> void:
	var p := post
	post = {}
	yours = false
	if p.has("b") and is_instance_valid(p["b"]) and p["b"].alive:
		defend(p["b"])
	elif p.has("pos"):
		hold(p["pos"])
	elif p.has("role"):
		set_role(p["role"])
	auto_job = p.get("auto", "free")


## The player sends this squad to escort a harvester (mouse guard order on the commander, or his panel).
func guard_harvester(h) -> void:
	set_role("none")
	_drop_objective()
	defend_b = null
	holding = false
	ordered_t = G.time
	Goals.take(self, {"kind": "harvester", "target": h, "label": "guarding the harvester"})


## A base patrol walks back and forth along an arc on one side of the Command Center, facing `dir`.
static func patrol_arc_points(hq_pos: Vector3, dir: Vector3, ring := 0) -> Array:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var pts: Array = []
	for i in PATROL_ARC_POINTS:
		var a := deg_to_rad(lerpf(-PATROL_ARC_HALF, PATROL_ARC_HALF, float(i) / (PATROL_ARC_POINTS - 1)))
		pts.append(G.cell_center(G.nearest_open(G.cell_of(hq_pos + flat.rotated(Vector3.UP, a) * (PATROL_ARC_RADIUS + ring * PATROL_RING_STEP)))))
	return pts


## The innermost patrol lane no other patrolling squad of this team is using.
func free_patrol_ring() -> int:
	var used := {}
	for q in G.squads[team]:
		if q != self and q.patrolling and not q.living().is_empty():
			used[q.patrol_ring] = true
	var ring := 0
	while used.has(ring):
		ring += 1
	return ring


## Men whose patrol was knocked off (a fight, a pull-back, an automatic move) take it up again once idle.
func _resume_patrol() -> void:
	if not patrolling or healing or not sortie.is_empty() or locked or gathering or not objective.is_empty() or role != "none":
		return
	var lost: Array = living().filter(func(u): return u.kind != "medic" and u.patrol.is_empty() and u.order == "idle" and u.target == null and not u.retreating and not u.auto_fixing)
	if not lost.is_empty():
		G.issue(team, {"type": "patrol", "units": lost, "points": patrol_points, "loop": patrol_loop, "auto": true, "from_squad": true})


## Tim 2026-12-24: on a wave warning the patrolling squads join up on that side, go out together to meet
## the wave, then take up the patrol again facing that way. Not a new player order (auto).
func patrol_toward(dir: Vector3, side: String) -> bool:
	if not patrolling or healing or locked or leader == null or not is_instance_valid(leader):
		return false
	var hq = G.nearest_building(team, "hq", leader.position)
	if hq == null:
		return false
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	patrol_points = patrol_arc_points(hq.position, dir, patrol_ring)
	patrol_loop = false
	patrol_side = side
	sortie = {"rally": G.cell_center(G.nearest_open(G.cell_of(hq.position + flat * SORTIE_RALLY))),
		"front": G.cell_center(G.nearest_open(G.cell_of(hq.position + flat * SORTIE_FRONT))),
		"stage": "rally", "t0": G.time, "calm": 0.0}
	_sortie_order("rally")
	return true


func _sortie_order(where: String) -> void:
	G.issue(team, {"type": "amove", "units": living(), "pos": sortie[where], "auto": true, "from_squad": true})


func _sortie_think(delta: float) -> void:
	if sortie.is_empty():
		return
	if locked or not patrolling or living().is_empty():
		sortie = {}
		return
	if sortie["stage"] == "rally":
		var all_here := true
		for q in G.squads[team]:
			if not q.sortie.is_empty() and q.sortie["stage"] == "rally":
				all_here = all_here and q.living().all(func(u): return u.position.distance_to(q.sortie["rally"]) <= OBJECTIVE_RADIUS + 3.0)
		if all_here or G.time - sortie["t0"] >= SORTIE_GATHER:
			sortie["stage"] = "front"
			_sortie_order("front")
		return
	if G.find_enemy(team, _centre(), 30.0, true) != null:
		sortie["calm"] = 0.0
		return
	sortie["calm"] += delta
	var there := _centre().distance_to(sortie["front"]) <= OBJECTIVE_RADIUS + 6.0
	if (there and sortie["calm"] >= SORTIE_CALM) or G.time - sortie["t0"] >= SORTIE_MAX:
		sortie = {}
		G.issue(team, {"type": "patrol", "units": living(), "points": patrol_points, "loop": patrol_loop, "auto": true, "from_squad": true})


const MEDIC_REAR := 12.0    # m behind the commander, away from the enemy, when there is one
const MEDIC_FOLLOW := 9.0   # m: a medic with nobody to treat stays this close to the commander
var _medic_t2 := 0.0


## True while the commander is walking somewhere: his medics come along now and treat people on the way.
func marching() -> bool:
	return leader != null and is_instance_valid(leader) and leader.order != "idle" and leader.path_i < leader.path.size()


## Medics keep up with the commander (they skip patrol orders), but are left alone while someone needs them.
func medics_follow() -> void:
	if leader == null or not is_instance_valid(leader):
		return
	var spot: Vector3 = leader.position
	var near: float = MEDIC_FOLLOW
	var foe = G.find_enemy(team, leader.position, COVER_FOE_RANGE + 4.0, true)
	if foe != null:
		var away: Vector3 = leader.position - foe.position
		away.y = 0.0
		spot = G.cell_center(G.nearest_open(G.cell_of(leader.position + away.normalized() * MEDIC_REAR)))
		near = 4.0
	elif not marching() and members.any(func(m): return m.kind != "medic" and m.armor == "infantry" and m.hp < m.max_hp):
		near = G.Medics.SEEK_RANGE   # someone needs them: leave them to it
	var behind: Array = members.filter(func(m): return m.kind == "medic" and m.position.distance_to(spot) > near)
	if not behind.is_empty():
		G.issue(team, {"type": "move", "units": behind, "pos": spot, "auto": true, "from_squad": true})


## True for the player's fourth and later squads while officers lead: they choose their own jobs (officers_auto.gd).
## With "one commander" everybody but the player's own squad does (one_commander.gd).
func is_automatic() -> bool:
	if not led():
		return false
	if G.staff[team].lead.crew.on():
		return G.staff[team].lead.crew.commander() != self
	return G.squads[team].find(self) >= PLAYER_OFFICERS


## True while this squad's officer runs it by the officers_lead rules (player side, no autopilot).
func led() -> bool:
	return team == G.PLAYER and G.staff[team].lead.on(G.staff[team])


## True when nobody may take single men out of this squad: officers lead it, on either side.
func stays_whole() -> bool:
	return led() or (team != G.PLAYER and G.Features.on("enemy_squads"))


## Player/AI Hold order: an explicit order, so it ends any defend duty.
func hold(p: Vector3) -> void:
	auto_job = ""
	post = {}   # a new place to stand replaces the old post
	if _delay_order("hold", p):
		return
	_drop_objective()
	defend_b = null
	_go_hold(p)


func _go_hold(p: Vector3) -> void:
	holding = true
	hold_pos = p
	_t = THINK_EVERY
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": _march(), "units": list, "pos": p, "from_squad": true})


## A squad on its own objective fights on the way; an ordered Hold marches as before.
func _march() -> String:
	return "move" if objective.is_empty() else "amove"


## Where a defending squad stands: its home-guard post, else the base itself.
func _post() -> Vector3:
	return objective["pos"] if objective.get("kind", "") == "home" else _home()


## Attack: attack-move the whole squad to a point and drop any hold (Job change #35 part 3).
## An explicit order, so it ends any defend duty.
func attack(p: Vector3) -> void:
	remember_post()
	auto_job = ""
	if led():
		G.staff[team].lead.called.erase(self)   # an order ends the help at the base
	if _delay_order("attack", p):
		return
	_drop_objective()
	defend_b = null
	_go_attack(p)


func _go_attack(p: Vector3) -> void:
	holding = false
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": "amove", "units": list, "pos": p, "from_squad": true})


## A direct order from the player: the officer drops his own job until the squad is handed back.
func order_from_player() -> void:
	auto_job = ""
	yours = true
	_drop_objective()
	if role != "none":
		set_role("none")


## Defend a friendly building: hold beside it; if it takes damage, attack-move onto the nearby enemy;
## when the fight is over, go back to holding beside it.
func defend(b) -> void:
	auto_job = ""
	post = {}
	_drop_objective()
	defend_b = b
	_defend_hp = b.hp
	_fighting = false
	_go_hold(b.position)


func _defend_think(delta: float) -> void:
	if defend_b == null:
		return
	if not is_instance_valid(defend_b) or not defend_b.alive:
		defend_b = null
		return
	_defend_t += delta
	if _defend_t < THINK_EVERY:
		return
	_defend_t = 0.0
	var foe = G.find_enemy(team, defend_b.position, DEFEND_RANGE, false)
	if defend_b.hp < _defend_hp - 0.01 and foe != null:
		_fighting = true
		_go_attack(foe.position)
	elif _fighting and foe == null:
		_fighting = false
		_go_hold(defend_b.position)
	_defend_hp = defend_b.hp


## Shield the idle members behind the heaviest member (the shield) when a foe is close. Cheap: runs
## only on the squad think tick, and only moves members that are not already covered by a shield.
## Spots farther than HOLD_RADIUS from the hold point are skipped so the hold pull-back does not fight it.
func _cover_think() -> void:
	var foe = G.find_enemy(team, hold_pos, COVER_FOE_RANGE, false)
	if foe == null:
		return
	var hp := Vector3(hold_pos.x, 0.0, hold_pos.z)
	var shield = null  # only members close to the hold point can shield (a far unit cannot help here)
	for m in members:
		if m.position.distance_to(hp) > HOLD_RADIUS + 2.0:
			continue
		if shield == null or m.radius > shield.radius + 0.01:
			shield = m
	if shield == null:
		return
	var from: Vector3 = foe.position
	var away: Vector3 = shield.position - from
	away.y = 0.0
	if away.length() < 0.1:
		return
	away = away.normalized()
	for m in members:
		if m == shield or m.kind == "medic" or m.order != "idle" or m._shields_line(from, shield):
			continue
		var cp: Vector3 = shield.position + away * (shield.radius + m.radius + 0.8)
		cp.y = 0.0
		if cp.distance_to(hp) > HOLD_RADIUS:
			continue
		cover_orders += 1
		G.issue(team, {"type": "move", "units": [m], "pos": cp, "from_squad": true})


## Give the squad a standing role (Job change #41). A role replaces a defend duty.
func set_role(r: String, anchor = null) -> void:
	if not ROLES.has(r) or not G.Features.on("squad_roles"):
		return
	if _refuses_role(r):
		return
	auto_job = ""
	G.feat_used["squad_roles"] = G.feat_used.get("squad_roles", 0) + 1
	_drop_objective()
	role = r
	role_anchor = anchor
	role_state = ""
	role_note = ""
	role_target = null
	_role_hp = {}
	_role_t = ROLE_THINK
	_role_t0 = G.time
	if r != "none":
		defend_b = null


## A new order replaces whatever the leader had chosen.
func _drop_objective() -> void:
	if paced or gathering:
		Goals.unpace(members)
	gathering = false
	paced = false
	objective = {}
	escort_pref = null
	calm_t = 0.0


func cycle_role() -> void:
	set_role(ROLES[(ROLES.find(role) + 1) % ROLES.size()])


func role_name() -> String:
	return ROLE_NAMES[role]


func _centre() -> Vector3:
	var list := living()
	var c := Vector3.ZERO
	for m in list:
		c += m.position
	return c / float(maxi(list.size(), 1))


func _home() -> Vector3:
	var hq = G.nearest_building(team, "hq", _centre())
	if hq == null:
		hq = G.nearest_building(team, "", _centre())
	return hq.position if hq != null else _centre()


func _hp_fraction() -> float:
	var a := 0.0
	var b := 0.0
	for m in members:
		a += m.hp
		b += m.max_hp
	return a / maxf(b, 1.0)


func _all_idle() -> bool:
	for m in members:
		if m.order != "idle":
			return false
	return true


## Best high ground near the anchor: highest terrain level, then nearest. Without any height
## difference this is simply the nearest open point to the anchor (role_note says so).
func _find_high_ground(anchor: Vector3) -> Vector3:
	var best: Vector3 = anchor
	var best_l := -1
	var best_d := INF
	var step := 2.0
	var n := int(HIGH_SEARCH / step)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var p := anchor + Vector3(ix * step, 0.0, iz * step)
			if not G.is_open(G.cell_of(p)):
				continue
			var l: int = G.level_at(p)
			var d := p.distance_to(anchor)
			if d > HIGH_SEARCH:
				continue
			if l > best_l or (l == best_l and d < best_d):
				best_l = l
				best_d = d
				best = p
	best = G.cell_center(G.nearest_open(G.cell_of(best)))
	role_note = "" if best_l > 0 else "no higher terrain nearby: nearest point used"
	return best


func _nearest_enemy_building(p: Vector3):
	var best = null
	var bd := INF
	for b in G.buildings:
		if b.team != team and b.alive and not b.constructing:
			var d: float = p.distance_squared_to(b.position)
			if d < bd:
				bd = d
				best = b
	return best


func _role_think(delta: float) -> void:
	if role == "none" or role == "recon" or members.is_empty():
		return
	if look.has("man"):
		return   # one man is looking ahead (point_man.gd)
	if led() and (G.staff[team].lead.called.has(self) or G.staff[team].lead.crew.has(self)):
		return   # out helping the base: his standing job waits
	_role_t += delta
	if _role_t < ROLE_THINK:
		return
	_role_t = 0.0
	match role:
		"defense": _think_defense()
		"strike": _think_strike()
		"highground": _think_highground()
		"escort": _think_escort()


func _think_defense() -> void:
	# Hold at home; attack-move onto a foe near any own building that lost HP since the last check.
	var attacked = null
	for b in G.buildings:
		if b.team != team or not b.alive:
			continue
		var was: float = _role_hp.get(b, b.hp)
		_role_hp[b] = b.hp
		if b.hp < was - 0.01:
			var foe = G.find_enemy(team, b.position, DEFEND_RANGE, false)
			if foe != null:
				attacked = foe
	if attacked != null:
		role_state = "fight"
		_go_attack(attacked.position)
	elif role_state == "fight":
		# fight over when no foe is near any of our buildings
		for b in G.buildings:
			if b.team == team and b.alive and G.find_enemy(team, b.position, DEFEND_RANGE, false) != null:
				return
		role_state = "set"
		_go_hold(_post())
	elif not holding:
		role_state = "set"
		_go_hold(_post())


func _think_strike() -> void:
	var hpf := _hp_fraction()
	if role_state == "retreat":
		if hpf >= STRIKE_RESUME_HP:
			role_state = "gather"
			_role_t0 = G.time
		return
	if hpf < STRIKE_RETREAT_HP:
		role_state = "retreat"
		_go_hold(_home())
		return
	if role_state == "" or role_state == "gather":
		if role_state == "":
			role_state = "gather"
			_role_t0 = G.time
			_go_hold(_home())
			return
		if members.size() >= STRIKE_GATHER or G.time - _role_t0 >= GATHER_MAX:
			role_state = "assault"
		else:
			return
	var tgt = role_target
	if tgt == null or not is_instance_valid(tgt) or not tgt.alive:
		tgt = _nearest_enemy_building(_centre())
		role_target = tgt
		if tgt != null:
			_go_attack(tgt.position)
	elif _all_idle():
		_go_attack(tgt.position)   # arrived or got stuck: keep pushing


func _think_highground() -> void:
	if role_state == "set":
		if not holding:
			_go_hold(hold_pos)
		return
	var anchor: Vector3 = role_anchor if role_anchor != null else _home()
	role_state = "set"
	_go_hold(_find_high_ground(anchor))


func _think_escort() -> void:
	var h = null
	var bd := INF
	if escort_pref != null and is_instance_valid(escort_pref) and escort_pref.alive:
		h = escort_pref
		bd = -1.0
	for u in G.units:
		if u.team == team and u.alive and u.kind == "harvester":
			var d: float = u.position.distance_squared_to(_centre())
			if d < bd:
				bd = d
				h = u
	if h == null:
		if not holding:
			_go_hold(_home())   # no harvester left: wait at home
		return
	role_target = h
	var foe = G.find_enemy(team, h.position, ESCORT_RANGE, false)
	if foe != null:
		role_state = "fight"
		_go_attack(foe.position)
		return
	var post: Vector3 = h.position
	if h.weapon == "mortar":   # guards stand between the mortar and the enemy, not on top of it
		var foe_b = _nearest_enemy_building(h.position)
		if foe_b != null:
			post = G.cell_center(G.nearest_open(G.cell_of(h.position + (foe_b.position - h.position).normalized() * MORTAR_GUARD_AHEAD)))
	var hp2 := Vector3(hold_pos.x, 0.0, hold_pos.z)
	var hh := Vector3(post.x, 0.0, post.z)
	if role_state == "fight" or not holding or hp2.distance_to(hh) > ESCORT_FOLLOW:
		role_state = "set"
		_go_hold(post)


func think(delta: float) -> void:
	members = living()
	if not members.is_empty() and members.all(func(m): return m.kind == "medic"):
		for m in members.duplicate():
			remove(m)   # nobody left to look after: free for another squad
			G.Medics.go_home(m)
	_pick_leader()
	_medic_t2 += delta
	if _medic_t2 >= 1.0:
		_medic_t2 = 0.0
		if not locked:
			medics_follow()
	_conscience_think(delta)
	_record_work(delta)
	_sortie_think(delta)
	_resume_patrol()
	_peak = maxi(_peak, members.size())
	if members.is_empty() and _peak >= 3:
		G.Conscience.record(team, "squad_wiped", self)
		_peak = 0
	if members.is_empty() and not objective.is_empty():
		_drop_objective()   # a wiped-out squad frees its objective
	if locked or healing:
		return
	if fposmod(G.time, THINK_EVERY) < delta:   # stateless timer (not saved with the squad)
		G.Company.station(self)   # #181
	Goals.check(self, delta)
	_role_think(delta)
	_defend_think(delta)
	_check_outnumbered(delta)
	_check_sick(delta)
	_check_wounded(delta)
	if not holding or members.is_empty():
		return
	_t += delta
	if _t < THINK_EVERY:
		return
	_t = 0.0
	_cover_think()
	var back: Array = []
	var hp := Vector3(hold_pos.x, 0.0, hold_pos.z)
	for m in members:
		var mp := Vector3(m.position.x, 0.0, m.position.z)
		if m.kind != "medic" and m.order == "idle" and mp.distance_to(hp) > (HOLD_RADIUS if objective.is_empty() else OBJECTIVE_RADIUS):
			back.append(m)
	if not back.is_empty():
		G.issue(team, {"type": _march(), "units": back, "pos": hold_pos, "from_squad": true})


## Job change #78 slice 5: the squad panel button steps Cautious -> Balanced -> Bold -> Cautious.
func cycle_authority() -> int:
	authority = (authority + 1) % AUTHORITY_NAMES.size()
	return authority


func authority_name() -> String:
	return AUTHORITY_NAMES[clampi(authority, 0, AUTHORITY_NAMES.size() - 1)]


## Job change #78 trait-weighted choices: the leader's traits (officer.gd) change the squad's calls.
const EARLY_PULLBACK_FACTOR := 0.75  # Careful/Anxious leaders count as outnumbered at 75% of the usual ratio
const EARLY_PULLBACK_TRAITS := ["Careful", "Anxious"]
const COUNTER_SLACK := {"Bold": 1, "Reckless": 1}  # extra foes a leader will still counter-attack


func _pulls_back_early() -> bool:
	var bias := OfficerScript.pullback_bias(rec)
	if bias != 0:
		return bias > 0
	for t in rec.get("traits", []):
		if t in EARLY_PULLBACK_TRAITS:
			return true
	return false


func _counter_slack() -> int:
	var slack := 1 if OfficerScript.pullback_bias(rec) < 0 else 0   # a Ruthless officer in conflict pushes on
	for t in rec.get("traits", []):
		slack = maxi(slack, int(COUNTER_SLACK.get(t, 0)))
	return slack


## Job change #86 slice 5: a squad with SICK_SQUAD_MIN or more sick members withdraws to its nearest own building
## when the leader is Cautious or Careful/Anxious. Bold leaders push on. Sickness is not an officer failure,
## so nothing is written to the officer's work record here. The cooldown keeps it readable.
const SICK_SQUAD_MIN := 2
const SICK_SQUAD_COOLDOWN := 60.0
const SICK_WITHDRAW_GAP := 4.0   # metres from the building, on the squad's side, so it does not stand inside it
var _sick_t := 0.0
var _sick_quiet := -INF


func _check_sick(delta: float) -> void:
	_sick_t += delta
	if _sick_t < 1.0 or members.is_empty():
		return
	_sick_t = 0.0
	var sick := 0
	for m in members:
		if m.sick_until > 0.0:
			sick += 1
	var cautious := authority == 0 or _pulls_back_early()
	if sick < SICK_SQUAD_MIN or not cautious or authority == 2 or G.time < _sick_quiet:
		return
	var c := _centre()
	var b = G.nearest_building(team, "", c)
	var dest := c
	if b != null:
		var away := Vector3(c.x - b.position.x, 0.0, c.z - b.position.z)
		if away.length() > 0.01:
			dest = Vector3(b.position.x, 0.0, b.position.z) + away.normalized() * SICK_WITHDRAW_GAP
	_sick_quiet = G.time + SICK_SQUAD_COOLDOWN
	last_decision = "withdrew: fever"
	_go_hold(dest)
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): %d sick, pulling back to base" % [who, name, sick], Color(0.6, 1.0, 0.6), c)


## Job change #78: the squad leader notices it is outnumbered and asks for support (cheap check, once a second).
func _check_outnumbered(delta: float) -> void:
	_support_t += delta
	if _support_t < 1.0 or members.is_empty():
		return
	_support_t = 0.0
	var foes := 0
	var foe_sum := Vector3.ZERO
	for u in G.units_near(_centre(), OUTNUMBER_RANGE):
		if u.team != team and u.alive:
			foes += 1
			foe_sum += Vector3(u.position.x, 0.0, u.position.z)
	# Job change #90: with no way out left, a battered squad may surrender (checked before pulling back).
	if foes > 0 and _check_surrender(foes, foe_sum / float(foes)):
		return
	# Job change #78 trait-weighted calls: a Careful or Anxious leader gives up ground at a smaller ratio,
	# a Bold or Reckless one counter-attacks even when the foes are a little more numerous.
	var ratio := OUTNUMBER_RATIO * (EARLY_PULLBACK_FACTOR if _pulls_back_early() else 1.0)
	if foes >= OUTNUMBER_MIN and float(foes) >= ratio * members.size():
		request_support("reinforcements", foes)
		request_artillery(foe_sum / float(foes), foes)
		_pull_back(foe_sum / float(foes))
	elif authority == 2 and foes > 0 and foes < members.size() + _counter_slack():
		_counter_attack(foe_sum / float(foes), foes)


## Job change #90 slice 1: an outnumbered, battered squad with no help near may surrender. The surrender is
## accepted at once (no prompt). `roll` < 0 uses the game RNG; a test passes a fixed number.
func _check_surrender(foes: int, foe_c: Vector3, roll := -1.0) -> bool:
	var fit: Array = members.filter(func(u): return u.alive and Prisoners.kind_may_surrender(u.kind))
	if fit.is_empty():
		return false
	var friends := 0
	for u in G.units_near(_centre(), Prisoners.FRIENDS_RANGE):
		if u.team == team and u.alive and u.squad != self:
			friends += 1
	if not Prisoners.can_surrender(fit.size(), foes, _hp_fraction(), friends):
		return false
	var r := roll if roll >= 0.0 else G.grng.randf()
	# Slice 3: the policy of the side we would surrender to (the other team) sets how willing we are.
	if not Prisoners.surrenders(authority, r, Prisoners.surrender_scale(1 - team) * G.Allegations.surrender_factor(1 - team) * G.Conscience.surrender_factor(1 - team)):
		return false
	for u in fit:
		remove(u)
		u.surrender()
	var held_n: int = G.take_prisoners(team, fit)
	G.Conscience.record(1 - team, "surrender_accept")
	last_decision = "surrendered: %d taken prisoner, %d held" % [fit.size(), held_n]
	if G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		var txt := "%s (Squad %s) surrendered: %d taken prisoner, %d held" % [who, name, fit.size(), held_n]
		if team != G.PLAYER:
			txt = "Enemy squad %s surrendered: %d taken prisoner, %d held" % [name, fit.size(), held_n]
		G.hud.alert(txt, Color(1.0, 0.95, 0.8), foe_c)
	return true


## Job change #78 slice 8: a Bold squad that is not outnumbered but has foes close by (and fewer of them than
## its own members) attack-moves onto that foe group. Uses the same cooldown table as the pull-back.
func _counter_attack(foe_c: Vector3, foes: int) -> void:
	if G.time < float(_support_quiet.get("counter", -INF)):
		return
	_support_quiet["counter"] = G.time + PULLBACK_COOLDOWN[clampi(authority, 0, PULLBACK_COOLDOWN.size() - 1)]
	last_decision = "counter-attacking %d foes (we outnumber them)" % foes
	_go_attack(foe_c)
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): counter-attacking %d foes" % [who, name, foes], Color(1.0, 0.8, 0.4), _centre())


## Job change #78 slice 2: fall back PULLBACK_DIST metres straight away from the foes' centre and make
## that the new hold point, so the squad does not walk straight back into the fight. Once per cooldown.
func _pull_back(foe_c: Vector3) -> void:
	if G.time < float(_support_quiet.get("pullback", -INF)):
		return
	_support_quiet["pullback"] = G.time + PULLBACK_COOLDOWN[clampi(authority, 0, PULLBACK_COOLDOWN.size() - 1)]
	G.Conscience.record(team, "pull_back", self)
	var c := _centre()
	var cover := _find_cover(c, foe_c)
	var dest: Vector3
	var line: String
	if cover != Vector3.ZERO:
		dest = cover
		line = "falling back to cover behind a building"
	else:
		var dir := Vector3(c.x - foe_c.x, 0.0, c.z - foe_c.z)
		if dir.length() < 0.01:
			dir = Vector3(1.0, 0.0, 0.0)
		dest = Vector3(c.x, 0.0, c.z) + dir.normalized() * PULLBACK_DIST
		line = "falling back %d m to a new line" % int(PULLBACK_DIST)
	last_decision = "%s (outnumbered)" % line
	_go_hold(dest)
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): outnumbered, %s" % [who, name, line], Color(1.0, 0.8, 0.4), c)


## Job change #78 slice 3: the nearest open spot on OUR side of a friendly building that stands between the
## squad and the foes, within COVER_DIST of the squad. Returns Vector3.ZERO when there is no such cover.
func _find_cover(c: Vector3, foe_c: Vector3) -> Vector3:
	var to_foes := Vector3(foe_c.x - c.x, 0.0, foe_c.z - c.z)
	if to_foes.length() < 0.01:
		return Vector3.ZERO
	to_foes = to_foes.normalized()
	var best := Vector3.ZERO
	var best_d := COVER_DIST + 1.0
	for b in G.buildings:
		if b.team != team or not b.alive or b.constructing:
			continue
		var bp := Vector3(b.position.x, 0.0, b.position.z)
		var to_b := bp - c
		var d := to_b.length()
		if d > COVER_DIST or d < 0.01 or to_b.normalized().dot(to_foes) < 0.5:
			continue   # too far, or not in front of us toward the foes
		var r: float = float(maxi(b.size.x, b.size.y)) * G.CELL * 0.5
		var spot := bp - to_foes * (r + COVER_STANDOFF)
		if not G.is_open(G.cell_of(spot)):
			continue
		var sd := spot.distance_to(c)
		if sd < best_d:
			best_d = sd
			best = spot
	return best


## Job change #78: the squad asks for help and the staff answers cheaply: idle reserve units (no squad,
## no order) near the squad are sent to its position. Returns how many were sent (0 = refused: feature
## off, still on cooldown, or nobody free). Team-neutral; only the player's team gets the alert line.
var _pending_support := {}   # #93d: a request waiting for a Rival to get moving


func request_support(kind: String, foes: int = 0) -> int:
	if not G.Features.on("squad_leaders") or members.is_empty():
		return 0
	if G.time < float(_support_quiet.get(kind, -INF)):
		return 0
	# #93d: a Rival officer nearby backs the request a few seconds late ("hesitates", never refuses);
	# a Close one makes the next request possible sooner.
	if not _pending_support.is_empty() and G.time < float(_pending_support["at"]):
		return 0
	var late := {}
	if not _pending_support.is_empty():
		late = _pending_support
		_pending_support = {}
	elif OfficerScript.conscience_on():
		var d: Array = G.Bonds.support_delay(self)
		if float(d[0]) > 0.0:
			_pending_support = {"at": G.time + float(d[0]), "kind": kind, "foes": foes}
			if team == G.PLAYER and G.hud != null:
				G.hud.alert("%s hesitates to back %s" % [d[1].officer, officer], Color(1.0, 0.85, 0.5), _centre())
			return 0
	if not late.is_empty():
		kind = String(late["kind"])
		foes = int(late["foes"])
	_support_quiet[kind] = G.time + SUPPORT_COOLDOWN * G.Bonds.support_cooldown_scale(self)
	var c := _centre()
	# Job change #78 Y/N: on the player's team the reserves wait for Y/N from Operations (staff.ask_reinforce),
	# which answers by doctrine if nobody does in time. Only when someone is there to send and Operations
	# is in ADVISE mode with no other question open; otherwise the reserves go at once, as before.
	if kind == "reinforcements" and team == G.PLAYER and G.staff.size() > team and G.staff[team] != null:
		var st = G.staff[team]
		if st.autonomy == "advise" and st.pending.is_empty() and not _reserves_near(c).is_empty():
			st.ask_reinforce(self, c, foes)
			return 0
	return _send_reserves(c, foes, kind, "")


## Units in reserve (not in a squad, idle) close enough to answer a request, at most SUPPORT_MAX.
func _reserves_near(c: Vector3) -> Array:
	var out: Array = []
	for u in G.units_near(c, SUPPORT_RANGE):
		if out.size() >= SUPPORT_MAX:
			break
		if u.team == team and u.alive and u.squad == null and u.order == "idle" and u.guard_of == null:   # #160: guards stay
			out.append(u)
	return out


func _send_reserves(c: Vector3, foes: int, kind: String, by: String) -> int:
	var sent := _reserves_near(c)
	if not sent.is_empty():
		G.issue(team, {"type": "amove", "units": sent, "pos": c})
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): outnumbered %d to %d, requests %s, %d sent from reserve%s" % [who, name, foes, members.size(), kind, sent.size(), by],
			Color(1.0, 0.8, 0.4), c)
	return sent.size()


## Job change #78 Y/N: Operations' answer to a reserves question. approved = send them; false = refuse.
## `by` is "" for a player's answer, or " (doctrine decided)" when the wait ran out.
func send_reinforcements(c: Vector3, foes: int, approved: bool, by: String) -> int:
	if not approved:
		last_decision = "reinforcements refused by Operations"
		if G.hud != null:
			G.hud.alert("Operations: reserves stay where they are.", Color(0.8, 0.8, 0.8))
		return 0
	var n := _send_reserves(c, foes, "reinforcements", by)
	last_decision = "reinforcements: %d sent from reserve%s" % [n, by]
	return n


## Job change #78 medic request: a squad with a badly wounded member asks for a medic (checked once a second).
## A medic unit does not exist yet (#27 is queued). If one is alive it is sent; otherwise the staff refuses and
## says so, so the request is visible and nothing is faked.
const WOUNDED_FRACTION := 0.35
var _medic_t := 0.0


func _check_wounded(delta: float) -> void:
	_medic_t += delta
	if _medic_t < 1.0 or members.is_empty():
		return
	_medic_t = 0.0
	var hurt_person := false
	var hurt_vehicle := false
	for m in members:
		if not (is_instance_valid(m) and m.alive):
			continue
		if m.hp < m.max_hp * WOUNDED_FRACTION:
			if m.armor == "vehicle":
				hurt_vehicle = true
			else:
				hurt_person = true
	if hurt_person:
		request_medic()
	if hurt_vehicle:
		request_repair()


## Job change #78 repair request: a squad with a badly damaged vehicle sends that vehicle to our War Factory
## (the same drive-in the player does with a right-click). No War Factory standing = refused, with the reason.
const VEHICLE_HURT := 0.5


func request_repair() -> bool:
	if not G.Features.on("squad_leaders") or members.is_empty():
		return false
	if G.time < float(_support_quiet.get("repair", -INF)):
		return false
	_support_quiet["repair"] = G.time + SUPPORT_COOLDOWN
	var c := _centre()
	var factory = null
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == team and b.kind == "factory":
			factory = b
			break
	var vehicles: Array = []
	for m in members:
		if is_instance_valid(m) and m.alive and m.armor == "vehicle" and m.hp < m.max_hp * VEHICLE_HURT:
			vehicles.append(m)
	var sent := factory != null and not vehicles.is_empty()
	if sent:
		G.issue(team, {"type": "move", "units": vehicles, "pos": factory.exit_point(), "auto": true, "from_squad": true})
		last_decision = "repair: %d vehicle(s) sent to the War Factory" % vehicles.size()
	else:
		last_decision = "repair refused: %s" % ("no War Factory standing" if factory == null else "no vehicle is badly hurt")
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): damaged vehicle, requests repair - %s" % [who, name,
			"sending it to the War Factory" if sent else last_decision.trim_prefix("repair refused: ")],
			Color(1.0, 0.8, 0.4), c)
	return sent


## Job change #78 artillery request: when a squad is outnumbered, it asks for a free Mortar Crawler (kind "mortar")
## to fire on the foe centre (an attack-move, so the mortar fires as it comes into its band). No free mortar =
## refused, with the reason in last_decision (same pattern as medic and repair).
func request_artillery(target: Vector3, foes: int) -> bool:
	if not G.Features.on("squad_leaders") or members.is_empty():
		return false
	if G.time < float(_support_quiet.get("artillery", -INF)):
		return false
	_support_quiet["artillery"] = G.time + SUPPORT_COOLDOWN
	var mortar = null
	var any_mortar := false
	for u in G.units:
		if u.team == team and u.alive and u.kind == "mortar":
			any_mortar = true
			if u.squad == null:
				mortar = u
				break
	if mortar != null:
		G.issue(team, {"type": "amove", "units": [mortar], "pos": target})
		last_decision = "artillery: mortar sent to shell the foe (%d)" % foes
	else:
		last_decision = "artillery refused: %s" % ("mortars are all in squads" if any_mortar else "no mortar in the army yet")
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): outnumbered, requests artillery - %s" % [who, name,
			"mortar sent" if mortar != null else last_decision.trim_prefix("artillery refused: ")],
			Color(1.0, 0.8, 0.4), _centre())
	return mortar != null


func request_medic() -> bool:
	if not G.Features.on("squad_leaders") or members.is_empty():
		return false
	if members.any(func(m): return m.kind == "medic" and m.alive):
		return true   # the squad has its own
	if G.time < float(_support_quiet.get("medic", -INF)):
		return false
	_support_quiet["medic"] = G.time + SUPPORT_COOLDOWN
	var c := _centre()
	var medic = null
	for u in G.units:
		if u.team == team and u.alive and u.kind == "medic" and u.squad == null:
			medic = u
			break
	if medic != null:
		G.issue(team, {"type": "amove", "units": [medic], "pos": c})
	last_decision = "medic sent to the wounded" if medic != null else "medic refused: none in the army yet"
	if team == G.PLAYER and G.hud != null:
		var who := officer if officer != "" else "Squad " + name
		G.hud.alert("%s (Squad %s): wounded, requests a medic - %s" % [who, name, "sending one" if medic != null else "none in the army yet"],
			Color(1.0, 0.8, 0.4), c)
	return medic != null


func _pick_leader() -> void:
	var mixed: bool = G.Company.on()
	var cur_ok: bool = leader != null and is_instance_valid(leader) and leader.alive and members.has(leader)
	if cur_ok and (not mixed or G.squad_class(leader) == "infantry"):
		return
	var best = leader if cur_ok else null
	for m in members:
		if is_instance_valid(m) and m.alive and m.kind != "medic":
			if best == null:
				best = m
			if mixed and G.squad_class(m) == "infantry" and G.squad_class(best) != "infantry":
				best = m   # #181: the officer walks with the infantry (the slow part leads)
				break
	leader = best


## Player takes direct control (Enter). Cancels the squad's own order logic until give_back().
func take() -> void:
	locked = true
	post = {}   # under direct control: no automatic return
	holding = false
	defend_b = null


## Hand the squad back to the staff: it holds where it stands.
func give_back() -> void:
	locked = false
	yours = false
	var list := living()
	if list.is_empty():
		return
	var c := Vector3.ZERO
	for m in list:
		c += m.position
	hold(c / float(list.size()))
	auto_job = "free"


## Job change #36 kill feed: one kill by a member of this squad. Called from entity.gd take_damage.
func record_kill() -> void:
	if rec.is_empty():
		return
	rec["kills"] = int(rec.get("kills", 0)) + 1


## Job change #36 part 3: the officer's work record is fed here, in one place.
## A drop in living members = "lost". A held position with no loss for WORK_HOLD_TIME = one "held".
func _record_work(delta: float) -> void:
	if rec.is_empty():
		return
	OfficerScript.tick(rec, delta)
	var n := members.size()
	if _alive_prev >= 0 and n < _alive_prev:
		rec["lost"] = int(rec["lost"]) + (_alive_prev - n)
		_held_t = 0.0
	_alive_prev = n
	if holding and n > 0:
		_held_t += delta
		if _held_t >= WORK_HOLD_TIME:
			_held_t = 0.0
			rec["held"] = int(rec["held"]) + 1


# Job change #93b slices 3-4: what a conflict with the leader's decisions does to this squad's officer.
# Mild: sits on a disliked order for a few seconds. Firm: lower leadership/morale, pulls back or pushes on
# sooner. Hard: refuses the Strike role once. Every step is announced once, before it bites (warning first).
var _pending_order := {}       # {"kind", "pos", "at"}: a delayed hold/attack
var _refused_t := -INF         # game time of the last refusal (the leader may insist within INSIST_WINDOW)
var _announced_level := 0
var stage_log: Array = []      # [[game time, stage]] for the recap and tests
var hesitations := 0
var refusals := 0


func _who() -> String:
	return officer if officer != "" else "Squad " + name


func _say(txt: String, col: Color) -> void:
	if team == G.PLAYER and G.hud != null:
		G.hud.alert(txt, col, _centre())


## Returns true when the order was put off (the officer hesitates); it runs after the delay.
func _delay_order(kind: String, p: Vector3) -> bool:
	if not _pending_order.is_empty() and _pending_order.get("running", false):
		return false
	var d := OfficerScript.order_delay(rec, kind)
	if d <= 0.0:
		return false
	_pending_order = {"kind": kind, "pos": p, "at": G.time + d}
	hesitations += 1
	_say("%s hesitates (%s)" % [_who(), "an order he dislikes"], Color(1.0, 0.85, 0.5))
	return true


func _refuses_role(r: String) -> bool:
	if not OfficerScript.refuses(rec, r):
		return false
	if G.time - _refused_t <= OfficerScript.INSIST_WINDOW:
		# the leader insists: he obeys, at a cost in trust
		rec["trust"] = clampf(float(rec["trust"]) + OfficerScript.INSIST_TRUST, 0.0, 100.0)
		_refused_t = -INF
		_say("%s obeys under protest (trust down)" % _who(), Color(1.0, 0.7, 0.5))
		return false
	_refused_t = G.time
	refusals += 1
	_say("%s refuses the %s order: it goes against his conscience. Give it again to insist." % [_who(), r.capitalize()], Color(1.0, 0.6, 0.5))
	return true


func _conscience_think(delta: float) -> void:
	if not OfficerScript.conscience_on():
		return
	# a delayed order runs now
	if not _pending_order.is_empty() and G.time >= float(_pending_order["at"]):
		var po := _pending_order
		po["running"] = true
		if po["kind"] == "attack":
			attack(po["pos"])
		else:
			hold(po["pos"])
		_pending_order = {}
	# a support request held back by a Rival goes out now
	if not _pending_support.is_empty() and G.time >= float(_pending_support["at"]):
		request_support(String(_pending_support["kind"]), int(_pending_support["foes"]))
	# a refusal the leader let stand for a while is accepted: trust comes back a little
	if _refused_t > -INF and G.time - _refused_t > OfficerScript.INSIST_WINDOW:
		rec["trust"] = clampf(float(rec["trust"]) + OfficerScript.ACCEPT_TRUST, 0.0, 100.0)
		_refused_t = -INF
	# warnings, once each time a step is reached
	var lv := OfficerScript.level(rec)
	if lv > _announced_level:
		var words := ["", "slower to carry out orders he dislikes", "doubting your leadership: lower leadership and morale", "ready to refuse orders that go against his conscience"]
		_say("%s is troubled: %s." % [_who(), words[clampi(lv, 1, 3)]], Color(1.0, 0.85, 0.5))
	_announced_level = lv
	var st := OfficerScript.advance_stage(rec)
	if st > 0:
		stage_log.append([G.time, st])
		var extra := ""
		if st >= 2:
			extra = " Talk to him, move him, or change course."
		_say("%s is %s with your orders.%s" % [_who(), OfficerScript.STAGE_NAMES[st].to_lower(), extra], Color(1.0, 0.7, 0.4))
