shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform highp vec2 focus_uv = vec2(0.5, 0.5);
uniform highp vec2 viewport_size = vec2(1280.0, 720.0);
uniform float zoom_factor = 1.85;
uniform float loupe_diameter = 168.0;

void fragment() {
	highp vec2 p = UV - vec2(0.5);
	float r = length(p);
	if (r > 0.5) {
		discard;
	}
	float outer_mask = 1.0 - smoothstep(0.475, 0.495, r);

	float lens = 1.0 + 0.14 * (1.0 - clamp(r / 0.475, 0.0, 1.0));
	highp vec2 sample_offset = p * (vec2(loupe_diameter) / max(viewport_size, vec2(1.0))) / max(zoom_factor * lens, 1.0);
	highp vec2 sample_uv = clamp(focus_uv + sample_offset, vec2(0.001), vec2(0.999));

	vec3 col = texture(screen_tex, sample_uv).rgb;

	// Warm brass border rim
	float rim = smoothstep(0.452, 0.466, r) * (1.0 - smoothstep(0.478, 0.492, r));
	vec3 brass = vec3(0.76, 0.60, 0.34);
	col = mix(col, brass, rim * 0.92);

	// Tiny center crosshair dot
	float dot_mask = 1.0 - smoothstep(0.018, 0.032, r);
	col = mix(col, vec3(0.18, 0.14, 0.10), dot_mask * 0.65);

	COLOR = vec4(col, outer_mask);
}
