# Shardfall - GPL-3.0-or-later
extends RefCounted
## Change #55 step 1: bunker slots. Each side may place ONE bunker per game phase, at most 3 per level.
## The game is cut into PHASES equal parts of the level's par time (skirmish uses DEFAULT_PAR_MIN).
## A destroyed bunker keeps its slot used; a slot not used in its phase is lost (no carry-over).
## The slot state lives in G.bunker_used (reset per game); this file only holds the phase rules.

const PHASES := 3
const DEFAULT_PAR_MIN := 15.0


static func phase_at(t: float, par_min: float) -> int:
	var span := maxf(1.0, par_min * 60.0 / PHASES)
	return clampi(int(t / span), 0, PHASES - 1)


static func phase_name(p: int) -> String:
	return ["Beginning", "Midgame", "Endgame"][clampi(p, 0, PHASES - 1)]
