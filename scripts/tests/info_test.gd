# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=info. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=info (change #58): every unit/building kind has an info entry, the text builds for visible things,
## and a fog-hidden enemy gives no text.
func tick(_delta: float) -> void:
	var missing: Array = []
	for k in G.UNITS:
		if not G.Info.has_entry(k):
			missing.append(k)
	for k in G.BUILDINGS:
		if not G.Info.has_entry(k):
			missing.append(k)
	var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	var foe = main.spawn_unit("trooper", G.ENEMY, Vector3(30.0, 0.0, 153.0))
	t.visible = true
	foe.visible = true
	var mine_txt: String = G.Info.text_for(t)
	var foe_txt: String = G.Info.text_for(foe)
	foe.visible = false
	var hidden_txt: String = G.Info.text_for(foe)
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3(18.0, 0.0, 153.0))
	var hq_txt: String = G.Info.text_for(hq) if hq != null else ""
	var ok: bool = missing.is_empty() and mine_txt.contains("Battle Tank") and mine_txt.contains("HP ") \
		and foe_txt.contains("(enemy)") and not foe_txt.contains("HP 7") and hidden_txt == "" and hq_txt.contains("Command Center")
	print("INFO %s missing=%s mine=%d foe=%d hidden='%s' hq=%d" % ["PASS" if ok else "FAIL", missing, mine_txt.length(), foe_txt.length(), hidden_txt, hq_txt.length()])
	main.get_tree().quit()
