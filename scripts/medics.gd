# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #27 medic: an unarmed infantry support unit. It heals friendly INFANTRY (never vehicles, never itself),
## one target at a time, short range, and walks to the most wounded one nearby when idle. Healing stops while the
## medic itself was hit in the last few seconds, and at most MAX_MEDICS medics can heal one target at once.
## Tim 2026-12-24: medics stay out of the battle: they back away from a near enemy (still treating anyone already
## in reach) and do not walk to a patient who is in the thick of it.
## Team-neutral: the same code runs for the player and the AI. Called from Unit._think (every 0.25 s).

const HEAL_RANGE := 4.0     # m between edges
const SEEK_RANGE := 28.0    # m: how far an idle medic looks for a wounded friend
const HEAL_RATE := 5.0      # hp per second per medic
const MAX_MEDICS := 2       # medics that can heal one target at the same time
const DANGER := 14.0        # m: an enemy this close to the medic: back away
const PATIENT_DANGER := 10.0  # m: do not walk to a patient with an enemy this close to him
const STEP_BACK := 9.0      # m
const OWN_ORDER := 10.0     # s a loose medic obeys the player's order before looking after himself
const NEAR_HOME := 14.0     # m from the Command Center
const TICK := 0.25          # the think tick that calls us
const HEALABLE := ["trooper", "rocket", "sniper", "scout", "spy", "bomber", "medic"]


static func can_heal(m, u) -> bool:
	return u != m and u.alive and u.team == m.team and u.kind in HEALABLE and u.hp < u.max_hp


## One think tick for medic `m`.
static func think(m) -> void:
	var danger := _back_away(m)
	var leaving: bool = _homeward(m, danger) or (m.squad != null and m.squad.marching() \
		and m.position.distance_to(m.squad.leader.position) > m.squad.MEDIC_FOLLOW)   # Tim 2026-12-27: go when the squad goes
	if m.hurt_t > 0.0:   # hit in the last few seconds (Unit sets 3 s): no healing
		return
	var best = null
	var best_frac := 2.0
	var best_d := 0.0
	for u in G.units:
		if not is_instance_valid(u) or not can_heal(m, u):
			continue
		var d: float = m.position.distance_to(u.position)
		if d > SEEK_RANGE:
			continue
		var f: float = u.hp / u.max_hp
		if f < best_frac:
			best = u
			best_frac = f
			best_d = d
	if best == null:
		return
	if m.edge_dist(best.position) - best.radius <= HEAL_RANGE:
		_heal(m, best, not danger and not leaving)
	elif not danger and not leaving and m.order == "idle" and G.find_enemy(m.team, best.position, PATIENT_DANGER, true) == null:
		m.cmd_move(best.position)   # walk to the patient; a player order always replaces this


## Tim 2026-12-27: the last of a destroyed squad does not stay on the battlefield. He walks to the base and joins a squad there.
static func go_home(m) -> void:
	var hq = G.nearest_building(m.team, "hq", m.position)
	if hq == null or m.position.distance_to(hq.position) < NEAR_HOME:
		return
	m.home_t = G.time
	m.cmd_move(G.cell_center(G.nearest_open(G.cell_of(hq.position + (m.position - hq.position).normalized() * 8.0))))


## Keeps him walking (backing away from an enemy interrupts it) until he is home, in a squad, or the player orders him.
static func _homeward(m, danger: bool) -> bool:
	if m.home_t < 0.0:
		return false
	var hq = G.nearest_building(m.team, "hq", m.position)
	if hq == null or m.squad != null or m.last_order_t > m.home_t or m.position.distance_to(hq.position) < NEAR_HOME:
		m.home_t = -1.0
		return false
	if not danger and m.order == "idle":
		go_home(m)
	return true


## True while an enemy is close. A player's fresh order to a medic on his own is obeyed first.
static func _back_away(m) -> bool:
	var foe = G.find_enemy(m.team, m.position, DANGER, true)
	if foe == null:
		return false
	if m.squad == null and G.time - m.last_order_t < OWN_ORDER:
		return true
	if m.order != "move" or m.goal.distance_to(foe.position) < DANGER:
		var away: Vector3 = m.position - foe.position
		away.y = 0.0
		var spot: Vector3 = m.position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * STEP_BACK
		m.cmd_move(G.cell_center(G.nearest_open(G.cell_of(spot))))
	return true


static func _heal(m, u, may_stop := true) -> void:
	var now: float = G.time
	var healers: Array = u.get_meta("healers", [])
	var live: Array = []
	for h in healers:
		if now - float(h[1]) < 0.6 and int(h[0]) != m.get_instance_id():
			live.append(h)
	if live.size() >= MAX_MEDICS:
		return
	live.append([m.get_instance_id(), now])
	u.set_meta("healers", live)
	var before: float = u.hp
	u.hp = minf(u.max_hp, u.hp + HEAL_RATE * TICK)
	G.Conscience.healed(m.team, u.hp - before)
	if may_stop and m.order == "move":
		m.order = "idle"
	if G.fx != null:
		G.fx.line_flash(m.center(), u.center(), Color(0.3, 1.0, 0.4, 0.8), 0.2)
