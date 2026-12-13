extends Control

const PACK_META := {
	"starter_conservatory": {"title": "The Glass Conservatory", "subtitle": "Living Atlas · Biome I"},
	"paid_brass_observatory": {"title": "The Brass Observatory", "subtitle": "Living Atlas · Biome II"},
	"paid_lantern_archipelago": {"title": "The Lantern Archipelago", "subtitle": "Living Atlas · Biome III"},
}

@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _title_label: Label = $Margin/VBox/Header/TitleVBox/TitleLabel
@onready var _subtitle_label: Label = $Margin/VBox/Header/TitleVBox/SubtitleLabel
@onready var _status_chip: Label = $Margin/VBox/Header/StatusChip
@onready var _conservatory_btn: Button = $Margin/VBox/PackSwitcher/ConservatoryButton
@onready var _observatory_btn: Button = $Margin/VBox/PackSwitcher/ObservatoryButton
@onready var _archipelago_btn: Button = $Margin/VBox/PackSwitcher/ArchipelagoButton
@onready var _cards_grid: GridContainer = $Margin/VBox/CardsScroll/CardsGrid

@onready var _nav_pill: PanelContainer = $NavPill
@onready var _atlas_btn: Button = $NavPill/PillMargin/PillHBox/AtlasButton
@onready var _daily_btn: Button = $NavPill/PillMargin/PillHBox/DailyButton
@onready var _party_btn: Button = $NavPill/PillMargin/PillHBox/PartyButton
@onready var _packs_btn: Button = $NavPill/PillMargin/PillHBox/PacksButton
@onready var _profile_btn: Button = $NavPill/PillMargin/PillHBox/ProfileButton

@onready var _drawer_scrim: ColorRect = $DrawerScrim
@onready var _profile_drawer: PanelContainer = $ProfileDrawer
@onready var _drawer_title: Label = $ProfileDrawer/DrawerMargin/DrawerVBox/DrawerHeader/DrawerTitle
@onready var _close_drawer_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/DrawerHeader/CloseDrawerButton
@onready var _display_name_edit: LineEdit = $ProfileDrawer/DrawerMargin/DrawerVBox/DisplayNameRow/DisplayNameEdit
@onready var _stamps_label: Label = $ProfileDrawer/DrawerMargin/DrawerVBox/StampsLabel
@onready var _apple_signin_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/AppleSignInButton
@onready var _night_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/NightCheck
@onready var _reduced_motion_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ReducedMotionCheck
@onready var _colorblind_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ColorblindCheck
@onready var _handedness_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/HandednessButton
@onready var _unlock_early_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/UnlockEarlyCheck
@onready var _ambient_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/AmbientCheck
@onready var _haptics_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/HapticsCheck

var _paper_grain_tex: ImageTexture
var _reveal_shader: Shader
var _syncing_drawer: bool = false
var _active_pack_id: String = "starter_conservatory"


func _ready() -> void:
	if not GameState.ftue_seen and not GameState.ftue_completed:
		GameState.ftue_seen = true
		GameState.active_daily_mode = false
		GameState.selected_canvas_dir = "res://assets/mock_canvases/ftue_sunlit_fern"
		get_tree().call_deferred("change_scene_to_file", "res://scenes/canvas/canvas_view.tscn")
		return

	_paper_grain_tex = GameState.get_paper_grain_texture()
	_reveal_shader = load("res://shaders/atlas_reveal.gdshader") as Shader

	GameState.theme_changed.connect(_on_theme_changed)
	GameState.settings_changed.connect(_on_settings_changed)
	resized.connect(_on_viewport_resized)

	_atlas_btn.pressed.connect(_on_atlas_pressed)
	_daily_btn.pressed.connect(_on_daily_pressed)
	_party_btn.pressed.connect(_on_party_pressed)
	_packs_btn.pressed.connect(_on_packs_pressed)
	_profile_btn.pressed.connect(_on_profile_pressed)
	_close_drawer_btn.pressed.connect(func(): _set_profile_drawer_open(false))
	_drawer_scrim.gui_input.connect(_on_drawer_scrim_gui_input)

	_conservatory_btn.pressed.connect(func(): _select_pack("starter_conservatory"))
	_observatory_btn.pressed.connect(func(): _select_pack("paid_brass_observatory"))
	_archipelago_btn.pressed.connect(func(): _select_pack("paid_lantern_archipelago"))

	_night_check.toggled.connect(_on_night_toggled)
	_reduced_motion_check.toggled.connect(_on_reduced_motion_toggled)
	_colorblind_check.toggled.connect(_on_colorblind_toggled)
	_handedness_btn.pressed.connect(_on_handedness_pressed)
	_unlock_early_check.toggled.connect(_on_unlock_early_toggled)
	_ambient_check.toggled.connect(_on_ambient_toggled)
	_haptics_check.toggled.connect(_on_haptics_toggled)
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

	var pack_info: Dictionary = PACK_META.get(_active_pack_id, PACK_META["starter_conservatory"])
	_title_label.text = str(pack_info.get("title", "The Glass Conservatory"))
	_subtitle_label.text = str(pack_info.get("subtitle", "Living Atlas"))

	var is_owned := GameState.has_pack(_active_pack_id)
	if not is_owned:
		var empty_card := _build_pack_empty_card(tokens, false)
		_cards_grid.add_child(empty_card)
		return

	var canvases := AssetCache.list_atlas_canvases(_active_pack_id)
	if canvases.is_empty():
		var empty_card := _build_pack_empty_card(tokens, true)
		_cards_grid.add_child(empty_card)
		return

	for item in canvases:
		var cid := str(item["id"])
		var thumb_path := str(item.get("thumb_path", str(item["dir"]) + "/thumb.webp"))
		var user_thumb_path := "user://thumbs/%s.png" % cid
		var tex: Texture2D = null
		if FileAccess.file_exists(user_thumb_path):
			tex = _load_texture(user_thumb_path)
		if tex == null:
			tex = _load_texture(thumb_path)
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
	var insets := UITheme.get_safe_insets(self)
	UITheme.apply_safe_margin(_margin, insets, 36, 28, 36, 92)
	var bottom_pad := float(insets.get("bottom", 0.0))
	_nav_pill.offset_top = -72.0 - bottom_pad
	_nav_pill.offset_bottom = -18.0 - bottom_pad
	var w := size.x
	if w < 720.0:
		_cards_grid.columns = 1
	elif w < 1080.0:
		_cards_grid.columns = 2
	else:
		_cards_grid.columns = 3


func _load_texture(res_path: String) -> Texture2D:
	if res_path.begins_with("res://") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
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
	GameState.active_daily_mode = false
	GameState.selected_canvas_dir = canvas_dir
	get_tree().change_scene_to_file("res://scenes/canvas/canvas_view.tscn")


func _select_pack(pack_id: String) -> void:
	_active_pack_id = pack_id
	_build_cards()
	_apply_theme()


func _build_pack_empty_card(tokens: Dictionary, is_owned: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(320, 220)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	card.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(vbox)

	var title := Label.new()
	title.text = "Pack Owned" if is_owned else "Biome Locked"
	UITheme.apply_serif_title(title, 22)
	title.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", tokens["text_muted"])
	if is_owned:
		body.text = "New canvases arriving soon — check back after your next update."
		vbox.add_child(body)
	else:
		body.text = "Unlock this biome in Packs to expand your Living Atlas and pigment trays."
		vbox.add_child(body)
		var btn := Button.new()
		btn.text = "Unlock in Packs"
		btn.custom_minimum_size = Vector2(180, 42)
		btn.pressed.connect(_on_packs_pressed)
		UITheme.apply_pill_button(btn, tokens, true, 20)
		vbox.add_child(btn)

	return card


func _on_atlas_pressed() -> void:
	_set_profile_drawer_open(false)
	_status_chip.text = ""


func _on_daily_pressed() -> void:
	_set_profile_drawer_open(false)
	GameState.active_daily_mode = false
	get_tree().change_scene_to_file("res://scenes/daily_battle/daily_battle.tscn")


func _on_party_pressed() -> void:
	_set_profile_drawer_open(false)
	get_tree().change_scene_to_file("res://scenes/party/party_view.tscn")


func _on_packs_pressed() -> void:
	_set_profile_drawer_open(false)
	get_tree().change_scene_to_file("res://scenes/store/store_view.tscn")


func _on_profile_pressed() -> void:
	_set_profile_drawer_open(not _profile_drawer.visible)


func _set_profile_drawer_open(open: bool) -> void:
	_profile_drawer.visible = open
	_drawer_scrim.visible = open
	if open:
		_sync_profile_drawer()


func _on_drawer_scrim_gui_input(event: InputEvent) -> void:
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		clicked = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		clicked = st.pressed
	if clicked:
		_set_profile_drawer_open(false)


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


func _on_haptics_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.haptics_enabled = pressed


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
	_apple_signin_btn.visible = GameState.apple_signin_enabled
	_apple_signin_btn.disabled = not GameState.apple_signin_enabled
	_apple_signin_btn.text = "Sign in with Apple"
	_night_check.button_pressed = GameState.night_mode
	_reduced_motion_check.button_pressed = GameState.reduced_motion
	_colorblind_check.button_pressed = GameState.colorblind_symbols
	_handedness_btn.text = "Palette Side: Right" if GameState.palette_on_right else "Palette Side: Left"
	_unlock_early_check.button_pressed = GameState.unlock_early
	_ambient_check.button_pressed = GameState.ambient_enabled
	_haptics_check.button_pressed = GameState.haptics_enabled
	_syncing_drawer = false


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	_bg_rect.color = tokens["bg"]
	UITheme.apply_serif_title(_title_label, 32)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_subtitle_label.add_theme_color_override("font_color", tokens["text_muted"])
	_status_chip.add_theme_color_override("font_color", tokens["accent"])
	UITheme.apply_serif_title(_drawer_title, 22)
	_drawer_title.add_theme_color_override("font_color", tokens["text"])
	_stamps_label.add_theme_color_override("font_color", tokens["accent"])

	_nav_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	_profile_drawer.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))

	UITheme.apply_pill_button(_atlas_btn, tokens, true, 20)
	UITheme.set_button_icon(_atlas_btn, "atlas", tokens, true, false)
	UITheme.apply_pill_button(_daily_btn, tokens, false, 20)
	UITheme.set_button_icon(_daily_btn, "daily", tokens, false, false)
	UITheme.apply_pill_button(_party_btn, tokens, false, 20)
	UITheme.set_button_icon(_party_btn, "party", tokens, false, false)
	UITheme.apply_pill_button(_packs_btn, tokens, false, 20)
	UITheme.set_button_icon(_packs_btn, "packs", tokens, false, false)
	UITheme.apply_pill_button(_profile_btn, tokens, false, 20)
	UITheme.set_button_icon(_profile_btn, "profile", tokens, false, false)
	UITheme.apply_pill_button(_conservatory_btn, tokens, _active_pack_id == "starter_conservatory", 18)
	UITheme.apply_pill_button(_observatory_btn, tokens, _active_pack_id == "paid_brass_observatory", 18)
	UITheme.apply_pill_button(_archipelago_btn, tokens, _active_pack_id == "paid_lantern_archipelago", 18)
	UITheme.apply_pill_button(_close_drawer_btn, tokens, false, 16)
	UITheme.set_button_icon(_close_drawer_btn, "close", tokens, false, true)
	UITheme.apply_pill_button(_handedness_btn, tokens, false, 16)
	UITheme.apply_pill_button(_apple_signin_btn, tokens, false, 16)

	for chk in [_night_check, _reduced_motion_check, _colorblind_check, _unlock_early_check, _ambient_check, _haptics_check]:
		chk.add_theme_color_override("font_color", tokens["text"])
		chk.add_theme_color_override("font_hover_color", tokens["text"])
		chk.add_theme_color_override("font_pressed_color", tokens["text"])
