extends Camera2D

signal zoom_changed(new_zoom: float)
signal camera_moved()

# Below the fit of a whole Grand Canvas on the narrowest phone (375 pt over 2560 px).
const MIN_ZOOM_FLOOR := 0.10
# Absolute zoom ceiling. Past about 3x a 1200x1600 plate only magnifies blur; every
# shape is already 28 pt or more across at 2.4x. Small plates still get 4x their fit.
const MAX_ZOOM := 3.0
const MAX_ZOOM_OVER_HOME := 4.0
const WHEEL_STEP := 1.12
const HINT_DURATION := 0.32
const DOUBLE_TAP_MS := 300
const DOUBLE_TAP_DIST := 8.0
# Double-tap and hint zoom are relative to the fitted view (phone fit is about 0.32).
const DOUBLE_TAP_ZOOM_OVER_HOME := 3.5
const FOCUS_ZOOM_OVER_HOME := 3.0
# Pan glide decay per second. 18 stopped a fast flick within about 55 pt; 5 glides like a scroll view.
const PAN_GLIDE_DECAY := 5.0
const PAN_DEADZONE_PX := 20.0
const MIN_PINCH_DIST_PX := 24.0
const MAX_PINCH_STEP_FACTOR := 1.35
const MIN_PINCH_STEP_FACTOR := 0.75
const STALE_TOUCH_MS := 15000

var _touches: Dictionary = {}
var _touch_times: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_pinch_center: Vector2 = Vector2.ZERO
var _panning_mouse: bool = false
var _canvas_size: Vector2 = Vector2.ZERO
var _visible_rect: Rect2 = Rect2()
var _home_center: Vector2 = Vector2.ZERO
var _home_zoom: float = 1.0
# A wide picture on a tall screen: it fills the height, and one finger pans sideways even
# at the fitted zoom.
var _fills_height := false
# This touch began on a shape to paint, so its drag paints instead of panning. Set by the
# canvas on each press; only a wide picture at the fitted zoom needs it.
var finger_paints := false
var _min_zoom: float = 0.8
var _max_zoom: float = MAX_ZOOM
var double_tap_count: int = 0
var _tween: Tween = null
var _resume_glide_active: bool = false
var _last_tap_time_ms: int = 0
var _last_tap_pos: Vector2 = Vector2.ZERO
var _pan_velocity: Vector2 = Vector2.ZERO
var _last_drag_time_ms: int = 0
var _single_touch_start_pos: Vector2 = Vector2.ZERO
var _pan_locked: bool = false
var _double_tap_touch_idx: int = -1
var _stylus_active_idx: int = -1
var _multi_touch_suppress_single: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset_touches()
		_recenter_if_not_zoomed()


func _input(event: InputEvent) -> void:
	# Always clear released/canceled touches even if the finger lifted over a HUD control
	# that consumed the event before _unhandled_input().
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if not te.pressed or te.canceled:
			_erase_touch(te.index)


func reset_touches() -> void:
	_touches.clear()
	_touch_times.clear()
	_prev_pinch_dist = 0.0
	_pan_locked = false
	_panning_mouse = false
	_last_tap_time_ms = 0
	_last_drag_time_ms = 0
	_pan_velocity = Vector2.ZERO
	_double_tap_touch_idx = -1
	_stylus_active_idx = -1
	_multi_touch_suppress_single = false


func cancel_double_tap() -> void:
	_last_tap_time_ms = 0


func is_stylus_active() -> bool:
	return _stylus_active_idx >= 0


func is_stylus_event_index(idx: int) -> bool:
	return _stylus_active_idx >= 0 and idx == _stylus_active_idx


func _erase_touch(idx: int) -> void:
	if idx == _stylus_active_idx:
		_stylus_active_idx = -1
	if idx == _double_tap_touch_idx:
		_double_tap_touch_idx = -1
	var was_multi_touch := _touches.size() >= 2
	_touches.erase(idx)
	_touch_times.erase(idx)
	# Always reset pinch baseline whenever touch count changes (prevents 3->2 finger pair teleport)
	_prev_pinch_dist = 0.0
	if _touches.size() == 1:
		# Re-anchor single-touch start to the surviving finger and suppress immediate pan jump
		var remaining_pos: Vector2 = _touches.values()[0]
		_single_touch_start_pos = remaining_pos
		_pan_locked = false
		_multi_touch_suppress_single = true
	elif _touches.is_empty():
		_pan_locked = false
		_multi_touch_suppress_single = false
		if (Time.get_ticks_msec() - _last_drag_time_ms) > 65:
			_pan_velocity = Vector2.ZERO
	if was_multi_touch and _touches.size() < 2:
		_recenter_if_not_zoomed()


func _prune_stale_touches(now_ms: int) -> void:
	var stale: Array = []
	for k in _touch_times.keys():
		if (now_ms - int(_touch_times[k])) > STALE_TOUCH_MS:
			stale.append(k)
	for k in stale:
		_erase_touch(int(k))


func _process(delta: float) -> void:
	if GameState.reduced_motion or _panning_mouse or _touches.size() >= 2 or is_gliding():
		_pan_velocity = Vector2.ZERO
		return
	if _touches.is_empty():
		var stop_speed := 28.0 / maxf(zoom.x, MIN_ZOOM_FLOOR)
		if _pan_velocity.length() > stop_speed:
			position += _pan_velocity * delta
			_clamp_position()
			camera_moved.emit()
			_pan_velocity = _pan_velocity.lerp(Vector2.ZERO, 1.0 - exp(-PAN_GLIDE_DECAY * delta))
		else:
			_pan_velocity = Vector2.ZERO


# The tween still counts as running inside its own last callback; clear it first, so
# listeners see a camera at rest.
func _on_glide_done() -> void:
	_tween = null
	_resume_glide_active = false
	camera_moved.emit()


func is_gliding() -> bool:
	return _tween != null and _tween.is_valid()


func is_resume_gliding() -> bool:
	return _resume_glide_active and is_gliding()


## Stops where it is. Labels, mini-map and "More" follow camera_moved.
func cancel_glide() -> void:
	var was_gliding := is_gliding()
	_kill_tween()
	if was_gliding:
		camera_moved.emit()


func get_home_zoom() -> float:
	return _home_zoom


## Validates and clamps a saved view dictionary (relative zoom + normalized center).
## Returns {} when missing, wrong-typed, or non-finite.
static func sanitize_view_state(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d := raw as Dictionary
	var z_v: Variant = d.get("zoom", null)
	var cx_v: Variant = d.get("cx", null)
	var cy_v: Variant = d.get("cy", null)
	if not (typeof(z_v) == TYPE_INT or typeof(z_v) == TYPE_FLOAT):
		return {}
	if not (typeof(cx_v) == TYPE_INT or typeof(cx_v) == TYPE_FLOAT):
		return {}
	if not (typeof(cy_v) == TYPE_INT or typeof(cy_v) == TYPE_FLOAT):
		return {}
	var z := float(z_v)
	var cx := float(cx_v)
	var cy := float(cy_v)
	if not is_finite(z) or not is_finite(cx) or not is_finite(cy):
		return {}
	return {
		"zoom": clampf(z, 1.0, MAX_ZOOM / MIN_ZOOM_FLOOR),
		"cx": clampf(cx, 0.0, 1.0),
		"cy": clampf(cy, 0.0, 1.0),
	}


## Current camera view as a multiple of the fitted zoom and normalized center (0..1).
func get_view_state() -> Dictionary:
	if _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0 or _home_zoom <= 0.0:
		return {}
	var z := maxf(zoom.x, MIN_ZOOM_FLOOR)
	var hud_offset := Vector2.ZERO
	if _visible_rect.has_area():
		hud_offset = (_visible_rect.get_center() - get_viewport_rect().size * 0.5) / z
	var mid := position + hud_offset
	return {
		"zoom": snappedf(maxf(1.0, z / _home_zoom), 0.001),
		"cx": snappedf(clampf(mid.x / _canvas_size.x, 0.0, 1.0), 0.0001),
		"cy": snappedf(clampf(mid.y / _canvas_size.y, 0.0, 1.0), 0.0001),
	}


## Resolves a saved view into camera zoom/position for the current screen bounds.
## Returns {} when invalid or when no glide is needed (fitted zoom, no wide offset).
func resolve_view_target(raw_view: Variant) -> Dictionary:
	var view := sanitize_view_state(raw_view)
	if view.is_empty() or _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0 or _home_zoom <= 0.0:
		return {}
	var target_z := clampf(_home_zoom * float(view["zoom"]), _min_zoom, _max_zoom)
	var target_wp := Vector2(float(view["cx"]) * _canvas_size.x, float(view["cy"]) * _canvas_size.y)
	var hud_offset := Vector2.ZERO
	if _visible_rect.has_area():
		hud_offset = (_visible_rect.get_center() - get_viewport_rect().size * 0.5) / target_z
	var target_pos := _clamp_world_point(target_wp - hud_offset, target_z)
	var zoomed_in := target_z > _home_zoom * 1.06
	var wide_moved := _fills_height and absf(target_pos.x - position.x) * _home_zoom > 2.0
	if not zoomed_in and not wide_moved:
		return {}
	return {
		"zoom": target_z,
		"position": target_pos,
	}


## Glides (or jumps when instant / Gentle Motion) to a saved relative view.
## Returns true when a view was applied or started gliding.
func glide_to_view_state(raw_view: Variant, duration: float = 0.6, instant: bool = false) -> bool:
	var target := resolve_view_target(raw_view)
	if target.is_empty():
		return false
	var target_z: float = target["zoom"]
	var target_pos: Vector2 = target["position"]
	_kill_tween()
	if instant or GameState.reduced_motion:
		position = target_pos
		_set_zoom_scalar(target_z)
		camera_moved.emit()
		return true
	_resume_glide_active = true
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", target_pos, duration)
	_tween.tween_method(_set_zoom_scalar, zoom.x, target_z, duration)
	_tween.chain().tween_callback(_on_glide_done)
	return true


func configure_bounds(canvas_size: Vector2, visible_rect: Rect2 = Rect2(), reset_view: bool = true, fit_padding: float = 24.0, fill_height: bool = false) -> void:
	_pan_velocity = Vector2.ZERO
	var keeps_place := _fills_height and fill_height and canvas_size == _canvas_size
	_canvas_size = canvas_size
	_visible_rect = visible_rect
	var vp := get_viewport_rect().size
	var avail_size := visible_rect.size if (visible_rect.size.x > 0.0 and visible_rect.size.y > 0.0) else Vector2(maxf(0.0, vp.x - 160.0), maxf(0.0, vp.y - 100.0))
	if avail_size.x > 0.0 and avail_size.y > 0.0 and canvas_size.x > 0.0 and canvas_size.y > 0.0:
		var fit := minf(maxf(1.0, avail_size.x - fit_padding) / canvas_size.x, maxf(1.0, avail_size.y - fit_padding) / canvas_size.y)
		var tall_fit := maxf(1.0, avail_size.y - fit_padding) / canvas_size.y
		_fills_height = fill_height and tall_fit > fit * 1.02
		_home_zoom = clampf(tall_fit if _fills_height else fit, MIN_ZOOM_FLOOR, 2.0)
	else:
		_fills_height = false
		_home_zoom = 1.0
	_min_zoom = _home_zoom
	_max_zoom = maxf(MAX_ZOOM, _home_zoom * MAX_ZOOM_OVER_HOME)

	_home_center = canvas_size * 0.5
	if vp.x > 0.0 and vp.y > 0.0 and visible_rect.size.x > 0.0 and visible_rect.size.y > 0.0 and _home_zoom > 0.0:
		var vp_half := vp * 0.5
		_home_center = canvas_size * 0.5 - (visible_rect.get_center() - vp_half) / _home_zoom
	_home_center = _clamp_world_point(_home_center, _home_zoom)

	if reset_view:
		_kill_tween()
		position = _home_point() if keeps_place else _home_center
		_set_zoom_scalar(_home_zoom)
	else:
		_set_zoom_scalar(zoom.x)
		_clamp_position()


func reset_zoom() -> void:
	_kill_tween()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		position = _home_point()
		_set_zoom_scalar(_home_zoom)
		camera_moved.emit()
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_QUART)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", _home_point(), 0.38)
	_tween.tween_method(_set_zoom_scalar, zoom.x, _home_zoom, 0.38)
	_tween.chain().tween_callback(_on_glide_done)


# At the fitted zoom one finger paints instead of panning, so an off-center plate would
# be stuck there. Glide it home once the gesture ends, unless another glide is running.
func _recenter_if_not_zoomed() -> void:
	if _canvas_size.x <= 0.0 or is_zoomed_in() or is_gliding():
		return
	if position.distance_to(_home_point()) * zoom.x < 0.5 and is_equal_approx(zoom.x, _home_zoom):
		return
	reset_zoom()


func zoom_by_factor(factor: float) -> void:
	var target_z := clampf(zoom.x * factor, _min_zoom, _max_zoom)
	if is_equal_approx(zoom.x, target_z):
		return
	if target_z <= _home_zoom * 1.06:
		reset_zoom()
		return
	_kill_tween()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_set_zoom_scalar(target_z)
		_clamp_position()
		return
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_zoom_scalar, zoom.x, target_z, 0.22)
	_tween.tween_callback(_clamp_position)


func get_max_zoom() -> float:
	return _max_zoom


func get_focus_zoom() -> float:
	return clampf(_home_zoom * FOCUS_ZOOM_OVER_HOME, _min_zoom, _max_zoom)


# True between a touch press and the end of its double-tap window, so a wrong-colour
# tap can hold its error feedback until we know it was not the first half of a double tap.
func double_tap_window_left_ms() -> int:
	if _last_tap_time_ms <= 0:
		return 0
	return maxi(0, DOUBLE_TAP_MS - (Time.get_ticks_msec() - _last_tap_time_ms))


func is_zoomed_in() -> bool:
	return zoom.x > _home_zoom * 1.06


## Part of the picture is off screen, so one finger moves it instead of painting.
func can_pan() -> bool:
	return _fills_height or is_zoomed_in()


func fills_height() -> bool:
	return _fills_height


## Where the picture rests at the fitted zoom. A wide one stays where the player is looking.
func _home_point() -> Vector2:
	if not _fills_height:
		return _home_center
	return _clamp_world_point(Vector2(position.x, _home_center.y), _home_zoom)


## The part of the picture on screen, 0 to 1 in both directions.
func view_uv() -> Rect2:
	if _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0 or not _visible_rect.has_area():
		return Rect2(0.0, 0.0, 1.0, 1.0)
	var shown := _visible_rect.size / zoom.x
	var mid := position + (_visible_rect.get_center() - get_viewport_rect().size * 0.5) / zoom.x
	return Rect2((mid - shown * 0.5) / _canvas_size, shown / _canvas_size).intersection(Rect2(0.0, 0.0, 1.0, 1.0))


## Puts this place of the picture (0 to 1) in the middle of the screen, at the same zoom.
func look_at_uv(uv: Vector2) -> void:
	_kill_tween()
	position = _clamp_world_point(uv * _canvas_size - (_visible_rect.get_center() - get_viewport_rect().size * 0.5) / zoom.x)
	camera_moved.emit()


func focus_on_world_point(world_pos: Vector2, target_zoom: float = 2.2) -> void:
	_kill_tween()
	var clamped_zoom := clampf(maxf(target_zoom, zoom.x), _min_zoom, _max_zoom)
	if _visible_rect.has_area():
		# A palette at the side moves the middle of the free area sideways.
		world_pos.x -= (_visible_rect.get_center().x - get_viewport_rect().size.x * 0.5) / clamped_zoom
	var clamped_pos := _clamp_world_point(world_pos, clamped_zoom if _fills_height else zoom.x)
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		position = clamped_pos
		_set_zoom_scalar(clamped_zoom)
		camera_moved.emit()
		return

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", clamped_pos, 0.58)
	_tween.tween_method(_set_zoom_scalar, zoom.x, clamped_zoom, 0.58)
	_tween.chain().tween_callback(_on_glide_done)


func is_multi_touch_active() -> bool:
	if _stylus_active_idx >= 0:
		return false
	return _touches.size() >= 2


func handle_input_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var now_ms := Time.get_ticks_msec()
		if te.pressed and not te.canceled:
			_prune_stale_touches(now_ms)
			# Palm rejection: ignore concurrent touches while Apple Pencil is actively down
			if _stylus_active_idx >= 0 and te.index != _stylus_active_idx:
				return true
			if te.index == _stylus_active_idx:
				return false
			_pan_velocity = Vector2.ZERO
			_touches[te.index] = te.position
			_touch_times[te.index] = now_ms
			finger_paints = false
			if _touches.size() == 1:
				_single_touch_start_pos = te.position
				_pan_locked = false
				_last_drag_time_ms = 0
				_multi_touch_suppress_single = false
				if _last_tap_time_ms > 0 and (now_ms - _last_tap_time_ms) <= DOUBLE_TAP_MS and te.position.distance_to(_last_tap_pos) <= DOUBLE_TAP_DIST:
					_last_tap_time_ms = 0
					_double_tap_touch_idx = te.index
					double_tap_count += 1
					_handle_double_tap(te.position)
					return true
				_last_tap_time_ms = now_ms
				_last_tap_pos = te.position
			elif _touches.size() >= 2:
				_last_tap_time_ms = 0
				_pan_locked = false
				_multi_touch_suppress_single = true
				_prev_pinch_dist = 0.0
				var pts := _touches.values()
				_prev_pinch_dist = pts[0].distance_to(pts[1])
				_prev_pinch_center = (pts[0] + pts[1]) * 0.5
		else:
			_erase_touch(te.index)
		return is_multi_touch_active()

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		# Detect Apple Pencil / stylus via pressure or tilt metadata
		var is_stylus_event := (de.pressure > 0.0 and de.pressure != 1.0) or de.tilt != Vector2.ZERO or IOSBridge.is_pencil_active()
		if is_stylus_event and _stylus_active_idx < 0:
			_stylus_active_idx = de.index
			_touches.clear()
			_touch_times.clear()
			_prev_pinch_dist = 0.0
			_pan_locked = false
			return false
		if _stylus_active_idx >= 0:
			return de.index != _stylus_active_idx
		if de.index == _double_tap_touch_idx:
			return false
		if not _touches.has(de.index):
			return false
		var now_ms := Time.get_ticks_msec()
		_touches[de.index] = de.position
		_touch_times[de.index] = now_ms
		if _touches.size() == 1:
			if _multi_touch_suppress_single:
				return false
			if de.position.distance_to(_last_tap_pos) > DOUBLE_TAP_DIST:
				_last_tap_time_ms = 0
			if can_pan() and not finger_paints:
				if not _pan_locked:
					if de.position.distance_to(_single_touch_start_pos) < PAN_DEADZONE_PX:
						return false
					_pan_locked = true
					_last_drag_time_ms = now_ms
					return true
				_kill_tween()
				var dt_ms := maxi(now_ms - _last_drag_time_ms, 8) if _last_drag_time_ms > 0 else int(maxf(get_process_delta_time(), 0.008) * 1000.0)
				var dt := clampf(float(dt_ms) / 1000.0, 0.008, 0.1)
				var screen_vel := (-de.relative / dt).limit_length(2200.0)
				var inst_vel := screen_vel / maxf(zoom.x, MIN_ZOOM_FLOOR)
				_pan_velocity = _pan_velocity.lerp(inst_vel, 0.45)
				_last_drag_time_ms = now_ms
				position -= de.relative / zoom.x
				_clamp_position()
				camera_moved.emit()
				return true
		if _touches.size() >= 2:
			_last_tap_time_ms = 0
			var pts := _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var dist := p0.distance_to(p1)
			var center := (p0 + p1) * 0.5
			if _prev_pinch_dist >= MIN_PINCH_DIST_PX and dist >= MIN_PINCH_DIST_PX:
				var factor := clampf(dist / _prev_pinch_dist, MIN_PINCH_STEP_FACTOR, MAX_PINCH_STEP_FACTOR)
				_zoom_around_screen_point(center, zoom.x * factor)
				position -= (center - _prev_pinch_center) / zoom.x
				_clamp_position()
				camera_moved.emit()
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
			_recenter_if_not_zoomed()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning_mouse = mb.pressed
			if not mb.pressed:
				_recenter_if_not_zoomed()
			return true

	if event is InputEventMouseMotion and _panning_mouse:
		var mm := event as InputEventMouseMotion
		position -= mm.relative / zoom.x
		_clamp_position()
		camera_moved.emit()
		return true

	return false


func _handle_double_tap(screen_pos: Vector2) -> void:
	if zoom.x > _home_zoom * 1.15:
		reset_zoom()
		return
	var target_z := clampf(_home_zoom * DOUBLE_TAP_ZOOM_OVER_HOME, _min_zoom, _max_zoom)
	var vp_half := get_viewport_rect().size * 0.5
	var offset_from_center := screen_pos - vp_half
	var world_tap := position + offset_from_center / zoom.x
	var target_cam_pos := _clamp_world_point(world_tap - offset_from_center / target_z, target_z if _fills_height else zoom.x)
	_kill_tween()
	if GameState.reduced_motion:
		position = target_cam_pos
		_set_zoom_scalar(target_z)
		camera_moved.emit()
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target_cam_pos, HINT_DURATION)
	_tween.tween_method(_set_zoom_scalar, zoom.x, target_z, HINT_DURATION)
	_tween.chain().tween_callback(_on_glide_done)


func _zoom_around_screen_point(screen_pos: Vector2, target_zoom: float) -> void:
	_kill_tween()
	var old_zoom := zoom.x
	var new_zoom := clampf(target_zoom, _min_zoom, _max_zoom)
	if is_equal_approx(old_zoom, new_zoom):
		return
	var vp_half := get_viewport_rect().size * 0.5
	var offset_from_center := screen_pos - vp_half
	var world_before := position + offset_from_center / old_zoom
	_set_zoom_scalar(new_zoom)
	position = world_before - offset_from_center / new_zoom
	_clamp_position()
	camera_moved.emit()


func _clamp_world_point(pt: Vector2, at_zoom: float = 0.0) -> Vector2:
	if _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0:
		return pt
	if at_zoom <= 0.0:
		at_zoom = zoom.x
	if _fills_height and _visible_rect.has_area():
		return _clamp_to_edges(pt, maxf(at_zoom, MIN_ZOOM_FLOOR))
	var margin := _canvas_size * 0.15
	var min_pt := -margin
	var max_pt := _canvas_size + margin
	var vp := get_viewport_rect().size
	var z := maxf(at_zoom, MIN_ZOOM_FLOOR)
	if vp.x > 0.0 and vp.y > 0.0 and _visible_rect.size.x > 0.0 and _visible_rect.size.y > 0.0:
		# Offset camera center bounds so all plate edges can be panned into the unobstructed visible rect
		var hud_offset := (_visible_rect.get_center() - vp * 0.5) / z
		min_pt -= hud_offset
		max_pt -= hud_offset
	return pt.clamp(min_pt, max_pt)


## A picture larger than the screen stops at its own edges, so no empty table shows beside
## it. Zoomed in, a little room is left to bring a shape at the edge closer to the middle.
func _clamp_to_edges(pt: Vector2, z: float) -> Vector2:
	var hud := (_visible_rect.get_center() - get_viewport_rect().size * 0.5) / z
	var room := 40.0 / z * clampf(z / _home_zoom - 1.0, 0.0, 1.0)
	var lo := _visible_rect.size * 0.5 / z - Vector2(room, room)
	var hi := _canvas_size - lo
	var out := pt + hud
	out.x = clampf(out.x, lo.x, hi.x) if lo.x < hi.x else _canvas_size.x * 0.5
	out.y = clampf(out.y, lo.y, hi.y) if lo.y < hi.y else _canvas_size.y * 0.5
	return out - hud


func _clamp_position() -> void:
	position = _clamp_world_point(position)


func _set_zoom_scalar(z: float) -> void:
	var clamped := clampf(z, _min_zoom, _max_zoom)
	zoom = Vector2(clamped, clamped)
	zoom_changed.emit(clamped)


func _kill_tween() -> void:
	_pan_velocity = Vector2.ZERO
	_resume_glide_active = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
