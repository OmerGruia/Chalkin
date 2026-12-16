extends Node2D

const LABEL_INK := Color("#241F1A")
const LABEL_INK_SELECTED := Color("#14110E", 1.0)
const LABEL_INK_OTHER := Color("#241F1A", 0.32)
const MIN_SCREEN_RADIUS_SELECTED := 2.5
const MIN_SCREEN_RADIUS_OTHER := 9.0

var regions: Array[Dictionary] = []
var filled_regions: Dictionary = {}
var canvas_size: Vector2 = Vector2(512, 512)
var current_zoom: float = 1.0
var selected_palette_idx: int = -1
var show_labels: bool = true
var show_symbols: bool = false
var _pulse_rid: int = -1
var _pulse_progress: float = 0.0
var _pulse_tween: Tween = null


func pulse_region(rid: int) -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
		_pulse_tween = null
	_pulse_rid = rid
	_pulse_progress = 0.0
	if DisplayServer.get_name() == "headless":
		return
	_pulse_tween = create_tween()
	_pulse_tween.set_trans(Tween.TRANS_SINE)
	_pulse_tween.set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_method(func(v: float) -> void:
		_pulse_progress = v
		queue_redraw()
	, 0.0, 1.0, 0.32)
	_pulse_tween.tween_callback(func() -> void:
		_pulse_rid = -1
		_pulse_progress = 0.0
		queue_redraw()
	)


func setup(p_regions: Array[Dictionary], p_canvas_size: Vector2) -> void:
	regions = p_regions
	canvas_size = p_canvas_size
	queue_redraw()


func set_filled_regions(p_filled: Dictionary) -> void:
	filled_regions = p_filled
	queue_redraw()


func set_zoom(p_zoom: float) -> void:
	if not is_equal_approx(current_zoom, p_zoom):
		current_zoom = p_zoom
		queue_redraw()


func set_display_flags(p_show_labels: bool, p_show_symbols: bool) -> void:
	show_labels = p_show_labels
	show_symbols = p_show_symbols
	queue_redraw()


func set_selected_palette(p_idx: int) -> void:
	if selected_palette_idx != p_idx:
		selected_palette_idx = p_idx
		queue_redraw()


func _draw() -> void:
	if not show_labels or regions.is_empty():
		return

	var font := UITheme.get_sans_semibold_font()
	if font == null:
		return

	var inv_z := 1.0 / maxf(current_zoom, 0.15)

	for r in regions:
		var rid: int = int(r.get("id", 0))
		if rid <= 0:
			continue
		if filled_regions.has(rid):
			var st: Variant = filled_regions[rid]
			if typeof(st) == TYPE_DICTIONARY and st.get("hex", null) != null:
				continue

		var palette_idx: int = int(r.get("target_palette_idx", 1))
		var is_selected: bool = (selected_palette_idx >= 1 and palette_idx == selected_palette_idx)
		var inscribed_r: float = float(r.get("inscribed_radius_px", 0.0))
		var min_radius: float = MIN_SCREEN_RADIUS_SELECTED if is_selected else MIN_SCREEN_RADIUS_OTHER
		if inscribed_r * current_zoom < min_radius:
			continue

		var uv: Array = r.get("centroid_uv", [0.5, 0.5])
		var pos := Vector2(float(uv[0]) * canvas_size.x, float(uv[1]) * canvas_size.y)
		var text := str(palette_idx)

		var font_size := clampi(int(round(inscribed_r * current_zoom * (1.05 if is_selected else 0.92))), 12 if is_selected else 11, 22 if is_selected else 20)
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var text_pos := Vector2(-text_size.x * 0.5, text_size.y * 0.32)

		var pulse_scale := 1.0
		var label_col := LABEL_INK_SELECTED if is_selected else LABEL_INK_OTHER
		if rid == _pulse_rid:
			var wave := sin(_pulse_progress * PI)
			if not GameState.reduced_motion:
				pulse_scale = 1.0 + 0.18 * wave
			label_col = label_col.lerp(Color("#C46B50"), 0.75 * wave)

		draw_set_transform(pos, 0.0, Vector2(inv_z * pulse_scale, inv_z * pulse_scale))
		if is_selected:
			draw_string_outline(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(1.0, 1.0, 1.0, 0.92))
		draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, label_col)

		if show_symbols:
			var sym_pos := Vector2(0.0, text_size.y * 0.55 + 5.0)
			_draw_colorblind_symbol(sym_pos, (palette_idx - 1) % 8, 3.8)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_colorblind_symbol(center: Vector2, symbol_id: int, r: float) -> void:
	match symbol_id:
		0: # Solid dot
			draw_circle(center, r * 0.75, LABEL_INK)
		1: # Hollow ring
			draw_arc(center, r * 0.85, 0.0, TAU, 14, LABEL_INK, 1.4)
		2: # Triangle
			var pts := PackedVector2Array([
				center + Vector2(0, -r),
				center + Vector2(r * 0.9, r * 0.75),
				center + Vector2(-r * 0.9, r * 0.75),
				center + Vector2(0, -r),
			])
			draw_polyline(pts, LABEL_INK, 1.4)
		3: # Square
			draw_rect(Rect2(center - Vector2(r * 0.75, r * 0.75), Vector2(r * 1.5, r * 1.5)), LABEL_INK, false, 1.4)
		4: # Diamond
			var pts := PackedVector2Array([
				center + Vector2(0, -r),
				center + Vector2(r, 0),
				center + Vector2(0, r),
				center + Vector2(-r, 0),
				center + Vector2(0, -r),
			])
			draw_polyline(pts, LABEL_INK, 1.4)
		5: # Plus
			draw_line(center + Vector2(-r, 0), center + Vector2(r, 0), LABEL_INK, 1.5)
			draw_line(center + Vector2(0, -r), center + Vector2(0, r), LABEL_INK, 1.5)
		6: # Cross X
			var d := r * 0.75
			draw_line(center + Vector2(-d, -d), center + Vector2(d, d), LABEL_INK, 1.5)
			draw_line(center + Vector2(d, -d), center + Vector2(-d, d), LABEL_INK, 1.5)
		7: # Horizontal bar
			draw_line(center + Vector2(-r, 0), center + Vector2(r, 0), LABEL_INK, 2.2)
