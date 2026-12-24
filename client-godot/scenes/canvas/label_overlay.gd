extends Node2D

const LABEL_INK := Color("#241F1A")
const LABEL_INK_SELECTED := Color("#14110E", 1.0)
const LABEL_INK_OTHER := Color("#241F1A", 0.32)
const MIN_SCREEN_RADIUS_SELECTED := 2.5
const MIN_SCREEN_RADIUS_OTHER := 9.0
const SYMBOL_MIN_RADIUS := 13.0
const TRIANGLE_PTS := [
	Vector2(0.0, -1.0),
	Vector2(0.9, 0.75),
	Vector2(-0.9, 0.75),
	Vector2(0.0, -1.0),
]
const DIAMOND_PTS := [
	Vector2(0.0, -1.0),
	Vector2(1.0, 0.0),
	Vector2(0.0, 1.0),
	Vector2(-1.0, 0.0),
	Vector2(0.0, -1.0),
]

var regions: Array[Dictionary] = []
var filled_regions: Dictionary = {}
var canvas_size: Vector2 = Vector2(512, 512)
var current_zoom: float = 1.0
var selected_palette_idx: int = -1
var show_labels: bool = true
var show_symbols: bool = false
var _pulse_rid: int = -1
## Many numbers at once, calmly: the last shapes left.
var _pulse_group: Dictionary = {}
var _pulse_progress: float = 0.0
var _pulse_tween: Tween = null

# Pre-flattened region buffers to eliminate per-frame Dictionary lookups & allocations
var _r_ids: PackedInt32Array = PackedInt32Array()
var _r_palette_idxs: PackedInt32Array = PackedInt32Array()
var _r_inscribed_r: PackedFloat32Array = PackedFloat32Array()
var _r_positions: PackedVector2Array = PackedVector2Array()
var _palette_text_cache: Dictionary = {}
var _text_size_cache: Dictionary = {}
var _scratch_tri: PackedVector2Array = PackedVector2Array()
var _scratch_diamond: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	_scratch_tri.resize(4)
	_scratch_diamond.resize(5)


func pulse_region(rid: int) -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
		_pulse_tween = null
	_pulse_rid = rid
	_pulse_group.clear()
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


## Swells the numbers of the last few shapes, to help find them.
func pulse_group(rids: Array[int]) -> void:
	pulse_region(-1)
	_pulse_group.clear()
	for r in rids:
		_pulse_group[r] = true
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	if DisplayServer.get_name() == "headless":
		return
	_pulse_tween = create_tween()
	_pulse_tween.tween_method(func(v: float) -> void:
		_pulse_progress = v
		queue_redraw()
	, 0.0, 1.0, 0.8)
	_pulse_tween.tween_callback(func() -> void:
		_pulse_group.clear()
		_pulse_progress = 0.0
		queue_redraw()
	)


func setup(p_regions: Array[Dictionary], p_canvas_size: Vector2) -> void:
	regions = p_regions
	canvas_size = p_canvas_size
	_pulse_rid = -1
	_pulse_progress = 0.0
	var count := p_regions.size()
	_r_ids.resize(count)
	_r_palette_idxs.resize(count)
	_r_inscribed_r.resize(count)
	_r_positions.resize(count)
	_palette_text_cache.clear()
	_text_size_cache.clear()
	var write_i := 0
	for r in p_regions:
		var rid := int(r.get("id", 0))
		if rid <= 0:
			continue
		var p_idx := int(r.get("target_palette_idx", 1))
		var uv_var: Variant = r.get("centroid_uv", null)
		var ux := 0.5
		var uy := 0.5
		if typeof(uv_var) == TYPE_ARRAY and (uv_var as Array).size() >= 2:
			ux = float((uv_var as Array)[0])
			uy = float((uv_var as Array)[1])
		_r_ids[write_i] = rid
		_r_palette_idxs[write_i] = p_idx
		_r_inscribed_r[write_i] = float(r.get("inscribed_radius_px", 0.0))
		_r_positions[write_i] = Vector2(ux * canvas_size.x, uy * canvas_size.y)
		if not _palette_text_cache.has(p_idx):
			_palette_text_cache[p_idx] = str(p_idx)
		write_i += 1
	_r_ids.resize(write_i)
	_r_palette_idxs.resize(write_i)
	_r_inscribed_r.resize(write_i)
	_r_positions.resize(write_i)
	queue_redraw()


func set_filled_regions(p_filled: Dictionary) -> void:
	filled_regions = p_filled
	queue_redraw()


func set_zoom(p_zoom: float) -> void:
	var diff := absf(current_zoom - p_zoom) / maxf(current_zoom, 0.01)
	if diff > 0.005:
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


func _get_cached_text_size(font: Font, p_idx: int, text: String, font_size: int) -> Vector2:
	var key := (p_idx << 8) | font_size
	if _text_size_cache.has(key):
		return _text_size_cache[key] as Vector2
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	_text_size_cache[key] = sz
	return sz


func _draw() -> void:
	if not show_labels or _r_ids.is_empty():
		return

	var font := UITheme.get_sans_semibold_font()
	if font == null:
		return

	var inv_z := 1.0 / maxf(current_zoom, 0.15)
	var vp := get_viewport()
	var has_cull := false
	var vis_world := Rect2()
	if vp != null:
		var vp_rect := vp.get_visible_rect()
		if vp_rect.size.x > 0.0 and vp_rect.size.y > 0.0:
			var inv_xform := vp.get_canvas_transform().affine_inverse()
			var p0 := inv_xform * vp_rect.position
			var p1 := inv_xform * vp_rect.end
			vis_world = Rect2(p0, p1 - p0).abs().grow(48.0 * inv_z)
			has_cull = true

	var count := _r_ids.size()
	for i in range(count):
		var rid := _r_ids[i]
		if filled_regions.has(rid):
			var st: Variant = filled_regions[rid]
			if typeof(st) == TYPE_DICTIONARY and st.get("hex", null) != null:
				continue

		var pos := _r_positions[i]
		if has_cull and not vis_world.has_point(pos):
			continue

		var palette_idx := _r_palette_idxs[i]
		var is_selected: bool = (selected_palette_idx >= 1 and palette_idx == selected_palette_idx)
		var inscribed_r := _r_inscribed_r[i]
		var in_group := _pulse_group.has(rid)
		var min_radius: float = MIN_SCREEN_RADIUS_SELECTED if is_selected else MIN_SCREEN_RADIUS_OTHER
		if inscribed_r * current_zoom < min_radius and not in_group:
			continue

		var text: String = _palette_text_cache[palette_idx]
		var font_size := clampi(int(round(inscribed_r * current_zoom * (1.05 if is_selected else 0.92))), 12 if is_selected else 11, 22 if is_selected else 20)
		var text_size := _get_cached_text_size(font, palette_idx, text, font_size)
		var text_pos := Vector2(-text_size.x * 0.5, text_size.y * 0.32)

		if show_symbols and inscribed_r * current_zoom >= SYMBOL_MIN_RADIUS:
			text_pos.x -= clampf(float(font_size) * 0.27, 3.0, 5.0) + 1.5
		var pulse_scale := 1.0
		var label_col := LABEL_INK_SELECTED if is_selected else LABEL_INK_OTHER
		if rid == _pulse_rid:
			var wave := sin(_pulse_progress * PI)
			if not GameState.reduced_motion:
				pulse_scale = 1.0 + 0.18 * wave
			label_col = label_col.lerp(Color("#C46B50"), 0.75 * wave)

		elif in_group:
			var swell := sin(_pulse_progress * PI)
			if not GameState.reduced_motion:
				pulse_scale = 1.0 + 0.55 * swell
			label_col = LABEL_INK_SELECTED

		draw_set_transform(pos, 0.0, Vector2(inv_z * pulse_scale, inv_z * pulse_scale))
		if is_selected or in_group:
			draw_string_outline(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(1.0, 1.0, 1.0, 0.92))
		draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, label_col)

		# The symbol stands beside its number, in the same ink, when the shape has room.
		if show_symbols and inscribed_r * current_zoom >= SYMBOL_MIN_RADIUS:
			var sr := clampf(float(font_size) * 0.27, 3.0, 5.0)
			_draw_colorblind_symbol(Vector2(text_size.x * 0.5 + 1.5, -1.0), (palette_idx - 1) % 8, sr, label_col)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_colorblind_symbol(center: Vector2, symbol_id: int, r: float, ink: Color) -> void:
	match symbol_id:
		0: # Solid dot
			draw_circle(center, r * 0.75, ink)
		1: # Hollow ring
			draw_arc(center, r * 0.85, 0.0, TAU, 14, ink, 1.4, true)
		2: # Triangle
			if _scratch_tri.size() != 4:
				_scratch_tri.resize(4)
			for k in range(4):
				_scratch_tri[k] = center + TRIANGLE_PTS[k] * r
			draw_polyline(_scratch_tri, ink, 1.4, true)
		3: # Square
			draw_rect(Rect2(center - Vector2(r * 0.75, r * 0.75), Vector2(r * 1.5, r * 1.5)), ink, false, 1.4, true)
		4: # Diamond
			if _scratch_diamond.size() != 5:
				_scratch_diamond.resize(5)
			for k in range(5):
				_scratch_diamond[k] = center + DIAMOND_PTS[k] * r
			draw_polyline(_scratch_diamond, ink, 1.4, true)
		5: # Plus
			draw_line(center + Vector2(-r, 0), center + Vector2(r, 0), ink, 1.5, true)
			draw_line(center + Vector2(0, -r), center + Vector2(0, r), ink, 1.5, true)
		6: # Cross X
			var d := r * 0.75
			draw_line(center + Vector2(-d, -d), center + Vector2(d, d), ink, 1.5, true)
			draw_line(center + Vector2(d, -d), center + Vector2(-d, d), ink, 1.5, true)
		7: # Horizontal bar
			draw_line(center + Vector2(-r, 0), center + Vector2(r, 0), ink, 2.2, true)
