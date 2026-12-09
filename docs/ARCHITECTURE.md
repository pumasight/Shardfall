# Shardfall architecture (job #189, finished in #189e)

## The main scene script is a chain of layers (job #189c step 5)
`scripts/main.gd` used to be one 4,359-line file. It is now a short script at the top of a chain of
layer scripts in `scripts/game/`. Each layer `extends` the one below it, so it is still ONE object:
every `main.foo()` call from other scripts, saves, replays and tests works as before.

| Layer (bottom to top) | File | What lives there |
|---|---|---|
| state | `game_state.gd` | all member variables and constants (no logic) |
| world | `game_world.gd` | environment, ground, map, river, forest, bases, spawn_unit/spawn_building |
| pointer | `game_pointer.gd` | ground_at, pick, hover info, building placement |
| session | `game_session.gd` | menus, save/load, quit, replay, speed, pause, end_test |
| dev | `game_dev.gd` | lab/self-test helper routines that need the scene |
| input | `game_input.gd` | keys, mouse, selection, orders, squad commands, modes |
| sim | `game_sim.gd` | _physics_process/_process, fog, ghosts, level hints, win/lose |
| main | `main.gd` | `_ready`, title/brief/guide wiring (`class_name ShardfallMain`) |

**The rule:** a layer may call functions of its own layer and the layers BELOW it. Calling upward
is a parse error in GDScript. If you need an upward call, move the function down one layer (the
pointer layer exists for exactly that reason). Variables always go in `game_state.gd`.
Order of the engine callbacks is unchanged (the functions were moved, not edited).

## Where to add what
- New test: `scripts/tests/<mode>_test.gd` + one line in `tests/manifest.json`.
- New hotkey / order: `game_input.gd` (and keymap/help sync).
- New per-frame step: `game_sim.gd` (keep the update order identical, determinism).

## How to test fast
`tools/check.sh --smoke` (about 12 s), then the targeted modes, then `--changed`, the full check only
before a hand-over. See README.

## Feature modules (job #189d step 6)
New features are small modules in `scripts/features/`, listed in `registry.gd`; see `docs/MODULES.md`.
Ported as proof: truce, weather (+mud), supply drop. Save format and tick order are unchanged.

## Coupling ratchet (job #189e step 7)
`tools/lint_g.sh` counts raw `G.units` / `G.buildings` reaches per script and compares with
`tools/lint_g.baseline`. A file whose count rises (or a new file with any) fails the check, and
`tools/check.sh` runs it first. Counts only go down: when you remove reaches, run
`tools/lint_g.sh --update` to lock in the lower number. New code uses accessors:
`G.units_near_into(...)`, `G.squads_for(team)`; add a new accessor rather than a new raw reach.

## Before / after (job #189)
| Measure | Before (2026-12-08 start) | After |
|---|---|---|
| main.gd lines | 13,467 (4,359 after the test move) | 247 (layers in scripts/game/, largest 1,120) |
| Tests | inside main.gd, 171 functions | one file per mode in scripts/tests/ + manifest |
| Full check wall (JOBS=8) | about 630 s (JOBS=4) | 362 s, 189 modes |
| Smoke check | none | about 11 s |
| Add a feature | edit main.gd/g.gd in several places | one file in scripts/features/ + registry line + one test file |
| Raw G.units/G.buildings reaches | 329 (baseline) | ratchet: can only fall |

## Session rule: smoke -> targeted -> --changed -> full
1. `tools/check.sh --smoke` after the first edit. 2. The targeted `MODES_ONLY="a b"` runs for your area.
3. `tools/check.sh --changed` before commit. 4. The full check only at hand-over.
