# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #112 step 1 SPOTS: ranks up to 3 places to put a defense, from what the team KNOWS only
## (enemies it sees right now, its own "incoming fire" markers, its own buildings and the crystal fields; with
## nothing known it assumes the enemy comes from the map centre). Pure scoring: it never places or spends.
## Team-neutral. All tunables are in this one const block.

const MAX_SPOTS := 3
const SEP := 12.0            # m: two suggestions are at least this far apart
const RING := 7              # cells around own buildings that are sampled (the build-range rule is checked by `valid`)
const STEP := 2              # sample every STEP cells
const W_HQ := 1.5            # how much each kind of asset matters
const W_FACTORY := 1.0
const W_CRYSTAL := 1.2
const W_OTHER := 0.6
const W_THREAT_NEAR := 1.0   # bonus for a spot that already reaches a known enemy
const STACK_PENALTY := 0.7   # per own defense of the same role already covering the asset
const COVER_BONUS := 1.0     # first defense covering an uncovered asset
const HILL_BONUS := 0.5      # standing on higher ground
const FRONT_FRAC := 0.55     # ideal spot = this fraction of the range out from the asset toward the threat
const DEFENSE_KINDS := ["turret", "bunker", "popup"]


## Points the team believes the enemy will come from (visible enemies, incoming markers, else the map centre).
static func threats(team: int) -> Array:
	var out: Array = []
	for u in G.units:
		if u.team != team and u.alive and G.team_sees(team, u.position):
			out.append(u.position)
	for m in G.incoming:
		if m["team"] == team and G.time - m["t"] < 30.0:
			out.append(m["src"])
	if out.is_empty():
		out.append(Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5))
	return out


## Assets worth covering: [ {pos, w, name} ].
static func assets(team: int) -> Array:
	var out: Array = []
	for b in G.buildings:
		if b.team != team or b.kind in DEFENSE_KINDS:
			continue
		var w := W_OTHER
		var nm := "the " + String(b.kind)
		if b.kind == "hq":
			w = W_HQ
			nm = "the base"
		elif b.kind == "factory":
			w = W_FACTORY
			nm = "the factory"
		out.append({"pos": b.position, "w": w, "name": nm})
	for c in G.get_tree().get_nodes_in_group("crystals"):
		if "amount" in c and c.amount <= 0:
			continue
		# only fields the team cares about: near one of its own buildings (harvester routes)
		var near := false
		for b in G.buildings:
			if b.team == team and b.position.distance_to(c.position) < 60.0:
				near = true
				break
		if near:
			out.append({"pos": c.position, "w": W_CRYSTAL, "name": "the crystal field"})
	return out


static func _compass(from: Vector3, to: Vector3) -> String:
	var d := to - from
	if absf(d.x) > absf(d.z) * 1.6:
		return "east" if d.x > 0 else "west"
	if absf(d.z) > absf(d.x) * 1.6:
		return "south" if d.z > 0 else "north"
	return ("south" if d.z > 0 else "north") + ("-east" if d.x > 0 else "-west")


static func _high(p: Vector3) -> float:
	return load("res://scripts/hills.gd").height_at(G.hills, p)


## Returns up to MAX_SPOTS dictionaries {c0: Vector2i, pos: Vector3, score: float, reason: String}, best first.
## `valid` is Callable(c0: Vector2i) -> bool (placement + build range rules, supplied by the caller).
static func suggest(kind: String, team: int, valid: Callable) -> Array:
	var st: Dictionary = G.BUILDINGS[kind]
	var rng: float = float(st.get("range", 18.0))
	var size: Vector2i = st["size"]
	var thr := threats(team)
	var ast := assets(team)
	var mine: Array = []   # own defenses of the same role
	for b in G.buildings:
		if b.team == team and b.kind in DEFENSE_KINDS:
			mine.append(b)
	# candidate cells
	var seen := {}
	var cands: Array = []
	for b in G.buildings:
		if b.team != team:
			continue
		for dx in range(-RING, b.size.x + RING + 1, STEP):
			for dy in range(-RING, b.size.y + RING + 1, STEP):
				var c0: Vector2i = b.cell0 + Vector2i(dx, dy)
				if seen.has(c0):
					continue
				seen[c0] = true
				if valid.call(c0):
					cands.append(c0)
	var scored: Array = []
	for c0 in cands:
		var p: Vector3 = G.cell_center(c0) + Vector3(size.x - 1, 0.0, size.y - 1) * G.CELL * 0.5
		var score := 0.0
		var best_gain := 0.0
		var reason := "near your base"
		for a in ast:
			var ap: Vector3 = a["pos"]
			var tp: Vector3 = thr[0]
			for t in thr:
				if t.distance_to(ap) < tp.distance_to(ap):
					tp = t
			var dir: Vector3 = (tp - ap)
			dir.y = 0.0
			dir = dir.normalized()
			var ideal: Vector3 = ap + dir * rng * FRONT_FRAC
			var fit: float = clampf(1.0 - p.distance_to(ideal) / (rng * 1.2), 0.0, 1.0)
			var covered := 0
			for d in mine:
				if d.position.distance_to(ap) < rng * 0.9:
					covered += 1
			var gain: float = float(a["w"]) * fit * (COVER_BONUS if covered == 0 else 1.0 - minf(0.9, STACK_PENALTY * covered))
			score += gain
			if gain > best_gain:
				best_gain = gain
				reason = ("covers %s route" % _compass(ap, tp)) if a["name"] == "the crystal field" \
						else ("%s facing %s" % [a["name"], _compass(ap, tp)])
				if covered == 0:
					reason = "gap in defence: " + reason
		for t in thr:
			if p.distance_to(t) <= rng:
				score += W_THREAT_NEAR
				break
		if _high(p) > 0.5:
			score += HILL_BONUS
			reason = "hill, " + reason
		scored.append({"c0": c0, "pos": p, "score": score, "reason": reason})
	scored.sort_custom(func(a, b): return a["score"] > b["score"])
	var out: Array = []
	for s in scored:
		var far := true
		for o in out:
			if o["pos"].distance_to(s["pos"]) < SEP:
				far = false
				break
		if far:
			out.append(s)
			if out.size() >= MAX_SPOTS:
				break
	return out


# --- Job change #112 step 3: where to station heavy units (tanks, mortars) -----------------------------------
const UNIT_RING := 14          # cells around own buildings that are sampled
const UNIT_STEP := 3
const TANK_FRONT := 20.0       # m in front of an asset, toward the threat
const MORTAR_BACK := 4.0       # m: mortars sit near the asset, not out front
const MORTAR_FAR := 0.85       # target must be inside this fraction of the mortar range
const MORTAR_NEAR := 1.5       # ...and farther than minrange times this (blind zone respected)
const SCREEN_BONUS := 0.7      # a friendly building or non-mortar unit stands between the spot and the threat
const SCREEN_DIST := 25.0
const IN_REACH_BONUS := 0.9    # the spot reaches the threat with its weapon
const HEAVY_KINDS := ["tank", "mortar"]


## "mortar" if most of the selected heavy units are mortars, "tank" if tanks, "" if none are heavy.
static func role_of(units: Array) -> String:
	var m := 0
	var t := 0
	for u in units:
		if u.kind == "mortar":
			m += 1
		elif u.kind == "tank":
			t += 1
	if m + t == 0:
		return ""
	return "mortar" if m >= t else "tank"


## Up to MAX_SPOTS {pos, score, reason} for a heavy unit role. Pure scoring, never moves anything.
static func suggest_units(role: String, team: int) -> Array:
	var st: Dictionary = G.UNITS[role]
	var rng: float = float(st.get("range", 15.0))
	var minr: float = float(st.get("minrange", 0.0))
	var thr := threats(team)
	var ast := assets(team)
	var guards: Array = []   # things that can screen a mortar
	for b in G.buildings:
		if b.team == team:
			guards.append(b.position)
	for u in G.units:
		if u.team == team and u.alive and u.kind != "mortar" and u.kind in HEAVY_KINDS + ["trooper", "rocket", "buggy"]:
			guards.append(u.position)
	var seen := {}
	var scored: Array = []
	for b in G.buildings:
		if b.team != team:
			continue
		for dx in range(-UNIT_RING, b.size.x + UNIT_RING + 1, UNIT_STEP):
			for dy in range(-UNIT_RING, b.size.y + UNIT_RING + 1, UNIT_STEP):
				var c: Vector2i = b.cell0 + Vector2i(dx, dy)
				if seen.has(c) or not G.is_open(c):
					continue
				seen[c] = true
				var p: Vector3 = G.cell_center(c)
				var nt: Vector3 = thr[0]
				for t in thr:
					if t.distance_to(p) < nt.distance_to(p):
						nt = t
				var dt := nt.distance_to(p)
				var score := 0.0
				var best_gain := 0.0
				var reason := "near your base"
				for a in ast:
					var ap: Vector3 = a["pos"]
					var tp: Vector3 = thr[0]
					for t in thr:
						if t.distance_to(ap) < tp.distance_to(ap):
							tp = t
					var dir: Vector3 = tp - ap
					dir.y = 0.0
					dir = dir.normalized()
					var ideal: Vector3 = ap + dir * (TANK_FRONT if role == "tank" else MORTAR_BACK)
					var gain: float = float(a["w"]) * clampf(1.0 - p.distance_to(ideal) / (rng * 1.2 + 10.0), 0.0, 1.0)
					score += gain
					if gain > best_gain:
						best_gain = gain
						var nm: String = a["name"]
						reason = ("holds the %s side of %s" % [_compass(ap, tp), nm]) if role == "tank" \
								else ("behind %s, covering the %s" % [nm, _compass(ap, tp)])
				if role == "mortar":
					if dt >= minr * MORTAR_NEAR and dt <= rng * MORTAR_FAR:
						score += IN_REACH_BONUS
					else:
						score -= 0.8
					var screened := false
					for g in guards:
						if g.distance_to(p) < SCREEN_DIST and g.distance_to(nt) < dt - 3.0:
							screened = true
							break
					if screened:
						score += SCREEN_BONUS
						reason += ", screened"
				else:
					if dt <= rng * 1.3 and dt >= rng * 0.4:
						score += IN_REACH_BONUS
				if _high(p) > 0.5:
					score += HILL_BONUS
					reason = "hill, " + reason
				scored.append({"pos": p, "score": score, "reason": reason})
	scored.sort_custom(func(a, b): return a["score"] > b["score"])
	var out: Array = []
	for s in scored:
		var far := true
		for o in out:
			if o["pos"].distance_to(s["pos"]) < SEP:
				far = false
				break
		if far:
			out.append(s)
			if out.size() >= MAX_SPOTS:
				break
	return out
