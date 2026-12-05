# Shardfall - GPL-3.0-or-later
# The one palette for the "Art look = new" style (reports/style/style-guide.md).
# Sampled from the Canopus III atlas (steel greys, team-colour channel, emissive channel) plus the
# desert ground and the cyan crystal. Generators in tools/artgen/ and effects read ONLY these constants.
class_name ArtPalette

# Steel and hull greys (atlas: #343434 dark, #555555 mid, #999999 light, #bbbbb1 worn edge)
const STEEL_DARK := Color("343434")
const STEEL_MID := Color("555555")
const STEEL_LIGHT := Color("999999")
const STEEL_WORN := Color("bbbbb1")
const BURNT := Color("1d1b1a")          # wrecks: hull darkened, never pure black

# Team-colour channel (atlas red set; game tints this per team). Shade = darker panel of the same hue.
const TEAM_RED := Color("991f1f")
const TEAM_RED_SHADE := Color("340a0a")

# Emissive channel (atlas emissive map swatches). Only these glow.
const GLOW_ORANGE := Color("ff9934")    # engine, window, warning lights
const GLOW_GREEN := Color("34ff9a")     # status / power ok
const GLOW_BLUE := Color("3334ff")      # shields, sensors
const GLOW_YELLOW := Color("f3f38c")    # headlights, muzzle flash core
const GLOW_MAGENTA := Color("dd34bc")   # rare: tech, superweapon
const GLOW_CYAN := Color("4dffd9")      # crystal (the game's signature; matches models.SHARD)

# World colours (desert ground and plants, graded to sit with the greys)
const SAND := Color("b89a6a")
const SAND_DARK := Color("8a7050")
const ROCK := Color("6b5f52")
const ROCK_DARK := Color("463d35")
const SCRUB := Color("6f7a45")          # desert shrub / tree leaves, muted olive
const TRUNK := Color("5a4630")

# UI accents (cards, icons, alerts use the same two accents as the world)
const UI_BG := Color("1b1c1e")
const UI_ACCENT := GLOW_ORANGE
const UI_ACCENT2 := GLOW_CYAN

# Rules the generators follow (also in the style guide)
const EMISSIVE_ENERGY := 2.0            # glow strength for GLOW_* materials
const FACET_ONLY := true                # flat shading: no smoothed normals except water
const SMALL_PROP_TRIS := 80             # crates, shards
const UNIT_TRIS := 600                  # kit-bashed infantry/vehicle additions per unit
const HERO_PROP_TRIS := 300             # one crystal cluster

## Material for generated pieces: flat, rough, optional glow. Colours must come from this file.
static func mat(c: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.metallic = 0.1
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = EMISSIVE_ENERGY
	return m
