# Shardfall - GPL-3.0-or-later
# Job change #188 (part A): one table for how far a unit may chase from its post, by role.
# Shooting is never refused: artillery/snipers still fire at anything in weapon range. Only the CHASE is leashed.
extends RefCounted

const LEASH_DEFAULT := 12.0   # m (6 cells): infantry
const LEASH := {
	"tank": 8.0,       # m (4 cells): tanks hold the line, they do not hunt
	"buggy": 12.0,
	"mortar": 4.0,     # artillery: shoot from the post, barely chase
	"sniper": 4.0,
	"rocket": 10.0,
}


static func leash_of(u) -> float:
	return LEASH.get(u.kind, LEASH_DEFAULT)


## True when a unit has a player-given post it should keep (a recent player order, see G.POSTED_SECS).
static func is_posted(u) -> bool:
	return G.time - u.last_order_t < G.POSTED_SECS
