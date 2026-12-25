# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=perf (job #97 part 4): a seeded 120 s game with 40 units per side.
## Measures the wall-clock time per frame (see _work_ms) and fails above the budget below. Results go to user://perf_history.txt
## (one line per run) so the next run can flag a regression of more than 20% against the last one.
extends RefCounted

const GAME_SECONDS := 120.0      # game time to run (G.time)
const WARMUP_FRAMES := 60        # first frames are start-up noise, not measured
const UNITS_PER_SIDE := 40
const BUDGET_AVG_MS := 16.7      # average frame time must stay under 60 fps
const BUDGET_WORST_MS := 50.0    # a frame over this is a visible hitch
const HITCH_LIMIT := 0.01        # at most 1% of frames may be hitches (one stall must not fail the run)
const REGRESS_LIMIT := 0.20      # flag when the average is more than 20% worse than the last run
const HISTORY := "user://perf_history.txt"

var main = null
var frames := []                 # work time per frame in ms, after warm-up
var frame_no := 0
var prev_us := 0
var spawned := false
var last_line := ""


func _init(m) -> void:
	main = m


## Called once per frame by main.gd. Returns true when the run is finished (main.gd then quits).
func step() -> bool:
	frame_no += 1
	if not spawned:
		_spawn_armies()
		spawned = true
	else:
		var ms := _work_ms()
		if frame_no > WARMUP_FRAMES:
			frames.append(ms)
	if G.time < GAME_SECONDS:
		return false
	_report()
	return true


## Wall-clock time since the last call, in ms. Run with --fixed-fps 60 so frames are not paced and the gap is the
## real CPU cost (no drawing). The engine's TIME_PROCESS monitors are not used: they report the slowest frame of
## each second, which made the average read about ten times too high.
func _work_ms() -> float:
	var now := Time.get_ticks_usec()
	var ms := (now - prev_us) / 1000.0
	prev_us = now
	return ms


func _spawn_armies() -> void:
	# Two blocks of mixed units facing each other across the middle, then attack-move: a real fight, not idle units.
	for i in UNITS_PER_SIDE:
		var kind := "tank" if i % 4 == 0 else "trooper"
		var col := i % 8
		var row := i / 8
		var p = main.spawn_unit(kind, G.PLAYER, Vector3(70.0 + col * 2.5, 0.0, 110.0 + row * 2.5))
		var e = main.spawn_unit(kind, G.ENEMY, Vector3(120.0 + col * 2.5, 0.0, 80.0 + row * 2.5))
		if p != null:
			p.cmd_amove(Vector3(120.0, 0.0, 85.0))
		if e != null:
			e.cmd_amove(Vector3(70.0, 0.0, 115.0))


func _report() -> void:
	var n := frames.size()
	var sum: float = 0.0
	var worst: float = 0.0
	for ms: float in frames:
		sum += ms
		worst = maxf(worst, ms)
	var avg: float = sum / float(maxi(n, 1))
	var alive_p := _alive(G.PLAYER)
	var alive_e := _alive(G.ENEMY)
	var prev := _last_avg()
	var hitches := 0
	for ms: float in frames:
		if ms > BUDGET_WORST_MS:
			hitches += 1
	var regress: bool = prev > 0.0 and avg > prev * (1.0 + REGRESS_LIMIT)
	var ok: bool = avg <= BUDGET_AVG_MS and float(hitches) <= HITCH_LIMIT * n and not regress
	last_line = "PERF %s frames=%d avg=%.2fms worst=%.1fms hitches=%d budget=%.1fms prev=%.2fms regress=%s units=%d/%d" % [
		"PASS" if ok else "FAIL", n, avg, worst, hitches, BUDGET_AVG_MS, prev, str(regress), alive_p, alive_e]
	print(last_line)
	var f := FileAccess.open(HISTORY, FileAccess.READ_WRITE if FileAccess.file_exists(HISTORY) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%s avg=%.3f worst=%.2f frames=%d" % [Time.get_datetime_string_from_system(), avg, worst, n])
		f.close()


func _alive(team: int) -> int:
	var c := 0
	for u in G.units:
		if u.team == team and u.alive:
			c += 1
	return c


## Last recorded average in ms (0 when there is no history yet).
func _last_avg() -> float:
	if not FileAccess.file_exists(HISTORY):
		return 0.0
	var lines := FileAccess.get_file_as_string(HISTORY).strip_edges().split("\n")
	var last: String = lines[lines.size() - 1]
	var idx: int = last.find("avg=")
	if idx < 0:
		return 0.0
	return float(last.substr(idx + 4).get_slice(" ", 0))
