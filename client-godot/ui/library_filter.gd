class_name LibraryFilter extends Button
## One control for which paintings the Library lists: All, Unfinished, Framed or Favorites.
## The button names the current choice; tapping it opens a small list with counts.

signal chosen(mode: String)

const MODES := [["all", "All"], ["unfinished", "Unfinished"], ["framed", "Framed"], ["favorites", "Favorites"]]
const ROW_H := 48.0
const MENU_W := 208.0

var mode := "all"
var _counts := {}
var _menu: Control = null


func _init() -> void:
	name = "LibraryFilterButton"
	custom_minimum_size = Vector2(0, 44)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.attach_button_feedback(self)
	pressed.connect(open_menu)
	tree_exiting.connect(func() -> void: close_menu(false))


## counts: how many paintings each choice shows.
func sync(new_mode: String, counts: Dictionary) -> void:
	mode = new_mode
	_counts = counts
	for row: Array in MODES:
		if row[0] == mode:
			text = row[1]
	queue_redraw()


func restyle(tokens: Dictionary, font_size: int, compact: bool) -> void:
	UITheme.apply_pill_button(self, tokens, mode != "all", 22)
	add_theme_font_size_override("font_size", font_size)
	for sb_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := get_theme_stylebox(sb_name) as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = 12 if compact else 16
			sb.content_margin_right = 30 if compact else 34
	queue_redraw()


## The small arrow that says "this opens a list".
func _draw() -> void:
	var c := Vector2(size.x - 18.0, size.y * 0.5 + 1.0)
	var col := get_theme_color("font_color")
	draw_polyline(PackedVector2Array([c + Vector2(-4.5, -2.5), c + Vector2(0, 2.2), c + Vector2(4.5, -2.5)]), col, 1.8, true)


func is_open() -> bool:
	return _menu != null and is_instance_valid(_menu)


func open_menu() -> void:
	if is_open():
		close_menu()
		return
	var tokens := GameState.get_tokens()
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.name = "LibraryFilterLayer"
	add_child(layer)
	_menu = Control.new()
	_menu.name = "LibraryFilterMenu"
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			close_menu()
	)
	layer.add_child(_menu)
	var card := PanelContainer.new()
	var sb := UITheme.make_paper_card(tokens, 16)
	sb.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", sb)
	_menu.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	card.add_child(rows)
	for row: Array in MODES:
		rows.add_child(_make_row(row[0], row[1], tokens))
	var at := get_global_rect()
	var sz := Vector2(MENU_W, ROW_H * float(MODES.size()) + 2.0 * float(maxi(0, MODES.size() - 1)) + 12.0)
	card.size = sz
	card.position = Vector2(clampf(at.end.x - sz.x, 8.0, get_viewport_rect().size.x - sz.x - 8.0), at.end.y + 6.0)
	if DisplayServer.get_name() == "headless":
		return
	card.modulate.a = 0.0
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.12)
	if not GameState.reduced_motion:
		card.pivot_offset = Vector2(at.get_center().x - card.position.x, 0.0)
		card.scale = Vector2(0.92, 0.92)
		tw.tween_property(card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _make_row(id: String, label: String, tokens: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Filter_" + id
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = label
	b.add_theme_font_size_override("font_size", 15)
	var on := id == mode
	for st in ["normal", "hover", "pressed", "focus"]:
		var row := StyleBoxFlat.new()
		row.set_corner_radius_all(11)
		row.content_margin_left = 14
		row.content_margin_right = 14
		var tint: Color = tokens["accent"]
		row.bg_color = Color(tint, 0.14 if on else (0.10 if st == "pressed" else 0.0))
		b.add_theme_stylebox_override(st, row)
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, tokens["text"])
	b.add_theme_font_override("font", UITheme.get_sans_semibold_font() if on else UITheme.get_sans_font())
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.text = str(int(_counts.get(id, 0)))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.offset_right = -14
	count.add_theme_font_size_override("font_size", 14)
	count.add_theme_color_override("font_color", tokens["text_muted"])
	b.add_child(count)
	UITheme.attach_button_feedback(b, false, true)
	b.pressed.connect(func() -> void:
		IOSBridge.trigger_haptic("selection")
		close_menu()
		if id != mode:
			chosen.emit(id)
	)
	return b


func close_menu(animate: bool = true) -> void:
	if not is_open():
		return
	var layer := _menu.get_parent()
	var card := _menu.get_child(0) as Control
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu = null
	if not animate or DisplayServer.get_name() == "headless":
		layer.queue_free()
		return
	var tw := layer.create_tween()
	tw.tween_property(card, "modulate:a", 0.0, 0.10)
	tw.tween_callback(layer.queue_free)
