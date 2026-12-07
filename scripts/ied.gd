# Shardfall - GPL-3.0-or-later
## Change #43: a hidden explosive (IED). Only its owner sees it until an enemy sensor or scout
## comes close and reveals it to that enemy. Any ground unit that steps on it sets it off,
## friend or foe, and the blast hurts everything nearby (same rule as the suicide bomber).
extends Node3D
const Models = preload("res://scripts/models.gd")

const TRIGGER_DIST := 1.5      # edge-to-centre distance that sets it off
const SPLASH := 3.0            # blast radius, full damage at the centre, 40% at the edge
const DMG_INFANTRY := 120.0
const DMG_VEHICLE := 260.0     # vehicles take more than infantry
const REVEAL_DIST := 8.0       # an enemy sensor or scout this close shows it to that enemy
const REVEAL_TIME := 20.0      # seconds a reveal lasts

var team := 0
var triggered := false
var revealed_until := [-1.0, -1.0]   # per viewing team: game time until that team can see it
var marker: MeshInstance3D


func setup(owner_team: int, at: Vector3) -> void:
	team = owner_team
	position = Vector3(at.x, 0.0, at.z)
	marker = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 1.0
	m.bottom_radius = 1.0
	m.height = 0.04
	marker.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.3, 0.1, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # #162: thin transparent disc must not take lights/shadows
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.material_override = mat
	marker.position.y = 0.05
	if Models.art_look() == "new":   # faceted mine disc with a glowing core (display only)
		marker.mesh = ArtKit.mine_mesh()
		marker.material_override = ArtKit.vertex_material()
		marker.scale = Vector3(0.8, 1.0, 0.8)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


## The owner always sees its IEDs; everyone else only after a reveal. Rules are per team.
func visible_to(viewer: int) -> bool:
	return viewer == team or G.time < revealed_until[viewer]


## Called from G.tick (so it pauses and runs at sim speed like everything else).
func think(_delta: float) -> void:
	if triggered:
		return
	marker.visible = visible_to(G.PLAYER)
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.team == team:
			continue
		if u.kind in ["sensor", "scout", "airscout"] and u.edge_dist(position) <= REVEAL_DIST:
			revealed_until[u.team] = G.time + REVEAL_TIME
	for u in G.units:
		if is_instance_valid(u) and u.alive and not u.flying and u.edge_dist(position) <= TRIGGER_DIST:
			_detonate()
			return


func _detonate() -> void:
	triggered = true
	visible = false
	for u in G.units.duplicate():
		if is_instance_valid(u) and u.alive:
			var d: float = u.edge_dist(position)
			if d <= SPLASH:
				var dmg: float = DMG_VEHICLE if u.armor == "vehicle" else DMG_INFANTRY
				u.take_damage(dmg * lerpf(1.0, 0.4, d / SPLASH), "mortar", null)
	for b in G.buildings.duplicate():
		if is_instance_valid(b) and b.alive and b.edge_dist(position) <= SPLASH:
			b.take_damage(DMG_VEHICLE * 0.5, "mortar", null)
	G.fx.explosion(position, 0.8, false)
	G.sfx.play("boom", position, -6.0)
