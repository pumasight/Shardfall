# Shardfall - GPL-3.0-or-later
# Procedural low-poly pieces for the "Art look = new" style (reports/style/style-guide.md).
# Flat-shaded facets (one normal per triangle), colours only from ArtPalette. Pure functions that
# return meshes, so tools/artgen/ can render them and the game can use them. Display only.
class_name ArtKit

const AP := preload("res://scripts/art_palette.gd")

static var _cache := {}


## Flat-shaded triangle list builder: add_tri() computes a face normal, so no smoothing.
class Builder:
	var st := SurfaceTool.new()
	var tris := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a).normalized()
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
		tris += 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, c, col)
		tri(a, c, d, col)

	## Pyramid/bipyramid ring helper: a ring of `n` points at height y with radius r (rotated by rot).
	static func ring(n: int, r: float, y: float, rot: float = 0.0) -> Array:
		var pts := []
		for i in n:
			var a := rot + TAU * float(i) / float(n)
			pts.append(Vector3(cos(a) * r, y, sin(a) * r))
		return pts

	## Closed band between two rings of equal size (side walls), colours alternate by shades.
	func band(lo: Array, hi: Array, cols: Array) -> void:
		var n := lo.size()
		for i in n:
			var j := (i + 1) % n
			quad(lo[i], lo[j], hi[j], hi[i], cols[i % cols.size()])

	## Fan from a ring to a single apex point (up) or to the centre below (cap=true closes the bottom).
	func cone_to(ringpts: Array, apex: Vector3, cols: Array) -> void:
		var n := ringpts.size()
		for i in n:
			var j := (i + 1) % n
			tri(ringpts[i], ringpts[j], apex, cols[i % cols.size()])

	func cap_down(ringpts: Array, centre: Vector3, col: Color) -> void:
		var n := ringpts.size()
		for i in n:
			var j := (i + 1) % n
			tri(ringpts[j], ringpts[i], centre, col)

	func build() -> ArrayMesh:
		return st.commit()


static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1), 1.0)


## One faceted crystal shard: hexagonal prism body with a tilted-looking pointed tip, unit height 1
## (base y=0, tip y=1), unit-ish width 0.35 so it can replace the old 0.35 x 1.0 x 0.35 box. ~24 tris.
static func shard_mesh(variant: int = 0) -> ArrayMesh:
	var key := "shard%d" % variant
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	var sides := 6 if variant != 2 else 5
	var w := 0.19 + 0.03 * variant
	var shoulder := 0.62 + 0.08 * variant
	var base := Builder.ring(sides, w, 0.0, 0.3 * variant)
	var mid := Builder.ring(sides, w * 0.95, shoulder, 0.3 * variant + 0.12)
	var tip := Vector3(0.04 * (variant - 1), 1.0, 0.03)
	var light := AP.GLOW_CYAN
	var cols := [_shade(light, 1.0), _shade(light, 0.78), _shade(light, 0.58)]
	b.band(base, mid, cols)
	b.cone_to(mid, tip, [_shade(light, 1.0), _shade(light, 0.85), _shade(light, 0.68)])
	b.cap_down(base, Vector3.ZERO, _shade(light, 0.4))
	var m := b.build()
	_cache[key] = m
	return m


## Glow material for crystals: palette cyan with vertex-colour facets, emission at the palette strength.
static func crystal_material() -> StandardMaterial3D:
	if _cache.has("crystal_mat"):
		return _cache["crystal_mat"]
	var m := AP.mat(AP.GLOW_CYAN, true)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.emission_energy_multiplier = 0.7
	_cache["crystal_mat"] = m
	return m


## Matte material that takes its colour from the vertex colours (trees, props).
static func vertex_material() -> StandardMaterial3D:
	if _cache.has("vertex_mat"):
		return _cache["vertex_mat"]
	var m := AP.mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.0
	_cache["vertex_mat"] = m
	return m


## Low-poly desert tree, same footprint as the old cone (height 4.5, radius 1.5, CENTRED on y=0 so
## y runs -2.25..2.25): a short trunk and two stacked faceted canopy tiers. ~46 tris. variant 0 = pine-like,
## 1 = broad scrub tree (wider, lower tiers).
static func tree_mesh(variant: int = 0) -> ArrayMesh:
	var key := "tree%d" % variant
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	var y0 := -2.25
	var trunk_c := [AP.TRUNK, _shade(AP.TRUNK, 0.75)]
	var tb := Builder.ring(5, 0.22, y0)
	var tt := Builder.ring(5, 0.16, y0 + 1.1)
	b.band(tb, tt, trunk_c)
	var leaf := AP.SCRUB.lightened(0.12)
	var shades := [_shade(leaf, 1.0), _shade(leaf, 0.82), _shade(leaf, 0.66), _shade(leaf, 0.9), _shade(leaf, 0.74)]
	var wide := 1.0 if variant == 0 else 1.15
	# lower tier
	var r1 := Builder.ring(7, 1.5 * wide, y0 + 0.9, 0.2)
	b.cone_to(r1, Vector3(0.05, y0 + 2.9, 0.0), shades)
	b.cap_down(r1, Vector3(0, y0 + 0.9, 0), _shade(leaf, 0.45))
	# upper tier
	var r2 := Builder.ring(6, 1.0 * wide, y0 + 2.2, 0.55)
	b.cone_to(r2, Vector3(-0.04, y0 + 4.5, 0.02), [_shade(leaf, 1.12), _shade(leaf, 0.92), _shade(leaf, 0.78)])
	b.cap_down(r2, Vector3(0, y0 + 2.2, 0), _shade(leaf, 0.5))
	var m := b.build()
	_cache[key] = m
	return m
