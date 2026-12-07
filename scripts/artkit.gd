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
	var flip := false   # true when the caller wrote faces counter-clockwise from outside (Godot wants clockwise)

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		if flip:
			var t := b
			b = c
			c = t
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
const CRYSTAL_BLUE := Color("2d8cff")


static func crystal_material() -> StandardMaterial3D:
	if _cache.has("crystal_mat"):
		return _cache["crystal_mat"]
	var m := AP.mat(CRYSTAL_BLUE, true)   # Tim 2026-12-06: the cyan read bland; a brighter, bluer crystal
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.3
	m.emission_energy_multiplier = 0.9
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


## Irregular faceted rubble chunk (8 corner jitter box, ~12 tris), size = bounding box, base at y=0.
## `seed_i` picks the jitter so a heap looks varied but is repeatable. col = base colour (shaded per face).
static func chunk_mesh(size: Vector3, seed_i: int, col: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 7919 + 13
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var p := []
	for i in 8:
		var sx := -1.0 if (i & 1) == 0 else 1.0
		var sz := -1.0 if (i & 2) == 0 else 1.0
		var top := (i & 4) != 0
		var j := rng.randf_range(0.65, 1.0) if top else 1.0   # top corners pulled in: sloped, broken look
		var y := size.y * (rng.randf_range(0.7, 1.0) if top else 0.0)
		p.append(Vector3(sx * hx * j, y, sz * hz * j))
	var b := Builder.new()
	b.flip = true
	b.quad(p[0], p[1], p[3], p[2], _shade(col, 0.5))                    # bottom
	b.quad(p[4], p[6], p[7], p[5], _shade(col, 1.1))                    # top
	b.quad(p[0], p[4], p[5], p[1], _shade(col, 0.8))
	b.quad(p[1], p[5], p[7], p[3], _shade(col, 0.95))
	b.quad(p[3], p[7], p[6], p[2], _shade(col, 0.7))
	b.quad(p[2], p[6], p[4], p[0], _shade(col, 0.85))
	return b.build()


## Flat steel deck for bridge cells and the ferry raft: a slab (top at y=0, thickness t) with a darker
## raised rim on the long sides and a row of small orange lights. Facets only. ~40 tris.
static func deck_mesh(w: float, d: float, t: float = 0.25) -> ArrayMesh:
	var key := "deck%.2f_%.2f" % [w, d]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.flip = true
	var x := w * 0.5
	var z := d * 0.5
	var steel := AP.STEEL_MID
	var a := [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z)]
	var l := [Vector3(-x, -t, -z), Vector3(x, -t, -z), Vector3(x, -t, z), Vector3(-x, -t, z)]
	b.quad(a[0], a[3], a[2], a[1], _shade(steel, 1.15))   # top
	for i in 4:
		var j := (i + 1) % 4
		b.quad(a[i], a[j], l[j], l[i], _shade(steel, 0.6))
	# raised rims along x edges (rail height 0.18)
	var rh := 0.18
	var rw := minf(w, d) * 0.06
	for s in [-1.0, 1.0]:
		var zi: float = s * (z - rw)
		var zo: float = s * z
		var r0 := Vector3(-x, 0, zi)
		var r1 := Vector3(x, 0, zi)
		var r2 := Vector3(x, rh, zi)
		var r3 := Vector3(-x, rh, zi)
		var o2 := Vector3(x, rh, zo)
		var o3 := Vector3(-x, rh, zo)
		b.quad(r3, r2, o2, o3, AP.STEEL_DARK)
		b.quad(r0, r1, r2, r3, _shade(AP.STEEL_DARK, 0.8))
		# a small warm light block mid-rail
		var lx := 0.0
		var lc := AP.GLOW_ORANGE
		b.quad(Vector3(lx - rw, rh, zi), Vector3(lx + rw, rh, zi), Vector3(lx + rw, rh + 0.08, zi), Vector3(lx - rw, rh + 0.08, zi), lc)
	var m := b.build()
	_cache[key] = m
	return m


## Mine / IED marker: low hexagonal disc, dark rim, glowing orange core. ~18 tris. Radius 1 (like the old marker).
static func mine_mesh() -> ArrayMesh:
	if _cache.has("mine"):
		return _cache["mine"]
	var b := Builder.new()
	var out := Builder.ring(6, 1.0, 0.0, 0.0)
	var rim := Builder.ring(6, 0.85, 0.07, 0.0)
	var core := Builder.ring(6, 0.45, 0.1, 0.0)
	b.band(out, rim, [AP.STEEL_DARK, _shade(AP.STEEL_DARK, 0.7)])
	for i in 6:
		var j := (i + 1) % 6
		b.quad(rim[i], rim[j], core[j], core[i], AP.STEEL_MID)
		b.tri(core[i], core[j], Vector3(0, 0.12, 0), AP.GLOW_ORANGE)
	var m := b.build()
	_cache["mine"] = m
	return m


## Supply crate: faceted box with a darker lid band and an orange corner light. Base at y=0. ~22 tris.
static func crate_mesh(size: float = 0.9) -> ArrayMesh:
	var key := "crate%.2f" % size
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.flip = true
	var h := size * 0.5
	var t := size * 0.9   # slightly lower than wide
	var lo := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	var hi := [Vector3(-h * 0.94, t, -h * 0.94), Vector3(h * 0.94, t, -h * 0.94), Vector3(h * 0.94, t, h * 0.94), Vector3(-h * 0.94, t, h * 0.94)]
	b.band(lo, hi, [_shade(AP.STEEL_LIGHT, 0.75), _shade(AP.STEEL_LIGHT, 0.55), _shade(AP.STEEL_LIGHT, 0.65), _shade(AP.STEEL_LIGHT, 0.85)])
	b.quad(hi[0], hi[3], hi[2], hi[1], _shade(AP.STEEL_WORN, 1.0))
	# lid strap and a warm light on top
	var s := size * 0.12
	b.quad(Vector3(-s, t + 0.01, -h * 0.94), Vector3(-s, t + 0.01, h * 0.94), Vector3(s, t + 0.01, h * 0.94), Vector3(s, t + 0.01, -h * 0.94), AP.STEEL_DARK)
	b.quad(Vector3(h * 0.5, t + 0.02, h * 0.5), Vector3(h * 0.5, t + 0.02, h * 0.75), Vector3(h * 0.75, t + 0.02, h * 0.75), Vector3(h * 0.75, t + 0.02, h * 0.5), AP.GLOW_ORANGE)
	var m := b.build()
	_cache[key] = m
	return m


## Fuel barrel: 8-sided drum, dark ribs, orange cap. Base at y=0, radius r. ~40 tris.
static func barrel_mesh(r: float = 0.4, h: float = 1.1) -> ArrayMesh:
	var key := "barrel%.2f_%.2f" % [r, h]
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.flip = true
	var rings := [Builder.ring(8, r * 0.92, 0.0, 0.2), Builder.ring(8, r, h * 0.2, 0.2), Builder.ring(8, r, h * 0.8, 0.2), Builder.ring(8, r * 0.92, h, 0.2)]
	var body := AP.STEEL_MID
	b.band(rings[0], rings[1], [_shade(AP.STEEL_DARK, 1.0)])
	b.band(rings[1], rings[2], [_shade(body, 1.0), _shade(body, 0.75)])
	b.band(rings[2], rings[3], [_shade(AP.STEEL_DARK, 1.0)])
	var top := Vector3(0, h * 1.02, 0)
	for i in 8:
		var j := (i + 1) % 8
		b.tri(rings[3][j], rings[3][i], top, AP.GLOW_ORANGE if i % 4 == 0 else _shade(AP.STEEL_LIGHT, 0.9))
	var m := b.build()
	_cache[key] = m
	return m


## Antenna mast: thin 4-sided pyramid mast on a small base block with a glowing cyan tip. Base y=0, height h. ~28 tris.
static func antenna_mesh(h: float = 4.0) -> ArrayMesh:
	var key := "antenna%.2f" % h
	if _cache.has(key):
		return _cache[key]
	var b := Builder.new()
	b.flip = true
	var base := Builder.ring(4, 0.45, 0.0, PI / 4.0)
	var base_hi := Builder.ring(4, 0.35, 0.3, PI / 4.0)
	b.band(base, base_hi, [AP.STEEL_DARK, _shade(AP.STEEL_DARK, 0.7)])
	b.cap_down(base_hi.duplicate(), Vector3(0, 0.3, 0), AP.STEEL_MID)
	var mast_lo := Builder.ring(4, 0.12, 0.3, PI / 4.0)
	var mast_hi := Builder.ring(4, 0.05, h * 0.92, PI / 4.0)
	b.band(mast_lo, mast_hi, [AP.STEEL_LIGHT, _shade(AP.STEEL_LIGHT, 0.7)])
	b.cone_to(mast_hi, Vector3(0, h, 0), [AP.GLOW_CYAN])
	# crossbar
	b.quad(Vector3(-0.5, h * 0.7, -0.03), Vector3(0.5, h * 0.7, -0.03), Vector3(0.5, h * 0.7, 0.03), Vector3(-0.5, h * 0.7, 0.03), AP.STEEL_WORN)
	var m := b.build()
	_cache[key] = m
	return m
