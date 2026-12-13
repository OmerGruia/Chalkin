extends Control

@onready var _bg_rect: ColorRect = $Background
@onready var _title_label: Label = $Margin/VBox/Header/TitleVBox/TitleLabel
@onready var _subtitle_label: Label = $Margin/VBox/Header/TitleVBox/SubtitleLabel
@onready var _status_chip: Label = $Margin/VBox/Header/StatusChip
@onready var _cards_grid: GridContainer = $Margin/VBox/CardsScroll/CardsGrid

@onready var _nav_pill: PanelContainer = $NavPill
@onready var _atlas_btn: Button = $NavPill/PillMargin/PillHBox/AtlasButton
@onready var _daily_btn: Button = $NavPill/PillMargin/PillHBox/DailyButton
@onready var _party_btn: Button = $NavPill/PillMargin/PillHBox/PartyButton
@onready var _packs_btn: Button = $NavPill/PillMargin/PillHBox/PacksButton
@onready var _profile_btn: Button = $NavPill/PillMargin/PillHBox/ProfileButton

@onready var _profile_drawer: PanelContainer = $ProfileDrawer
@onready var _drawer_title: Label = $ProfileDrawer/DrawerMargin/DrawerVBox/DrawerTitle
@onready var _display_name_edit: LineEdit = $ProfileDrawer/DrawerMargin/DrawerVBox/DisplayNameRow/DisplayNameEdit
@onready var _stamps_label: Label = $ProfileDrawer/DrawerMargin/DrawerVBox/StampsLabel
@onready var _apple_signin_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/AppleSignInButton
@onready var _night_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/NightCheck
@onready var _reduced_motion_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ReducedMotionCheck
@onready var _colorblind_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ColorblindCheck
@onready var _handedness_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/HandednessButton
@onready var _unlock_early_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/UnlockEarlyCheck
@onready var _ambient_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/AmbientCheck

var _paper_grain_tex: ImageTexture
var _reveal_shader: Shader
var _syncing_drawer: bool = false


func _ready() -> void:
	if not GameState.ftue_completed:
		GameState.selected_canvas_dir = "res://assets/mock_canvases/ftue_sunlit_fern"
		get_tree().call_deferred("change_scene_to_file", "res://scenes/canvas/canvas_view.tscn")
		return

	_paper_grain_tex = _generate_paper_grain_texture(128)
	_reveal_shader = load("res://shaders/atlas_reveal.gdshader") as Shader

	GameState.theme_changed.connect(_on_theme_changed)
	GameState.settings_changed.connect(_on_settings_changed)
	resized.connect(_on_viewport_resized)

	_atlas_btn.pressed.connect(_on_atlas_pressed)
	_daily_btn.pressed.connect(_on_daily_pressed)
	_party_btn.pressed.connect(_on_party_pressed)
	_packs_btn.pressed.connect(_on_packs_pressed)
	_profile_btn.pressed.connect(_on_profile_pressed)

	_night_check.toggled.connect(_on_night_toggled)
	_reduced_motion_check.toggled.connect(_on_reduced_motion_toggled)
	_colorblind_check.toggled.connect(_on_colorblind_toggled)
	_handedness_btn.pressed.connect(_on_handedness_pressed)
	_unlock_early_check.toggled.connect(_on_unlock_early_toggled)
	_ambient_check.toggled.connect(_on_ambient_toggled)
	_display_name_edit.text_submitted.connect(_on_display_name_submitted)
	_display_name_edit.focus_exited.connect(_on_display_name_focus_exited)
	_apple_signin_btn.pressed.connect(_on_apple_signin_pressed)

	_on_viewport_resized()
	_sync_profile_drawer()
	_build_cards()
	_apply_theme()
	GameState.newly_completed_canvas_id = ""


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)


func _build_cards() -> void:
	for child in _cards_grid.get_children():
		child.queue_free()

	var tokens := GameState.get_tokens()
	var tier2_unlocked := GameState.is_tier2_recommended_unlocked()
	var newly_id := GameState.newly_completed_canvas_id

	var canvases := AssetCache.list_atlas_canvases("starter_conservatory")
	for item in canvases:
		var cid := str(item["id"])
		var thumb_path := str(item.get("thumb_path", str(item["dir"]) + "/thumb.webp"))
		var tex := _load_texture(thumb_path)
		var progress := GameState.get_canvas_completion(cid)
		var animate_from_zero := (cid == newly_id and progress > 0.0)

		var card := AtlasCard.new()
		_cards_grid.add_child(card)
		card.setup(
			item,
			tex,
			_paper_grain_tex,
			_reveal_shader,
			progress,
			tier2_unlocked,
			animate_from_zero,
			tokens,
			GameState.reduced_motion
		)
		card.open_requested.connect(_open_canvas)
		card.unlock_early_toggled.connect(_on_card_unlock_early)


func _on_viewport_resized() -> void:
	var w := size.x
	if w < 720.0:
		_cards_grid.columns = 1
	elif w < 1080.0:
		_cards_grid.columns = 2
	else:
		_cards_grid.columns = 3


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


func _generate_paper_grain_texture(tex_size: int) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 4219
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.09
	noise.fractal_octaves = 3

	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	for y in range(tex_size):
		for x in range(tex_size):
			var u := float(x) / float(tex_size)
			var v := float(y) / float(tex_size)
			var n1 := noise.get_noise_2d(cos(u * TAU) * 24.0 + 48.0, sin(v * TAU) * 24.0 + 48.0)
			var n2 := noise.get_noise_2d(sin(u * TAU) * 36.0 + 96.0, cos(v * TAU) * 36.0 + 96.0)
			var g := clampf(0.5 + 0.35 * n1 + 0.25 * n2, 0.0, 1.0)
			var c := clampf(0.5 + 0.4 * n2, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, c, g, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _open_canvas(canvas_dir: String) -> void:
	GameState.selected_canvas_dir = canvas_dir
	get_tree().change_scene_to_file("res://scenes/canvas/canvas_view.tscn")


func _on_atlas_pressed() -> void:
	_profile_drawer.visible = false
	_status_chip.text = ""


func _on_daily_pressed() -> void:
	_profile_drawer.visible = false
	GameState.active_daily_mode = false
	get_tree().change_scene_to_file("res://scenes/daily_battle/daily_battle.tscn")


func _on_party_pressed() -> void:
	_profile_drawer.visible = false
	get_tree().change_scene_to_file("res://scenes/party/party_view.tscn")


func _on_packs_pressed() -> void:
	_profile_drawer.visible = false
	get_tree().change_scene_to_file("res://scenes/store/store_view.tscn")


func _on_profile_pressed() -> void:
	_profile_drawer.visible = not _profile_drawer.visible
	if _profile_drawer.visible:
		_sync_profile_drawer()


func _on_night_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.night_mode = pressed


func _on_reduced_motion_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.reduced_motion = pressed


func _on_colorblind_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.colorblind_symbols = pressed


func _on_handedness_pressed() -> void:
	GameState.palette_on_right = not GameState.palette_on_right
	_sync_profile_drawer()


func _on_unlock_early_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.unlock_early = pressed


func _on_ambient_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.ambient_enabled = pressed


func _on_card_unlock_early() -> void:
	GameState.unlock_early = true


func _on_theme_changed(_is_night: bool) -> void:
	_apply_theme()
	_build_cards()


func _on_settings_changed() -> void:
	_sync_profile_drawer()
	_build_cards()


func _on_display_name_submitted(new_text: String) -> void:
	GameState.set_display_name(new_text)


func _on_display_name_focus_exited() -> void:
	GameState.set_display_name(_display_name_edit.text)


func _on_apple_signin_pressed() -> void:
	if not GameState.apple_signin_enabled:
		return
	_status_chip.text = "Apple Sign-In ready"


func _sync_profile_drawer() -> void:
	_syncing_drawer = true
	_display_name_edit.text = GameState.display_name
	_stamps_label.text = "Palette Stamps: %d" % GameState.palette_stamps
	_apple_signin_btn.disabled = not GameState.apple_signin_enabled
	_apple_signin_btn.text = "Sign in with Apple" if GameState.apple_signin_enabled else "Sign in with Apple (Requires Dev Account)"
	_night_check.button_pressed = GameState.night_mode
	_reduced_motion_check.button_pressed = GameState.reduced_motion
	_colorblind_check.button_pressed = GameState.colorblind_symbols
	_handedness_btn.text = "Palette Side: Right" if GameState.palette_on_right else "Palette Side: Left"
	_unlock_early_check.button_pressed = GameState.unlock_early
	_ambient_check.button_pressed = GameState.ambient_enabled
	_syncing_drawer = false


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	_bg_rect.color = tokens["bg"]
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_subtitle_label.add_theme_color_override("font_color", tokens["text_muted"])
	_status_chip.add_theme_color_override("font_color", tokens["accent"])
	_drawer_title.add_theme_color_override("font_color", tokens["text"])
	_stamps_label.add_theme_color_override("font_color", tokens["accent"])

	_nav_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	_profile_drawer.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))

	UITheme.apply_pill_button(_atlas_btn, tokens, true, 20)
	UITheme.apply_pill_button(_daily_btn, tokens, false, 20)
	UITheme.apply_pill_button(_party_btn, tokens, false, 20)
	UITheme.apply_pill_button(_packs_btn, tokens, false, 20)
	UITheme.apply_pill_button(_profile_btn, tokens, false, 20)
	UITheme.apply_pill_button(_handedness_btn, tokens, false, 16)
	UITheme.apply_pill_button(_apple_signin_btn, tokens, false, 16)

	for chk in [_night_check, _reduced_motion_check, _colorblind_check, _unlock_early_check, _ambient_check]:
		chk.add_theme_color_override("font_color", tokens["text"])
		chk.add_theme_color_override("font_hover_color", tokens["text"])
		chk.add_theme_color_override("font_pressed_color", tokens["text"])
