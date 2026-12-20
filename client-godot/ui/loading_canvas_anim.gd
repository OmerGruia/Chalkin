class_name LoadingCanvasAnim
extends Control

const CYCLE_SEC := 2.4
const STATIC_HERO_T := 0.58

var _tokens: Dictionary = {}
var _is_night: bool = false
var _reduced_motion: bool = false
var _playing: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(220, 128)


func configure(tokens: Dictionary, reduced_motion: bool, is_night: bool = false) -> void:
	_tokens = tokens
	_reduced_motion = reduced_motion
	_is_night = is_night
	if _reduced_motion:
		_elapsed = STATIC_HERO_T * CYCLE_SEC
	queue_redraw()


func start() -> void:
	_playing = true
	_elapsed = (STATIC_HERO_T * CYCLE_SEC) if _reduced_motion else 0.0
	queue_redraw()


func stop() -> void:
	_playing = false


func advance(delta: float) -> void:
	if not _reduced_motion:
		_elapsed += delta
		queue_redraw()


func get_elapsed() -> float:
	return _elapsed


func _process(delta: float) -> void:
	if visible and _playing and not _reduced_motion:
		advance(delta)


func _ease_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	var inv := 1.0 - c
	return 1.0 - inv * inv * inv


func _ribbon_point(card_rect: Rect2, start_x: float, end_x: float, base_y: float, slope: float, amp: float, phase: float, u: float) -> Vector2:
	var x := lerpf(start_x, end_x, u)
	var y := base_y + slope * u + sin(u * TAU * 1.15 + phase) * amp
	return Vector2(card_rect.position.x + x, card_rect.position.y + y)


func _draw() -> void:
	var card_size := Vector2(156.0, 96.0)
	var origin := (size - card_size) * 0.5
	var card_rect := Rect2(origin, card_size)

	var surface: Color = _tokens.get("surface", Color("#FFFDF8"))
	var border: Color = _tokens.get("border", Color("#D9CEBE"))
	var accent: Color = _tokens.get("accent", Color("#3D5A80"))

	# Subtle card shadow (12% opacity, offset 0,4)
	var shadow_sb := StyleBoxFlat.new()
	shadow_sb.bg_color = Color(0.0, 0.0, 0.0, 0.12 if not _is_night else 0.28)
	shadow_sb.set_corner_radius_all(8)
	draw_style_box(shadow_sb, Rect2(card_rect.position + Vector2(0.0, 4.0), card_size))

	# Mini paper card
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = surface
	card_sb.border_color = border
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(8)
	draw_style_box(card_sb, card_rect)

	var t: float = STATIC_HERO_T if _reduced_motion else (fmod(_elapsed, CYCLE_SEC) / CYCLE_SEC)
	var fade := 1.0
	if t >= 0.84:
		fade = clampf(1.0 - (t - 0.84) / 0.16, 0.0, 1.0)

	var terracotta := Color("#D98266") if _is_night else Color("#C86D51")
	var ochre := Color("#E2B66D") if _is_night else Color("#D4A359")
	var sage_base := Color("#84A88B") if _is_night else Color("#6E8F74")
	var sage := sage_base.lerp(accent, 0.18)

	var strokes: Array[Dictionary] = [
		{
			"t0": 0.00,
			"t1": 0.14,
			"color": terracotta,
			"start_x": 18.0,
			"end_x": 134.0,
			"base_y": 29.0,
			"slope": -4.0,
			"amp": 3.2,
			"phase": 0.2,
		},
		{
			"t0": 0.18,
			"t1": 0.32,
			"color": ochre,
			"start_x": 22.0,
			"end_x": 138.0,
			"base_y": 50.0,
			"slope": 3.5,
			"amp": 2.8,
			"phase": 1.6,
		},
		{
			"t0": 0.36,
			"t1": 0.50,
			"color": sage,
			"start_x": 18.0,
			"end_x": 132.0,
			"base_y": 71.0,
			"slope": -3.0,
			"amp": 3.0,
			"phase": 2.9,
		},
	]

	var active_tip := _ribbon_point(card_rect, 18.0, 134.0, 29.0, -4.0, 3.2, 0.2, 0.0)
	var active_color: Color = terracotta
	var lift := 0.0

	for i in range(strokes.size()):
		var s: Dictionary = strokes[i]
		var t0: float = s["t0"]
		var t1: float = s["t1"]
		var col: Color = s["color"]
		var local_raw := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
		var prog := _ease_out_cubic(local_raw)
		if prog > 0.005:
			var steps := maxi(4, int(round(20.0 * prog)))
			var passes := [
				{"dy": 0.0, "w": 19.0, "a": 0.20},
				{"dy": -1.5, "w": 14.5, "a": 0.30},
				{"dy": 1.4, "w": 12.0, "a": 0.38},
			]
			for p in passes:
				var pts := PackedVector2Array()
				var dy: float = p["dy"]
				for k in range(steps + 1):
					var u := (float(k) / float(steps)) * prog
					var pt := _ribbon_point(card_rect, s["start_x"], s["end_x"], s["base_y"] + dy, s["slope"], s["amp"], s["phase"], u)
					pts.append(pt)
				if pts.size() >= 2:
					var pass_col := Color(col.r, col.g, col.b, float(p["a"]) * fade)
					draw_polyline(pts, pass_col, float(p["w"]), true)

	# Compute brush position and active pigment (synced directly to non-overlapping stroke intervals)
	if t < strokes[0]["t1"]:
		var u0 := _ease_out_cubic(clampf((t - strokes[0]["t0"]) / (strokes[0]["t1"] - strokes[0]["t0"]), 0.0, 1.0))
		active_tip = _ribbon_point(card_rect, strokes[0]["start_x"], strokes[0]["end_x"], strokes[0]["base_y"], strokes[0]["slope"], strokes[0]["amp"], strokes[0]["phase"], u0)
		active_color = strokes[0]["color"]
		lift = 0.0
	elif t < strokes[1]["t0"]:
		var g0 := clampf((t - strokes[0]["t1"]) / (strokes[1]["t0"] - strokes[0]["t1"]), 0.0, 1.0)
		var p_from0 := _ribbon_point(card_rect, strokes[0]["start_x"], strokes[0]["end_x"], strokes[0]["base_y"], strokes[0]["slope"], strokes[0]["amp"], strokes[0]["phase"], 1.0)
		var p_to0 := _ribbon_point(card_rect, strokes[1]["start_x"], strokes[1]["end_x"], strokes[1]["base_y"], strokes[1]["slope"], strokes[1]["amp"], strokes[1]["phase"], 0.0)
		active_tip = p_from0.lerp(p_to0, _ease_out_cubic(g0))
		active_color = strokes[0]["color"].lerp(strokes[1]["color"], g0)
		lift = sin(g0 * PI) * 8.0
	elif t < strokes[1]["t1"]:
		var u1 := _ease_out_cubic(clampf((t - strokes[1]["t0"]) / (strokes[1]["t1"] - strokes[1]["t0"]), 0.0, 1.0))
		active_tip = _ribbon_point(card_rect, strokes[1]["start_x"], strokes[1]["end_x"], strokes[1]["base_y"], strokes[1]["slope"], strokes[1]["amp"], strokes[1]["phase"], u1)
		active_color = strokes[1]["color"]
		lift = 0.0
	elif t < strokes[2]["t0"]:
		var g1 := clampf((t - strokes[1]["t1"]) / (strokes[2]["t0"] - strokes[1]["t1"]), 0.0, 1.0)
		var p_from1 := _ribbon_point(card_rect, strokes[1]["start_x"], strokes[1]["end_x"], strokes[1]["base_y"], strokes[1]["slope"], strokes[1]["amp"], strokes[1]["phase"], 1.0)
		var p_to1 := _ribbon_point(card_rect, strokes[2]["start_x"], strokes[2]["end_x"], strokes[2]["base_y"], strokes[2]["slope"], strokes[2]["amp"], strokes[2]["phase"], 0.0)
		active_tip = p_from1.lerp(p_to1, _ease_out_cubic(g1))
		active_color = strokes[1]["color"].lerp(strokes[2]["color"], g1)
		lift = sin(g1 * PI) * 8.0
	elif t < strokes[2]["t1"]:
		var u2 := _ease_out_cubic(clampf((t - strokes[2]["t0"]) / (strokes[2]["t1"] - strokes[2]["t0"]), 0.0, 1.0))
		active_tip = _ribbon_point(card_rect, strokes[2]["start_x"], strokes[2]["end_x"], strokes[2]["base_y"], strokes[2]["slope"], strokes[2]["amp"], strokes[2]["phase"], u2)
		active_color = strokes[2]["color"]
		lift = 0.0
	else:
		# Rest gently near the right corner of the third stroke
		var end_pt := _ribbon_point(card_rect, strokes[2]["start_x"], strokes[2]["end_x"], strokes[2]["base_y"], strokes[2]["slope"], strokes[2]["amp"], strokes[2]["phase"], 1.0)
		var rest_pt := card_rect.position + Vector2(142.0, 74.0)
		var rest_mix := _ease_out_cubic(clampf((t - strokes[2]["t1"]) / 0.12, 0.0, 1.0))
		active_tip = end_pt.lerp(rest_pt, rest_mix)
		active_color = strokes[2]["color"]
		lift = sin(clampf((t - strokes[2]["t1"]) / 0.34, 0.0, 1.0) * PI) * 3.5

	_draw_brush(active_tip + Vector2(0.0, -lift), active_color, fade)


func _draw_brush(tip: Vector2, pigment: Color, fade: float) -> void:
	# Unit vector pointing up-right along the handle axis
	var dir := Vector2(0.68, -0.73).normalized()
	var nrm := Vector2(-dir.y, dir.x)

	# Soft brush shadow on card
	var sh_p0 := tip + Vector2(2.0, 4.0)
	var sh_p1 := sh_p0 + dir * 24.0
	draw_line(sh_p0, sh_p1, Color(0.0, 0.0, 0.0, 0.10 * fade), 6.0, true)

	# Tapered bristle tip
	var bristle_base := tip + dir * 13.0
	var bristle_poly := PackedVector2Array([
		tip,
		tip + dir * 5.0 + nrm * 3.6,
		bristle_base + nrm * 3.2,
		bristle_base - nrm * 3.2,
		tip + dir * 5.0 - nrm * 3.6,
	])
	var bristle_col := Color(pigment.r, pigment.g, pigment.b, 0.96 * fade)
	draw_colored_polygon(bristle_poly, bristle_col)

	# Metallic ferrule
	var ferrule_end := bristle_base + dir * 9.0
	var ferrule_poly := PackedVector2Array([
		bristle_base + nrm * 3.4,
		ferrule_end + nrm * 3.2,
		ferrule_end - nrm * 3.2,
		bristle_base - nrm * 3.4,
	])
	draw_colored_polygon(ferrule_poly, Color("#B8B0A4", fade))

	# Wooden handle
	var handle_end := ferrule_end + dir * 32.0
	var handle_poly := PackedVector2Array([
		ferrule_end + nrm * 3.0,
		handle_end + nrm * 1.4,
		handle_end - nrm * 1.4,
		ferrule_end - nrm * 3.0,
	])
	draw_colored_polygon(handle_poly, Color("#8C6245", fade))
	draw_circle(handle_end, 1.5, Color("#8C6245", fade))
