class_name ScrollHandle
extends Control
## The slim bar at the right of a long list. It appears while the list moves, fades a
## moment later, and can be dragged to jump anywhere. While dragged it shows where the
## list is, from label_for (return "" for no bubble).

const HOLD_SEC := 1.3
const FADE_SEC := 0.25
const HIT_LEFT := 30.0
const HIT_RIGHT := 14.0
const MIN_THUMB := 48.0
const INSET := 6.0

var label_for: Callable = Callable()
## For a list that runs under the screen's edges: where the bar stays clear of them.
var edge_gap := 7.0
var bottom_gap := 0.0

var _sc: ScrollContainer = null
var _bar: VScrollBar = null
var _smooth: SmoothScroll = null
var _idle := HOLD_SEC + FADE_SEC
var _dragging := false
var _grab := 0.0
var _bubble: PanelContainer = null
var _bubble_label: Label = null
var _last_haptic_msec := 0


static func attach(scroll: ScrollContainer, host: Control, after: Node) -> ScrollHandle:
	var h := ScrollHandle.new()
	h.name = "ScrollHandle"
	h._sc = scroll
	h._bar = scroll.get_v_scroll_bar()
	h._smooth = SmoothScroll.attach(scroll)
	host.add_child(h)
	host.move_child(h, after.get_index() + 1)
	return h


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_sc.gui_input.connect(_on_list_input)
	_bubble = PanelContainer.new()
	_bubble.name = "Bubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	add_child(_bubble)
	_bubble_label = Label.new()
	_bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(_bubble_label)
	refresh_theme()


func refresh_theme() -> void:
	var tokens := GameState.get_tokens()
	var sb := StyleBoxFlat.new()
	sb.bg_color = tokens["text"]
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	_bubble.add_theme_stylebox_override("panel", sb)
	UITheme.apply_serif_title(_bubble_label, 16)
	_bubble_label.add_theme_color_override("font_color", tokens["bg"])
	queue_redraw()


func is_dragging() -> bool:
	return _dragging


## 0 at the top of the list, 1 at the end.
func progress() -> float:
	return clampf(_bar.value / maxf(1.0, _smooth.max_scroll()), 0.0, 1.0)


func _on_list_input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		_idle = 0.0
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_idle = 0.0


func _process(delta: float) -> void:
	if _smooth.max_scroll() < 24.0 or not _sc.is_visible_in_tree():
		_idle = HOLD_SEC + FADE_SEC
		_end_drag()
	elif _dragging or _smooth.is_moving():
		_idle = 0.0
	else:
		_idle += delta
	modulate.a = clampf(1.0 - (_idle - HOLD_SEC) / FADE_SEC, 0.0, 1.0)
	mouse_filter = Control.MOUSE_FILTER_STOP if modulate.a > 0.3 else Control.MOUSE_FILTER_IGNORE
	if modulate.a > 0.0:
		_layout()


func _track() -> Rect2:
	var r := _sc.get_global_rect()
	var gutter := maxf(0.0, (get_parent() as Control).size.x - r.end.x)
	# A list that reaches the screen edge keeps the bar just inside it.
	var x := r.end.x + minf(gutter * 0.5, 12.0) if gutter > 0.5 else r.end.x - edge_gap
	return Rect2(x, r.position.y + INSET, 0.0, maxf(1.0, r.size.y - INSET * 2.0 - bottom_gap))


func _thumb_height(track_h: float) -> float:
	return minf(track_h, maxf(MIN_THUMB, track_h * _bar.page / maxf(1.0, _bar.max_value)))


func _layout() -> void:
	var track := _track()
	var h := _thumb_height(track.size.y)
	size = Vector2(HIT_LEFT + HIT_RIGHT, h)
	global_position = Vector2(track.position.x - HIT_LEFT, track.position.y + (track.size.y - h) * progress())
	var text := str(label_for.call()) if _dragging and label_for.is_valid() else ""
	_bubble.visible = not text.is_empty()
	if _bubble.visible:
		if _bubble_label.text != text:
			_bubble_label.text = text
			_tick()
		_bubble.size = _bubble.get_combined_minimum_size()
		_bubble.position = Vector2(HIT_LEFT - 20.0 - _bubble.size.x, (h - _bubble.size.y) * 0.5)
	queue_redraw()


func _tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_haptic_msec >= 70:
		_last_haptic_msec = now
		IOSBridge.trigger_haptic("selection")


func _draw() -> void:
	var w := 8.0 if _dragging else 5.0
	var tokens := GameState.get_tokens()
	var col: Color = tokens["text"] if _dragging else tokens["text_muted"]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.9 if _dragging else 0.7)
	sb.set_corner_radius_all(int(ceilf(w * 0.5)))
	draw_style_box(sb, Rect2(HIT_LEFT - w * 0.5, 0.0, w, size.y))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_dragging = true
			_grab = mb.position.y
			_smooth.stop()
		else:
			_end_drag()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var track := _track()
		var room := maxf(1.0, track.size.y - _thumb_height(track.size.y))
		var top := global_position.y + (event as InputEventMouseMotion).position.y - _grab
		_smooth.jump_to(clampf((top - track.position.y) / room, 0.0, 1.0) * _smooth.max_scroll())
		_layout()
		accept_event()


func _end_drag() -> void:
	_dragging = false
	if _bubble != null:
		_bubble.visible = false
