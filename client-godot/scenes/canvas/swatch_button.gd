extends Button
## One colour in the palette: a paint well, a ring that fills as its shapes are painted,
## and a check when none are left. The chosen colour lifts and grows.

const PaintParticles := preload("res://scenes/canvas/paint_particles.gd")
const RING_SEC := 0.22
const PICK_SEC := 0.18
const DONE_ALPHA := 0.7

var swatch_color: Color = Color.WHITE
var swatch_idx: int = 1
var progress: float = 0.0
var remaining_count: int = 0
var is_selected: bool = false
var is_complete: bool = false
var is_locked: bool = false
var show_symbol: bool = false
var symbol_glyph: String = ""
var ring_track_color: Color = Color(0.15, 0.13, 0.11, 0.14)
var ring_fill_color: Color = Color("#3D5A80")
var badge_bg_color: Color = Color("#241F1A")
var badge_text_color: Color = Color("#FAF7F2")
var badge_border_color: Color = Color("#FAF7F2")

# What is on screen right now, on its way to the values above.
var _ring := 0.0
var _pick := 0.0
var _check := 0.0
var _synced := false
var _ring_tw: Tween = null
var _pick_tw: Tween = null
var _done_tw: Tween = null
var _badge_style := StyleBoxFlat.new()


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(62, 62)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	offset_transform_enabled = true
	offset_transform_visual_only = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, empty)


## Call after changing the values above. The first call, and Gentle Motion, just show them.
func sync() -> void:
	var still := not _synced or not is_inside_tree() or DisplayServer.get_name() == "headless" or GameState.reduced_motion
	_synced = true
	var pick := 1.0 if is_selected else 0.0
	if still:
		_kill(_ring_tw)
		_kill(_pick_tw)
		_kill(_done_tw)
		_ring = progress
		_pick = pick
		_check = 1.0 if is_complete else 0.0
		offset_transform_scale = Vector2.ONE
		modulate.a = DONE_ALPHA if is_complete else 1.0
		queue_redraw()
		return
	if not is_equal_approx(_ring, progress) and not (_ring_tw != null and _ring_tw.is_valid() and is_equal_approx(float(_ring_tw.get_meta("goal")), progress)):
		_kill(_ring_tw)
		_ring_tw = _to("_ring", progress, 0.18 if is_complete else RING_SEC, Tween.TRANS_CUBIC)
	if not is_equal_approx(_pick, pick) and not (_pick_tw != null and _pick_tw.is_valid() and is_equal_approx(float(_pick_tw.get_meta("goal")), pick)):
		_kill(_pick_tw)
		_pick_tw = _to("_pick", pick, PICK_SEC, Tween.TRANS_BACK)
	if is_complete and _check <= 0.0:
		if _done_tw == null or not _done_tw.is_valid():
			_play_done()
	elif not is_complete and (_check > 0.0 or modulate.a < 1.0):
		_kill(_done_tw)
		_check = 0.0
		modulate.a = 1.0
		offset_transform_scale = Vector2.ONE
	queue_redraw()


## The ring closes, the check pops in, the swatch bounces and flicks a few droplets.
func _play_done() -> void:
	_done_tw = create_tween()
	_done_tw.tween_interval(0.16)
	_done_tw.tween_callback(_droplets)
	_done_tw.tween_method(func(v: float) -> void:
		_check = v
		queue_redraw()
	, 0.01, 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_done_tw.parallel().tween_property(self, "offset_transform_scale", Vector2.ONE * (1.05 if is_selected else 1.14), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_done_tw.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_done_tw.parallel().tween_property(self, "modulate:a", DONE_ALPHA, 0.3).set_delay(0.35).set_trans(Tween.TRANS_SINE)


func _droplets() -> void:
	var p := CPUParticles2D.new()
	p.position = size * 0.5
	p.one_shot = true
	p.emitting = true
	p.amount = 6
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 55.0
	p.initial_velocity_max = 90.0
	PaintParticles.style(p, PaintParticles.drop_texture(), 3.5, 6.0)
	p.color = swatch_color
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	add_child(p)
	p.finished.connect(p.queue_free)


func _to(prop: String, goal: float, sec: float, trans: Tween.TransitionType) -> Tween:
	var tw := create_tween()
	tw.set_meta("goal", goal)
	tw.tween_method(func(v: float) -> void:
		set(prop, v)
		queue_redraw()
	, float(get(prop)), goal, sec).set_trans(trans).set_ease(Tween.EASE_OUT)
	return tw


static func _kill(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


## Text shown by the remaining-shapes badge, or empty when hidden.
func badge_text() -> String:
	if not is_selected or is_complete or is_locked or remaining_count <= 0:
		return ""
	return str(remaining_count)


## Badge rect in local button coordinates when shown, or empty Rect2 when hidden.
func get_badge_rect() -> Rect2:
	var txt := badge_text()
	if txt.is_empty():
		return Rect2()
	var r_scale := minf(size.x, size.y) / 62.0
	return _compute_badge_rect(txt, r_scale, 1.0)


func _visible_badge_text() -> String:
	if is_complete or is_locked or remaining_count <= 0 or _pick <= 0.01:
		return ""
	return str(remaining_count)


func _badge_font_size(r_scale: float) -> int:
	return maxi(10, int(round(11.0 * r_scale)))


func _compute_badge_rect(txt: String, r_scale: float, pick: float) -> Rect2:
	var font := UITheme.get_sans_semibold_font()
	var fsize := _badge_font_size(r_scale)
	var h := maxf(15.0, roundf(17.0 * r_scale))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x if font != null else float(txt.length()) * 6.5
	var pad_x := maxf(4.0, roundf(5.0 * r_scale))
	var w := maxf(h, ceilf(tw + pad_x * 2.0))
	var p := clampf(pick, 0.0, 1.0)
	var bscale := lerpf(0.75, 1.0, p)
	var bw := w * bscale
	var bh := h * bscale
	# Keep inside this button's own bounds so ScrollContainer never clips the top
	# or the first/last swatch edges.
	var top_y := (1.0 - p) * 2.0 * r_scale
	return Rect2(Vector2(size.x - bw, top_y), Vector2(bw, bh))


func _draw_badge(txt: String, r_scale: float) -> void:
	var font := UITheme.get_sans_semibold_font()
	var p := clampf(_pick, 0.0, 1.0)
	var rect := _compute_badge_rect(txt, r_scale, _pick)
	_badge_style.bg_color = Color(badge_bg_color, p)
	_badge_style.border_color = Color(badge_border_color, p)
	_badge_style.set_border_width_all(1 if r_scale < 0.95 else 2)
	_badge_style.set_corner_radius_all(int(ceilf(rect.size.y * 0.5)))
	_badge_style.anti_aliasing = true
	draw_style_box(_badge_style, rect)
	if font == null or p < 0.15:
		return
	var fsize := _badge_font_size(r_scale)
	var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var pos := Vector2(
		rect.position.x + (rect.size.x - tsz.x) * 0.5,
		rect.position.y + rect.size.y * 0.5 + tsz.y * 0.24
	)
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(badge_text_color, p))


func _draw() -> void:
	var r_scale := minf(size.x, size.y) / 62.0
	var s := lerpf(1.0, 1.14, _pick) * r_scale
	var center := size * 0.5 - Vector2(0.0, 1.5 * _pick * r_scale)
	if _pick > 0.01:
		draw_circle(center, 25.5 * s, Color(swatch_color, 0.30 * clampf(_pick, 0.0, 1.0)), true, -1.0, true)

	draw_arc(center, 23.5 * s, 0.0, TAU, 44, ring_track_color, 3.0 * r_scale, true)
	if _ring > 0.001:
		var arc_col := swatch_color.darkened(0.12) if is_complete else ring_fill_color
		draw_arc(center, 23.5 * s, -PI * 0.5, -PI * 0.5 + TAU * clampf(_ring, 0.0, 1.0), 44, arc_col, 3.0 * r_scale, true)

	var well_col := swatch_color.darkened(0.42) if is_locked else swatch_color
	draw_circle(center, 20.0 * s, well_col, true, -1.0, true)
	draw_arc(center, 20.0 * s, 0.0, TAU, 40, Color(0, 0, 0, 0.18).lerp(Color.WHITE, clampf(_pick, 0.0, 1.0)), lerpf(1.0, 2.2, clampf(_pick, 0.0, 1.0)) * r_scale, true)

	var ink := Color("#1C1714") if well_col.get_luminance() > 0.45 else Color("#FAF7F2")
	if is_complete and _check > 0.0:
		var k := 6.4 * s * _check
		draw_polyline(PackedVector2Array([center + Vector2(-1.0, 0.05) * k, center + Vector2(-0.25, 0.75) * k, center + Vector2(1.05, -0.75) * k]), ink, 2.4 * r_scale, true)
		return
	var font := UITheme.get_sans_semibold_font()
	if font != null:
		var txt := "•" if is_locked else (("%d%s" % [swatch_idx, symbol_glyph]) if show_symbol else str(swatch_idx))
		var fsize := maxi(10, int(round(float(13 if show_symbol and not is_locked else 15) * r_scale * lerpf(1.0, 1.1, _pick))))
		var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, center + Vector2(-tsz.x * 0.5, tsz.y * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, ink)
	var b_text := _visible_badge_text()
	if not b_text.is_empty():
		_draw_badge(b_text, r_scale)
