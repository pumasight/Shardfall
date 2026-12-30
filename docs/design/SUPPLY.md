# Supply lines (design, 2026-12-26; revised the same day after an outside review)

> **2026-12-30, Tim: trucks are dropped; supply is the bar only (stage 1, built).** Everything below about the Supply
> House, trucks, supply roads, guards, crates and raids is kept as history, not as a plan. Why: SUPPLY-CHOICES.md, "Truck test".
> Open: squads must go home to refill by themselves, or the bar is the busywork this page warns about. Until that is
> settled the switch stays off by default.

## Why
"I must protect my supply line." An army far from home lives on the trucks that reach it. That makes roads and
bridges worth fighting over and lets a small force beat a big one by cutting it off.

**It has failed if** the player refills squads by hand, or never has to think about the line at all.

## How it plays
**Supply.** Every fighter carries supply, shown as one bar per squad (ammo, fuel and food in one).

| Doing | Supply |
|---|---|
| Fighting | drains fast: full to empty in about 90 s of steady firing |
| Marching | drains slowly: about 15 minutes |
| Standing still | no drain |
| Within 45 m of the Command Center | refills by itself |

Below 30% a squad is **low**: it fires 25% slower. At zero it is **out**: it fires 70% slower. Nobody slows down and
nobody dies of it, so a starved squad can always pull back.

**Supply House.** A new building, already standing at the start, the source of all trucks. One per side. It stands on
the side of the Command Center away from the refinery, so trucks and harvesters do not share a lane. Lose it and no
trucks run until it is rebuilt, which is only possible near the Command Center.

**Trucks.** The Supply House runs 3. They are unarmed and faster on roads. A lost truck is replaced after 60 s.
- A truck goes to the neediest squad below 60%, or to the one the player marked "supply first" at any level.
- It carries a fixed load (enough for about one full squad) and tops up every friendly fighter near the drop until
  the load is gone.
- It picks another squad if its own is dead, back at base or above 75%. If that squad is under heavy fire, it waits
  at a safe distance. It avoids places where a truck was hit in the last minute.

**Roads.** The game builds a road toward a squad's hold or forward post once trucks have made two trips there, and
mends it. It pays the normal road price, but only from credits above 500. No road? The truck drives across country,
slower. Working supply routes are drawn on the map and the mini map.

**Guards.** Guarding the trucks is a squad's job: one of officers 4-10 takes "guard the supply road" by himself, and
goes at once when a truck is hit. That beats a small raid; a real attack can wipe out guards and truck. Until there
is a fourth officer, up to 3 fighters without a squad ride along. The game never picks single men out of a squad.

**Crates.** A destroyed truck drops its load. The first squad of either side to reach it refills from it. After
90 s it is gone. A captured load never goes back to a base, so the winning side does not get richer from raids.

**Warnings,** each with its place on the map, and at most one of a kind (per squad) every 30 s: "Supply truck under
attack", "Supply road cut", and "Bravo is low on supply" only when no truck is on its way.

**The enemy** follows every rule above, with the same numbers.

## When
From level 5, "Hold the Line". Levels 1-4 stay as they are. A switch in Options turns it off for both sides.
Level 7 (Forest Road) suits ambushes; level 9 (Crossing the River) hangs on the bridge.

## Stages (each ends with Tim playing it)
1. **The bar:** drain, refill at base, low and out. Both sides.
2. **The line:** Supply House, trucks, automatic roads. Both sides.
3. **The fight:** guards, crates, warnings.
4. **A clever enemy:** it raids the player's line only after one of its own units has seen a truck or road; sends 1-2
   squads, 3-5 s late, when its own truck is hit; and pulls back to regroup when low with its truck lost.

The switch in Options stays off by default until stage 2, because without trucks a squad far from base runs dry.
Barriers and blown bridges come after this, as their own design.

## What the game already has
- Road planning, building, tree clearing, a speed bonus on roads and mud that slows them (`road_build.gd`, `weather.gd`).
- Automatic guards for harvesters (`harvester_guard.gd`) and safer harvester routes (`harvester_routing.gd`).
- A convoy lesson in the drills, with harvesters standing in for trucks (`drills.gd`).
- Officers 4-10, who take "guard the supply road" as one more job.

## Approaches considered
1. **Trucks on the map (chosen).** Can be seen, ambushed and captured. Most work, mainly in the enemy AI.
2. Supply by area: linked to base by road means supplied. Much simpler, but nothing to raid or capture.
3. Squads walk home to refill. Least work, but it is busywork and there is no line to protect.

## Builder's calls (change any of these)
- All numbers above are starting points, to be tuned by playing.
- Supply is stored per fighter and shown per squad, so loose men and the enemy need no special rules.
- Medics, scouts, spies and harvesters use no supply. Turrets and bunkers run on power, as now.
- No forward depots at first. They may be worth adding if long lines feel hopeless.

## Must hold
- Same choice every time: trucks, guards and crates use the game's own dice and break ties by unit order.
- Levels 5-9 can be won with supplies switched off.
- Replays match; saves keep supply, trucks and crates.
- Trucks never block harvesters or get stuck on each other.
- 200 v 200 stays without frames over 50 ms on the old PC.
- Test games between two AIs do not turn into stalemates.

## Decided by Tim (2026-12-26)
- Supplies start at level 5.
- The Supply House is already standing when a level starts, for both sides. If it is destroyed it can be rebuilt.

## From the outside review: left for Tim, not built
These would undo something Tim decided or remove something that exists.
- Any officer switchable between direct control and a standing order (assault, hold, patrol supply, raid), instead of
  the 1-5 / 6-10 split. Officer traits giving a small bonus in a fitting job.
- Fewer units (about 8-9 instead of 15), no day and night, rain and fog only on special levels.
- The supply bar from level 3 and trucks from level 4, instead of everything at level 5.
- Forward depots, if long lines turn into chasing alerts (after stage 3).
