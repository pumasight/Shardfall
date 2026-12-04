# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #119 step 1 SPOT: when a team is hit by a shooter it cannot see (mortar, far sniper), it gets an
## "incoming" marker near the shooter for TTL seconds. The spot is only APPROXIMATE (jittered with the seeded game RNG),
## so a defender knows the direction, not the exact tile. Team-neutral: the marker is stored per victim team.
## Later steps (react, hunters) read G.incoming; nothing here gives orders.

const TTL := 6.0          # s a marker lives; a new hit from the same area refreshes it
const JITTER := 8.0       # m: how far off the true shooter spot the marker may be
const MERGE := 16.0       # m: hits whose shooter is this close to a marker refresh it instead of adding one
const MSG_GAP := 8.0      # s between "incoming fire" messages for the player


## Called from Entity.take_damage. Records a marker when `attacker` is an enemy the victim's team cannot see.
static func report(victim, attacker) -> void:
	if not G.Features.on("ranged_counters"):
		return
	if not (attacker is Node3D) or not is_instance_valid(attacker):
		return
	if not ("team" in attacker) or attacker.team == victim.team or not ("is_building" in attacker) or attacker.is_building:
		return
	if G.team_sees(victim.team, attacker.position):
		return
	var spot := Vector3(attacker.position.x, 0.0, attacker.position.z)
	for m in G.incoming:
		if m["team"] == victim.team and Vector2(m["src"].x - spot.x, m["src"].z - spot.z).length() < MERGE:
			m["t"] = G.time
			m["src"] = spot
			return
	var a: float = G.grng.randf() * TAU
	var r: float = G.grng.randf() * JITTER
	var pos := spot + Vector3(cos(a) * r, 0.0, sin(a) * r)
	G.incoming.append({"team": victim.team, "pos": pos, "src": spot, "t": G.time, "kind": attacker.kind})
	if victim.team == G.PLAYER and G.hud != null and G.time - G.incoming_msg_t >= MSG_GAP:
		G.incoming_msg_t = G.time
		G.hud.message("Incoming fire from an unseen shooter!", Color(1.0, 0.55, 0.3))


## Drops expired markers and markers whose shooter is now in sight. Called from G.tick.
static func tick() -> void:
	var i := G.incoming.size() - 1
	while i >= 0:
		var m: Dictionary = G.incoming[i]
		if G.time - m["t"] > TTL or G.team_sees(m["team"], m["src"]):
			G.incoming.remove_at(i)
		i -= 1


## Markers visible to `team` (for the minimap / overlay).
static func for_team(team: int) -> Array:
	var out: Array = []
	for m in G.incoming:
		if m["team"] == team:
			out.append(m)
	return out
