class_name ArtViewer extends CanvasLayer
## One painting, large. It grows out of the card that was tapped. Pinch or double-tap to
## look closer (up to 3x), drag to move around, swipe down or tap outside to close.

const HeartBtn := preload("res://ui/heart_button.gd")

signal closed

const LAYER := 106
const OPEN_SEC := 0.30
const CLOSE_SEC := 0.20
const SWAP_SEC := 0.24
const MAX_ZOOM := 3.0
const SWIPE_CLOSE := 90.0
const TAP_SLOP := 14.0
const DOUBLE_TAP_MS := 300

var _host: Control
var _dim: ColorRect
var _stage: Control # catches every touch
var _pic: Control # FramedArt or a rounded picture
var _chrome: Control # title, buttons, close
var _title_label: Label = null
var _subtitle_label: Label = null
var _target_title := ""
var _target_subtitle := ""
var _heart: Button = null
var _row: Container = null
var _load_full_enabled := true
var _rest := Rect2()
var _from := Rect2()
var _zoom := 1.0
var _pan := Vector2.ZERO
var _touches := {}
var _press_pos := Vector2.ZERO
var _moved := false
var _pinched := false
var _pinch_span := 0.0
var _last_tap_ms := -10000
var _tap_serial := 0
var _swap_serial := 0
var _swap_pic: Control = null
var _swap_tween: Tween = null
var _tween: Tween = null
var _closing := false


## config: {item, title, subtitle, texture, tier (-1: no frame), from: Rect2,
##   favorite_id: String (optional; omitted on Shop preview and photo paintings),
##   load_full: bool (default true; false keeps the supplied preview texture only),
##   actions: [{name, text, icon, primary, danger, call: Callable(button)}]}
static func open(host: Control, node_name: String, config: Dictionary) -> ArtViewer:
	var v := ArtViewer.new()
	v.name = node_name
	v.layer = LAYER
	v._host = host
	host.add_child(v)
	v._build(config)
	return v


func _build(config: Dictionary) -> void:
	var tokens := GameState.get_tokens()
	_dim = ColorRect.new()
	_dim.name = "Scrim"
	_dim.color = Color(0.07, 0.055, 0.045, 0.90)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.gui_input.connect(_on_stage_input)
	add_child(_stage)

	_load_full_enabled = bool(config.get("load_full", true))
	var tex := config.get("texture") as Texture2D
	var tier := int(config.get("tier", -1))
	_pic = _make_pic(tex, tier)
	_stage.add_child(_pic)

	_chrome = Control.new()
	_chrome.name = "Chrome"
	_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chrome)
	_build_chrome(config, tokens)
	EdgeSwipeBack.attach(
		self,
		close,
		func() -> bool: return not _closing and _zoom <= 1.05
	)
	_layout()
	_stage.resized.connect(_layout)
	_from = config.get("from", Rect2())
	if _load_full_enabled:
		_load_full(config.get("item", {}), _swap_serial)
	if DisplayServer.get_name() == "headless":
		return
	FramePacer.hold(OPEN_SEC + 0.15)
	_dim.modulate.a = 0.0
	_chrome.modulate.a = 0.0
	_tween = create_tween().set_parallel(true)
	if GameState.reduced_motion:
		_pic.modulate.a = 0.0
		for n: CanvasItem in [_dim, _chrome, _pic]:
			_tween.tween_property(n, "modulate:a", 1.0, 0.12)
		return
	_tween.tween_property(_dim, "modulate:a", 1.0, OPEN_SEC * 0.8)
	_tween.tween_property(_chrome, "modulate:a", 1.0, 0.18).set_delay(OPEN_SEC * 0.6)
	if _from.size.x > 1.0:
		_tween.tween_method(_place_between, 0.0, 1.0, OPEN_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_place_between(0.0)
	else:
		_pic.modulate.a = 0.0
		_tween.tween_property(_pic, "modulate:a", 1.0, 0.2)


func _make_pic(tex: Texture2D, tier: int) -> Control:
	var pic: Control
	if tier >= 0:
		var framed := FramedArt.new(tier)
		framed.set_art(tex)
		pic = framed
	else:
		var art := RoundedArt.new(RoundedArt.all(14.0))
		art.texture = tex
		pic = art
	pic.name = "Picture"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func _exit_tree() -> void:
	_kill_swap()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _build_chrome(config: Dictionary, tokens: Dictionary) -> void:
	var insets := UITheme.get_safe_insets(_host)
	var is_phone := UITheme.is_phone_portrait(_host)
	var x := Button.new()
	x.name = "CloseButton"
	x.custom_minimum_size = Vector2(44, 44)
	x.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(x, tokens, false, 22)
	UITheme.set_button_icon(x, "close", tokens, false, true)
	UITheme.attach_button_feedback(x, false, true)
	x.pressed.connect(close)
	_chrome.add_child(x)
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	x.offset_left = -44.0 - 14.0 - float(insets["right"])
	x.offset_right = x.offset_left + 44.0
	x.offset_top = float(insets["top"]) + 8.0
	x.offset_bottom = x.offset_top + 44.0

	var item: Dictionary = config.get("item", {})
	var fav_id := str(config.get("favorite_id", ""))
	if not fav_id.is_empty() and not bool(item.get("is_custom_photo", false)):
		set_favorite_target(fav_id)

	var foot := VBoxContainer.new()
	foot.name = "Foot"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 4)
	_chrome.add_child(foot)
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.anchor_right = 1.0
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_left = 14.0 + float(insets["left"])
	foot.offset_right = -14.0 - float(insets["right"])
	foot.offset_bottom = -maxf(16.0, float(insets["bottom"]) + 8.0)
	foot.offset_top = foot.offset_bottom
	_target_title = str(config.get("title", ""))
	_target_subtitle = str(config.get("subtitle", ""))
	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = _target_title
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_serif_title(_title_label, 20 if is_phone else 24)
	_title_label.add_theme_color_override("font_color", Color("#F7F0E4"))
	foot.add_child(_title_label)
	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.text = _target_subtitle
	_subtitle_label.visible = not _target_subtitle.is_empty()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", Color("#CFC4B4"))
	foot.add_child(_subtitle_label)
	var actions: Array = config.get("actions", [])
	if actions.is_empty():
		return
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	foot.add_child(gap)
	_row = HBoxContainer.new()
	(_row as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 10)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_row)
	for a: Dictionary in actions:
		var b := Button.new()
		b.name = str(a.get("name", "Action"))
		b.text = str(a.get("text", ""))
		b.focus_mode = Control.FOCUS_NONE
		var icon_only := b.text.is_empty()
		b.custom_minimum_size = Vector2(48 if icon_only else (0 if is_phone else 170), 48)
		if is_phone and not icon_only:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var primary := bool(a.get("primary", false))
		UITheme.apply_pill_button(b, tokens, primary, 22)
		if a.has("icon"):
			UITheme.set_button_icon(b, str(a["icon"]), tokens, primary, icon_only)
		if bool(a.get("danger", false)):
			UITheme.apply_danger_button(b, tokens, 22, str(a.get("icon", "clear")))
			if icon_only:
				b.text = ""
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not icon_only:
			UITheme.hug_icon(b)
		b.tooltip_text = str(a.get("hint", b.text))
		UITheme.attach_button_feedback(b)
		var cb: Callable = a.get("call", Callable())
		b.pressed.connect(func() -> void:
			if cb.is_valid() and not _closing:
				cb.call(b)
		)
		_row.add_child(b)


## Shows or updates the reusable favorite heart next to Close (empty id hides it).
func set_favorite_target(canvas_id: String) -> void:
	if canvas_id.is_empty():
		if _heart != null:
			_heart.set_canvas_id("")
			_heart.visible = false
		return
	var tokens := GameState.get_tokens()
	if _heart == null:
		_heart = HeartBtn.new(canvas_id, true)
		_chrome.add_child(_heart)
		var insets := UITheme.get_safe_insets(_host)
		_heart.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_heart.offset_left = -44.0 - 10.0 - 44.0 - 14.0 - float(insets["right"])
		_heart.offset_right = _heart.offset_left + 44.0
		_heart.offset_top = float(insets["top"]) + 8.0
		_heart.offset_bottom = _heart.offset_top + 44.0
	else:
		_heart.set_canvas_id(canvas_id)
	_heart.restyle(tokens, true)
	_heart.visible = true


func _layout() -> void:
	if _pic == null or _stage.size.x < 1.0:
		return
	var insets := UITheme.get_safe_insets(_host)
	var aspect := 0.75
	var tex: Texture2D = (_pic as FramedArt).get_art() if _pic is FramedArt else (_pic as RoundedArt).texture
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var foot := _chrome.get_node("Foot") as Control
	var top := float(insets["top"]) + 60.0
	var bottom := _stage.size.y - foot.get_combined_minimum_size().y - maxf(16.0, float(insets["bottom"]) + 8.0) - 14.0
	var room := Vector2(_stage.size.x * 0.92, maxf(160.0, bottom - top))
	var sz: Vector2
	if _pic is FramedArt:
		var w := minf(room.x, FramedArt.width_for(room.y, aspect))
		sz = Vector2(w, FramedArt.height_for(w, aspect))
	else:
		var w := minf(room.x, room.y * aspect)
		sz = Vector2(w, w / aspect)
	_rest = Rect2(Vector2((_stage.size.x - sz.x) * 0.5, top + (room.y - sz.y) * 0.5), sz)
	_pic.size = sz
	_apply()


func _apply() -> void:
	_pic.scale = Vector2(_zoom, _zoom)
	_pic.position = _rest.position + _pan


## 0: over the card it came from. 1: in place.
func _place_between(t: float) -> void:
	var s := lerpf(_from.size.x / maxf(1.0, _rest.size.x), 1.0, t)
	_pic.scale = Vector2(s, s)
	var c := _from.get_center().lerp(_rest.get_center(), t)
	_pic.position = c - _rest.size * s * 0.5


## Shows or hides an action button by its configured name.
func set_action_visible(action_name: String, is_visible: bool) -> void:
	if _row == null:
		return
	var btn := _row.get_node_or_null(action_name) as Control
	if btn != null:
		btn.visible = is_visible


## Cross-fades to another painting and its title, fitting the new frame/aspect and
## resetting zoom and pan. Instant with Gentle Motion (reduced_motion). Safe under
## rapid repeated calls or closing mid-fade.
func swap_item(config: Dictionary) -> void:
	if _closing:
		return
	_swap_serial += 1
	var serial := _swap_serial
	var animate := not GameState.reduced_motion and bool(config.get("animate", DisplayServer.get_name() != "headless")) and is_inside_tree()
	# Clean up any previous fade before capturing the current picture as outgoing.
	_kill_swap()
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	_dim.modulate.a = 1.0
	_chrome.modulate.a = 1.0
	_chrome.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED

	var old_pic := _pic
	_zoom = 1.0
	_pan = Vector2.ZERO
	_touches.clear()
	_moved = false
	_pinched = false
	_last_tap_ms = -10000

	var item: Dictionary = config.get("item", {})
	if config.has("load_full"):
		_load_full_enabled = bool(config.get("load_full", true))
	_target_title = str(config.get("title", ""))
	_target_subtitle = str(config.get("subtitle", ""))
	set_favorite_target("" if bool(item.get("is_custom_photo", false)) else str(config.get("favorite_id", "")))

	var tex := config.get("texture") as Texture2D
	var tier := int(config.get("tier", -1))
	_pic = _make_pic(tex, tier)
	_stage.add_child(_pic)
	if not animate:
		if old_pic != null and is_instance_valid(old_pic):
			if old_pic.get_parent() != null:
				old_pic.get_parent().remove_child(old_pic)
			old_pic.queue_free()
		_layout()
		_apply_target_labels()
		if _load_full_enabled:
			_load_full(item, serial)
		return

	_swap_pic = old_pic
	_stage.move_child(_swap_pic, _pic.get_index())
	_pic.modulate.a = 0.0
	_layout()

	FramePacer.hold(SWAP_SEC + 0.12)
	var swapped_text := [false]
	_swap_tween = create_tween().set_parallel(true)
	_swap_tween.tween_property(_swap_pic, "modulate:a", 0.0, SWAP_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_property(_pic, "modulate:a", 1.0, SWAP_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_method(func(t: float) -> void:
		if _closing or serial != _swap_serial or not is_inside_tree():
			return
		if t >= 0.5 and not swapped_text[0]:
			swapped_text[0] = true
			_apply_target_labels()
		var a := absf(1.0 - t * 2.0)
		if _title_label != null and is_instance_valid(_title_label):
			_title_label.modulate.a = a
		if _subtitle_label != null and is_instance_valid(_subtitle_label):
			_subtitle_label.modulate.a = a
	, 0.0, 1.0, SWAP_SEC)
	_swap_tween.chain().tween_callback(func() -> void:
		if serial == _swap_serial:
			_kill_swap()
	)
	if _load_full_enabled:
		_load_full(item, serial)


func _apply_target_labels() -> void:
	if _title_label != null and is_instance_valid(_title_label):
		_title_label.text = _target_title
		_title_label.modulate.a = 1.0
	if _subtitle_label != null and is_instance_valid(_subtitle_label):
		_subtitle_label.text = _target_subtitle
		_subtitle_label.visible = not _target_subtitle.is_empty()
		_subtitle_label.modulate.a = 1.0


func _kill_swap() -> void:
	if _swap_tween != null:
		if _swap_tween.is_valid():
			_swap_tween.kill()
		_swap_tween = null
	if _swap_pic != null and is_instance_valid(_swap_pic):
		if _swap_pic.get_parent() != null:
			_swap_pic.get_parent().remove_child(_swap_pic)
		_swap_pic.queue_free()
	_swap_pic = null
	if _pic != null and is_instance_valid(_pic):
		_pic.modulate.a = 1.0
	_apply_target_labels()


## The card's small picture shows at once; the full one replaces it when it is loaded.
func _load_full(item: Dictionary, serial: int = _swap_serial) -> void:
	if item.is_empty() or DisplayServer.get_name() == "headless":
		return
	var path := FramedExport.full_art_path(item)
	if path.is_empty():
		return
	var tex: Texture2D = null
	if AssetCache.is_imported(path):
		if ResourceLoader.load_threaded_request(path) != OK:
			return
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree() or _closing or serial != _swap_serial:
				return
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			tex = ResourceLoader.load_threaded_get(path) as Texture2D
	else:
		await get_tree().create_timer(OPEN_SEC + 0.05).timeout
		if not is_inside_tree() or _closing or serial != _swap_serial:
			return
		tex = FramedExport.full_texture(item)
	if tex == null or not is_inside_tree() or _closing or serial != _swap_serial:
		return
	if _tween != null and _tween.is_valid():
		await _tween.finished
	if not is_inside_tree() or _closing or serial != _swap_serial:
		return
	if _pic is FramedArt:
		(_pic as FramedArt).set_art(tex)
	else:
		(_pic as RoundedArt).texture = tex
	if is_zero_approx(_pan.length()) and is_equal_approx(_zoom, 1.0):
		_layout()


func is_closing() -> bool:
	return _closing


func close(animate: bool = true) -> void:
	if _closing:
		if not animate and not is_queued_for_deletion():
			queue_free() # do not wait for the closing animation
		return
	_closing = true
	_swap_serial += 1
	_kill_swap()
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_chrome.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	closed.emit()
	if not animate or DisplayServer.get_name() == "headless" or not is_inside_tree():
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = null
		queue_free()
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	FramePacer.hold(CLOSE_SEC + 0.15)
	_tween = create_tween().set_parallel(true)
	var sec := 0.12 if GameState.reduced_motion else CLOSE_SEC
	_tween.tween_property(_dim, "modulate:a", 0.0, sec)
	_tween.tween_property(_chrome, "modulate:a", 0.0, sec * 0.6)
	_tween.tween_property(_pic, "modulate:a", 0.0, sec).set_ease(Tween.EASE_IN)
	if not GameState.reduced_motion:
		var s := _pic.scale * 0.9
		_tween.tween_property(_pic, "scale", s, sec)
		_tween.tween_property(_pic, "position", _pic.position + _rest.size * (_pic.scale - s) * 0.5 + Vector2(0, 24), sec)
	_tween.chain().tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ---------------------------------------------------------------- touch

func _on_stage_input(e: InputEvent) -> void:
	if _closing:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_finger_down(t.index, t.position)
		else:
			_finger_up(t.index, t.position)
	elif e is InputEventScreenDrag:
		_finger_move((e as InputEventScreenDrag).index, (e as InputEventScreenDrag).position)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_finger_down(0, mb.position)
			else:
				_finger_up(0, mb.position)
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(mb.position, 1.1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1)
			_settle()
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and _touches.has(0):
		_finger_move(0, (e as InputEventMouseMotion).position)
	elif e is InputEventMagnifyGesture:
		_zoom_at((e as InputEventMagnifyGesture).position, (e as InputEventMagnifyGesture).factor)
		_settle()


func _finger_down(i: int, pos: Vector2) -> void:
	_kill_swap()
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_dim.modulate.a = 1.0
		_chrome.modulate.a = 1.0
		_pic.modulate.a = 1.0
		_apply()
	_touches[i] = pos
	if _touches.size() == 1:
		_press_pos = pos
		_moved = false
		_pinched = false
	elif _touches.size() == 2:
		_pinched = true
		_pinch_span = _span()


func _span() -> float:
	var p: Array = _touches.values()
	return maxf(20.0, (p[0] as Vector2).distance_to(p[1]))


func _finger_move(i: int, pos: Vector2) -> void:
	if not _touches.has(i):
		return
	var before: Vector2 = _touches[i]
	_touches[i] = pos
	if _touches.size() >= 2:
		var p: Array = _touches.values()
		var mid: Vector2 = ((p[0] as Vector2) + (p[1] as Vector2)) * 0.5
		_pan += (pos - before) * 0.5
		var s := _span()
		_zoom_at(mid, s / _pinch_span)
		_pinch_span = s
		return
	if pos.distance_to(_press_pos) > TAP_SLOP:
		_moved = true
	if not _moved:
		return
	_pan += pos - before
	if _zoom <= 1.01:
		# Pulling the picture down lets the page behind show through.
		_dim.modulate.a = 1.0 - clampf(_pan.y / 420.0, 0.0, 0.6)
		_chrome.modulate.a = 1.0 - clampf(absf(_pan.y) / 120.0, 0.0, 1.0)
	_apply()


func _finger_up(i: int, pos: Vector2) -> void:
	if not _touches.has(i):
		return
	_touches.erase(i)
	if not _touches.is_empty():
		return
	if not _moved and not _pinched:
		_tapped(pos)
		return
	if not _pinched and _zoom <= 1.01 and _pan.y > SWIPE_CLOSE:
		close()
		return
	_settle()


func _tapped(pos: Vector2) -> void:
	var on_picture := Rect2(_pic.position, _rest.size * _zoom).has_point(pos)
	var now := Time.get_ticks_msec()
	if on_picture and now - _last_tap_ms < DOUBLE_TAP_MS:
		_last_tap_ms = -10000
		var goal := 1.0 if _zoom > 1.05 else 2.2
		var pan := Vector2.ZERO
		if goal > 1.0:
			var local := (pos - _pic.position) / _zoom
			pan = pos - local * goal - _rest.position
		_glide(goal, _clamped(pan, goal))
		return
	_last_tap_ms = now
	if not on_picture:
		close()


func _zoom_at(at: Vector2, factor: float) -> void:
	_kill_swap()
	var z := clampf(_zoom * factor, 0.8, MAX_ZOOM * 1.15)
	var local := (at - _rest.position - _pan) / _zoom
	_pan = at - _rest.position - local * z
	_zoom = z
	_chrome.modulate.a = 1.0 - clampf((_zoom - 1.0) * 4.0, 0.0, 1.0)
	_chrome.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if _zoom > 1.2 else Control.MOUSE_BEHAVIOR_INHERITED
	_apply()


## The picture never leaves the screen: centred while it fits, else its edge at most.
func _clamped(pan: Vector2, z: float) -> Vector2:
	var sz := _rest.size * z
	var out := pan
	for axis in range(2):
		var lo := _stage.size[axis] - 12.0 - sz[axis] - _rest.position[axis]
		var hi := 12.0 - _rest.position[axis]
		out[axis] = (_stage.size[axis] - sz[axis]) * 0.5 - _rest.position[axis] if lo > hi else clampf(pan[axis], lo, hi)
	return Vector2.ZERO if z <= 1.01 else out


func _settle() -> void:
	var z := clampf(_zoom, 1.0, MAX_ZOOM)
	_glide(z, _clamped(_pan, z))


func _glide(z: float, pan: Vector2) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var z0 := _zoom
	var p0 := _pan
	_chrome.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if z > 1.05 else Control.MOUSE_BEHAVIOR_INHERITED
	var step := func(t: float) -> void:
		_zoom = lerpf(z0, z, t)
		_pan = p0.lerp(pan, t)
		_apply()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		step.call(1.0)
		_dim.modulate.a = 1.0
		_chrome.modulate.a = 0.0 if z > 1.05 else 1.0
		return
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(step, 0.0, 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_dim, "modulate:a", 1.0, 0.2)
	_tween.tween_property(_chrome, "modulate:a", 0.0 if z > 1.05 else 1.0, 0.2)
