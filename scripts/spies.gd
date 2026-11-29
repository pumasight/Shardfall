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
