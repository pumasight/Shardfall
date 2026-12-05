# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #27 medic: an unarmed infantry support unit. It heals friendly INFANTRY (never vehicles, never itself),
## one target at a time, short range, and walks to the most wounded one nearby when idle. Healing stops while the
## medic itself was hit in the last few seconds, and at most MAX_MEDICS medics can heal one target at once.
## Team-neutral: the same code runs for the player and the AI. Called from Unit._think (every 0.25 s).

const HEAL_RANGE := 4.0     # m between edges
const SEEK_RANGE := 28.0    # m: how far an idle medic looks for a wounded friend
const HEAL_RATE := 5.0      # hp per second per medic
const MAX_MEDICS := 2       # medics that can heal one target at the same time
const TICK := 0.25          # the think tick that calls us
const HEALABLE := ["trooper", "rocket", "sniper", "scout", "spy", "bomber", "medic"]


static func can_heal(m, u) -> bool:
	return u != m and u.alive and u.team == m.team and u.kind in HEALABLE and u.hp < u.max_hp


## One think tick for medic `m`.
static func think(m) -> void:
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
		_heal(m, best)
	elif m.order == "idle":
		m.cmd_move(best.position)   # walk to the patient; a player order always replaces this


static func _heal(m, u) -> void:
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
	if m.order == "move":
		m.order = "idle"
	if G.fx != null:
		G.fx.line_flash(m.center(), u.center(), Color(0.3, 1.0, 0.4, 0.8), 0.2)
