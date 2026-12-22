shader_type canvas_item;

uniform float reveal_progress : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D paper_grain_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 bleached_paper_rgb = vec3(0.96, 0.94, 0.90);
uniform bool reduced_motion = false;

varying float v_modulate_alpha;

void vertex() {
	v_modulate_alpha = COLOR.a;
}

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	float grain_fine = texture(paper_grain_tex, UV * 4.0).r;
	float grain_coarse = texture(paper_grain_tex, UV * 1.8).g;

	// Bleached sepia/parchment sketch representation
	float luma = dot(tex_col.rgb, vec3(0.299, 0.587, 0.114));
	float sketch_tone = clamp(luma * 1.10 + (grain_fine - 0.5) * 0.06, 0.0, 1.0);
	vec3 sepia_dark = bleached_paper_rgb * vec3(0.66, 0.60, 0.52);
	vec3 sepia_rgb = mix(sepia_dark, bleached_paper_rgb, sketch_tone);

	vec3 out_rgb = sepia_rgb;
	float p = clamp(reveal_progress, 0.0, 1.0);

	if (reduced_motion) {
		out_rgb = mix(sepia_rgb, tex_col.rgb, p);
	} else {
		float dist = distance(UV, vec2(0.5, 0.5));
		float noise_offset = (grain_coarse - 0.5) * 0.16 + (grain_fine - 0.5) * 0.06;
		float radius = p * 1.02;

		float mask = 0.0;
		if (p >= 0.999) {
			mask = 1.0;
		} else if (p > 0.001) {
			mask = 1.0 - smoothstep(radius - 0.12, radius + 0.04, dist + noise_offset);
		}

		// Subtle wet pigment edge darkening (multiplication only, avoids Metal NaN)
		float edge_d = (dist + noise_offset - radius) / 0.045;
		float active_edge = smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.92, 1.0, p));
		float wet_edge = exp(-(edge_d * edge_d)) * active_edge * 0.12;

		out_rgb = mix(sepia_rgb, tex_col.rgb, mask) * (1.0 - wet_edge);
	}

	COLOR = vec4(clamp(out_rgb, vec3(0.0), vec3(1.0)), tex_col.a * v_modulate_alpha);
}
