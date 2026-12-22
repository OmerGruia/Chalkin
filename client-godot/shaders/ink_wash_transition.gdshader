shader_type canvas_item;

uniform sampler2D paper_grain_tex : repeat_enable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wash_rgb = vec3(0.945, 0.918, 0.863);
uniform vec3 rim_rgb = vec3(0.62, 0.54, 0.45);

varying float v_modulate_alpha;

void vertex() {
	v_modulate_alpha = COLOR.a;
}

void fragment() {
	float p = clamp(progress, 0.0, 1.0);
	vec2 vp_aspect = vec2(1.0, SCREEN_PIXEL_SIZE.x / max(SCREEN_PIXEL_SIZE.y, 1e-5));
	vec2 grain_uv = UV * vp_aspect;
	float grain_fine = texture(paper_grain_tex, grain_uv * 3.2).r;
	float grain_coarse = texture(paper_grain_tex, grain_uv * 1.4).g;

	vec2 d = UV - vec2(0.5, 0.5);
	float radial = sqrt(dot(d, d)) * 0.85;
	float organic = radial + (grain_coarse - 0.5) * 0.34 + (grain_fine - 0.5) * 0.14;

	// Map p in [0, 1] so 0 is fully transparent and 1 is fully opaque without center pop
	float threshold = p * 1.35 - 0.30;
	float fill_alpha = 1.0 - smoothstep(threshold - 0.09, threshold + 0.04, organic);
	if (p <= 0.001) {
		fill_alpha = 0.0;
	} else if (p >= 0.999) {
		fill_alpha = 1.0;
	}

	// Delicate darker wet-pigment rim (0.05 band) along the advancing ink edge
	float rim_band = smoothstep(threshold - 0.07, threshold - 0.02, organic)
		* (1.0 - smoothstep(threshold - 0.02, threshold + 0.03, organic));
	float active_rim = smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.92, 1.0, p));

	vec3 paper_wash = wash_rgb + vec3((grain_fine - 0.5) * 0.035);
	vec3 final_rgb = mix(paper_wash, rim_rgb, rim_band * active_rim * 0.55);

	COLOR = vec4(clamp(final_rgb, vec3(0.0), vec3(1.0)), clamp(fill_alpha, 0.0, 1.0) * v_modulate_alpha);
}
