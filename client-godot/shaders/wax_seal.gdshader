shader_type canvas_item;
// A poured wax seal: uneven rim, pressed disc, raised camellia. `lift` 0 = on the
// paper; larger = held above it (the shadow moves away and softens).

uniform float lift : hint_range(0.0, 1.0) = 0.0;
uniform float pour : hint_range(0.0, 1.0) = 1.0; // how far the wax has spread
uniform float press : hint_range(0.0, 1.0) = 1.0; // 0 = a smooth pool, 1 = stamped
uniform float sheen = -2.0; // a band of light, by its place across the seal
uniform vec3 wax = vec3(0.690, 0.220, 0.170);

const float QUAD = 1.30; // quad half size in seal units, leaves room for the shadow

float rim_radius(float a) {
	float pool = 0.80 + 0.05 * sin(a * 2.0 + 1.1) + 0.03 * sin(a * 7.0 + TIME * 3.0 * (1.0 - pour));
	float pressed = 0.90 + 0.030 * sin(a * 3.0 + 0.7) + 0.024 * sin(a * 5.0 + 2.1) + 0.014 * sin(a * 9.0 + 4.0);
	return mix(pool, pressed, press) * mix(0.10, 1.0, pour);
}

float height_at(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float inside = rim_radius(a) - r;
	float pool = 0.30 * (1.0 - pow(1.0 - clamp(inside / 0.42, 0.0, 1.0), 2.5));
	if (press <= 0.0) {
		return pool;
	}
	float h = 0.34 * smoothstep(0.0, 0.17, inside);
	h -= 0.17 * (1.0 - smoothstep(0.60, 0.67, r));
	h += 0.07 * (1.0 - smoothstep(0.0, 0.030, abs(r - 0.555)));
	// Two rows of petals and a raised heart.
	for (int k = 0; k < 2; k++) {
		float n = k == 0 ? 6.0 : 5.0;
		float turn = k == 0 ? 0.0 : 0.5;
		float len = k == 0 ? 0.455 : 0.285;
		float sector = 6.2831853 / n;
		float pa = mod(a + turn, sector) - sector * 0.5;
		float edge = len * (0.72 + 0.28 * cos(pa * n * 0.5) - 0.10 * smoothstep(0.62, 1.0, 1.0 - abs(pa) / sector * 4.0));
		float petal = smoothstep(edge, edge - 0.055, r);
		float cup = 0.55 + 0.45 * smoothstep(0.08, len, r);
		float crease = 1.0 - 0.75 * smoothstep(0.38, 0.5, abs(pa) / sector);
		h += (k == 0 ? 0.085 : 0.075) * petal * cup * crease;
	}
	h += 0.07 * smoothstep(0.10, 0.03, r);
	return mix(pool, h, press);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * QUAD;
	float r = length(p);
	float aa = fwidth(r) * 1.2 + 0.001;
	float body = smoothstep(-aa, aa, rim_radius(atan(p.y, p.x)) - r);

	vec2 sp = p - vec2(0.03, 0.06) - vec2(0.05, 0.17) * lift;
	float soft = 0.10 + 0.22 * lift;
	float shadow = smoothstep(-soft, soft * 0.6, rim_radius(atan(sp.y, sp.x)) - length(sp)) * mix(0.42, 0.20, lift);

	float e = 0.016;
	float h = height_at(p);
	vec3 n = normalize(vec3(h - height_at(p + vec2(e, 0.0)), h - height_at(p + vec2(0.0, e)), e * 0.62));
	vec3 l = normalize(vec3(-0.50, -0.72, 0.78));
	float diff = clamp(dot(n, l), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 22.0);
	float mottle = sin(p.x * 5.0 + 1.3) * sin(p.y * 4.0 - 0.6) * 0.03;
	vec3 col = wax * (0.42 + 0.80 * diff + mottle) + vec3(1.0, 0.86, 0.78) * spec * 0.30;
	col += vec3(1.0, 0.84, 0.62) * 0.55 * smoothstep(0.34, 0.0, abs(p.x * 0.8 + p.y * 0.5 - sheen)) * (0.35 + 0.65 * diff);
	float alpha = max(body, shadow);
	COLOR = vec4(mix(vec3(0.12, 0.05, 0.03), col, body), alpha * COLOR.a);
}
