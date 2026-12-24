shader_type canvas_item;
// Rounds a picture's corners without a second render pass (clip_children needs one each).

uniform vec2 rect_size = vec2(100.0);
uniform vec4 radii = vec4(12.0); // top left, top right, bottom right, bottom left
uniform float crop = 0.0; // share trimmed off every edge

varying vec2 pos;

void vertex() {
	pos = VERTEX;
	UV = 0.5 + (UV - 0.5) * (1.0 - 2.0 * crop);
}

void fragment() {
	vec2 p = pos - rect_size * 0.5;
	float r = p.y < 0.0 ? (p.x < 0.0 ? radii.x : radii.y) : (p.x > 0.0 ? radii.z : radii.w);
	vec2 q = abs(p) - rect_size * 0.5 + r;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	if (r > 0.0) {
		COLOR.a *= clamp(0.5 - d / max(fwidth(d), 0.001), 0.0, 1.0);
	}
}
