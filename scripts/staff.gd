extends RefCounted
## Staff (Job change #35, session B): the Operations department, in ADVISE mode.
## When one of this team's squads is in contact (an enemy unit within CONTACT_RANGE) and is not already
## holding, Operations proposes a Hold at that spot. Nothing happens until the player presses Y (approve)
## or N (reject). Proposals expire, and a rejected squad is left alone for a while, so the staff does not nag.
## Team-neutral: the team is a parameter. Orders go through G.issue (inside squad.hold), like everything else.

const THINK_EVERY := 2.0       # seconds between proposal checks
const CONTACT_RANGE := 20.0    # metres from a member to an enemy unit that counts as contact
const EXPIRE_AFTER := 30.0     # a proposal not answered in this many seconds is dropped
const QUIET_AFTER_NO := 120.0  # after a rejection, do not re-propose for this squad

var team: int
var autonomy := "advise"       # only ADVISE is built; "auto" and "manual" come with the Quartermaster
var pending: Dictionary = {}   # {"sq": squad, "pos": Vector3, "expires": float}; at most one at a time
var _t := 0.0
var _quiet_until: Dictionary = {}  # squad -> game time before which no new proposal is made


func _init(t: int) -> void:
	team = t


func think(delta: float) -> void:
	_t += delta
	if not pending.is_empty() and G.time > pending["expires"]:
		G.hud.message("Operations: proposal expired.", Color(0.7, 0.7, 0.7))
		pending = {}
	if _t < THINK_EVERY or not pending.is_empty() or autonomy != "advise":
		return
	_t = 0.0
	for sq in G.squads[team]:
		if sq.holding or sq.living().is_empty():
			continue
		if G.time < _quiet_until.get(sq, 0.0):
			continue
		if _enemy_in_contact(sq):
			pending = {"sq": sq, "pos": _centroid(sq), "expires": G.time + EXPIRE_AFTER}
			G.hud.message("Operations: %s is in contact. Hold here? Y = yes, N = no" % sq.name, Color(1.0, 0.85, 0.4))
			return


## Y key: the player approves the pending proposal; the squad takes the Hold.
func approve() -> void:
	if pending.is_empty():
		return
	var sq = pending["sq"]
	var p: Vector3 = pending["pos"]
	pending = {}
	if sq.living().is_empty():
		return
	sq.hold(p)
	G.hud.message("Operations: understood. %s holds here." % sq.name, Color(0.6, 1.0, 0.7))


## N key: the player rejects it; this squad is not asked again for a while.
func reject() -> void:
	if pending.is_empty():
		return
	var sq = pending["sq"]
	_quiet_until[sq] = G.time + QUIET_AFTER_NO
	pending = {}
	G.hud.message("Operations: noted. %s keeps its own plan." % sq.name, Color(0.8, 0.8, 0.8))


func _enemy_in_contact(sq) -> bool:
	for m in sq.living():
		var mp := Vector3(m.position.x, 0.0, m.position.z)
		for u in G.units:
			if u.team == team or not u.alive:
				continue
			if mp.distance_to(Vector3(u.position.x, 0.0, u.position.z)) <= CONTACT_RANGE:
				return true
	return false


func _centroid(sq) -> Vector3:
	var c := Vector3.ZERO
	var list: Array = sq.living()
	for m in list:
		c += m.position
	return c / float(maxi(list.size(), 1))
