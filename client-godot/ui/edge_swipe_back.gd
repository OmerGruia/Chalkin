class_name EdgeSwipeBack extends Node
## Left-edge horizontal swipe-right gesture that triggers a screen's back action.

const EDGE_WIDTH := 28.0
const LOCK_DX := 16.0
const CANCEL_DY := 18.0
const CANCEL_LEFT_DX := -12.0
const TRIGGER_DX := 72.0
const FLICK_DX := 36.0
const FLICK_VEL := 420.0
const INDICATOR_LAYER := 115
const PILL_W := 36.0
const PILL_H := 52.0

static var _stack: Array[EdgeSwipeBack] = []

var _host: Node = null
var _on_back: Callable = Callable()
var _can_back: Callable = Callable()
var _on_lock: Callable = Callable()

var _tracking := false
var _locked := false
var _is_mouse := false
var _start_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _last_ms := 0
var _vel_x := 0.0
var _haptic_fired := false

var _layer: CanvasLayer = null
var _indicator: _SwipeIndicator = null
var _indicator_tween: Tween = null


class _SwipeIndicator extends Control:
	var progress := 0.0
	var tokens: Dictionary = {}
	var _pill_sb: StyleBoxFlat = StyleBoxFlat.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(PILL_W, PILL_H)
		_pill_sb.corner_radius_top_left = 0
		_pill_sb.corner_radius_bottom_left = 0
		_pill_sb.corner_radius_top_right = 20
		_pill_sb.corner_radius_bottom_right = 20
		_pill_sb.shadow_color = Color(0, 0, 0, 0.14)
		_pill_sb.shadow_size = 6
		_pill_sb.shadow_offset = Vector2(2, 1)

	func _draw() -> void:
		if tokens.is_empty():
			return
		var bg: Color = tokens.get("surface", Color("#FBF8F3"))
		var accent: Color = tokens.get("accent", Color("#5B8A78"))
		var border: Color = tokens.get("border", Color("#D9CEBE"))
		var fg: Color = UITheme.on_accent(tokens) if progress >= 1.0 else tokens.get("text", Color("#241F1A"))
		_pill_sb.bg_color = bg.lerp(accent, smoothstep(0.75, 1.0, progress))
		_pill_sb.border_color = accent if progress >= 1.0 else border
		_pill_sb.set_border_width_all(1)
		_pill_sb.border_width_left = 0
		draw_style_box(_pill_sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(size.x * 0.48, size.y * 0.5)
		var pts := PackedVector2Array([
			c + Vector2(3.5, -7.0),
			c + Vector2(-3.5, 0.0),
			c + Vector2(3.5, 7.0),
		])
		draw_polyline(pts, fg, 2.5, true)


static func attach(host: Node, on_back: Callable, can_back: Callable = Callable(), on_lock: Callable = Callable()) -> EdgeSwipeBack:
	var n := EdgeSwipeBack.new()
	n.name = "EdgeSwipeBack"
	n._host = host
	n._on_back = on_back
	n._can_back = can_back
	n._on_lock = on_lock
	host.add_child(n)
	return n


func _enter_tree() -> void:
	if not _stack.has(self):
		_stack.append(self)


func _exit_tree() -> void:
	_stack.erase(self)


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_layer = CanvasLayer.new()
		_layer.name = "EdgeSwipeBackLayer"
		_layer.layer = INDICATOR_LAYER
		_layer.visible = false
		add_child(_layer)
		_indicator = _SwipeIndicator.new()
		_layer.add_child(_indicator)


func _left_edge_limit() -> float:
	var inset := 0.0
	if _host is Control:
		inset = float(UITheme.get_safe_insets(_host as Control).get("left", 0.0))
	return EDGE_WIDTH + inset


func _can_start_local() -> bool:
	if not is_inside_tree() or _host == null or not is_instance_valid(_host):
		return false
	if _host is CanvasItem and not (_host as CanvasItem).is_visible_in_tree():
		return false
	if _host is CanvasLayer and not (_host as CanvasLayer).visible:
		return false
	if TransitionManager.is_busy():
		return false
	if _can_back.is_valid() and not bool(_can_back.call()):
		return false
	return true


func _can_start() -> bool:
	if not _can_start_local():
		return false
	var my_idx := _stack.find(self)
	for i in range(_stack.size() - 1, my_idx, -1):
		var other := _stack[i]
		if is_instance_valid(other) and other._can_start_local():
			return false
	return true


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if te.index > 0:
				if _tracking:
					_cancel(true)
				return
			_on_press(te.position, false)
		elif _tracking and not _is_mouse and te.index == 0:
			_on_release(te.position)
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if _tracking and not _is_mouse and de.index == 0:
			_on_drag(de.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_on_press(mb.position, true)
		elif _tracking and _is_mouse:
			_on_release(mb.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _tracking and _is_mouse:
			_on_drag((event as InputEventMouseMotion).position)


func _on_press(pos: Vector2, is_mouse: bool) -> void:
	if pos.x > _left_edge_limit():
		return
	if not _can_start():
		return
	_tracking = true
	_locked = false
	_is_mouse = is_mouse
	_start_pos = pos
	_last_pos = pos
	_last_ms = Time.get_ticks_msec()
	_vel_x = 0.0
	_haptic_fired = false


func _on_drag(pos: Vector2) -> void:
	var now_ms := Time.get_ticks_msec()
	var dt := maxf(0.001, float(now_ms - _last_ms) / 1000.0)
	var inst_vx := (pos.x - _last_pos.x) / dt
	_vel_x = lerpf(_vel_x, inst_vx, 0.5)
	_last_pos = pos
	_last_ms = now_ms

	var dx := pos.x - _start_pos.x
	var dy := pos.y - _start_pos.y
	if not _locked:
		if (absf(dy) > CANCEL_DY and absf(dy) > absf(dx) * 0.85) or dx < CANCEL_LEFT_DX:
			_cancel(false)
			return
		if dx >= LOCK_DX and dx > absf(dy) * 1.25:
			_locked = true
			if _on_lock.is_valid():
				_on_lock.call()
			FramePacer.hold(0.4)
			var vp := get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			_show_indicator(pos.y)
		else:
			return
	else:
		FramePacer.hold(0.4)
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()

	var progress := clampf(dx / TRIGGER_DX, 0.0, 1.0)
	_update_indicator(progress, pos.y)
	if progress >= 1.0 and not _haptic_fired:
		_haptic_fired = true
		IOSBridge.trigger_haptic("selection")


func _on_release(pos: Vector2) -> void:
	var was_locked := _locked
	var dx := pos.x - _start_pos.x
	var triggered := was_locked and (dx >= TRIGGER_DX or (dx >= FLICK_DX and _vel_x >= FLICK_VEL))
	_tracking = false
	_locked = false
	_haptic_fired = false
	if was_locked:
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		_dismiss_indicator(triggered)
		if triggered and _on_back.is_valid():
			_on_back.call()


func _cancel(animate_hide: bool) -> void:
	var was_locked := _locked
	_tracking = false
	_locked = false
	_haptic_fired = false
	if animate_hide or was_locked:
		_dismiss_indicator(false)


func _show_indicator(touch_y: float) -> void:
	if _layer == null or _indicator == null:
		return
	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()
	_indicator.tokens = GameState.get_tokens()
	_indicator.progress = 0.0
	var vp_h := get_viewport().get_visible_rect().size.y if get_viewport() != null else 844.0
	var y := clampf(touch_y - PILL_H * 0.5, 48.0, maxf(48.0, vp_h - PILL_H - 48.0))
	_indicator.position = Vector2(-PILL_W, y)
	_indicator.modulate.a = 0.0 if GameState.reduced_motion else 1.0
	_layer.visible = true
	_indicator.queue_redraw()


func _update_indicator(progress: float, touch_y: float) -> void:
	if _layer == null or _indicator == null or not _layer.visible:
		return
	_indicator.progress = progress
	var vp_h := get_viewport().get_visible_rect().size.y if get_viewport() != null else 844.0
	var y := clampf(touch_y - PILL_H * 0.5, 48.0, maxf(48.0, vp_h - PILL_H - 48.0))
	if GameState.reduced_motion:
		_indicator.position = Vector2(0.0, y)
		_indicator.modulate.a = progress
	else:
		var slide := lerpf(-PILL_W, 0.0, 1.0 - pow(1.0 - progress, 2.0))
		_indicator.position = Vector2(slide, y)
		_indicator.modulate.a = clampf(0.35 + progress * 0.65, 0.0, 1.0)
	_indicator.queue_redraw()


func _dismiss_indicator(triggered: bool) -> void:
	if _layer == null or _indicator == null:
		return
	if not _layer.visible:
		return
	if _indicator_tween != null and _indicator_tween.is_valid():
		_indicator_tween.kill()
	if DisplayServer.get_name() == "headless":
		_layer.visible = false
		return
	_indicator_tween = create_tween().set_parallel(true)
	if GameState.reduced_motion:
		_indicator_tween.tween_property(_indicator, "modulate:a", 0.0, 0.12)
	elif triggered:
		_indicator_tween.tween_property(_indicator, "position:x", -PILL_W, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_indicator_tween.tween_property(_indicator, "modulate:a", 0.0, 0.12)
	else:
		_indicator_tween.tween_property(_indicator, "position:x", -PILL_W, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_indicator_tween.tween_property(_indicator, "modulate:a", 0.0, 0.15)
	_indicator_tween.chain().tween_callback(func() -> void:
		if _layer != null:
			_layer.visible = false
	)
