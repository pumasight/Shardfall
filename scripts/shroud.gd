# Shardfall - GPL-3.0-or-later
extends RefCounted
## Rolling fog of war (Job change #110): a dark layer over the ground, one texel per map cell.
## Three states per cell: never seen (dark), seen before (dim, "remembered"), seen now (clear).
## Visual only: the sim keeps using G.side_sees and G.explored. Only the player's own vision is drawn.

const NEVER := 0
const MEMORY := 1
const NOW := 2
const ALPHA_NEVER := 0.82   # darkness over cells never seen
const ALPHA_MEMORY := 0.38  # darkness over cells seen before but out of sight now
const HEIGHT := 3.0         # metres above ground: over the plateau tops (2.8 m), under tall buildings
const SIZE := G.N           # texels per side = map cells (2 m each)

var state := PackedByteArray()
var image: Image
var tex: ImageTexture
var node: MeshInstance3D = null


func _init() -> void:
	state.resize(SIZE * SIZE)
	state.fill(NEVER)


## Cells already known from the coarse G.explored grid (e.g. after loading a save) start as remembered.
func seed_from_explored(explored: PackedFloat32Array, xc: int) -> void:
	if explored.size() != xc * xc:
		return
	for z in range(SIZE):
		for x in range(SIZE):
			if explored[(z * xc / SIZE) * xc + (x * xc / SIZE)] >= 0.0:
				state[z * SIZE + x] = MEMORY


## Marks the cells inside each [pos, radius] eye as seen now; cells seen last time fall back to remembered.
func stamp(eyes: Array) -> void:
	for i in range(state.size()):
		if state[i] == NOW:
			state[i] = MEMORY
	for e in eyes:
		var p: Vector3 = e[0]
		var r: float = e[1]
		var x0 := maxi(0, int((p.x - r) / G.CELL))
		var x1 := mini(SIZE - 1, int((p.x + r) / G.CELL))
		var z0 := maxi(0, int((p.z - r) / G.CELL))
		var z1 := mini(SIZE - 1, int((p.z + r) / G.CELL))
		var r2 := r * r
		for z in range(z0, z1 + 1):
			var dz := (z + 0.5) * G.CELL - p.z
			for x in range(x0, x1 + 1):
				var dx := (x + 0.5) * G.CELL - p.x
				if dx * dx + dz * dz <= r2:
					state[z * SIZE + x] = NOW


## State of the cell under a world position (NEVER outside the map).
func state_at(pos: Vector3) -> int:
	var x := int(pos.x / G.CELL)
	var z := int(pos.z / G.CELL)
	if x < 0 or z < 0 or x >= SIZE or z >= SIZE:
		return NEVER
	return state[z * SIZE + x]


## Share of the map that has been seen at least once (0..1).
func explored_share() -> float:
	var n := 0
	for s in state:
		if s != NEVER:
			n += 1
	return float(n) / float(state.size())


## Darkness (0..255 byte) a state is drawn with. Pure, so tests can check it.
static func shade(s: int) -> int:
	if s == NOW:
		return 0
	return int((ALPHA_MEMORY if s == MEMORY else ALPHA_NEVER) * 255.0)


func _bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(state.size())
	for i in range(state.size()):
		b[i] = shade(state[i])
	return b


## Adds the overlay under `parent` (call only in a real window; headless runs skip it).
func build(parent: Node3D) -> void:
	image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, _bytes())
	tex = ImageTexture.create_from_image(image)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fog : filter_linear, repeat_disable;
void fragment() {
	float a = texture(fog, UV).r;
	ALBEDO = vec3(0.02, 0.03, 0.05);
	ALPHA = a;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("fog", tex)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(G.MAP, G.MAP)
	mesh.material = mat
	node = MeshInstance3D.new()
	node.name = "Shroud"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(G.MAP * 0.5, HEIGHT, G.MAP * 0.5)
	parent.add_child(node)


## Uploads the current states to the texture.
func refresh() -> void:
	if image == null:
		return
	image.set_data(SIZE, SIZE, false, Image.FORMAT_R8, _bytes())
	tex.update(image)
