# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=art. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Models = preload("res://scripts/models.gd")

func tick(_delta: float) -> void:
	var problems: Array = []
	var counts := {}
	for look in ["classic", "new"]:
		Models.look_override = look
		for kind in ["trooper", "tank", "rocket", "harvester", "buggy", "scout", "airscout"]:
			var holder := Node3D.new()
			main.add_child(holder)
			var res: Dictionary = Models.build_unit(holder, kind, Color(0.2, 0.4, 0.9))
			var meshes := main._count_meshes(holder)
			if not res.has("body") or meshes == 0:
				problems.append("%s/%s has no model" % [look, kind])
			# Mesh count plus footprint: two different models can share a mesh count.
			var size: Vector3 = Models._aabb(holder, Transform3D.IDENTITY).size
			counts[look + "/" + kind] = "%d %s" % [meshes, str(size.snapped(Vector3(0.01, 0.01, 0.01)))]
			holder.free()
	# Job change #122 step 3b2c: the desert ground texture + shader load and make a ShaderMaterial.
	for gf in ["sand_color.jpg", "sand_normal.jpg", "sand_rough.jpg", "ground.gdshader"]:
		if not ResourceLoader.exists("res://assets/ground/" + gf):
			problems.append("ground file missing: " + gf)
	if not (main._desert_ground_material() is ShaderMaterial):
		problems.append("desert ground material did not build")
	# Job change #122 step 2c: the Canopus team region takes the team colour (blue player tank here).
	# Job change #122 step 3: the five main buildings switch to Canopus models in the "new" look.
	for bk in ["hq", "power", "refinery", "barracks", "factory", "turret", "bunker"]:
		var bsz := {}
		for look in ["classic", "new"]:
			Models.look_override = look
			var bh := Node3D.new()
			main.add_child(bh)
			var bparts: Dictionary = Models.build_building(bh, bk, Color(0.2, 0.4, 0.9))
			if look == "new" and bk in ["turret", "bunker"] and (bparts.get("head") == null or bparts.get("muzzle") == null):
				problems.append("new/%s has no head/muzzle" % bk)
			var bm := main._count_meshes(bh)
			if bm == 0:
				problems.append("%s/%s building has no model" % [look, bk])
			bsz[look] = "%d %s" % [bm, str(Models._aabb(bh, Transform3D.IDENTITY).size.snapped(Vector3(0.01, 0.01, 0.01)))]
			bh.free()
		counts["building/" + bk] = bsz
		if bsz["classic"] == bsz["new"]:
			problems.append("%s building look did not change" % bk)
	Models.look_override = "new"
	var tank_holder := Node3D.new()
	main.add_child(tank_holder)
	Models.build_unit(tank_holder, "tank", Color(0.2, 0.4, 0.9))
	var masked := 0
	for mi in main._find_meshes(tank_holder):
		for s in mi.mesh.get_surface_count():
			var sm = mi.get_surface_override_material(s)
			if sm is ShaderMaterial and sm.get_shader_parameter("tint") is Color:
				var t: Color = sm.get_shader_parameter("tint")
				masked += 1
				if not (t.b > t.r):
					problems.append("canopus team tint is not blue: %s" % str(t))
	if masked == 0:
		problems.append("canopus tank has no team mask material")
	tank_holder.free()
	Models.look_override = ""
	if counts.get("classic/trooper") == counts.get("new/trooper"):
		problems.append("trooper look did not change")
	if counts.get("classic/tank") == counts.get("new/tank"):
		problems.append("tank look did not change")
	if counts.get("classic/harvester") == counts.get("new/harvester"):
		problems.append("harvester look did not change")
		# Job change #122 step 2e: the rocket trooper, scout and air scout also switch to the Canopus pack.
	for k in ["rocket", "scout", "airscout"]:
		if counts.get("classic/" + k) == counts.get("new/" + k):
			problems.append("%s look did not change" % k)
# The F4 switch (features.json) drives the look when no env var or override is set. Restore the player's value.
	var saved: String = G.Features.art_look()
	if G.Features.next_art_look("classic") != "new" or G.Features.next_art_look("new") != "classic":
		problems.append("art switch does not cycle")
	G.Features.set_art_look("new")
	if OS.get_environment("SHARDFALL_ART") == "" and Models.art_look() != "new":
		problems.append("F4 switch not read by models")
	# Job change #122 hardening: the F4 switch alone (no override) builds the Canopus trooper, and a failed
	# Canopus load is never cached (a later import would still be picked up).
	if OS.get_environment("SHARDFALL_ART") == "":
		var fh := Node3D.new()
		main.add_child(fh)
		Models.build_unit(fh, "trooper", Color(0.2, 0.4, 0.9))
		var fsize: Vector3 = Models._aabb(fh, Transform3D.IDENTITY).size
		if "new/trooper" in counts and not str(counts["new/trooper"]).ends_with(str(fsize.snapped(Vector3(0.01, 0.01, 0.01)))):
			problems.append("F4 switch alone did not build the Canopus trooper")
		fh.free()
	var bad := "canopus/models/does_not_exist.FBX"
	if not Models._load("res://assets/" + bad).is_empty() or Models._res.has("res://assets/" + bad) or not Models._warned.has("res://assets/" + bad):
		problems.append("failed canopus load was cached or not reported")
	# #122 3c: every build button has an icon picture (made by tools/icons.gd) for the new look.
	for ik in G.BUILD_ORDER + G.UNIT_ORDER:
		if not ResourceLoader.exists("res://assets/ui/icons_new/%s.png" % ik):
			problems.append("missing icon " + ik)
	G.Features.set_art_look("bogus")
	if G.Features.art_look() != "classic":
		problems.append("bad saved value not reset to classic")
	G.Features.set_art_look(saved)
	print("ART %s %s %s" % ["PASS" if problems.is_empty() else "FAIL", str(counts), str(problems)])
	main.get_tree().quit(0 if problems.is_empty() else 1)
