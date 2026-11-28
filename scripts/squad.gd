extends RefCounted
## Squad (Job change #35, session A): a named group of combat units with a leader and a Hold order.
## Every unit move goes through G.issue(team, cmd) with from_squad = true, so the squad uses the same
## command path as the player and the AI, and a direct player order removes the unit from its squad.
## Team-neutral: no team checks here. The AI is just another caller of hold().

const MAX_MEMBERS := 8
const HOLD_RADIUS := 4.0      # a member further than this from the hold point (and idle) is pulled back
const THINK_EVERY := 1.0      # seconds of game time between squad decisions
const NAMES := ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]
# Officer names (Job change #36, part 1): original names, 8 x 8 = 64 unique "First Surname" pairs.
const OFFICER_FIRST := ["Wren", "Hale", "Dreth", "Ostrander", "Mira", "Kell", "Tobin", "Sable"]
const OFFICER_SURNAME := ["Varga", "Ashby", "Corle", "Fenn", "Quill", "Brandt", "Idris", "Morrow"]

var team: int
var name := ""
var officer := ""            # the named squad leader, e.g. "Wren Varga" (Job change #36)
var members: Array = []
var leader = null            # first living member for now; the highest rank once #34 exists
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


func _init(t: int, n: String) -> void:
	team = t
	name = n


## Unique officer name for the n-th squad of a team (deterministic, no RNG, same for both teams).
static func officer_name(n: int) -> String:
	var i := n % (OFFICER_FIRST.size() * OFFICER_SURNAME.size())
	return "%s %s" % [OFFICER_FIRST[i % OFFICER_FIRST.size()], OFFICER_SURNAME[i / OFFICER_FIRST.size()]]


func add(u) -> void:
	if members.has(u):
		return
	members.append(u)
	u.squad = self
	_pick_leader()


## Called by G.issue for any direct order (player, AI or test) that is not from a squad.
func remove(u) -> void:
	members.erase(u)
	if u.squad == self:
		u.squad = null
	if members.is_empty():
		holding = false
	_pick_leader()


func living() -> Array:
	var out: Array = []
	for m in members:
		if is_instance_valid(m) and m.alive:
			out.append(m)
	return out


## Player/AI Hold order: an explicit order, so it ends any defend duty.
func hold(p: Vector3) -> void:
	defend_b = null
	_go_hold(p)


func _go_hold(p: Vector3) -> void:
	holding = true
	hold_pos = p
	_t = THINK_EVERY
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": "move", "units": list, "pos": p, "from_squad": true})


## Attack: attack-move the whole squad to a point and drop any hold (Job change #35 part 3).
## An explicit order, so it ends any defend duty.
func attack(p: Vector3) -> void:
	defend_b = null
	_go_attack(p)


func _go_attack(p: Vector3) -> void:
	holding = false
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": "amove", "units": list, "pos": p, "from_squad": true})


## Defend a friendly building: hold beside it; if it takes damage, attack-move onto the nearby enemy;
## when the fight is over, go back to holding beside it.
func defend(b) -> void:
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
		if m == shield or m.order != "idle" or m._shields_line(from, shield):
			continue
		var cp: Vector3 = shield.position + away * (shield.radius + m.radius + 0.8)
		cp.y = 0.0
		if cp.distance_to(hp) > HOLD_RADIUS:
			continue
		cover_orders += 1
		G.issue(team, {"type": "move", "units": [m], "pos": cp, "from_squad": true})


func think(delta: float) -> void:
	members = living()
	_pick_leader()
	if locked:
		return
	_defend_think(delta)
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
		if m.order == "idle" and mp.distance_to(hp) > HOLD_RADIUS:
			back.append(m)
	if not back.is_empty():
		G.issue(team, {"type": "move", "units": back, "pos": hold_pos, "from_squad": true})


func _pick_leader() -> void:
	if leader != null and is_instance_valid(leader) and leader.alive and members.has(leader):
		return
	leader = null
	for m in members:
		if is_instance_valid(m) and m.alive:
			leader = m
			return


## Player takes direct control (Enter). Cancels the squad's own order logic until give_back().
func take() -> void:
	locked = true
	holding = false
	defend_b = null


## Hand the squad back to the staff: it holds where it stands.
func give_back() -> void:
	locked = false
	var list := living()
	if list.is_empty():
		return
	var c := Vector3.ZERO
	for m in list:
		c += m.position
	hold(c / float(list.size()))
