extends RefCounted
## Staff (Job change #35, session B): the Operations department, in ADVISE mode.
## When one of this team's squads is in contact (an enemy unit within CONTACT_RANGE) and is not already
## holding, Operations proposes a Hold at that spot. Nothing happens until the player presses Y (approve)
## or N (reject). Proposals expire, and a rejected squad is left alone for a while, so the staff does not nag.
## Team-neutral: the team is a parameter. Orders go through G.issue (inside squad.hold), like everything else.

const Goals = preload("res://scripts/leader_goals.gd")
const THINK_EVERY := 2.0       # seconds between proposal checks
const CONTACT_RANGE := 20.0    # metres from a member to an enemy unit that counts as contact
const EXPIRE_AFTER := 30.0     # a proposal not answered in this many seconds is dropped
const QUIET_AFTER_NO := 120.0  # after a rejection, do not re-propose for this squad
const DECIDE_SECS := 10.0     # Job change #111 step 1: the leader's bubble waits this long, then the leader does it
const ASK_WAIT := 20.0         # Job change #78: a reserves question waits this long for Y/N, then doctrine decides

var turrets = preload("res://scripts/auto_turrets.gd").new()   # turrets built without asking (switch)
var team: int
var autonomy := "advise"       # only ADVISE is built; "auto" and "manual" come with the Quartermaster
var pending: Dictionary = {}   # {"sq": squad, "pos": Vector3, "expires": float}; at most one at a time
var _t := 0.0
var _quiet_until: Dictionary = {}  # squad -> game time before which no new proposal is made

# Quartermaster (Job change #35, S4): AUTO unit production. Off by default; the Q key turns it on.
# It only queues units through G.queue_unit, the same path the player's buttons use.
const QM_THINK_EVERY := 3.0    # seconds between production checks
const QM_RESERVE := 150        # credits kept back so the Quartermaster never empties the bank
const QM_MESSAGE_GAP := 10.0   # seconds between its chat messages
var qm_auto := false
# Doctrine (cycled with P and B). Only changes the Quartermaster's order; the player can always override.
const PRIORITIES := ["balanced", "economy", "defence", "offence", "tech"]
const RISKS := ["normal", "cautious", "allin"]
var priority := "balanced"
var risk := "normal"
# Autopilot (Job change #37): the staff plays this seat using the player's own doctrine. It turns the
# Quartermaster on and answers Operations' Hold proposals itself. Locked (player-controlled) squads are skipped.
var autopilot := false
var off := false  # set only by the AI-vs-AI lab
var _qm_before := false
var _qm_t := 0.0
var _qm_msg_t := -100.0
# Roles (Job change #41): doctrine decides which standing roles the squads get (cycled order, one per squad).
const ROLE_PLANS := {
	"balanced": ["defense", "escort", "strike"],
	"economy": ["escort", "defense", "escort", "strike"],
	"defence": ["defense", "highground", "defense", "escort", "highground"],
	"offence": ["strike", "strike", "defense", "escort", "strike"],
	"tech": ["defense", "escort", "highground"],
}
const IDLE_BEFORE_PROPOSAL := 10.0
var _idle_since: Dictionary = {}
var _role_t := 0.0


var away = null   # Job change #75: away mode (F6), see away.gd
var lead = null   # officers running their squads by default, see officers_lead.gd


func _init(t: int) -> void:
	team = t
	away = preload("res://scripts/away.gd").new(t)
	lead = preload("res://scripts/officers_lead.gd").new(t)


## Q key: switch the Quartermaster between AUTO and off.
func cycle_priority() -> void:
	priority = _next(PRIORITIES, priority)
	G.hud.message("Doctrine: priority %s." % priority, Color(0.7, 0.9, 1.0))


func cycle_risk() -> void:
	risk = _next(RISKS, risk)
	G.hud.message("Doctrine: risk %s." % risk, Color(0.7, 0.9, 1.0))


func _next(list: Array, cur: String) -> String:
	return list[(list.find(cur) + 1) % list.size()]


func set_autopilot(on: bool) -> void:
	if on == autopilot:
		return
	autopilot = on
	if on:
		_qm_before = qm_auto
		qm_auto = true
		G.hud.message("Autopilot ON: the staff plays for you. Enter = take a squad, Esc = cancel.", Color(0.7, 0.9, 1.0))
	else:
		qm_auto = _qm_before
		G.hud.message("Autopilot OFF: you command again.", Color(0.7, 0.9, 1.0))


## F6 (Job change #75): away mode on or off. Returns the summary lines when it ends.
func toggle_away() -> Array:
	if away.on:
		return away.leave(self)
	away.enter(self)
	return []


func toggle_quartermaster() -> void:
	qm_auto = not qm_auto
	G.hud.message("Quartermaster: AUTO %s." % ("on" if qm_auto else "off"), Color(0.7, 0.9, 1.0))


## Keeps two harvesters alive or in the factory queue, and keeps two units queued at each of
## barracks and factory, as long as credits stay above the reserve.
func _quartermaster(delta: float) -> void:
	if not qm_auto:
		return
	_qm_t += delta
	if _qm_t < QM_THINK_EVERY:
		return
	_qm_t = 0.0
	var harvs := 0
	for u in G.units:
		if u.team == team and u.kind == "harvester":
			harvs += 1
	harvs += G.queues[team]["factory"].count("harvester")
	# Doctrine priority changes the targets; risk changes how much cash is kept back.
	var harv_goal := 2
	var barracks_goal := 2
	var factory_goal := 2
	var reserve: int = QM_RESERVE
	match priority:
		"economy": harv_goal = 3
		"defence": barracks_goal = 3
		"offence": factory_goal = 3
		"tech": reserve += 200   # keep cash for buildings
	match risk:
		"cautious": reserve += 150
		"allin": reserve = 50
	var want: Array = []
	if harvs < harv_goal:
		want.append("harvester")
	if G.queues[team]["barracks"].size() < barracks_goal:
		want.append("trooper")
	if G.queues[team]["factory"].size() < factory_goal and G.Company.want_vehicle(team):
		want.append("tank")   # #181: one tank per harvester (two after an attack), the rest is infantry
	for kind in want:
		if G.money[team] < int(G.UNITS[kind]["cost"]) + reserve:
			continue
		if G.queue_unit(team, kind) and G.time - _qm_msg_t >= QM_MESSAGE_GAP:
			_qm_msg_t = G.time
			G.hud.message("Quartermaster: queued a %s." % G.UNITS[kind]["name"], Color(0.7, 0.9, 1.0))


## The role the doctrine still wants: the plan minus the roles squads already have.
func suggest_role(sq) -> String:
	var want: Array = ROLE_PLANS.get(priority, ROLE_PLANS["balanced"]).duplicate()
	for q in G.squads[team]:
		if q != sq and q.role != "none" and not q.living().is_empty() and want.has(q.role):
			want.erase(q.role)
	if not autopilot:
		want = want.filter(func(r): return r != "strike")   # attacks are the player's call
	return want[0] if not want.is_empty() else "defense"


## Autopilot: every squad without a role gets one from the doctrine plan.
func _assign_roles(delta: float) -> void:
	_role_t += delta
	if _role_t < 3.0:
		return
	_role_t = 0.0
	for sq in G.squads[team]:
		if sq.role == "none" and sq.objective.is_empty() and not sq.locked and not sq.yours and not sq.living().is_empty():
			var r: String = suggest_role(sq)
			sq.set_role(r)
			G.hud.alert("Operations: %s takes the %s role." % [sq.name, sq.role_name()], Color(0.7, 0.9, 1.0))


func think(delta: float) -> void:
	if off:
		return   # AI-vs-AI lab (#32): the lab's player brain runs without staff, like the enemy side
	if away.on:
		away.think(delta, self)
	_quartermaster(delta)
	if team == G.PLAYER:
		turrets.tick(delta)
	var leading: bool = team == G.PLAYER and lead.on(self)
	if autopilot:
		_assign_roles(delta)   # officers who lead do not: the first three wait, the rest use officers_auto.gd
	if leading:
		lead.think(delta, self)
	_t += delta
	if not pending.is_empty() and pending["sq"].locked:
		pending = {}   # the player took that squad
	if (autopilot or (leading and not pending.has("doctrine_at"))) and not pending.is_empty():
		approve()
	# Job change #78 Y/N: nobody answered the reserves question in time, so doctrine decides.
	if not pending.is_empty() and pending.has("doctrine_at") and G.time > pending["doctrine_at"]:
		var asked: Dictionary = pending
		pending = {}
		asked["sq"].send_reinforcements(asked["pos"], asked["foes"], doctrine_sends(), " (doctrine decided)")
	# Job change #111 step 1: nobody answered the leader's bubble in time, so the leader goes ahead.
	# Only if the situation still holds: a squad still free for its objective, or a hold while the foe is still in contact.
	# Otherwise (a repair run, a new order, men still moving or fighting back) the proposal is dropped,
	# so the leader never overrides the player, a repair or a march.
	# Player team only for now: the enemy's staff has no player to ask, and its holds would stall its own attacks.
	if team == G.PLAYER and not pending.is_empty() and pending.has("auto_at") and G.time > pending["auto_at"]:
		var due: Dictionary = pending
		pending = {}
		var dsq = due["sq"]
		var living: Array = dsq.living()
		var still: bool = false
		if due.has("obj"):
			still = Goals.fit(dsq) and Goals.unclaimed(dsq, due["obj"])
		else:
			still = not living.is_empty() and not dsq.locked and _enemy_in_contact(dsq) \
				and not living.any(func(m): return m.order == "move" or m.order == "react")
		if still:
			pending = due
			approve()
			G.hud.alert("%s: no answer, the leader goes ahead." % dsq.name, Color(0.8, 0.9, 1.0))
		else:
			G.hud.alert("Operations: %s: the situation changed, proposal dropped." % dsq.name, Color(0.7, 0.7, 0.7))
			_quiet_until[dsq] = G.time + EXPIRE_AFTER   # do not ask again straight away
	if not pending.is_empty() and G.time > pending["expires"]:
		G.hud.alert("Operations: proposal expired.", Color(0.7, 0.7, 0.7))
		pending = {}
	if _t < THINK_EVERY or not pending.is_empty() or autonomy != "advise":
		return
	_t = 0.0
	for sq in G.squads[team]:
		if sq.holding or sq.locked or sq.living().is_empty() or sq.on_post() or sq.look.has("man"):
			continue
		if (sq.yours or lead.crew.has(sq)) and lead.on(self):
			continue   # the player sent this squad: it does not stop to hold on its own
		if G.time < _quiet_until.get(sq, 0.0):
			continue
		if _enemy_in_contact(sq):
			pending = {"sq": sq, "pos": _centroid(sq), "expires": G.time + EXPIRE_AFTER}
			if G.Features.on("leader_auto"):   # off = no bubble, no auto-act: the proposal just expires
				pending["auto_at"] = G.time + DECIDE_SECS
				pending["text"] = "%s: in contact, taking hold here?" % sq.name
			if team == G.PLAYER and lead.on(self):
				approve()   # his officer decides: nothing to ask the player
				return
			G.hud.alert("Operations: %s is in contact. Hold here? Y = yes, N = no" % sq.name, Color(1.0, 0.85, 0.4))
			return
	# Idle and without a role for a while (player team only): propose one.
	if team != G.PLAYER or lead.on(self):   # officers who lead take their jobs without asking (_assign_roles)
		return
	for sq in G.squads[team]:
		var list: Array = sq.living()
		var idle: bool = sq.role == "none" and not sq.locked and not list.is_empty() and sq.defend_b == null \
			and sq.objective.is_empty() and not sq.holding and list.all(func(m): return m.is_free_for_staff())
		if not idle:
			_idle_since.erase(sq)
			continue
		if G.Company.kind_of(list) == "support":
			continue   # mortar/sniper squads are guarded by others; their idle proposals would block the queue
		if not _idle_since.has(sq):
			_idle_since[sq] = G.time
		if G.time - _idle_since[sq] < IDLE_BEFORE_PROPOSAL or G.time < _quiet_until.get(sq, 0.0):
			continue
		# Job change #111 step 2: the leader picks an objective and goes unless told no.
		if G.Features.on("leader_auto") and Goals.fit(sq):
			var o: Dictionary = Goals.choose(sq)
			if not o.is_empty():
				pending = {"sq": sq, "obj": o, "expires": G.time + EXPIRE_AFTER,
					"auto_at": G.time + DECIDE_SECS, "text": Goals.line(sq, o)}
				G.hud.alert("%s. Y = yes, N = no" % Goals.line(sq, o), Color(1.0, 0.85, 0.4))
				return
		var r: String = suggest_role(sq)
		# No auto_at: a role change moves the squad, so only the player answers it (it expires as before).
		pending = {"sq": sq, "role": r, "expires": G.time + EXPIRE_AFTER}
		G.hud.alert("Operations: %s is idle, assign %s? Y = yes, N = no" % [sq.name, G.SquadScript.ROLE_NAMES[r]], Color(1.0, 0.85, 0.4))
		return


## Y key: the player approves the pending proposal; the squad takes the Hold.
func approve() -> void:
	if pending.is_empty():
		return
	if pending.get("kind", "") == "reinforce":
		var yes: Dictionary = pending
		pending = {}
		yes["sq"].send_reinforcements(yes["pos"], yes["foes"], true, "")
		return
	var sq = pending["sq"]
	if pending.has("obj"):
		var o: Dictionary = pending["obj"]
		pending = {}
		if not sq.living().is_empty() and Goals.unclaimed(sq, o):
			Goals.take(sq, o)
			G.hud.alert("%s." % Goals.line(sq, o), Color(0.6, 1.0, 0.7))
		return
	var pending_role: String = pending.get("role", "")
	var p: Vector3 = pending.get("pos", Vector3.ZERO)
	pending = {}
	if sq.living().is_empty():
		return
	if pending_role != "":
		sq.set_role(pending_role)
		G.hud.alert("Operations: understood. %s is now %s." % [sq.name, sq.role_name()], Color(0.6, 1.0, 0.7))
		return
	if lead.on(self):   # his officer took this hold, not the player: no change of job, no second thoughts
		sq.post = {}
		sq.defend_b = null
		sq._drop_objective()
		sq._go_hold(p)
	else:
		sq.hold(p)
	G.hud.alert("Operations: understood. %s holds here." % sq.name, Color(0.6, 1.0, 0.7))


## N key: the player rejects it; this squad is not asked again for a while.
func reject() -> void:
	if pending.is_empty():
		return
	if pending.get("kind", "") == "reinforce":
		var no: Dictionary = pending
		pending = {}
		no["sq"].send_reinforcements(no["pos"], no["foes"], false, "")
		return
	var sq = pending["sq"]
	_quiet_until[sq] = G.time + QUIET_AFTER_NO
	pending = {}
	G.hud.alert("Operations: noted. %s keeps its own plan." % sq.name, Color(0.8, 0.8, 0.8))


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


## Job change #78 Y/N: a squad outnumbered on the player's team asks for its reserves. Y sends them, N refuses,
## and if nobody answers within ASK_WAIT seconds the doctrine decides (see doctrine_sends).
func ask_reinforce(sq, pos: Vector3, foes: int) -> void:
	# Away mode (#75): nobody is there to press Y/N, so doctrine answers at once.
	if away != null and away.on:
		sq.send_reinforcements(pos, foes, doctrine_sends(), " (away: doctrine decided)")
		return
	if team == G.PLAYER and sq.on_post():   # an officer on his post asks nothing
		sq.send_reinforcements(pos, foes, doctrine_sends(), " (on post: doctrine decided)")
		return
	pending ={"sq": sq, "kind": "reinforce", "pos": pos, "foes": foes,
		"expires": G.time + EXPIRE_AFTER, "doctrine_at": G.time + ASK_WAIT}
	if G.hud != null:
		G.hud.alert("Operations: %s is outnumbered %d to %d. Send reserves? Y = yes, N = no (doctrine decides in %d s)"
			% [sq.name, foes, sq.members.size(), int(ASK_WAIT)], Color(1.0, 0.85, 0.4))


## Doctrine's answer when nobody replies: a Cautious doctrine keeps the reserves at home, the others send them.
func doctrine_sends() -> bool:
	return risk != "cautious"
