# Shardfall - GPL-3.0-or-later
extends RefCounted
## AI-vs-AI lab (Job change #32). SHARDFALL_TEST=aivai runs ONE game with an AI brain on both teams
## and no player input, then writes a timeline and a summary, then quits.
##
## Environment (all optional):
##   SEED=n          seeds the global RNG (same seed, same game)
##   AI_A / AI_B     intelligence 1-20; applied to the brains only with AI_INTEL=1 (reaction speed so far, #31)
##   AI_A_TYPE / AI_B_TYPE  general type labels (recorded only, same reason)
##   MAX_TIME=s      game seconds before the game is called a draw (default 900)
##   SHARDFALL_AIVAI_FORCE=1  forced-decision lab (#93f): officer judging + conscience ON and BOTH sides take the same
##                   harsh decisions on a fixed schedule (same stimulus, so any defection gap comes from the rules/rolls).
##                   Use with a wide AI_A/AI_B gap (reputation stays off: the lab has no campaign record).
##   AIVAI_OUT=dir   output folder (default user://aivai; a shell helper passes its own folder)
## Output: <OUT>/<name>_timeline.tsv (one row per 10 game seconds) and <OUT>/<name>_summary.tsv.
## Team A = team 0 (PLAYER side slot), team B = team 1 (ENEMY side slot).

const SAMPLE_EVERY := 10.0
const KINDS_HEADER := "t\tmoney_a\tmoney_b\tarmy_a\tarmy_b\tharv_a\tharv_b\tbld_a\tbld_b\tlost_a\tlost_b\tkinds_a\tkinds_b"

const Features = preload("res://scripts/features.gd")
const Illness = preload("res://scripts/illness.gd")  # #86 lab counts (outbreaks and spread per side)
const Surprise = preload("res://scripts/surprise.gd")  # #85 lab counts (surprise waves per side)

var main
var t_next := 0.0
var rows: Array = []
var first_loss_t := -1.0
var last_lost_sum := 0
var max_time := 900.0
var out_dir := ""
var name_ := ""


func _init(m) -> void:
	main = m
	G.seed_game(int(_env("SEED", "1")))
	max_time = float(_env("MAX_TIME", "900"))
	out_dir = _env("AIVAI_OUT", "user://aivai")
	name_ = "A%s-%s_B%s-%s_s%s" % [_env("AI_A", "10"), _env("AI_A_TYPE", "none"),
			_env("AI_B", "10"), _env("AI_B_TYPE", "none"), _env("SEED", "1")]
	DirAccess.make_dir_recursive_absolute(out_dir)


const FORCE_EVERY := 25.0
const FORCE_KEYS := ["snipe_medic", "bomb_harvester", "squad_wiped", "truce_break"]
var _force_t := 20.0
var _force_i := 0


## #93f: every FORCE_EVERY seconds both teams record the same decision (round robin), through the normal path,
## so officers judge it. The record's caps stop the score, not the judging.
func _force_tick() -> void:
	if OS.get_environment("SHARDFALL_AIVAI_FORCE") != "1" or G.time < _force_t:
		return
	_force_t = G.time + FORCE_EVERY
	var key: String = FORCE_KEYS[_force_i % FORCE_KEYS.size()]
	_force_i += 1
	for team in 2:
		G.Conscience.record(team, key)


## #156 area 7: SOAK_LOG=file appends one row per sample (memory, objects, nodes, frame cost) so tools/soak.sh
## can check for growth and spikes. Display/diagnostics only; the sim is not touched.
func _soak_sample() -> void:
	var path := OS.get_environment("SOAK_LOG")
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	var ms := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	f.store_line("%.0f\t%.1f\t%d\t%d\t%.2f" % [G.time, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), ms])


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


## Called every physics tick. Returns true when the game is over (or out of time) and files are written.
func tick(_delta: float) -> bool:
	_force_tick()
	if G.time > 1.0 and not _sym_done:
		_sym_done = true
		_symmetry_report()
	if G.time >= t_next:
		t_next = G.time + SAMPLE_EVERY
		rows.append(_row())
		_soak_sample()
	var lost_sum: int = G.lost[0] + G.lost[1]
	if first_loss_t < 0.0 and lost_sum > last_lost_sum:
		first_loss_t = G.time
	last_lost_sum = lost_sum
	if G.game_over or G.time >= max_time:
		_finish()
		return true
	return false


var _sym_done := false


## Lab diagnostic: how mirror-symmetric is the map? Prints mismatch counts (blocked cells, terrain levels, crystal cells, buildings).
func _symmetry_report() -> void:
	var solid := 0
	var lvl := 0
	for x in G.N:
		for y in G.N:
			var c := Vector2i(x, y)
			var m := Vector2i(G.N - 1 - x, G.N - 1 - y)
			if G.is_open(c) != G.is_open(m):
				solid += 1
			if int(G.terrain_level.get(c, 0)) != int(G.terrain_level.get(m, 0)):
				lvl += 1
	var cr := 0
	for c in G.crystal_cells:
		if not G.crystal_cells.has(Vector2i(G.N - 1 - c.x, G.N - 1 - c.y)):
			cr += 1
	print("SYMMETRY open_mismatch=%d level_mismatch=%d crystal_mismatch=%d" % [solid, lvl, cr])


func _row() -> String:
	var army := [0, 0]
	var harv := [0, 0]
	var kinds := [{}, {}]
	for u in G.units:
		if not u.alive or u.team < 0 or u.team > 1:
			continue
		if u.kind == "harvester":
			harv[u.team] += 1
		elif u.weapon != "":
			army[u.team] += 1
			kinds[u.team][u.kind] = kinds[u.team].get(u.kind, 0) + 1
	var parts: Array = ["%d" % int(G.time)]
	parts.append("%d" % G.money[0])
	parts.append("%d" % G.money[1])
	parts.append("%d" % army[0])
	parts.append("%d" % army[1])
	parts.append("%d" % harv[0])
	parts.append("%d" % harv[1])
	parts.append("%d" % G.count_buildings(0, "", false))
	parts.append("%d" % G.count_buildings(1, "", false))
	parts.append("%d" % G.lost[0])
	parts.append("%d" % G.lost[1])
	parts.append(_kind_str(kinds[0]))
	parts.append(_kind_str(kinds[1]))
	return "\t".join(parts)


func _kind_str(d: Dictionary) -> String:
	var keys := d.keys()
	keys.sort()
	var s: Array = []
	for k in keys:
		s.append("%s:%d" % [k, d[k]])
	return "|".join(s) if not s.is_empty() else "-"


## #92b lab columns: "humanity/integrity/care=total" per side, and the decisions that moved it ("key:points|..."). "off" unless asked.
func _cons(team: int) -> String:
	if not G.Conscience.enabled():
		return "off"
	var p: Dictionary = G.Conscience.parts[team]
	return "%d/%d/%d=%d" % [p["humanity"], p["integrity"], p["care"], G.Conscience.total(team)]


func _cons_keys(team: int) -> String:
	if not G.Conscience.enabled():
		return "off"
	var s: PackedStringArray = []
	for g in G.Conscience.grouped(team):
		s.append("%s:%d" % [g["key"], g["pts"]])
	return "|".join(s) if not s.is_empty() else "-"


## #93d lab columns: "left/over/close/rival/hesitated/refused" per side ("off" unless SHARDFALL_AIVAI_OFFICERCONSCIENCE=1).
## Hesitated and refused count squads alive at the end (a replaced officer's count is lost).
func _ofc(team: int) -> String:
	if not G.OfficerScript.conscience_on():
		return "off"
	var h := 0
	var r := 0
	for sq in G.squads[team]:
		h += sq.hesitations
		r += sq.refusals
	var pc: Array = G.Bonds.pair_counts(team)
	return "%d/%d/%d/%d/%d/%d" % [G.Defection.count[team], G.Defection.over_count[team], pc[0], pc[1], h, r]


func _finish() -> void:
	G.Conscience.finish()   # casualty lines (no-op when the lab switch is off)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var b0 := G.count_buildings(0, "", false)
	var b1 := G.count_buildings(1, "", false)
	var winner := "draw"
	if G.game_over:
		if b1 == 0 and b0 > 0:
			winner = "A"
		elif b0 == 0 and b1 > 0:
			winner = "B"
	var tl := FileAccess.open("%s/%s_timeline.tsv" % [out_dir, name_], FileAccess.WRITE)
	tl.store_string(KINDS_HEADER + "\n" + "\n".join(rows) + "\n")
	tl.close()
	var sm := FileAccess.open("%s/%s_summary.tsv" % [out_dir, name_], FileAccess.WRITE)
	sm.store_string("name\twinner\tgame_s\tfirst_loss_s\tlost_a\tlost_b\tbld_a\tbld_b\tgeneral_a\tgeneral_b\tillness_a\tillness_b\tspread_a\tspread_b\tsurprise_a\tsurprise_b\tcons_a\tcons_b\tcons_keys_a\tcons_keys_b\tofc_a\tofc_b\n")
	sm.store_string("%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\n" % [name_, winner, int(G.time),
			int(first_loss_t), G.lost[0], G.lost[1], b0, b1,
			_env("AI_A_TYPE", "none"), _env("AI_B_TYPE", "none"),
			Illness.count[0], Illness.count[1], Illness.spread_count[0], Illness.spread_count[1],
			Surprise.count.get(0, 0), Surprise.count.get(1, 0),
			_cons(0), _cons(1), _cons_keys(0), _cons_keys(1), _ofc(0), _ofc(1)])
	sm.close()
	# Job change #88 slice 5: the same recap markdown as a normal game, next to the CSVs (feature switch "recap").
	if Features.on("recap"):
		var rf := FileAccess.open("%s/%s_recap.md" % [out_dir, name_], FileAccess.WRITE)
		if rf != null:
			rf.store_string(G.Recap.markdown(winner))
			rf.close()
	print("AIVAI RESULT %s winner=%s game_s=%d lost=%s" % [name_, winner, int(G.time), str(G.lost)])
