# Cards, officer identity and unit upgrades (design, job #192)

Status: DESIGN ONLY. No game code was written. Nothing here is built until Tim approves a stage.
Mock-ups: `docs/design/mockups/*.png` (made by `mockup.gd`), one-page summary: `docs/design/summary.html`.

## One-page summary

| Stage | What Tim gets | Size | Needs |
|---|---|---|---|
| A. Unit card | Click a unit or squad: a card with rank, kills, battles, officer + trait, morale, strengths, orders and reinforcement status. Display only. | S | nothing new |
| B. Officer identity + perks + carry-over | Each officer is a person: name, trait, blurb, a perk at Sergeant / Captain / Commander, a service record. Officers survive between campaign missions; the briefing lets you choose who leads which squad. A roll of honour for the dead. | L | A (shares the card code) |
| C. Unit upgrades | 7 unit classes x 3 exclusive upgrades that change HOW a unit plays. Bought with crystals. Both teams buy by the same rules. | M-L | none, but best after B |
| Future: ability-card deck | A separate side game. Not designed here (notes only). | - | B and C |

Recommended order: **A -> B -> C.** A is cheap and proves the card plumbing. B is the part Tim asked for. C is independent, so it can move.

Core rules for all stages:
- Same rules for both teams. The AI is only another source of commands (`G.issue`).
- No new RNG draws. Officer identity comes from the officer's number (as `officer.gd` does now); skirmish officers come from the existing sim stream at game start only.
- All new state is plain numbers/strings in the unit/squad record, saved in the save file and hashed, so replays and `saveloadcont` stay exact.
- UI: cards go through `panel_layout.gd` (drag, fold, dock). Steady colours. No flashing, no pulsing, no blinking.
- Build with the feature-module pattern: one `scripts/<feature>.gd`, one `Features` registry entry, one `scripts/tests/<mode>_test.gd`, one manifest line. (`docs/MODULES.md` does not exist yet: #189c step 6 has not run. Until then follow the pattern in `rank.gd` + `tests/manifest.json`; rename when MODULES.md lands.)

---

## 1. Unit card (stage A)

**What it is.** A roster-style card for the current selection. One unit: its own card. A squad or mixed selection: the squad summary on top, one compact row per unit type below.

**Fields (all already exist in state, nothing new is stored):**
- Name and class, rank line (`Rank: Sergeant - 6 battles, 9 kills`, from `rank.gd`), pips.
- HP bar, morale word (Fired up / Steady / Shaken / Routing, from `morale.gd`).
- Role strengths: "Strong vs / Weak vs", from the `hint` text in `G.UNITS` (split in two lines).
- Officer and trait (from the squad record), and "leader of Alpha".
- Orders and post status: current post gold, the rest grey (from `orders_list.gd`, #187). "Holding", "Retreating", "On guard of H2".
- Reinforcement status (#188): "Alpha 5/8, Bravo is sending 2".
- Upgrade line (only after stage C).

**Fit with the layout system.** One new card title ("UNIT") registered with `panel_layout.register`, default dock under the selection panel, hideable like the others. No new overlap rules; `nooverlap` and `helpsync` must list it (help text one line, under 140 chars).

**Tests.** `unitcard`: select a unit, card shows the right rank/officer/post; selection change updates; card in layout list; `panelcards`, `nooverlap`, `helpsync` stay green. **Saves/replay:** none (pure display). **AI parity:** n/a. **UI cost:** one card refresh at 4 Hz, not per frame (lesson from #194). **Risk:** low. **Size:** S.

---

## 2. Officer identity card, perks, carry-over (stage B)

### 2.1 The card
Name + callsign, rank, the one trait (one of the 10 in `officer.gd`), a one-line blurb in the game's voice, confidence and trust bars (as now), three perks (earned grey -> lit), service record (missions, battles, kills, losses, decorations), and the Praise / Encourage / Reprimand buttons exactly as they work today (same cooldown, same effects). It extends the existing OFFICER card (`squadpanel.gd`) rather than adding a second one: tabs "Orders" and "Identity" on the same card.

### 2.2 Perks (one per rank step; changes behaviour, not flat %)
Rank thresholds stay as in `rank.gd`. The officer's own rank (the squad leader's) unlocks the perk for HIS squad. Numbers are first guesses for Tim to tune (all in one table at the top of the perk script).

| Trait | Sergeant | Captain | Commander |
|---|---|---|---|
| Bold | Squad advances 10% faster when attack-moving | Counter-attacks a squad that just lost a member | First volley after a charge +20% damage |
| Careful | Retreats at a higher HP line but loses fewer units on the way (-20% damage while falling back) | Picks the safer of two paths (avoids mines/known fire) | Wounded recover to the line after a short rest |
| Stubborn | Holds a post even when ordered back, but at half the usual delay penalty | Dug-in squad -15% damage taken while on Hold | Never routs while on Hold |
| Loyal | Obeys orders with no delay even at low trust | Hurt units keep following a Guard order | Orders to this squad cost no trust when they fail |
| Proud | Rebuke resentment fades twice as fast | Praise gives double confidence | Squad morale +3 when the officer is praised |
| Anxious | Asks for help earlier (reinforcement mission starts sooner) | Encourage lifts confidence twice as much | Calms the squad: no panic spread to neighbours |
| Cunning | Cover bonus: members in cover take -15% damage | Finds a flank path when attack-moving a held position | First shot from cover +25% damage |
| Reckless | Chases a fleeing target 50% further | Kill credit counts 25% more toward rank | Squad ignores the first morale hit of a fight |
| Steady | No morale shock when a squad member dies | No morale shock when the officer dies | Squad morale decays toward Steady faster |
| Ambitious | Volunteers: gets the harder orders first and works harder (+5% fire rate on Strike) | Resents being passed over less | Promotes faster: +20% rank points |

Rule: a perk may only use things the sim already has (cover, retreat line, morale, rank points, orders list). If a perk needs a new mechanic, drop it and pick another. Each perk gets a test row in `perks`.

### 2.3 Service record and decorations
Per officer: `missions`, `battles`, `kills`, `losses` (members lost under him), `medals` (list of short strings). Medals are plain milestones, awarded by rules, never random: "Held a post 60 s under fire", "No man lost in a mission", "Destroyed a sensor/mortar group", "Survived 3 missions". Displayed in the card, copied to the roll of honour on death.

### 2.4 Carry-over between campaign missions
- **Roster** (not in the sim): a small list in `user://officers.json` inside the campaign progress file: number, name, trait, rank, confidence, trust, record, medals, status (active / reserve / fallen).
- On mission start the roster is loaded into the **level setup** as start state (so it is saved in the game save, hashed and replayed like any start condition). During the mission the sim owns it. At mission end (win) the survivors are written back.
- **Survivors become veterans**: officer keeps rank, trait, record. Trust and confidence drift 30% of the way back to 50 between missions (a fresh start, but memory of how you treated them remains).
- **A fallen officer is gone** for good: added to the roll of honour (name, mission, place, battles). A failed mission restart restores the roster as it was at mission start (no permanent loss for a restart).
- **Skirmish:** officers are generated fresh from the seeded sim stream at start, no roster, no carry-over, perks still apply.
- **Both teams:** the enemy general's officers use the same card data and perks, generated from the level seed at load. They are not carried over (enemy is rebuilt per mission).

### 2.5 Decisions (small taste choices, flagged for Tim)
- **Officers at mission start:** one per starting squad, at most 4; the roster holds up to 8 (the rest in reserve). Reason: matches how many squads the missions already start with, and a reserve gives the briefing a real choice.
- **Replacement:** when an officer falls, the highest-rank living member of his squad becomes an "acting officer": fresh record, the same trait roll from his number, a rattled period (existing behaviour). When a campaign mission starts with fewer officers than squads, the extra squads get fresh recruits (random trait from the number). The mission-start roster never has more squads than officers + recruits.
- **Praise / Encourage / Reprimand:** unchanged rules. Trust and confidence are now durable across missions, so rebukes carry a (small) price later. Commander reputation (fair/harsh) from the existing design stays per campaign.
- **Transfer request** (3 rebukes in 300 s): the officer leaves the squad and goes to **reserve** (still on the roster, pickable at the next briefing, with a "resents you" note until trust recovers), not killed. The next-ranked member leads.
- **Voice lines (#153) and the message log:** use `officer name + callsign` and a trait-specific line set (`Wren: "Holding."`). The perk firing shows no extra message except a short log line once per fight ("Wren's squad slips into cover").

### 2.6 Briefing screen
New step after the goal page in `brief_screen.gd` (campaign only): left = the mission's squads with their current officer, right = available officers + roll of honour (see mock-up 3). Click a squad, click an officer to assign. "Auto-assign" picks the highest-rank free officer for each squad. Enter starts. Display + one `G.issue` per assignment at mission start (so the choice is in the replay).

### 2.7 Saves, replay, AI parity, tests, risk
- **Saves:** squad record gets `officer_id`; roster fields in the save; `user://officers.json` is outside the sim. Old saves load with defaults (officer from the squad's number, as now).
- **Replay:** assignment commands go through `G.issue` (type "assign_officer"); roster is part of the level start state.
- **AI parity:** same perks table; enemy squads get officers from `officer_name(n)`. No cheats.
- **UI cost:** identity tab refresh at 4 Hz. Briefing: one-time build.
- **Tests:** `officercard` (identity tab, blurb, perks lit by rank), `perks` (each of the 30 perks has a measurable effect in a scripted fight), `rosterlife` (carry-over, fallen gone, restart restores, transfer goes to reserve), `briefingofficer` (assign, auto-assign, Enter), plus `saveloadcont` hash change documented, `replay`.
- **Risk:** medium-high: persistence + replay start state is the delicate part; perks interact with morale and cover. **Size:** L (best split into B1 card+blurb+record, B2 perks, B3 roster+briefing, one session each).

---

## 3. Unit upgrades (stage C)

### 3.1 Shape
Seven classes, **three exclusive choices per class (one tier)**: pick one per unit, it cannot be swapped. Each changes HOW the unit plays. A second tier (as drawn in mock-up 4) is optional and NOT proposed for the first build.

| Class | Upgrade 1 | Upgrade 2 | Upgrade 3 |
|---|---|---|---|
| Infantry (trooper/rocket) | Anti-tank rockets: trooper gets one rocket per fight | Entrenching tool: stands still 3 s = cover, -20% damage | Medkit: heals itself slowly out of combat |
| Tank | Smoke launcher: one cloud blocks line of sight | Reactive armour: first rocket hit each fight halved | Sensor mast: +40% sight, reveals mines |
| Harvester | Armour plating: +50% HP, -15% speed | Fast unload: unloading time halved | Crystal scanner: shows richer fields, picks the best |
| Artillery (mortar) | Spotter link: fires at anything a friendly sensor sees | Smoke shell: slows enemies in the blast | Fast limber: packs up in half the time |
| Sniper | Camo cloak: hidden until it fires | Bipod: range +20% when still | Spotter's eye: marks a target for +15% damage from others |
| Medic | Stim pack: one heal burst per fight | Field hardening: heals vehicles at half rate | Smoke grenade: covers the retreat of a squad |
| Scout | Quiet boots: smaller detection radius | Flare: reveals an area for 8 s once | Fast legs: +30% speed, flees earlier |

Rule: every upgrade has a counter (hint in the tooltip, as in `G.UNITS` hints) and none changes cost-efficiency by more than "one small trade". Numbers are first guesses.

### 3.2 Buying
- Bought with **crystals**, at the building that makes the unit (Barracks tab for infantry, Factory tab for vehicles). No new Workshop model for the first build (decision for Tim: a dedicated Workshop is nicer but needs art).
- Price: 25-40% of the unit's cost, time 6-10 s (the unit is busy, stays put). **Per unit** by default; "whole squad" button buys for all members at the sum (no bulk discount).
- Persists for the mission; dies with the unit.
- **Carry-over (recommendation, option C of three):** (A) none; (B) units carry, which needs a full unit roster in `user://` and heavy persistence; (C) **"doctrine unlock":** an upgrade you bought and used in a won mission becomes unlocked for the rest of the campaign and costs half. Why C: no unit persistence (cheap, deterministic), rewards play, and keeps new missions from starting with everything.

### 3.3 The enemy buys upgrades the same way
The AI issues the same buy command through `G.issue`, same price, same checks. Choice from a small table: by general type (Methodical buys Entrenching tool and Reactive armour, Brash buys Anti-tank rockets and Fast legs, Trickster buys Smoke and Camo), by intelligence (low roll: random pick, may skip), and only when credits stay above a reserve. No free upgrades.

### 3.4 Saves, replay, AI parity, tests, risk
- **Saves:** unit gets `up` (class tier choice, 0 = none, 1-3). Serialised with the unit.
- **Replay:** buy command "upgrade" through `G.issue`; effects are plain multipliers/flags read by the existing systems.
- **UI cost:** upgrade picker is a tab of the building card, built when opened.
- **Tests:** `upgrades` (each of the 21 changes the unit as stated), `upgradebuy` (cost, exclusive, can't rebuy, squad buy), `upgradeai` (enemy buys, same price), `saveloadcont`, `replay`.
- **Risk:** medium (touches combat numbers, tank smoke needs a line-of-sight rule). Start with the 10 easiest (those that map to existing flags) and add the rest. **Size:** M-L.

---

## 4. Future side game: ability-card deck (notes only, NOT designed)
Tim likes it, much later, as a separate side game. How it could reuse this work:
- An officer card could be a "hero card" in the deck: its trait and perks become the card's powers.
- Upgrades are already exclusive, small, named choices: each becomes a card you slot, with the same costs and effects.
- The roster and the roll of honour already give a deck-like collection that persists between missions.
- Same `G.issue` commands, so a card play is just another command source (replays and the AI work for free).
- Keep the card data in one table per card with a name, cost and effect id, so the side game can read it without touching the sim rules.
Nothing else is decided.

---

## 5. Build order, per stage (summary)

| Stage | Saves / replays | AI parity | UI cost | Tests | Risk | Size |
|---|---|---|---|---|---|---|
| A unit card | none | n/a | one card at 4 Hz | unitcard, nooverlap, helpsync | low | S |
| B1 officer card + blurb + record | record in squad save | same table | one tab | officercard | low-med | M |
| B2 perks | perk flags read by morale/cover/retreat | same table | none | perks | med | M |
| B3 roster + briefing | roster in save + user://; assign command | enemy officers from seed | briefing screen | rosterlife, briefingofficer | med-high | L |
| C upgrades | `up` on units; buy command | AI buy table | building tab | upgrades, upgradebuy, upgradeai | med | M-L |

Each of these is queued as a `[?]` item (needs Tim's go). Order is a recommendation only.

## 6. Open questions for Tim
1. **Officers per mission:** up to 4 at start, roster of 8 (reserve): OK, or fewer for a tighter story?
2. **Perk strength:** perks are meant to be "small but felt" (about 10-25%). Stronger (so players pick officers by perk) or weaker?
3. **Perks per rank:** three (Sergeant, Captain, Commander) as asked, or give the officer one perk at Private as well?
4. **Fallen officers:** gone for good with a roll of honour (proposed), or "wounded, back after one mission" for the first campaign missions?
5. **Upgrade tiers:** one tier of three (proposed) or two (as in the mock-up)?
6. **Upgrade costs and where bought:** 25-40% of unit cost at the Barracks/Factory (proposed), or a separate Workshop building (needs art)?
7. **Carry-over of upgrades:** option C (half-price unlock after use, proposed), A (none) or B (units carry)?
8. **Medals:** a few rule-based medals (proposed), or none for now?
9. **Trust carry-over:** drift 30% toward 50 per mission (proposed); fine?
10. **Build order:** A -> B -> C (recommended), or upgrades first?
