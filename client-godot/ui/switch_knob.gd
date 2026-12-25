class_name SwitchKnob extends Control
## A drawn on/off switch: crisp at any size, and the knob slides.

const W := 50.0
const H := 30.0
const SLIDE_SEC := 0.17

var _on := false
var _t := 0.0
var _tokens: Dictionary = {}
var _tween: Tween = null
var _track_sb: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)


## Puts a switch at the right end of a row button. `inset` is its distance from the edge.
static func on_row(row: BaseButton, inset: float = 12.0) -> SwitchKnob:
	var s := SwitchKnob.new()
	s.name = "Switch"
	row.add_child(s)
	s.anchor_left = 1.0
	s.anchor_right = 1.0
	s.anchor_top = 0.5
	s.anchor_bottom = 0.5
	s.offset_left = -W - inset
	s.offset_right = -inset
	s.offset_top = -H * 0.5
	s.offset_bottom = H * 0.5
	return s


## Replaces the picture on a CheckButton and follows its state.
static func on_check(check: CheckButton) -> SwitchKnob:
	var had := check.get_node_or_null("Switch") as SwitchKnob
	if had != null:
		return had
	var blank := ImageTexture.create_from_image(Image.create_empty(int(W), int(H), false, Image.FORMAT_RGBA8))
	for n in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "checked_mirrored", "unchecked_mirrored", "checked_disabled_mirrored", "unchecked_disabled_mirrored"]:
		check.add_theme_icon_override(n, blank)
	var s := on_row(check, 0.0)
	s.set_on(check.button_pressed, false)
	# Also catches changes made without a signal.
	check.draw.connect(func() -> void: s.set_on(check.button_pressed, check.is_visible_in_tree()))
	return s


func set_tokens(tokens: Dictionary) -> void:
	_tokens = tokens
	queue_redraw()


func set_on(on: bool, animate: bool = true) -> void:
	if on == _on and (_tween == null or not _tween.is_valid()):
		_t = 1.0 if on else 0.0
		return
	if on == _on:
		return
	_on = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var goal := 1.0 if on else 0.0
	if not animate or not is_inside_tree() or DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		_t = goal
		queue_redraw()
		return
	FramePacer.hold(SLIDE_SEC + 0.1)
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void:
		_t = v
		queue_redraw()
	, _t, goal, SLIDE_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var tokens := _tokens if not _tokens.is_empty() else GameState.get_tokens()
	var night := UITheme.is_night_tokens(tokens)
	var off := Color("#4A423B") if night else Color("#CFC5B7")
	var on: Color = tokens["accent"]
	_track_sb.bg_color = off.lerp(on, _t)
	_track_sb.set_corner_radius_all(int(H * 0.5))
	draw_style_box(_track_sb, Rect2(0, 0, W, H))
	var r := H * 0.5 - 3.0
	var c := Vector2(lerpf(H * 0.5, W - H * 0.5, _t), H * 0.5)
	draw_circle(c + Vector2(0, 1.2), r + 0.6, Color(0, 0, 0, 0.16), true, -1.0, true)
	draw_circle(c, r, Color("#FBF8F3"), true, -1.0, true)
