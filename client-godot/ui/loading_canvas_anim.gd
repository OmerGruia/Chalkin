class_name LoadingCanvasAnim
extends Control

const CYCLE_SEC := 1.8
const STATIC_HERO_T := 0.72

var _tokens: Dictionary = {}
var _is_night: bool = false
var _reduced_motion: bool = false
var _playing: bool = false
var _elapsed: float = 0.0

var _strokes: Array[Dictionary] = []
var _washes: Array[Dictionary] = []
var _total_length: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(220, 128)
	_build_botanical_geometry()


func configure(tokens: Dictionary, reduced_motion: bool, is_night: bool = false) -> void:
	_tokens = tokens
	_reduced_motion = reduced_motion
	_is_night = is_night
	if _strokes.is_empty():
		_build_botanical_geometry()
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


func _cubic_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int = 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var inv := 1.0 - u
		var pt := inv * inv * inv * p0 + 3.0 * inv * inv * u * p1 + 3.0 * inv * u * u * p2 + u * u * u * p3
		pts.append(pt)
	return pts


func _polyline_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


func _slice_polyline(pts: PackedVector2Array, max_len: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty() or max_len <= 0.0:
		return out
	out.append(pts[0])
	var accum := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if accum + seg <= max_len:
			out.append(pts[i])
			accum += seg
		else:
			var remain := max_len - accum
			if seg > 0.0001:
				out.append(pts[i - 1].lerp(pts[i], remain / seg))
			break
	return out


func _make_leaf(base: Vector2, tip: Vector2, bulge: float) -> Dictionary:
	var axis := tip - base
	var perp := Vector2(-axis.y, axis.x).normalized() * bulge
	var side_a := _cubic_bezier(base, base + axis * 0.28 + perp, tip - axis * 0.28 + perp * 0.72, tip, 14)
	var side_b := _cubic_bezier(tip, tip - axis * 0.26 - perp * 0.65, base + axis * 0.30 - perp * 0.88, base, 14)
	var vein := _cubic_bezier(base, base + axis * 0.45 + perp * 0.08, tip - axis * 0.25, tip.lerp(base, 0.14), 10)
	var poly := PackedVector2Array()
	for p in side_a:
		poly.append(p)
	for i in range(1, side_b.size() - 1):
		poly.append(side_b[i])
	return {"outline_a": side_a, "outline_b": side_b, "vein": vein, "poly": poly, "center": base.lerp(tip, 0.52)}


func _add_stroke(pts: PackedVector2Array, width: float) -> void:
	var ln := _polyline_length(pts)
	_strokes.append({"pts": pts, "len": ln, "width": width})
	_total_length += ln


func _build_botanical_geometry() -> void:
	_strokes.clear()
	_washes.clear()
	_total_length = 0.0

	# Normalized coordinates inside 220x128 (centered around 110, 64)
	var stem := _cubic_bezier(
		Vector2(48.0, 108.0),
		Vector2(78.0, 82.0),
		Vector2(118.0, 64.0),
		Vector2(158.0, 38.0),
		24
	)
	_add_stroke(stem, 2.2)

	var leaves := [
		{"base": Vector2(72.0, 90.0), "tip": Vector2(62.0, 50.0), "bulge": 12.5, "delay": 0.40},
		{"base": Vector2(92.0, 77.0), "tip": Vector2(130.0, 96.0), "bulge": -12.0, "delay": 0.44},
		{"base": Vector2(112.0, 64.0), "tip": Vector2(102.0, 26.0), "bulge": 11.5, "delay": 0.48},
		{"base": Vector2(132.0, 52.0), "tip": Vector2(168.0, 69.0), "bulge": -10.5, "delay": 0.52},
	]
	for lf in leaves:
		var geo := _make_leaf(lf["base"], lf["tip"], float(lf["bulge"]))
		_add_stroke(geo["outline_a"], 1.75)
		_add_stroke(geo["outline_b"], 1.75)
		_add_stroke(geo["vein"], 1.0)
		_washes.append({"poly": geo["poly"], "center": geo["center"], "kind": "leaf", "t0": float(lf["delay"])})

	# Delicate 3-petal blossom bud at stem tip
	var bud_base := Vector2(158.0, 38.0)
	var petal_l := _make_leaf(bud_base, Vector2(162.0, 12.0), -8.5)
	var petal_r := _make_leaf(bud_base, Vector2(182.0, 24.0), 8.5)
	var petal_c := _make_leaf(bud_base, Vector2(178.0, 14.0), 7.5)
	_add_stroke(petal_l["outline_a"], 1.7)
	_add_stroke(petal_l["outline_b"], 1.7)
	_add_stroke(petal_r["outline_a"], 1.7)
	_add_stroke(petal_r["outline_b"], 1.7)
	_add_stroke(petal_c["outline_a"], 1.6)
	_add_stroke(petal_c["outline_b"], 1.6)
	_washes.append({"poly": petal_l["poly"], "center": petal_l["center"], "kind": "petal", "t0": 0.54})
	_washes.append({"poly": petal_r["poly"], "center": petal_r["center"], "kind": "petal", "t0": 0.57})
	_washes.append({"poly": petal_c["poly"], "center": petal_c["center"], "kind": "core", "t0": 0.60})


func _ease_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	var inv := 1.0 - c
	return 1.0 - inv * inv * inv


func _draw() -> void:
	if _strokes.is_empty():
		_build_botanical_geometry()

	var base_size := Vector2(220.0, 128.0)
	var scale_f := minf(size.x / base_size.x, size.y / base_size.y) * 0.90
	scale_f = maxf(0.5, scale_f)
	var draw_size := base_size * scale_f
	var offset := (size - draw_size) * 0.5
	var stroke_scale := clampf(scale_f * 0.65, 1.0, 2.8)
	var ink: Color = _tokens.get("text", Color("#2B241E"))
	var accent: Color = _tokens.get("accent", Color("#3D5A80"))
	var sage := Color("#88AD8E") if _is_night else Color("#6E9173")
	var terracotta := Color("#E08A6C") if _is_night else Color("#C86B4E")
	var ochre := Color("#ECC068") if _is_night else Color("#D8A24A")

	var t: float = STATIC_HERO_T if _reduced_motion else (fmod(_elapsed, CYCLE_SEC) / CYCLE_SEC)
	var fade := 1.0
	if t >= 0.85:
		fade = clampf(1.0 - (t - 0.85) / 0.15, 0.0, 1.0)
	elif t < 0.04:
		fade = clampf(t / 0.04, 0.0, 1.0)

	# 1. Soft watercolor wash blooms behind the ink lineart
	for w in _washes:
		var t0: float = float(w["t0"])
		var wp := _ease_out_cubic(clampf((t - t0) / 0.22, 0.0, 1.0))
		if wp <= 0.005:
			continue
		var kind := str(w["kind"])
		var col: Color = sage if kind == "leaf" else (terracotta if kind == "petal" else ochre)
		var base_alpha := 0.42 if kind == "leaf" else (0.50 if kind == "petal" else 0.56)
		var ctr: Vector2 = w["center"]
		var raw_poly: PackedVector2Array = w["poly"]
		var scaled_poly := PackedVector2Array()
		var s := lerpf(0.28, 1.04, wp)
		for p in raw_poly:
			# Subtle organic watercolor bleed offset slightly off-center
			scaled_poly.append(offset + (ctr + (p - ctr) * s + Vector2(1.2, 0.9)) * scale_f)
		draw_colored_polygon(scaled_poly, Color(col.r, col.g, col.b, base_alpha * wp * fade))

		var inner_poly := PackedVector2Array()
		var s_in := lerpf(0.20, 0.72, wp)
		for p in raw_poly:
			inner_poly.append(offset + (ctr + (p - ctr) * s_in - Vector2(0.8, 0.6)) * scale_f)
		draw_colored_polygon(inner_poly, Color(col.r, col.g, col.b, base_alpha * 0.55 * wp * fade))

	# 2. Progressive ink sketch-in with moving nib dot
	var draw_progress := _ease_out_cubic(clampf(t / 0.50, 0.0, 1.0))
	var budget := _total_length * draw_progress
	var nib_pos := offset + Vector2(48.0, 108.0) * scale_f
	var ink_col := Color(ink.r, ink.g, ink.b, 0.84 * fade)

	for st in _strokes:
		if budget <= 0.0:
			break
		var pts: PackedVector2Array = st["pts"]
		var ln: float = float(st["len"])
		var w: float = float(st["width"]) * stroke_scale
		var seg_pts: PackedVector2Array = pts if budget >= ln else _slice_polyline(pts, budget)
		if seg_pts.size() >= 2:
			var shifted := PackedVector2Array()
			for p in seg_pts:
				shifted.append(offset + p * scale_f)
			draw_polyline(shifted, ink_col, w, true)
			nib_pos = shifted[shifted.size() - 1]
		budget -= ln

	# 3. Delicate brass/accent nib dot tracing the active stroke head
	if t < 0.54:
		var nib_alpha := fade * (1.0 - clampf((t - 0.48) / 0.06, 0.0, 1.0))
		var nib_r := 3.0 * stroke_scale
		draw_circle(nib_pos, nib_r * 1.85, Color(accent.r, accent.g, accent.b, 0.22 * nib_alpha))
		draw_circle(nib_pos, nib_r, Color(ochre.r, ochre.g, ochre.b, 0.95 * nib_alpha))
		draw_arc(nib_pos, nib_r, 0.0, TAU, 16, Color(ink.r, ink.g, ink.b, 0.70 * nib_alpha), 1.0 * stroke_scale, true)
