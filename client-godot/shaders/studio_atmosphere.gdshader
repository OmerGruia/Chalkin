shader_type canvas_item;

uniform sampler2D paper_grain_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 base_rgb = vec3(0.961, 0.941, 0.902);
uniform vec3 sun_rgb = vec3(1.0, 0.95, 0.85);
uniform vec3 shadow_rgb = vec3(0.76, 0.72, 0.66);
uniform float caustic_strength = 0.22;
uniform float vignette_strength = 0.14;
uniform bool reduced_motion = false;
uniform float paper_scale = 3.5;
// ListEdges: where the page turns from see-through to solid (UV.y). Equal values = solid.
uniform vec2 edge = vec2(0.0);
uniform float edge_alpha = 1.0;

varying float v_modulate_alpha;

void vertex() {
	v_modulate_alpha = COLOR.a;
}

void fragment() {
	float v_a = v_modulate_alpha;
	highp float t = reduced_motion ? 0.0 : mod(TIME, 6283.1853);
	vec2 vp_aspect = vec2(1.0, SCREEN_PIXEL_SIZE.x / max(SCREEN_PIXEL_SIZE.y, 1e-5));
	vec2 grain_uv = UV * vp_aspect;

	// Shared cold-press cotton paper tooth (~0.14 subtle modulation)
	float grain_fine = texture(paper_grain_tex, grain_uv * paper_scale).r;
	float grain_coarse = texture(paper_grain_tex, grain_uv * (paper_scale * 0.45)).g;
	float paper_mod = (grain_fine - 0.5) * 0.10 + (grain_coarse - 0.5) * 0.06;

	// Angled sunlit window caustics drifting gently from upper-left
	float diag = UV.x * 0.72 + UV.y * 0.48;
	float beam_mask = 1.0 - smoothstep(0.05, 0.95, UV.x * 0.65 + UV.y * 0.55);
	float wave_a = sin(diag * 7.5 - t * 0.22 + grain_coarse * 1.4);
	float wave_b = sin((UV.x * 0.4 - UV.y * 0.8) * 5.2 + t * 0.16);
	float caustic = clamp((wave_a * 0.55 + wave_b * 0.45) * 0.5 + 0.5, 0.0, 1.0);
	caustic = smoothstep(0.32, 0.88, caustic) * beam_mask;

	// Dappled botanical leaf shadows
	float leaf_wave = sin((UV.x * 4.2 + UV.y * 3.1) + t * 0.14 + grain_fine * 1.8)
		* cos((UV.x * 2.9 - UV.y * 4.6) - t * 0.11);
	float leaf_shadow = smoothstep(0.18, 0.65, leaf_wave) * (0.45 + 0.55 * beam_mask);

	vec3 col = base_rgb + vec3(paper_mod * 0.45);
	col = mix(col, sun_rgb, caustic * caustic_strength);
	col = mix(col, shadow_rgb, leaf_shadow * caustic_strength * 0.45);

	// Warm radial vignette framing the studio desk edges
	vec2 d = UV - vec2(0.5, 0.5);
	float dist = sqrt(dot(d, d));
	float vig = smoothstep(0.36, 0.84, dist) * vignette_strength;
	col = mix(col, shadow_rgb * 0.88, vig);

	if (edge.x != edge.y) {
		float k = clamp((UV.y - edge.x) / (edge.y - edge.x), 0.0, 1.0);
		v_a *= k * k * (3.0 - 2.0 * k) * edge_alpha;
	}
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), v_a);
}
