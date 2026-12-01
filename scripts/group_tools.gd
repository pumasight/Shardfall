extends RefCounted
## Control groups (Job change #72): pure helpers for the group dictionary `main.groups` (number -> Array of units).
## Kept static and small so the rules can be tested without the UI.
## Rules: a unit is in at most one group; dead units are dropped; the task label comes from the group's first unit.

const ORDER_TEXT := {
	"idle": "idle",
	"move": "moving",
	"amove": "attack-moving",
	"attack": "attacking",
	"harvest": "harvesting",
	"react": "fighting",
}


## Dead or freed units leave their group. Empty groups are removed.
static func prune(groups: Dictionary) -> void:
	for n in groups.keys():
		var alive: Array = []
		for u in groups[n]:
			if is_instance_valid(u) and u.alive:
				alive.append(u)
		if alive.is_empty():
			groups.erase(n)
		else:
			groups[n] = alive


## Put `units` into group `n`. Replace the group (Ctrl) or add to it (Shift). Units leave any other group first.
## Returns the message for the player.
static func assign(groups: Dictionary, n: int, units: Array, add: bool) -> String:
	prune(groups)
	var mine: Array = groups[n].duplicate() if (add and groups.has(n)) else []
	var added := 0
	for u in units:
		if not is_instance_valid(u) or not u.alive:
			continue
		for other in groups.keys():
			if other != n and groups[other].has(u):
				groups[other].erase(u)   # one group per unit: the new group takes it
		if not mine.has(u):
			mine.append(u)
			added += 1
	groups[n] = mine
	prune(groups)
	if not groups.has(n):
		return "Group %d empty" % n
	if add:
		return "Added %d units to Group %d" % [added, n]
	return "Group %d set (%d units)" % [n, mine.size()]


## Short task text from the group's first (leader) unit: "moving", "attacking", "idle", ...
static func label(units: Array) -> String:
	if units.is_empty():
		return ""
	var u = units[0]
	var text := "retreating" if u.retreating else String(ORDER_TEXT.get(u.order, u.order))
	if not u.retreating and not u.waypoints.is_empty():
		text += " (%d left)" % u.waypoints.size()
	var mixed := false
	for o in units:
		if o.order != u.order:
			mixed = true
	return "mixed orders" if mixed else text
