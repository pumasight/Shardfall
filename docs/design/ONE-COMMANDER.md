# One commander (trial, approved by Tim 2026-12-30)

Tim, after a 16-minute game with 16 orders: "the commanders seem to not really be a factor, i cant control more than one,
so perhaps only 1 commander and the rest are just automated."

Switch `one_commander` (F4), off by default until Tim has played it both ways. Start: `tools/play_one_commander.sh`.
If he likes it, it replaces "officers 1-3 wait for you" (UNIFIED-RULES, OFFICERS-6-10).

## Rules
- The first squad is the player's and does only what he says. If it is wiped out, the next squad is his.
- All others run themselves. One guards the base; from three squads on, one stays with the harvesters. The rest escort
  a harvester that was hit, take high ground when outnumbered, or hold a forward post.
- They still never start an attack. When the commander attacks, squads within 45 m join, also those he passes on the way.
  Base and harvester guards stay. A plain move, or 8 quiet seconds, ends it and they go back to their work.
- With the supply bar on, a squad below 30% goes home in a lull, refills and returns. The player's own squad is only
  warned. The enemy's idle squads do the same.
- The player can order any squad. After a move it runs itself again when idle for 30 s. Hold, patrol, guard and Enter
  are standing orders and stay.

Code: `scripts/one_commander.gd`, posts in `officers_auto.gd`. Test: `onecommander`. The numbers are starting guesses.
Not saved: an attack in progress. After loading, joined squads find new work.

## Automatic turrets (switch `auto_turrets`, trial, Tim 2026-12-30)
Engineers build Gun Turrets and Popup Turrets, kept about even, at most 6 with the player's own. One at a time, 45 s
apart, only with 600 credits left over and power to spare. Place: where the base was hit in the last 2 minutes, the way
the enemy comes, the refineries; the least covered first. Normal prices and building rules; the way out stays open.
Player's side only: the enemy already has its own building plan. Code: `scripts/auto_turrets.gd`. Test: `autoturrets`.
