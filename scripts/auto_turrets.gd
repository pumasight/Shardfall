# Shardfall - GPL-3.0-or-later
## Tim 2026-12-30: "automated turret and popup placements would be nice". The engineers put up Gun Turrets and Popup
## Turrets by themselves, one at a time, with money and power to spare, where the base is least covered: where it was hit,
## at the front (the way the enemy comes), at the refineries. What the player builds himself counts too.
## Runs in the sim step with no dice, so replays and saves need nothing extra. Same prices and building rules as his.
extends RefCounted

const KINDS := ["turret", "popup"]
const EVERY := 2.0
const RESERVE := 600       # credits left over for the player after paying
const GAP := 45.0          # s between two of them
const MOST := 6            # turrets and popups together; lost ones are replaced
const FRONT := 22.0        # m from the Command Center along the enemy's way
const TOWARD := 8.0        # m in front of a refinery
const COVERS := 16.0       # m: a turret this near guards the spot
const SPREAD := 7.0        # m between two turrets
const OFF_ROAD := 4.0      # m kept free along the enemy's way, which is also our own way out
const SEARCH := 8          # cells round the wanted spot
const HIT_SECS := 120.0    # a building hit this recently comes first
const NO_SPOT_WAIT := 15.0

var _t := 0.0
var _next := 0.0
var _hp := {}              # building -> hp at the last look
var _hit := Vector3.INF
var _hit_t := -INF


func tick(delta: float) -> void:
	_t += delta
	if _t < EVERY:
		return
	_t = 0.0
	if not G.Features.on("auto_turrets") or G.game_over:
		return
	_watch()
	if G.time >= _next:
		_build()


func _watch() -> void:
	for b in G.buildings_of(G.PLAYER):
		if b.alive and b.hp < _hp.get(b, b.hp) and not b.constructing:
			_hit = b.position
			_hit_t = G.time
		_hp[b] = b.hp
	for b in _hp.keys():
		if not is_instance_valid(b) or not b.alive:
			_hp.erase(b)


static func guns() -> Array:
	return G.buildings_of(G.PLAYER).filter(func(b): return b.alive and b.kind in KINDS)


func _build() -> void:
	var have := guns()
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	if hq == null or have.size() >= MOST or have.any(func(b): return b.constructing):
		return
	var kinds := KINDS.duplicate()
	if have.filter(func(b): return b.kind == "popup").size() < have.filter(func(b): return b.kind == "turret").size():
		kinds.reverse()   # keep them about even
	var spare: int = G.power_made(G.PLAYER) - G.power_used(G.PLAYER)
	for kind in kinds:
		var cost: int = G.BUILDINGS[kind]["cost"]
		if not G.can_build(G.PLAYER, kind) or G.money[G.PLAYER] < cost + RESERVE or spare + int(G.BUILDINGS[kind]["power"]) < 0:
			continue
		var road := _road(hq)
		for want in _spots(hq, road, have):
			var c: Vector2i = _cell(kind, want, road, have)
			if c.x < 0:
				continue
			G.money[G.PLAYER] -= cost
			G.world.spawn_building(kind, G.PLAYER, c, false)
			G.hud.message("Engineers: building a %s." % G.BUILDINGS[kind]["name"], Color(0.7, 0.9, 1.0))
			_next = G.time + GAP
			return
		_next = G.time + NO_SPOT_WAIT   # nowhere to put it: do not search every time


## The way from our Command Center to the enemy's, the first part of it.
func _road(hq) -> Array:
	var foe = G.nearest_building(G.ENEMY, "hq", hq.position)
	var to: Vector3 = foe.position if foe != null else Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	return Array(G.find_path(hq.position, to)).filter(func(p): return p.distance_to(hq.position) <= FRONT * 2.0)


## Places worth guarding, the least covered first (in a tie: hit, front, refineries).
func _spots(hq, road: Array, have: Array) -> Array:
	var out: Array = []
	if G.time - _hit_t <= HIT_SECS:
		out.append(_hit)
	var front: Vector3 = hq.position
	for p in road:
		if p.distance_to(hq.position) <= FRONT:
			front = p
	out.append(front)
	for b in G.buildings_of(G.PLAYER):
		if b.alive and b.kind == "refinery":
			out.append(b.position + ((front - hq.position) * Vector3(1, 0, 1)).normalized() * TOWARD)
	var ranked: Array = []
	for i in out.size():
		ranked.append([have.filter(func(g): return g.position.distance_to(out[i]) <= COVERS).size() * 100 + i, out[i]])
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	return ranked.map(func(e): return e[1])


## The free cell nearest to the wanted spot, by the player's own building rules, with a way left open all round.
func _cell(kind: String, want: Vector3, road: Array, have: Array) -> Vector2i:
	var size: Vector2i = G.BUILDINGS[kind]["size"]
	var mid: Vector2i = G.cell_of(want)
	var best := Vector2i(-1, -1)
	var bd := INF
	for dy in range(-SEARCH, SEARCH + 1):
		for dx in range(-SEARCH, SEARCH + 1):
			var c := mid + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d >= bd or not G.area_free(c - Vector2i.ONE, size + Vector2i(2, 2)):
				continue
			var at: Vector3 = G.cell_center(c) + Vector3(size.x - 1, 0.0, size.y - 1) * G.CELL * 0.5
			if have.any(func(g): return g.position.distance_to(at) < SPREAD) or road.any(func(p): return p.distance_to(at) < OFF_ROAD) \
					or not G.world._valid_place(kind, c):
				continue
			bd = d
			best = c
	return best
