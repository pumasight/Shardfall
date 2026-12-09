# Adding a feature as a module (job #189d)

A feature module is ONE small file in `scripts/features/` that tells the game how a feature
resets, ticks, saves and explains itself. The game calls it from one list, `registry.gd`.

## Add a feature in one file + one test file
1. Copy the template below to `scripts/features/<name>_module.gd`. Set `id` and `slot`.
2. In `scripts/features/registry.gd` add one `preload` line and put `<Name>Module.new()` into `modules()`.
3. Put a call site only if you need a NEW slot: `G.Registry.tick("<slot>", delta)` in `g.gd`
   (slots in use: `truce`, `weather`, `events`). An existing slot needs no edit there.
4. Write `scripts/tests/<mode>_test.gd` (extends `test_base.gd`) and one line in `tests/manifest.json`.
5. Add the feature id to `scripts/features.gd` REGISTRY (the on/off switch) if players can turn it off.
   F4 help text goes in the module's `help_lines()`, not in `options_help.gd`.

## What the registry does for you
| Call | When |
|---|---|
| `reset(seed)` | start of a game (`G.reset`; truce/weather via `reset_one`, supply drop from `Events.reset`) |
| `on_tick(delta)` | at the module's `slot`, fixed timestep, use `G.time` (never the wall clock) |
| `save_state()` / `load_state(d)` | inside the save file, under the module's own key. JSON-safe only (use `t_out`/`t_in` for INF, RNG state as a String) |
| `help_lines()` | merged into F4 help by `options_help.gd` (`helpsync`, `helptext` check them) |

## Rules
- Keep the ORDER: the order of slots in the tick is part of determinism (replay and `saveloadcont` hashes).
  A new module takes the slot closest to where its logic belongs; do not reorder old ones.
- Team-neutral rules; one seeded RNG per module (see `Truce`, `Weather`), never `randf()` in rules.
- Rules can stay in a static script (`G.Truce`) when tests and other files call them directly; the module is the
  thin plug. New features may put the rules inside the module.
- Do not touch `G.units` directly from a module when an accessor exists (the `lint_g` ratchet, step 7, counts it).

## Template
```gdscript
# Shardfall - GPL-3.0-or-later
extends "res://scripts/features/feature_module.gd"
## <Feature name> (#NN). One line on what it does.

var _timer := 0.0

func _init() -> void:
	id = "my_feature"
	slot = "weather"   # reuse the slot closest to your logic

func reset(_seed: int = -1) -> void:
	_timer = 0.0

func on_tick(delta: float) -> void:
	_timer += delta

func save_state() -> Dictionary:
	return {"timer": _timer}

func load_state(d: Dictionary) -> void:
	_timer = float(d["timer"])

func help_lines() -> Dictionary:
	return {"my_feature": ["What it does in plain words (20-140 characters).", "on", "everyone", "", ""]}
```

## Worked examples in the tree
- `truce_module.gd`: rules in `scripts/truce.gd`, the module plugs them in (reset, tick, save, help).
- `weather_module.gd`: two ticks (weather + mud) under one slot.
- `supply_drop_module.gd`: runs inside the events step; the seed offset lives in the module.
