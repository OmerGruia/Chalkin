shader_type canvas_item;

uniform sampler2D id_map_tex : filter_nearest;
uniform sampler2D lineart_tex : source_color, filter_linear_mipmap;
uniform sampler2D lut_color_tex : filter_nearest;
uniform sampler2D lut_meta_tex : filter_nearest;
uniform sampler2D paper_grain_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D art_color_tex : source_color, filter_linear_mipmap;

uniform bool is_base_layer = true;
uniform bool soft_lineart = false;
uniform bool has_art_color = false;
uniform bool use_art_color_direct = false;
uniform vec3 paper_base_rgb = vec3(0.988, 0.980, 0.969);

uniform highp vec3 bloom_origins[32];
uniform highp int bloom_region_ids[32];
uniform vec4 bloom_colors[32];
uniform int active_bloom_count = 0;
uniform float bloom_duration = 0.52;
uniform bool reduced_motion = false;
uniform int swatch_flash_palette_idx = -1;
uniform float swatch_flash_intensity : hint_range(0.0, 1.0) = 0.0;

uniform int highlighted_palette_idx = -1;
// When > 0, the hint pulse marks only this region (the one the camera moved to);
// otherwise it marks every region of highlighted_palette_idx (first-session coach).
uniform highp int hint_region_id = 0;
uniform int selected_palette_idx = -1;
uniform highp int hovered_region_id = 0;
uniform highp float current_time = 0.0;
uniform float living_breath : hint_range(0.0, 1.0) = 0.0;
uniform float lineart_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float reveal_progress : hint_range(0.0, 1.0) = 0.0;
// 1 = every painted region is back to bare paper (soft start of the replay).
uniform float fill_fade : hint_range(0.0, 1.0) = 0.0;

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

vec3 apply_soft_volume(vec3 flat_rgb, vec3 art_rgb, float canonical_luma) {
	if (!has_art_color || !soft_lineart) {
		return flat_rgb;
	}
	float art_luma = dot(art_rgb, vec3(0.299, 0.587, 0.114));
	float ratio = clamp(art_luma / max(canonical_luma, 0.08), 0.76, 1.22);
	return clamp(mix(flat_rgb, flat_rgb * ratio, 0.45), vec3(0.0), vec3(1.0));
}

vec3 apply_wc_mod(vec3 rgb, float mod_wc) {
	return clamp(rgb * mod_wc, vec3(0.0), vec3(1.0));
}

void fragment() {
	float layer_alpha = v_layer_alpha;

	highp ivec2 sz = textureSize(id_map_tex, 0);
	float aspect_x = float(sz.x) / max(float(sz.y), 1.0);
	vec2 grain_uv = UV * vec2(aspect_x, 1.0);
	highp ivec2 px = clamp(ivec2(UV * vec2(sz)), ivec2(0), sz - ivec2(1));
	highp vec4 id_px = texelFetch(id_map_tex, px, 0);
	highp int id = int(round(id_px.r * 255.0)) + (int(round(id_px.g * 255.0)) << 8);

	vec4 raw_ink = texture(lineart_tex, UV);
	float ink_a;
	if (soft_lineart) {
		ink_a = clamp((raw_ink.a - 0.03) / 0.94, 0.0, 1.0);
	} else {
		float ink_fw = clamp(fwidth(raw_ink.a) * 0.65, 0.03, 0.22);
		ink_a = smoothstep(0.48 - ink_fw, 0.48 + ink_fw, raw_ink.a);
	}
	vec4 ink = vec4(raw_ink.rgb, ink_a);
	vec3 paper_sample = texture(paper_grain_tex, grain_uv * 4.0).rgb;
	vec3 cotton_detail = texture(paper_grain_tex, grain_uv * 8.5).rgb;
	bool need_art_color = has_art_color && (soft_lineart || reveal_progress > 0.001);
	vec3 art_rgb = need_art_color ? texture(art_color_tex, UV).rgb : vec3(1.0);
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
		highp ivec2 lut_sz = textureSize(lut_color_tex, 0);
		highp ivec2 lut_coord = clamp(ivec2(id & 255, id >> 8), ivec2(0), lut_sz - ivec2(1));
		highp vec4 committed = texelFetch(lut_color_tex, lut_coord, 0);
		highp vec4 meta_px = texelFetch(lut_meta_tex, lut_coord, 0);
		float canonical_luma = meta_px.g > 0.01 ? meta_px.g : 0.5;

		// Single pair of grain fetches reused across committed, bloom, and reveal paths
		float grain_fine = mix(paper_sample.r, cotton_detail.b, 0.35);
		float mod_wc = mix(0.94, 1.04, paper_sample.g * 0.62 + grain_fine * 0.28 + cotton_detail.b * 0.10);

		highp int prev_a = int(round(committed.a * 255.0));
		vec3 prev_rgb = (prev_a == 0)
			? (paper_base_rgb * paper_grain_mod)
			: apply_wc_mod(apply_soft_volume(committed.rgb, art_rgb, canonical_luma), mod_wc);

		vec3 fill_rgb = prev_rgb;
		float bloom_cov = 0.0;

		if (active_bloom_count > 0) {
			for (int i = 0; i < 32; i++) {
				if (i >= active_bloom_count) {
					break;
				}
				if (bloom_region_ids[i] == id) {
					float elapsed = max(0.0, current_time - bloom_origins[i].z);
					float t = clamp(elapsed / max(bloom_duration, 0.001), 0.0, 1.0);
					vec3 target_rgb = apply_wc_mod(apply_soft_volume(bloom_colors[i].rgb, art_rgb, canonical_luma), mod_wc);

					if (reduced_motion) {
						bloom_cov = t;
						fill_rgb = mix(prev_rgb, target_rgb, t);
					} else {
						float wave = 0.22 * t + 0.98 * t * t * t;
						float grain_hi = textureLod(paper_grain_tex, grain_uv * 11.5, 0.0).g;
						float wave_noise = paper_grain * 0.65 + grain_hi * 0.35;
						float warp_amp = 0.055 * smoothstep(0.0, 0.14, t);
						float noise_warp = (wave_noise - 0.5) * warp_amp;
						vec2 bdelta = (UV - bloom_origins[i].xy) * vec2(aspect_x, 1.0);
						float dist = length(bdelta) + noise_warp;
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
		}

		// High-contrast diagonal hatch highlight on unfilled regions matching the currently selected swatch (UV-space for Retina consistency)
		highp int target_palette_idx = int(round(meta_px.r * 255.0));
		float unfilled_vis = 1.0 - bloom_cov;
		if (selected_palette_idx >= 1 && target_palette_idx == selected_palette_idx && prev_a == 0 && unfilled_vis > 0.001) {
			float diag_a = abs(fract((grain_uv.x + grain_uv.y) * 56.0) - 0.5);
			float hatch_line = 1.0 - smoothstep(0.10, 0.18, diag_a);
			float sel_pulse = reduced_motion ? 0.5 : (0.5 + 0.5 * sin(current_time * 3.0));
			vec3 target_base = mix(vec3(0.68, 0.71, 0.76), vec3(0.60, 0.64, 0.71), sel_pulse);
			vec3 target_stripe = mix(vec3(0.47, 0.51, 0.58), vec3(0.39, 0.44, 0.52), sel_pulse);
			vec3 target_fill = mix(target_base, target_stripe, hatch_line);
			fill_rgb = mix(fill_rgb, target_fill, (0.86 + 0.08 * sel_pulse) * unfilled_vis);
		}

		// Hint pulse: the single hinted region, or every region of the highlighted swatch
		bool hint_single = hint_region_id > 0;
		bool hint_hit = highlighted_palette_idx >= 1 && (hint_single ? (id == hint_region_id) : (target_palette_idx == highlighted_palette_idx));
		if (hint_hit && prev_a == 0 && unfilled_vis > 0.001) {
			float pulse = reduced_motion ? 0.5 : (0.5 + 0.5 * sin(current_time * 5.2));
			vec3 hint_rgb = hint_single ? vec3(1.0, 0.86, 0.45) : vec3(0.95, 0.78, 0.35);
			float hint_amt = hint_single ? (0.35 + 0.25 * pulse) : (0.22 + 0.18 * pulse);
			fill_rgb = mix(fill_rgb, hint_rgb, hint_amt * unfilled_vis);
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
				reveal_target = apply_wc_mod(reveal_target, mod_wc);
			}
			fill_rgb = mix(fill_rgb, reveal_target, reveal_mask);
		}

		// Suppress synthetic region outlines once transformed into the authentic original artwork
		float line_suppress = (has_art_color && use_art_color_direct) ? (1.0 - reveal_mask) : (1.0 - reveal_mask * 0.85);
		if (fill_fade > 0.001) {
			fill_rgb = mix(fill_rgb, paper_base_rgb * paper_grain_mod, fill_fade);
			line_suppress = mix(line_suppress, 1.0, fill_fade);
		}
		vec3 out_rgb = mix(fill_rgb, ink.rgb, eff_ink_a * line_suppress);
		COLOR = vec4(out_rgb, 1.0 * layer_alpha);
	}
}
