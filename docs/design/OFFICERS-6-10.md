# Officers 6-10 run themselves by battle state (design, approved by Tim 2026-12-26)

> Changed by Tim, 2026-12-26: officers 1-3 wait for you and 4-10 choose their own jobs, because armies are too small
> to reach a sixth officer. Read "1-5" as 1-3 and "6-10" as 4-10 below.

## Why
Five squads is about what one player can steer. The rest should look after themselves without micromanagement.

## Behaviour
Player team only, under the existing `officers_lead` feature (off, or autopilot: nothing changes).
A squad's number is its place in `G.squads[team]` (creation order). A refilled squad keeps its number.

**Officers 1-5:** wait at their post: with no orders the biggest squad guards the Command Center, the next a harvester, the rest the base. They take no other job on their own. They still go to help when the
base is attacked, then return (hill guards stay on their hill). A role or order the player gave is kept.

**Officers 6-10:** get a job from the state of the battle. First match wins:

| State | Job |
|---|---|
| Enemy on one of our buildings | Defend that side |
| A harvester was hit recently | Escort it |
| Visible enemy army clearly larger than ours | Hold high ground near home, else a second line in front of the base |
| Otherwise | Forward post between home and the nearest known enemy building |

- They march there.
- One message says who went where and why.
- A player order makes the squad the player's, as today; Enter hands it back.
- They never attack on their own.

## Builder's calls (change any of these)
- "Recently" 15 s; "clearly larger" 1.25x; forward post 40% of the way, on high ground if one is near.
- A state must last 10 s before a squad is moved for it (an attack on the base acts at once), and a squad
  moves at most once a minute.
- Enemy strength counts only what the player can see, so officers give nothing away through the fog.

- One squad escorts each harvester that was hit; the others go to the next rule.
- Neighbouring squads stand 16 m apart, and no two take the same hill.
- A forward post moves on when the nearest known enemy building changes (by more than 30 m).
- Mortar and sniper squads, and lone men, get no automatic job.
- A squad called to the base finishes that before its own job.
- A harvester under fire is answered at once; the 10 s and one-minute limits do not apply.
- A squad the player sent does not stop to hold when it meets the enemy.
- A plain move means stay there. After an attack or attack-move the squad goes back to its post.
- An order to one man takes only him. An order to the officer, or to most of the men, takes the squad.

## Not doing
No change to the enemy AI, the promotion rules, the 10-officer cap, or who may attack.

## Approaches considered
1. **State-based jobs for 6-10 (chosen).** Adapts to the battle; adds a small rule table.
2. Only fill whichever role no squad has (today's behaviour). No new code, but ignores how the battle is going.
3. Let 1-5 keep running themselves as well. Less to manage, but the player has no squads that stay put.

## Must still hold
Replays match, saves reload with the same officer numbers and jobs, all `tools/check.sh` modes pass.
