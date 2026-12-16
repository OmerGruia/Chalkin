shader_type canvas_item;

uniform sampler2D id_map_tex : filter_nearest;
uniform sampler2D lineart_tex : source_color, filter_linear_mipmap;
uniform sampler2D lut_color_tex : filter_nearest;
uniform sampler2D lut_meta_tex : filter_nearest;
uniform sampler2D paper_grain_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D art_color_tex : source_color, filter_linear_mipmap;

uniform bool is_base_layer = true;
uniform bool has_art_color = false;
uniform bool use_art_color_direct = false;
uniform vec3 paper_base_rgb = vec3(0.988, 0.980, 0.969);

uniform highp vec3 bloom_origins[32];
uniform int bloom_region_ids[32];
uniform vec4 bloom_colors[32];
uniform float bloom_duration = 0.52;
uniform bool reduced_motion = false;
uniform int swatch_flash_palette_idx = -1;
uniform float swatch_flash_intensity : hint_range(0.0, 1.0) = 0.0;

uniform int highlighted_palette_idx = -1;
uniform int selected_palette_idx = -1;
uniform int hovered_region_id = 0;
uniform highp float current_time = 0.0;
uniform float living_breath : hint_range(0.0, 1.0) = 0.0;
uniform float lineart_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float reveal_progress : hint_range(0.0, 1.0) = 0.0;

varying float v_layer_alpha;

void vertex() {
	v_layer_alpha = COLOR.a;
}

vec3 resolve_reveal_rgb(vec3 flat_rgb, vec3 art_rgb, float canonical_luma) {
	if (!has_art_color) {
		return flat_rgb;
	}
	if (use_art_color_direct) {
		return art_rgb;
	}
	float art_luma = dot(art_rgb, vec3(0.299, 0.587, 0.114));
	float shade = clamp(art_luma / max(canonical_luma, 0.08), 0.52, 1.48);
	return clamp(flat_rgb * shade, vec3(0.0), vec3(1.0));
}

vec3 shade_ink(vec3 rgb, int tex_id, vec2 uv) {
	vec3 cotton = texture(paper_grain_tex, uv * 4.0).rgb;
	vec3 cotton_detail = texture(paper_grain_tex, uv * 8.5).rgb;
	float grain_fine = mix(cotton.r, cotton_detail.b, 0.35);
	float grain_coarse = cotton.g;
	float micro_fiber = cotton_detail.b;

	if (tex_id == 0) {
		// 0: Smooth Watercolor — clean velvety wash with subtle organic edge settling
		float mod_wc = mix(0.94, 1.04, grain_coarse * 0.62 + grain_fine * 0.28 + micro_fiber * 0.10);
		return clamp(rgb * mod_wc, vec3(0.0), vec3(1.0));
	} else if (tex_id == 1) {
		// 1: Cold-Press Paper — pronounced tactile cotton-rag tooth + dry-brush micro-fiber lift
		float tooth = mix(0.78, 1.11, grain_fine * 0.70 + grain_coarse * 0.30);
		float fiber_lift = smoothstep(0.54, 0.94, 1.0 - micro_fiber) * 0.16;
		vec3 lifted = mix(rgb, paper_base_rgb, fiber_lift);
		return clamp(lifted * tooth, vec3(0.0), vec3(1.0));
	} else if (tex_id == 2) {
		// 2: Metallic Foil — brushed diagonal metallic sheen bands + warm gold/silver specular + micro-flake shimmer
		float diag = sin((uv.x * 0.85 + uv.y * 0.55) * 16.0 + grain_coarse * 1.6);
		float sheen = smoothstep(0.25, 0.95, diag) * 0.45;
		float flake = smoothstep(0.68, 0.98, grain_fine) * 0.18;
		vec3 highlight = mix(rgb, vec3(1.0, 0.97, 0.88), 0.72);
		vec3 base_metal = rgb * mix(0.86, 1.08, grain_coarse) + vec3(flake);
		return clamp(mix(base_metal, highlight, sheen), vec3(0.0), vec3(1.0));
	} else {
		// 3: Stained Glass — rich jewel saturation boost + luminous backlit caustics + radial glass radiance
		float caustic = 0.5 + 0.5 * sin(uv.x * 20.0 + grain_coarse * 4.2) * cos(uv.y * 20.0 - grain_fine * 3.4);
		float radial = 1.0 - clamp(length(uv - vec2(0.5)) * 0.9, 0.0, 0.45);
		vec3 vivid = pow(max(rgb, vec3(0.001)), vec3(0.78));
		float lum = dot(vivid, vec3(0.299, 0.587, 0.114));
		vivid = clamp(mix(vec3(lum), vivid, 1.28), vec3(0.0), vec3(1.0));
		return clamp(vivid * mix(0.82, 1.24, caustic * 0.75 + grain_fine * 0.25) * mix(0.92, 1.12, radial), vec3(0.0), vec3(1.0));
	}
}

void fragment() {
	float layer_alpha = v_layer_alpha;

	ivec2 sz = textureSize(id_map_tex, 0);
	ivec2 px = clamp(ivec2(UV * vec2(sz)), ivec2(0), sz - ivec2(1));
	vec4 id_px = texelFetch(id_map_tex, px, 0);
	highp int id = int(round(id_px.r * 255.0)) + (int(round(id_px.g * 255.0)) << 8);

	vec4 raw_ink = texture(lineart_tex, UV);
	float ink_fw = clamp(fwidth(raw_ink.a) * 0.65, 0.03, 0.22);
	vec4 ink = vec4(raw_ink.rgb, smoothstep(0.48 - ink_fw, 0.48 + ink_fw, raw_ink.a));
	vec3 paper_sample = texture(paper_grain_tex, UV * 4.0).rgb;
	float paper_grain = paper_sample.r * 0.50 + paper_sample.g * 0.32 + paper_sample.b * 0.18;
	float paper_grain_mod = mix(0.955, 1.025, paper_grain);
	float eff_ink_a = ink.a * lineart_opacity;

	if (id == 0) {
		if (is_base_layer) {
			vec3 base_rgb = paper_base_rgb * paper_grain_mod;
			vec3 out_rgb = mix(base_rgb, ink.rgb, eff_ink_a);
			COLOR = vec4(out_rgb, 1.0 * layer_alpha);
		} else {
			COLOR = vec4(ink.rgb, eff_ink_a * layer_alpha);
		}
	} else {
		ivec2 lut_coord = ivec2(id & 255, id >> 8);
		vec4 committed = texelFetch(lut_color_tex, lut_coord, 0);
		vec4 meta_px = texelFetch(lut_meta_tex, lut_coord, 0);
		vec3 art_rgb = has_art_color ? texture(art_color_tex, UV).rgb : vec3(1.0);
		float canonical_luma = meta_px.g > 0.01 ? meta_px.g : 0.5;

		int prev_a = int(round(committed.a * 255.0));
		vec3 prev_rgb = (prev_a == 0)
			? (paper_base_rgb * paper_grain_mod)
			: shade_ink(committed.rgb, prev_a - 1, UV);

		vec3 fill_rgb = prev_rgb;
		float bloom_cov = 0.0;

		for (int i = 0; i < 32; i++) {
			if (bloom_region_ids[i] == id) {
				float elapsed = max(0.0, current_time - bloom_origins[i].z);
				float t = clamp(elapsed / max(bloom_duration, 0.001), 0.0, 1.0);
				int target_tex_id = clamp(int(round(bloom_colors[i].a * 255.0)) - 1, 0, 3);
				vec3 target_rgb = shade_ink(bloom_colors[i].rgb, target_tex_id, UV);

				if (reduced_motion) {
					bloom_cov = t;
					fill_rgb = mix(prev_rgb, target_rgb, t);
				} else {
					float wave = 0.22 * t + 0.98 * t * t * t;
					float grain_hi = texture(paper_grain_tex, UV * 11.5).g;
					float wave_noise = paper_grain * 0.65 + grain_hi * 0.35;
					float warp_amp = 0.055 * smoothstep(0.0, 0.14, t);
					float noise_warp = (wave_noise - 0.5) * warp_amp;
					float dist = distance(UV, bloom_origins[i].xy) + noise_warp;
					float bloom_mask = 1.0 - smoothstep(wave - 0.032, wave + 0.018, dist);
					if (t >= 0.999) {
						bloom_mask = 1.0;
					}
					bloom_cov = bloom_mask;
					float ring_d = (dist - (wave - 0.008)) / 0.016;
					float wet_ring = exp(-(ring_d * ring_d)) * (1.0 - t * 0.65) * 0.28;
					fill_rgb = mix(prev_rgb, target_rgb, bloom_mask) * (1.0 - wet_ring);
				}
				break;
			}
		}

		// High-contrast diagonal hatch highlight on unfilled regions matching the currently selected swatch
		int target_palette_idx = int(round(meta_px.r * 255.0));
		float unfilled_vis = 1.0 - bloom_cov;
		if (selected_palette_idx >= 1 && target_palette_idx == selected_palette_idx && prev_a == 0 && unfilled_vis > 0.001) {
			float diag_a = abs(fract((FRAGCOORD.x + FRAGCOORD.y) / 14.0) - 0.5);
			float hatch_line = 1.0 - smoothstep(0.10, 0.18, diag_a);
			float sel_pulse = reduced_motion ? 0.5 : (0.5 + 0.5 * sin(current_time * 3.0));
			vec3 target_base = mix(vec3(0.68, 0.71, 0.76), vec3(0.60, 0.64, 0.71), sel_pulse);
			vec3 target_stripe = mix(vec3(0.47, 0.51, 0.58), vec3(0.39, 0.44, 0.52), sel_pulse);
			vec3 target_fill = mix(target_base, target_stripe, hatch_line);
			fill_rgb = mix(fill_rgb, target_fill, (0.86 + 0.08 * sel_pulse) * unfilled_vis);
		}

		// Hint pulse on unfilled regions matching the highlighted palette swatch
		if (highlighted_palette_idx >= 1 && target_palette_idx == highlighted_palette_idx && prev_a == 0 && unfilled_vis > 0.001) {
			float pulse = reduced_motion ? 0.5 : (0.5 + 0.5 * sin(current_time * 5.2));
			fill_rgb = mix(fill_rgb, vec3(0.95, 0.78, 0.35), (0.22 + 0.18 * pulse) * unfilled_vis);
		}

		// Apple Pencil hover rim/tint
		if (hovered_region_id == id && id > 0) {
			fill_rgb = mix(fill_rgb, vec3(0.24, 0.45, 0.85), 0.14);
		}

		// Living Canvas ("Quiet Breath") completion shimmer
		if (living_breath > 0.001 && !reduced_motion) {
			float caustic_wave = sin(UV.x * 4.5 + UV.y * 3.0 - current_time * 0.45) * 0.5 + 0.5;
			float caustic_soft = smoothstep(0.35, 0.95, caustic_wave);
			float lift = caustic_soft * 0.045 * living_breath;
			fill_rgb = clamp(fill_rgb + vec3(lift, lift * 0.96, lift * 0.86), vec3(0.0), vec3(1.0));
		}

		// Swatch-Complete Shimmer
		if (swatch_flash_palette_idx >= 1 && target_palette_idx == swatch_flash_palette_idx && swatch_flash_intensity > 0.001 && (prev_a > 0 || bloom_cov > 0.01)) {
			fill_rgb = clamp(mix(fill_rgb, vec3(1.0, 0.96, 0.84), 0.32 * swatch_flash_intensity), vec3(0.0), vec3(1.0));
		}

		// Bottom-up original artwork magic reveal (only after painting is finished)
		float reveal_mask = 0.0;
		if (has_art_color && reveal_progress > 0.001 && prev_a > 0) {
			if (reveal_progress >= 0.999) {
				reveal_mask = 1.0;
			} else {
				float wave_y = 1.08 - reveal_progress * 1.16;
				float warped_y = UV.y + (paper_grain - 0.5) * 0.035;
				reveal_mask = smoothstep(wave_y - 0.045, wave_y + 0.035, warped_y);
				float band_d = (warped_y - wave_y) / 0.028;
				float shimmer = exp(-(band_d * band_d)) * 0.36;
				fill_rgb = clamp(mix(fill_rgb, vec3(1.0, 0.95, 0.80), shimmer), vec3(0.0), vec3(1.0));
			}
			vec3 reveal_target = resolve_reveal_rgb(committed.rgb, art_rgb, canonical_luma);
			if (!use_art_color_direct) {
				reveal_target = shade_ink(reveal_target, prev_a - 1, UV);
			}
			fill_rgb = mix(fill_rgb, reveal_target, reveal_mask);
		}

		// Suppress synthetic region outlines once transformed into the authentic original artwork
		float line_suppress = (has_art_color && use_art_color_direct) ? (1.0 - reveal_mask) : (1.0 - reveal_mask * 0.85);
		vec3 out_rgb = mix(fill_rgb, ink.rgb, eff_ink_a * line_suppress);
		COLOR = vec4(out_rgb, 1.0 * layer_alpha);
	}
}
