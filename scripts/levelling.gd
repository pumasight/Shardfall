# Shardfall - GPL-3.0-or-later
extends RefCounted
## Change #23: siege units can level a plateau's cliff ring and open a new way in.
## Only heavy fire counts: units flagged "siege" in G.UNITS (tank, mortar) add their damage per second;
## below THRESHOLD_DPS nothing happens, so a few troopers do nothing. Progress is the plan's `integrity`
## (100 intact -> 0 = breach). With nobody firing it regrows. All numbers below are tunable.
## Same rules for every team; the AI is only another source of the "level" order.

const Hills = preload("res://scripts/hills.gd")
const Wreck = preload("res://scripts/wreck.gd")
const THRESHOLD_DPS := 60.0   # combined siege damage per second needed to make progress at all
const REF_DPS := 80.0         # at this DPS a ridge takes LEVEL_SECONDS
const LEVEL_SECONDS := 90.0
const MAX_SPEED := 1.5        # more guns help, but never more than this multiple (so >= 60 s)
const REGEN_DELAY := 6.0      # seconds without siege fire before the ridge starts to regrow
const REGEN_RATE := 0.8       # integrity per second while regrowing (about 125 s to full)
const BREACH_REACH := 1.6     # cells around the chosen ring cell that open up
const RIDGE_RUBBLE := 300.0   # scrap value left where the cliff fell (harvesters salvage it, #28)
const ALERT_EVERY := 30.0     # seconds between "enemy is leveling" reminders
const STAGES := ["intact", "cracked", "rubble", "open"]   # integrity > 66, > 33, > 0, 0


## Game switch plus the plan's own flag (levels can pin a ridge as indestructible).
static func allowed(p: Dictionary) -> bool:
	return G.Features.on("levelling") and p.get("levelable", true)


static func stage(p: Dictionary) -> int:
	var i: float = p.get("integrity", 100.0)
	if i <= 0.0:
		return 3
	return 0 if i > 66.0 else (1 if i > 33.0 else 2)


## Level data hook: make every ridge (or none) levelable, e.g. tutorials pin them shut.
static func pin_all(levelable: bool) -> void:
	for p in G.hills:
		p["levelable"] = levelable


## Which team a plateau belongs to: the one with the nearest building. -1 if nobody has any.
static func owner_of(p: Dictionary) -> int:
	var c := G.cell_center(p["hill"])
	var best := -1
	var bd := INF
	for b in G.buildings:
		var d: float = b.position.distance_to(c)
		if d < bd:
			bd = d
			best = b.team
	return best


## Where a unit should stand to shell this plateau, on the side it comes from.
static func stand_point(u, p: Dictionary) -> Vector3:
	var centre := G.cell_center(p["hill"])
	var away: Vector3 = u.position - centre
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.RIGHT
	var reach := clampf(float(G.UNITS[u.kind].get("range", 10.0)) * 0.7, 4.0, 16.0)
	return centre + away.normalized() * (G.CELL * (float(Hills.RING)) + reach)


## The "level" order for one unit (called from G.issue). Non-siege units are ignored.
static func order(u, p: Dictionary) -> void:
	if not G.UNITS[u.kind].get("siege", false) or not allowed(p):
		return
	u.cmd_move(stand_point(u, p))
	u.level_job = p


## True when this unit is in position and free to shell the ridge right now.
static func _firing(u, p: Dictionary) -> bool:
	if not u.alive or u.level_job != p or u.target != null or u.order != "idle" or not G.UNITS[u.kind].get("siege", false):
		return false
	var d: float = u.position.distance_to(G.cell_center(p["hill"])) - G.CELL * float(Hills.RING)
	return d <= float(G.UNITS[u.kind].get("range", 10.0)) and d >= float(G.UNITS[u.kind].get("minrange", 0.0))


static func tick(delta: float) -> void:
	for p in G.hills:
		if not allowed(p) or stage(p) == 3:
			continue
		var dps := 0.0
		var mean := Vector3.ZERO
		var n := 0
		var team := -1
		for u in G.units:
			if u.level_job == p and _firing(u, p):
				var s: Dictionary = G.UNITS[u.kind]
				dps += float(s["dmg"]) / float(s["rof"])
				mean += u.position
				n += 1
				team = u.team
		if dps >= THRESHOLD_DPS and n > 0:
			_progress(p, delta, dps, mean / n, team)
		else:
			p["quiet"] = float(p.get("quiet", 0.0)) + delta
			if p.get("integrity", 100.0) < 100.0 and p["quiet"] >= REGEN_DELAY:
				p["integrity"] = minf(100.0, p["integrity"] + REGEN_RATE * delta)
				_sync_label(p)


static func _progress(p: Dictionary, delta: float, dps: float, mean: Vector3, team: int) -> void:
	var before := stage(p)
	p["quiet"] = 0.0
	p["att"] = mean
	var speed := minf(dps / REF_DPS, MAX_SPEED)
	p["integrity"] = maxf(0.0, float(p.get("integrity", 100.0)) - speed * 100.0 / LEVEL_SECONDS * delta)
	_dust(p, delta)
	var after := stage(p)
	if G.time - float(p.get("alert_t", -999.0)) >= ALERT_EVERY:
		p["alert_t"] = G.time
		_alert(p, team)
	if after != before:
		_scar(p)
	if after == 3:
		_breach(p)
	_sync_label(p)


static func _ring_point(p: Dictionary, toward: Vector3) -> Vector3:
	var centre := G.cell_center(p["hill"])
	var d := toward - centre
	d.y = 0.0
	return centre + d.normalized() * G.CELL * (float(Hills.RADIUS) + 0.5)


static func _dust(p: Dictionary, delta: float) -> void:
	p["dust_t"] = float(p.get("dust_t", 0.0)) - delta
	if p["dust_t"] > 0.0 or G.fx == null:
		return
	p["dust_t"] = 1.2
	var at: Vector3 = _ring_point(p, p.get("att", G.cell_center(p["hill"])))
	at += Vector3(G.vis_rng.randf_range(-2.5, 2.5), 0.5, G.vis_rng.randf_range(-2.5, 2.5))
	G.fx.explosion(at, 0.9 + 0.8 * (1.0 - float(p["integrity"]) / 100.0), false)


## Crack and rubble marks on the ring side being hit, when the stage changes.
static func _scar(p: Dictionary) -> void:
	if G.fx == null:
		return
	var at: Vector3 = _ring_point(p, p.get("att", G.cell_center(p["hill"])))
	for i in 3:
		G.fx.scorch(at + Vector3(G.vis_rng.randf_range(-3.0, 3.0), 0.0, G.vis_rng.randf_range(-3.0, 3.0)), 1.6)


static func compass(v: Vector3) -> String:
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var i := int(roundf(atan2(v.z, v.x) / (PI / 4.0))) % 8
	return names[i + 8 if i < 0 else i]


static func _alert(p: Dictionary, team: int) -> void:
	if G.hud == null:
		return
	var owner := owner_of(p)
	if owner != G.PLAYER or team == G.PLAYER:
		if team == G.PLAYER and owner != G.PLAYER:
			G.hud.alert("Your siege group is wearing down the enemy ridge.", Color(0.7, 0.9, 1.0), G.cell_center(p["hill"]))
		return
	var base: Vector3 = Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	var here := G.cell_center(p["hill"])
	G.hud.alert("Enemy is leveling the %s ridge! Kill the siege units to stop it." % compass(here - base), Color(1.0, 0.45, 0.35), here)
	G.sfx.play("warn", null, -6.0)
	G.hud.ping_minimap(here)


## The ridge falls: the ring cells nearest the attackers open as a ramp, units repath, ore rubble is left.
static func _breach(p: Dictionary) -> void:
	var centre := G.cell_center(p["hill"])
	var target := _ring_point(p, p.get("att", centre))
	var best = null
	var bd := INF
	for c in p["ring"]:
		var d := G.cell_center(c).distance_to(target)
		if d < bd:
			bd = d
			best = c
	if best == null:
		return
	var opened: Array = []
	for c in p["ring"]:
		if Vector2(c - best).length() <= BREACH_REACH:
			G.set_solid(c, Vector2i.ONE, false)
			G.terrain_level[c] = Hills.RAMP_LEVEL
			opened.append(c)
	p["opened"] = opened
	p["breach_dirs"] = p.get("breach_dirs", []) + [Vector2(best - p["hill"]).normalized()]
	Hills.refresh_relief(p)
	Wreck.make(null, RIDGE_RUBBLE, G.cell_center(best))
	for u in G.units:
		u.level_job = null if u.level_job == p else u.level_job
		if u.alive and not u.path.is_empty() and u.order in ["move", "amove"]:
			u._set_path(u.goal)
	if G.fx != null:
		for i in 4:
			G.fx.explosion(G.cell_center(best) + Vector3(G.vis_rng.randf_range(-3, 3), 1.0, G.vis_rng.randf_range(-3, 3)), 2.0, true)
	if G.hud != null:
		var owner := owner_of(p)
		var side := "Your" if owner == G.PLAYER else "The enemy"
		G.hud.alert("%s %s ridge has been leveled: a new way in is open." % [side, compass(centre - Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5))], Color(1.0, 0.7, 0.3), centre)
	print("LEVEL ridge at %s breached at t=%.0f" % [str(p["hill"]), G.time])


## Floating progress text over the plateau while it is damaged.
static func _sync_label(p: Dictionary) -> void:
	if G.world == null or G.hud == null:
		return
	var lab: Label3D = p.get("label")
	if lab == null or not is_instance_valid(lab):
		lab = Label3D.new()
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 48
		lab.pixel_size = 0.02
		lab.no_depth_test = true
		lab.position = G.cell_center(p["hill"]) + Vector3(0.0, 7.0, 0.0)
		G.world.add_child(lab)
		p["label"] = lab
	var i: float = p["integrity"]
	lab.visible = i < 100.0 and stage(p) < 3
	lab.text = "Ridge %s %d%%" % [STAGES[stage(p)], int(i)]
	lab.modulate = Color(1.0, 0.8, 0.3).lerp(Color(1.0, 0.3, 0.2), 1.0 - i / 100.0)
