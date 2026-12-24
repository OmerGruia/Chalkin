class_name EmptyNote extends PanelContainer
## An empty page: one small watercolour, one line, one or two buttons.

const PICTURE := 132.0


## buttons: [{text, primary, call}]
static func make(node_name: String, picture: Texture2D, line: String, buttons: Array, tokens: Dictionary, is_phone: bool) -> EmptyNote:
	var e := EmptyNote.new()
	e.name = node_name
	e.mouse_filter = Control.MOUSE_FILTER_PASS
	e.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))
	if is_phone:
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		# On iPad: a calm reading width in the middle of the page.
		e.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		e.custom_minimum_size = Vector2(520, 0)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24 if is_phone else 34)
	e.add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 16)
	pad.add_child(col)
	if picture != null:
		var art := RoundedArt.new(RoundedArt.all(PICTURE * 0.5), 0.08)
		art.texture = picture
		art.custom_minimum_size = Vector2(PICTURE, PICTURE)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(art)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = line
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(l, 18 if is_phone else 22)
	l.add_theme_color_override("font_color", tokens["text"])
	col.add_child(l)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	for d: Dictionary in buttons:
		var b := Button.new()
		b.text = str(d["text"])
		b.custom_minimum_size = Vector2(150 if buttons.size() < 2 or not is_phone else 0, 46)
		if is_phone and buttons.size() > 1:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(b, tokens, bool(d.get("primary", false)), 22)
		UITheme.attach_button_feedback(b, false, true)
		b.pressed.connect(d["call"] as Callable)
		row.add_child(b)
	return e
