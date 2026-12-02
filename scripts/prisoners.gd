# Shardfall - GPL-3.0-or-later
## Job change #90 prisoners, slice 1: surrender rules.
## Pure functions (no scene access) so the rules can be tested without a battle.
## A squad surrenders only when it is outnumbered, badly hurt and has no friends close by.
## The chance per check depends on the leader's authority (0 = most cautious, 2 = Bold).
## Job change #90 slice 3: the treatment policy (poor / fair / good) of the side that holds prisoners.
## Surrender is automatic (no prompt): the amendment of #90 says the player makes no call here.
extends RefCounted

const SURRENDER_CHANCE := [0.35, 0.15, 0.04]  # per check, by squad authority 0..2
const MIN_FOES_RATIO := 2.0      # foes must be at least this many times the squad's members
const MAX_HP_SHARE := 0.4        # squad HP share below which it may give up
const FRIENDS_RANGE := 20.0      # m: friendly units outside the squad within this range mean help is near
const MAX_FRIENDS := 1           # more than this many friends nearby = no surrender
# One-use units, spies and bombers never surrender (they would be a free intel leak or a wasted bomb).
const NO_SURRENDER_KINDS := ["bomber", "spy", "lure"]


## True when the squad is in a state where it may surrender (before the chance roll).
static func can_surrender(members: int, foes: int, hp_share: float, friends_near: int) -> bool:
	if members <= 0:
		return false
	if float(foes) < MIN_FOES_RATIO * float(members):
		return false
	return hp_share < MAX_HP_SHARE and friends_near <= MAX_FRIENDS


## The seeded roll: r is a random number in [0, 1) from the game RNG.
## `scale` is the treatment policy effect of the side the squad would surrender to (1.0 = Fair).
static func surrenders(authority: int, r: float, scale := 1.0) -> bool:
	var chance: float = SURRENDER_CHANCE[clampi(authority, 0, SURRENDER_CHANCE.size() - 1)] * scale
	return r < chance


## True when this unit kind may never surrender.
static func kind_may_surrender(kind: String) -> bool:
	return not (kind in NO_SURRENDER_KINDS)


## Job change #90 slice 2: holding. Accepted prisoners leave the map and are held in buildings listed here.
## The Command Center holds 3. A Prison Compound can be added later as one more line (kind -> capacity).
const HOLD_CAPACITY := {"hq": 3}
const UPKEEP_PER_SEC := 0.1      # credits per held prisoner per second (food and guards, 6 per minute)
static var held := [0, 0]        # prisoners held per team
static var upkeep_owed := [0.0, 0.0]   # fractional upkeep carried between ticks

## Job change #90 slice 3: how a side treats the prisoners it holds. One choice per side, Fair by default.
## upkeep: multiplier on upkeep. surrender: multiplier on how willing the OTHER side is to surrender to it.
const POLICY_EFFECTS := {
	"poor": {"upkeep": 0.5, "surrender": 0.7},   # cheap and harsh: enemies fight harder
	"fair": {"upkeep": 1.0, "surrender": 1.0},   # by the rules (baseline)
	"good": {"upkeep": 1.6, "surrender": 1.4},   # humane and costly: enemies give up more easily
}
static var policy := ["fair", "fair"]   # treatment policy per team


static func reset() -> void:
	held = [0, 0]
	upkeep_owed = [0.0, 0.0]
	policy = ["fair", "fair"]


## Sets a team's treatment policy. False (and no change) for an unknown name.
static func set_policy(team: int, name: String) -> bool:
	if not POLICY_EFFECTS.has(name):
		return false
	policy[team] = name
	return true


## Job change #90 slice 3b: the policy key cycles poor -> fair -> good -> poor and returns the new name.
static func cycle_policy(team: int) -> String:
	var order := ["poor", "fair", "good"]
	var next: String = order[(order.find(policy[team]) + 1) % order.size()]
	set_policy(team, next)
	return next


## One-line trade-off shown when the policy changes.
static func policy_note(name: String) -> String:
	match name:
		"poor":
			return "Poor treatment: prisoners cost less, enemies fight harder"
		"good":
			return "Good treatment: prisoners cost more, enemies surrender more easily"
	return "Fair treatment: the rules as they are"


## Surrender willingness multiplier for squads of the OTHER side, set by `holder`'s policy.
static func surrender_scale(holder: int) -> float:
	return float(POLICY_EFFECTS[policy[holder]]["surrender"])


## Free places left in a holding capacity, never negative.
static func room(capacity: int, already: int) -> int:
	return maxi(0, capacity - already)


## Credits this team pays for its held prisoners over `delta` seconds (whole credits; the rest is kept).
static func upkeep_tick(team: int, delta: float) -> int:
	upkeep_owed[team] += float(held[team]) * UPKEEP_PER_SEC * upkeep_scale(team) * delta
	var due := int(upkeep_owed[team])
	upkeep_owed[team] -= float(due)
	return due


## Upkeep multiplier for a team's treatment policy.
static func upkeep_scale(team: int) -> float:
	return float(POLICY_EFFECTS[policy[team]]["upkeep"])
