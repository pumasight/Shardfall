# Shardfall

Shardfall is a small real-time strategy game made with Godot 4.7. You command a base, mine
crystals with harvesters, build an army and destroy the enemy base. It is inspired by the
classic RTS formula (harvest, build, push), with modern controls and extras such as
waypoints, squads, high ground, roads and an AI general.

You lead through officers. Officers 1-3 are yours to steer: without orders they guard the base. A squad you move
stays there; one you send to attack goes back to its post afterwards. Officers 4-10 choose their own jobs from how
the battle is going (escort, high ground, forward post) and never attack on their own. Order one and he is yours;
Enter hands him back.

Everything in the game (names, art, sounds, stat tables) is original or CC0. See
[License](#license).

## Run it

You need Godot 4.7 (the "Forward Plus" renderer is used).

```
godot --path .
```

Open the project in the Godot editor and press F5, or run the command above from this folder.
On a fresh clone run `godot --headless --import --path .` once first: `Unit` and `Building` are global script classes and the class cache (`.godot/`, not in git) must be built before the headless tests run.

A title screen opens first (New game, Continue, Skirmish, Options, Credits, Quit). It can be turned off in F4 ("Title screen at launch") or with `SHARDFALL_NO_TITLE=1`.
**Tactics drills:** under New game, below the campaign missions, the list has eleven short single missions (4-8 minutes each) that teach one warfare idea each: Hold the Gate (defend), Field Guard (defend the harvesters), Break the Outpost (attack), Strike Back (counterattack), Take the Hill (high ground), Tanks Alone (combined arms), Two to One (base under attack: two tanks per harvester), Push to the HQ, Safe Passage (escort duty) and Bring Them Home (cut-off company) and Hold the Bridge (river choke point, on the forest + river map). They are never locked, do not change the campaign order, show a one-time "idea" card on the briefing, and end with advice from your real losses. The code is `scripts/drills.gd`; `tools/check.sh` runs `drill101` to `drill111`.

**Campaign maps (#183):** missions 1-6 are desert, 7-8 forest, and from mission 9 ("Crossing the River") on the campaign uses the Forest + river map (bridge and ferry) by default. Each mission has a `"map"` value in `scripts/levels.gd` (`Levels.map_of`); a mission numbered 9 or more with no value gets the river. The mission-page "Mission map" button still overrides it per mission.

Campaign levels and the sandbox are chosen on the mission page (Skirmish on the title screen, or M in game).

## Controls

Press **F1** in the game to show or hide the full controls list. The short version:

| Input | Action |
|---|---|
| Left-click / drag | Select units (double-click: all units of that type) |
| Right-click | Move, attack, or send harvesters to crystals |
| Right-click a wreck | Harvesters salvage it for credits (also building rubble; F4 switch "Harvesters salvage scrap") |
| Right-click a plateau cliff with tanks/mortars selected | Shell the ridge (about 90 s with 3-4 tanks); when it falls a new way up opens. Kill the shelling units to stop it (F4 switch "Levelling ridges") |
| F, then left-click | Attack-move (fight anything on the way) |
| X | Stop |
| 1-9, 0 | Pick officer 1-10 and his squad (tap twice: go there); then Alt+1-5 gives his orders |
| ` (backtick) | Camera back to where it was before the last jump (alert click, Tab, H, idle, group, squad); again = forth |
| Page Down / Page Up | Select the next / previous squad and centre on it |
| WASD, arrows, screen edges | Scroll the camera |
| Print Screen | Screenshot (PNG in ~/Pictures/Shardfall) |
| Esc menu > Export last replay as movie | Plays the newest replay offscreen and saves an MP4 in ~/Videos/Shardfall (needs ffmpeg and xvfb-run; a few minutes) |
| End (or Esc menu > Report a problem) | Report a problem: type one line (optional), Enter saves a folder in ~/Documents/Shardfall Reports/<date-time>/ with the replay, messages, logs, settings, a picture and your note. The game never pauses for it. Nothing is sent anywhere; send the folder to whoever helps. Read it with `tools/read-report.sh <folder>`. |
| Scroll Lock or Ctrl+Print Screen | Start / stop a movie (MP4 in ~/Videos/Shardfall; needs ffmpeg, else a PNG folder). Settings in F4 > Display. Testing mode saves into a `testing` subfolder. |
| MESSAGES card header: ? / All / any | Colour key, and filters (important only, or one category). Urgent messages have a red or orange bar, bold text and !! / !. F4 > Display > Message colours switches it off. |
| Q / E, wheel | Rotate, zoom |
| Middle-drag | Pan |
| H | Jump to base |
| G | Hold ground (unit does not chase) |
| E | Hunter Skimmer: cycle its target type (auto / sensor / artillery / harvester / medic) |
| J / K / R | Hold squad position / squad attack / cycle squad role |
| O | Autopilot on or off |
| Enter | Take command of, or hand back, the selected squad |
| Ctrl+T | TEST card: the things to play and check in this build, each with steps and what to expect. Pass removes it; Broken asks for a one-line note and keeps it listed. Also in the Esc menu and on the title screen ("N to test"). Answers are appended to `reports/test-results.md` |
| ; (semicolon) | Roll call: members and jobs of the selected squad (nothing selected: all squads). Also the OFFICER card's Roll call button. A ring marks where an officer is gathering a squad; selecting a squad shows a star and thin lines (F4 "Squad rings...") |
| Esc | Cancel the current mode or autopilot; with nothing active, open the pause menu (Resume, Save, Load, Options, Controls, Quit to menu) |
| F6 / F7 / F8 while the TEST strip shows (Ctrl+T > Start it) | Pass / Broken (one-line note) / report something else. See docs/testing-howto.md |
| F5 / F8 | Quicksave / quickload (same level only; autosave is off by default; switch it on in the options: it writes only the 'auto' slot. Testing mode keeps all saves in a separate folder) |
| L, then two clicks | Lay a road (units move faster on it) |
| P / B / U | Doctrine priority / risk / quartermaster auto |
| Y / N | Approve / reject a staff proposal |
| { then right-click | Orders list: `{` picks a post kind (Hold, High ground, Defend, Move, Attack-move, Wait, Guard, Patrol, Retreat), each right-click adds post A, B, C... (Alt = top of the list; Guard = click a friendly unit or building; Patrol = two clicks). `}` picks how the next post ends (never, 20 s, until clear, until hurt). Shift+`{` clears. Any normal order drops the list. The ORDERS card shows the list: drag a row to reorder, X deletes, Insert at top, Clear. |
| (automatic) | Self-control: posted units chase only a short leash (tanks 4 cells, infantry 6) and walk back. Spare men above the base minimum (default 3) gather behind the thinnest, most isolated forward squad and go in together; while the base is under attack the base comes first (30 s hold). Change the base minimum with the +/- on the squad (OFFICER) card, tick "Alone on purpose" to exclude a squad; a steady ring marks the squad being reinforced. F4 switch `reinforce`. |

**Strategy guide (living):** `docs/strategy-guide.html` is generated from the game's own files by `python3 tools/make_strategy_guide.py` (unit and building tables, terrain numbers, drills, controls, recent changes). `tools/check.sh` fails if it is stale. The written advice is the PROSE block in that script: edit it when a change alters how the game should be played.

Barracks and factories: select, then right-click the ground to set a rally point.

**Goal:** destroy every enemy structure.

## Tests

**Coupling ratchet:** `tools/lint_g.sh` fails if raw `G.units`/`G.buildings` reaches per script rise (run first by check.sh); see docs/ARCHITECTURE.md.

**Adding a test:** create `scripts/tests/<mode>_test.gd` (`extends "res://scripts/tests/test_base.gd"`, write `func tick(_delta)`, reach the game as `main.<member>`, print `PASS`/`FAIL`, finish with `main.end_test()` (never `get_tree().quit()`: `end_test` quits alone but only ends the mode inside a batch)), then add one line to `tests/manifest.json`. No edit to `main.gd` is needed; `tools/check.sh` stops with an error if a test file has no manifest line. `SHARDFALL_TEST=parseall` checks that every script compiles. **Batching (job #189 step 2):** `tools/check.sh` runs the `fast` modes that have a test file, need no special environment and do not set `falls_through` together in ONE Godot process (`tools/batch.tscn`, which resets the game between modes with `G.reset_for_test()` and wipes `user://`, so it only runs when `SHARDFALL_BATCH_ISOLATED=1` and a scratch `XDG_DATA_HOME` are set, as check.sh does). A mode that misbehaves in a batch gets `"batch":false` on its manifest line; if a batch process dies, check.sh re-runs the unfinished modes alone and lists them. `BATCH=0` turns batching off; `MODES_ONLY="a b"` runs just those modes. **Quick runs (step 4):** `tools/check.sh --smoke` = parseall + the first fast mode of each area (about 10 s); `tools/check.sh --changed [REF]` = only modes whose manifest `covers` list names a changed script (plus modes whose own test file changed, plus parseall); a change to a core file (`g.gd`, `main.gd`, `unit.gd`, `entity.gd`, `building.gd`, `features.gd`), `tools/` or the manifest runs all fast modes. After adding a test, run `python3 tools/fill_covers.py` to refresh the `covers` lists (it reads which scripts each test file names).

The game has headless self-tests. They are selected with the `SHARDFALL_TEST` environment
variable and print `PASS` or `FAIL`. Test runs use a fixed random seed (default 1; set `SHARDFALL_SEED=n` to try another), so a result repeats. Some modes need a map or level set too (`SHARDFALL_MAP_CHOICE=forest|river`, `SHARDFALL_CROSSING=bridge|ferry|both|none`, `SHARDFALL_LEVEL=1`). The same map can be picked in the mission menu or F4 > Display (Map, River crossing). Campaign missions keep their own map by default; on the mission page, point at a mission and press its "Mission map" button to play it on Desert, Forest or Forest + river (a lesson can grey a choice, with the reason; results on a changed map are marked "custom map" and keep separate records). `tools/missionmaps.sh [ids]` loads every mission on every map and checks routes (`SHARDFALL_TEST=missionmap`, `SHARDFALL_MISSION_MAP=own|desert|forest|river`). On the river map, F4 > Display > Water effects (full / simple / off; `SHARDFALL_WATER=` for one run) switches the flowing water, waterfall, mist, sound and two small lakes (drawing only). For example:

```
SHARDFALL_TEST=roads godot --headless --path .
# forest Unknowns (needs the forest map):
SHARDFALL_TEST=unknowns SHARDFALL_MAP_CHOICE=forest godot --headless --path .
# truces (random short peace, F7 breaks one; tests have none unless SHARDFALL_TRUCE=1):
SHARDFALL_TEST=truce godot --headless --path .
# truce no-go rules (#65: no attacks in a truce, a combat move into the enemy half breaks it):
SHARDFALL_TEST=trucerules godot --headless --path .
SHARDFALL_TEST=leaders godot --headless --path .
SHARDFALL_TEST=fallcover godot --headless --path .   # #78 slice 3: outnumbered squad falls back behind a friendly building
SHARDFALL_TEST=squadview godot --headless --path .   # #170: squad log lines, roll call, selection text
SHARDFALL_TEST=squadjoin godot --headless --path .   # #108: new units join a nearby squad of their own class
SHARDFALL_TEST=breakthrough godot --headless --path .
SHARDFALL_TEST=newsdelay godot --headless --path .   # #66: intel report delay (30-90 s), sensor shortens it
SHARDFALL_TEST=fatigue godot --headless --path .      # #67: war fatigue after the midgame, capped at 15%, truce recovers
SHARDFALL_TEST=bldpanel godot --headless --path .     # #68: command panel per building kind; cancel, rally, repeat buttons; enemy gets none
SHARDFALL_TEST=difficulty godot --headless --path .   # Easy/Normal/Hard roll ranges (SHARDFALL_DIFFICULTY=0-2 sets it for a game)
tools/check.sh                                 # #96 save/load checks (SAVELOAD, SAVE); add a step per new system
# info box (key I in the game):
SHARDFALL_TEST=info godot --headless --path .
# AI-vs-AI lab (one headless game, no player; tools/aivai.sh runs a batch of seeds):
SHARDFALL_TEST=aivai SEED=3 MAX_TIME=600 godot --headless --path . --fixed-fps 60
SHARDFALL_TEST=play godot --headless --path . --fixed-fps 60
SHARDFALL_TEST=saveloop SHARDFALL_TEST_LIMIT=300 godot --headless --path . --fixed-fps 60   # save at 60 s, load at 90 s, 30 s more
SHARDFALL_TEST=replay SHARDFALL_REPLAY_MODE=record SHARDFALL_SEED=7 godot --headless --path . --fixed-fps 60   # 120 s seeded game, saves user://replays/test-replay.json
SHARDFALL_TEST=replay SHARDFALL_REPLAY_MODE=play SHARDFALL_SEED=7 godot --headless --path . --fixed-fps 60     # replays it: REPLAY PASS if every 600-tick hash matches
SHARDFALL_TEST=surprise godot --headless --path . --fixed-fps 60   # surprise picks, seeded rolls, cooldown, switch (#85 amendment A)
```

`SHARDFALL_TEST=uiscale` checks the UI size setting (M menu "UI size", or `SHARDFALL_UI_SCALE=1.5`).
`SHARDFALL_TEST=colourblind` checks the colourblind palette (M menu button, or `SHARDFALL_COLOURBLIND=1`): blue vs orange teams, diamond-shaped enemies on the minimap.

`play` is the regular self-test: it runs a full game with no input and reports script errors
and frame time. Other modes include `roads`, `roadbuild`, `hills`, `highground`, `bridge`,
`river`, `water`, `ferry`, `forest`, `levels`, `pause`, `waypoints`, `orders`, `survival`, `cover`, `sensor`,
`ranged`, `sniper`, `hunterkiller`, `bunker`, `spy`, `command`, `hierarchy`, `staff`, `officer`, `morale`
and `autopilot`. Some need a map or level set in another variable, for example
`SHARDFALL_MAP=forest` or `SHARDFALL_LEVEL=7`. Look in `scripts/main.gd` for the full list.

### Commander voices (#153)
Important messages are spoken as short radio calls (recorded, subtitles stay). F4 > Display: "Voice responses" on/off, a
Quiet-Noisy level 0-5 (0 off, 1 critical, 2 important = default, 3 + reports, 4 + order answers, 5 everything) and a voice
volume. Click any line in MESSAGES to hear it at any level. Lines and voices live in `scripts/voice_lines.gd`; re-make the
recordings with `tools/voices/render.sh` (needs Kokoro outside the repo, see the script). Test: `SHARDFALL_TEST=voice`.

## Project layout

- `scripts/main.gd` + `scripts/game/game_*.gd`: the main scene script, split into a chain of layers (state, world, pointer, session, dev, input, sim); see `docs/ARCHITECTURE.md`. It no longer holds the tests (see below).
- `scripts/tests/<mode>_test.gd`: one file per `SHARDFALL_TEST=<mode>` (class `test_base.gd`: `main` is the game, `tick(delta)` runs each frame). `tests/manifest.json` lists every mode (area, speed, files it covers); `tools/check.sh` reads its mode list from it.
- `scripts/g.gd`: shared game state and the order path (`G.issue`).
- `scripts/unit.gd`, `scripts/building.gd`: units and buildings.
- `scripts/ai.gd`: the enemy general.
- `scripts/squad.gd`, `scripts/staff.gd`: squads, the staff and autopilot.
- `scripts/roads.gd`, `scripts/road_build.gd`: road planner and road building.
- `scripts/hills.gd`, `scripts/forest.gd`, `scripts/bridge.gd`, `scripts/ferry.gd`: terrain features.
- `scripts/lift.gd`: draws units and effects on top of the raised hills (the simulation stays flat).
- `scripts/levels.gd`: campaign level data.
- `scripts/features.gd`: feature switches (F4 in the game).
- `scripts/panel_layout.gd` + `data/layouts/default.json`: draggable panels and named layouts (Default ships in the repo, Classic, My layout; F4 > Layout).
- `scripts/music.gd`: optional music (#123). Tracks by Kevin MacLeod (CC BY 4.0) are in `assets/music/` (credited in `assets/CREDITS.txt` and the Esc menu); a missing file means silence. Options page: on/off and volume.
- `scripts/hud.gd`, `scripts/minimap.gd`, `scripts/overlay.gd`: interface.
- `assets/`: models and textures (see `assets/CREDITS.txt`).
- `tools/`: `sheet.tscn`, a contact-sheet viewer for the asset folders
  (`SHEET_DIR=chars godot --path . res://tools/sheet.tscn`).

Feature switches are listed in `scripts/features.gd` (press F4 in the game to see them). Hills are on
by default and drawn raised; Options has "Terrain: 3D relief / Flat". For a single run,
`SHARDFALL_HILLS=0` removes the hills and `SHARDFALL_RELIEF=0` draws them flat.

## License

- Code: GNU General Public License v3.0 or later. See [LICENSE](LICENSE).
- Assets: see [assets/CREDITS.txt](assets/CREDITS.txt). The 3D models are by Kenney
  (CC0 1.0) and come from OpenGameArt.org packs.
- The Godot engine is MIT licensed.

### Test objectives (for people testing changes)
`data/test_objectives.json` lists what to play and check (id, title, how, expect, from, rev). The TEST card (Ctrl+T) shows the open ones; answers are kept in `user://test_objectives.json` and appended to `reports/test-results.md`. After a fix, raise the entry's `rev` and it is open again. `python3 tools/broken_to_queue.py` prints a FIX line for every broken answer. Headless test: `SHARDFALL_TEST=testobjectives godot --headless --path .`

### Playtest Lab (for people testing changes)
`SHARDFALL_LAB=1 godot --path .` opens a calm sandbox (enemy AI frozen, unlimited money). Enter sets up a scene, 1/2/3 rate it
good / needs work / broken, N/B move, Tab switches Quick check and Full list, T types a note, Esc closes and writes `reports/PROVING.md`
(set `SHARDFALL_PROVING_OUT=<file>` to write elsewhere). Ratings are kept in `user://proving.json`. Scenes live in `scripts/lab_scenes.gd`. Tab shows the Full list, which also has one generated card per unit and building (a card returns to the Quick check when its stats change).
Headless test: `SHARDFALL_TEST=lab godot --headless --path .`


Export a replay as a movie from the command line: `tools/export_replay.sh [replay.json|newest] [out.mp4]`; test it with `tools/test_export.sh`.

## Windowed tests and screenshots (never on your own screen)
Headless modes (`--headless`) need nothing special. Anything that opens a window (SHARDFALL_SHOT, `SHARDFALL_TEST=flash`,
tools/sheet, icons, lineup) must go through Xvfb so it cannot appear on your monitor or touch your mouse:

    tools/offscreen.sh godot --path . res://tools/sheet.tscn
    SHARDFALL_SHOT=/tmp/a.png tools/offscreen.sh godot --path . --resolution 960x540

The helper uses Mesa software GL (`--rendering-driver opengl3`, llvmpipe), because Vulkan has no GPU under Xvfb.
Without it, a windowed test/tool quits at once with a REFUSED message (override: SHARDFALL_ALLOW_MAIN_DISPLAY=1). Normal play is unaffected.

### Rank and morale (#33, #34)
Units that survive battles are promoted (Recruit, Private, Sergeant, Captain, Commander; one Commander per unit type) and get more HP, damage and toughness; the rank shows in the selection panel and as pips over the unit. Each army has a morale value (shown in the power line): wins raise it, losses lower it (at most 30 points a minute); shaken troops fire slower and retreat sooner, and below 20 some break and run until morale recovers. Tests: `SHARDFALL_TEST=rank` and `SHARDFALL_TEST=morale`. Rank is not saved in save files yet.

### Prisoners and claims (#90, #91)
Part of the officer stories: off in Standard, one switch in F4 ("Officer stories"), on in Chaos.

A badly beaten squad may surrender and be held at your Command Center. Backslash (`\`) cycles how you treat prisoners (Poor / Fair / Good: a moral choice that trades upkeep and enemy willingness to surrender). The other side may CLAIM you mistreat prisoners; a claim can be true (Poor treatment sometimes causes real incidents) or false (propaganda). Claims knock morale and surrender willingness a little and fade in 3 minutes. Reply with `'` (cycles denial / open compound / improve treatment / ignore) or let the staff reply after 20 s. The truth of each claim appears only in the recap. Switch: F4 "Claims about prisoner treatment". Test: `SHARDFALL_TEST=allegations godot --headless --path .`

Conscience record (#92): the game quietly records choices that matter (prisoner treatment over time, accepting surrenders, breaking or keeping truces, answering claims honestly, sniping medics, bombing harvesters, healing and pulling back troops, squads wiped out) and shows them in the recap (F11 / recap file) as Humanity, Integrity and Care plus a word (Ruthless ... Merciful), the three decisions that moved it most, and what each gained at the time versus what it adds to the record. It never changes play and is never shown during play. The enemy gets a score from the same table. Switch: F4 "Conscience record". Test: `SHARDFALL_TEST=conscience godot --headless --path .`

Conscience follow-up (#92b): campaign levels 2, 3, 7 and 8 have designed DECISIONS (a short message; press 1-3, option 1 is neutral and is taken after 30 s; the game does not pause). Savage options pay credits now and cost record, humane ones cost a little and earn record (`scripts/choicepoints.gd`, easy to extend). Each finished level stores its score in `user://conscience_campaign.json` (a retry replaces it); the scoreboard and recap show "Record" and "Campaign record" lines, and the Command Center info box shows the running record. F4 "Reputation" (default OFF) lets the campaign record nudge enemy surrender willingness by at most +-15%. Lab: `SHARDFALL_AIVAI_CONSCIENCE=1` adds `cons_a/cons_b` columns to the AI-vs-AI summary. Test: `SHARDFALL_TEST=conscience92b godot --headless --path .`

Officers and conscience leftovers (#93d): neighbouring officers within 40 m now matter. Close officers steady each other's squads (+1.5 morale each, capped) and ask for support again sooner; Rival officers unsettle them (-1.5 morale, leadership -3 each, capped) and back a support request 4 s late ("hesitates to back", never refuses). The squad panel has a free "Bring together" button (+1 bond with the worst-bonded officer, once per pair per 5 min). With F4 "Reputation" on, a Humane officer whose side is the harsher by 3+ points may go over to the other side with up to 3 units (this level only; Ruthless the other way). The recap has an "Officers" section. Lab: `SHARDFALL_AIVAI_OFFICERCONSCIENCE=1` switches officer judging on in AI-vs-AI games and adds an `ofc_a/ofc_b` column (left/over/close pairs/rival pairs/hesitated/refused). Test: `SHARDFALL_TEST=officerconscience godot --headless --path .`

Officers leftovers (#93e): a troubled officer is steadied by each Close partner who was not troubled (trust +1, confidence +1, max two). Replacement officers follow your campaign record when F4 Reputation is on (humane record, more Humane applicants). Bonds, bring-together times and departure counters are now kept in save files.

Officers lab (#93f): `SHARDFALL_AIVAI_FORCE=1` (with `tools/aivai.sh`) switches officer judging on and has BOTH sides take the same harsh decisions every 25 s, so defection and bonds can be compared across a wide `AI_A`/`AI_B` gap. The Command Center info box shows how many officers lean each way; the F1 help has a tip line about officers' conscience.
