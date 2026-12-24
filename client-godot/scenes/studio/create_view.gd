class_name CreateView extends VBoxContainer
## The Create page: what it does, two ways to add a photo, and the photos made so far.


## badge: the short price line. add_cards: fills the grid it is given.
static func make(tokens: Dictionary, is_phone: bool, badge: String, photo_count: int, columns: int, add_cards: Callable) -> CreateView:
	var v := CreateView.new()
	v.name = "CreateStudioContainer"
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 18 if is_phone else 24)
	v._add_hero(tokens, is_phone, badge)
	if photo_count > 0:
		var header := Label.new()
		header.text = "Your Photo Paintings"
		UITheme.apply_serif_title(header, 20 if is_phone else 22)
		header.add_theme_color_override("font_color", tokens["text"])
		v.add_child(header)
		var grid := GridContainer.new()
		grid.name = "CustomPhotosGrid"
		grid.columns = columns
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 12 if is_phone else 18)
		grid.add_theme_constant_override("v_separation", 12 if is_phone else 18)
		v.add_child(grid)
		add_cards.call(grid)
	return v


## A small tag that reads well by day and by night.
static func badge_pill(text: String, tokens: Dictionary, label_name: String = "") -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#4A3B22") if GameState.night_mode else Color("#F1E1BF")
	sb.set_corner_radius_all(13)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	if not label_name.is_empty():
		l.name = label_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#F3D898") if GameState.night_mode else Color("#6B4A12"))
	pill.add_child(l)
	return pill


func _add_hero(tokens: Dictionary, is_phone: bool, badge: String) -> void:
	var card := PanelContainer.new()
	card.name = "CreatePhotoHeroCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))
	add_child(card)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 18 if is_phone else 30)
	card.add_child(pad)
	var row: BoxContainer = VBoxContainer.new() if is_phone else HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14 if is_phone else 34)
	pad.add_child(row)
	var demo := CreateDemo.new(tokens, 290.0 if is_phone else 400.0, GameState.reduced_motion)
	demo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demo.size_flags_stretch_ratio = 0.8
	row.add_child(demo)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10 if is_phone else 16)
	row.add_child(col)
	col.add_child(badge_pill(badge, tokens))
	var title := Label.new()
	title.text = "Turn Your Photos into Paintings"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title, 21 if is_phone else 30)
	title.add_theme_color_override("font_color", tokens["text"])
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Your photo never leaves this device."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14 if is_phone else 16)
	sub.add_theme_color_override("font_color", tokens["text_muted"])
	col.add_child(sub)
	for d: Array in [["ChooseFromPhotosButton", "Choose from Photos", "library", true], ["TakePhotoButton", "Take a Photo", "camera", false]]:
		var b := Button.new()
		b.name = d[0]
		b.text = d[1]
		b.custom_minimum_size = Vector2(0 if is_phone else 260, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(b, tokens, bool(d[3]), 24)
		UITheme.attach_button_feedback(b)
		b.pressed.connect(func() -> void:
			AudioManager.play_button_tap()
			IOSBridge.request_photo_pick(str(d[2]))
		)
		col.add_child(b)
