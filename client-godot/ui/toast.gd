class_name Toast extends PanelContainer
## A short message in a paper pill. Rises in, fits its text, and goes away by itself or
## when tapped. Shows near the bottom, or at the top when the finger was down there, so
## it never covers the button just pressed.

const MAX_WIDTH := 360.0

var label: Label
var _button: Button
var _row: HBoxContainer
var _tween: Tween = null
var _action := Callable()
var _at_top := false


func _init(node_name: String = "Toast") -> void:
	name = node_name
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 0.5
	anchor_right = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_transform_enabled = true
	offset_transform_visual_only = true
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	add_child(m)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 14)
	m.add_child(_row)
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	_row.add_child(label)
	_button = Button.new()
	_button.name = "ToastAction"
	_button.visible = false
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(72, 44)
	_button.pressed.connect(func() -> void:
		var cb := _action
		dismiss()
		if cb.is_valid():
			cb.call()
	)
	_row.add_child(_button)
	gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.is_pressed():
			dismiss()
	)


## `top` and `bottom` are the clear distances from the screen edges.
## When `area` is non-empty, centers horizontally within that rect instead of the full viewport.
func say(msg: String, tokens: Dictionary, vp: Vector2, top: float, bottom: float, prefer_top: bool = false, action_text: String = "", action: Callable = Callable(), area: Rect2 = Rect2()) -> void:
	var sb := UITheme.make_frosted_pill(tokens, 20)
	sb.bg_color.a = 1.0
	sb.border_color.a = 1.0
	sb.shadow_size = 12
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
	add_theme_stylebox_override("panel", sb)
	label.add_theme_color_override("font_color", tokens["text"])
	label.text = msg
	_action = action
	_button.visible = not action_text.is_empty()
	var extra := 36.0
	if _button.visible:
		_button.text = action_text
		UITheme.apply_pill_button(_button, tokens, false, 18)
		extra += maxf(72.0, _button.get_combined_minimum_size().x) + 14.0
	var has_area := area.has_area()
	var max_w := minf(MAX_WIDTH, (area.size.x - 24.0) if has_area else (vp.x - 32.0))
	var text_w := label.get_theme_font("font").get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 4.0
	var w := minf(max_w, text_w + extra)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text_w + extra > max_w else TextServer.AUTOWRAP_OFF
	if has_area:
		var x := clampf(area.get_center().x - w * 0.5, area.position.x + 12.0, maxf(area.position.x + 12.0, area.end.x - w - 12.0))
		anchor_left = 0.0
		anchor_right = 0.0
		offset_left = x
		offset_right = x + w
	else:
		anchor_left = 0.5
		anchor_right = 0.5
		offset_left = -w * 0.5
		offset_right = w * 0.5
	# A finger that just pressed something where the toast would sit sends it to the top.
	_at_top = prefer_top or TapGuard.last_press().y > vp.y - bottom - 90.0
	anchor_top = 0.0 if _at_top else 1.0
	anchor_bottom = anchor_top
	grow_vertical = Control.GROW_DIRECTION_END if _at_top else Control.GROW_DIRECTION_BEGIN
	if _at_top:
		offset_top = top
		offset_bottom = top + 40.0
	else:
		offset_bottom = -bottom
		offset_top = -bottom - 40.0
	var was_visible := visible and modulate.a > 0.5
	visible = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var still: bool = GameState.reduced_motion or DisplayServer.get_name() == "headless"
	_tween = create_tween()
	if was_visible or DisplayServer.get_name() == "headless":
		modulate.a = 1.0
		offset_transform_position = Vector2.ZERO
	else:
		modulate.a = 0.0
		offset_transform_position = Vector2.ZERO if still else Vector2(0.0, -12.0 if _at_top else 12.0)
		_tween.tween_property(self, "modulate:a", 1.0, 0.12 if still else 0.18)
		_tween.parallel().tween_property(self, "offset_transform_position", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Longer notices stay up longer (about 25 characters per second).
	_tween.tween_interval(5.0 if _button.visible else clampf(float(msg.length()) / 25.0, 1.8, 5.0))
	_tween.tween_callback(dismiss)


## Takes away a toast that offers an action, once the action no longer makes sense.
func dismiss_action() -> void:
	if visible and _action.is_valid():
		_action = Callable()
		dismiss()


func dismiss() -> void:
	_action = Callable()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if not visible:
		return
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		visible = false
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.12 if GameState.reduced_motion else 0.22).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func() -> void: visible = false)
