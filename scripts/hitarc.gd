# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #121: directional hit arcs. When the player's units or buildings are hit, a red chevron on the ground
## and (off screen) a wedge on the screen border show where the fire came from. PURELY VISUAL: the sim, the AI and the
## replay hash never read G.hitarcs. An unseen shooter's bearing is blurred (same rule as incoming.gd, #119 step 1).

const LIFE := 1.5          # s a ground chevron lives
const EDGE_LIFE := 2.0     # s an off-screen wedge lives
const MERGE_T := 0.5       # s: repeat hits on one victim within this refresh one arc instead of adding one
const BLUR := deg_to_rad(15.0)   # max bearing error for a shooter the victim's team cannot see
const MAX_EDGE := 6        # wedges shown at once
const MARGIN := 28.0       # px the wedge sits inside the screen border
const SIZES := {"small": 0.7, "normal": 1.0, "big": 1.5}


## Called from Entity.take_damage. Records an arc when a player victim is hit by an enemy.
static var player_hits := 0   # Job change #135: counts hits on the player's side (skip-ahead stops on one); display only


static func report(victim, attacker, dmg: float) -> void:
	if victim.team == G.PLAYER and (attacker is Node3D) and is_instance_valid(attacker) and "team" in attacker and attacker.team != victim.team:
		player_hits += 1
	if not G.Features.on("hit_arcs") or victim.team != G.PLAYER:
		return
	if not (attacker is Node3D) or not is_instance_valid(attacker) or not ("team" in attacker) or attacker.team == victim.team:
		return
	var watched: bool = ("is_building" in victim and victim.is_building) or victim.selected or ("squad" in victim and victim.squad != null)
	if not watched:
		return
	var d := Vector2(attacker.position.x - victim.position.x, attacker.position.z - victim.position.z)
	if d.length() < 0.01:
		return
	var ang := d.angle()
	if not G.team_sees(victim.team, attacker.position):
		ang += G.vis_rng.randf_range(-BLUR, BLUR)
	for a in G.hitarcs:
		if a["victim"] == victim and G.time - a["t"] < MERGE_T:
			a["t"] = G.time
			a["ang"] = ang
			a["power"] = a["power"] + dmg
			return
	G.hitarcs.append({"victim": victim, "ang": ang, "t": G.time, "power": dmg, "pos": victim.position})


## Drops faded arcs. Called from G.tick.
static func tick() -> void:
	var i := G.hitarcs.size() - 1
	while i >= 0:
		var a: Dictionary = G.hitarcs[i]
		if G.time - a["t"] > maxf(LIFE, EDGE_LIFE):
			G.hitarcs.remove_at(i)
		i -= 1


## 0..1 brightness of an arc `life` seconds long.
static func fade(a: Dictionary, life: float) -> float:
	return clampf(1.0 - (G.time - a["t"]) / life, 0.0, 1.0)


## Chevron size multiplier: more recent damage = bigger (1 .. 2).
static func power_scale(a: Dictionary) -> float:
	return clampf(1.0 + float(a["power"]) / 60.0, 1.0, 2.0)


## Three ground points (arm, tip, arm) of a V whose tip touches the victim's side facing the shooter.
static func chevron(a: Dictionary, centre: Vector3, radius: float, size: float) -> PackedVector3Array:
	var dir := Vector3(cos(a["ang"]), 0.0, sin(a["ang"]))
	var perp := Vector3(-dir.z, 0.0, dir.x)
	var s: float = 1.6 * size * power_scale(a)
	var tip := centre + dir * (radius + 0.6)
	var back := tip + dir * s
	return PackedVector3Array([back + perp * s * 0.9, tip, back - perp * s * 0.9])


## True when a screen point is outside the viewport (minus a small inset).
static func off_screen(sp: Vector2, vp: Vector2) -> bool:
	return not Rect2(Vector2(MARGIN, MARGIN), vp - Vector2(MARGIN, MARGIN) * 2.0).has_point(sp)


## Where on the screen border a wedge for a victim at screen point `sp` sits; its angle is `(sp - centre).angle()`.
static func edge_point(sp: Vector2, vp: Vector2) -> Vector2:
	var c := vp * 0.5
	var d := sp - c
	if d.length() < 0.001:
		return c
	var half := c - Vector2(MARGIN, MARGIN)
	var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	return c + d * k


static func size_mult() -> float:
	return SIZES.get(str(G.Features.load_state().get("hitarc_size", "normal")), 1.0)


## F4 button: small -> normal -> big -> small. Pure, so the test needs no saved file.
static func next_size_name(cur: String) -> String:
	var names: Array = SIZES.keys()
	return names[(names.find(cur) + 1) % names.size()]


static func size_name() -> String:
	return str(G.Features.load_state().get("hitarc_size", "normal"))


static func cycle_size() -> String:
	var d: Dictionary = G.Features.load_state()
	d["hitarc_size"] = next_size_name(size_name())
	G.Features.save_state(d)
	return d["hitarc_size"]
