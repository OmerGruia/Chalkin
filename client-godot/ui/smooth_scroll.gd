class_name SmoothScroll
extends Node
## Gives a vertical ScrollContainer the feel of an iOS list. Godot's own touch scrolling
## brakes at one fixed rate, reads the flick speed from a single frame, stops dead at the
## ends and moves in whole points (three pixels at a time on an iPhone).
## Use SmoothScroll.attach(scroll). Wheel and trackpad scrolling stay with Godot.

enum Mode { IDLE, DRAG, GLIDE, SPRING, GOTO }

const SLOP := 10.0
## iOS keeps 99.8% of the speed every millisecond.
const DECAY := 2.0
const MIN_SPEED := 14.0
const MAX_SPEED := 9000.0
const SAMPLE_USEC := 100000.0
const HOLD_USEC := 60000.0
const RUBBER := 0.55
const SPRING_RATE := 12.0
const SPRING_MAX_SPEED := 3000.0
const GOTO_RATE := 11.0

var mode: Mode = Mode.IDLE:
	set(v):
		var stopped := v == Mode.IDLE and mode != Mode.IDLE
		mode = v
		if stopped and max_scroll() <= 0.0:
			_sc.queue_sort() # shrank to fit while moving: back to its own place
## Points per second; positive moves towards the end of the list.
var velocity := 0.0
## Turn off when a shared ScrollContainer switches to horizontal mode.
var enabled := true:
	set(v):
		if enabled == v:
			return
		enabled = v
		if not enabled:
			_pressed = false
			velocity = 0.0
			mode = Mode.IDLE
			_pos = _bar.value
			_applied = _bar.value
			set_process(false)
			set_process_input(false)

var _sc: ScrollContainer = null
var _bar: VScrollBar = null
var _pos := 0.0 # past 0 or the end while the list is stretched
var _applied := 0.0
var _goto := 0.0
var _pressed := false
var _press_y := 0.0
var _press_x := 0.0
## A slider is under the finger: only a mostly vertical move scrolls.
var only_vertical := false
var _drag_y := 0.0
var _drag_raw := 0.0
var _samples: Array[Vector2] = [] # (usec since press, finger y)
var _press_usec := 0


static func attach(scroll: ScrollContainer) -> SmoothScroll:
	for child in scroll.get_children(true):
		if child is SmoothScroll:
			return child as SmoothScroll
	var s := SmoothScroll.new()
	s.name = "SmoothScroll"
	s._sc = scroll
	s._bar = scroll.get_v_scroll_bar()
	scroll.gui_input.connect(s._on_gui_input)
	scroll.sort_children.connect(s._place)
	scroll.add_child(s, false, Node.INTERNAL_MODE_BACK)
	return s


func _ready() -> void:
	set_process(false)
	set_process_input(false)


func is_moving() -> bool:
	return mode != Mode.IDLE


func max_scroll() -> float:
	return maxf(0.0, _bar.max_value - _bar.page)


## The finger belongs to something inside the list now (a slider): do not follow it.
func cancel_drag() -> void:
	if mode == Mode.DRAG:
		return
	_pressed = false
	set_process_input(false)


## Another gesture took the finger, even in the middle of a drag. The list stays put.
func let_go() -> void:
	_pressed = false
	set_process_input(false)
	if mode == Mode.DRAG:
		velocity = 0.0
		mode = Mode.SPRING if absf(_pos - clampf(_pos, 0.0, max_scroll())) > 0.01 else Mode.IDLE


func stop() -> void:
	jump_to(_bar.value)


func jump_to(value: float) -> void:
	_pos = clampf(value, 0.0, max_scroll())
	velocity = 0.0
	mode = Mode.IDLE
	_apply()


func scroll_to(value: float) -> void:
	if GameState.reduced_motion:
		jump_to(value)
		return
	stop()
	_goto = clampf(value, 0.0, max_scroll())
	mode = Mode.GOTO
	set_process(true)


# Runs before ScrollContainer's own handler, which never sees the accepted press and so
# never starts its own drag. The finger is followed in _input: the card under it may be
# replaced while the list moves.
func _on_gui_input(event: InputEvent) -> void:
	if not enabled:
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if mb.device != InputEvent.DEVICE_ID_EMULATION:
		return
	_sc.accept_event()
	_adopt_outside_change()
	_pressed = true
	var at := _sc.get_global_transform_with_canvas() * mb.position
	_press_x = at.x
	_press_y = at.y
	_drag_y = _press_y
	_press_usec = Time.get_ticks_usec()
	_samples = [Vector2(0.0, _press_y)]
	velocity = 0.0
	# A touch stops a moving list; a stretched one keeps its stretch under the finger.
	if mode == Mode.SPRING:
		_begin_drag(_press_y)
	else:
		mode = Mode.IDLE
	set_process(true)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not enabled or not _pressed or event.device != InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_finger_moved((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_release()


func _finger_moved(at: Vector2) -> void:
	var y := at.y
	_samples.append(Vector2(float(Time.get_ticks_usec() - _press_usec), y))
	while _samples.size() > 2 and _samples[-1].x - _samples[1].x >= SAMPLE_USEC:
		_samples.remove_at(0)
	if mode != Mode.DRAG:
		if absf(y - _press_y) <= SLOP or max_scroll() <= 0.0:
			return
		if only_vertical and absf(y - _press_y) < absf(at.x - _press_x):
			return
		# Start from the edge of the slop, so the list does not jump.
		_begin_drag(_press_y + signf(y - _press_y) * SLOP)
	_adopt_outside_change()
	_drag_raw += _drag_y - y
	_drag_y = y
	_pos = _stretched(_drag_raw)
	_apply()


func _begin_drag(from_y: float) -> void:
	mode = Mode.DRAG
	_drag_y = from_y
	_drag_raw = _unstretched(_pos)
	# Lets go of any button held under the finger, as ScrollContainer does.
	_sc.scroll_started.emit()
	_sc.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)


func _release() -> void:
	_pressed = false
	set_process_input(false)
	if mode != Mode.DRAG:
		return
	velocity = _flick_speed(float(Time.get_ticks_usec() - _press_usec))
	if absf(_pos - clampf(_pos, 0.0, max_scroll())) > 0.01:
		velocity = clampf(velocity * RUBBER, -SPRING_MAX_SPEED, SPRING_MAX_SPEED)
		mode = Mode.SPRING
	elif absf(velocity) > MIN_SPEED:
		mode = Mode.GLIDE
	else:
		velocity = 0.0
		mode = Mode.IDLE


func _flick_speed(now: float) -> float:
	var last := _samples[-1]
	if now - last.x > HOLD_USEC:
		return 0.0
	var dt := (last.x - _samples[0].x) / 1000000.0
	if dt < 0.004:
		return 0.0
	return clampf((_samples[0].y - last.y) / dt, -MAX_SPEED, MAX_SPEED)


func _process(delta: float) -> void:
	if _pressed and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_release() # the release went missing, e.g. a system alert took over
	step(minf(delta, 0.05))


func step(dt: float) -> void:
	_adopt_outside_change()
	var end := max_scroll()
	match mode:
		Mode.GLIDE:
			var keep := exp(-DECAY * dt)
			_pos += velocity / DECAY * (1.0 - keep)
			velocity *= keep
			if _pos < 0.0 or _pos > end:
				_pos = clampf(_pos, 0.0, end)
				velocity = clampf(velocity, -SPRING_MAX_SPEED, SPRING_MAX_SPEED)
				if GameState.reduced_motion:
					velocity = 0.0
				mode = Mode.SPRING
			elif absf(velocity) < MIN_SPEED:
				velocity = 0.0
				mode = Mode.IDLE
			_apply()
		Mode.SPRING:
			var edge := 0.0 if _pos < end * 0.5 else end
			var x := _pos - edge
			var pull := (velocity + SPRING_RATE * x) * dt
			var fade := exp(-SPRING_RATE * dt)
			x = (x + pull) * fade
			velocity = (velocity - SPRING_RATE * pull) * fade
			if absf(x) < 0.3 and absf(velocity) < 8.0:
				x = 0.0
				velocity = 0.0
				mode = Mode.IDLE
			_pos = edge + x
			_apply()
		Mode.GOTO:
			_goto = minf(_goto, end)
			_pos = lerpf(_pos, _goto, 1.0 - exp(-GOTO_RATE * dt))
			velocity = (_goto - _pos) * GOTO_RATE
			if absf(_goto - _pos) < 0.5:
				_pos = _goto
				velocity = 0.0
				mode = Mode.IDLE
			_apply()
	if mode == Mode.IDLE and not _pressed:
		set_process(false)


## Something else moved the list (a wheel, a view change, a restored position).
func _adopt_outside_change() -> void:
	if is_equal_approx(_bar.value, _applied):
		return
	_applied = _bar.value
	_pos = _bar.value
	_drag_raw = _pos
	if mode != Mode.DRAG:
		mode = Mode.IDLE
		velocity = 0.0


func _apply() -> void:
	_bar.value = clampf(_pos, 0.0, max_scroll())
	_applied = _bar.value
	_place()


# ScrollContainer rounds to whole points when it lays out; put the list where it belongs,
# to the nearest real pixel.
func _place() -> void:
	if not _sc.is_inside_tree() or not enabled:
		return
	if mode == Mode.IDLE and max_scroll() <= 0.0:
		return # it all fits: the list keeps the place its container gave it
	var at := _bar.value
	if mode == Mode.DRAG or mode == Mode.SPRING:
		at = _pos
	var px := maxf(1.0, _sc.get_viewport().get_final_transform().get_scale().y)
	var top := _sc.get_theme_stylebox("panel").get_margin(SIDE_TOP)
	for child in _sc.get_children():
		var c := child as Control
		if c != null and not c.top_level:
			c.position.y = top - roundf(at * px) / px


func _stretched(raw: float) -> float:
	var inside := clampf(raw, 0.0, max_scroll())
	if raw == inside or GameState.reduced_motion:
		return inside
	var page := maxf(1.0, _bar.page)
	var over := absf(raw - inside)
	return inside + signf(raw - inside) * page * (1.0 - 1.0 / (over * RUBBER / page + 1.0))


func _unstretched(pos: float) -> float:
	var inside := clampf(pos, 0.0, max_scroll())
	if pos == inside:
		return pos
	var page := maxf(1.0, _bar.page)
	var over := minf(absf(pos - inside), page * 0.95)
	return inside + signf(pos - inside) * page / RUBBER * (1.0 / (1.0 - over / page) - 1.0)
