class_name CardPress extends Node
## Makes a card tappable. It gives a little under the finger (after a moment, so a scroll
## that starts on it does not twitch) and opens on release, only for a real tap.

const HOLD_SEC := 0.06
const PRESSED_SCALE := 0.98
const SLOP := 18.0

var _card: Control
var _on_tap: Callable
var _except: Array[Control] = []
var _down := false
var _from := Vector2.ZERO
var _held := 0.0
var _sunk := false
var _tween: Tween = null


## `except`: buttons on the card that handle their own taps.
static func attach(card: Control, on_tap: Callable, except: Array[Control] = []) -> CardPress:
	var p := CardPress.new()
	p.name = "CardPress"
	p._card = card
	p._on_tap = on_tap
	p._except = except
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.offset_transform_enabled = true
	card.offset_transform_visual_only = true
	card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	card.gui_input.connect(p._on_input)
	card.add_child(p, false, Node.INTERNAL_MODE_BACK)
	p.set_process(false)
	return p


func _on_input(ev: InputEvent) -> void:
	var down := false
	var pos := Vector2.ZERO
	if ev is InputEventScreenTouch:
		down = (ev as InputEventScreenTouch).pressed
		pos = (ev as InputEventScreenTouch).position
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		down = (ev as InputEventMouseButton).pressed
		pos = (ev as InputEventMouseButton).position
	else:
		return
	pos = _card.get_global_transform() * pos
	if down:
		for c in _except:
			if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
				return
		_down = true
		_from = pos
		_held = 0.0
		set_process(true)
	elif _down:
		var ok := TapGuard.is_tap() and pos.distance_to(_from) <= SLOP
		_release()
		if ok and _on_tap.is_valid():
			_on_tap.call()


func _process(delta: float) -> void:
	if not TapGuard.is_tap() or not TapGuard.is_down():
		_release()
		return
	_held += delta
	if _held >= HOLD_SEC and not _sunk:
		_sunk = true
		_scale_to(PRESSED_SCALE, 0.08)


func _release() -> void:
	_down = false
	set_process(false)
	if _sunk:
		_sunk = false
		_scale_to(1.0, 0.16)


func _scale_to(s: float, sec: float) -> void:
	if GameState.reduced_motion or not _card.is_inside_tree():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = _card.create_tween()
	_tween.tween_property(_card, "offset_transform_scale", Vector2(s, s), sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
