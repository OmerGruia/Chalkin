class_name HeartButton extends Button
## Reusable favorite heart toggle (finish card, ArtViewer, Surprise Me).
## Stays in step with GameState.favorites, pops on tap unless Gentle Motion is on,
## and draws the heart in the app's 2px rounded-stroke icon style.

signal favorite_changed(is_fav: bool)

var _canvas_id := ""
var _is_fav := false
var _use_pill := false
var _tokens := {}
var _icon_half := 9.5


func _init(canvas_id: String = "", use_pill: bool = false) -> void:
	name = "FavoriteHeart"
	custom_minimum_size = Vector2(44, 44)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = not use_pill
	_use_pill = use_pill
	_canvas_id = canvas_id
	_is_fav = GameState.is_favorite(_canvas_id)
	tooltip_text = "Remove from Favorites" if _is_fav else "Add to Favorites"
	UITheme.attach_button_feedback(self, false, true)
	pressed.connect(_on_pressed)


func _ready() -> void:
	if not GameState.settings_changed.is_connected(_sync_from_state):
		GameState.settings_changed.connect(_sync_from_state)
	restyle(GameState.get_tokens())
	_sync_from_state()


func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_sync_from_state):
		GameState.settings_changed.disconnect(_sync_from_state)


func get_canvas_id() -> String:
	return _canvas_id


func set_canvas_id(canvas_id: String) -> void:
	_canvas_id = canvas_id
	_sync_from_state()


func is_favorited() -> bool:
	return _is_fav


func restyle(tokens: Dictionary, use_pill: bool = _use_pill) -> void:
	_tokens = tokens
	_use_pill = use_pill
	flat = not use_pill
	if use_pill:
		UITheme.apply_pill_button(self, tokens, false, 22)
	else:
		var empty := StyleBoxEmpty.new()
		var press_sb := StyleBoxFlat.new()
		press_sb.set_corner_radius_all(22)
		var txt: Color = tokens.get("text", Color("#241F1A"))
		press_sb.bg_color = Color(txt.r, txt.g, txt.b, 0.10)
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", press_sb)
		add_theme_stylebox_override("disabled", empty)
		add_theme_stylebox_override("focus", empty)
	queue_redraw()


func _sync_from_state() -> void:
	var next := GameState.is_favorite(_canvas_id)
	if next != _is_fav or tooltip_text.is_empty():
		_is_fav = next
		tooltip_text = "Remove from Favorites" if _is_fav else "Add to Favorites"
	queue_redraw()


func _on_pressed() -> void:
	if _canvas_id.is_empty():
		return
	var next := GameState.toggle_favorite(_canvas_id)
	_is_fav = next
	tooltip_text = "Remove from Favorites" if _is_fav else "Add to Favorites"
	IOSBridge.trigger_haptic("selection")
	pop_glyph(self)
	queue_redraw()
	favorite_changed.emit(next)


func _draw() -> void:
	var stroke_col: Color = _tokens.get("text", Color("#241F1A"))
	if disabled:
		stroke_col = _tokens.get("text_muted", Color("#6E655B"))
	draw_heart(self, size * 0.5, _icon_half, _is_fav, stroke_col, heart_fill_color(_tokens))


static func heart_fill_color(tokens: Dictionary) -> Color:
	return Color("#E57A65") if UITheme.is_night_tokens(tokens) else Color("#C8553D")


## Small pop when toggling a heart; skipped when Gentle Motion is on or headless.
static func pop_glyph(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	UITheme.pulse_scale(ctrl, 1.24, 0.22)


## Builds a reusable Control that renders only the heart glyph (for menu rows).
static func make_glyph(side: float = 20.0) -> Control:
	var g := _HeartGlyph.new()
	g.name = "HeartGlyph"
	g.custom_minimum_size = Vector2(side, side)
	g.size = Vector2(side, side)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.draw_cb = draw_heart
	return g


static func update_glyph(glyph: Control, filled: bool, tokens: Dictionary) -> void:
	if glyph is _HeartGlyph:
		var g := glyph as _HeartGlyph
		g.filled = filled
		g.stroke_color = tokens.get("text", Color("#241F1A"))
		g.fill_color = heart_fill_color(tokens)
		g.queue_redraw()


static func draw_heart(canvas: CanvasItem, center: Vector2, half_size: float, filled: bool, stroke_color: Color, fill_color: Color) -> void:
	var pts := _heart_points(center, half_size)
	var closed := pts.duplicate()
	closed.append(pts[0])
	var stroke_w := maxf(1.6, half_size * 0.21)
	if filled:
		canvas.draw_colored_polygon(pts, fill_color)
		canvas.draw_polyline(closed, fill_color, stroke_w, true)
	else:
		canvas.draw_polyline(closed, stroke_color, stroke_w, true)


static func _heart_points(center: Vector2, half_size: float) -> PackedVector2Array:
	var s := half_size / 9.2
	var map := func(x: float, y: float) -> Vector2:
		return center + Vector2(x - 12.0, y - 12.2) * s
	var out := PackedVector2Array()
	_append_cubic(out, map.call(12.0, 6.2), map.call(10.5, 3.0), map.call(3.2, 3.0), map.call(3.2, 9.4), 10)
	_append_cubic(out, map.call(3.2, 9.4), map.call(3.2, 13.8), map.call(8.0, 16.9), map.call(12.0, 20.6), 10)
	_append_cubic(out, map.call(12.0, 20.6), map.call(16.0, 16.9), map.call(20.8, 13.8), map.call(20.8, 9.4), 10)
	_append_cubic(out, map.call(20.8, 9.4), map.call(20.8, 3.0), map.call(13.5, 3.0), map.call(12.0, 6.2), 10)
	return out


static func _append_cubic(out: PackedVector2Array, p0: Vector2, c1: Vector2, c2: Vector2, p3: Vector2, steps: int) -> void:
	for i in range(steps):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		var p := u * u * u * p0 + 3.0 * u * u * t * c1 + 3.0 * u * t * t * c2 + t * t * t * p3
		out.append(p)


class _HeartGlyph extends Control:
	var filled := false
	var stroke_color := Color("#241F1A")
	var fill_color := Color("#C8553D")
	var draw_cb: Callable

	func _draw() -> void:
		if draw_cb.is_valid():
			draw_cb.call(self, size * 0.5, minf(size.x, size.y) * 0.44, filled, stroke_color, fill_color)
