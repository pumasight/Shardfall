extends CanvasLayer

const Models = preload("res://scripts/models.gd")
# Subtle screen-edge vignette (visual item 6). One full-screen ColorRect with a tiny shader.
# Hidden while the help panel is open, so the help text is never darkened.

const SHADER_SRC := """
shader_type canvas_item;
uniform float strength = 0.3;
uniform vec3 tint = vec3(0.02, 0.03, 0.05);
void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 0.8);
	float d = length(p);
	float v = smoothstep(0.42, 0.78, d);
	COLOR = vec4(tint, v * strength);
}
"""

var rect: ColorRect


func _ready() -> void:
	layer = 0
	var sh := Shader.new()
	sh.code = SHADER_SRC
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	if Models.art_look() == "new":   # #155 step 6: vignette in the UI background colour, not blue-black
		mat.set_shader_parameter("tint", Vector3(ArtPalette.UI_BG.r, ArtPalette.UI_BG.g, ArtPalette.UI_BG.b) * 0.5)
	add_child(rect)


func _process(_delta: float) -> void:
	var h = G.hud
	var help_open: bool = h != null and h.help_panel != null and h.help_panel.visible
	rect.visible = not help_open
