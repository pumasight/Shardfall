# Shardfall - GPL-3.0-or-later
extends RefCounted
## Game recap, slice 1 (Job change #88): a timeline of what happened and when, written at game end.
## It only RECORDS (no RNG draws, no effect on the sim), so determinism tests stay the same.
## Slice 1 records random events (#85), weather changes and the end of the game.
## Files go to user://recaps/ (the game cannot write into the job folder).

static var seed_label := ""   # the seed used for this game, or "random"
static var entries: Array = []  # {t: float, kind: String, who: String, text: String}


## Called when a game starts (g.gd reset). Reads SHARDFALL_SEED if set; otherwise a random id.
## Uses no gameplay RNG, so the sim is unchanged.
static func reset() -> void:
	var env := OS.get_environment("SHARDFALL_SEED")
	seed_label = env if env != "" else "random-%d" % (Time.get_ticks_usec() % 1000000)
	entries = []


## Record one timeline entry. who = "you", "enemy" or "both".
static func note(kind: String, who: String, text: String) -> void:
	entries.append({"t": G.time, "kind": kind, "who": who, "text": text})


static func _clock(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]


## Plain-text recap as Markdown (the same text goes to the file and to test output).
static func markdown(result: String) -> String:
	var lines: PackedStringArray = []
	lines.append("# Shardfall recap")
	lines.append("")
	lines.append("- Seed: %s" % seed_label)
	lines.append("- Result: %s at %s" % [result, _clock(G.time)])
	lines.append("- Losses: you %d, enemy %d" % [G.lost[0], G.lost[1]])
	lines.append("")
	lines.append("## Timeline")
	if entries.is_empty():
		lines.append("- Nothing unusual happened.")
	for e in entries:
		lines.append("- %s [%s] %s (%s)" % [_clock(e.t), e.kind, e.text, e.who])
	lines.append("")
	lines.append("## Why it went this way")
	lines.append("- %s" % _why(result))
	return "\n".join(lines) + "\n"


## Rule-based one-liner: no AI call. Counts what the timeline shows.
static func _why(result: String) -> String:
	var events := 0
	var weather := 0
	for e in entries:
		if e.kind == "event":
			events += 1
		elif e.kind == "weather":
			weather += 1
	return "%s with %d random events and %d weather changes on the map." % [result, events, weather]


## Write the recap file and return its path ("" if the write failed).
static func export(result: String) -> String:
	DirAccess.make_dir_recursive_absolute("user://recaps")
	var path := "user://recaps/recap-%s-%s.md" % [seed_label, Time.get_date_string_from_system()]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(markdown(result))
	return ProjectSettings.globalize_path(path)
