# Shardfall - GPL-3.0-or-later
extends RefCounted
## War fatigue (Job change #67, spec SPECS-65-67.md). After the midgame starts, each side's income slowly
## drifts down, so a long war grinds both armies to a halt and a stalemate is not free. The side that has lost
## more units drifts a little faster. A truce recovers some of it. Capped, so it never ends a game on its own.
## Team-neutral: the same numbers for the player and the AI (no cheats). Feature switch "fatigue" (default on).
## Tuning: change the constants below, then re-run the lab (draw rate must not rise).

const MID_START := 300.0       # game seconds before fatigue starts
const CAP := 0.15              # never more than 15% of income lost to fatigue
const BASE_PER_MIN := 0.01     # 1% of income lost per game minute
const LOSS_PER_MIN := 0.005    # extra drift for the side that lost more units (scaled by its share of losses)
const RECOVER_PER_MIN := 0.02  # income recovered per minute of truce

## Fraction of income lost to fatigue, per team (0.0 = none, CAP = the most).
static var level := [0.0, 0.0]
## Fractional income kept between calls (so 1-credit steps are not rounded away every time).
static var carry := [0.0, 0.0]


static func reset() -> void:
	level = [0.0, 0.0]
	carry = [0.0, 0.0]


## True if fatigue is in play in this game.
static func on() -> bool:
	return G.Features.on("fatigue")


## Multiplier on income for a team: 1.0 = no fatigue.
static func factor(team: int) -> float:
	if not on():
		return 1.0
	return 1.0 - level[team]


## Whole-percent value for the HUD.
static func percent(team: int) -> int:
	return roundi(level[team] * 100.0)


## Whole credits from `amount` after fatigue. Keeps the fraction for the next call.
static func income(team: int, amount: float) -> int:
	carry[team] += amount * factor(team)
	var whole := int(carry[team])
	carry[team] -= whole
	return whole


static func tick(delta: float) -> void:
	if not on():
		return
	var minutes := delta / 60.0
	for team in 2:
		if G.Truce.active:
			level[team] = maxf(0.0, level[team] - RECOVER_PER_MIN * minutes)
		elif G.time >= MID_START:
			var drift := BASE_PER_MIN + LOSS_PER_MIN * _loss_share(team)
			level[team] = minf(CAP, level[team] + drift * minutes)


## 0..1: how much more of the losses this team took (0 when it lost fewer than the other side or none at all).
static func _loss_share(team: int) -> float:
	var mine: int = G.lost[team]
	var theirs: int = G.lost[1 - team]
	var total := mine + theirs
	if total <= 0:
		return 0.0
	return clampf(float(mine - theirs) / float(total), 0.0, 1.0)
