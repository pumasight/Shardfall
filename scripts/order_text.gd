# Shardfall - GPL-3.0-or-later
## Tim 2026-12-27 "i dont see under the officer what their orders are": what a squad is doing, in plain words. The same
## words stand under the officer's name on the map, in the list at the edge and on the officer's card.
extends RefCounted

const ROLES := {"defense": "guarding the base", "highground": "holding the high ground", "escort": "guarding the harvester",
	"strike": "attacking", "recon": "scouting"}

const JOBS := {"join": "joining your attack", "refill": "going home for supplies"}   # one_commander.gd


static func of(q) -> String:
	if q.healing:
		return "healing at base"
	if q.look.has("man"):
		return "waiting while one man looks ahead"
	if q.gathering:
		return "gathering: %s" % q.objective.get("label", "the squad")
	if q.auto_job in JOBS:
		return JOBS[q.auto_job]
	var post: Dictionary = q.post_now()
	if not post.is_empty():
		return _post(q, post)
	if not q.objective.is_empty():
		return str(q.objective.get("label", "on a job"))
	if q.role != "none":
		return ROLES.get(q.role, q.role_name())
	if not q.sortie.is_empty():
		return "joining up" if q.sortie["stage"] == "rally" else "meeting the wave to the %s" % q.patrol_side
	if q.patrolling:
		return "patrolling the front" if q.patrol_side == "" else "patrolling the %s side" % q.patrol_side
	var lead = q.leader
	if lead == null:
		return ""
	if lead.order == "amove" or lead.order == "attack":
		return "attacking"
	if q.holding:
		return "holding a forward post" if q.auto_job == "forward" else "holding this spot"
	return "moving" if lead.order == "move" else "waiting for orders"


static func _post(q, post: Dictionary) -> String:
	if post.has("b"):
		return "guarding the %s" % str(post["b"].stats.get("name", post["b"].kind))
	if post.has("role"):
		return ROLES[post["role"]]
	if G.level_at(post["pos"]) > 0:
		return "holding the hill"
	return "holding a forward post" if q.auto_job == "forward" else "guarding the base"


## For the card: also who decided it.
static func card(q) -> String:
	var text := of(q)
	if text == "waiting for orders" or text == "":
		return "Orders: none yet"
	return "Orders: %s (%s)" % [text, "your order" if q.auto_job == "" else "own choice"]
