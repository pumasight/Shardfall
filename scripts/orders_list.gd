# Shardfall - GPL-3.0-or-later
## Job change #187: the ORDERS LIST. A unit works down a priority list of posts: A, then B, then C.
## Each entry is a dict: {"k": kind, "p": Vector3, "p2": Vector3 (patrol), "s": seconds, "end": "", "hp": 0..1,
## "r": radius, "t": guard target}. The list lives on the unit (`plan`, `plan_i`, `plan_phase`, `plan_t`), is saved
## with the unit and is only changed through G.issue(team, {"type": "orders", ...}), so the AI and the replay use
## the same path. The unit's own idle rules (#185 leash, walk back to the post) keep it on a hold/defend post.
##
## Kinds (see KINDS): move, amove, hold, high, defend, guard, patrol, wait, retreat.
## Pass-through kinds end when the unit arrives; the others stay until their end condition:
##   end "timer" (secs `s`), "clear" (no enemy within the leash for CLEAR_SECS), "hp" (hurt below `hp`),
##   or "" = never (the post is held until the list is cleared or the player gives a direct order).
## A direct player order drops the list (G.issue); staff / squad orders skip units that have a list.
extends RefCounted

const KINDS := ["move", "amove", "hold", "high", "defend", "guard", "patrol", "wait", "retreat"]
const LABELS := {"move": "Move", "amove": "Attack-move", "hold": "Hold", "high": "High ground", "defend": "Defend",
	"guard": "Guard", "patrol": "Patrol", "wait": "Wait", "retreat": "Retreat"}
const PASS_THROUGH := ["move", "amove", "high", "retreat"]   # end on arrival
const ARRIVE := 5.0            # m: close enough to count as arrived (crowds stop a little short)
const HIGH_SEARCH := 8.0       # m: how far from the clicked point "high ground" looks for the best cell
const LEASH := 12.0            # m: Defend radius (same as the #185 post leash)
const CLEAR_SECS := 6.0        # enemy-free seconds that count as "cleared"
const MAX_ENTRIES := 8
const MAX_TRIES := 3           # re-orders of a leg that ended idle short of the post


## Builds one entry. Unknown fields stay at their defaults.
static func entry(kind: String, p: Vector3, opts := {}) -> Dictionary:
	var e := {"k": kind, "p": p, "p2": opts.get("p2", p), "s": float(opts.get("s", 0.0)), "end": str(opts.get("end", "")),
		"hp": float(opts.get("hp", 0.0)), "r": float(opts.get("r", LEASH)), "t": opts.get("t", null)}
	if e["end"] == "" and e["s"] > 0.0:
		e["end"] = "timer"
	return e


## Applies a command from G.issue. mode: "set" (replace), "append" (end of list), "insert" (top = priority override), "clear".
static func apply(u, mode: String, entries: Array) -> void:
	match mode:
		"clear":
			u.plan = []
			u.plan_phase = ""
			return
		"set":
			u.plan = []
		"insert":
			u.plan_i = 0
			u.plan_phase = ""
	var was_done: bool = u.plan_i >= u.plan.size()
	for e in entries:
		if u.plan.size() >= MAX_ENTRIES:
			break
		if mode == "insert":
			u.plan.insert(mini(entries.find(e), u.plan.size()), e.duplicate())
		else:
			u.plan.append(e.duplicate())
	if mode == "set":
		u.plan_i = 0
		u.plan_phase = ""
	elif mode == "append" and was_done:
		u.plan_i = u.plan.size() - entries.size()
		u.plan_phase = ""


## Editing from the ORDERS card (through G.issue, modes "remove" and "reorder"). Keeps plan_i on the same post.
static func edit(u, mode: String, i: int, to := 0) -> void:
	var n: int = u.plan.size()
	if i < 0 or i >= n:
		return
	if mode == "remove":
		if i == u.plan_i:
			_release(u, u.plan[i])
			u.plan_phase = ""
			u.plan_tries = 0
		u.plan.remove_at(i)
		if i < u.plan_i:
			u.plan_i -= 1
	elif mode == "reorder":
		to = clampi(to, 0, n - 1)
		if to == i:
			return
		var e: Dictionary = u.plan[i]
		u.plan.remove_at(i)
		u.plan.insert(to, e)
		if i == u.plan_i:
			u.plan_i = to
		elif i < u.plan_i and to >= u.plan_i:
			u.plan_i -= 1
		elif i > u.plan_i and to <= u.plan_i:
			u.plan_i += 1


## Drops the standing effect of a post (hold flag, patrol, guard) when it is left or deleted.
static func _release(u, e: Dictionary) -> void:
	if e["k"] == "hold":
		u.hold_ground = false
	if e["k"] == "patrol":
		u.patrol.clear()
	if e["k"] == "guard":
		u.guard_of = null


static func label(i: int) -> String:
	return char(65 + i)   # A, B, C ...


## Where entry e sends the unit. High ground picks the best open cell near the point.
static func dest(u, e: Dictionary) -> Vector3:
	if e["k"] == "retreat":
		var hq = G.nearest_building(u.team, "hq", u.position)
		return hq.position if hq != null else e["p"]
	if e["k"] == "guard":
		var t = e["t"]
		return t.position if is_instance_valid(t) else e["p"]
	if e["k"] != "high":
		return e["p"]
	var best: Vector3 = e["p"]
	var best_lv: int = G.level_at(best)
	var c0: Vector2i = G.cell_of(e["p"])
	var n := int(HIGH_SEARCH / 2.0)
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			var c := c0 + Vector2i(dx, dy)
			if not G.is_open(c):
				continue
			var q: Vector3 = G.cell_center(c)
			var lv: int = G.level_at(q)
			if lv > best_lv or (lv == best_lv and q.distance_to(e["p"]) < best.distance_to(e["p"]) - 0.01 and lv > G.level_at(e["p"])):
				if G.has_route(u.position, q):
					best = q
					best_lv = lv
	return best


static func _say(u, text: String) -> void:
	if u.team == G.PLAYER and G.hud != null:
		G.hud.alert(text, Color(0.75, 0.9, 1.0), u.position, "report")


## Moves on to the next entry (or leaves the unit holding the last post).
static func _advance(u) -> void:
	u.plan_i += 1
	u.plan_phase = ""
	u.plan_tries = 0


## Called from the unit's think (every 0.25 s). Does nothing without a list.
static func tick(u) -> void:
	if u.plan.is_empty() or u.plan_i >= u.plan.size() or u.deployed or u.retreating:
		return
	var e: Dictionary = u.plan[u.plan_i]
	# hurt-below end condition works in every phase
	if e["end"] == "hp" and u.hp < u.max_hp * e["hp"]:
		_advance(u)
		return
	if u.plan_phase == "":
		_start(u, e)
	elif u.plan_phase == "go":
		_going(u, e)
	else:
		_there(u, e)


static func _start(u, e: Dictionary) -> void:
	var d := dest(u, e)
	if e["k"] != "wait" and e["k"] != "guard" and (not G.is_open(G.cell_of(d)) or not G.has_route(u.position, d)):
		_say(u, "Orders: post %s is blocked, skipped." % label(u.plan_i))
		_advance(u)
		return
	u.plan_t = G.time
	u.plan_tries = 0
	match e["k"]:
		"wait":
			u.plan_phase = "there"
		"guard":
			u.cmd_guard(e["t"])
			if u.guard_of == null:
				_say(u, "Orders: post %s has nothing to guard, skipped." % label(u.plan_i))
				_advance(u)
				return
			u.plan_phase = "there"
		"patrol":
			u.plan_phase = "there"
			u.cmd_patrol([e["p"], e["p2"]], true)
		_:
			u.plan_phase = "go"
			if e["k"] == "amove":
				u.cmd_amove(d)
			else:
				u.cmd_move(d)


static func _going(u, e: Dictionary) -> void:
	if u.order != "idle" or u.target != null or not u.waypoints.is_empty():
		return
	var d := dest(u, e)
	if u.position.distance_to(d) <= ARRIVE:
		u.plan_phase = "there"
		u.plan_t = G.time
		u.guard = u.position   # the post the idle rules walk back to
		if e["k"] == "hold":
			u.hold_ground = true
		if e["k"] in PASS_THROUGH:
			_advance(u)
		return
	u.plan_tries += 1
	if u.plan_tries > MAX_TRIES:
		_say(u, "Orders: could not reach post %s, skipped." % label(u.plan_i))
		_advance(u)
		return
	u.cmd_amove(d) if e["k"] == "amove" else u.cmd_move(d)


static func _there(u, e: Dictionary) -> void:
	var elapsed: float = G.time - u.plan_t
	match e["end"]:
		"timer":
			if elapsed >= e["s"]:
				_leave(u, e)
		"clear":
			if G.find_enemy(u.team, u.position, e["r"], false) != null:
				u.plan_t = G.time   # enemies still around: the clock restarts
			elif elapsed >= CLEAR_SECS:
				_leave(u, e)
	if e["k"] == "guard" and u.plan_i < u.plan.size() and u.guard_of == null:
		_leave(u, e)   # the guarded thing is gone


static func _leave(u, e: Dictionary) -> void:
	_release(u, e)
	_advance(u)


## Entry text for the card, e.g. "A  High ground".
static func describe(u) -> Array:
	var out: Array = []
	for i in range(u.plan.size()):
		out.append(line(u, i))
	return out


## One entry as text: "> A  Defend (timer 20 s)".
static func line(u, i: int) -> String:
	var e: Dictionary = u.plan[i]
	var mark := ">" if i == u.plan_i else (" " if i > u.plan_i else "x")
	return "%s %s  %s%s" % [mark, label(i), LABELS.get(e["k"], e["k"]), end_text(e)]


static func end_text(e: Dictionary) -> String:
	match e["end"]:
		"timer":
			return " (%d s)" % int(e["s"])
		"clear":
			return " (until clear)"
		"hp":
			return " (until hp %d%%)" % int(e["hp"] * 100.0)
	return ""
