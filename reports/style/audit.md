# Art audit (#155 step 1)

Contact sheets (top row classic, bottom row new look, team colour blue, seen from above):
`audit-units.png`, `audit-buildings.png`. Re-make them with
`SHEET=units|buildings tools/offscreen.sh godot --path . --resolution 2400x600 res://tools/audit_sheet.tscn`
(result in user://audit-*.png).

Source key: **C** = Canopus III (CC-BY, the style anchor) / **K** = Kenney (CC0, soft toy-like style) /
**P** = code primitive (box, cylinder, sphere made in scripts) / **G** = our generated mesh or texture in code.

## Units (art look = new)

| Unit | Classic | New | Verdict |
|---|---|---|---|
| trooper | K soldier | C Infantry_Light | ok |
| rocket | K soldier + tube | C Infantry_Light + tube | ok, same silhouette as trooper (needs a launcher shape) |
| scout | K soldier | C Trike | ok |
| airscout | P (bar + box) | C Caryall | ok |
| buggy | K race-future | C Quad | ok |
| tank | K ufo + cannon | C Tank_Combat | ok |
| harvester | K tractor-shovel | C Harvester | ok, but reads large next to the tank (3.9 m fit): check scale in step 2 |
| sensor | P box + ball | P box + ball (same) | **missing**: no Canopus piece |
| medic | P white capsule + cross | same | **missing** |
| spy | P capsule | same | **missing** |
| mortar | P tracks + tube | same | **missing**, also the odd one out in scale (tracks are huge) |
| sniper | K soldier | K soldier (olive wash) | **Kenney in new look** |
| bomber | K soldier | K soldier | **Kenney in new look** |
| lure | K soldier | K soldier | **Kenney in new look** |
| hunter | P skimmer | same | **missing** |

8 of 15 units still look the same in the new look (sensor, medic, spy, mortar, sniper, bomber, lure, hunter).

## Buildings (art look = new)

| Building | Classic | New | Verdict |
|---|---|---|---|
| hq | K space kit | C Construction_Yard | ok |
| power | K space kit | C Windtrap | ok |
| refinery | K space kit + primitives | C Refinery | ok (silo piece unused) |
| barracks | K space kit | C Barracks | ok |
| factory | K space kit | C Factory_Light | ok |
| turret | K td tower + cannon | C Turret_Gun | ok |
| bunker | K td tower + cannon | C Turret_Missile | ok |
| popup | K td tower + cannon | K td tower + cannon (same) | **Kenney in new look** (use Turret_Gun scaled down or a generated pop-up) |

## Props and scenery

| Thing | Where | Source | In new look |
|---|---|---|---|
| rocks | main.gd / Models.rock_model | K nature rocks | C Desert_Rock (6 of 8 variants used) |
| trees (forest map) | main.gd, one MultiMesh | P cone (CylinderMesh) | same cone, **no new look** |
| bushes, grass | nature kit | K | same |
| crystals (the signature resource) | crystal.gd | P thin BoxMesh | same, **no new look** |
| hills / plateaus | hills.gd | G ArrayMesh + P cylinder | same; Canopus Hill and Cliff pieces unused |
| wrecks | wreck.gd | P box | same |
| bridge | bridge.gd | P boxes, brown planks | same |
| ferry | ferry.gd | P box | same |
| IED / mines | ied.gd | P cylinder | same |
| supply drop | supply_drop.gd | P box | same |
| water, river scenery | water.gd, river_scenery.gd | G planes + K rocks + P cylinders | same |
| fog banks, shroud | fogbanks.gd, shroud.gd | P planes | same (fine, effect layers) |
| unknown-contact marker | unknowns.gd | P cylinder | same |
| roads | roads.gd, road_build.gd | P quads | same |
| ground | assets/ground | sand photo texture (jpg, CC0?) | same, not palette graded |
| sky | assets/sky | HDR | same |

## Effects

| Effect | Source |
|---|---|
| explosions, smoke, fire | fx.gd: Kenney particle sprites (8 PNG) + CPUParticles3D, untinted |
| muzzle flash, tracers, shell arcs | fx.gd / projectile.gd: P spheres, boxes, cylinders, torus |
| selection rings, rank ring | entity.gd P torus |
| harvest sparkle | none (a hidden gap) |
| damage states on buildings | none (health bar only) |

## UI icons

`assets/ui/icons_new/*.png` (96 px renders of the models, 22 files). Built by `tools/icons.gd`. Because 8 units and
1 building look the same in new and classic, 9 of 22 icons are Kenney/primitive renders. Message and alert symbols
are text; no flat icon set exists.

## Unused Canopus pieces (in ~/Downloads/canopus-iii_desert_units01.zip, NOT yet in assets/)

Hill_A-D, Cliff_A-D, Cliff_Base_A-D, Radar_Outpost_A, Silo_A, Slab 1x1/2x2/2x3/3x3, Spaceport_A, Misc_Building_A-C,
Wall_A (+Corner, Triple, Quadruple), Wall_Tower_A-B, Rock_Small_C-D partly. (Unit_Harvester_A is already used,
so the task note listing it as unused is outdated; the Radar_Outpost fits sensor/radar, Wall pieces have no match
because the game has no walls.) Step 3 has to copy the needed FBX files into `assets/canopus/models/` and add them
to CREDITS.

## Findings (for the style guide)

1. The look is split three ways in the new look: Canopus (units 1-7, 7 buildings), Kenney (sniper, bomber, lure,
   popup, trees via nature kit, bushes, rocks in classic) and primitives (sensor, medic, spy, mortar, hunter,
   crystals, trees, wrecks, bridge, ferry, mines).
2. Biggest visible inconsistencies, in order: crystals (every game), trees (forest map), the 8 unchanged units,
   hills, wrecks, effect sprites with their original colours.
3. The mortar's primitive tracks are about as wide as a tank: scale to check in step 2.
4. The contact sheet shows the Canopus pieces have a flat grey-white and navy look with a team-coloured accent; the
   primitives use saturated flat team blue over the whole body. The generators must use the atlas colours and the
   team-colour channel, not a plain albedo, to fit.
