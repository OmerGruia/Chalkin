class_name PhotoCrop extends Panel
## The 3:4 window a photo is framed in. Drag to move it, pinch to size it (up to 3x),
## double-tap to look closer or go back.

const MAX_ZOOM := 3.0
const DOUBLE_TAP_MS := 300

var _pic: TextureRect
var _img := Vector2.ONE
var _zoom := 1.0
var _pan := Vector2.ZERO
var _touches := {}
var _span := 1.0
var _moved := 0.0
var _last_tap := -10000
var _tween: Tween = null
var locked := false


func _init(tex: Texture2D, tokens: Dictionary) -> void:
	name = "PhotoCrop"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_img = Vector2(maxf(1.0, tex.get_width()), maxf(1.0, tex.get_height()))
	var sb := StyleBoxFlat.new()
	sb.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
	sb.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", sb)
	_pic = TextureRect.new()
	_pic.texture = tex
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	resized.connect(_apply)


## The visible part of the photo, 0 to 1 on both axes.
func crop() -> Rect2:
	var shown := _pic.size.max(Vector2.ONE)
	var at := (-_pic.position / shown).clamp(Vector2.ZERO, Vector2.ONE)
	return Rect2(at, (size / shown).clamp(Vector2.ZERO, Vector2.ONE - at))


func _shown(z: float) -> Vector2:
	return _img * maxf(size.x / _img.x, size.y / _img.y) * z


func _apply() -> void:
	var s := _shown(_zoom)
	var room := ((s - size) * 0.5).max(Vector2.ZERO)
	_pan = _pan.clamp(-room, room)
	_pic.size = s
	_pic.position = (size - s) * 0.5 + _pan


func zoom_at(at: Vector2, factor: float) -> void:
	var z := clampf(_zoom * factor, 1.0, MAX_ZOOM)
	var from_mid := at - size * 0.5
	_pan = from_mid - (from_mid - _pan) * (z / _zoom)
	_zoom = z
	_apply()


func _gui_input(e: InputEvent) -> void:
	if locked:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed and not t.canceled:
			_down(t.index, t.position)
		else:
			_up(t.index, t.position)
	elif e is InputEventScreenDrag:
		_move((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down(0, mb.position)
			else:
				_up(0, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(mb.position, 1.1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(mb.position, 1.0 / 1.1)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		_move(0, (e as InputEventMouseMotion).position)
	elif e is InputEventMagnifyGesture:
		zoom_at((e as InputEventMagnifyGesture).position, (e as InputEventMagnifyGesture).factor)
	accept_event()


func _down(i: int, pos: Vector2) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _touches.is_empty():
		_moved = 0.0
	_touches[i] = pos
	if _touches.size() == 2:
		_span = _spread()
		_moved = 1000.0


func _spread() -> float:
	var p: Array = _touches.values()
	return maxf(20.0, (p[0] as Vector2).distance_to(p[1]))


func _move(i: int, pos: Vector2) -> void:
	if not _touches.has(i):
		return
	var by := pos - (_touches[i] as Vector2)
	_touches[i] = pos
	_moved += by.length()
	_pan += by / float(_touches.size())
	if _touches.size() >= 2:
		var p: Array = _touches.values()
		var s := _spread()
		zoom_at(((p[0] as Vector2) + (p[1] as Vector2)) * 0.5, s / _span)
		_span = s
	else:
		_apply()


func _up(i: int, pos: Vector2) -> void:
	if not _touches.erase(i) or not _touches.is_empty() or _moved > 12.0:
		return
	var now := Time.get_ticks_msec()
	if now - _last_tap < DOUBLE_TAP_MS:
		_last_tap = -10000
		_glide(pos, 1.0 if _zoom > 1.05 else 2.0)
	else:
		_last_tap = now


func _glide(at: Vector2, goal: float) -> void:
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		zoom_at(at, goal / _zoom)
		return
	_tween = create_tween()
	_tween.tween_method(func(z: float) -> void: zoom_at(at, z / _zoom), _zoom, goal, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
