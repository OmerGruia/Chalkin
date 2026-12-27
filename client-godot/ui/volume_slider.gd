class_name VolumeSlider extends Control
## A drawn 0..100 slider matching SwitchKnob's warm tactile style.
## Horizontal drags adjust the level (and prevent the enclosing ScrollContainer from
## scrolling); vertical drags starting here still scroll the drawer. Changes emit
## `value_previewed` while dragging and `value_committed` once when the drag ends.

signal value_previewed(value: int)
signal value_committed(value: int, moved_from_muted: bool, user_released: bool)

enum _DragState { IDLE, PENDING, DRAGGING }
enum _Source { NONE, TOUCH, MOUSE }

const TRACK_H := 8.0
const KNOB_R := 12.0
const DRAG_SLOP := 10.0
const MIN_H := 58.0

var _label_text: String = ""
var _value: int = 100
var _start_value: int = 100
var _muted: bool = false
var _preview_unmuted: bool = false
var _tokens: Dictionary = {}
var _state: _DragState = _DragState.IDLE
var _source: _Source = _Source.NONE
var _touch_idx: int = -1
var _press_pos: Vector2 = Vector2.ZERO
var _track_sb: StyleBoxFlat = StyleBoxFlat.new()
var _fill_sb: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh_min_size()
	_update_accessibility()


func _ready() -> void:
	_refresh_min_size()
	_update_accessibility()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_SCROLL_BEGIN:
			if _state == _DragState.PENDING:
				_reset_drag()
			elif _state == _DragState.DRAGGING:
				finish_drag(true)
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				finish_drag(true)
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			finish_drag(true)
		NOTIFICATION_RESIZED:
			queue_redraw()


## The page is being taken down: nothing may be written now, that would rebuild it.
func _exit_tree() -> void:
	_reset_drag()


func set_label(text: String) -> void:
	if _label_text == text:
		return
	_label_text = text
	_update_accessibility()
	queue_redraw()


func set_value(val: int) -> void:
	var clamped := clampi(val, 0, 100)
	if _value == clamped:
		return
	_value = clamped
	_update_accessibility()
	queue_redraw()


func get_value() -> int:
	return _value


func set_muted(muted: bool) -> void:
	if _muted == muted:
		return
	_muted = muted
	_update_accessibility()
	queue_redraw()


func is_muted() -> bool:
	return _muted


func is_dragging() -> bool:
	return _state == _DragState.DRAGGING


func set_tokens(tokens: Dictionary) -> void:
	_tokens = tokens
	_refresh_min_size()
	queue_redraw()


func finish_drag(canceled: bool = false) -> void:
	if _state == _DragState.IDLE:
		return
	if _state == _DragState.PENDING:
		_reset_drag()
		return
	var committed_val := _value
	var moved_from_muted := _preview_unmuted
	_reset_drag()
	value_committed.emit(committed_val, moved_from_muted, not canceled)


func _reset_drag() -> void:
	if _state != _DragState.IDLE:
		var list := _list()
		if list != null:
			list.only_vertical = false
	_state = _DragState.IDLE
	_source = _Source.NONE
	_touch_idx = -1
	_preview_unmuted = false
	_update_accessibility()
	queue_redraw()


func _font() -> Font:
	return UITheme.get_sans_font()


func _font_size() -> int:
	return 16


func _value_font_size() -> int:
	return 14


func _text_row_h() -> float:
	var f := _font()
	var h := f.get_height(_font_size()) if f != null else 20.0
	return maxf(22.0, h + 4.0)


func _refresh_min_size() -> void:
	var needed := maxf(MIN_H, _text_row_h() + KNOB_R * 2.0 + 14.0)
	custom_minimum_size = Vector2(0, needed)


func _display_muted() -> bool:
	return _muted and not _preview_unmuted


func _value_text() -> String:
	return "Muted" if _display_muted() else "%d%%" % _value


func _update_accessibility() -> void:
	accessibility_name = "%s, %s" % [_label_text, _value_text()] if not _label_text.is_empty() else _value_text()


func _track_rect() -> Rect2:
	var pad := KNOB_R + 2.0
	var top := _text_row_h()
	var track_area_h := maxf(KNOB_R * 2.0 + 4.0, size.y - top)
	var cy := top + track_area_h * 0.5
	return Rect2(pad, cy - TRACK_H * 0.5, maxf(1.0, size.x - pad * 2.0), TRACK_H)


func _value_for_global_x(gx: float) -> int:
	var local_x := (get_global_transform_with_canvas().affine_inverse() * Vector2(gx, 0.0)).x
	var tr := _track_rect()
	var frac := clampf((local_x - tr.position.x) / maxf(1.0, tr.size.x), 0.0, 1.0)
	return clampi(int(roundf(frac * 100.0)), 0, 100)


func _is_in_track_hit_area(global_pos: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * global_pos
	var hit_top := maxf(0.0, _text_row_h() - 6.0)
	return local.x >= 0.0 and local.x <= size.x and local.y >= hit_top and local.y <= size.y


## The list this slider is in, or null.
func _list() -> SmoothScroll:
	var p := get_parent()
	while p != null:
		if p is ScrollContainer:
			for child in p.get_children(true):
				if child is SmoothScroll:
					return child as SmoothScroll
			return null
		p = p.get_parent()
	return null


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var st := event as InputEventScreenTouch
	if st != null:
		var list := _list()
		var list_has_it := list != null and list.mode == SmoothScroll.Mode.DRAG # caught while springing back
		if st.pressed and st.index == 0 and _state == _DragState.IDLE and not list_has_it:
			_source = _Source.TOUCH
			_touch_idx = st.index
			_start_pending(get_global_transform_with_canvas() * st.position)
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if mb.device == InputEvent.DEVICE_ID_EMULATION:
		return # the touch itself follows, and only that one says when iOS cancels it
	if _state != _DragState.IDLE:
		return
	_source = _Source.MOUSE
	_start_pending(get_global_transform_with_canvas() * mb.position)


## Presses come through _gui_input, so a slider under a header or a dialog, or scrolled
## out of the list, gets none. A drag that began here is followed wherever it goes.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if not st.pressed and _source == _Source.TOUCH and st.index == _touch_idx:
			if st.canceled:
				finish_drag(true)
			else:
				_handle_release(st.position)
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _source == _Source.TOUCH and sd.index == _touch_idx and _state != _DragState.IDLE:
			_handle_motion(sd.position, true)
		return
	if _state == _DragState.IDLE or _source != _Source.MOUSE or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_handle_motion(mm.position, false)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_handle_release(mb.position)


func _start_pending(global_pos: Vector2) -> void:
	_state = _DragState.PENDING
	_press_pos = global_pos
	_start_value = _value
	_preview_unmuted = false
	var list := _list()
	if list != null:
		list.only_vertical = true


func _handle_motion(global_pos: Vector2, is_touch: bool) -> void:
	if _state == _DragState.PENDING:
		var dx := absf(global_pos.x - _press_pos.x)
		var dy := absf(global_pos.y - _press_pos.y)
		if maxf(dx, dy) <= DRAG_SLOP:
			return
		if dy > dx:
			_reset_drag()
			return
		_state = _DragState.DRAGGING
		var list := _list()
		if list != null:
			list.cancel_drag()
		_apply_preview(_value_for_global_x(global_pos.x))
		if get_viewport() != null and (is_touch or _source == _Source.MOUSE):
			get_viewport().set_input_as_handled()
		return
	if _state == _DragState.DRAGGING:
		_apply_preview(_value_for_global_x(global_pos.x))
		if get_viewport() != null:
			get_viewport().set_input_as_handled()


func _handle_release(global_pos: Vector2) -> void:
	if _state == _DragState.DRAGGING:
		_apply_preview(_value_for_global_x(global_pos.x))
		finish_drag(false)
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if _state == _DragState.PENDING and _is_in_track_hit_area(_press_pos) and TapGuard.is_tap():
		var new_val := _value_for_global_x(global_pos.x)
		if _muted and (new_val != _start_value or new_val > 0):
			_preview_unmuted = true
		_value = new_val
		var moved_from_muted := _preview_unmuted
		_reset_drag()
		value_previewed.emit(new_val)
		value_committed.emit(new_val, moved_from_muted, true)
		return
	_reset_drag()


func _apply_preview(new_val: int) -> void:
	var changed := new_val != _value
	var unmuted_now := false
	if _muted and not _preview_unmuted and new_val != _start_value:
		_preview_unmuted = true
		unmuted_now = true
	_value = new_val
	if changed or unmuted_now:
		_update_accessibility()
		queue_redraw()
		value_previewed.emit(_value)
	else:
		queue_redraw()


func _draw() -> void:
	var tokens := _tokens if not _tokens.is_empty() else GameState.get_tokens()
	var night := UITheme.is_night_tokens(tokens)
	var muted_now := _display_muted()
	var text_col: Color = tokens["text_muted"] if muted_now else tokens["text"]
	var val_col: Color = tokens["text_muted"]
	var f := _font()
	if f != null:
		var lsz := _font_size()
		var vsz := _value_font_size()
		var baseline := f.get_ascent(lsz) + 2.0
		draw_string(f, Vector2(0.0, baseline), _label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz, text_col)
		var vtext := _value_text()
		var vw := f.get_string_size(vtext, HORIZONTAL_ALIGNMENT_LEFT, -1, vsz).x
		draw_string(f, Vector2(maxf(0.0, size.x - vw), baseline), vtext, HORIZONTAL_ALIGNMENT_LEFT, -1, vsz, val_col)

	var tr := _track_rect()
	var off := Color("#4A423B") if night else Color("#CFC5B7")
	var muted_fill := Color("#5F564E") if night else Color("#B3A99B")
	var accent: Color = muted_fill if muted_now else tokens["accent"]
	_track_sb.bg_color = off
	_track_sb.set_corner_radius_all(int(TRACK_H * 0.5))
	draw_style_box(_track_sb, tr)

	var frac := clampf(float(_value) / 100.0, 0.0, 1.0)
	var fill_w := tr.size.x * frac
	if fill_w > 0.5:
		_fill_sb.bg_color = accent
		_fill_sb.set_corner_radius_all(int(TRACK_H * 0.5))
		draw_style_box(_fill_sb, Rect2(tr.position.x, tr.position.y, maxf(TRACK_H, fill_w), tr.size.y))

	var r := KNOB_R + (1.5 if _state == _DragState.DRAGGING else 0.0)
	var cx := tr.position.x + fill_w
	var cy := tr.position.y + tr.size.y * 0.5
	var c := Vector2(cx, cy)
	draw_circle(c + Vector2(0, 1.2), r + 0.6, Color(0, 0, 0, 0.16), true, -1.0, true)
	var knob_col := (Color("#B5ABA0") if night else Color("#E5DED4")) if muted_now else Color("#FBF8F3")
	draw_circle(c, r, accent, true, -1.0, true) # a ring, or the knob is lost on the pale panel
	draw_circle(c, r - 2.0, knob_col, true, -1.0, true)
