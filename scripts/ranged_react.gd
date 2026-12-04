# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #119 step 2 REACT: an idle or attack-moving armed unit that keeps being shot by something it cannot
## answer (shooter out of its reach) does not stand and take it:
##  - shooter KNOWN (the team sees it) and reachable: charge it (short-range units close the gap),
##  - shooter UNSEEN (mortar, far sniper): step out of the line of fire (behind own building if one is near, else away).
## Team-neutral rules; the AI is only slower (REACT_DELAY by difficulty, never 0) and acts only on what its team sees
## or on its own incoming markers. Player orders always win (only idle/amove units react; cmd_* clear the state).
## Every number is in this one const block so Tim can tune it.

const PLAYER_DELAY := 0.75          # s a human-side unit takes to notice it is outranged
const AI_DELAY := [6.0, 4.0, 3.0]   # s, enemy side: Easy / Normal / Hard (never below the floor)
const AI_DELAY_FLOOR := 3.0
const CHARGE_MAX := 60.0            # m: do not chase a shooter farther than this
const HIDE_RADIUS := 16.0           # m: look for an own building to hide behind within this
const FLEE_STEP := 20.0             # m: how far away from an unseen shooter a unit steps
const COOLDOWN := 6.0               # s between reactions of one unit (no jitter)
const OFF_KINDS := ["harvester", "scout", "airscout", "spy", "bomber", "lure", "sensor", "mortar"]


static func delay_for(team: int) -> float:
	if team == G.PLAYER:
		return PLAYER_DELAY
	return maxf(AI_DELAY_FLOOR, AI_DELAY[clampi(G.Features.difficulty(), 0, 2)])


## Called from Unit._think (every 0.25 s).
static func think(u) -> void:
	if u.hurt_t <= 0.0 or not G.Features.on("ranged_counters"):
		u.outranged_t = 0.0
		return
	u.rr_cool -= 0.25
	if u.rr_cool > 0.0 or G.Truce.active or u.weapon == "" or u.kind in OFF_KINDS:
		return
	if u.hold_ground or u.retreating or u.garrison or u.deployed or u.surrendered:
		return
	if not (u.order == "idle" or u.order == "amove") or u.hp < u.max_hp * u.RETREAT_HP:
		return   # hurt units follow the retreat/cover rules; ordered units obey
	var th = u.threat
	if th == null or not is_instance_valid(th) or not th.alive or th.team == u.team \
			or ("is_building" in th and th.is_building):
		return
	if u.in_reach(th) or (u.min_reach > 0.0):
		u.outranged_t = 0.0
		return
	u.outranged_t += 0.25
	if u.outranged_t < delay_for(u.team):
		return
	u.outranged_t = 0.0
	u.rr_cool = COOLDOWN
	if G.team_sees(u.team, th.position):
		var d: float = u.position.distance_to(th.position)
		if d <= CHARGE_MAX and u.speed > 0.0:
			u.rr_mode = "charge"
			u.cover_resume = null
			u.target = th
			u.cmd_attack(th)
			u.ranged_reacts += 1
			return
	# Unseen (or too far): leave the line of fire.
	var src: Vector3 = th.position
	for m in G.Incoming.for_team(u.team):
		if m["src"].distance_to(th.position) < G.Incoming.MERGE:
			src = m["pos"]
	var spot := _hide_spot(u, src)
	u.rr_mode = "hide"
	u.target = null
	u._begin(spot, false)
	u.ranged_reacts += 1


## A spot behind an own building (building between the unit and the source), else straight away from the source.
static func _hide_spot(u, src: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 1e9
	for b in G.buildings:
		if not is_instance_valid(b) or not b.alive or b.team != u.team:
			continue
		if b.position.distance_to(u.position) > HIDE_RADIUS:
			continue
		var away: Vector3 = b.position - src
		away.y = 0.0
		if away.length() < 0.1:
			continue
		var p: Vector3 = b.position + away.normalized() * (b.radius + 3.0)
		var d: float = p.distance_to(u.position)
		if d < best_d:
			best_d = d
			best = p
	if best_d < 1e8:
		return best
	var dir: Vector3 = u.position - src
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3.RIGHT
	return u.position + dir.normalized() * FLEE_STEP
