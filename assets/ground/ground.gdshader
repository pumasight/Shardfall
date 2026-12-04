// Shardfall - GPL-3.0-or-later
// Desert ground for the "new" art look. Samples the tile at two scales and rotations and blends
// them with slow noise, so the 1K texture does not show a visible repeat across the map.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : hint_roughness_r, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mix_noise : repeat_enable, filter_linear;
uniform float tile_m = 14.0;       // metres covered by one texture tile
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.66);   // darkens the pale sand so units stay readable
uniform float normal_strength = 0.8;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 rot(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 uv_a = wpos / tile_m;
	vec2 uv_b = rot(wpos, 0.9) / (tile_m * 0.63) + vec2(0.37, 0.71);
	float w = smoothstep(0.3, 0.7, texture(mix_noise, wpos / 90.0).r);
	vec3 ca = texture(albedo_tex, uv_a).rgb;
	vec3 cb = texture(albedo_tex, uv_b).rgb;
	vec3 col = mix(ca, cb, w);
	// Slow large-scale light/dark patches break up the pattern further.
	float patch = texture(mix_noise, wpos / 37.0 + vec2(0.5)).r;
	col *= 0.88 + 0.24 * patch;
	ALBEDO = col * tint;
	vec3 na = texture(normal_tex, uv_a).rgb;
	vec3 nb = texture(normal_tex, uv_b).rgb;
	NORMAL_MAP = mix(na, nb, w);
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(texture(rough_tex, uv_a).r, texture(rough_tex, uv_b).r, w);
}
