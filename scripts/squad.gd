extends RefCounted
## Squad (Job change #35, session A): a named group of combat units with a leader and a Hold order.
## Every unit move goes through G.issue(team, cmd) with from_squad = true, so the squad uses the same
## command path as the player and the AI, and a direct player order removes the unit from its squad.
## Team-neutral: no team checks here. The AI is just another caller of hold().

const MAX_MEMBERS := 8
const HOLD_RADIUS := 4.0      # a member further than this from the hold point (and idle) is pulled back
const THINK_EVERY := 1.0      # seconds of game time between squad decisions
const NAMES := ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]

var team: int
var name := ""
var members: Array = []
var leader = null            # first living member for now; the highest rank once #34 exists
var holding := false
var hold_pos := Vector3.ZERO
var _t := 0.0


func _init(t: int, n: String) -> void:
	team = t
	name = n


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


func hold(p: Vector3) -> void:
	holding = true
	hold_pos = p
	_t = THINK_EVERY
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": "move", "units": list, "pos": p, "from_squad": true})


## Attack: attack-move the whole squad to a point and drop any hold (Job change #35 part 3).
func attack(p: Vector3) -> void:
	holding = false
	var list := living()
	if not list.is_empty():
		G.issue(team, {"type": "amove", "units": list, "pos": p, "from_squad": true})


func think(delta: float) -> void:
	members = living()
	_pick_leader()
	if not holding or members.is_empty():
		return
	_t += delta
	if _t < THINK_EVERY:
		return
	_t = 0.0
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
