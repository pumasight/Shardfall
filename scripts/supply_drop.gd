# Shardfall - GPL-3.0-or-later
## Supply drop (Job change #85, slice 2): a neutral crate lands in the middle of the map.
## The first ground unit that reaches it, from EITHER team, takes the credits. Nobody owns the crate, so it is fair.
## Part of the random events switch: it runs only when `events` is on and the intensity is above 0.
## Its own seeded RNG (seed + 12 from events.gd) keeps the event stream and the crate spots separate.
extends RefCounted

const FIRST_AT := 240.0     # no drops in the first four minutes
const EVERY := 420.0        # one drop per this many seconds at intensity 1; at most one crate on the map
const LIFETIME := 150.0     # an unclaimed crate is removed after this many seconds
const AMOUNT := 200         # credits for whoever collects it
const PICK_DIST := 1.5      # edge-to-centre distance that collects it
const MID := 0.5            # crates land in the middle band of the map
const BAND := 0.15          # half-width of that band, as a share of the map
const TRIES := 40           # attempts to find an open spot

static var rng := RandomNumberGenerator.new()
static var crate = null          # the live crate node, or null
static var drops := 0            # crates that have landed this game
static var collected := [0, 0]   # crates collected per team
static var history: Array = []   # "t=312 team0" strings, oldest first
static var _next_t := -1.0       # earliest game time for the next drop
static var _spawned_at := 0.0
static var _k := 1.0             # last intensity seen (for the next timer)


static func reset(seed: int = -1) -> void:
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 23
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	if crate != null and is_instance_valid(crate):
		crate.queue_free()
	crate = null
	drops = 0
	collected = [0, 0]
	history = []
	_next_t = -1.0
	_spawned_at = 0.0


## Called every sim tick from events.gd. `k` is the events intensity (0 = off).
static func tick(_delta: float, k: float) -> void:
	_k = k
	if crate != null and not is_instance_valid(crate):
		crate = null
	if k <= 0.0 or not G.Features.on("events"):
		return
	if crate != null:
		_check_pickup()
		return
	if G.time < FIRST_AT or G.time < _next_t:
		return
	_drop()


static func _drop() -> void:
	var pos = _spot()
	if pos == null:
		_next_t = G.time + EVERY / _k   # no open spot this time; try again later
		return
	crate = _make_crate(pos)
	_spawned_at = G.time
	drops += 1
	history.append("t=%d drop" % int(G.time))


## Job change #96c: a crate in flight is saved as its position and rebuilt on load (it used to vanish).
static func crate_pos_out() -> Variant:
	if crate == null or not is_instance_valid(crate):
		return null
	var p: Vector3 = crate.position
	return [p.x, p.y, p.z]


static func crate_restore(p: Variant) -> void:
	if crate != null and is_instance_valid(crate):
		crate.queue_free()
	crate = null
	if p is Array and p.size() == 3:
		crate = _make_crate(Vector3(float(p[0]), float(p[1]), float(p[2])))


static func _make_crate(pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.2, 0.8, 1.2)
	mi.mesh = box
	mi.position.y = 0.4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.7, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.7, 0.2)
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	node.add_child(mi)
	G.world.add_child(node)
	return node
	if G.hud != null:
		G.hud.message("Supply drop: a crate with %d credits has landed in the middle of the map." % AMOUNT, Color(1.0, 0.9, 0.5))
	G.sfx.play("chime", pos, -8.0)


## An open ground spot in the middle band, or null if none was found.
static func _spot():
	for i in TRIES:
		var x := G.MAP * (MID + rng.randf_range(-BAND, BAND))
		var z := G.MAP * (MID + rng.randf_range(-BAND, BAND))
		var cell: Vector2i = G.cell_of(Vector3(x, 0.0, z))
		if G.is_open(cell):
			return G.cell_center(cell)
	return null


static func _check_pickup() -> void:
	if G.time >= _spawned_at + LIFETIME:
		if G.hud != null:
			G.hud.message("Supply drop: nobody reached the crate in time.", Color(0.8, 0.8, 0.8))
		_remove()
		return
	for u in G.units:
		if is_instance_valid(u) and u.alive and not u.flying and u.edge_dist(crate.position) <= PICK_DIST:
			_collect(u.team)
			return


static func _collect(team: int) -> void:
	G.money[team] += AMOUNT
	collected[team] += 1
	history.append("t=%d team%d" % [int(G.time), team])
	if G.hud != null:
		var who := "your team" if team == G.PLAYER else "the enemy"
		G.hud.message("Supply drop taken by %s: +%d credits." % [who, AMOUNT], Color(1.0, 0.9, 0.5))
	G.sfx.play("chime", crate.position, -8.0)
	_remove()


static func _remove() -> void:
	if crate != null and is_instance_valid(crate):
		crate.queue_free()
	crate = null
	_next_t = G.time + EVERY / _k
