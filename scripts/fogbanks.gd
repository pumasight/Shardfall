# Shardfall - GPL-3.0-or-later
extends RefCounted
## Patchy fog banks (Job change #101 step 2).
## Visual only: soft translucent blobs close to the ground that drift slowly. They are shown only in
## heavy fog. The sim never reads them, and they use their own fixed seed, not the game RNG.
## Why patchy: the old whole-screen haze hid buildings and units. Banks cover about a third of the map
## with clear gaps, so the player can still see what is under the fog.

const GRID := 6            # the map is split into GRID x GRID cells
const FILL := 13           # cells that get a bank: 13 of 36 = about 36% of the map
const BANK_SIZE := 44.0    # metres; a little wider than a cell so neighbours blend
const HEIGHT := 1.6        # metres above ground: low, so tall units are still seen through it
const ALPHA := 0.42        # peak opacity at the centre of a bank
const DRIFT := 6.0         # metres each bank wanders from its base spot
const SEED := 4101         # own seed: visuals only, never the gameplay RNG


## Centres of the banks on a map of the given size (metres). Pure function, so tests can check it.
static func layout(map_size: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var cells: Array = []
	for i in range(GRID * GRID):
		cells.append(i)
	# Fisher-Yates shuffle with the fixed seed: the same layout every game.
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	var cell_size := map_size / float(GRID)
	var out: Array = []
	for k in range(FILL):
		var c: int = cells[k]
		var col := c % GRID
		var row := c / GRID
		out.append(Vector2((col + 0.5) * cell_size, (row + 0.5) * cell_size))
	return out


## Adds the banks under `parent` and returns their root node. Hidden until heavy fog.
static func build(parent: Node3D, map_size: float) -> Node3D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)   # the edge of the blob is at the fade-out point
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.74, 0.73, 0.72, ALPHA)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED   # do not hide what is behind it from later passes
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(BANK_SIZE, BANK_SIZE)
	mesh.material = mat
	var root := Node3D.new()
	root.name = "FogBanks"
	parent.add_child(root)
	for c in layout(map_size):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(c.x, HEIGHT, c.y)
		mi.set_meta("base", mi.position)
		root.add_child(mi)
	root.visible = false
	return root


## Slow drift and visibility. Called about twice a second from main.gd (visuals only).
static func update(root: Node3D, weather_heavy: bool) -> void:
	if root == null:
		return
	root.visible = weather_heavy
	if not weather_heavy:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var i := 0
	for child in root.get_children():
		var base: Vector3 = child.get_meta("base")
		child.position = base + Vector3(sin(t * 0.03 + i) * DRIFT, 0.0, cos(t * 0.024 + i * 1.7) * DRIFT)
		i += 1
