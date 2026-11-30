
## Session 85: cell-level mirror check (static, no game run)
Method: `cell = floor(world / 2)` (G.CELL = 2 m, N = 96). Mirror of a cell should be N-1-c = 95-c. Checked the constants in `scripts/main.gd`. No game run, no settings changed, no Ollama.

- Field centres (`_make_map`, the 4 patches): 4 of 4 mirror pairs are off by ONE cell (2 m) on both axes. Example: field (64,146) is cell (32,73); its mirror `cell_of(MAP - f)` = (64,23), but N-1-c = (63,22). The cause: the field centres sit on cell edges (even coordinates), so the point mirror lands on a cell boundary. The centre field (96,96) is the same case (48,48 vs 47,47).
- Bases: `PLAYER_BASE` (34,152) = cell (17,76). Its exact mirror would be (78,19). `ENEMY_BASE` (160,40) = cell (80,20). So the enemy base sits 2 cells (4 m) further out on x and 1 cell on y than an exact mirror.
- Rocks and woods are mirrored from the same random point (`_cluster` with `-off`), so they are exact (only exact-boundary points would be off, and the random floats avoid that).

What this means for the team-B edge:
- Distances to each side's own base (cells, from the constants above): player-side fields 15.3 / 26.2 / 39.6 / 41.8; enemy-side fields 16.3 / 26.3 / 40.6 / 42.5. The enemy side is about 0.5-1 cell FARTHER from its own fields on every patch. So the geometry favours team A slightly, not B.
- Conclusion: the field and base offsets are real but are NOT the cause of B's edge. Team B still wins 9 of 9 decided games (session 84), against a geometry that is slightly worse for B. That points to a code asymmetry (a rule or a lookup that treats the two sides differently), not to the map.

Not fixed (normal map, needs Tim's OK): move the enemy base to (158,40) and offset the field centres by 1 m (e.g. (65,147)) so they land on cell centres. The lab could use the mirror cell N-1-c directly. Expected effect on the B edge: small, because the geometry is already slightly against B.

Next check (cheapest first): grep the team-specific branches that could favour B. Candidates: `scripts/ai.gd` lines 342-349 and 397 (`b.team == O` / `u.team == O` loops), `scripts/building.gd` 188 (`G.find_enemy(... team == G.PLAYER)`), `scripts/g.gd` 703-742 (kill/credit and squad code keyed on PLAYER), and anything where the tick order or the "first team" index picks a default. Check whether any path gives team B an extra look-up or a faster target pick.
