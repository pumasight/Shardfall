# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=mud. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #81 step 5 SHARDFALL_TEST=mud: mud rises in rain and dries in clear weather, a dirt road is slower
## than open ground at full mud, heavy units are stuck-slow, infantry less so, dry roads keep the old bonus, and the
## feature switch restores the old speeds. Gravel (immune roads) is not built yet, so it is not tested.
func tick(_delta: float) -> void:
	var W = G.Weather
	var RB = G.RoadBuild
	var c := G.cell_of(Vector3(22.0, 0.0, 170.0))
	var was_road: bool = G.road_cells.has(c)
	G.road_cells[c] = true
	var p: Vector3 = G.cell_center(c)
	W.reset(5)
	W.state = W.RAIN
	W.mud_tick(30.0, null)
	var rain_mud: float = W.mud
	W.state = W.CLEAR
	W.mud_tick(30.0, null)
	var dried: float = W.mud
	W.mud = 0.0
	var dry_bonus: float = RB.speed_mult(p, false)
	W.mud = 1.0
	var inf: float = RB.speed_mult(p, false)
	var heavy: float = RB.speed_mult(p, true)
	var open_ground: float = 1.0
	var same_team: bool = absf(RB.speed_mult(p, false) - inf) < 0.0001
	G.Features.FORCED_OFF = PackedStringArray(["mud"])
	var off_mult: float = RB.speed_mult(p, true)
	var off_mud: float = W.mud_now()
	G.Features.FORCED_OFF = PackedStringArray()
	W.reset(-1)
	G.Features.FORCED_OFF = PackedStringArray()
	if not was_road:
		G.road_cells.erase(c)
	var ok: bool = absf(rain_mud - 0.5) < 0.01 and dried < rain_mud and absf(dry_bonus - RB.SPEED_BONUS) < 0.001 \
		and absf(inf - RB.MUD_ROAD_FLOOR) < 0.001 and inf < open_ground and absf(heavy - 0.6) < 0.001 \
		and heavy < inf and same_team and absf(off_mult - RB.SPEED_BONUS) < 0.001 and off_mud == 0.0
	print("MUD %s rain_mud=%.2f dried=%.2f dry_road=%.2f muddy_infantry=%.2f muddy_heavy=%.2f open=%.2f same_team=%s feature_off_exact=%s" % [
		"PASS" if ok else "FAIL", rain_mud, dried, dry_bonus, inf, heavy, open_ground, same_team, absf(off_mult - RB.SPEED_BONUS) < 0.001])
	main.get_tree().quit()
