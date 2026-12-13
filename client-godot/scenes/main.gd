extends Control

const MOCK_CANVASES := [
	{
		"dir": "res://assets/mock_canvases/ftue_sunlit_fern",
		"title": "Sunlit Fern Leaf",
		"subtitle": "16 Regions · FTUE Starter",
	},
	{
		"dir": "res://assets/mock_canvases/demo_conservatory_60",
		"title": "Conservatory Mosaic",
		"subtitle": "66 Regions · Tier 1",
	},
]

@onready var _bg_rect: ColorRect = $Background
@onready var _title_label: Label = $Margin/VBox/Header/TitleLabel
@onready var _subtitle_label: Label = $Margin/VBox/Header/SubtitleLabel
@onready var _night_btn: Button = $Margin/VBox/Header/NightButton
@onready var _cards_box: HBoxContainer = $Margin/VBox/Cards


func _ready() -> void:
	GameState.theme_changed.connect(_on_theme_changed)
	_night_btn.pressed.connect(_on_night_pressed)
	_build_cards()
	_apply_theme()


func _build_cards() -> void:
	for child in _cards_box.get_children():
		child.queue_free()

	for item in MOCK_CANVASES:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(360, 440)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 20)
		margin.add_theme_constant_override("margin_right", 20)
		margin.add_theme_constant_override("margin_top", 20)
		margin.add_theme_constant_override("margin_bottom", 20)
		card.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 14)
		margin.add_child(vbox)

		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb.custom_minimum_size = Vector2(260, 260)
		var tex := _load_texture(item["dir"] + "/thumb.webp")
		if tex != null:
			thumb.texture = tex
		vbox.add_child(thumb)

		var title := Label.new()
		title.text = item["title"]
		title.add_theme_font_size_override("font_size", 24)
		vbox.add_child(title)

		var sub := Label.new()
		sub.text = item["subtitle"]
		sub.add_theme_font_size_override("font_size", 15)
		vbox.add_child(sub)

		var btn := Button.new()
		btn.text = "Open Canvas"
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(_open_canvas.bind(item["dir"]))
		vbox.add_child(btn)

		_cards_box.add_child(card)


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)


func _load_texture(res_path: String) -> ImageTexture:
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var err := OK
	if res_path.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	else:
		err = img.load_png_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _open_canvas(canvas_dir: String) -> void:
	GameState.selected_canvas_dir = canvas_dir
	get_tree().change_scene_to_file("res://scenes/canvas/canvas_view.tscn")


func _on_night_pressed() -> void:
	GameState.night_mode = not GameState.night_mode


func _on_theme_changed(_is_night: bool) -> void:
	_apply_theme()


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	_bg_rect.color = tokens["bg"]
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_subtitle_label.add_theme_color_override("font_color", tokens["text_muted"])
	_night_btn.text = "Light Mode" if GameState.night_mode else "Night Mode"
