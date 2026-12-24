extends Node
## Tells a real tap from a scroll. Cards inside scrolling lists open on release only when
## is_tap() is true: the finger never strayed from where it landed, and it did not land to
## stop a list that was still gliding. Comparing only the start and end points is not
## enough: a card moves with the finger, and a finger can come back to where it started.

const TAP_SLOP := 10.0
## A list moving faster than this (logical px/s) when touched is being stopped, not tapped.
const GLIDE_SPEED := 40.0
const GLIDE_RECENT_USEC := 100000

var _start := Vector2.ZERO
var _is_tap := true
var _down := false
var _last_scroll_usec := -GLIDE_RECENT_USEC
var _scroll_speed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_tap() -> bool:
	return _is_tap


## Whether a finger (or the mouse button) is down.
func is_down() -> bool:
	return _down


## Where the last touch landed.
func last_press() -> Vector2:
	return _start


## Call once for every ScrollContainer that holds tappable cards.
func watch(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar.has_meta("tap_guard_value"):
		return
	bar.set_meta("tap_guard_value", bar.value)
	bar.value_changed.connect(_on_scrolled.bind(bar))


func _on_scrolled(value: float, bar: ScrollBar) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _last_scroll_usec) / 1000000.0, 0.004, 0.1)
	_scroll_speed = absf(value - float(bar.get_meta("tap_guard_value"))) / dt
	bar.set_meta("tap_guard_value", value)
	_last_scroll_usec = now


func _is_gliding() -> bool:
	return Time.get_ticks_usec() - _last_scroll_usec < GLIDE_RECENT_USEC and _scroll_speed > GLIDE_SPEED


# Runs before the cards' own input handlers, so is_tap() is settled when they ask.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index > 0:
			_is_tap = false
		elif st.pressed:
			_press(st.position)
		else:
			_move(st.position)
			_down = false
	elif event is InputEventScreenDrag:
		_move((event as InputEventScreenDrag).position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb == null:
			if (event as InputEventMouse).button_mask & MOUSE_BUTTON_MASK_LEFT:
				_move((event as InputEventMouse).position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(mb.position)
			else:
				_move(mb.position)
				_down = false


func _press(pos: Vector2) -> void:
	_start = pos
	_down = true
	_is_tap = not _is_gliding()


func _move(pos: Vector2) -> void:
	if pos.distance_to(_start) > TAP_SLOP:
		_is_tap = false
