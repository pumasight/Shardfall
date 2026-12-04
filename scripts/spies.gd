# Shardfall - GPL-3.0-or-later
extends RefCounted
## Change #56 spies: rules for the one-use spy. This file only has the arrival check and the snapshot;
## the endgame gate lives in G.can_train and the queue slot in G.spy_used. The AI does not send spies yet.

## How close (m) a spy must get to the enemy Command Center to count as "inside the base".
const ARRIVE_DIST := 8.0


static func arrived(spy, enemy_team: int) -> bool:
	var hq = G.nearest_building(enemy_team, "hq", spy.position)
	return hq != null and spy.position.distance_to(hq.position) <= ARRIVE_DIST


## Every living enemy building as plain data (kind, centre, size), so the ghosts hold no live nodes.
static func snapshot(enemy_team: int) -> Array:
	var out := []
	for b in G.buildings:
		if b.team == enemy_team and b.alive:
			out.append({"kind": b.kind, "pos": b.position, "size": b.size})
	return out


## How close (m) a seen armed enemy may be before the spy sidesteps it (stealthy route, only what we see).
const AVOID_DIST := 18.0
const SIDESTEP := 22.0
## Inside this distance of the HQ the spy stops sidestepping and dashes in.
const DASH_DIST := 35.0


## Job change #113: a new player spy heads for the enemy Command Center by itself (Options switch "auto_spies").
## Uses only what the player's side knows: the HQ if it was ever seen, else it searches stale fog like a scout.
## Called from unit._think; any player order sets scout_wait, so orders always win for a few seconds.
static func think(spy) -> void:
	spy.scout_wait -= 0.25   # only scouts count this down themselves
	if spy.team != G.PLAYER or spy.order != "idle" or spy.scout_wait > 0.0 or not G.Features.on("auto_spies"):
		return
	if not spy.auto_told:
		spy.auto_told = true
		if G.hud != null:
			G.hud.message("Spy on the way", Color(0.6, 0.9, 1.0))
	var foe = G.find_enemy(spy.team, spy.position, AVOID_DIST, true)   # true = only what we can see
	var hq = G.nearest_building(G.ENEMY, "hq", spy.position)
	var goal: Vector3 = spy.position
	if hq != null and hq.seen:
		goal = hq.position
		if foe != null and foe.weapon != "" and spy.position.distance_to(hq.position) > DASH_DIST:
			# Sidestep: perpendicular to the line to the HQ, away from the seen enemy.
			var fwd: Vector3 = (hq.position - spy.position).normalized()
			var side := Vector3(-fwd.z, 0.0, fwd.x)
			if side.dot(spy.position - foe.position) < 0.0:
				side = -side
			goal = spy.position + side * SIDESTEP + fwd * 6.0
	else:
		goal = spy._scout_pick()
	goal.x = clampf(goal.x, 4.0, G.MAP - 4.0)
	goal.z = clampf(goal.z, 4.0, G.MAP - 4.0)
	if goal.distance_to(spy.position) > 1.0:
		spy._begin(goal, false)
