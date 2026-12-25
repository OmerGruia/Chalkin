class_name StudioTabs extends PanelContainer
## The tab bar. One coloured pill marks the open tab and slides to the next one.

signal tab_pressed(mode: String)

const SLIDE_SEC := 0.24
const PHONE_H := 58.0

## mode -> {btn, icon, label, short_label}
var buttons: Dictionary = {}

var _row: HBoxContainer = null
var _margin: MarginContainer = null
var _active := ""
var _tokens: Dictionary = {}
var _is_phone: bool = false
var _styled_once: bool = false
var _pill := Rect2()
var _from := Rect2()
var _t := 1.0
var _sliding := false
var _slide_elapsed := 0.0
var _pill_sb: StyleBoxFlat = StyleBoxFlat.new()
var _dots: Dictionary = {}

const _COLOR_KEYS := [
	"font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
	"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color",
]


func _init() -> void:
	name = "StudioTabBar"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_margin = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 5)
	add_child(_margin)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.sort_children.connect(_on_row_sorted)
	_margin.add_child(_row)
	set_process(false)


func add_tab(mode: String, label: String, short_label: String, icon: String) -> void:
	var btn := Button.new()
	btn.name = "%sTabButton" % label.replace(" ", "")
	btn.focus_mode = Control.FOCUS_NONE
	UITheme.attach_button_feedback(btn, false, true)
	btn.pressed.connect(func() -> void: tab_pressed.emit(mode))
	_row.add_child(btn)
	buttons[mode] = {"btn": btn, "icon": icon, "label": label, "short_label": short_label}
	_styled_once = false


## A small dot on a tab, for something waiting there.
func set_dot(mode: String, on: bool) -> void:
	if on == _dots.has(mode):
		return
	if on:
		_dots[mode] = true
	else:
		_dots.erase(mode)
	for m in buttons:
		(buttons[m]["btn"] as Button).queue_redraw()
	queue_redraw()


func has_dot(mode: String) -> bool:
	return _dots.has(mode)


func is_sliding() -> bool:
	return _sliding


func restyle(tokens: Dictionary, active: String, is_phone: bool) -> void:
	var needs_style := not _styled_once or is_phone != _is_phone or tokens != _tokens
	if not needs_style:
		select(active)
		return
	_styled_once = true
	_tokens = tokens.duplicate()
	_is_phone = is_phone
	add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 29 if is_phone else 28))
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = 4 if is_phone else 16
	flat.content_margin_right = flat.content_margin_left
	flat.content_margin_top = 4 if is_phone else 6
	flat.content_margin_bottom = 4 if is_phone else 6
	for mode in buttons:
		var entry: Dictionary = buttons[mode]
		var btn := entry["btn"] as Button
		btn.icon = UITheme.load_icon(str(entry["icon"]))
		btn.text = str(entry["short_label"]) if is_phone else str(entry["label"])
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if is_phone:
			btn.custom_minimum_size = Vector2(0, 48)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.size_flags_stretch_ratio = 1.0
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			btn.add_theme_constant_override("icon_max_width", 21)
			btn.add_theme_constant_override("h_separation", 1)
			btn.add_theme_font_size_override("font_size", 11)
		else:
			btn.custom_minimum_size = Vector2(126, 46)
			btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			btn.add_theme_constant_override("icon_max_width", 20)
			btn.add_theme_constant_override("h_separation", 7)
			btn.add_theme_font_size_override("font_size", 15)
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, flat)
		for key in _COLOR_KEYS:
			btn.add_theme_color_override(key, Color.WHITE)
	select(active)


func select(mode: String) -> void:
	if not buttons.has(mode):
		return
	var changed := mode != _active and not _active.is_empty()
	_active = mode
	if _sliding and not changed:
		_paint_labels()
		return
	if not changed or not is_visible_in_tree() or DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		_sliding = false
		set_process(false)
		_t = 1.0
		_pill = _target()
		_paint_labels()
		queue_redraw()
		return
	_from = _pill
	_t = 0.0
	_slide_elapsed = 0.0
	_sliding = true
	set_process(true)
	FramePacer.hold(SLIDE_SEC + 0.15)


func _process(delta: float) -> void:
	if not _sliding:
		set_process(false)
		return
	var dt := minf(delta, 0.025)
	_slide_elapsed += dt
	var t := clampf(_slide_elapsed / SLIDE_SEC, 0.0, 1.0)
	_slide(t)
	if t >= 1.0:
		_sliding = false
		set_process(false)


func _slide(t: float) -> void:
	_t = t
	var target := _target()
	# Ease-out with a small overshoot.
	var u := t - 1.0
	var e := 1.0 + 1.9 * u * u * u + 0.9 * u * u
	var x := lerpf(_from.position.x, target.position.x, e)
	_pill = Rect2(x, target.position.y, lerpf(_from.size.x, target.size.x, minf(1.0, e)), target.size.y)
	_paint_labels()
	queue_redraw()


func _target() -> Rect2:
	var btn := (buttons[_active] as Dictionary)["btn"] as Button if buttons.has(_active) else null
	if btn == null:
		return Rect2()
	return Rect2(_margin.position + _row.position + btn.position, btn.size)


func _on_row_sorted() -> void:
	if not _sliding:
		_pill = _target()
		_paint_labels()
	queue_redraw()


## Each label takes the light colour by how much of the pill is under it.
func _paint_labels() -> void:
	if _tokens.is_empty():
		return
	var idle: Color = (_tokens["text_muted"] as Color).lerp(_tokens["text"], 0.45)
	var lit := UITheme.on_accent(_tokens)
	for mode in buttons:
		var btn := (buttons[mode] as Dictionary)["btn"] as Button
		var x := _margin.position.x + _row.position.x + btn.position.x + btn.size.x * 0.5
		var near := 1.0 if mode == _active else 0.0
		if _pill.size.x > 1.0:
			near = clampf(1.0 - absf(x - _pill.get_center().x) / (_pill.size.x * 0.6), 0.0, 1.0)
			near = smoothstep(0.15, 0.85, near)
		var c := idle.lerp(lit, near)
		if not btn.self_modulate.is_equal_approx(c):
			btn.self_modulate = c


func _draw() -> void:
	if _tokens.is_empty() or _pill.size.x < 1.0:
		return
	_pill_sb.bg_color = _tokens["accent"]
	_pill_sb.set_corner_radius_all(int(_pill.size.y * 0.5))
	draw_style_box(_pill_sb, _pill)
	for mode in _dots:
		if mode == _active or not buttons.has(mode):
			continue
		var btn := (buttons[mode] as Dictionary)["btn"] as Button
		var stacked := btn.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP
		var c := _margin.position + _row.position + btn.position + (Vector2(btn.size.x * 0.5 + 14.0, 9.0) if stacked else Vector2(btn.size.x - 14.0, 12.0))
		draw_circle(c, 5.5, _tokens["surface"], true, -1.0, true)
		draw_circle(c, 4.0, Color("#C8553D"), true, -1.0, true)
