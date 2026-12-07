# Shardfall - GPL-3.0-or-later
## Job change #179: camera helpers for fights (display only, no sim state): remember where the camera was before a jump
## so one key goes back, double-tap a group number to centre on it, and cycle through the squads.
extends RefCounted

const DOUBLE_TAP_MS := 450

static var back_pos = null     # Vector3 the camera had before the last jump (null = none yet)
static var _tap_n := 0
static var _tap_ms := -100000
static var _squad_i := -1


## Call before moving the camera by a jump (alert click, Tab, base, idle, group, squad).
static func remember(from: Vector3) -> void:
	back_pos = from


## Jump back; swaps, so pressing again returns to where you were. Returns false if there is nowhere to go.
static func go_back(cam) -> bool:
	if back_pos == null:
		return false
	var here: Vector3 = cam.position
	cam.position = back_pos
	back_pos = here
	return true


## True when `n` was tapped twice within DOUBLE_TAP_MS (the second tap of a pair).
static func tap(n: int, now_ms: int) -> bool:
	var dbl := n == _tap_n and now_ms - _tap_ms <= DOUBLE_TAP_MS
	_tap_n = n
	_tap_ms = -100000 if dbl else now_ms   # a third tap starts a new pair
	return dbl


static func centre_of(units: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for u in units:
		if is_instance_valid(u) and u.alive:
			c += u.position
			n += 1
	return c / n if n > 0 else Vector3.INF


## The next squad (dir +1) or previous (-1) that has living members; null when there are none.
static func cycle_squad(squads: Array, dir: int):
	var live := squads.filter(func(q): return q.living().size() > 0)
	if live.is_empty():
		return null
	_squad_i = posmod(_squad_i + dir, live.size())
	return live[_squad_i]


static func reset() -> void:
	back_pos = null
	_tap_n = 0
	_tap_ms = -100000
	_squad_i = -1
