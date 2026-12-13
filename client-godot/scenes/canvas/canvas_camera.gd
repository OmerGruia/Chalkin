extends Camera2D

signal zoom_changed(new_zoom: float)

const MIN_ZOOM_FLOOR := 0.35
const MAX_ZOOM := 6.0
const WHEEL_STEP := 1.12
const HINT_DURATION := 0.32

var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_pinch_center: Vector2 = Vector2.ZERO
var _panning_mouse: bool = false
var _home_center: Vector2 = Vector2.ZERO
var _home_zoom: float = 1.0
var _min_zoom: float = 0.8
var _tween: Tween = null


func configure_bounds(canvas_size: Vector2) -> void:
	_home_center = canvas_size * 0.5
	position = _home_center
	var vp := get_viewport_rect().size
	if vp.x > 0.0 and vp.y > 0.0 and canvas_size.x > 0.0 and canvas_size.y > 0.0:
		var fit := minf((vp.x - 160.0) / canvas_size.x, (vp.y - 100.0) / canvas_size.y)
		_home_zoom = clampf(fit, MIN_ZOOM_FLOOR, 2.0)
	else:
		_home_zoom = 1.0
	_min_zoom = minf(0.8, _home_zoom)
	_set_zoom_scalar(_home_zoom)


func reset_zoom() -> void:
	_kill_tween()
	position = _home_center
	_set_zoom_scalar(_home_zoom)


func focus_on_world_point(world_pos: Vector2, target_zoom: float = 2.2) -> void:
	_kill_tween()
	var clamped_zoom := clampf(maxf(target_zoom, zoom.x), _min_zoom, MAX_ZOOM)
	if GameState.reduced_motion:
		position = world_pos
		_set_zoom_scalar(clamped_zoom)
		return

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", world_pos, HINT_DURATION)
	_tween.tween_method(_set_zoom_scalar, zoom.x, clamped_zoom, HINT_DURATION)


func is_multi_touch_active() -> bool:
	return _touches.size() >= 2


func handle_input_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			_touches[te.index] = te.position
			if _touches.size() == 2:
				var pts := _touches.values()
				_prev_pinch_dist = pts[0].distance_to(pts[1])
				_prev_pinch_center = (pts[0] + pts[1]) * 0.5
		else:
			_touches.erase(te.index)
			_prev_pinch_dist = 0.0
		return _touches.size() >= 2

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if not _touches.has(de.index):
			return false
		_touches[de.index] = de.position
		if _touches.size() >= 2:
			var pts := _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var dist := p0.distance_to(p1)
			var center := (p0 + p1) * 0.5
			if _prev_pinch_dist > 1.0:
				var factor := dist / _prev_pinch_dist
				_zoom_around_screen_point(center, zoom.x * factor)
				position -= (center - _prev_pinch_center) / zoom.x
			_prev_pinch_dist = dist
			_prev_pinch_center = center
			return true
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_around_screen_point(mb.position, zoom.x * WHEEL_STEP)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_around_screen_point(mb.position, zoom.x / WHEEL_STEP)
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning_mouse = mb.pressed
			return true

	if event is InputEventMouseMotion and _panning_mouse:
		var mm := event as InputEventMouseMotion
		position -= mm.relative / zoom.x
		return true

	return false


func _zoom_around_screen_point(screen_pos: Vector2, target_zoom: float) -> void:
	_kill_tween()
	var old_zoom := zoom.x
	var new_zoom := clampf(target_zoom, _min_zoom, MAX_ZOOM)
	if is_equal_approx(old_zoom, new_zoom):
		return
	var vp_half := get_viewport_rect().size * 0.5
	var offset_from_center := screen_pos - vp_half
	var world_before := position + offset_from_center / old_zoom
	_set_zoom_scalar(new_zoom)
	position = world_before - offset_from_center / new_zoom


func _set_zoom_scalar(z: float) -> void:
	var clamped := clampf(z, _min_zoom, MAX_ZOOM)
	zoom = Vector2(clamped, clamped)
	zoom_changed.emit(clamped)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
