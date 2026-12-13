extends Control

const PACK_META := {
	"starter_conservatory": {
		"title": "I. The Glass Conservatory",
		"accent": Color("#5B8A78"),
	},
	"paid_brass_observatory": {
		"title": "II. The Brass Observatory",
		"accent": Color("#B88B44"),
	},
	"paid_lantern_archipelago": {
		"title": "III. The Lantern Archipelago",
		"accent": Color("#C97252"),
	},
}

@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _title_vbox: VBoxContainer = $Margin/VBox/Header/TitleVBox
@onready var _title_label: Label = $Margin/VBox/Header/TitleVBox/TitleLabel
@onready var _subtitle_label: Label = $Margin/VBox/Header/TitleVBox/SubtitleLabel
@onready var _status_chip: Label = $Margin/VBox/Header/StatusChip
@onready var _conservatory_btn: Button = $Margin/VBox/PackSwitcher/ConservatoryButton
@onready var _observatory_btn: Button = $Margin/VBox/PackSwitcher/ObservatoryButton
@onready var _archipelago_btn: Button = $Margin/VBox/PackSwitcher/ArchipelagoButton
@onready var _cards_grid: GridContainer = $Margin/VBox/CardsScroll/CardsMargin/CardsGrid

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
var _atmosphere_mat: ShaderMaterial
var _dust_motes: CPUParticles2D
var _crest_label: Label
var _threshold_overlay: Control
var _threshold_eyebrow: Label
var _threshold_wordmark: Label
var _threshold_whisper: Label
var _threshold_continue_btn: Button
var _threshold_browse_btn: Button
var _threshold_prompt_label: Label
var _threshold_breath_tween: Tween
var _entering_atlas: bool = false
var _syncing_drawer: bool = false
var _active_pack_id: String = "starter_conservatory"


func _ready() -> void:
	if not GameState.ftue_seen and not GameState.ftue_completed:
		GameState.ftue_seen = true
		GameState.active_daily_mode = false
		GameState.selected_canvas_dir = "res://assets/mock_canvases/ftue_sunlit_fern"
		_margin.visible = false
		_nav_pill.visible = false
		get_tree().call_deferred("change_scene_to_file", "res://scenes/canvas/canvas_view.tscn")
		return

	_paper_grain_tex = GameState.get_paper_grain_texture()
	_reveal_shader = load("res://shaders/atlas_reveal.gdshader") as Shader

	_setup_atmosphere()
	_setup_header_crest()
	_build_threshold_overlay()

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

	AudioManager.set_world_biome(_active_pack_id)

	_on_viewport_resized()
	_sync_profile_drawer()
	_build_cards()
	_apply_theme()
	_sync_threshold_visibility()
	GameState.newly_completed_canvas_id = ""


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)


func _get_time_of_day_palette(is_night: bool) -> Dictionary:
	if is_night:
		return {
			"sun_rgb": Vector3(0.42, 0.31, 0.20),
			"shadow_rgb": Vector3(0.08, 0.07, 0.06),
			"greeting": "Lanterns lit for evening",
			"caustic_strength": 0.16,
		}
	var dt := Time.get_datetime_dict_from_system()
	var hour := int(dt.get("hour", 12))
	if hour >= 5 and hour <= 11:
		return {
			"sun_rgb": Vector3(1.0, 0.96, 0.86),
			"shadow_rgb": Vector3(0.82, 0.78, 0.71),
			"greeting": "Morning light in the Conservatory",
			"caustic_strength": 0.22,
		}
	elif hour >= 12 and hour <= 16:
		return {
			"sun_rgb": Vector3(1.0, 0.97, 0.90),
			"shadow_rgb": Vector3(0.84, 0.79, 0.72),
			"greeting": "Afternoon warmth in the Studio",
			"caustic_strength": 0.20,
		}
	elif hour >= 17 and hour <= 19:
		return {
			"sun_rgb": Vector3(0.99, 0.86, 0.72),
			"shadow_rgb": Vector3(0.76, 0.67, 0.58),
			"greeting": "Golden hour over the Atlas",
			"caustic_strength": 0.26,
		}
	return {
		"sun_rgb": Vector3(0.94, 0.84, 0.70),
		"shadow_rgb": Vector3(0.74, 0.68, 0.61),
		"greeting": "Lanterns lit for evening",
		"caustic_strength": 0.18,
	}


func _setup_atmosphere() -> void:
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := load("res://shaders/studio_atmosphere.gdshader") as Shader
	if sh != null:
		_atmosphere_mat = ShaderMaterial.new()
		_atmosphere_mat.shader = sh
		_atmosphere_mat.set_shader_parameter("paper_grain_tex", _paper_grain_tex)
		_atmosphere_mat.set_shader_parameter("paper_scale", 3.5)
		_atmosphere_mat.set_shader_parameter("vignette_strength", 0.14)
		_bg_rect.material = _atmosphere_mat

	_dust_motes = CPUParticles2D.new()
	_dust_motes.name = "DustMotes"
	_dust_motes.amount = 28
	_dust_motes.lifetime = 9.0
	_dust_motes.preprocess = 4.0
	_dust_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust_motes.emission_rect_extents = Vector2(360, 260)
	_dust_motes.position = Vector2(360, 240)
	_dust_motes.gravity = Vector2(4, -6)
	_dust_motes.direction = Vector2(0.7, 0.4)
	_dust_motes.spread = 45.0
	_dust_motes.initial_velocity_min = 3.0
	_dust_motes.initial_velocity_max = 10.0
	_dust_motes.scale_amount_min = 0.25
	_dust_motes.scale_amount_max = 0.55
	_dust_motes.color = Color(1.0, 0.93, 0.76, 1.0)
	_dust_motes.texture = _make_soft_mote_texture()

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.42),
		Color(1.0, 1.0, 1.0, 0.36),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_dust_motes.color_ramp = ramp
	_dust_motes.emitting = not GameState.reduced_motion
	add_child(_dust_motes)
	move_child(_dust_motes, _bg_rect.get_index() + 1)


func _make_soft_mote_texture() -> ImageTexture:
	const SZ := 16
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	var center := Vector2(SZ * 0.5 - 0.5, SZ * 0.5 - 0.5)
	var radius := SZ * 0.5
	for y in range(SZ):
		for x in range(SZ):
			var d := Vector2(x, y).distance_to(center) / radius
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _setup_header_crest() -> void:
	_crest_label = Label.new()
	_crest_label.name = "ChalkinCrest"
	_crest_label.text = "Chalkin"
	UITheme.apply_serif_title(_crest_label, 15)
	_title_vbox.add_child(_crest_label)
	_title_vbox.move_child(_crest_label, 0)


func _build_threshold_overlay() -> void:
	_threshold_overlay = Control.new()
	_threshold_overlay.name = "ThresholdOverlay"
	_threshold_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_threshold_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_threshold_overlay.gui_input.connect(_on_threshold_gui_input)
	add_child(_threshold_overlay)
	# Place above Margin & NavPill, below DrawerScrim & ProfileDrawer
	move_child(_threshold_overlay, _nav_pill.get_index() + 1)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_threshold_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	_threshold_eyebrow = Label.new()
	_threshold_eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threshold_eyebrow.text = "T H E   L I V I N G   A T L A S"
	_threshold_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_threshold_eyebrow.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_threshold_eyebrow)

	_threshold_wordmark = Label.new()
	_threshold_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threshold_wordmark.text = "Chalkin"
	_threshold_wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(_threshold_wordmark, 68)
	vbox.add_child(_threshold_wordmark)

	_threshold_whisper = Label.new()
	_threshold_whisper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threshold_whisper.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(_threshold_whisper, 17)
	vbox.add_child(_threshold_whisper)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(spacer)

	var has_last := _has_valid_last_canvas()
	if has_last:
		var title := GameState.last_canvas_title
		if title.is_empty():
			title = "Your Piece"
		_threshold_continue_btn = Button.new()
		_threshold_continue_btn.text = "Continue · %s" % title
		_threshold_continue_btn.custom_minimum_size = Vector2(260, 48)
		_threshold_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_threshold_continue_btn.pressed.connect(_on_threshold_continue_pressed)
		vbox.add_child(_threshold_continue_btn)

		_threshold_browse_btn = Button.new()
		_threshold_browse_btn.text = "Browse the Atlas"
		_threshold_browse_btn.custom_minimum_size = Vector2(180, 36)
		_threshold_browse_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_threshold_browse_btn.flat = true
		_threshold_browse_btn.pressed.connect(_enter_atlas_from_threshold)
		vbox.add_child(_threshold_browse_btn)
	else:
		_threshold_prompt_label = Label.new()
		_threshold_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_threshold_prompt_label.text = "Tap anywhere to open the Atlas"
		_threshold_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_threshold_prompt_label.add_theme_font_size_override("font_size", 14)
		vbox.add_child(_threshold_prompt_label)


func _has_valid_last_canvas() -> bool:
	var dir_path := GameState.last_canvas_dir
	if dir_path.is_empty():
		return false
	return FileAccess.file_exists(dir_path + "/meta.json")


func _sync_threshold_visibility() -> void:
	var show_threshold := not GameState.atlas_entered_this_session
	_threshold_overlay.visible = show_threshold
	_margin.visible = not show_threshold
	_nav_pill.visible = not show_threshold
	_update_threshold_breath()


func _update_threshold_breath() -> void:
	if _threshold_breath_tween != null and _threshold_breath_tween.is_valid():
		_threshold_breath_tween.kill()
	if _threshold_prompt_label == null:
		return
	if GameState.reduced_motion or not _threshold_overlay.visible:
		_threshold_prompt_label.modulate.a = 0.85
		return
	_threshold_prompt_label.modulate.a = 0.55
	_threshold_breath_tween = create_tween()
	_threshold_breath_tween.set_loops()
	_threshold_breath_tween.tween_property(_threshold_prompt_label, "modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_threshold_breath_tween.tween_property(_threshold_prompt_label, "modulate:a", 0.55, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_threshold_gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		tapped = st.pressed
	if tapped:
		_threshold_overlay.accept_event()
		_enter_atlas_from_threshold()


func _on_threshold_continue_pressed() -> void:
	if _entering_atlas:
		return
	if not _has_valid_last_canvas():
		_enter_atlas_from_threshold()
		return
	_entering_atlas = true
	GameState.atlas_entered_this_session = true
	AudioManager.play_page_turn()
	UITheme.trigger_haptic(10, 0.3)
	IOSBridge.trigger_haptic("light")
	_open_canvas(GameState.last_canvas_dir)


func _enter_atlas_from_threshold() -> void:
	if _entering_atlas:
		return
	_entering_atlas = true
	GameState.atlas_entered_this_session = true
	AudioManager.play_page_turn()
	UITheme.trigger_haptic(10, 0.3)
	IOSBridge.trigger_haptic("light")

	if _threshold_breath_tween != null and _threshold_breath_tween.is_valid():
		_threshold_breath_tween.kill()

	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_threshold_overlay.visible = false
		_margin.visible = true
		_nav_pill.visible = true
		_entering_atlas = false
		return

	_margin.visible = true
	_nav_pill.visible = true
	_margin.modulate.a = 0.0
	_nav_pill.modulate.a = 0.0
	var margin_target_y := _margin.position.y
	var pill_target_y := _nav_pill.position.y
	_margin.position.y = margin_target_y + 18.0
	_nav_pill.position.y = pill_target_y + 18.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_threshold_overlay, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_threshold_overlay, "position:y", _threshold_overlay.position.y - 24.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_margin, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_margin, "position:y", margin_target_y, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_nav_pill, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_nav_pill, "position:y", pill_target_y, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

	if is_inside_tree():
		_threshold_overlay.visible = false
		_threshold_overlay.position = Vector2.ZERO
		_threshold_overlay.modulate.a = 1.0
	_entering_atlas = false


func _build_cards() -> void:
	for child in _cards_grid.get_children():
		child.queue_free()

	var tokens := GameState.get_tokens()
	var tier2_unlocked := GameState.is_tier2_recommended_unlocked()
	var newly_id := GameState.newly_completed_canvas_id

	var pack_info: Dictionary = PACK_META.get(_active_pack_id, PACK_META["starter_conservatory"])
	_title_label.text = str(pack_info.get("title", "I. The Glass Conservatory"))
	var tod := _get_time_of_day_palette(GameState.night_mode)
	_subtitle_label.text = str(tod["greeting"])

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

	for idx in range(canvases.size()):
		var item: Dictionary = canvases[idx]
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
			GameState.reduced_motion,
			idx
		)
		card.open_requested.connect(_open_canvas)
		card.unlock_early_toggled.connect(_on_card_unlock_early)


func _on_viewport_resized() -> void:
	var insets := UITheme.get_safe_insets(self)
	UITheme.apply_safe_margin(_margin, insets, 36, 28, 36, 92)
	var bottom_pad := float(insets.get("bottom", 0.0))
	_nav_pill.offset_top = -72.0 - bottom_pad
	_nav_pill.offset_bottom = -18.0 - bottom_pad
	if _dust_motes != null:
		_dust_motes.position = Vector2(size.x * 0.28, size.y * 0.24)
		_dust_motes.emission_rect_extents = Vector2(maxf(180.0, size.x * 0.28), maxf(140.0, size.y * 0.24))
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
	var meta_path := canvas_dir + "/meta.json"
	var title := ""
	if FileAccess.file_exists(meta_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			title = str(parsed.get("title", ""))
	GameState.set_last_canvas(canvas_dir, title)
	TransitionManager.transition_to_scene("res://scenes/canvas/canvas_view.tscn")


func _select_pack(pack_id: String) -> void:
	_active_pack_id = pack_id
	AudioManager.set_world_biome(pack_id)
	AudioManager.play_page_turn()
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
	TransitionManager.transition_to_scene("res://scenes/daily_battle/daily_battle.tscn")


func _on_party_pressed() -> void:
	_set_profile_drawer_open(false)
	TransitionManager.transition_to_scene("res://scenes/party/party_view.tscn")


func _on_packs_pressed() -> void:
	_set_profile_drawer_open(false)
	TransitionManager.transition_to_scene("res://scenes/store/store_view.tscn")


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
	_apply_atmosphere_uniforms()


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


func _apply_atmosphere_uniforms() -> void:
	var tokens := GameState.get_tokens()
	var bg: Color = tokens["bg"]
	var tod := _get_time_of_day_palette(GameState.night_mode)
	if _atmosphere_mat != null:
		_atmosphere_mat.set_shader_parameter("base_rgb", Vector3(bg.r, bg.g, bg.b))
		_atmosphere_mat.set_shader_parameter("sun_rgb", tod["sun_rgb"])
		_atmosphere_mat.set_shader_parameter("shadow_rgb", tod["shadow_rgb"])
		_atmosphere_mat.set_shader_parameter("caustic_strength", float(tod["caustic_strength"]))
		_atmosphere_mat.set_shader_parameter("reduced_motion", GameState.reduced_motion)
	if _dust_motes != null:
		_dust_motes.emitting = not GameState.reduced_motion
		_dust_motes.color = Color(0.95, 0.78, 0.48, 0.85) if GameState.night_mode else Color(1.0, 0.93, 0.76, 1.0)


func _apply_bookmark_tab_style(btn: Button, tokens: Dictionary, biome_accent: Color, active: bool) -> void:
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var surface_alt: Color = tokens.get("surface_alt", Color("#EFE8DA"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	var muted_col: Color = tokens.get("text_muted", Color("#6E655B"))

	for st_name in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 10
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_left = 2
		style.corner_radius_bottom_right = 2
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		if active:
			style.bg_color = surface.lerp(biome_accent, 0.14)
			style.border_color = biome_accent
			style.border_width_left = 1
			style.border_width_right = 1
			style.border_width_top = 1
			style.border_width_bottom = 3
			style.shadow_size = 4
			style.shadow_color = Color(0.20, 0.16, 0.12, 0.08)
			style.shadow_offset = Vector2(0, 2)
		else:
			var hover_boost := 0.06 if st_name == "hover" else 0.0
			style.bg_color = Color(surface_alt.r, surface_alt.g, surface_alt.b, 0.65 + hover_boost)
			style.border_color = biome_accent.lerp(border, 0.65)
			style.border_width_left = 1
			style.border_width_right = 1
			style.border_width_top = 1
			style.border_width_bottom = 1
		btn.add_theme_stylebox_override(st_name, style)

	var fg := text_col if active else muted_col
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", fg)


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	_bg_rect.color = tokens["bg"]
	_apply_atmosphere_uniforms()

	if _crest_label != null:
		_crest_label.add_theme_color_override("font_color", tokens["text_muted"])

	UITheme.apply_serif_title(_title_label, 32)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_subtitle_label.add_theme_color_override("font_color", tokens["text_muted"])
	var tod := _get_time_of_day_palette(GameState.night_mode)
	_subtitle_label.text = str(tod["greeting"])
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

	_apply_bookmark_tab_style(_conservatory_btn, tokens, PACK_META["starter_conservatory"]["accent"], _active_pack_id == "starter_conservatory")
	_apply_bookmark_tab_style(_observatory_btn, tokens, PACK_META["paid_brass_observatory"]["accent"], _active_pack_id == "paid_brass_observatory")
	_apply_bookmark_tab_style(_archipelago_btn, tokens, PACK_META["paid_lantern_archipelago"]["accent"], _active_pack_id == "paid_lantern_archipelago")

	UITheme.apply_pill_button(_close_drawer_btn, tokens, false, 16)
	UITheme.set_button_icon(_close_drawer_btn, "close", tokens, false, true)
	UITheme.apply_pill_button(_handedness_btn, tokens, false, 16)
	UITheme.apply_pill_button(_apple_signin_btn, tokens, false, 16)

	for chk in [_night_check, _reduced_motion_check, _colorblind_check, _unlock_early_check, _ambient_check, _haptics_check]:
		chk.add_theme_color_override("font_color", tokens["text"])
		chk.add_theme_color_override("font_hover_color", tokens["text"])
		chk.add_theme_color_override("font_pressed_color", tokens["text"])

	if _threshold_overlay != null:
		var wordmark_col := Color("#F4EFE6") if GameState.night_mode else Color("#2F2822")
		_threshold_eyebrow.add_theme_color_override("font_color", tokens["text_muted"])
		_threshold_wordmark.add_theme_color_override("font_color", wordmark_col)
		_threshold_whisper.text = str(tod["greeting"])
		_threshold_whisper.add_theme_color_override("font_color", tokens["text_muted"])
		if _threshold_continue_btn != null:
			UITheme.apply_pill_button(_threshold_continue_btn, tokens, false, 24)
		if _threshold_browse_btn != null:
			_threshold_browse_btn.add_theme_color_override("font_color", tokens["text_muted"])
			_threshold_browse_btn.add_theme_color_override("font_hover_color", tokens["text"])
		if _threshold_prompt_label != null:
			_threshold_prompt_label.add_theme_color_override("font_color", tokens["text_muted"])
		_update_threshold_breath()
