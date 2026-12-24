extends Control

const DifficultyTier := preload("res://scenes/atlas/difficulty_tier.gd")
const HOME_CATEGORIES := ["All", "Botanical", "Portraits", "Cozy Spaces", "Celestial", "Wildlife", "Travel"]
const TAB_ORDER := {"worlds": 0, "daily": 1, "create": 2, "shop": 3, "my_art": 4}
const UnlockCelebration := preload("res://scenes/shop/unlock_celebration.gd")
const STUDIO_PASS_CELEBRATION_KEY := "__studio_pass__"


class BotanicalSwayOverlay extends Control:
	var _time: float = 0.0
	var _redraw_accum: float = 0.0
	var _leaf_pts: PackedVector2Array = PackedVector2Array()
	var is_night: bool = false
	var reduced_motion: bool = false:
		set(v):
			reduced_motion = v
			set_process(not reduced_motion)
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		set_process(not reduced_motion)

	func _process(delta: float) -> void:
		if reduced_motion:
			set_process(false)
			return
		_time += delta
		_redraw_accum += delta
		if _redraw_accum >= 0.042:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var sway_a := 0.0 if reduced_motion else sin(_time * 0.55) * 0.055
		var sway_b := 0.0 if reduced_motion else sin(_time * 0.55 + 1.4) * 0.048
		var leaf_col := Color(0.45, 0.56, 0.44, 0.14) if not is_night else Color(0.48, 0.58, 0.46, 0.10)
		var stem_col := Color(0.38, 0.48, 0.36, 0.18) if not is_night else Color(0.42, 0.52, 0.40, 0.12)

		# Top-left botanical fronds
		_draw_frond(Vector2(-10.0, 24.0), 0.58 + sway_a, 145.0, leaf_col, stem_col)
		_draw_frond(Vector2(28.0, -8.0), 1.05 + sway_b, 120.0, leaf_col, stem_col)

		# Bottom-right botanical fronds
		var sz := size
		_draw_frond(Vector2(sz.x + 10.0, sz.y - 24.0), -2.56 + sway_a, 155.0, leaf_col, stem_col)
		_draw_frond(Vector2(sz.x - 32.0, sz.y + 8.0), -2.08 + sway_b, 125.0, leaf_col, stem_col)

	func _draw_frond(origin: Vector2, angle: float, length: float, leaf_col: Color, stem_col: Color) -> void:
		var dir := Vector2.from_angle(angle)
		var perp := Vector2(-dir.y, dir.x)
		var tip := origin + dir * length
		draw_line(origin, tip, stem_col, 2.0, true)

		var pairs := 5
		for i in range(1, pairs + 1):
			var t := float(i) / float(pairs + 1)
			var base := origin.lerp(tip, t)
			var leaf_len := length * 0.24 * (1.0 - t * 0.35)
			for side: float in [-1.0, 1.0]:
				var leaf_dir := (dir * 0.65 + perp * side * 0.75).normalized()
				var leaf_tip := base + leaf_dir * leaf_len
				var mid := base + leaf_dir * (leaf_len * 0.52)
				var width_vec := Vector2(-leaf_dir.y, leaf_dir.x) * (leaf_len * 0.28)
				if _leaf_pts.size() != 4:
					_leaf_pts.resize(4)
				_leaf_pts[0] = base
				_leaf_pts[1] = mid + width_vec
				_leaf_pts[2] = leaf_tip
				_leaf_pts[3] = mid - width_vec
				draw_colored_polygon(_leaf_pts, leaf_col)


@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _back_to_books_btn: Button = $Margin/VBox/Header/BackToBooksButton
@onready var _title_vbox: VBoxContainer = $Margin/VBox/Header/TitleVBox
@onready var _title_label: Label = $Margin/VBox/Header/TitleVBox/TitleLabel
@onready var _subtitle_label: Label = $Margin/VBox/Header/TitleVBox/SubtitleLabel
@onready var _status_chip: Label = $Margin/VBox/Header/StatusChip
@onready var _coin_pill: Button = $Margin/VBox/Header/CoinPill
@onready var _shop_btn: Button = $Margin/VBox/Header/ShopButton
@onready var _my_art_btn: Button = $Margin/VBox/Header/MyArtButton
@onready var _settings_btn: Button = $Margin/VBox/Header/SettingsButton
@onready var _pack_switcher: HBoxContainer = $Margin/VBox/PackSwitcher
@onready var _conservatory_btn: Button = $Margin/VBox/PackSwitcher/ConservatoryButton
@onready var _observatory_btn: Button = $Margin/VBox/PackSwitcher/ObservatoryButton
@onready var _archipelago_btn: Button = $Margin/VBox/PackSwitcher/ArchipelagoButton
@onready var _cards_scroll: ScrollContainer = $Margin/VBox/CardsScroll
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
@onready var _display_name_row: HBoxContainer = $ProfileDrawer/DrawerMargin/DrawerVBox/DisplayNameRow
@onready var _display_name_edit: LineEdit = $ProfileDrawer/DrawerMargin/DrawerVBox/DisplayNameRow/DisplayNameEdit
@onready var _stamps_label: Label = $ProfileDrawer/DrawerMargin/DrawerVBox/StampsLabel
@onready var _apple_signin_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/AppleSignInButton
@onready var _reset_progress_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/ResetProgressButton
var _reset_armed := false
@onready var _night_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/NightCheck
@onready var _reduced_motion_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ReducedMotionCheck
@onready var _colorblind_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ColorblindCheck
@onready var _magnifying_glass_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/MagnifyingGlassCheck
@onready var _handedness_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/HandednessButton
@onready var _unlock_early_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/UnlockEarlyCheck
@onready var _ambient_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/AmbientCheck
@onready var _haptics_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/HapticsCheck

var _paper_grain_tex: Texture2D
var _reveal_shader: Shader
var _atmosphere_mat: ShaderMaterial
var _dust_motes: CPUParticles2D
var _botanical_overlay: BotanicalSwayOverlay
var _syncing_drawer: bool = false
var _active_pack_id: String = "hero_studio"
var _view_mode: String = "worlds"
var _transitioning_view: bool = false
var _switch_gen: int = 0
var _switch_tween: Tween = null
var _suppress_card_stagger: bool = false
var _cards_scroll_base_x: float = 0.0
var _todays_picture_card: PanelContainer = null
var _coin_dot_icon: ImageTexture = null
var _displayed_coins: int = -1
var _coin_target_coins: int = -1
var _coin_roll_tween: Tween = null
var _todays_sheen_played: bool = false
var _unlock_in_flight: bool = false
var _active_category: String = "All"
var _home_browse_mode: String = "packages"
var _showing_framed_only: bool = false
var _world_books_empty: bool = false
## My Studio shows a single empty-state card (centred, one column on iPad).
var _my_art_empty: bool = false
## The player has finished or started a painting; My Studio then drops the
## Create-from-Photo card, which the Create tab already offers.
var _my_art_has_art: bool = false
var _category_bar_row: HBoxContainer = null
var _home_mode_group: HBoxContainer = null
var _home_mode_packages_btn: Button = null
var _home_mode_all_btn: Button = null
var _home_mode_spacer: Control = null
var _continue_painting_card: PanelContainer = null
var _category_bar: ScrollContainer = null
var _category_hbox: HBoxContainer = null
var _category_buttons: Dictionary = {}
var _hide_completed_btn: Button = null
var _hide_completed_check: CheckButton = null
var _framed_counter_pill: Button = null
var _shop_toast: PanelContainer = null
# Above every modal and the celebration (104-110).
const TOAST_LAYER := 120
# Where Back leads from an open pack: {"view_mode", "scroll"}.
var _pack_return: Dictionary = {}
var _shop_toast_label: Label = null
var _shop_toast_tween: Tween = null
var _iap_modal_layer: CanvasLayer = null
var _pack_preview_modal_layer: CanvasLayer = null
var _pending_iap_callback: Callable = Callable()
var _pending_iap_sku: String = ""
var _celebration_layer: UnlockCelebration = null
var _welcome_gift: WelcomeGift = null
var _launch_offer: LaunchOffer = null
var _celebration_key: String = ""
var _iap_restore_pending: bool = false
var _restore_btn: Button = null
var _pack_preview_pack: Dictionary = {}
var _studio_tab_bar: PanelContainer = null
var _studio_tab_buttons: Dictionary = {}
var _my_studio_bar: HBoxContainer = null
var _my_studio_buttons: Dictionary = {}
var _my_studio_filter: String = ""
var _create_photo_header_btn: Button = null
var _create_photo_studio_card: PanelContainer = null
var _photo_modal_layer: CanvasLayer = null
var _photo_prep_build_btn: Button = null
var _photo_prep_status_lbl: Label = null
var _photo_prep_controls: Array[Control] = []
var _pending_custom_photo_meta: Dictionary = {}

const TEX_CACHE_MAX := 140
const PAINTING_CARDS_FIRST := 24
const PAINTING_CARDS_PER_FRAME := 4
var lazy_painting_cards: bool = DisplayServer.get_name() != "headless"
var _painting_items: Array[Dictionary] = []
var _painting_items_built: int = 0
## One per painting: the empty slot, or null once its card is built.
var _painting_slots: Array[Control] = []
var _painting_newly_id: String = ""
var _painting_fill_queued: bool = false
var _scroll_handle: ScrollHandle = null
## Phones show packs two to a row once there are enough of them.
var _packs_two_up: bool = false
var _tex_cache: Dictionary = {}
var _tex_cache_order: Array[String] = []
var _view_build_gen: int = 0


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	TransitionManager.show_launch_splash("Chalkin")
	TransitionManager.set_launch_progress(0.15, "Opening studio...")
	_paper_grain_tex = GameState.get_paper_grain_texture()
	_reveal_shader = load("res://shaders/atlas_reveal.gdshader") as Shader

	_setup_atmosphere()
	_setup_botanical_overlay()
	_pack_switcher.visible = false

	GameState.theme_changed.connect(_on_theme_changed)
	GameState.settings_changed.connect(_on_settings_changed)
	GameState.grants_changed.connect(_on_grants_changed)
	_welcome_gift = WelcomeGift.new()
	_welcome_gift.host = self
	add_child(_welcome_gift)
	_launch_offer = LaunchOffer.new()
	_launch_offer.host = self
	add_child(_launch_offer)
	GameState.store_unlocked_late.connect(_on_store_unlocked_late)
	resized.connect(_on_viewport_resized)

	for nav_btn in [_back_to_books_btn, _coin_pill, _shop_btn, _my_art_btn]:
		UITheme.mark_nav_silent(nav_btn)
	_back_to_books_btn.pressed.connect(_on_back_to_books_pressed)
	_coin_pill.pressed.connect(_on_shop_pressed)
	_shop_btn.pressed.connect(_on_shop_pressed)
	_my_art_btn.pressed.connect(_on_my_art_pressed)
	_settings_btn.pressed.connect(_on_profile_pressed)
	_atlas_btn.pressed.connect(_on_atlas_pressed)
	_daily_btn.pressed.connect(_on_daily_pressed)
	_party_btn.pressed.connect(_on_party_pressed)
	_cards_scroll.get_v_scroll_bar().value_changed.connect(_on_cards_scroll_moved)
	_cards_scroll.get_v_scroll_bar().changed.connect(_on_cards_scroll_moved)
	TapGuard.watch(_cards_scroll)
	SmoothScroll.attach(_cards_scroll)
	_scroll_handle = ScrollHandle.attach(_cards_scroll, self, _margin)
	_scroll_handle.label_for = _scroll_place_label
	_margin.gui_input.connect(_on_margin_gui_input)
	_packs_btn.pressed.connect(_on_packs_pressed)
	_profile_btn.pressed.connect(_on_profile_pressed)
	_close_drawer_btn.pressed.connect(func(): _set_profile_drawer_open(false))
	_drawer_scrim.gui_input.connect(_on_drawer_scrim_gui_input)

	_night_check.toggled.connect(_on_night_toggled)
	_reduced_motion_check.toggled.connect(_on_reduced_motion_toggled)
	_colorblind_check.toggled.connect(_on_colorblind_toggled)
	_magnifying_glass_check.toggled.connect(_on_magnifying_glass_toggled)
	_ensure_hide_completed_check()
	_handedness_btn.pressed.connect(_on_handedness_pressed)
	_unlock_early_check.toggled.connect(_on_unlock_early_toggled)
	_ambient_check.toggled.connect(_on_ambient_toggled)
	_haptics_check.toggled.connect(_on_haptics_toggled)
	_display_name_edit.text_submitted.connect(_on_display_name_submitted)
	_display_name_edit.focus_exited.connect(_on_display_name_focus_exited)
	_apple_signin_btn.pressed.connect(_on_apple_signin_pressed)
	_reset_progress_btn.pressed.connect(_on_reset_progress_pressed)

	if not GameState.last_home_pack_id.is_empty() and (
		GameState.last_home_pack_id == "hero_studio"
		or not GameState.get_store_pack_meta(GameState.last_home_pack_id).is_empty()
	):
		_active_pack_id = GameState.last_home_pack_id
		_view_mode = "gallery"
	else:
		_view_mode = "worlds"
	var return_scroll := _apply_home_return_state()

	AudioManager.set_world_biome(_active_pack_id)

	_sync_feature_flag_visibility()
	var is_phone := UITheme.is_phone_portrait(self)
	var header := $Margin/VBox/Header as HBoxContainer
	if header != null:
		header.add_theme_constant_override("separation", 8 if is_phone else 10)
	_shop_btn.visible = false
	_my_art_btn.visible = false
	_coin_pill.custom_minimum_size = Vector2(72, 44) if is_phone else Vector2(96, 44)
	_coin_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(118, 44)
	_settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ensure_studio_tab_bar()
	if not IOSBridge.photo_picked.is_connected(_on_ios_photo_picked):
		IOSBridge.photo_picked.connect(_on_ios_photo_picked)
	if not IOSBridge.photo_built.is_connected(_on_ios_photo_built):
		IOSBridge.photo_built.connect(_on_ios_photo_built)
	if not IOSBridge.iap_purchase_result.is_connected(_on_ios_iap_purchase_result):
		IOSBridge.iap_purchase_result.connect(_on_ios_iap_purchase_result)
	if not IOSBridge.iap_restore_result.is_connected(_on_ios_iap_restore_result):
		IOSBridge.iap_restore_result.connect(_on_ios_iap_restore_result)
	_on_viewport_resized()
	_sync_profile_drawer()
	if GameState.pending_open_shop:
		GameState.pending_open_shop = false
		_view_mode = "shop"
		return_scroll = -1
	TransitionManager.set_launch_progress(0.45, "Loading library...")
	_build_current_view()
	_apply_theme()
	if return_scroll > 0:
		_restore_home_scroll(return_scroll)
	TransitionManager.set_launch_progress(0.70, "Preparing canvases...")

	if DisplayServer.get_name() != "headless" and not GameState.ftue_completed and not GameState.ftue_seen and GameState.last_home_pack_id.is_empty():
		var has_hero_progress := false
		for h_item in AssetCache.list_hero_canvases():
			var hid := str((h_item as Dictionary).get("id", ""))
			if not hid.is_empty() and GameState.get_canvas_completion(hid) > 0.0:
				has_hero_progress = true
				break
		if not has_hero_progress:
			call_deferred("_launch_first_time_welcome")
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		TransitionManager.set_launch_progress(1.0, "Ready")
	else:
		_run_staged_startup_warmup()


func _run_staged_startup_warmup() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var paths: Array[String] = []
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		if pid.is_empty():
			continue
		var pack_canvases := AssetCache.list_store_pack_canvases(pid)
		for ci in range(mini(3, pack_canvases.size())):
			var c_entry: Dictionary = pack_canvases[ci]
			var c_dir := str(c_entry.get("dir", ""))
			var thumb_path := str(c_entry.get("thumb_path", c_dir + "/thumb.webp"))
			if not thumb_path.is_empty():
				paths.append(thumb_path)
	var total := paths.size()
	var batch_size := 6
	for i in range(total):
		_load_texture(paths[i])
		if (i + 1) % batch_size == 0 or i == total - 1:
			var ratio := float(i + 1) / float(maxi(1, total))
			TransitionManager.set_launch_progress(lerpf(0.70, 0.96, ratio), "Preparing studio...")
			await get_tree().process_frame
			if not is_inside_tree():
				return
	TransitionManager.set_launch_progress(1.0, "Ready")


func _launch_first_time_welcome() -> void:
	if not is_inside_tree():
		return
	# The canvas sets ftue_seen once it is really open. The launch splash is still up:
	# TransitionManager switches to the canvas underneath it, so Home never flashes.
	_open_canvas("res://assets/packs/hero_studio/canvases/hero_camellia_teacup")


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		_tex_cache.clear()
		_tex_cache_order.clear()


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)
	if IOSBridge.photo_picked.is_connected(_on_ios_photo_picked):
		IOSBridge.photo_picked.disconnect(_on_ios_photo_picked)
	if IOSBridge.photo_built.is_connected(_on_ios_photo_built):
		IOSBridge.photo_built.disconnect(_on_ios_photo_built)
	if IOSBridge.iap_purchase_result.is_connected(_on_ios_iap_purchase_result):
		IOSBridge.iap_purchase_result.disconnect(_on_ios_iap_purchase_result)
	if IOSBridge.iap_restore_result.is_connected(_on_ios_iap_restore_result):
		IOSBridge.iap_restore_result.disconnect(_on_ios_iap_restore_result)
	if IOSBridge.odr_pack_progress.is_connected(_on_odr_pack_progress):
		IOSBridge.odr_pack_progress.disconnect(_on_odr_pack_progress)
	if IOSBridge.odr_pack_ready.is_connected(_on_odr_pack_ready):
		IOSBridge.odr_pack_ready.disconnect(_on_odr_pack_ready)
	_close_store_pack_preview()


func _get_time_of_day_palette(is_night: bool) -> Dictionary:
	if is_night:
		return {
			"sun_rgb": Vector3(0.42, 0.31, 0.20),
			"shadow_rgb": Vector3(0.08, 0.07, 0.06),
			"greeting": "Evening calm",
			"caustic_strength": 0.16,
		}
	var dt := Time.get_datetime_dict_from_system()
	var hour := int(dt.get("hour", 12))
	if hour >= 5 and hour <= 11:
		return {
			"sun_rgb": Vector3(1.0, 0.96, 0.86),
			"shadow_rgb": Vector3(0.82, 0.78, 0.71),
			"greeting": "Morning light",
			"caustic_strength": 0.22,
		}
	elif hour >= 12 and hour <= 16:
		return {
			"sun_rgb": Vector3(1.0, 0.97, 0.90),
			"shadow_rgb": Vector3(0.84, 0.79, 0.72),
			"greeting": "Afternoon warmth",
			"caustic_strength": 0.20,
		}
	elif hour >= 17 and hour <= 19:
		return {
			"sun_rgb": Vector3(0.99, 0.86, 0.72),
			"shadow_rgb": Vector3(0.76, 0.67, 0.58),
			"greeting": "Golden hour",
			"caustic_strength": 0.26,
		}
	return {
		"sun_rgb": Vector3(0.94, 0.84, 0.70),
		"shadow_rgb": Vector3(0.74, 0.68, 0.61),
		"greeting": "Evening calm",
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


func _setup_botanical_overlay() -> void:
	_botanical_overlay = BotanicalSwayOverlay.new()
	_botanical_overlay.name = "BotanicalSwayOverlay"
	_botanical_overlay.visible = false
	add_child(_botanical_overlay)
	move_child(_botanical_overlay, _dust_motes.get_index() + 1)


func _make_soft_mote_texture() -> ImageTexture:
	const SZ := 16
	var img := Image.create_empty(SZ, SZ, false, Image.FORMAT_RGBA8)
	var center := Vector2(SZ * 0.5 - 0.5, SZ * 0.5 - 0.5)
	var radius := SZ * 0.5
	for y in range(SZ):
		for x in range(SZ):
			var d := Vector2(x, y).distance_to(center) / radius
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _sync_feature_flag_visibility() -> void:
	_daily_btn.visible = GameState.daily_enabled
	_party_btn.visible = GameState.party_enabled
	_packs_btn.visible = GameState.packs_store_enabled
	_nav_pill.visible = GameState.daily_enabled or GameState.party_enabled or GameState.packs_store_enabled


func _build_current_view() -> void:
	_view_build_gen += 1
	_ensure_category_bar()
	if _view_mode == "worlds":
		_refresh_category_bar()
	_ensure_my_studio_bar()
	_ensure_studio_tab_bar()
	if _category_bar_row != null:
		_category_bar_row.visible = (_view_mode == "worlds")
		if _category_bar != null and _category_bar.get_parent() != _category_bar_row:
			_category_bar.visible = _category_bar_row.visible and (_home_browse_mode != "packages")
	if _create_photo_studio_card != null:
		_create_photo_studio_card.visible = (_view_mode == "my_art") and not _my_art_has_art
	if _my_studio_bar != null:
		_my_studio_bar.visible = (_view_mode == "my_art")
	if _studio_tab_bar != null:
		_studio_tab_bar.visible = (not _nav_pill.visible) and (_view_mode in ["worlds", "daily", "create", "shop", "my_art"])
	if _todays_picture_card != null:
		_todays_picture_card.visible = false
	if _continue_painting_card != null and _view_mode != "worlds":
		_continue_painting_card.visible = false
	if _view_mode == "gallery":
		_build_cards()
	elif _view_mode == "daily":
		_build_daily_calendar()
	elif _view_mode == "create":
		_build_create_studio()
	elif _view_mode == "my_art":
		_build_my_art()
	elif _view_mode == "shop":
		_build_shop()
	else:
		_build_world_books()
	_update_header_for_view()
	_update_coin_pill()
	_on_viewport_resized()


func _ensure_category_bar() -> void:
	if _category_bar_row != null:
		return
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	var is_phone := UITheme.is_phone_portrait(self)
	_category_bar_row = HBoxContainer.new()
	_category_bar_row.name = "CategoryBarRow"
	_category_bar_row.add_theme_constant_override("separation", 4 if is_phone else 8)
	_category_bar_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_bar_row.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_category_bar_row)
	vbox.move_child(_category_bar_row, _cards_scroll.get_index())

	_home_mode_group = HBoxContainer.new()
	_home_mode_group.name = "HomeModeGroup"
	_home_mode_group.add_theme_constant_override("separation", 4)
	_home_mode_group.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_home_mode_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_category_bar_row.add_child(_home_mode_group)

	_home_mode_packages_btn = Button.new()
	_home_mode_packages_btn.name = "HomeModePackagesButton"
	_home_mode_packages_btn.text = "Packages"
	_home_mode_packages_btn.custom_minimum_size = Vector2(0, 44)
	_home_mode_packages_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_home_mode_packages_btn.focus_mode = Control.FOCUS_NONE
	_home_mode_packages_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_home_mode_packages_btn.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	UITheme.attach_button_feedback(_home_mode_packages_btn, false, true)
	_home_mode_packages_btn.pressed.connect(func() -> void:
		_on_home_browse_mode_selected("packages")
	)
	_home_mode_group.add_child(_home_mode_packages_btn)

	_home_mode_all_btn = Button.new()
	_home_mode_all_btn.name = "HomeModeAllButton"
	_home_mode_all_btn.text = "Paintings"
	_home_mode_all_btn.custom_minimum_size = Vector2(48, 44)
	_home_mode_all_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_home_mode_all_btn.focus_mode = Control.FOCUS_NONE
	_home_mode_all_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_home_mode_all_btn.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	UITheme.attach_button_feedback(_home_mode_all_btn, false, true)
	_home_mode_all_btn.pressed.connect(func() -> void:
		_on_home_browse_mode_selected("all")
	)
	_home_mode_group.add_child(_home_mode_all_btn)

	_home_mode_spacer = Control.new()
	_home_mode_spacer.name = "HomeModeSpacer"
	_home_mode_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_home_mode_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_category_bar_row.add_child(_home_mode_spacer)

	_category_bar = ScrollContainer.new()
	_category_bar.name = "CategoryBar"
	_category_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_bar.custom_minimum_size = Vector2(0, 44)
	_category_bar.scroll_deadzone = 12
	_category_bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_category_bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_category_bar_row.add_child(_category_bar)

	_category_hbox = HBoxContainer.new()
	_category_hbox.add_theme_constant_override("separation", 6 if is_phone else 8)
	_category_bar.add_child(_category_hbox)

	var utility_cluster := HBoxContainer.new()
	utility_cluster.name = "CategoryUtilityCluster"
	utility_cluster.add_theme_constant_override("separation", 5 if is_phone else 6)
	utility_cluster.size_flags_horizontal = Control.SIZE_SHRINK_END
	utility_cluster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_category_bar_row.add_child(utility_cluster)

	_hide_completed_btn = Button.new()
	_hide_completed_btn.name = "HideCompletedButton"
	_hide_completed_btn.custom_minimum_size = Vector2(0, 44)
	_hide_completed_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hide_completed_btn.focus_mode = Control.FOCUS_NONE
	_hide_completed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hide_completed_btn.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	UITheme.attach_button_feedback(_hide_completed_btn)
	_hide_completed_btn.pressed.connect(_on_hide_completed_btn_pressed)
	utility_cluster.add_child(_hide_completed_btn)

	_framed_counter_pill = Button.new()
	_framed_counter_pill.name = "FramedCounterPill"
	_framed_counter_pill.custom_minimum_size = Vector2(0, 44)
	_framed_counter_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_framed_counter_pill.focus_mode = Control.FOCUS_NONE
	_framed_counter_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_framed_counter_pill.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	UITheme.attach_button_feedback(_framed_counter_pill)
	_framed_counter_pill.pressed.connect(_on_framed_pill_pressed)
	utility_cluster.add_child(_framed_counter_pill)
	_sync_category_bar_layout()
	_refresh_category_bar()


func _sync_category_bar_layout() -> void:
	if _category_bar_row == null or _category_bar == null:
		return
	var is_phone := UITheme.is_phone_portrait(self)
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	var utility_cluster := _category_bar_row.get_node_or_null("CategoryUtilityCluster") as HBoxContainer
	if is_phone:
		_category_bar_row.custom_minimum_size = Vector2(0, 44)
		_category_bar_row.add_theme_constant_override("separation", 4)
		_category_bar.custom_minimum_size = Vector2(0, 44)
		_category_hbox.add_theme_constant_override("separation", 6)
		if _category_bar.get_parent() == _category_bar_row:
			_category_bar_row.remove_child(_category_bar)
			vbox.add_child(_category_bar)
		vbox.move_child(_category_bar, _category_bar_row.get_index() + 1)
		_category_bar.visible = _category_bar_row.visible and (_home_browse_mode != "packages")
		if _home_mode_group != null:
			_home_mode_group.add_theme_constant_override("separation", 4)
		if _home_mode_packages_btn != null:
			_home_mode_packages_btn.custom_minimum_size = Vector2(0, 44)
			_home_mode_packages_btn.add_theme_font_size_override("font_size", 12)
		if _home_mode_all_btn != null:
			_home_mode_all_btn.custom_minimum_size = Vector2(48, 44)
			_home_mode_all_btn.add_theme_font_size_override("font_size", 12)
		if _home_mode_spacer != null:
			_home_mode_spacer.visible = true
		if utility_cluster != null:
			utility_cluster.alignment = BoxContainer.ALIGNMENT_BEGIN
			utility_cluster.size_flags_horizontal = Control.SIZE_SHRINK_END
			utility_cluster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			utility_cluster.custom_minimum_size = Vector2.ZERO
			utility_cluster.add_theme_constant_override("separation", 5)
			utility_cluster.visible = true
		if _hide_completed_btn != null:
			_hide_completed_btn.custom_minimum_size = Vector2(0, 44)
			_hide_completed_btn.add_theme_font_size_override("font_size", 12)
		if _framed_counter_pill != null:
			_framed_counter_pill.custom_minimum_size = Vector2(0, 44)
			_framed_counter_pill.add_theme_font_size_override("font_size", 12)
		for btn in _category_buttons.values():
			if is_instance_valid(btn):
				(btn as Button).custom_minimum_size = Vector2(0, 44)
				(btn as Button).add_theme_font_size_override("font_size", 13)
	else:
		_category_bar_row.custom_minimum_size = Vector2(0, 44)
		_category_bar_row.add_theme_constant_override("separation", 8)
		_category_bar.custom_minimum_size = Vector2(0, 44)
		_category_hbox.add_theme_constant_override("separation", 8)
		if _category_bar.get_parent() == vbox:
			vbox.remove_child(_category_bar)
			_category_bar_row.add_child(_category_bar)
			var target_idx := utility_cluster.get_index() if utility_cluster != null else _category_bar_row.get_child_count() - 1
			_category_bar_row.move_child(_category_bar, target_idx)
		_category_bar.visible = _category_bar_row.visible and (_home_browse_mode != "packages")
		if _home_mode_group != null:
			_home_mode_group.add_theme_constant_override("separation", 4)
		if _home_mode_packages_btn != null:
			_home_mode_packages_btn.custom_minimum_size = Vector2(0, 44)
			_home_mode_packages_btn.add_theme_font_size_override("font_size", 13)
		if _home_mode_all_btn != null:
			_home_mode_all_btn.custom_minimum_size = Vector2(48, 44)
			_home_mode_all_btn.add_theme_font_size_override("font_size", 13)
		if _home_mode_spacer != null:
			_home_mode_spacer.visible = (_home_browse_mode == "packages")
		if utility_cluster != null:
			utility_cluster.alignment = BoxContainer.ALIGNMENT_BEGIN
			utility_cluster.size_flags_horizontal = Control.SIZE_SHRINK_END
			utility_cluster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			utility_cluster.custom_minimum_size = Vector2.ZERO
			utility_cluster.add_theme_constant_override("separation", 6)
			utility_cluster.visible = true
		if _hide_completed_btn != null:
			_hide_completed_btn.custom_minimum_size = Vector2(0, 44)
			_hide_completed_btn.add_theme_font_size_override("font_size", 13)
		if _framed_counter_pill != null:
			_framed_counter_pill.custom_minimum_size = Vector2(0, 44)
			_framed_counter_pill.add_theme_font_size_override("font_size", 13)
		for btn in _category_buttons.values():
			if is_instance_valid(btn):
				(btn as Button).custom_minimum_size = Vector2(0, 44)
	_update_framed_counter()
	_update_category_bar_theme()


func _refresh_category_bar() -> void:
	if _category_hbox == null:
		return
	var cats: Array[String] = []
	for base_cat in HOME_CATEGORIES:
		cats.append(str(base_cat))
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var pcat := str(pack.get("category", ""))
		if GameState.has_store_pack(pid) and not pcat.is_empty() and not cats.has(pcat):
			if AssetCache.list_store_pack_canvases(pid).size() >= 1:
				cats.append(pcat)
	if not cats.has(_active_category):
		_active_category = "All"

	var existing_keys := _category_buttons.keys()
	var matches := existing_keys.size() == cats.size()
	if matches:
		for i in range(cats.size()):
			if str(existing_keys[i]) != cats[i]:
				matches = false
				break
	if not matches:
		for old_btn in _category_buttons.values():
			if is_instance_valid(old_btn):
				_category_hbox.remove_child(old_btn)
				(old_btn as Node).queue_free()
		_category_buttons.clear()
		for cat in cats:
			var btn := Button.new()
			btn.text = cat
			btn.mouse_filter = Control.MOUSE_FILTER_PASS
			btn.custom_minimum_size = Vector2(UITheme.MIN_TAP, UITheme.MIN_TAP)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.focus_mode = Control.FOCUS_NONE
			UITheme.attach_button_feedback(btn, false, true)
			var c_copy := cat
			btn.pressed.connect(func() -> void:
				_on_category_selected(c_copy)
			)
			_category_hbox.add_child(btn)
			_category_buttons[cat] = btn
	_update_framed_counter()
	_update_category_bar_theme()


func _update_framed_counter() -> void:
	if _framed_counter_pill == null:
		return
	var library_canvases := AssetCache.list_all_library_canvases()
	var done := 0
	for h in library_canvases:
		if GameState.get_canvas_completion(str((h as Dictionary).get("id", ""))) >= 0.999:
			done += 1
	if UITheme.is_phone_portrait(self):
		_framed_counter_pill.text = "★ %d/%d" % [done, library_canvases.size()]
	else:
		_framed_counter_pill.text = "★ %d / %d Framed" % [done, library_canvases.size()]


func _on_home_browse_mode_selected(mode: String) -> void:
	if _home_browse_mode == mode and not _showing_framed_only:
		return
	_home_browse_mode = mode
	_showing_framed_only = false
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()
	_cards_scroll.scroll_vertical = 0


func _on_category_selected(cat: String) -> void:
	if _home_browse_mode == "all" and _active_category == cat and not _showing_framed_only:
		return
	_home_browse_mode = "all"
	_showing_framed_only = false
	_active_category = cat
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()
	_cards_scroll.scroll_vertical = 0


func _on_framed_pill_pressed() -> void:
	_showing_framed_only = not _showing_framed_only
	if _showing_framed_only and _home_browse_mode == "packages":
		_home_browse_mode = "all"
	AudioManager.play_button_tap()
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()


func _on_hide_completed_btn_pressed() -> void:
	GameState.hide_completed_canvases = not GameState.hide_completed_canvases
	AudioManager.play_button_tap()


func _update_hide_completed_btn_text() -> void:
	if _hide_completed_btn == null:
		return
	var compact := size.x < 720.0
	if GameState.hide_completed_canvases:
		_hide_completed_btn.text = "Hiding ✓" if compact else "Hiding Done"
	else:
		_hide_completed_btn.text = "Hide ✓" if compact else "Hide Done"


func _ensure_studio_tab_bar() -> void:
	if _studio_tab_bar != null:
		return
	_studio_tab_bar = PanelContainer.new()
	_studio_tab_bar.name = "StudioTabBar"
	_studio_tab_bar.anchor_left = 0.5
	_studio_tab_bar.anchor_right = 0.5
	_studio_tab_bar.anchor_top = 1.0
	_studio_tab_bar.anchor_bottom = 1.0
	_studio_tab_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_studio_tab_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_studio_tab_bar.offset_left = -316.0
	_studio_tab_bar.offset_right = 316.0
	_studio_tab_bar.offset_top = -72.0
	_studio_tab_bar.offset_bottom = -18.0
	add_child(_studio_tab_bar)
	if _my_art_btn != null:
		_my_art_btn.visible = false
	if _drawer_scrim != null:
		move_child(_studio_tab_bar, _drawer_scrim.get_index())

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	_studio_tab_bar.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	margin.add_child(hbox)

	var tabs := [
		{"mode": "worlds", "label": "Library", "short_label": "Library", "icon": "atlas"},
		{"mode": "create", "label": "+ Create", "short_label": "Create", "icon": "mix"},
		{"mode": "shop", "label": "Shop", "short_label": "Shop", "icon": "packs"},
		{"mode": "my_art", "label": "My Studio", "short_label": "Studio", "icon": "ink"},
	]
	if GameState.daily_studio_enabled:
		tabs.insert(1, {"mode": "daily", "label": "Daily", "short_label": "Daily", "icon": "daily"})
	for t in tabs:
		var mode: String = str(t["mode"])
		var btn := Button.new()
		btn.name = "%sTabButton" % str(t["label"]).replace(" ", "")
		btn.text = str(t["label"])
		btn.custom_minimum_size = Vector2(114, 44)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		UITheme.attach_button_feedback(btn, false, true)
		btn.pressed.connect(func() -> void:
			_on_studio_tab_pressed(mode)
		)
		hbox.add_child(btn)
		_studio_tab_buttons[mode] = {
			"btn": btn,
			"icon": str(t["icon"]),
			"label": str(t["label"]),
			"short_label": str(t["short_label"]),
		}
	_update_studio_tab_bar_theme()
	call_deferred("_center_studio_tab_bar")


func _center_studio_tab_bar() -> void:
	if _studio_tab_bar == null or not is_instance_valid(_studio_tab_bar):
		return
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var bottom_pad := float(insets.get("bottom", 0.0))
	if is_phone:
		var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
		var bar_w := maxf(280.0, vp_w - 24.0)
		var bar_h := 54.0
		_studio_tab_bar.offset_left = -bar_w * 0.5
		_studio_tab_bar.offset_right = bar_w * 0.5
		_studio_tab_bar.offset_bottom = -(10.0 + bottom_pad)
		_studio_tab_bar.offset_top = _studio_tab_bar.offset_bottom - bar_h
	else:
		var min_sz := _studio_tab_bar.get_combined_minimum_size()
		_studio_tab_bar.offset_left = -min_sz.x * 0.5
		_studio_tab_bar.offset_right = min_sz.x * 0.5
		_studio_tab_bar.offset_bottom = -(18.0 + bottom_pad)
		_studio_tab_bar.offset_top = _studio_tab_bar.offset_bottom - min_sz.y


func _on_studio_tab_pressed(target_mode: String) -> void:
	if _view_mode == target_mode:
		return
	_set_profile_drawer_open(false)
	var old_idx := int(TAB_ORDER.get(_view_mode, 0))
	var new_idx := int(TAB_ORDER.get(target_mode, 0))
	var slide := -1.0 if new_idx >= old_idx else 1.0
	# Every tab leaves the pack, even when tapped during the pack's fade-out.
	GameState.last_home_pack_id = ""
	_view_mode = target_mode
	_update_studio_tab_bar_theme()
	_update_header_for_view()
	await _animate_view_switch(slide)


func _update_studio_tab_bar_theme() -> void:
	if _studio_tab_bar == null:
		return
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	_studio_tab_bar.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	var bar_margin := _studio_tab_bar.get_child(0) as MarginContainer
	if bar_margin != null:
		bar_margin.add_theme_constant_override("margin_left", 6 if is_phone else 8)
		bar_margin.add_theme_constant_override("margin_right", 6 if is_phone else 8)
		bar_margin.add_theme_constant_override("margin_top", 5 if is_phone else 6)
		bar_margin.add_theme_constant_override("margin_bottom", 5 if is_phone else 6)
		var hbox := bar_margin.get_child(0) as HBoxContainer
		if hbox != null:
			hbox.add_theme_constant_override("separation", 4 if is_phone else 6)
	for mode in _studio_tab_buttons.keys():
		var entry: Dictionary = _studio_tab_buttons[mode]
		var btn: Button = entry.get("btn") as Button
		var icon_name: String = str(entry.get("icon", "atlas"))
		if btn != null:
			var is_active: bool = (_view_mode == mode)
			UITheme.apply_pill_button(btn, tokens, is_active, 21)
			UITheme.set_button_icon(btn, icon_name, tokens, is_active, false)
			if is_phone:
				btn.text = ""
				btn.custom_minimum_size = Vector2(0, 44)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
				btn.add_theme_constant_override("icon_max_width", 22)
				btn.add_theme_constant_override("h_separation", 0)
				for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
					var sb := btn.get_theme_stylebox(st_name)
					if sb is StyleBoxFlat:
						var sb_copy := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
						sb_copy.content_margin_left = 4
						sb_copy.content_margin_right = 4
						sb_copy.content_margin_top = 4
						sb_copy.content_margin_bottom = 4
						sb_copy.set_corner_radius_all(22)
						btn.add_theme_stylebox_override(st_name, sb_copy)
			else:
				btn.text = str(entry.get("label", ""))
				btn.custom_minimum_size = Vector2(114, 44)
				btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
				btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
				btn.add_theme_constant_override("icon_max_width", 20)


func _ensure_my_studio_bar() -> void:
	if _my_studio_bar != null:
		return
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	_my_studio_bar = HBoxContainer.new()
	_my_studio_bar.name = "MyStudioBar"
	_my_studio_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	_my_studio_bar.add_theme_constant_override("separation", 10)
	_my_studio_bar.visible = false
	vbox.add_child(_my_studio_bar)
	vbox.move_child(_my_studio_bar, _cards_scroll.get_index())

	for filter_name in ["In Progress", "Completed"]:
		var btn := Button.new()
		btn.name = "%sFilterButton" % filter_name.replace(" ", "")
		btn.text = filter_name
		btn.custom_minimum_size = Vector2(132, 44)
		btn.focus_mode = Control.FOCUS_NONE
		UITheme.attach_button_feedback(btn)
		btn.pressed.connect(func() -> void:
			_on_my_studio_filter_selected(filter_name)
		)
		_my_studio_bar.add_child(btn)
		_my_studio_buttons[filter_name] = btn
	_update_my_studio_bar_theme()


func _on_my_studio_filter_selected(filter_name: String) -> void:
	if _my_studio_filter == filter_name:
		return
	_my_studio_filter = filter_name
	AudioManager.play_button_tap()
	_update_my_studio_bar_theme()
	_build_my_art()


func _update_my_studio_bar_theme() -> void:
	if _my_studio_buttons.is_empty():
		return
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	for filter_name in _my_studio_buttons.keys():
		var btn: Button = _my_studio_buttons[filter_name] as Button
		if btn != null:
			btn.custom_minimum_size = Vector2(0, 44) if is_phone else Vector2(132, 44)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_BEGIN
			UITheme.apply_pill_button(btn, tokens, filter_name == _my_studio_filter, 19)


func _update_category_bar_theme() -> void:
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	var is_packages_mode := (_home_browse_mode == "packages")
	var pad_x := 10 if is_phone else 14
	var pad_y := 5 if is_phone else 7
	var compact_font := 12 if is_phone else 13
	var apply_row_pill := func(btn: Button, primary: bool) -> void:
		if btn == null:
			return
		UITheme.apply_pill_button(btn, tokens, primary, 22)
		btn.add_theme_font_size_override("font_size", compact_font)
		if is_phone:
			for sb_name in ["normal", "hover", "pressed", "disabled", "focus"]:
				var sb := btn.get_theme_stylebox(sb_name) as StyleBoxFlat
				if sb != null:
					sb.content_margin_left = pad_x
					sb.content_margin_right = pad_x
					sb.content_margin_top = pad_y
					sb.content_margin_bottom = pad_y
	apply_row_pill.call(_home_mode_packages_btn, is_packages_mode and not _showing_framed_only)
	apply_row_pill.call(_home_mode_all_btn, (not is_packages_mode) and not _showing_framed_only)
	if _category_bar != null:
		_category_bar.visible = (not is_packages_mode) and (_category_bar_row == null or _category_bar_row.visible)
	if _home_mode_spacer != null:
		_home_mode_spacer.visible = true if is_phone else is_packages_mode
	for cat in _category_buttons.keys():
		var btn: Button = _category_buttons[cat] as Button
		if btn != null:
			UITheme.apply_pill_button(btn, tokens, (not _showing_framed_only) and (cat == _active_category), 22)
	if _hide_completed_btn != null:
		# The Packages list ignores this filter, so only offer it where it acts.
		_hide_completed_btn.visible = not (is_packages_mode and not _showing_framed_only)
		apply_row_pill.call(_hide_completed_btn, GameState.hide_completed_canvases)
		_update_hide_completed_btn_text()
	if _framed_counter_pill != null:
		var is_night := GameState.night_mode
		var make_gold_sb := func(bg: Color, border: Color) -> StyleBoxFlat:
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.border_color = border
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(22)
			sb.content_margin_left = 10 if is_phone else 12
			sb.content_margin_right = 10 if is_phone else 12
			sb.content_margin_top = 5 if is_phone else 6
			sb.content_margin_bottom = 5 if is_phone else 6
			return sb
		var normal_sb: StyleBoxFlat
		var hover_sb: StyleBoxFlat
		var pressed_sb: StyleBoxFlat
		var font_col: Color
		if _showing_framed_only:
			var fill := Color("#D4A543") if is_night else Color("#C4922E")
			var border := Color("#B8892D") if is_night else Color("#9E721D")
			normal_sb = make_gold_sb.call(fill, border)
			hover_sb = make_gold_sb.call(fill.lightened(0.06), border)
			pressed_sb = make_gold_sb.call(fill.darkened(0.10), border)
			font_col = Color("#1E1810") if is_night else Color("#FFFDF7")
		else:
			if is_night:
				normal_sb = make_gold_sb.call(Color(0.88, 0.70, 0.34, 0.18), Color(0.92, 0.75, 0.40, 0.60))
				hover_sb = make_gold_sb.call(Color(0.88, 0.70, 0.34, 0.28), Color(0.92, 0.75, 0.40, 0.60))
				pressed_sb = make_gold_sb.call(Color(0.88, 0.70, 0.34, 0.36), Color(0.92, 0.75, 0.40, 0.60))
				font_col = Color("#E6C06E")
			else:
				normal_sb = make_gold_sb.call(Color(0.84, 0.65, 0.28, 0.16), Color(0.84, 0.65, 0.28, 0.65))
				hover_sb = make_gold_sb.call(Color(0.84, 0.65, 0.28, 0.26), Color(0.84, 0.65, 0.28, 0.65))
				pressed_sb = make_gold_sb.call(Color(0.84, 0.65, 0.28, 0.34), Color(0.84, 0.65, 0.28, 0.65))
				font_col = Color("#9E6F1A")
		_framed_counter_pill.add_theme_stylebox_override("normal", normal_sb)
		_framed_counter_pill.add_theme_stylebox_override("hover", hover_sb)
		_framed_counter_pill.add_theme_stylebox_override("pressed", pressed_sb)
		_framed_counter_pill.add_theme_stylebox_override("focus", normal_sb)
		_framed_counter_pill.add_theme_color_override("font_color", font_col)
		_framed_counter_pill.add_theme_color_override("font_hover_color", font_col)
		_framed_counter_pill.add_theme_color_override("font_pressed_color", font_col)
		_framed_counter_pill.add_theme_color_override("font_focus_color", font_col)
		_framed_counter_pill.add_theme_font_size_override("font_size", compact_font)


func _get_daily_canvas_for_date(year: int, month: int, day: int, preloaded_heroes: Array = []) -> Dictionary:
	var heroes: Array = preloaded_heroes if not preloaded_heroes.is_empty() else AssetCache.list_hero_canvases()
	if not heroes.is_empty():
		var seed_idx := (year * 372 + month * 31 + day) % heroes.size()
		return heroes[seed_idx]
	return {}


func _get_todays_picture() -> Dictionary:
	var d := Time.get_date_dict_from_system()
	return _get_daily_canvas_for_date(int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1)))


func _build_todays_picture_card() -> void:
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	if _todays_picture_card == null:
		_todays_picture_card = PanelContainer.new()
		_todays_picture_card.name = "TodaysPictureCard"
		_todays_picture_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_todays_picture_card.custom_minimum_size = Vector2(0, 92)
		vbox.add_child(_todays_picture_card)
		var target_idx := _category_bar_row.get_index() if _category_bar_row != null else _cards_scroll.get_index()
		vbox.move_child(_todays_picture_card, target_idx)

	for child in _todays_picture_card.get_children():
		child.queue_free()

	if _active_category != "All" or _showing_framed_only:
		_todays_picture_card.visible = false
		return

	var item := _get_todays_picture()
	if item.is_empty():
		_todays_picture_card.visible = false
		return

	_todays_picture_card.visible = true
	var tokens := GameState.get_tokens()
	var cid := str(item.get("id", ""))
	var prog := GameState.get_canvas_completion(cid)
	var is_done := prog >= 0.999

	var card_style := UITheme.make_paper_card(tokens, 16)
	card_style.border_color = Color("#C8A252") if is_done else Color("#7A9E7E")
	card_style.border_width_left = 6
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 2
	_todays_picture_card.add_theme_stylebox_override("panel", card_style)

	var is_phone := UITheme.is_phone_portrait(self)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12 if is_phone else 16)
	margin.add_theme_constant_override("margin_right", 12 if is_phone else 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_todays_picture_card.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10 if is_phone else 16)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	var thumb_clip := PanelContainer.new()
	thumb_clip.custom_minimum_size = Vector2(56, 56) if is_phone else Vector2(68, 68)
	thumb_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var thumb_style := StyleBoxFlat.new()
	thumb_style.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
	thumb_style.set_corner_radius_all(8 if is_phone else 10)
	thumb_clip.add_theme_stylebox_override("panel", thumb_style)
	hbox.add_child(thumb_clip)

	var thumb_rect := TextureRect.new()
	thumb_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var user_thumb := "user://thumbs/%s.png" % cid
	var thumb_tex: Texture2D = null
	if is_done and _use_user_thumb(user_thumb, str(item.get("dir", ""))):
		thumb_tex = _load_texture(user_thumb)
	if thumb_tex == null:
		thumb_tex = _load_texture(str(item.get("thumb_path", str(item.get("dir", "")) + "/thumb.webp")))
	thumb_rect.texture = thumb_tex
	thumb_clip.add_child(thumb_rect)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(info_vbox)

	var eyebrow := Label.new()
	eyebrow.text = "TODAY'S PICTURE"
	eyebrow.add_theme_font_size_override("font_size", 10 if is_phone else 11)
	eyebrow.add_theme_color_override("font_color", tokens.get("text_muted", Color("#6E655B")))
	info_vbox.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.text = str(item.get("title", "Daily Miniature"))
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_serif_title(title_lbl, 16 if is_phone else 20)
	title_lbl.add_theme_color_override("font_color", tokens.get("text", Color("#241F1A")))
	info_vbox.add_child(title_lbl)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 6)
	info_vbox.add_child(status_row)

	if is_done:
		var seal := _make_wax_seal_badge(tokens)
		seal.custom_minimum_size = Vector2(18, 18)
		status_row.add_child(seal)

	var status_lbl := Label.new()
	var pct_int := clampi(int(round(prog * 100.0)), 1, 99)
	status_lbl.text = "Finished today" if is_done else (("%d%% painted" % pct_int) if prog > 0.001 else "A calm 5-minute picture")
	status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_lbl.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	status_lbl.add_theme_color_override("font_color", Color("#9E342D") if is_done else tokens.get("text_muted", Color("#6E655B")))
	status_row.add_child(status_lbl)

	var action_btn := Button.new()
	if is_phone:
		action_btn.text = "View" if is_done else ("Continue" if prog > 0.001 else "Color")
		action_btn.custom_minimum_size = Vector2(92, 44)
	else:
		action_btn.text = "View Again" if is_done else ("Continue" if prog > 0.001 else "Color Now")
		action_btn.custom_minimum_size = Vector2(132, 44)
	action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pill_button(action_btn, tokens, not is_done, 22)
	UITheme.attach_button_feedback(action_btn, false, true)
	action_btn.pressed.connect(func() -> void:
		_open_canvas(str(item.get("dir", "")))
	)
	hbox.add_child(action_btn)

	if not _todays_sheen_played and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		_todays_sheen_played = true
		var sheen_clip := Control.new()
		sheen_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen_clip.clip_contents = true
		_todays_picture_card.add_child(sheen_clip)
		var sheen := ColorRect.new()
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen.color = Color(1.0, 0.96, 0.86, 0.22)
		sheen_clip.add_child(sheen)
		call_deferred("_play_todays_sheen", sheen_clip, sheen)


func _play_todays_sheen(clip_ctrl: Control, sheen: ColorRect) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(clip_ctrl) or not is_instance_valid(sheen):
		return
	var w := maxf(clip_ctrl.size.x, 320.0)
	var h := maxf(clip_ctrl.size.y, 92.0)
	sheen.size = Vector2(96.0, h)
	sheen.position = Vector2(-96.0, 0.0)
	var tw := sheen.create_tween()
	tw.tween_property(sheen, "position:x", w + 24.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(clip_ctrl):
			clip_ctrl.queue_free()
	)


func _update_header_for_view() -> void:
	var tod := _get_time_of_day_palette(GameState.night_mode)
	var is_phone := UITheme.is_phone_portrait(self)
	_subtitle_label.text = str(tod["greeting"])
	_subtitle_label.visible = false
	_subtitle_label.add_theme_font_size_override("font_size", 12 if is_phone else 14)
	if _view_mode == "gallery":
		_back_to_books_btn.visible = true
		if _active_pack_id == "hero_studio":
			_title_label.text = "Chalkin Studio"
		elif not GameState.get_store_pack_meta(_active_pack_id).is_empty():
			_title_label.text = str(GameState.get_store_pack_meta(_active_pack_id).get("title", "Pack"))
		else:
			_title_label.text = "Chalkin Studio"
		UITheme.apply_serif_title(_title_label, _fit_header_title_size(_title_label.text, 24, 17) if is_phone else 32)
	elif _view_mode == "daily":
		_back_to_books_btn.visible = false
		_title_label.text = "Daily Studio"
		UITheme.apply_serif_title(_title_label, 24 if is_phone else 32)
	elif _view_mode == "create":
		_back_to_books_btn.visible = false
		_title_label.text = "Create Studio"
		UITheme.apply_serif_title(_title_label, 24 if is_phone else 32)
	elif _view_mode == "my_art":
		_back_to_books_btn.visible = false
		_title_label.text = "My Studio"
		UITheme.apply_serif_title(_title_label, 24 if is_phone else 32)
	elif _view_mode == "shop":
		_back_to_books_btn.visible = false
		_title_label.text = "Studio Shop"
		UITheme.apply_serif_title(_title_label, 24 if is_phone else 32)
	else:
		_back_to_books_btn.visible = false
		_title_label.text = "Chalkin"
		UITheme.apply_serif_title(_title_label, 26 if is_phone else 34)
	if _status_chip != null:
		_status_chip.visible = not _status_chip.text.strip_edges().is_empty()
	if _shop_btn != null:
		_shop_btn.visible = false
	if _my_art_btn != null:
		_my_art_btn.visible = false
	if _create_photo_header_btn != null:
		_create_photo_header_btn.visible = false


## Largest font size (max_size down to min_size) at which a pack title fits
## the phone header next to the back, coin and settings buttons.
func _fit_header_title_size(text: String, max_size: int, min_size: int) -> int:
	var font := UITheme.get_serif_font()
	if font == null:
		return max_size
	var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var used := 28.0 + 3.0 * 8.0 + 6.0
	for ctrl in [_back_to_books_btn, _coin_pill, _settings_btn]:
		if ctrl != null:
			used += maxf((ctrl as Control).custom_minimum_size.x, (ctrl as Control).get_combined_minimum_size().x)
	var avail := vp_w - used
	for fs in range(max_size, min_size - 1, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail:
			return fs
	return min_size


func _find_continue_painting_item() -> Dictionary:
	var candidates: Array[Dictionary] = []
	candidates.append_array(AssetCache.list_all_library_canvases())
	candidates.append_array(AssetCache.list_custom_canvases())
	var best_item: Dictionary = {}
	var best_progress := 0.0
	var best_mtime := -1
	var last_dir := GameState.last_canvas_dir
	for item in candidates:
		var cid := str(item.get("id", ""))
		if cid.is_empty():
			continue
		var prog := GameState.get_canvas_completion(cid)
		if prog <= 0.005 or prog >= 0.999:
			continue
		# The painting opened last wins; otherwise the newest save file.
		if not last_dir.is_empty() and str(item.get("dir", "")) == last_dir:
			return {"item": item, "progress": prog}
		var mtime := 0
		for save_mode in ["paint_by_number", "free_expression"]:
			var save_path := GameState.get_save_path(cid, save_mode)
			if FileAccess.file_exists(save_path):
				mtime = maxi(mtime, int(FileAccess.get_modified_time(save_path)))
		if best_item.is_empty() or mtime > best_mtime or (mtime == best_mtime and prog > best_progress):
			best_item = item
			best_progress = prog
			best_mtime = mtime
	if best_item.is_empty():
		return {}
	return {"item": best_item, "progress": best_progress}


func _build_continue_painting_card() -> void:
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	if _continue_painting_card == null:
		_continue_painting_card = PanelContainer.new()
		_continue_painting_card.name = "ContinuePaintingCard"
		_continue_painting_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_child(_continue_painting_card)
		var target_idx := _cards_scroll.get_index()
		vbox.move_child(_continue_painting_card, target_idx)

	for child in _continue_painting_card.get_children():
		_continue_painting_card.remove_child(child)
		child.queue_free()

	if _view_mode != "worlds" or _showing_framed_only:
		_continue_painting_card.visible = false
		return

	var found := _find_continue_painting_item()
	if found.is_empty():
		_continue_painting_card.visible = false
		return

	var item: Dictionary = found["item"]
	var progress: float = float(found["progress"])
	var cid := str(item.get("id", ""))
	var cdir := str(item.get("dir", ""))
	var title_text := str(item.get("title", "Untitled"))
	var pct := clampi(int(round(progress * 100.0)), 1, 99)
	var is_phone := UITheme.is_phone_portrait(self)
	var tokens := GameState.get_tokens()

	if _todays_picture_card != null and is_instance_valid(_todays_picture_card):
		_todays_picture_card.visible = false

	_continue_painting_card.visible = true
	_continue_painting_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_continue_painting_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_continue_painting_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	var dir_copy := cdir
	if not _continue_painting_card.has_meta("wired_click"):
		_continue_painting_card.set_meta("wired_click", true)
		_continue_painting_card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_continue_painting_card.set_meta("press_pos", event.position)
				else:
					var start_v: Variant = _continue_painting_card.get_meta("press_pos", event.position)
					if TapGuard.is_tap() and event.position.distance_to(start_v as Vector2) < 14.0:
						var target_dir := str(_continue_painting_card.get_meta("canvas_dir", ""))
						if not target_dir.is_empty():
							_open_canvas(target_dir)
			elif event is InputEventScreenTouch:
				if event.pressed:
					_continue_painting_card.set_meta("press_pos", event.position)
				else:
					var start_v: Variant = _continue_painting_card.get_meta("press_pos", event.position)
					if TapGuard.is_tap() and event.position.distance_to(start_v as Vector2) < 14.0:
						var target_dir := str(_continue_painting_card.get_meta("canvas_dir", ""))
						if not target_dir.is_empty():
							_open_canvas(target_dir)
		)
	_continue_painting_card.set_meta("canvas_dir", dir_copy)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12 if is_phone else 16)
	margin.add_theme_constant_override("margin_right", 12 if is_phone else 16)
	margin.add_theme_constant_override("margin_top", 10 if is_phone else 12)
	margin.add_theme_constant_override("margin_bottom", 10 if is_phone else 12)
	_continue_painting_card.add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12 if is_phone else 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)

	var thumb_sz := 56 if is_phone else 68
	var thumb_clip := PanelContainer.new()
	thumb_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	thumb_clip.custom_minimum_size = Vector2(thumb_sz, thumb_sz)
	thumb_clip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = tokens["surface_muted"] if tokens.has("surface_muted") else Color(0.9, 0.88, 0.84)
	t_sb.set_corner_radius_all(10)
	thumb_clip.add_theme_stylebox_override("panel", t_sb)
	row.add_child(thumb_clip)

	var user_thumb := "user://thumbs/%s.png" % cid
	var thumb_path := str(item.get("thumb_path", cdir + "/thumb.webp"))
	var tex: Texture2D = null
	if FileAccess.file_exists(user_thumb):
		tex = _load_texture(user_thumb)
	if tex == null:
		tex = _load_texture(thumb_path)
	var thumb_rect := TextureRect.new()
	thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_rect.texture = tex
	thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_rect.custom_minimum_size = Vector2(thumb_sz, thumb_sz)
	thumb_clip.add_child(thumb_rect)

	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)

	var eyebrow := Label.new()
	eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eyebrow.text = "CONTINUE PAINTING"
	eyebrow.add_theme_font_size_override("font_size", 10 if is_phone else 11)
	eyebrow.add_theme_color_override("font_color", tokens.get("accent", Color("#5B8A78")))
	info.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = title_text
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_serif_title(title_lbl, 16 if is_phone else 19)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	info.add_child(title_lbl)

	var prog_lbl := Label.new()
	prog_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_lbl.text = "%d%% painted" % pct
	prog_lbl.add_theme_font_size_override("font_size", 11 if is_phone else 12)
	prog_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	info.add_child(prog_lbl)

	var bar_bg := Panel.new()
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.custom_minimum_size = Vector2(0, 4)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(tokens["text_muted"].r, tokens["text_muted"].g, tokens["text_muted"].b, 0.22)
	bg_sb.set_corner_radius_all(2)
	bar_bg.add_theme_stylebox_override("panel", bg_sb)
	info.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_fill.color = tokens.get("accent", Color("#5B8A78"))
	bar_fill.anchor_left = 0.0
	bar_fill.anchor_top = 0.0
	bar_fill.anchor_bottom = 1.0
	bar_fill.anchor_right = clampf(progress, 0.02, 1.0)
	bar_fill.offset_left = 0.0
	bar_fill.offset_top = 0.0
	bar_fill.offset_right = 0.0
	bar_fill.offset_bottom = 0.0
	bar_bg.add_child(bar_fill)

	var resume_btn := Button.new()
	resume_btn.name = "ContinueResumeButton"
	resume_btn.text = "Resume"
	resume_btn.custom_minimum_size = Vector2(82 if is_phone else 96, UITheme.MIN_TAP)
	resume_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_pill_button(resume_btn, tokens, true, 19)
	UITheme.attach_button_feedback(resume_btn, false, true)
	resume_btn.pressed.connect(func() -> void:
		_open_canvas(dir_copy)
	)
	row.add_child(resume_btn)


func _make_library_package_card(
	pack_id: String,
	title_text: String,
	accent: Color,
	canvases: Array,
	cover_paths: Array[String],
	subtitle_override: String,
	tokens: Dictionary,
	on_tap: Callable,
	deferred_covers: Variant = null
) -> PanelContainer:
	var is_phone := UITheme.is_phone_portrait(self)
	var card := PanelContainer.new()
	card.name = "LibraryPackCard_" + pack_id
	card.set_meta("pack_title", title_text)
	# Two to a row on a phone: one cover, and the count under the name.
	var two_up := is_phone and _packs_two_up
	var pad := 10 if two_up else (14 if is_phone else 18)
	var max_covers := 1 if two_up else 3
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				card.set_meta("press_pos", event.position)
			else:
				var start_v: Variant = card.get_meta("press_pos", event.position)
				if TapGuard.is_tap() and event.position.distance_to(start_v as Vector2) < 14.0:
					on_tap.call()
		elif event is InputEventScreenTouch:
			if event.pressed:
				card.set_meta("press_pos", event.position)
			else:
				var start_v: Variant = card.get_meta("press_pos", event.position)
				if TapGuard.is_tap() and event.position.distance_to(start_v as Vector2) < 14.0:
					on_tap.call()
	)

	var pm := MarginContainer.new()
	pm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pm.add_theme_constant_override("margin_left", pad)
	pm.add_theme_constant_override("margin_right", pad)
	pm.add_theme_constant_override("margin_top", mini(pad, 16))
	pm.add_theme_constant_override("margin_bottom", mini(pad, 16))
	card.add_child(pm)

	var pv := VBoxContainer.new()
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_constant_override("separation", 8 if two_up else (10 if is_phone else 12))
	pm.add_child(pv)

	var banner_clip := PanelContainer.new()
	banner_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	banner_clip.custom_minimum_size = Vector2(0, 116 if is_phone else 130)
	banner_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = accent.lerp(tokens["surface"], 0.25)
	b_style.set_corner_radius_all(12)
	banner_clip.add_theme_stylebox_override("panel", b_style)
	pv.add_child(banner_clip)

	var triptych := HBoxContainer.new()
	triptych.mouse_filter = Control.MOUSE_FILTER_IGNORE
	triptych.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	triptych.size_flags_vertical = Control.SIZE_EXPAND_FILL
	triptych.add_theme_constant_override("separation", 3)
	banner_clip.add_child(triptych)

	if not cover_paths.is_empty():
		for ci in range(mini(max_covers, cover_paths.size())):
			var slot := TextureRect.new()
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.texture = _load_texture(cover_paths[ci])
			slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			triptych.add_child(slot)
	elif canvases.size() > 0:
		for ci in range(mini(max_covers, canvases.size())):
			var c_entry: Dictionary = canvases[ci]
			var c_dir := str(c_entry.get("dir", ""))
			var c_thumb := str(c_entry.get("thumb_path", c_dir + "/thumb.webp"))
			var slot := TextureRect.new()
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if deferred_covers != null and not _tex_cache.has(c_thumb):
				deferred_covers.append({"slot": slot, "thumb_path": c_thumb, "dir": c_dir})
			else:
				slot.texture = _load_pack_cover(c_thumb, c_dir)
			slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			triptych.add_child(slot)

	var text_row := BoxContainer.new()
	text_row.vertical = two_up
	text_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_row.alignment = BoxContainer.ALIGNMENT_CENTER
	text_row.add_theme_constant_override("separation", 1 if two_up else 8)
	pv.add_child(text_row)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = title_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_serif_title(title_lbl, 14 if two_up else (18 if is_phone else 21))
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	text_row.add_child(title_lbl)

	var total := canvases.size()
	var completed := 0
	for c_item in canvases:
		var cid := str((c_item as Dictionary).get("id", ""))
		if not cid.is_empty() and GameState.get_canvas_completion(cid) >= 0.999:
			completed += 1

	var count_lbl := Label.new()
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not subtitle_override.is_empty():
		count_lbl.text = subtitle_override
	elif completed > 0:
		count_lbl.text = "%d / %d painted" % [completed, total]
	else:
		count_lbl.text = "%d paintings" % total
	count_lbl.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	count_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	text_row.add_child(count_lbl)

	if completed > 0 and total > 0:
		var bar_bg := Panel.new()
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.custom_minimum_size = Vector2(0, 4)
		bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(tokens["text_muted"].r, tokens["text_muted"].g, tokens["text_muted"].b, 0.20)
		bg_sb.set_corner_radius_all(2)
		bar_bg.add_theme_stylebox_override("panel", bg_sb)
		pv.add_child(bar_bg)

		var bar_fill := ColorRect.new()
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_fill.color = accent
		bar_fill.anchor_left = 0.0
		bar_fill.anchor_top = 0.0
		bar_fill.anchor_bottom = 1.0
		bar_fill.anchor_right = clampf(float(completed) / float(total), 0.03, 1.0)
		bar_fill.offset_left = 0.0
		bar_fill.offset_top = 0.0
		bar_fill.offset_right = 0.0
		bar_fill.offset_bottom = 0.0
		bar_bg.add_child(bar_fill)

	return card


## Owned packs that have paintings: the ones being painted first, then shop order.
func _library_packs_in_order() -> Array[Dictionary]:
	var started: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		if pid.is_empty() or not GameState.has_store_pack(pid):
			continue
		var canvases := AssetCache.list_store_pack_canvases(pid)
		if canvases.is_empty():
			continue
		var touched := false
		var unfinished := false
		for c in canvases:
			var done := GameState.get_canvas_completion(str((c as Dictionary).get("id", "")))
			touched = touched or done > 0.0
			unfinished = unfinished or done < 0.999
		if touched and unfinished:
			started.append(pack)
		else:
			others.append(pack)
	started.append_array(others)
	return started


func _build_world_books() -> void:
	_view_build_gen += 1
	var build_gen := _view_build_gen
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	_world_books_empty = false
	_build_continue_painting_card()
	if _todays_picture_card != null and is_instance_valid(_todays_picture_card) and (_active_category != "All" or _showing_framed_only or _home_browse_mode == "packages"):
		_todays_picture_card.visible = false

	var tokens := GameState.get_tokens()
	if _home_browse_mode == "packages" and not _showing_framed_only:
		var empty_covers: Array[String] = []
		var hero_canvases := AssetCache.list_hero_canvases()
		var owned_packs := _library_packs_in_order()
		_packs_two_up = owned_packs.size() >= 3
		_cards_grid.add_child(_make_library_package_card(
			"hero_studio",
			"Chalkin Studio",
			Color("#5B8A78"),
			hero_canvases,
			empty_covers,
			"",
			tokens,
			func() -> void:
				_open_world_book("hero_studio")
		))
		# The first screenful loads right away; later covers stream in so a big
		# collection does not freeze the first frame.
		var is_headless := DisplayServer.get_name() == "headless"
		var deferred_covers: Array[Dictionary] = []
		for pack in owned_packs:
			var pid := str(pack.get("id", ""))
			var p_canvases := AssetCache.list_store_pack_canvases(pid)
			var load_now := is_headless or _cards_grid.get_child_count() < (8 if _packs_two_up else 6)
			var p_title := str(pack.get("title", pid))
			var p_accent := Color(str(pack.get("accent_hex", "#5B8A78")))
			var pid_copy := pid
			_cards_grid.add_child(_make_library_package_card(
				pid,
				p_title,
				p_accent,
				p_canvases,
				empty_covers,
				"",
				tokens,
				func() -> void:
					_open_world_book(pid_copy),
				null if load_now else deferred_covers
			))
		if not deferred_covers.is_empty():
			_load_pack_covers_async(build_gen, deferred_covers)
		var teaser := _make_more_worlds_card(tokens)
		if teaser != null:
			_cards_grid.add_child(teaser)
		_animate_cards_stagger()
		return

	var newly_id := GameState.newly_completed_canvas_id
	_painting_items.clear()
	_painting_items_built = 0
	_painting_newly_id = newly_id
	for item in AssetCache.list_all_library_canvases():
		var cid := str(item.get("id", ""))
		var is_completed := GameState.get_canvas_completion(cid) >= 0.999
		if _showing_framed_only:
			if not is_completed:
				continue
		else:
			if _active_category != "All" and str(item.get("category", "")) != _active_category:
				continue
			if GameState.hide_completed_canvases and is_completed and cid != newly_id:
				continue
		_painting_items.append(item)
	# Every painting gets a slot, so the list has its full length; only the first cards
	# are built now and the rest as the player scrolls near them.
	_painting_slots.clear()
	_update_grid_columns()
	var slot_style := UITheme.make_paper_card(tokens, 16)
	for i in range(_painting_items.size()):
		var slot := _make_painting_slot(slot_style)
		_painting_slots.append(slot)
		_cards_grid.add_child(slot)
	var first: Array[int] = []
	first.assign(range(mini(PAINTING_CARDS_FIRST, _painting_items.size()) if lazy_painting_cards else _painting_items.size()))
	_build_painting_cards(first)
	_on_cards_scroll_moved()
	if not newly_id.is_empty():
		GameState.newly_completed_canvas_id = ""
	if _painting_items.is_empty():
		_world_books_empty = true
		_cards_grid.columns = 1
		if _showing_framed_only:
			_cards_grid.add_child(_make_framed_empty_card(tokens))
		elif GameState.hide_completed_canvases:
			_cards_grid.add_child(_make_all_completed_empty_card(tokens))
		else:
			_world_books_empty = false
	_animate_cards_stagger()


## Builds the painting cards at these list positions, each in place of its slot.
func _build_painting_cards(indices: Array[int]) -> void:
	var tokens := GameState.get_tokens()
	var tier2_unlocked := GameState.is_tier2_recommended_unlocked()
	var is_headless := DisplayServer.get_name() == "headless"
	var deferred_items: Array[Dictionary] = []
	for card_idx in indices:
		var slot := _painting_slots[card_idx]
		if slot == null:
			continue
		_painting_slots[card_idx] = null
		var item := _painting_items[card_idx]
		var cid := str(item.get("id", ""))
		var progress := GameState.get_canvas_completion(cid)
		var is_completed := progress >= 0.999
		var thumb_path := str(item.get("thumb_path", str(item.get("dir", "")) + "/thumb.webp"))
		var user_thumb_path := "user://thumbs/%s.png" % cid
		var tex: Texture2D = null
		var should_load_sync := is_headless or card_idx < 12 or _tex_cache.has(thumb_path)
		if should_load_sync:
			if is_completed and _use_user_thumb(user_thumb_path, thumb_path):
				tex = _load_texture(user_thumb_path)
			if tex == null:
				tex = _load_texture(thumb_path)
		var card := AtlasCard.new()
		_cards_grid.add_child(card)
		_cards_grid.move_child(card, slot.get_index())
		card.setup(
			item,
			tex,
			_paper_grain_tex,
			_reveal_shader,
			progress,
			tier2_unlocked,
			cid == _painting_newly_id and progress > 0.0,
			tokens,
			GameState.reduced_motion,
			card_idx,
			false,
			0
		)
		card.custom_minimum_size = slot.custom_minimum_size
		_cards_grid.remove_child(slot)
		slot.queue_free()
		card.open_requested.connect(_open_canvas)
		if not should_load_sync:
			deferred_items.append({
				"card": card,
				"is_completed": is_completed,
				"user_thumb": user_thumb_path,
				"thumb_path": thumb_path,
			})
		_painting_items_built += 1
	if not deferred_items.is_empty():
		_load_world_book_textures_async(_view_build_gen, deferred_items)


## Holds a painting's place, at the size its card will have, so the list has its full
## length from the start.
func _make_painting_slot(style: StyleBox) -> Panel:
	var slot := Panel.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.add_theme_stylebox_override("panel", style)
	slot.custom_minimum_size = AtlasCard.hero_card_size(_painting_card_width(), UITheme.is_phone_portrait(self))
	slot.resized.connect(func() -> void:
		var want := AtlasCard.hero_card_size(slot.size.x, UITheme.is_phone_portrait(self))
		if absf(slot.custom_minimum_size.y - want.y) > 8.0:
			slot.set_deferred("custom_minimum_size", want)
	)
	return slot


func _painting_card_width() -> float:
	var cols := maxi(1, _cards_grid.columns)
	var sep := float(_cards_grid.get_theme_constant("h_separation"))
	return (_cards_grid.size.x - sep * float(cols - 1)) / float(cols)


func _on_cards_scroll_moved(_unused: Variant = null) -> void:
	if _painting_fill_queued or _missing_painting_cards().is_empty():
		return
	_painting_fill_queued = true
	_fill_painting_cards()


## Builds a few cards per frame around the visible part of the list, nearest first.
## Waits while the list flies past, so a long jump only builds where it lands.
func _fill_painting_cards() -> void:
	var last_pos := _cards_scroll.get_v_scroll_bar().value
	while true:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var bar := _cards_scroll.get_v_scroll_bar()
		var moved := absf(bar.value - last_pos)
		last_pos = bar.value
		var missing := _missing_painting_cards()
		if missing.is_empty():
			break
		if moved > bar.page * 0.2:
			continue
		_build_painting_cards(missing.slice(0, PAINTING_CARDS_PER_FRAME))
	_painting_fill_queued = false


func _missing_painting_cards() -> Array[int]:
	var missing: Array[int] = []
	if _view_mode != "worlds" or (_home_browse_mode == "packages" and not _showing_framed_only):
		return missing
	if _painting_items_built >= _painting_items.size() or _cards_grid.get_child_count() == 0:
		return missing
	var bar := _cards_scroll.get_v_scroll_bar()
	var pitch := (_cards_grid.get_child(0) as Control).size.y + float(_cards_grid.get_theme_constant("v_separation"))
	if bar.page <= 0.0 or pitch < 60.0:
		return missing
	var cols := maxi(1, _cards_grid.columns)
	var top_row := int(bar.value / pitch)
	var rows := int(ceilf(bar.page / pitch)) + 1
	var ahead: Array[int] = []
	for row in range(top_row - rows, top_row + rows * 2 + 1):
		for idx in range(maxi(0, row * cols), mini(_painting_slots.size(), (row + 1) * cols)):
			if _painting_slots[idx] != null:
				if row >= top_row and row < top_row + rows:
					missing.append(idx)
				else:
					ahead.append(idx)
	missing.append_array(ahead)
	return missing


## The bubble on the scroll handle: the pack name, or which painting this is.
func _scroll_place_label() -> String:
	if _view_mode != "worlds" or _world_books_empty or _scroll_handle == null:
		return ""
	var at := _scroll_handle.progress()
	if _home_browse_mode != "packages" or _showing_framed_only:
		var total := _painting_items.size()
		return "%d / %d" % [1 + roundi(at * float(total - 1)), total]
	var look_y := _cards_scroll.global_position.y + _cards_scroll.size.y * at
	var found := ""
	for child in _cards_grid.get_children():
		var card := child as Control
		if card == null or not card.has_meta("pack_title"):
			continue
		if card.global_position.y > look_y and not found.is_empty():
			break
		if card.global_position.x < _cards_scroll.global_position.x + 40.0:
			found = str(card.get_meta("pack_title"))
	return found


## Tapping the title (or the space above the list) goes back to the top.
func _on_margin_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or mb.pressed or not TapGuard.is_tap():
		return
	var header := $Margin/VBox/Header as Control
	if (_margin.get_global_transform_with_canvas() * mb.position).y <= header.get_global_rect().end.y:
		SmoothScroll.attach(_cards_scroll).scroll_to(0.0)


## First run (only the free package owned): a quiet card with art from the
## Shop's packs, so the Library is not a lone card on an empty page. Opens the
## Shop. Returns null once the player owns any store pack or the Shop is empty.
func _make_more_worlds_card(tokens: Dictionary) -> PanelContainer:
	if GameState.has_studio_pass():
		return null
	for pack in GameState.get_store_painting_packs():
		if GameState.has_store_pack(str(pack.get("id", ""))):
			return null
	var unowned := GameState.get_unowned_store_packs()
	if unowned.is_empty():
		return null
	var covers: Array[String] = []
	for pack in unowned:
		var pcs := AssetCache.list_store_pack_canvases(str(pack.get("id", "")))
		if not pcs.is_empty():
			covers.append(str((pcs[0] as Dictionary).get("thumb_path", "")))
		if covers.size() >= 3:
			break
	var sub := "%d %s in the Shop" % [unowned.size(), "pack" if unowned.size() == 1 else "packs"]
	var card := _make_library_package_card("more_worlds", "More Worlds", Color("#5B8A78"), [], covers, sub, tokens,
		func() -> void:
			_on_studio_tab_pressed("shop")
	)
	card.name = "LibraryMoreWorldsCard"
	return card


## A finished shipped painting ends on its full art, so its card shows that art,
## not the flat colour copy saved while painting. Photo paintings keep their copy.
func _use_user_thumb(user_thumb: String, shipped_path: String) -> bool:
	return not shipped_path.begins_with("res://") and FileAccess.file_exists(user_thumb)


func _load_pack_cover(thumb_path: String, canvas_dir: String) -> Texture2D:
	var tex := _load_texture(thumb_path)
	return tex if tex != null else _load_texture(canvas_dir + "/art_color.webp")


func _load_pack_covers_async(build_gen: int, deferred: Array[Dictionary]) -> void:
	for i in range(deferred.size()):
		if i % 6 == 0:
			await get_tree().process_frame
			if not is_inside_tree() or _view_build_gen != build_gen:
				return
		var slot: Variant = deferred[i]["slot"]
		if is_instance_valid(slot):
			(slot as TextureRect).texture = _load_pack_cover(str(deferred[i]["thumb_path"]), str(deferred[i]["dir"]))


func _load_world_book_textures_async(build_gen: int, deferred_items: Array[Dictionary]) -> void:
	for i in range(0, deferred_items.size(), 6):
		if not is_inside_tree() or _view_build_gen != build_gen:
			return
		await get_tree().process_frame
		if not is_inside_tree() or _view_build_gen != build_gen:
			return
		var end_idx := mini(i + 6, deferred_items.size())
		for j in range(i, end_idx):
			if not is_inside_tree() or _view_build_gen != build_gen:
				return
			var entry: Dictionary = deferred_items[j]
			var card: AtlasCard = entry.get("card") as AtlasCard
			if not is_instance_valid(card):
				continue
			var tex: Texture2D = null
			var user_thumb := str(entry.get("user_thumb", ""))
			if bool(entry.get("is_completed", false)) and _use_user_thumb(user_thumb, str(entry.get("thumb_path", ""))):
				tex = _load_texture(user_thumb)
			if tex == null:
				tex = _load_texture(str(entry.get("thumb_path", "")))
			if is_instance_valid(card) and tex != null:
				card.set_thumb_texture(tex)


func _make_framed_empty_card(tokens: Dictionary) -> PanelContainer:
	var is_phone := UITheme.is_phone_portrait(self)
	var card := PanelContainer.new()
	card.name = "FramedEmptyState"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 220 if is_phone else 260)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))

	var margin := MarginContainer.new()
	var m_h := 20 if is_phone else 32
	var m_v := 24 if is_phone else 40
	margin.add_theme_constant_override("margin_left", m_h)
	margin.add_theme_constant_override("margin_right", m_h)
	margin.add_theme_constant_override("margin_top", m_v)
	margin.add_theme_constant_override("margin_bottom", m_v)
	card.add_child(margin)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var title := Label.new()
	title.text = "No Framed Paintings Yet"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title, 22 if is_phone else 26)
	title.add_theme_color_override("font_color", tokens["text"])
	v.add_child(title)

	var body := Label.new()
	body.text = "Finish any painting in the library and it will be framed and displayed here."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14 if is_phone else 16)
	body.add_theme_color_override("font_color", tokens["text_muted"])
	v.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	var browse_btn := Button.new()
	browse_btn.text = "Browse Library"
	browse_btn.custom_minimum_size = Vector2(160, 46 if is_phone else 44)
	browse_btn.focus_mode = Control.FOCUS_NONE
	browse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_pill_button(browse_btn, tokens, true, 21)
	UITheme.attach_button_feedback(browse_btn)
	browse_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_showing_framed_only = false
		_active_category = "All"
		_update_category_bar_theme()
		_build_world_books()
		_update_grid_columns()
	)
	btn_row.add_child(browse_btn)
	return card


func _make_all_completed_empty_card(tokens: Dictionary) -> PanelContainer:
	var is_phone := UITheme.is_phone_portrait(self)
	var card := PanelContainer.new()
	card.name = "AllCompletedEmptyState"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 220 if is_phone else 260)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))

	var margin := MarginContainer.new()
	var m_h := 20 if is_phone else 32
	var m_v := 24 if is_phone else 40
	margin.add_theme_constant_override("margin_left", m_h)
	margin.add_theme_constant_override("margin_right", m_h)
	margin.add_theme_constant_override("margin_top", m_v)
	margin.add_theme_constant_override("margin_bottom", m_v)
	card.add_child(margin)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var title := Label.new()
	title.text = "All Caught Up!" if _active_category == "All" else ("All %s Paintings Framed!" % _active_category)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title, 22 if is_phone else 26)
	title.add_theme_color_override("font_color", tokens["text"])
	v.add_child(title)

	var body := Label.new()
	body.text = "You've framed every painting here. Completed canvases are currently hidden."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14 if is_phone else 16)
	body.add_theme_color_override("font_color", tokens["text_muted"])
	v.add_child(body)

	var btn_row: BoxContainer = VBoxContainer.new() if is_phone else HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	var view_framed_btn := Button.new()
	view_framed_btn.text = "View Framed"
	view_framed_btn.custom_minimum_size = Vector2(0 if is_phone else 150, 46 if is_phone else 44)
	if is_phone:
		view_framed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_framed_btn.focus_mode = Control.FOCUS_NONE
	view_framed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_pill_button(view_framed_btn, tokens, true, 21)
	UITheme.attach_button_feedback(view_framed_btn)
	view_framed_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_showing_framed_only = true
		_update_category_bar_theme()
		_build_world_books()
		_update_grid_columns()
	)
	btn_row.add_child(view_framed_btn)

	var show_btn := Button.new()
	show_btn.text = "Show Completed"
	show_btn.custom_minimum_size = Vector2(0 if is_phone else 160, 46 if is_phone else 44)
	if is_phone:
		show_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_btn.focus_mode = Control.FOCUS_NONE
	show_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_pill_button(show_btn, tokens, false, 21)
	UITheme.attach_button_feedback(show_btn)
	show_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		GameState.hide_completed_canvases = false
	)
	btn_row.add_child(show_btn)
	return card


func _make_world_book_card(pack_id: String, tokens: Dictionary, _order_idx: int) -> PanelContainer:
	var store_meta := GameState.get_store_pack_meta(pack_id)
	var book_title := str(store_meta.get("title", pack_id))
	var book_accent: Color = store_meta.get("accent", tokens.get("accent", Color("#5B8A78")))
	var thumb_id := str(store_meta.get("thumb_id", ""))
	var canvases := AssetCache.list_atlas_canvases(pack_id)
	var done_count := 0
	for item in canvases:
		if GameState.get_canvas_completion(str(item.get("id", ""))) >= 0.999:
			done_count += 1

	var subtitle_text := "%d Pictures" % canvases.size()
	if done_count > 0 and not canvases.is_empty():
		subtitle_text = "%d of %d Done" % [done_count, canvases.size()]

	var is_phone := UITheme.is_phone_portrait(self)
	var card := PanelContainer.new()
	card.name = "WorldBook_%s" % pack_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 340) if is_phone else Vector2(280, 410)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var card_style := UITheme.make_paper_card(tokens, 14)
	card_style.border_color = book_accent.lerp(tokens.get("border", Color("#D9CEBE")), 0.45)
	card_style.border_width_left = 10
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 2
	card_style.shadow_color = Color(0.20, 0.15, 0.10, 0.14)
	card_style.shadow_size = 14
	card_style.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", card_style)
	card.resized.connect(func(): card.pivot_offset = card.size * 0.5)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var book_pad := 16 if is_phone else 20
	margin.add_theme_constant_override("margin_left", book_pad)
	margin.add_theme_constant_override("margin_right", book_pad)
	margin.add_theme_constant_override("margin_top", book_pad)
	margin.add_theme_constant_override("margin_bottom", book_pad)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10 if is_phone else 12)
	margin.add_child(vbox)

	# Artwork folio preview
	var mat_frame := PanelContainer.new()
	mat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_frame.clip_contents = true
	mat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mat_frame.custom_minimum_size = Vector2(0, 180) if is_phone else Vector2(210, 220)
	var mat_style := StyleBoxFlat.new()
	var surface_alt: Color = tokens.get("surface_alt", Color("#EFE8DA"))
	mat_style.bg_color = Color(surface_alt.r, surface_alt.g, surface_alt.b, 0.45)
	mat_style.border_color = Color(book_accent.r, book_accent.g, book_accent.b, 0.42)
	mat_style.set_border_width_all(1)
	mat_style.set_corner_radius_all(8)
	mat_style.content_margin_left = 0
	mat_style.content_margin_right = 0
	mat_style.content_margin_top = 0
	mat_style.content_margin_bottom = 0
	mat_frame.add_theme_stylebox_override("panel", mat_style)
	vbox.add_child(mat_frame)

	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var cover_path := str(store_meta.get("cover_path", ""))
	var tex: Texture2D = _load_texture(cover_path) if not cover_path.is_empty() else null
	if tex == null:
		var thumb_dir := AssetCache.get_canvas_dir(pack_id, thumb_id)
		tex = _load_texture(thumb_dir + "/thumb.webp")
	if tex != null:
		thumb.texture = tex
	mat_frame.add_child(thumb)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = book_title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.custom_minimum_size = Vector2(0, 0 if is_phone else 72)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UITheme.apply_serif_title(title_lbl, 22 if is_phone else 26)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.text = subtitle_text
	sub_lbl.add_theme_font_size_override("font_size", 14 if is_phone else 16)
	sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(sub_lbl)

	var open_btn := Button.new()
	open_btn.text = "Open Book"
	open_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 48)
	UITheme.apply_pill_button(open_btn, tokens, true, 22)
	UITheme.mark_nav_silent(open_btn)
	open_btn.pressed.connect(func(): _open_world_book(pack_id))
	vbox.add_child(open_btn)

	card.set_meta("_press_pos", Vector2(-1.0, -1.0))
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					card.set_meta("_press_pos", mb.global_position)
					UITheme.pulse_scale(card, 0.985, 0.1)
				else:
					var start_pos: Vector2 = card.get_meta("_press_pos", Vector2(-1.0, -1.0))
					card.set_meta("_press_pos", Vector2(-1.0, -1.0))
					if TapGuard.is_tap() and start_pos.x >= 0.0 and mb.global_position.distance_to(start_pos) <= 14.0:
						card.accept_event()
						_open_world_book(pack_id)
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			var global_pos := card.get_global_transform_with_canvas() * st.position
			if st.pressed:
				card.set_meta("_press_pos", global_pos)
				UITheme.pulse_scale(card, 0.985, 0.1)
			else:
				var start_pos: Vector2 = card.get_meta("_press_pos", Vector2(-1.0, -1.0))
				card.set_meta("_press_pos", Vector2(-1.0, -1.0))
				if TapGuard.is_tap() and start_pos.x >= 0.0 and global_pos.distance_to(start_pos) <= 18.0:
					card.accept_event()
					_open_world_book(pack_id)
	)

	return card


func _open_world_book(pack_id: String) -> void:
	if _transitioning_view:
		return
	if _view_mode != "gallery":
		_pack_return = {"view_mode": _view_mode, "scroll": _cards_scroll.scroll_vertical}
	_active_pack_id = pack_id
	GameState.last_home_pack_id = pack_id
	_view_mode = "gallery"
	AudioManager.set_world_biome(pack_id)
	await _animate_view_switch(-1.0)


func _on_back_to_books_pressed() -> void:
	if _transitioning_view:
		return
	# Out of a pack, go back to where the player came from (Home, Shop...) at the same spot.
	var from: Dictionary = _pack_return if _view_mode == "gallery" else {}
	_pack_return = {}
	GameState.last_home_pack_id = ""
	_view_mode = str(from.get("view_mode", "worlds"))
	await _animate_view_switch(1.0, int(from.get("scroll", 0)))


func _on_my_art_pressed() -> void:
	if _transitioning_view or _view_mode == "my_art":
		return
	_view_mode = "my_art"
	await _animate_view_switch(-1.0)


func _on_shop_pressed() -> void:
	if _transitioning_view or _view_mode == "shop":
		return
	_view_mode = "shop"
	await _animate_view_switch(-1.0)


func _make_coin_dot_icon() -> ImageTexture:
	if _coin_dot_icon != null:
		return _coin_dot_icon
	var img := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(6.5, 6.5)
	var gold := Color("#E5B54F")
	var rim := Color("#B88422")
	for y in range(14):
		for x in range(14):
			var d := Vector2(x, y).distance_to(center)
			if d <= 4.6:
				img.set_pixel(x, y, gold)
			elif d <= 6.0:
				img.set_pixel(x, y, rim)
	_coin_dot_icon = ImageTexture.create_from_image(img)
	return _coin_dot_icon


func _update_coin_pill() -> void:
	if _coin_pill == null:
		return
	_coin_pill.icon = _make_coin_dot_icon()
	_coin_pill.tooltip_text = "Studio Coins — Tap to open Shop"
	if _displayed_coins < 0 or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		if _coin_roll_tween != null and _coin_roll_tween.is_valid():
			_coin_roll_tween.kill()
		_coin_roll_tween = null
		_displayed_coins = GameState.coins
		_coin_target_coins = GameState.coins
		_coin_pill.text = str(_displayed_coins)
		return
	if _coin_roll_tween != null and _coin_roll_tween.is_valid() and _coin_target_coins == GameState.coins:
		return
	if GameState.coins != _displayed_coins:
		if _coin_roll_tween != null and _coin_roll_tween.is_valid():
			_coin_roll_tween.kill()
		var start_val := _displayed_coins
		var end_val := GameState.coins
		_coin_target_coins = end_val
		_coin_roll_tween = create_tween()
		_coin_roll_tween.set_trans(Tween.TRANS_CUBIC)
		_coin_roll_tween.set_ease(Tween.EASE_OUT)
		_coin_roll_tween.tween_method(func(v: float) -> void:
			_displayed_coins = int(round(v))
			if is_instance_valid(_coin_pill):
				_coin_pill.text = str(_displayed_coins)
		, float(start_val), float(end_val), 0.38)
		UITheme.pulse_scale(_coin_pill, 1.06, 0.22)
	else:
		if _coin_roll_tween != null and _coin_roll_tween.is_valid():
			_coin_roll_tween.kill()
		_coin_roll_tween = null
		_coin_target_coins = _displayed_coins
		_coin_pill.text = str(_displayed_coins)


func _build_shop() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	var root_vbox := VBoxContainer.new()
	root_vbox.name = "ShopContainer"
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 24)
	_cards_grid.add_child(root_vbox)

	# Section -2: welcome gift card (until the free pack is claimed)
	if _welcome_gift != null and _welcome_gift.should_show_card():
		root_vbox.add_child(_welcome_gift.make_card(tokens, UITheme.is_phone_portrait(self)))
	# Launch offer: an earned free pick that is still waiting
	if _launch_offer != null and _launch_offer.should_show_pick_card():
		root_vbox.add_child(_launch_offer.make_pick_card(tokens, UITheme.is_phone_portrait(self)))

	# Section -1: Studio Pass Hero Card (100% Ad-Free Lifetime Bundle)
	var pass_owned := GameState.has_studio_pass()
	var pass_card := PanelContainer.new()
	pass_card.name = "StudioPassHeroCard"
	pass_card.mouse_filter = Control.MOUSE_FILTER_PASS
	pass_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pass_sb := UITheme.make_paper_card(tokens, 20)
	pass_sb.bg_color = Color(0.985, 0.955, 0.895) if not GameState.night_mode else Color(0.24, 0.20, 0.15)
	pass_sb.border_color = Color("#C99E4C") if not GameState.night_mode else Color("#D8AE5C")
	pass_sb.set_border_width_all(2)
	pass_card.add_theme_stylebox_override("panel", pass_sb)
	root_vbox.add_child(pass_card)

	var is_phone := UITheme.is_phone_portrait(self)
	var pass_margin := MarginContainer.new()
	pass_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pass_pad_h := 16 if is_phone else 24
	var pass_pad_v := 16 if is_phone else 22
	pass_margin.add_theme_constant_override("margin_left", pass_pad_h)
	pass_margin.add_theme_constant_override("margin_right", pass_pad_h)
	pass_margin.add_theme_constant_override("margin_top", pass_pad_v)
	pass_margin.add_theme_constant_override("margin_bottom", pass_pad_v)
	pass_card.add_child(pass_margin)

	var pass_layout: BoxContainer = VBoxContainer.new() if size.x < 640.0 else HBoxContainer.new()
	pass_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_layout.add_theme_constant_override("separation", 14 if is_phone else (16 if size.x < 640.0 else 20))
	pass_margin.add_child(pass_layout)

	var pass_vb := VBoxContainer.new()
	pass_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pass_vb.add_theme_constant_override("separation", 6)
	pass_layout.add_child(pass_vb)

	var pass_eyebrow := Label.new()
	pass_eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_eyebrow.text = "ACTIVE · LIFETIME MEMBER" if pass_owned else "LIFETIME PASS · ONE-TIME PURCHASE"
	pass_eyebrow.add_theme_font_size_override("font_size", 11 if is_phone else 12)
	pass_eyebrow.add_theme_color_override("font_color", Color("#9E7428") if not GameState.night_mode else Color("#E4BC6B"))
	pass_vb.add_child(pass_eyebrow)

	var pass_title_row := HFlowContainer.new()
	pass_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pass_title_row.add_theme_constant_override("h_separation", 10)
	pass_title_row.add_theme_constant_override("v_separation", 6)
	pass_vb.add_child(pass_title_row)

	var pass_title := Label.new()
	pass_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_title.text = "Chalkin Studio Pass"
	UITheme.apply_serif_title(pass_title, 22 if is_phone else 26)
	pass_title.add_theme_color_override("font_color", tokens["text"])
	pass_title_row.add_child(pass_title)

	if not pass_owned:
		var value_pill := PanelContainer.new()
		value_pill.name = "StudioPassValueBadge"
		value_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vp_sb := StyleBoxFlat.new()
		if GameState.night_mode:
			vp_sb.bg_color = Color(0.85, 0.68, 0.36, 0.22)
			vp_sb.border_color = Color("#D8AE5C")
		else:
			vp_sb.bg_color = Color("#F3E2B8")
			vp_sb.border_color = Color("#C99E4C")
		vp_sb.set_border_width_all(1)
		vp_sb.set_corner_radius_all(12)
		vp_sb.content_margin_left = 10
		vp_sb.content_margin_right = 10
		vp_sb.content_margin_top = 4
		vp_sb.content_margin_bottom = 4
		value_pill.add_theme_stylebox_override("panel", vp_sb)
		pass_title_row.add_child(value_pill)

		var value_lbl := Label.new()
		value_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value_lbl.text = GameState.get_studio_pass_value_label()
		value_lbl.add_theme_font_size_override("font_size", 12)
		value_lbl.add_theme_color_override("font_color", Color("#F0CD82") if GameState.night_mode else Color("#7A5410"))
		value_pill.add_child(value_lbl)

	var sp_pack_count := GameState.STORE_PAINTING_PACKS.size()
	var sp_painting_total := 0
	for _sp in GameState.STORE_PAINTING_PACKS:
		sp_painting_total += int(_sp.get("expected_count", 0))
	var pass_desc := Label.new()
	pass_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pass_line := "All %d packs (%d paintings), unlimited Create from Photo, and 6 daily free hints." if GameState.studio_pass_owned else "Unlock all %d packs (%d paintings), unlimited Create from Photo, and 6 daily free hints."
	pass_desc.text = pass_line % [sp_pack_count, sp_painting_total]
	pass_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pass_desc.add_theme_font_size_override("font_size", 13 if is_phone else 14)
	pass_desc.add_theme_color_override("font_color", tokens["text_muted"])
	pass_vb.add_child(pass_desc)

	var pass_btn := Button.new()
	pass_btn.name = "StudioPassButton"
	pass_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	pass_btn.custom_minimum_size = Vector2(0 if size.x < 640.0 else 220, 48)
	if size.x < 640.0:
		pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		pass_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.attach_button_feedback(pass_btn)
	if pass_owned:
		pass_btn.text = "Owned · All Unlocked"
		UITheme.set_button_icon(pass_btn, "check", tokens, false, false)
		UITheme.apply_pill_button(pass_btn, tokens, false, 20)
		pass_btn.disabled = true
	else:
		pass_btn.text = "Unlock Forever · %s" % GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)
		UITheme.apply_pill_button(pass_btn, tokens, true, 20)
		pass_btn.pressed.connect(func() -> void:
			AudioManager.play_button_tap()
			_show_studio_pass_confirm()
		)
	pass_layout.add_child(pass_btn)

	# Section 0: Painting Packages
	var packs_header_row := HBoxContainer.new()
	packs_header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	packs_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_header_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(packs_header_row)

	var packs_header := Label.new()
	packs_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	packs_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_header.text = "Painting Packages"
	UITheme.apply_serif_title(packs_header, 20 if is_phone else 24)
	packs_header.add_theme_color_override("font_color", tokens["text"])
	packs_header_row.add_child(packs_header)

	var restore_btn := Button.new()
	restore_btn.name = "RestorePurchasesButton"
	restore_btn.text = "Restoring..." if _iap_restore_pending else ("Restore" if is_phone else "Restore Purchases")
	restore_btn.disabled = _iap_restore_pending
	restore_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	restore_btn.custom_minimum_size = Vector2(0, 44)
	restore_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pill_button(restore_btn, tokens, false, 16)
	if is_phone:
		restore_btn.add_theme_font_size_override("font_size", 12)
	UITheme.attach_button_feedback(restore_btn)
	_restore_btn = restore_btn
	restore_btn.pressed.connect(func() -> void:
		if _iap_restore_pending:
			return
		AudioManager.play_button_tap()
		GameState.last_restore_changed = false
		_iap_restore_pending = true
		restore_btn.disabled = true
		restore_btn.text = "Restoring..."
		IOSBridge.restore_iap()
	)
	packs_header_row.add_child(restore_btn)

	if GameState.has_studio_pass():
		var packs_sub := Label.new()
		packs_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		packs_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		packs_sub.add_theme_font_size_override("font_size", 14)
		packs_sub.add_theme_color_override("font_color", tokens["text_muted"])
		packs_sub.text = "All painting packages unlocked"
		root_vbox.add_child(packs_sub)

	# Launch offer banner, only while a purchase would really earn a free pack.
	# It sits close to the grid it describes (smaller gap than the sections).
	var offer_skus: Array[String] = _launch_offer.offer_skus() if _launch_offer != null else []
	if not offer_skus.is_empty():
		var banner := _launch_offer.make_banner(tokens, is_phone)
		var banner_wrap := MarginContainer.new()
		banner_wrap.name = "LaunchOfferBannerWrap"
		banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner_wrap.add_theme_constant_override("margin_top", -12)
		banner_wrap.add_theme_constant_override("margin_bottom", -8)
		banner_wrap.add_child(banner)
		root_vbox.add_child(banner_wrap)

	var packs_grid := GridContainer.new()
	packs_grid.name = "ShopPacksGrid"
	packs_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	packs_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_grid.columns = 1 if size.x < 720.0 else 2
	packs_grid.add_theme_constant_override("h_separation", 18)
	packs_grid.add_theme_constant_override("v_separation", 18)
	root_vbox.add_child(packs_grid)

	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var p_title := str(pack.get("title", pid))
		var p_sub := str(pack.get("subtitle", ""))
		var p_cat := str(pack.get("category", ""))
		var p_style := str(pack.get("style_tag", ""))
		var p_accent := Color.html(str(pack.get("accent_hex", "#5B8A78")))
		var p_price := GameState.get_display_price(str(pack.get("iap_sku", "")), str(pack.get("price_usd", "$0.99")))
		var p_count := int(pack.get("expected_count", 5))
		var pack_canvases := AssetCache.list_store_pack_canvases(pid)
		var display_count := pack_canvases.size() if pack_canvases.size() > 0 else p_count

		var p_card := PanelContainer.new()
		p_card.mouse_filter = Control.MOUSE_FILTER_PASS
		p_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
		packs_grid.add_child(p_card)

		var pm := MarginContainer.new()
		pm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pm.add_theme_constant_override("margin_left", 14 if is_phone else 20)
		pm.add_theme_constant_override("margin_right", 14 if is_phone else 20)
		pm.add_theme_constant_override("margin_top", 14 if is_phone else 18)
		pm.add_theme_constant_override("margin_bottom", 14 if is_phone else 18)
		p_card.add_child(pm)

		var pv := VBoxContainer.new()
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv.add_theme_constant_override("separation", 10 if is_phone else 12)
		pm.add_child(pv)

		var banner_clip := PanelContainer.new()
		banner_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		banner_clip.custom_minimum_size = Vector2(0, 116 if is_phone else 130)
		banner_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b_style := StyleBoxFlat.new()
		b_style.bg_color = p_accent.lerp(tokens["surface"], 0.25)
		b_style.set_corner_radius_all(12)
		banner_clip.add_theme_stylebox_override("panel", b_style)
		pv.add_child(banner_clip)

		if pack_canvases.size() > 0:
			var triptych := HBoxContainer.new()
			triptych.mouse_filter = Control.MOUSE_FILTER_IGNORE
			triptych.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			triptych.size_flags_vertical = Control.SIZE_EXPAND_FILL
			triptych.add_theme_constant_override("separation", 3)
			banner_clip.add_child(triptych)
			for ci in range(mini(3, pack_canvases.size())):
				var c_entry: Dictionary = pack_canvases[ci]
				var c_dir := str(c_entry.get("dir", ""))
				var c_tex: Texture2D = _load_texture(str(c_entry.get("thumb_path", c_dir + "/thumb.webp")))
				if c_tex == null:
					c_tex = _load_texture(c_dir + "/art_color.webp")
				var slot := TextureRect.new()
				slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot.texture = c_tex
				slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
				triptych.add_child(slot)

			var preview_cue_margin := MarginContainer.new()
			preview_cue_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_cue_margin.add_theme_constant_override("margin_left", 10)
			preview_cue_margin.add_theme_constant_override("margin_right", 10)
			preview_cue_margin.add_theme_constant_override("margin_top", 10)
			preview_cue_margin.add_theme_constant_override("margin_bottom", 10)
			banner_clip.add_child(preview_cue_margin)

			var preview_pill := PanelContainer.new()
			preview_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
			preview_pill.size_flags_vertical = Control.SIZE_SHRINK_END
			var pp_sb := StyleBoxFlat.new()
			pp_sb.bg_color = Color(0.1, 0.08, 0.07, 0.56)
			pp_sb.set_corner_radius_all(12)
			pp_sb.content_margin_left = 10
			pp_sb.content_margin_right = 10
			pp_sb.content_margin_top = 4
			pp_sb.content_margin_bottom = 4
			preview_pill.add_theme_stylebox_override("panel", pp_sb)
			preview_cue_margin.add_child(preview_pill)

			var preview_lbl := Label.new()
			preview_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview_lbl.text = "%d paintings · Tap to preview" % display_count
			preview_lbl.add_theme_font_size_override("font_size", 11)
			preview_lbl.add_theme_color_override("font_color", Color("#FAF7F2"))
			preview_pill.add_child(preview_lbl)
		else:
			var grad := Gradient.new()
			grad.colors = PackedColorArray([
				p_accent.darkened(0.22),
				p_accent,
				p_accent.lightened(0.18),
			])
			grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			var gtex := GradientTexture2D.new()
			gtex.gradient = grad
			gtex.fill_from = Vector2(0.0, 0.1)
			gtex.fill_to = Vector2(1.0, 0.9)
			var grad_rect := TextureRect.new()
			grad_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grad_rect.texture = gtex
			grad_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			grad_rect.stretch_mode = TextureRect.STRETCH_SCALE
			grad_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grad_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
			banner_clip.add_child(grad_rect)

			var banner_center := CenterContainer.new()
			banner_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			banner_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			banner_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
			banner_clip.add_child(banner_center)

			var banner_vbox := VBoxContainer.new()
			banner_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			banner_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			banner_vbox.add_theme_constant_override("separation", 6)
			banner_center.add_child(banner_vbox)

			var tag_lbl := Label.new()
			tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag_lbl.text = p_style
			tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UITheme.apply_serif_title(tag_lbl, 20)
			tag_lbl.add_theme_color_override("font_color", Color("#FAF7F2"))
			banner_vbox.add_child(tag_lbl)

			var soon_pill := PanelContainer.new()
			soon_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			soon_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var sp_sb := StyleBoxFlat.new()
			sp_sb.bg_color = Color(0.1, 0.08, 0.07, 0.42)
			sp_sb.set_corner_radius_all(12)
			sp_sb.content_margin_left = 10
			sp_sb.content_margin_right = 10
			sp_sb.content_margin_top = 4
			sp_sb.content_margin_bottom = 4
			soon_pill.add_theme_stylebox_override("panel", sp_sb)
			banner_vbox.add_child(soon_pill)

			var soon_lbl := Label.new()
			soon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			soon_lbl.text = "%d Paintings · Coming Soon" % p_count
			soon_lbl.add_theme_font_size_override("font_size", 12)
			soon_lbl.add_theme_color_override("font_color", Color("#FAF7F2"))
			soon_pill.add_child(soon_lbl)

		var p_title_row := HBoxContainer.new()
		p_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_title_row.add_theme_constant_override("separation", 10)
		pv.add_child(p_title_row)

		var p_title_lbl := Label.new()
		p_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_title_lbl.text = p_title
		p_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_serif_title(p_title_lbl, 19 if is_phone else 22)
		p_title_lbl.add_theme_color_override("font_color", tokens["text"])
		p_title_row.add_child(p_title_lbl)

		var style_badge := Label.new()
		style_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		style_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		style_badge.text = p_style
		style_badge.add_theme_font_size_override("font_size", 11 if is_phone else 12)
		style_badge.add_theme_color_override("font_color", tokens["text_muted"])
		p_title_row.add_child(style_badge)
		var offer_tag: Control = null
		if offer_skus.has(str(pack.get("iap_sku", ""))):
			offer_tag = _launch_offer.make_tag(tokens)
			# Phones: next to the subtitle, so the title keeps its full width.
			if not is_phone:
				p_title_row.add_child(offer_tag)

		var p_sub_lbl := Label.new()
		p_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_sub_lbl.text = p_sub
		p_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_sub_lbl.add_theme_font_size_override("font_size", 13 if is_phone else 14)
		p_sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		if offer_tag != null and is_phone:
			var sub_row := HBoxContainer.new()
			sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub_row.add_theme_constant_override("separation", 8)
			p_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sub_row.add_child(p_sub_lbl)
			sub_row.add_child(offer_tag)
			pv.add_child(sub_row)
		else:
			pv.add_child(p_sub_lbl)

		var action_btn := Button.new()
		action_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 44)
		action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_configure_pack_action_button(action_btn, pack, pack_canvases, tokens, false)
		pv.add_child(action_btn)

		var pack_copy_for_preview := pack.duplicate(true)
		var press_state := {"pos": Vector2(-1, -1)}
		p_card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventScreenTouch:
				var te := ev as InputEventScreenTouch
				var global_pos := p_card.get_global_transform() * te.position
				if action_btn.get_global_rect().has_point(global_pos):
					press_state["pos"] = Vector2(-1, -1)
					return
				if te.pressed:
					press_state["pos"] = global_pos
				elif TapGuard.is_tap() and press_state["pos"].x >= 0.0 and global_pos.distance_to(press_state["pos"]) <= 18.0:
					press_state["pos"] = Vector2(-1, -1)
					_show_store_pack_preview(pack_copy_for_preview, true)
				else:
					press_state["pos"] = Vector2(-1, -1)
			elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT:
					var global_pos := p_card.get_global_transform() * mb.position
					if action_btn.get_global_rect().has_point(global_pos):
						press_state["pos"] = Vector2(-1, -1)
						return
					if mb.pressed:
						press_state["pos"] = global_pos
					elif TapGuard.is_tap() and press_state["pos"].x >= 0.0 and global_pos.distance_to(press_state["pos"]) <= 18.0:
						press_state["pos"] = Vector2(-1, -1)
						_show_store_pack_preview(pack_copy_for_preview, true)
					else:
						press_state["pos"] = Vector2(-1, -1)
		)

	# Section 0.5: Hints
	var hints_header := Label.new()
	hints_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints_header.text = "Hints"
	UITheme.apply_serif_title(hints_header, 24)
	hints_header.add_theme_color_override("font_color", tokens["text"])
	root_vbox.add_child(hints_header)

	var hints_sub := Label.new()
	hints_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints_sub.text = "%d left · %d free today" % [GameState.get_total_hints_remaining(), GameState.get_free_hints_remaining()]
	hints_sub.add_theme_font_size_override("font_size", 13)
	hints_sub.add_theme_color_override("font_color", tokens["text_muted"])
	root_vbox.add_child(hints_sub)

	var hints_grid := GridContainer.new()
	hints_grid.name = "ShopHintsGrid"
	hints_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hints_grid.columns = 1 if size.x < 720.0 else 3
	hints_grid.add_theme_constant_override("h_separation", 16)
	hints_grid.add_theme_constant_override("v_separation", 16)
	root_vbox.add_child(hints_grid)

	for bundle in GameState.HINT_BUNDLES:
		var bid := str(bundle.get("id", ""))
		var cnt := int(bundle.get("count", 0))
		var price := int(bundle.get("price", 0))
		var h_card := PanelContainer.new()
		h_card.name = "ShopHintCard_%s" % bid
		h_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
		hints_grid.add_child(h_card)

		var h_margin := MarginContainer.new()
		var hm := 14 if is_phone else 18
		h_margin.add_theme_constant_override("margin_left", hm)
		h_margin.add_theme_constant_override("margin_right", hm)
		h_margin.add_theme_constant_override("margin_top", hm)
		h_margin.add_theme_constant_override("margin_bottom", hm)
		h_card.add_child(h_margin)

		var h_layout: BoxContainer = HBoxContainer.new() if is_phone else VBoxContainer.new()
		h_layout.add_theme_constant_override("separation", 12 if is_phone else 8)
		h_margin.add_child(h_layout)

		var h_info := VBoxContainer.new()
		h_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h_info.add_theme_constant_override("separation", 2 if is_phone else 8)
		h_layout.add_child(h_info)

		var h_title := Label.new()
		h_title.text = str(bundle.get("title", ""))
		UITheme.apply_serif_title(h_title, 17 if is_phone else 20)
		h_title.add_theme_color_override("font_color", tokens["text"])
		h_info.add_child(h_title)

		var h_tag := Label.new()
		h_tag.text = str(bundle.get("tagline", ""))
		h_tag.add_theme_font_size_override("font_size", 12 if is_phone else 13)
		h_tag.add_theme_color_override("font_color", tokens["text_muted"])
		h_info.add_child(h_tag)

		var buy_btn := Button.new()
		buy_btn.name = "BuyHintBtn_%s" % bid
		buy_btn.text = "%d coins" % price
		buy_btn.custom_minimum_size = Vector2(108, 44) if is_phone else Vector2(0, 44)
		if is_phone:
			buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.disabled = GameState.coins < price
		UITheme.apply_pill_button(buy_btn, tokens, true, 18)
		UITheme.attach_button_feedback(buy_btn)
		buy_btn.pressed.connect(func() -> void:
			if GameState.buy_hint_bundle(bid):
				AudioManager.play_wax_seal()
				_show_shop_toast("Added +%d %s!" % [cnt, "hint" if cnt == 1 else "hints"])
		)
		h_layout.add_child(buy_btn)

	_animate_cards_stagger()
	if _welcome_gift != null:
		_welcome_gift.on_shop_shown()


func _configure_pack_action_button(action_btn: Button, pack: Dictionary, pack_canvases: Array, tokens: Dictionary, close_preview_on_open: bool = false) -> void:
	action_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.attach_button_feedback(action_btn)
	if action_btn.has_meta("_nav_silent"):
		action_btn.remove_meta("_nav_silent")
	var pid := str(pack.get("id", ""))
	var p_price := GameState.get_display_price(str(pack.get("iap_sku", "")), str(pack.get("price_usd", "$0.99")))
	var p_owned := GameState.has_store_pack(pid)
	if p_owned:
		UITheme.set_button_icon(action_btn, "check", tokens, false, false)
		UITheme.apply_pill_button(action_btn, tokens, false, 18)
		if pack_canvases.size() > 0:
			action_btn.text = "Owned · Open in Library"
			UITheme.mark_nav_silent(action_btn)
			action_btn.pressed.connect(func() -> void:
				if close_preview_on_open:
					_close_store_pack_preview()
				_open_world_book(pid)
			)
		else:
			action_btn.text = "Owned · Art Arriving Soon"
			action_btn.disabled = true
	elif not GameState.MONETIZATION_ENABLED:
		action_btn.text = GameState.COMING_SOON_TEXT
		UITheme.apply_pill_button(action_btn, tokens, false, 18)
		action_btn.disabled = true
	else:
		action_btn.text = "Unlock · %s" % p_price
		UITheme.apply_pill_button(action_btn, tokens, true, 18)
		var pack_copy := pack.duplicate(true)
		action_btn.pressed.connect(func() -> void:
			_show_iap_pack_confirm(pack_copy)
		)


func _show_store_pack_preview(pack: Dictionary, animate: bool = true) -> void:
	_close_store_pack_preview()
	_pack_preview_pack = pack.duplicate(true)

	var tokens := GameState.get_tokens()
	var pid := str(pack.get("id", ""))
	var p_title := str(pack.get("title", pid))
	var p_sub := str(pack.get("subtitle", ""))
	var p_style := str(pack.get("style_tag", ""))
	var p_accent := Color.html(str(pack.get("accent_hex", "#5B8A78")))
	var p_count := int(pack.get("expected_count", 0))
	var pack_canvases := AssetCache.list_store_pack_canvases(pid)
	var display_count := pack_canvases.size() if pack_canvases.size() > 0 else p_count

	var layer := CanvasLayer.new()
	layer.name = "StorePackPreviewModal"
	layer.layer = 104
	_pack_preview_modal_layer = layer
	add_child(layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.08, 0.06, 0.05, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)

	var insets := UITheme.get_safe_insets(self)
	var m_left := maxi(16, int(insets.get("left", 0)) + 16)
	var m_right := maxi(16, int(insets.get("right", 0)) + 16)
	var m_top := maxi(20, int(insets.get("top", 0)) + 16)
	var m_bottom := maxi(20, int(insets.get("bottom", 0)) + 16)

	var margin_wrap := MarginContainer.new()
	margin_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_wrap.add_theme_constant_override("margin_left", m_left)
	margin_wrap.add_theme_constant_override("margin_right", m_right)
	margin_wrap.add_theme_constant_override("margin_top", m_top)
	margin_wrap.add_theme_constant_override("margin_bottom", m_bottom)
	scrim.add_child(margin_wrap)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_wrap.add_child(center)

	var is_phone := UITheme.is_phone_portrait(self)
	var vp_size := size if size.x > 0.0 else get_viewport_rect().size
	var avail_w := maxf(280.0, vp_size.x - float(m_left + m_right))
	var avail_h := maxf(320.0, vp_size.y - float(m_top + m_bottom))
	var modal_w := minf(avail_w, 760.0)
	var modal_h := clampf(avail_h * (0.92 if is_phone else 0.88), minf(avail_h, 360.0), 780.0)
	var cols := 2 if modal_w < 520.0 else 3

	var card := PanelContainer.new()
	card.name = "PackPreviewCard"
	card.custom_minimum_size = Vector2(modal_w, modal_h)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var scrim_press := {"pos": Vector2(-1, -1)}
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			var te := ev as InputEventScreenTouch
			var global_pos := scrim.get_global_transform() * te.position
			if card.get_global_rect().has_point(global_pos):
				scrim_press["pos"] = Vector2(-1, -1)
				return
			if te.pressed:
				scrim_press["pos"] = te.position
			elif scrim_press["pos"].x >= 0.0 and te.position.distance_to(scrim_press["pos"]) <= 18.0:
				scrim_press["pos"] = Vector2(-1, -1)
				_close_store_pack_preview()
			else:
				scrim_press["pos"] = Vector2(-1, -1)
		elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var global_pos := scrim.get_global_transform() * mb.position
				if card.get_global_rect().has_point(global_pos):
					scrim_press["pos"] = Vector2(-1, -1)
					return
				if mb.pressed:
					scrim_press["pos"] = mb.position
				elif scrim_press["pos"].x >= 0.0 and mb.position.distance_to(scrim_press["pos"]) <= 18.0:
					scrim_press["pos"] = Vector2(-1, -1)
					_close_store_pack_preview()
				else:
					scrim_press["pos"] = Vector2(-1, -1)
	)

	var inner_margin := MarginContainer.new()
	inner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var im_pad := 14 if is_phone else 20
	inner_margin.add_theme_constant_override("margin_left", im_pad)
	inner_margin.add_theme_constant_override("margin_right", im_pad)
	inner_margin.add_theme_constant_override("margin_top", im_pad)
	inner_margin.add_theme_constant_override("margin_bottom", im_pad)
	card.add_child(inner_margin)

	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 14)
	inner_margin.add_child(body)

	# 1. Header
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 12)
	body.add_child(header)

	var header_text := VBoxContainer.new()
	header_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_text.add_theme_constant_override("separation", 4)
	header.add_child(header_text)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = p_title
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(title_lbl, 22)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	header_text.add_child(title_lbl)

	var meta_lbl := Label.new()
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Pack subtitles already start with the count ("16 sunlit rooms"); say it once.
	var sub_has_count := p_sub.begins_with("%d " % display_count)
	if p_style.is_empty():
		meta_lbl.text = "%d paintings" % display_count
	else:
		meta_lbl.text = p_style if sub_has_count else "%s · %d paintings" % [p_style, display_count]
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_lbl.add_theme_font_size_override("font_size", 12)
	meta_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	header_text.add_child(meta_lbl)

	if not p_sub.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = p_sub
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_lbl.add_theme_font_size_override("font_size", 13)
		sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		header_text.add_child(sub_lbl)

	var close_btn := Button.new()
	close_btn.name = "PackPreviewCloseButton"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(44, 44)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UITheme.apply_pill_button(close_btn, tokens, false, 20)
	UITheme.attach_button_feedback(close_btn)
	close_btn.pressed.connect(_close_store_pack_preview)
	header.add_child(close_btn)

	# 2. Scrollable Grid
	var scroll := ScrollContainer.new()
	scroll.name = "PackPreviewScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(scroll)
	SmoothScroll.attach(scroll)

	var scroll_content := VBoxContainer.new()
	scroll_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_theme_constant_override("separation", 12)
	scroll.add_child(scroll_content)

	var grid := GridContainer.new()
	grid.name = "PackPreviewGrid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll_content.add_child(grid)

	var deferred_items: Array[Dictionary] = []
	var is_headless := DisplayServer.get_name() == "headless"

	if pack_canvases.is_empty():
		var empty_state := PanelContainer.new()
		empty_state.name = "PackPreviewEmptyState"
		empty_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_state.custom_minimum_size = Vector2(0, 200)
		var empty_sb := StyleBoxFlat.new()
		empty_sb.bg_color = p_accent.lerp(tokens["surface"], 0.85)
		empty_sb.border_color = p_accent.lerp(tokens.get("border", Color("#D9CEBE")), 0.5)
		empty_sb.set_border_width_all(1)
		empty_sb.set_corner_radius_all(16)
		empty_state.add_theme_stylebox_override("panel", empty_sb)
		scroll_content.add_child(empty_state)

		var empty_center := CenterContainer.new()
		empty_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_state.add_child(empty_center)

		var empty_vbox := VBoxContainer.new()
		empty_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		empty_vbox.add_theme_constant_override("separation", 6)
		empty_center.add_child(empty_vbox)

		if not p_style.is_empty():
			var style_lbl := Label.new()
			style_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			style_lbl.text = p_style
			style_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UITheme.apply_serif_title(style_lbl, 20)
			style_lbl.add_theme_color_override("font_color", tokens["text"])
			empty_vbox.add_child(style_lbl)

		var soon_lbl := Label.new()
		soon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		soon_lbl.text = "%d themed paintings coming soon" % p_count
		soon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		soon_lbl.add_theme_font_size_override("font_size", 14)
		soon_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		empty_vbox.add_child(soon_lbl)
	else:
		var tile_img_h := 165.0 if cols == 2 else 185.0
		for idx in range(pack_canvases.size()):
			var c_entry: Dictionary = pack_canvases[idx]
			var cid := str(c_entry.get("id", "canvas_%d" % idx))
			var c_dir := str(c_entry.get("dir", ""))
			var c_title := str(c_entry.get("title", cid))
			var c_diff := str(c_entry.get("difficulty", c_entry.get("badge", ""))).capitalize()
			var thumb_path := str(c_entry.get("thumb_path", c_dir + "/thumb.webp"))
			var fallback_path := c_dir + "/art_color.webp"

			var tile := PanelContainer.new()
			tile.name = "PreviewTile_" + cid
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tile_sb := StyleBoxFlat.new()
			tile_sb.bg_color = tokens["surface"]
			tile_sb.border_color = tokens.get("border", Color("#D9CEBE"))
			tile_sb.set_border_width_all(1)
			tile_sb.set_corner_radius_all(12)
			tile.add_theme_stylebox_override("panel", tile_sb)
			grid.add_child(tile)

			var tile_v := VBoxContainer.new()
			tile_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile_v.add_theme_constant_override("separation", 0)
			tile.add_child(tile_v)

			var art_clip := PanelContainer.new()
			art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			art_clip.custom_minimum_size = Vector2(0, tile_img_h)
			art_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var art_sb := StyleBoxFlat.new()
			art_sb.bg_color = p_accent.lerp(tokens["surface"], 0.78)
			art_sb.corner_radius_top_left = 11
			art_sb.corner_radius_top_right = 11
			art_sb.corner_radius_bottom_left = 0
			art_sb.corner_radius_bottom_right = 0
			art_clip.add_theme_stylebox_override("panel", art_sb)
			tile_v.add_child(art_clip)

			var slot := TextureRect.new()
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			art_clip.add_child(slot)

			if idx < 12 or is_headless:
				var tex: Texture2D = _load_texture(thumb_path)
				if tex == null:
					tex = _load_texture(fallback_path)
				slot.texture = tex
			else:
				deferred_items.append({
					"slot": slot,
					"thumb_path": thumb_path,
					"fallback_path": fallback_path,
				})

			var cap_m := MarginContainer.new()
			cap_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap_m.add_theme_constant_override("margin_left", 8)
			cap_m.add_theme_constant_override("margin_right", 8)
			cap_m.add_theme_constant_override("margin_top", 8)
			cap_m.add_theme_constant_override("margin_bottom", 8)
			tile_v.add_child(cap_m)

			var cap_v := VBoxContainer.new()
			cap_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap_v.add_theme_constant_override("separation", 2)
			cap_m.add_child(cap_v)

			var cap_title := Label.new()
			cap_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap_title.text = c_title
			# One line: autowrap with an ellipsis reports a 1 px height and hides the name.
			cap_title.autowrap_mode = TextServer.AUTOWRAP_OFF
			cap_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cap_title.clip_text = true
			cap_title.custom_minimum_size.y = 18.0
			cap_title.add_theme_font_size_override("font_size", 13)
			cap_title.add_theme_color_override("font_color", tokens["text"])
			cap_v.add_child(cap_title)

			if not c_diff.is_empty():
				var cap_diff := Label.new()
				cap_diff.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cap_diff.text = c_diff
				cap_diff.add_theme_font_size_override("font_size", 11)
				var diff_tier := DifficultyTier.tier_of(c_entry)
				var night := (tokens["surface"] as Color).get_luminance() < 0.4
				cap_diff.add_theme_color_override("font_color", (DifficultyTier.ON_DARK if night else DifficultyTier.ON_LIGHT)[diff_tier])
				var diff_row := HBoxContainer.new()
				diff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				diff_row.add_theme_constant_override("separation", 5)
				diff_row.add_child(DifficultyTier.new(diff_tier, night))
				diff_row.add_child(cap_diff)
				cap_v.add_child(diff_row)

	# 3. Footer
	var footer_btn := Button.new()
	footer_btn.name = "PackPreviewActionButton"
	footer_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 44)
	footer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_configure_pack_action_button(footer_btn, pack, pack_canvases, tokens, true)
	body.add_child(footer_btn)

	if animate and not GameState.reduced_motion:
		scrim.modulate.a = 0.0
		var tw := layer.create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_SINE)
		tw.tween_property(scrim, "modulate:a", 1.0, 0.18)

	if not deferred_items.is_empty():
		_load_preview_textures_async(layer, deferred_items)


func _load_preview_textures_async(layer: CanvasLayer, deferred_items: Array[Dictionary]) -> void:
	for i in range(0, deferred_items.size(), 6):
		if not is_inside_tree() or not is_instance_valid(layer) or layer.is_queued_for_deletion():
			return
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(layer) or layer.is_queued_for_deletion():
			return
		var end_idx := mini(i + 6, deferred_items.size())
		for j in range(i, end_idx):
			if not is_inside_tree() or not is_instance_valid(layer) or layer.is_queued_for_deletion():
				return
			var item: Dictionary = deferred_items[j]
			var slot: TextureRect = item.get("slot")
			if not is_instance_valid(slot):
				continue
			var tex: Texture2D = _load_texture(str(item.get("thumb_path", "")))
			if tex == null:
				tex = _load_texture(str(item.get("fallback_path", "")))
			if is_instance_valid(slot):
				slot.texture = tex


func _close_store_pack_preview() -> void:
	if is_instance_valid(_pack_preview_modal_layer):
		var old_layer := _pack_preview_modal_layer
		_pack_preview_modal_layer = null
		if old_layer.get_parent() != null:
			old_layer.get_parent().remove_child(old_layer)
		old_layer.queue_free()
	else:
		_pack_preview_modal_layer = null
	_pack_preview_pack = {}


func _show_studio_pass_confirm(on_unlocked: Callable = Callable()) -> void:
	if is_instance_valid(_iap_modal_layer):
		_iap_modal_layer.queue_free()
		_iap_modal_layer = null

	var tokens := GameState.get_tokens()

	var layer := CanvasLayer.new()
	layer.name = "StudioPassConfirmModal"
	layer.layer = 105
	_iap_modal_layer = layer
	add_child(layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.08, 0.06, 0.05, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.add_child(center)

	var is_phone := UITheme.is_phone_portrait(self)
	var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(vp_w - 32.0, 440.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_h := 20 if is_phone else 28
	var pad_v := 20 if is_phone else 24
	margin.add_theme_constant_override("margin_left", pad_h)
	margin.add_theme_constant_override("margin_right", pad_h)
	margin.add_theme_constant_override("margin_top", pad_v)
	margin.add_theme_constant_override("margin_bottom", pad_v)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = "Chalkin Studio Pass"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title_lbl, 21 if is_phone else 24)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var pass_price := GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)
	var pass_num := maxf(0.01, GameState._parse_usd_price(GameState.STUDIO_PASS_PRICE_USD))
	var pack_count := GameState.STORE_PAINTING_PACKS.size()
	var painting_total := 0
	for _p in GameState.STORE_PAINTING_PACKS:
		painting_total += int(_p.get("expected_count", 0))
	var desc_lbl := Label.new()
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.text = "One-time %s purchase. Unlocks all %d painting packages (%d paintings), unlimited Create from Photo, and 6 daily free hints forever." % [pass_price, pack_count, painting_total]
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(desc_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_row.add_theme_constant_override("separation", 10 if is_phone else 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(130, 44)
	if is_phone:
		cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	UITheme.attach_button_feedback(cancel_btn)
	cancel_btn.pressed.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _iap_modal_layer == layer:
			_iap_modal_layer = null
	)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "Confirm %s" % pass_price
	confirm_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(170, 44)
	if is_phone:
		confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(confirm_btn, tokens, true, 18)
	UITheme.attach_button_feedback(confirm_btn)
	confirm_btn.pressed.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _iap_modal_layer == layer:
			_iap_modal_layer = null
		_start_iap_purchase(GameState.STUDIO_PASS_SKU, on_unlocked)
	)
	btn_row.add_child(confirm_btn)

	if not GameState.reduced_motion:
		scrim.modulate.a = 0.0
		var tw := layer.create_tween()
		tw.tween_property(scrim, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_iap_pack_confirm(pack: Dictionary) -> void:
	if is_instance_valid(_iap_modal_layer):
		_iap_modal_layer.queue_free()
		_iap_modal_layer = null

	var tokens := GameState.get_tokens()
	var pid := str(pack.get("id", ""))
	var p_sku := str(pack.get("iap_sku", pid))
	var p_title := str(pack.get("title", pid))
	var p_sub := str(pack.get("subtitle", ""))
	var p_price := GameState.get_display_price(p_sku, str(pack.get("price_usd", "$0.99")))
	var p_count := int(pack.get("expected_count", 5))

	var layer := CanvasLayer.new()
	layer.name = "IapPackConfirmModal"
	layer.layer = 105
	_iap_modal_layer = layer
	add_child(layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.08, 0.06, 0.05, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.add_child(center)

	var is_phone := UITheme.is_phone_portrait(self)
	var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(vp_w - 32.0, 440.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_h := 20 if is_phone else 28
	var pad_v := 20 if is_phone else 24
	margin.add_theme_constant_override("margin_left", pad_h)
	margin.add_theme_constant_override("margin_right", pad_h)
	margin.add_theme_constant_override("margin_top", pad_v)
	margin.add_theme_constant_override("margin_bottom", pad_v)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = "Unlock %s" % p_title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title_lbl, 21 if is_phone else 24)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.text = p_sub if not p_sub.is_empty() else "%d themed paintings" % p_count
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(desc_lbl)

	var offer_line := _launch_offer.confirm_line(p_sku) if _launch_offer != null else ""
	if not offer_line.is_empty():
		var offer_lbl := Label.new()
		offer_lbl.name = "LaunchOfferConfirmLine"
		offer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		offer_lbl.text = offer_line
		offer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		offer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		offer_lbl.add_theme_font_size_override("font_size", 13)
		offer_lbl.add_theme_color_override("font_color", LaunchOffer.accent(tokens))
		vbox.add_child(offer_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_row.add_theme_constant_override("separation", 10 if is_phone else 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(130, 44)
	if is_phone:
		cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	UITheme.attach_button_feedback(cancel_btn)
	cancel_btn.pressed.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _iap_modal_layer == layer:
			_iap_modal_layer = null
	)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "Confirm %s" % p_price
	confirm_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(170, 44)
	if is_phone:
		confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(confirm_btn, tokens, true, 18)
	UITheme.attach_button_feedback(confirm_btn)
	confirm_btn.pressed.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _iap_modal_layer == layer:
			_iap_modal_layer = null
		_start_iap_purchase(p_sku)
	)
	btn_row.add_child(confirm_btn)

	if not GameState.reduced_motion:
		scrim.modulate.a = 0.0
		var tw := layer.create_tween()
		tw.tween_property(scrim, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Starts a purchase unless one is already running. The bridge drops a second
## request, so the pending SKU and callback of the first must not be replaced.
func _start_iap_purchase(sku: String, on_unlocked: Callable = Callable()) -> bool:
	if IOSBridge.is_purchase_in_flight():
		_show_shop_toast("A purchase is already in progress.")
		return false
	_pending_iap_sku = sku
	_pending_iap_callback = on_unlocked
	IOSBridge.purchase_iap(sku)
	return true


func _on_ios_iap_purchase_result(status: String, sku_or_error: String) -> void:
	var cb := _pending_iap_callback
	var in_flight_sku := _pending_iap_sku
	_pending_iap_callback = Callable()
	_pending_iap_sku = ""
	if status == "ok":
		# Transaction.updates may already have applied ownership, so unlock_*
		# can return false for a real purchase. Celebrate when the result
		# matches the purchase in flight; otherwise only on a fresh unlock.
		var matches_in_flight := not in_flight_sku.is_empty() and sku_or_error == in_flight_sku
		var run_cb := func(_action: String = "") -> void:
			if matches_in_flight and cb.is_valid():
				cb.call()
		var celebrated := false
		if sku_or_error == GameState.STUDIO_PASS_SKU:
			var newly := GameState.unlock_studio_pass()
			if matches_in_flight or newly:
				celebrated = _celebrate_studio_pass_unlock("purchase", {"on_closed": run_cb, "continue_only": matches_in_flight and cb.is_valid()})
				if celebrated:
					GameState.celebrated_unlock_skus[sku_or_error] = true
				if not celebrated and newly:
					AudioManager.play_wax_seal()
					_show_shop_toast("Studio Pass unlocked — everything is yours!")
		else:
			var newly := GameState.unlock_store_pack_with_iap(sku_or_error)
			var pid := _resolve_store_pack_id(sku_or_error)
			if (matches_in_flight or newly) and not pid.is_empty():
				# The earned pick is already saved (purchase date + ownership),
				# so closing early or a scene teardown loses nothing.
				var opts := {"on_closed": run_cb}
				if _launch_offer != null:
					opts = _launch_offer.purchase_celebration_options(sku_or_error, opts)
				celebrated = _celebrate_pack_unlock(pid, "purchase", opts)
				if celebrated:
					GameState.celebrated_unlock_skus[sku_or_error] = true
			if not celebrated and newly:
				AudioManager.play_wax_seal()
				_show_shop_toast("Painting package unlocked!")
		if not celebrated:
			run_cb.call()
	elif status == "pending":
		_show_shop_toast("Purchase pending approval.")
	elif status == "error":
		_show_shop_toast(sku_or_error if not sku_or_error.is_empty() else "Purchase could not be completed.")


## Ownership that arrived without a purchase result (timeout, Ask to Buy,
## another device). Celebrate it once, with the bonus pick if it earned one.
## The purchase in flight is left to its own result.
func _on_store_unlocked_late(skus: Array) -> void:
	if not is_inside_tree() or _iap_restore_pending:
		return
	var todo: Array[String] = []
	for raw in skus:
		var sku := str(raw)
		if GameState.celebrated_unlock_skus.has(sku):
			continue
		if IOSBridge.is_purchase_in_flight() and sku == _pending_iap_sku:
			continue
		todo.append(sku)
	if todo.is_empty():
		return
	var busy := (_welcome_gift != null and (_welcome_gift.is_picker_open() or _welcome_gift.is_popup_open())) \
		or (_launch_offer != null and _launch_offer.is_picker_open())
	if todo.has(GameState.STUDIO_PASS_SKU):
		GameState.celebrated_unlock_skus[GameState.STUDIO_PASS_SKU] = true
		if busy or not _celebrate_studio_pass_unlock("purchase"):
			AudioManager.play_wax_seal()
			_show_shop_toast("Studio Pass unlocked — everything is yours!")
		return
	# Prefer a purchase that earned a pick, so its celebration can offer it.
	var sku := todo[0]
	for t in todo:
		if GameState.has_promo_pick_for(t):
			sku = t
			break
	for t in todo:
		GameState.celebrated_unlock_skus[t] = true
	var pid := _resolve_store_pack_id(sku)
	var shown := false
	if not busy and not pid.is_empty():
		var opts: Dictionary = _launch_offer.purchase_celebration_options(sku, {}) if _launch_offer != null else {}
		shown = _celebrate_pack_unlock(pid, "purchase", opts)
	if not shown:
		AudioManager.play_wax_seal()
		_show_shop_toast("Painting package unlocked!")


func _resolve_store_pack_id(pack_id_or_sku: String) -> String:
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var sku := str(pack.get("iap_sku", ""))
		if not pid.is_empty() and (pack_id_or_sku == pid or (not sku.is_empty() and pack_id_or_sku == sku)):
			return pid
	return ""


func is_celebration_open() -> bool:
	return is_instance_valid(_celebration_layer) and not _celebration_layer.is_queued_for_deletion() and not _celebration_layer.is_closed()


## Shows the unlock celebration for a store pack. `source` is "purchase",
## "gift" or "bonus". Options:
##   on_closed: Callable(action: String), runs once after the overlay closes.
##   primary_text / secondary_text: override the button labels.
##   override_primary: true skips the default "open pack in Library" action.
## Returns false if nothing was shown (unknown pack, or the same unlock is
## already being celebrated), in which case on_closed is NOT called.
func _celebrate_pack_unlock(pack_id: String, source: String = "purchase", options: Dictionary = {}) -> bool:
	var pid := _resolve_store_pack_id(pack_id)
	if pid.is_empty():
		return false
	var meta := GameState.get_store_pack_meta(pid)
	var p_title := str(meta.get("title", pid))
	var accent := Color.html(str(meta.get("accent_hex", "#5B8A78")))
	var entries: Array[Dictionary] = []
	for c in AssetCache.list_store_pack_canvases(pid):
		entries.append({"title": str(c.get("title", "")), "thumb_path": str(c.get("thumb_path", ""))})
	if entries.is_empty():
		for _i in range(maxi(1, int(meta.get("expected_count", 5)))):
			entries.append({"title": "", "thumb_path": ""})
	var eyebrow := "Pack unlocked"
	match source:
		"gift":
			eyebrow = "A gift for you"
		"bonus":
			eyebrow = "Your free bonus pack"
	var count := entries.size()
	var config := {
		"eyebrow": eyebrow,
		"heading": p_title,
		"subheading": "%d new %s, ready in your Library" % [count, "painting" if count == 1 else "paintings"],
		"accent": accent,
		"entries": entries,
		"item_noun": "paintings",
		"primary_text": str(options.get("primary_text", "Start Painting")),
		"secondary_text": str(options.get("secondary_text", "Keep Browsing")),
		"primary_nav_silent": bool(options.get("primary_nav_silent", false)),
	}
	var pid_copy := pid
	var override_primary := bool(options.get("override_primary", false))
	var user_cb: Callable = options.get("on_closed", Callable())
	return _show_celebration(pid, config, func(action: String) -> void:
		if action == "primary" and not override_primary:
			_close_store_pack_preview()
			# A ledger merge can take a gift back while the overlay is open.
			if GameState.has_store_pack(pid_copy):
				_open_world_book(pid_copy)
		if user_cb.is_valid():
			user_cb.call(action)
	)


## Studio Pass variant: reveals the cover of every store pack.
## Extra option `continue_only`: the purchase was started from another flow
## (e.g. Create from Photo) that resumes after closing, so show a single
## "Continue" button and skip the Library navigation.
func _celebrate_studio_pass_unlock(_source: String = "purchase", options: Dictionary = {}) -> bool:
	var entries: Array[Dictionary] = []
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var thumb := str(pack.get("cover_path", ""))
		if thumb.is_empty():
			var canvases := AssetCache.list_store_pack_canvases(pid)
			if not canvases.is_empty():
				thumb = str(canvases[0].get("thumb_path", ""))
		entries.append({
			"title": str(pack.get("title", pid)),
			"thumb_path": thumb,
			"accent": str(pack.get("accent_hex", "#5B8A78")),
		})
	var continue_only := bool(options.get("continue_only", false))
	var config := {
		"eyebrow": "Chalkin Studio Pass",
		"heading": "Everything is yours",
		"subheading": "All %d painting packs, unlimited Create from Photo and 6 free hints every day" % entries.size(),
		"accent": Color("#B08A4A"),
		"entries": entries,
		"item_noun": "packs",
		"primary_text": str(options.get("primary_text", "Continue" if continue_only else "Start Painting")),
		"secondary_text": str(options.get("secondary_text", "" if continue_only else "Keep Browsing")),
	}
	var override_primary := continue_only or bool(options.get("override_primary", false))
	var user_cb: Callable = options.get("on_closed", Callable())
	return _show_celebration(STUDIO_PASS_CELEBRATION_KEY, config, func(action: String) -> void:
		if action == "primary" and not override_primary:
			_close_store_pack_preview()
			_open_library_packages()
		if user_cb.is_valid():
			user_cb.call(action)
	)


func _show_celebration(key: String, config: Dictionary, on_closed: Callable) -> bool:
	if not is_inside_tree():
		return false
	if is_celebration_open() and _celebration_key == key:
		return false
	if is_celebration_open():
		# A different unlock is still showing: close it quietly so its
		# follow-up still runs, then show the new one.
		_celebration_layer.close("dismiss")
	if is_instance_valid(_iap_modal_layer):
		_iap_modal_layer.queue_free()
		_iap_modal_layer = null
	var layer := UnlockCelebration.new()
	layer.name = "UnlockCelebration"
	config["texture_loader"] = Callable(self, "_load_texture")
	layer.setup(config)
	_celebration_layer = layer
	_celebration_key = key
	layer.closed.connect(func(action: String) -> void:
		if _celebration_layer == layer:
			_celebration_layer = null
			_celebration_key = ""
		on_closed.call(action)
	, CONNECT_ONE_SHOT)
	add_child(layer)
	return true


func _open_library_packages() -> void:
	_home_browse_mode = "packages"
	_showing_framed_only = false
	_active_category = "All"
	if _view_mode == "worlds":
		_update_category_bar_theme()
		_build_world_books()
		_update_grid_columns()
		return
	GameState.last_home_pack_id = ""
	_view_mode = "worlds"
	await _animate_view_switch(1.0)


func _on_ios_iap_restore_result(status: String, owned_skus: Array) -> void:
	if not _iap_restore_pending:
		return
	_iap_restore_pending = false
	if is_instance_valid(_restore_btn):
		_restore_btn.disabled = false
		_restore_btn.text = "Restore" if UITheme.is_phone_portrait(self) else "Restore Purchases"
	if status == "cancel":
		_show_shop_toast("Restore cancelled.")
		return
	if status != "ok":
		var err_msg := IOSBridge.last_iap_restore_error
		_show_shop_toast(err_msg if not err_msg.is_empty() else "Could not restore purchases. Please try again.")
		return
	if OS.get_name() == "iOS":
		var changed := GameState.apply_storekit_entitlements(owned_skus, false) or GameState.last_restore_changed
		GameState.last_restore_changed = false
		if changed:
			AudioManager.play_wax_seal()
			_show_shop_toast("Purchases restored!")
		elif owned_skus.is_empty():
			_show_shop_toast("No previous purchases found.")
		else:
			_show_shop_toast("All purchases are up to date")
	else:
		var restored := GameState.restore_store_packs(GameState.ad_unlocked_pack_ids)
		if restored > 0:
			AudioManager.play_wax_seal()
			_show_shop_toast("Restored %d painting package(s)" % restored)
		else:
			_show_shop_toast("All purchases are up to date")


func _show_shop_toast(msg: String) -> void:
	var tokens := GameState.get_tokens()
	if _shop_toast == null or not is_instance_valid(_shop_toast):
		_shop_toast = PanelContainer.new()
		_shop_toast.name = "ShopToast"
		_shop_toast.visible = false
		_shop_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shop_toast.anchor_left = 0.5
		_shop_toast.anchor_right = 0.5
		_shop_toast.anchor_top = 0.0
		_shop_toast.anchor_bottom = 0.0
		_shop_toast.offset_left = -180.0
		_shop_toast.offset_right = 180.0
		_shop_toast.offset_top = 72.0
		_shop_toast.offset_bottom = 112.0
		var toast_layer := CanvasLayer.new()
		toast_layer.name = "ToastLayer"
		toast_layer.layer = TOAST_LAYER
		add_child(toast_layer)
		toast_layer.add_child(_shop_toast)
		var m := MarginContainer.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_bottom", 8)
		_shop_toast.add_child(m)
		_shop_toast_label = Label.new()
		_shop_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shop_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_shop_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_shop_toast_label.add_theme_font_size_override("font_size", 14)
		_shop_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add_child(_shop_toast_label)
	# Opaque, lifted pill that sits just above the tab bar, clear of the header
	# and of the first shop card (it used to be see-through over the content).
	var toast_sb := UITheme.make_frosted_pill(tokens, 20)
	toast_sb.bg_color.a = 1.0
	toast_sb.border_color.a = 1.0
	toast_sb.shadow_size = 12
	toast_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
	_shop_toast.add_theme_stylebox_override("panel", toast_sb)
	_shop_toast_label.add_theme_color_override("font_color", tokens["text"])
	_shop_toast_label.text = msg
	var vp_size := size if size.x > 0.0 else get_viewport_rect().size
	var toast_w := minf(360.0, vp_size.x - 32.0)
	var clear_bottom := float(UITheme.get_safe_insets(self).get("bottom", 0.0)) + 24.0
	if _studio_tab_bar != null and is_instance_valid(_studio_tab_bar) and _studio_tab_bar.is_visible_in_tree():
		clear_bottom = maxf(clear_bottom, vp_size.y - _studio_tab_bar.get_global_rect().position.y + 12.0)
	_shop_toast.anchor_top = 1.0
	_shop_toast.anchor_bottom = 1.0
	_shop_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_shop_toast.offset_left = -toast_w * 0.5
	_shop_toast.offset_right = toast_w * 0.5
	_shop_toast.offset_bottom = -clear_bottom
	_shop_toast.offset_top = -clear_bottom - 40.0
	_shop_toast.visible = true
	_shop_toast.modulate.a = 1.0
	if _shop_toast_tween != null and _shop_toast_tween.is_valid():
		_shop_toast_tween.kill()
	_shop_toast_tween = create_tween()
	# Longer notices stay up longer (about 25 characters per second).
	_shop_toast_tween.tween_interval(clampf(float(msg.length()) / 25.0, 1.8, 5.0))
	if not GameState.reduced_motion:
		_shop_toast_tween.tween_property(_shop_toast, "modulate:a", 0.0, 0.35)
	_shop_toast_tween.tween_callback(func() -> void:
		if is_instance_valid(_shop_toast):
			_shop_toast.visible = false
	)


func _build_daily_calendar() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	var d := Time.get_date_dict_from_system()
	var year := int(d.get("year", 2026))
	var month := int(d.get("month", 1))
	var today_day := int(d.get("day", 1))
	var month_names: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var month_label: String = month_names[clampi(month - 1, 0, 11)]

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "DailyCalendarRoot"
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 20)
	_cards_grid.add_child(root_vbox)

	var is_phone := UITheme.is_phone_portrait(self)
	# 1. Today's Featured Painting Card
	var daily_heroes := AssetCache.list_hero_canvases()
	var today_item := _get_daily_canvas_for_date(year, month, today_day, daily_heroes)
	if not today_item.is_empty():
		var today_cid := str(today_item.get("id", ""))
		var today_key := "%04d-%02d-%02d" % [year, month, today_day]
		var today_prog := GameState.get_canvas_completion(today_cid)
		var today_done := today_prog >= 0.999

		var feat_card := PanelContainer.new()
		feat_card.name = "DailyFeaturedCard"
		feat_card.mouse_filter = Control.MOUSE_FILTER_PASS
		feat_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		feat_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
		root_vbox.add_child(feat_card)

		var feat_margin := MarginContainer.new()
		feat_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		feat_margin.add_theme_constant_override("margin_left", 14 if is_phone else 22)
		feat_margin.add_theme_constant_override("margin_right", 14 if is_phone else 22)
		feat_margin.add_theme_constant_override("margin_top", 14 if is_phone else 20)
		feat_margin.add_theme_constant_override("margin_bottom", 14 if is_phone else 20)
		feat_card.add_child(feat_margin)

		var feat_outer := VBoxContainer.new()
		feat_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		feat_outer.add_theme_constant_override("separation", 12)
		feat_margin.add_child(feat_outer)

		var feat_hbox := HBoxContainer.new()
		feat_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		feat_hbox.add_theme_constant_override("separation", 14 if is_phone else 22)
		feat_outer.add_child(feat_hbox)

		var preview_frame := PanelContainer.new()
		preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_frame.custom_minimum_size = Vector2(104, 138) if is_phone else Vector2(168, 224)
		preview_frame.clip_contents = true
		var pf_style := StyleBoxFlat.new()
		pf_style.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
		pf_style.set_corner_radius_all(12)
		preview_frame.add_theme_stylebox_override("panel", pf_style)
		feat_hbox.add_child(preview_frame)

		var today_dir := str(today_item.get("dir", ""))
		var thumb_path := str(today_item.get("thumb_path", today_dir + "/thumb.webp"))
		var preview_tex := _load_texture(thumb_path)
		if preview_tex == null:
			preview_tex = _load_texture(today_dir + "/art_color.webp")
		var preview_rect := TextureRect.new()
		preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if preview_tex != null:
			preview_rect.texture = preview_tex
		preview_frame.add_child(preview_rect)

		var info_vbox := VBoxContainer.new()
		info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		info_vbox.add_theme_constant_override("separation", 6 if is_phone else 8)
		feat_hbox.add_child(info_vbox)

		var eyebrow := Label.new()
		eyebrow.text = "TODAY'S PAINTING  •  %s %d" % [month_label.to_upper(), today_day]
		eyebrow.add_theme_font_size_override("font_size", 11 if is_phone else 12)
		eyebrow.add_theme_color_override("font_color", Color("#7A9E7E") if not today_done else Color("#C8A252"))
		info_vbox.add_child(eyebrow)

		var ftitle := Label.new()
		ftitle.text = str(today_item.get("title", "Daily Painting"))
		ftitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_serif_title(ftitle, 20 if is_phone else 28)
		ftitle.add_theme_color_override("font_color", tokens["text"])
		info_vbox.add_child(ftitle)

		var fsub := Label.new()
		var rcount := int(today_item.get("region_count", 0))
		var today_pct := clampi(int(round(today_prog * 100.0)), 1, 99)
		var today_status := "Completed ✓" if today_done else (("%d%% painted" % today_pct) if today_prog > 0.001 else "Ready to color")
		fsub.text = "%d regions  •  %s" % [rcount, today_status]
		fsub.add_theme_font_size_override("font_size", 13 if is_phone else 15)
		fsub.add_theme_color_override("font_color", tokens["text_muted"])
		info_vbox.add_child(fsub)

		var cta := Button.new()
		cta.mouse_filter = Control.MOUSE_FILTER_PASS
		cta.text = "Completed ✓" if today_done else ("Continue Painting" if today_prog > 0.001 else "Color Today's Art")
		cta.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(196, 48)
		cta.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_BEGIN
		UITheme.apply_pill_button(cta, tokens, not today_done, 22)
		UITheme.attach_button_feedback(cta, false, true)
		cta.pressed.connect(func() -> void:
			GameState.active_daily_calendar_date = today_key
			_open_canvas(str(today_item.get("dir", "")))
		)
		if is_phone:
			feat_outer.add_child(cta)
		else:
			info_vbox.add_child(cta)

	# 2. Monthly Visual Calendar Card
	var cal_card := PanelContainer.new()
	cal_card.name = "DailyCalendarCard"
	cal_card.mouse_filter = Control.MOUSE_FILTER_PASS
	cal_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	root_vbox.add_child(cal_card)

	var cal_margin := MarginContainer.new()
	cal_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cal_margin.add_theme_constant_override("margin_left", 12 if is_phone else 22)
	cal_margin.add_theme_constant_override("margin_right", 12 if is_phone else 22)
	cal_margin.add_theme_constant_override("margin_top", 14 if is_phone else 20)
	cal_margin.add_theme_constant_override("margin_bottom", 14 if is_phone else 22)
	cal_card.add_child(cal_margin)

	var cal_vbox := VBoxContainer.new()
	cal_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cal_vbox.add_theme_constant_override("separation", 10 if is_phone else 14)
	cal_margin.add_child(cal_vbox)

	var days_in_month := 31
	if month in [4, 6, 9, 11]:
		days_in_month = 30
	elif month == 2:
		var is_leap := (year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)
		days_in_month = 29 if is_leap else 28

	var cal_header := HBoxContainer.new()
	cal_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cal_vbox.add_child(cal_header)

	var cal_title := Label.new()
	cal_title.text = "%s %d" % [month_label, year]
	cal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_serif_title(cal_title, 20 if is_phone else 24)
	cal_title.add_theme_color_override("font_color", tokens["text"])
	cal_header.add_child(cal_title)

	var cal_count := Label.new()
	cal_count.add_theme_font_size_override("font_size", 12 if is_phone else 14)
	cal_count.add_theme_color_override("font_color", tokens["text_muted"])
	cal_header.add_child(cal_count)

	var cal_grid := GridContainer.new()
	cal_grid.name = "DailyCalendarGrid"
	cal_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cal_grid.columns = 7
	cal_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal_grid.add_theme_constant_override("h_separation", 4 if is_phone else 8)
	cal_grid.add_theme_constant_override("v_separation", 6 if is_phone else 8)
	cal_vbox.add_child(cal_grid)

	var weekdays := ["S", "M", "T", "W", "T", "F", "S"] if is_phone else ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
	for wd in weekdays:
		var wd_lbl := Label.new()
		wd_lbl.text = wd
		wd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wd_lbl.add_theme_font_size_override("font_size", 12 if is_phone else 13)
		wd_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		cal_grid.add_child(wd_lbl)

	var first_unix := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 1, "hour": 12, "minute": 0, "second": 0})
	var first_dict := Time.get_datetime_dict_from_unix_time(first_unix)
	var first_weekday := int(first_dict.get("weekday", 0))
	for _s in range(first_weekday):
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cal_grid.add_child(spacer)

	var completed_count := 0
	for day_num in range(1, days_in_month + 1):
		var dk := "%04d-%02d-%02d" % [year, month, day_num]
		var is_today := (day_num == today_day)
		var is_future := (day_num > today_day)
		var day_item := _get_daily_canvas_for_date(year, month, day_num, daily_heroes)
		var day_cid := str(day_item.get("id", ""))
		var day_prog := GameState.get_canvas_completion(day_cid) if not day_cid.is_empty() else 0.0
		var recorded_cid := str(GameState.daily_completed_dates.get(dk, ""))
		var is_completed := false
		if not is_future and not day_cid.is_empty():
			if is_today:
				is_completed = day_prog >= 0.999
			else:
				is_completed = (recorded_cid == day_cid) and (day_prog >= 0.999)
		if is_completed:
			completed_count += 1

		var cell := Button.new()
		cell.name = "DayCell_%02d" % day_num
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		if is_phone:
			cell.text = "%d✓" % day_num if is_completed else str(day_num)
			cell.custom_minimum_size = Vector2(0, 44)
			cell.add_theme_font_size_override("font_size", 13)
		else:
			cell.text = "%d ✓" % day_num if is_completed else str(day_num)
			cell.custom_minimum_size = Vector2(44, 48)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.focus_mode = Control.FOCUS_NONE
		cell.disabled = is_future or day_item.is_empty()

		var cell_sb := StyleBoxFlat.new()
		cell_sb.set_corner_radius_all(12)
		if is_completed:
			cell_sb.bg_color = Color("#7A9E7E")
			cell.add_theme_color_override("font_color", Color.WHITE)
			cell.add_theme_color_override("font_hover_color", Color.WHITE)
		elif is_today:
			cell_sb.bg_color = tokens.get("surface", Color("#FAF7F2"))
			cell_sb.border_color = tokens.get("accent", Color("#B54B3C"))
			cell_sb.set_border_width_all(2)
			cell.add_theme_color_override("font_color", tokens["accent"])
		else:
			cell_sb.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
			cell.add_theme_color_override("font_color", tokens["text"])
			if is_future:
				cell.modulate.a = 0.45
		cell.add_theme_stylebox_override("normal", cell_sb)
		cell.add_theme_stylebox_override("hover", cell_sb)
		cell.add_theme_stylebox_override("pressed", cell_sb)
		cell.add_theme_stylebox_override("disabled", cell_sb)
		if not cell.disabled:
			UITheme.attach_button_feedback(cell, false, true)
			var target_dir := str(day_item.get("dir", ""))
			var cell_dk := dk
			cell.pressed.connect(func() -> void:
				GameState.active_daily_calendar_date = cell_dk
				_open_canvas(target_dir)
			)
		cal_grid.add_child(cell)
	cal_count.text = "%d completed this month" % completed_count

	_animate_cards_stagger()


func _build_create_studio() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	var root_vbox := VBoxContainer.new()
	root_vbox.name = "CreateStudioContainer"
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 24)
	_cards_grid.add_child(root_vbox)

	# Hero Card
	var hero_card := PanelContainer.new()
	hero_card.name = "CreatePhotoHeroCard"
	hero_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_sb := UITheme.make_paper_card(tokens, 18)
	hero_sb.bg_color = Color(0.976, 0.945, 0.894) if not GameState.night_mode else Color(0.22, 0.19, 0.16)
	hero_sb.border_color = Color(0.81, 0.67, 0.48, 0.55)
	hero_sb.set_border_width_all(1)
	hero_card.add_theme_stylebox_override("panel", hero_sb)
	root_vbox.add_child(hero_card)

	var is_phone := UITheme.is_phone_portrait(self)
	var hero_margin := MarginContainer.new()
	var hm_pad := 18 if is_phone else 28
	hero_margin.add_theme_constant_override("margin_left", hm_pad)
	hero_margin.add_theme_constant_override("margin_right", hm_pad)
	hero_margin.add_theme_constant_override("margin_top", hm_pad)
	hero_margin.add_theme_constant_override("margin_bottom", hm_pad)
	hero_card.add_child(hero_margin)

	var hero_vb := VBoxContainer.new()
	hero_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vb.add_theme_constant_override("separation", 12)
	hero_margin.add_child(hero_vb)

	var status_pill := PanelContainer.new()
	status_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sp_sb := StyleBoxFlat.new()
	sp_sb.bg_color = Color(0.84, 0.72, 0.50, 0.22)
	sp_sb.set_corner_radius_all(14)
	sp_sb.content_margin_left = 12
	sp_sb.content_margin_right = 12
	sp_sb.content_margin_top = 5
	sp_sb.content_margin_bottom = 5
	status_pill.add_theme_stylebox_override("panel", sp_sb)
	hero_vb.add_child(status_pill)

	var status_lbl := Label.new()
	if GameState.has_studio_pass():
		status_lbl.text = "Unlimited · Studio Pass"
	elif GameState.is_next_custom_photo_free():
		status_lbl.text = "First photo free"
	else:
		status_lbl.text = "Unlimited with Studio Pass · %s" % GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", tokens["accent"])
	status_pill.add_child(status_lbl)

	var hero_title := Label.new()
	hero_title.text = "Turn Your Photos into Paintings"
	hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(hero_title, 22 if is_phone else 26)
	hero_title.add_theme_color_override("font_color", tokens["text"])
	hero_vb.add_child(hero_title)

	var hero_sub := Label.new()
	hero_sub.text = "Choose any photo from your library or take a new one — processed 100% privately on your device."
	hero_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_sub.add_theme_font_size_override("font_size", 14 if is_phone else 15)
	hero_sub.add_theme_color_override("font_color", tokens["text_muted"])
	hero_vb.add_child(hero_sub)

	var action_row: BoxContainer = VBoxContainer.new() if is_phone else HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 10 if is_phone else 14)
	hero_vb.add_child(action_row)

	var lib_btn := Button.new()
	lib_btn.name = "ChooseFromPhotosButton"
	lib_btn.text = "Choose from Photos"
	lib_btn.custom_minimum_size = Vector2(0, 48) if is_phone else Vector2(220, 52)
	lib_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_CENTER
	lib_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lib_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(lib_btn, tokens, true, 24)
	UITheme.attach_button_feedback(lib_btn)
	lib_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		IOSBridge.request_photo_pick("library")
	)
	action_row.add_child(lib_btn)

	var cam_btn := Button.new()
	cam_btn.name = "TakePhotoButton"
	cam_btn.text = "Take a Photo"
	cam_btn.custom_minimum_size = Vector2(0, 48) if is_phone else Vector2(220, 52)
	cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_CENTER
	cam_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cam_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(cam_btn, tokens, false, 24)
	UITheme.attach_button_feedback(cam_btn)
	cam_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		IOSBridge.request_photo_pick("camera")
	)
	action_row.add_child(cam_btn)

	# Section: Your Photo Paintings
	var section_hdr := Label.new()
	section_hdr.text = "Your Photo Paintings"
	UITheme.apply_serif_title(section_hdr, 22)
	section_hdr.add_theme_color_override("font_color", tokens["text"])
	root_vbox.add_child(section_hdr)

	var custom_items := AssetCache.list_custom_canvases()
	if custom_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Your custom photo paintings will appear here."
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		root_vbox.add_child(empty_lbl)
	else:
		var custom_grid := GridContainer.new()
		custom_grid.name = "CustomPhotosGrid"
		custom_grid.columns = 1 if is_phone else 2
		custom_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_grid.add_theme_constant_override("h_separation", 18)
		custom_grid.add_theme_constant_override("v_separation", 18)
		root_vbox.add_child(custom_grid)

		for item in custom_items:
			var cid := str(item.get("id", ""))
			var item_title := str(item.get("title", cid))
			var target_dir := str(item.get("dir", ""))
			var prog := GameState.get_canvas_completion(cid)
			var is_done := prog >= 0.999

			var fallback_thumb := ""
			var thumb_candidates: Array[String] = [str(item.get("thumb_path", "")), target_dir + "/thumb.webp", target_dir + "/thumb.jpg", target_dir + "/art_color.webp", target_dir + "/art_color.jpg"]
			for cand_art in thumb_candidates:
				if cand_art.is_empty():
					continue
				if (cand_art.begins_with("res://") and ResourceLoader.exists(cand_art)) or FileAccess.file_exists(cand_art):
					fallback_thumb = cand_art
					break
			var user_thumb := "user://thumbs/%s.png" % cid
			var tex: Texture2D = _load_texture(user_thumb) if FileAccess.file_exists(user_thumb) else null
			if tex == null and not fallback_thumb.is_empty():
				tex = _load_texture(fallback_thumb)

			var card := PanelContainer.new()
			card.name = "CustomPhotoCard_%s" % cid
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(0, 310) if is_phone else Vector2(260, 360)
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var card_sb := UITheme.make_paper_card(tokens, 14)
			if is_done:
				card_sb.border_color = Color("#C8A252")
				card_sb.set_border_width_all(3)
			card.add_theme_stylebox_override("panel", card_sb)
			custom_grid.add_child(card)

			var margin := MarginContainer.new()
			margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cp_pad := 14 if is_phone else 16
			margin.add_theme_constant_override("margin_left", cp_pad)
			margin.add_theme_constant_override("margin_right", cp_pad)
			margin.add_theme_constant_override("margin_top", cp_pad)
			margin.add_theme_constant_override("margin_bottom", cp_pad)
			card.add_child(margin)

			var vbox := VBoxContainer.new()
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_theme_constant_override("separation", 10)
			margin.add_child(vbox)

			var aspect := AspectRatioContainer.new()
			aspect.ratio = 0.75 # 3:4 card artwork ratio
			aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
			aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_child(aspect)

			var mat_frame := PanelContainer.new()
			mat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mat_frame.clip_contents = true
			var mat_sb := StyleBoxFlat.new()
			mat_sb.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
			mat_sb.border_color = Color("#C8A252") if is_done else tokens.get("border", Color("#D9CEBE"))
			mat_sb.set_border_width_all(2 if is_done else 1)
			mat_sb.set_corner_radius_all(8)
			mat_sb.set_content_margin_all(6)
			mat_frame.add_theme_stylebox_override("panel", mat_sb)
			aspect.add_child(mat_frame)

			var thumb := TextureRect.new()
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			if tex != null:
				thumb.texture = tex
			mat_frame.add_child(thumb)

			var footer_row := HBoxContainer.new()
			footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer_row.add_theme_constant_override("separation", 8)
			vbox.add_child(footer_row)

			var info_vb := VBoxContainer.new()
			info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.add_theme_constant_override("separation", 2)
			footer_row.add_child(info_vb)

			var title_lbl := Label.new()
			title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_lbl.text = item_title
			title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			UITheme.apply_serif_title(title_lbl, 18)
			title_lbl.add_theme_color_override("font_color", tokens["text"])
			info_vb.add_child(title_lbl)

			var prog_lbl := Label.new()
			prog_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			prog_lbl.text = "Framed" if is_done else ("%d%% painted" % int(round(prog * 100.0)))
			prog_lbl.add_theme_font_size_override("font_size", 13)
			prog_lbl.add_theme_color_override("font_color", Color("#B58425") if is_done else tokens["text_muted"])
			info_vb.add_child(prog_lbl)

			var view_btn := Button.new()
			view_btn.name = "ViewCustomPhoto_%s" % cid
			view_btn.text = "View" if is_done else "Open"
			view_btn.custom_minimum_size = Vector2(68, UITheme.MIN_TAP)
			view_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			view_btn.focus_mode = Control.FOCUS_NONE
			UITheme.apply_pill_button(view_btn, tokens, true, 18)
			UITheme.attach_button_feedback(view_btn, false, true)
			var item_copy := item.duplicate(true)
			view_btn.pressed.connect(func() -> void:
				if is_done:
					_open_my_art_lightbox(item_copy, tex)
				else:
					_open_canvas(target_dir)
			)
			footer_row.add_child(view_btn)

			var del_btn := Button.new()
			del_btn.name = "DeleteCustomPhoto_%s" % cid
			del_btn.text = "Delete"
			del_btn.custom_minimum_size = Vector2(76, UITheme.MIN_TAP)
			del_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			del_btn.focus_mode = Control.FOCUS_NONE
			UITheme.apply_pill_button(del_btn, tokens, false, 18)
			UITheme.attach_button_feedback(del_btn)
			del_btn.pressed.connect(func() -> void:
				AudioManager.play_button_tap()
				_confirm_delete_custom_photo(cid, item_title)
			)
			footer_row.add_child(del_btn)

			var press_state := {"pos": Vector2(-1, -1)}
			card.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventScreenTouch:
					var te := ev as InputEventScreenTouch
					if te.pressed:
						press_state["pos"] = te.position
					elif TapGuard.is_tap() and press_state["pos"].x >= 0.0 and te.position.distance_to(press_state["pos"]) <= 18.0:
						press_state["pos"] = Vector2(-1, -1)
						_open_canvas(target_dir)
					else:
						press_state["pos"] = Vector2(-1, -1)
				elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
					var mb := ev as InputEventMouseButton
					if mb.button_index == MOUSE_BUTTON_LEFT:
						if mb.pressed:
							press_state["pos"] = mb.position
						elif TapGuard.is_tap() and press_state["pos"].x >= 0.0 and mb.position.distance_to(press_state["pos"]) <= 18.0:
							press_state["pos"] = Vector2(-1, -1)
							_open_canvas(target_dir)
						else:
							press_state["pos"] = Vector2(-1, -1)
			)

	_animate_cards_stagger()


func _build_my_art() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	_ensure_create_photo_studio_card(tokens)
	_my_art_empty = false

	var finished_items: Array[Dictionary] = []
	var in_progress_items: Array[Dictionary] = []
	var all_candidates: Array[Dictionary] = []
	all_candidates.append_array(AssetCache.list_custom_canvases())
	all_candidates.append_array(AssetCache.list_all_library_canvases())

	for item in all_candidates:
		var cid := str(item.get("id", ""))
		if cid.is_empty():
			continue
		var prog := maxf(GameState.get_canvas_completion(cid), float(GameState.completed_canvases.get(cid, 0.0)))
		var is_custom := bool(item.get("is_custom_photo", false))
		if prog >= 0.999:
			finished_items.append(item)
		elif prog > 0.001 or is_custom:
			var ip := item.duplicate()
			ip["_progress"] = prog
			in_progress_items.append(ip)

	_my_art_has_art = not finished_items.is_empty() or not in_progress_items.is_empty()
	if _create_photo_studio_card != null:
		_create_photo_studio_card.visible = (_view_mode == "my_art") and not _my_art_has_art
	if _my_studio_filter.is_empty():
		_my_studio_filter = "Completed" if not finished_items.is_empty() else "In Progress"
	_update_my_studio_bar_theme()

	var is_phone := UITheme.is_phone_portrait(self)
	if _my_studio_filter == "In Progress":
		if in_progress_items.is_empty():
			var empty_ip := PanelContainer.new()
			empty_ip.name = "MyStudioInProgressEmpty"
			empty_ip.mouse_filter = Control.MOUSE_FILTER_PASS
			_style_my_art_empty_card(empty_ip, is_phone)
			empty_ip.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
			var m_ip := MarginContainer.new()
			m_ip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var eip_pad := 20 if is_phone else 28
			m_ip.add_theme_constant_override("margin_left", eip_pad)
			m_ip.add_theme_constant_override("margin_right", eip_pad)
			m_ip.add_theme_constant_override("margin_top", eip_pad)
			m_ip.add_theme_constant_override("margin_bottom", eip_pad)
			empty_ip.add_child(m_ip)
			var vb_ip := VBoxContainer.new()
			vb_ip.add_theme_constant_override("separation", 14)
			vb_ip.alignment = BoxContainer.ALIGNMENT_CENTER
			m_ip.add_child(vb_ip)
			var t_ip := Label.new()
			t_ip.text = "No Paintings in Progress"
			t_ip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UITheme.apply_serif_title(t_ip, 22 if is_phone else 26)
			t_ip.add_theme_color_override("font_color", tokens["text"])
			vb_ip.add_child(t_ip)
			var b_ip := Label.new()
			b_ip.text = "Start coloring any painting and your progress will be saved here."
			b_ip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b_ip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b_ip.add_theme_font_size_override("font_size", 14 if is_phone else 16)
			b_ip.add_theme_color_override("font_color", tokens["text_muted"])
			vb_ip.add_child(b_ip)
			var pick_ip := Button.new()
			pick_ip.text = "Browse Library"
			pick_ip.custom_minimum_size = Vector2(200 if is_phone else 220, 46 if is_phone else 52)
			pick_ip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			UITheme.apply_pill_button(pick_ip, tokens, true, 24)
			UITheme.mark_nav_silent(pick_ip)
			pick_ip.pressed.connect(_on_back_to_books_pressed)
			vb_ip.add_child(pick_ip)
			_cards_grid.add_child(empty_ip)
			return

		for item in in_progress_items:
			var cid := str(item["id"])
			var is_custom := bool(item.get("is_custom_photo", false))
			var prog := float(item.get("_progress", 0.0))
			var fallback_thumb := ""
			var item_dir := str(item.get("dir", ""))
			var thumb_candidates: Array[String] = [str(item.get("thumb_path", "")), item_dir + "/thumb.webp", item_dir + "/thumb.jpg", item_dir + "/art_color.webp", item_dir + "/art_color.jpg"]
			for cand_art in thumb_candidates:
				if cand_art.is_empty():
					continue
				if (cand_art.begins_with("res://") and ResourceLoader.exists(cand_art)) or FileAccess.file_exists(cand_art):
					fallback_thumb = cand_art
					break
			var user_thumb := "user://thumbs/%s.png" % cid
			var tex: Texture2D = _load_texture(user_thumb) if FileAccess.file_exists(user_thumb) else null
			if tex == null and not fallback_thumb.is_empty():
				tex = _load_texture(fallback_thumb)

			var card := PanelContainer.new()
			card.name = "InProgress_%s" % cid
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(0, 310) if is_phone else Vector2(280, 380)
			card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 14))

			var margin := MarginContainer.new()
			margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ip_pad := 14 if is_phone else 18
			margin.add_theme_constant_override("margin_left", ip_pad)
			margin.add_theme_constant_override("margin_right", ip_pad)
			margin.add_theme_constant_override("margin_top", ip_pad)
			margin.add_theme_constant_override("margin_bottom", ip_pad)
			card.add_child(margin)

			var vbox := VBoxContainer.new()
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_theme_constant_override("separation", 10)
			margin.add_child(vbox)

			var mat_frame := PanelContainer.new()
			mat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mat_frame.clip_contents = true
			mat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
			mat_frame.custom_minimum_size = Vector2(0, 185) if is_phone else Vector2(210, 210)
			var mat_style := StyleBoxFlat.new()
			mat_style.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
			mat_style.border_color = tokens.get("border", Color("#D9CEBE"))
			mat_style.set_border_width_all(1)
			mat_style.set_corner_radius_all(8)
			mat_style.set_content_margin_all(8)
			mat_frame.add_theme_stylebox_override("panel", mat_style)
			vbox.add_child(mat_frame)

			var thumb := TextureRect.new()
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if tex != null:
				thumb.texture = tex
			mat_frame.add_child(thumb)

			var title_lbl := Label.new()
			title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_lbl.text = str(item.get("title", cid))
			title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UITheme.apply_serif_title(title_lbl, 22)
			title_lbl.add_theme_color_override("font_color", tokens["text"])
			vbox.add_child(title_lbl)

			var prog_lbl := Label.new()
			prog_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			prog_lbl.text = "%d%% painted" % int(round(prog * 100.0))
			prog_lbl.add_theme_font_size_override("font_size", 14)
			prog_lbl.add_theme_color_override("font_color", tokens["text_muted"])
			vbox.add_child(prog_lbl)

			var action_row := HBoxContainer.new()
			action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			action_row.add_theme_constant_override("separation", 8)
			vbox.add_child(action_row)

			var cont_btn := Button.new()
			cont_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			cont_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cont_btn.text = "Continue"
			cont_btn.custom_minimum_size = Vector2(0, 46)
			UITheme.apply_pill_button(cont_btn, tokens, true, 20)
			UITheme.attach_button_feedback(cont_btn, false, true)
			var target_dir := str(item.get("dir", ""))
			cont_btn.pressed.connect(func() -> void:
				_open_canvas(target_dir)
			)
			action_row.add_child(cont_btn)

			if is_custom:
				var del_btn := Button.new()
				del_btn.name = "DeleteCustomPhoto_%s" % cid
				del_btn.mouse_filter = Control.MOUSE_FILTER_PASS
				del_btn.text = "Delete"
				del_btn.custom_minimum_size = Vector2(84, 46)
				UITheme.apply_pill_button(del_btn, tokens, false, 18)
				UITheme.attach_button_feedback(del_btn)
				var item_title := str(item.get("title", cid))
				del_btn.pressed.connect(func() -> void:
					AudioManager.play_button_tap()
					_confirm_delete_custom_photo(cid, item_title)
				)
				action_row.add_child(del_btn)

			_cards_grid.add_child(card)
		_animate_cards_stagger()
		return

	if finished_items.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.name = "MyArtEmptyCard"
		empty_card.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_my_art_empty_card(empty_card, is_phone)
		empty_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ec_pad := 20 if is_phone else 28
		margin.add_theme_constant_override("margin_left", ec_pad)
		margin.add_theme_constant_override("margin_right", ec_pad)
		margin.add_theme_constant_override("margin_top", ec_pad)
		margin.add_theme_constant_override("margin_bottom", ec_pad)
		empty_card.add_child(margin)
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 14)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		margin.add_child(vbox)

		var title_lbl := Label.new()
		title_lbl.text = "Your Finished Pictures"
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_serif_title(title_lbl, 22 if is_phone else 26)
		title_lbl.add_theme_color_override("font_color", tokens["text"])
		vbox.add_child(title_lbl)

		var body_lbl := Label.new()
		body_lbl.text = "When you finish a picture, it will be framed and kept here."
		body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_size_override("font_size", 14 if is_phone else 16)
		body_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		vbox.add_child(body_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "Pick a Picture"
		pick_btn.custom_minimum_size = Vector2(200 if is_phone else 220, 46 if is_phone else 52)
		pick_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		UITheme.apply_pill_button(pick_btn, tokens, true, 24)
		UITheme.mark_nav_silent(pick_btn)
		pick_btn.pressed.connect(_on_back_to_books_pressed)
		vbox.add_child(pick_btn)

		_cards_grid.add_child(empty_card)
		return

	for item in finished_items:
		var cid := str(item["id"])
		var fallback_thumb := str(item.get("thumb_path", str(item["dir"]) + "/thumb.webp"))
		var user_thumb := "user://thumbs/%s.png" % cid
		var tex: Texture2D = _load_texture(user_thumb) if _use_user_thumb(user_thumb, fallback_thumb) else null
		if tex == null:
			tex = _load_texture(fallback_thumb)

		var card := PanelContainer.new()
		card.name = "MyArt_%s" % cid
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 310) if is_phone else Vector2(280, 390)
		card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 14))

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ma_pad := 14 if is_phone else 18
		margin.add_theme_constant_override("margin_left", ma_pad)
		margin.add_theme_constant_override("margin_right", ma_pad)
		margin.add_theme_constant_override("margin_top", ma_pad)
		margin.add_theme_constant_override("margin_bottom", ma_pad)
		card.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 10 if is_phone else 12)
		margin.add_child(vbox)

		var mat_frame := PanelContainer.new()
		mat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat_frame.clip_contents = true
		mat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mat_frame.custom_minimum_size = Vector2(0, 185) if is_phone else Vector2(210, 210)
		var mat_style := StyleBoxFlat.new()
		mat_style.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
		mat_style.border_color = tokens.get("border", Color("#D9CEBE"))
		mat_style.set_border_width_all(1)
		mat_style.set_corner_radius_all(8)
		mat_style.set_content_margin_all(8)
		mat_frame.add_theme_stylebox_override("panel", mat_style)
		vbox.add_child(mat_frame)

		var thumb := TextureRect.new()
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if tex != null:
			thumb.texture = tex
		mat_frame.add_child(thumb)

		var title_row := HBoxContainer.new()
		title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_row.add_theme_constant_override("separation", 8)
		vbox.add_child(title_row)

		var seal_badge := _make_wax_seal_badge(tokens)
		title_row.add_child(seal_badge)

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.text = str(item.get("title", cid))
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_serif_title(title_lbl, 22)
		title_lbl.add_theme_color_override("font_color", tokens["text"])
		title_row.add_child(title_lbl)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 10)
		vbox.add_child(btn_row)

		var view_btn := Button.new()
		view_btn.text = "View"
		view_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 48)
		UITheme.apply_pill_button(view_btn, tokens, false, 20)
		view_btn.pressed.connect(func() -> void:
			_open_my_art_lightbox(item, tex)
		)
		btn_row.add_child(view_btn)

		var is_custom_fin := bool(item.get("is_custom_photo", false))
		var save_btn := Button.new()
		save_btn.text = "Save" if (is_phone and is_custom_fin) else "Save Picture"
		save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 48)
		UITheme.apply_pill_button(save_btn, tokens, true, 20)
		save_btn.pressed.connect(func() -> void:
			_on_save_picture_pressed(cid, fallback_thumb, save_btn)
		)
		btn_row.add_child(save_btn)

		if is_custom_fin:
			var del_fin_btn := Button.new()
			del_fin_btn.name = "DeleteCustomPhoto_%s" % cid
			del_fin_btn.text = "Delete"
			del_fin_btn.custom_minimum_size = Vector2(76 if is_phone else 82, 46 if is_phone else 48)
			UITheme.apply_pill_button(del_fin_btn, tokens, false, 18)
			var item_title_fin := str(item.get("title", cid))
			del_fin_btn.pressed.connect(func() -> void:
				AudioManager.play_button_tap()
				_confirm_delete_custom_photo(cid, item_title_fin)
			)
			btn_row.add_child(del_fin_btn)

		_cards_grid.add_child(card)
	_animate_cards_stagger()


## Empty states fill the width on phones; on iPad they sit centred at a calm
## reading width instead of hugging the top-left of an empty page.
func _style_my_art_empty_card(card: Control, is_phone: bool) -> void:
	_my_art_empty = true
	_cards_grid.columns = 1
	if is_phone:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 220)
	else:
		# EXPAND lets the single grid column take the full width; SHRINK_CENTER
		# then centres the card inside it.
		card.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		card.custom_minimum_size = Vector2(520, 260)


func _make_wax_seal_badge(tokens: Dictionary) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(28, 28)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#B54B3C")
	st.border_color = Color("#8D3529")
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	badge.add_theme_stylebox_override("panel", st)
	var icon_rect := TextureRect.new()
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(14, 14)
	icon_rect.modulate = UITheme.ON_ACCENT_LIGHT
	icon_rect.texture = UITheme.load_icon("check")
	badge.add_child(icon_rect)
	return badge


func _on_save_picture_pressed(cid: String, fallback_thumb: String, btn: Button) -> void:
	var exported := _save_framed_picture(cid, fallback_thumb)
	if exported.is_empty():
		return
	IOSBridge.share_image(exported)
	AudioManager.play_wax_seal()
	IOSBridge.trigger_haptic("success")
	UITheme.trigger_haptic(24, 0.65)
	if not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		var flash := ColorRect.new()
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash.color = Color(0.98, 0.96, 0.92, 0.0)
		add_child(flash)
		var ftw := flash.create_tween()
		ftw.tween_property(flash, "color:a", 0.22, 0.08).set_trans(Tween.TRANS_SINE)
		ftw.tween_property(flash, "color:a", 0.0, 0.16).set_trans(Tween.TRANS_SINE)
		ftw.tween_callback(func() -> void:
			if is_instance_valid(flash):
				flash.queue_free()
		)
	# The share sheet decides where it goes (and may be cancelled), so only say
	# it is ready, and put the button's own label back afterwards.
	if is_instance_valid(btn) and not btn.has_meta("_save_label"):
		btn.set_meta("_save_label", btn.text)
		btn.text = "Ready ✓"
		get_tree().create_timer(2.2).timeout.connect(func() -> void:
			if is_instance_valid(btn):
				btn.text = str(btn.get_meta("_save_label", "Save Picture"))
				btn.remove_meta("_save_label")
		)


func _save_framed_picture(cid: String, fallback_thumb: String) -> String:
	var safe_cid := cid.validate_filename()
	if safe_cid.is_empty():
		return ""
	var out_path := "user://exports/%s_framed.png" % safe_cid
	var src_img := Image.new()
	var err := ERR_FILE_NOT_FOUND
	# Prefer the full-resolution finished watercolor artwork over thumbnails or stale cached exports.
	var base_dir := fallback_thumb.get_base_dir()
	var art_candidates := [
		base_dir + "/art_color.webp",
		base_dir + "/art_color.png",
		base_dir + "/art_color.jpg",
	]
	for cand in art_candidates:
		if cand.begins_with("res://") and ResourceLoader.exists(cand):
			var res := ResourceLoader.load(cand)
			if res is Texture2D:
				var r_img := (res as Texture2D).get_image()
				if r_img != null and not r_img.is_empty():
					src_img = r_img.duplicate() as Image
					if src_img.is_compressed() and src_img.decompress() != OK:
						src_img = Image.new()
					else:
						if src_img.has_mipmaps():
							src_img.clear_mipmaps()
						err = OK
						break
		elif FileAccess.file_exists(cand):
			if src_img.load(cand) == OK and not src_img.is_empty():
				err = OK
				break
	if err != OK:
		if FileAccess.file_exists(out_path):
			return out_path
		var src_path := "user://thumbs/%s.png" % safe_cid
		if FileAccess.file_exists(src_path):
			err = src_img.load(src_path)
		elif fallback_thumb.begins_with("res://") and ResourceLoader.exists(fallback_thumb):
			var res := ResourceLoader.load(fallback_thumb)
			if res is Texture2D:
				var r_img := (res as Texture2D).get_image()
				if r_img != null and not r_img.is_empty():
					src_img = r_img
					if src_img.is_compressed():
						if src_img.decompress() != OK:
							return ""
					if src_img.has_mipmaps():
						src_img.clear_mipmaps()
					err = OK
			else:
				return ""
		else:
			var bytes := FileAccess.get_file_as_bytes(fallback_thumb)
			if bytes.is_empty():
				return ""
			err = src_img.load_webp_from_buffer(bytes) if fallback_thumb.to_lower().ends_with(".webp") else src_img.load_png_from_buffer(bytes)
	if err != OK or src_img.is_empty():
		return ""
	if src_img.get_format() != Image.FORMAT_RGB8:
		src_img.convert(Image.FORMAT_RGB8)
	var src_w := maxi(1, src_img.get_width())
	var src_h := maxi(1, src_img.get_height())
	var fit_scale := 864.0 / float(maxi(src_w, src_h))
	var draw_w := maxi(1, int(round(float(src_w) * fit_scale)))
	var draw_h := maxi(1, int(round(float(src_h) * fit_scale)))
	var ox := (1024 - draw_w) / 2
	var oy := (1024 - draw_h) / 2
	src_img.resize(draw_w, draw_h, Image.INTERPOLATE_BILINEAR)

	var framed := Image.create_empty(1024, 1024, false, Image.FORMAT_RGB8)
	framed.fill(Color("#FAF7F2"))
	var bevel := Color("#DFD5C5")
	for x in range(ox - 2, ox + draw_w + 2):
		framed.set_pixel(x, oy - 2, bevel)
		framed.set_pixel(x, oy + draw_h + 1, bevel)
	for y in range(oy - 2, oy + draw_h + 2):
		framed.set_pixel(ox - 2, y, bevel)
		framed.set_pixel(ox + draw_w + 1, y, bevel)
	framed.blit_rect(src_img, Rect2i(0, 0, draw_w, draw_h), Vector2i(ox, oy))

	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	if framed.save_png(out_path) != OK:
		return ""
	return out_path


func _open_my_art_lightbox(item: Dictionary, tex: Texture2D) -> void:
	var existing := get_node_or_null("MyArtLightbox")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	var tokens := GameState.get_tokens()
	var cid := str(item.get("id", ""))
	var fallback_thumb := str(item.get("thumb_path", str(item.get("dir", "")) + "/thumb.webp"))

	var overlay := ColorRect.new()
	overlay.name = "MyArtLightbox"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.06, 0.05, 0.72)
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var top_inset := float(insets.get("top", 0.0))
	var bottom_inset := float(insets.get("bottom", 0.0))
	var vp := size if size.x > 0.0 else get_viewport_rect().size
	var avail_w := maxf(240.0, vp.x - (28.0 if is_phone else 48.0))
	var avail_h := maxf(280.0, vp.y - top_inset - bottom_inset - (28.0 if is_phone else 64.0))

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(minf(avail_w, 560.0), minf(avail_h, 620.0))
	frame.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))
	center.add_child(frame)

	if DisplayServer.get_name() != "headless":
		overlay.color.a = 0.0
		frame.modulate.a = 0.0
		var dur := 0.18 if GameState.reduced_motion else 0.32
		var ltw := overlay.create_tween()
		ltw.set_parallel(true)
		ltw.set_trans(Tween.TRANS_QUINT)
		ltw.set_ease(Tween.EASE_OUT)
		ltw.tween_property(overlay, "color:a", 0.72, dur)
		ltw.tween_property(frame, "modulate:a", 1.0, dur)
		if not GameState.reduced_motion:
			frame.pivot_offset = frame.custom_minimum_size * 0.5
			frame.resized.connect(func() -> void:
				if is_instance_valid(frame):
					frame.pivot_offset = frame.size * 0.5
			)
			frame.scale = Vector2(0.95, 0.95)
			ltw.tween_property(frame, "scale", Vector2.ONE, dur)

	var margin := MarginContainer.new()
	var lb_pad := 16 if is_phone else 24
	margin.add_theme_constant_override("margin_left", lb_pad)
	margin.add_theme_constant_override("margin_right", lb_pad)
	margin.add_theme_constant_override("margin_top", lb_pad)
	margin.add_theme_constant_override("margin_bottom", lb_pad)
	frame.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12 if is_phone else 14)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = str(item.get("title", cid))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title_lbl, 22 if is_phone else 26)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var img_rect := TextureRect.new()
	img_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img_rect.texture = tex
	vbox.add_child(img_rect)

	if not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		var breath_tween := overlay.create_tween().set_loops()
		breath_tween.tween_method(
			func(v: float) -> void:
				img_rect.modulate = Color(v, v, v, 1.0),
			0.96, 1.02, 2.8
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		breath_tween.tween_method(
			func(v: float) -> void:
				img_rect.modulate = Color(v, v, v, 1.0),
			1.02, 0.96, 2.8
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var btn_row := HBoxContainer.new()
	var lb_phone := UITheme.is_phone_portrait(self)
	btn_row.add_theme_constant_override("separation", 8 if lb_phone else 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(0 if lb_phone else 120, 46 if lb_phone else 50)
	if lb_phone:
		close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pill_button(close_btn, tokens, false, 18 if lb_phone else 22)
	close_btn.pressed.connect(func() -> void:
		overlay.queue_free()
	)
	btn_row.add_child(close_btn)

	var paint_again_btn := Button.new()
	paint_again_btn.text = "Paint Again"
	paint_again_btn.custom_minimum_size = Vector2(0 if lb_phone else 150, 46 if lb_phone else 50)
	if lb_phone:
		paint_again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pill_button(paint_again_btn, tokens, false, 18 if lb_phone else 22)
	UITheme.attach_button_feedback(paint_again_btn)
	paint_again_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		var existing_confirm: Node = overlay.get_node_or_null("PaintAgainConfirm")
		if existing_confirm != null:
			return
		var confirm_scrim := ColorRect.new()
		confirm_scrim.name = "PaintAgainConfirm"
		confirm_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		confirm_scrim.color = Color(0.08, 0.06, 0.05, 0.62)
		confirm_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		overlay.add_child(confirm_scrim)

		var confirm_center := CenterContainer.new()
		confirm_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		confirm_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		confirm_scrim.add_child(confirm_center)

		var confirm_card := PanelContainer.new()
		confirm_card.custom_minimum_size = Vector2(minf(380.0, maxf(280.0, size.x - 48.0)), 0)
		confirm_card.mouse_filter = Control.MOUSE_FILTER_STOP
		var confirm_style := UITheme.make_paper_card(tokens, 20)
		confirm_style.shadow_size = 18
		confirm_style.shadow_color = Color(0.0, 0.0, 0.0, 0.18)
		confirm_style.shadow_offset = Vector2(0, 8)
		confirm_card.add_theme_stylebox_override("panel", confirm_style)
		confirm_center.add_child(confirm_card)

		confirm_scrim.gui_input.connect(func(ev: InputEvent) -> void:
			var tapped := false
			var ev_pos := Vector2.ZERO
			if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					tapped = true
					ev_pos = mb.position
			elif ev is InputEventScreenTouch:
				var te := ev as InputEventScreenTouch
				if te.pressed:
					tapped = true
					ev_pos = te.position
			if tapped and not confirm_card.get_global_rect().has_point(confirm_scrim.get_global_transform() * ev_pos):
				confirm_scrim.queue_free()
		)

		var cm := MarginContainer.new()
		cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cm.add_theme_constant_override("margin_left", 20 if lb_phone else 28)
		cm.add_theme_constant_override("margin_right", 20 if lb_phone else 28)
		cm.add_theme_constant_override("margin_top", 20 if lb_phone else 24)
		cm.add_theme_constant_override("margin_bottom", 20 if lb_phone else 24)
		confirm_card.add_child(cm)

		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 14)
		cm.add_child(cv)

		var c_title := Label.new()
		c_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c_title.text = "Start Fresh?"
		c_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_serif_title(c_title, 24)
		c_title.add_theme_color_override("font_color", tokens["text"])
		cv.add_child(c_title)

		var c_body := Label.new()
		c_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c_body.text = "This will delete your saved progress and reset this painting to start over."
		c_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_body.add_theme_font_size_override("font_size", 15)
		c_body.add_theme_color_override("font_color", tokens["text_muted"])
		cv.add_child(c_body)

		var c_btns := HBoxContainer.new()
		c_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c_btns.alignment = BoxContainer.ALIGNMENT_CENTER
		c_btns.add_theme_constant_override("separation", 12)
		cv.add_child(c_btns)

		var cancel_btn := Button.new()
		cancel_btn.text = "Cancel"
		cancel_btn.custom_minimum_size = Vector2(0 if lb_phone else 130, 44)
		if lb_phone:
			cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
		UITheme.attach_button_feedback(cancel_btn)
		cancel_btn.pressed.connect(func() -> void:
			AudioManager.play_button_tap()
			confirm_scrim.queue_free()
		)
		c_btns.add_child(cancel_btn)

		var reset_btn := Button.new()
		reset_btn.name = "ConfirmPaintAgainButton"
		reset_btn.text = "Reset & Paint"
		reset_btn.custom_minimum_size = Vector2(0 if lb_phone else 148, 44)
		if lb_phone:
			reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_pill_button(reset_btn, tokens, true, 18)
		UITheme.attach_button_feedback(reset_btn)
		reset_btn.pressed.connect(func() -> void:
			GameState.save_submission_state(cid, {
				"canvas_id": cid,
				"mode": "paint_by_number",
				"region_state": {},
				"history": [],
				"updated_at_ms": int(Time.get_unix_time_from_system() * 1000.0),
			}, "paint_by_number")
			GameState.set_canvas_completion(cid, 0.0)
			var thumb_path := "user://thumbs/%s.png" % cid
			if FileAccess.file_exists(thumb_path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(thumb_path))
			_invalidate_tex_cache_for_canvas(cid)
			overlay.queue_free()
			var target_dir := str(item.get("dir", ""))
			if not target_dir.is_empty():
				_open_canvas(target_dir)
		)
		c_btns.add_child(reset_btn)
	)
	btn_row.add_child(paint_again_btn)

	var save_btn := Button.new()
	save_btn.text = "Save" if lb_phone else "Save Picture"
	save_btn.custom_minimum_size = Vector2(0 if lb_phone else 160, 46 if lb_phone else 50)
	if lb_phone:
		save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pill_button(save_btn, tokens, true, 18 if lb_phone else 22)
	save_btn.pressed.connect(func() -> void:
		_on_save_picture_pressed(cid, fallback_thumb, save_btn)
	)
	btn_row.add_child(save_btn)


func _animate_view_switch(slide_dir: float, scroll_to: int = 0) -> void:
	_switch_gen += 1
	var my_gen := _switch_gen
	if _switch_tween != null and _switch_tween.is_valid():
		_switch_tween.kill()
		_switch_tween = null
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_suppress_card_stagger = true
		_build_current_view()
		_suppress_card_stagger = false
		_update_studio_tab_bar_theme()
		_cards_scroll.scroll_vertical = 0
		if scroll_to > 0:
			_restore_home_scroll(scroll_to)
		_transitioning_view = false
		return
	if not _transitioning_view:
		_cards_scroll_base_x = _cards_scroll.position.x
	_transitioning_view = true
	var orig_x := _cards_scroll_base_x
	var tw_out := create_tween()
	_switch_tween = tw_out
	tw_out.set_parallel(true)
	tw_out.tween_property(_cards_scroll, "modulate:a", 0.0, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_out.tween_property(_cards_scroll, "position:x", orig_x + slide_dir * 14.0, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished
	if not is_inside_tree() or my_gen != _switch_gen:
		return

	_suppress_card_stagger = true
	_build_current_view()
	_suppress_card_stagger = false
	_update_studio_tab_bar_theme()
	_cards_scroll.scroll_vertical = 0
	if scroll_to > 0:
		await _restore_home_scroll(scroll_to)
		if not is_inside_tree() or my_gen != _switch_gen:
			return
	_cards_scroll.position.x = orig_x - slide_dir * 14.0

	var tw_in := create_tween()
	_switch_tween = tw_in
	tw_in.set_parallel(true)
	tw_in.tween_property(_cards_scroll, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_cards_scroll, "position:x", orig_x, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	if not is_inside_tree() or my_gen != _switch_gen:
		return
	_switch_tween = null
	_transitioning_view = false


func _build_cards() -> void:
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	var tier2_unlocked := GameState.is_tier2_recommended_unlocked()
	var newly_id := GameState.newly_completed_canvas_id

	var is_hero_pack := (_active_pack_id == "hero_studio")
	var is_store_pack := not GameState.get_store_pack_meta(_active_pack_id).is_empty()
	var is_owned := GameState.all_worlds_unlocked_for_preview or is_hero_pack or (is_store_pack and GameState.has_store_pack(_active_pack_id)) or GameState.has_pack(_active_pack_id)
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
		var progress := GameState.get_canvas_completion(cid)
		var is_completed := progress >= 0.999
		var thumb_path := str(item.get("thumb_path", str(item["dir"]) + "/thumb.webp"))
		var user_thumb_path := "user://thumbs/%s.png" % cid
		var tex: Texture2D = null
		if ((is_hero_pack or is_store_pack) and is_completed or not (is_hero_pack or is_store_pack)) and _use_user_thumb(user_thumb_path, thumb_path):
			tex = _load_texture(user_thumb_path)
		if tex == null:
			tex = _load_texture(thumb_path)
		var animate_from_zero := (cid == newly_id and progress > 0.0)
		var region_count := int(item.get("region_count", 0))
		var is_locked := false if (is_hero_pack or is_store_pack) else GameState.is_canvas_locked(cid, idx)
		var unlock_cost := GameState.get_canvas_unlock_cost(region_count)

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
			idx,
			is_locked,
			unlock_cost
		)
		card.open_requested.connect(_open_canvas)
		card.unlock_early_toggled.connect(_on_card_unlock_early)
		card.unlock_coins_requested.connect(func(c_id: String, r_cnt: int) -> void:
			if _unlock_in_flight:
				return
			var cost := GameState.get_canvas_unlock_cost(r_cnt)
			if GameState.coins >= cost:
				_unlock_in_flight = true
				AudioManager.play_wax_seal()
				var state := {"done": false}
				var commit_fn := func() -> void:
					if state["done"]:
						return
					state["done"] = true
					_unlock_in_flight = false
					GameState.unlock_canvas_with_coins(c_id, r_cnt)
				if is_instance_valid(card):
					card.tree_exiting.connect(commit_fn, CONNECT_ONE_SHOT)
					card.play_unlock_ceremony(commit_fn)
				else:
					commit_fn.call()
			else:
				UITheme.pulse_scale(_coin_pill, 1.08, 0.18)
				AudioManager.play_button_tap()
		)
		card.unlock_ad_requested.connect(func(c_id: String) -> void:
			var do_unlock := func() -> void:
				var state := {"done": false}
				var commit_fn := func() -> void:
					if state["done"]:
						return
					state["done"] = true
					GameState.unlock_canvas_with_ad(c_id)
				if is_instance_valid(card):
					card.tree_exiting.connect(commit_fn, CONNECT_ONE_SHOT)
					card.play_unlock_ceremony(commit_fn)
				else:
					commit_fn.call()
			if GameState.has_studio_pass():
				do_unlock.call()
			else:
				_show_studio_pass_confirm(do_unlock)
		)
	if not newly_id.is_empty():
		GameState.newly_completed_canvas_id = ""
	_animate_cards_stagger()


func _animate_cards_stagger() -> void:
	if _suppress_card_stagger or _cards_grid == null or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	var i := 0
	for child in _cards_grid.get_children():
		if child is CanvasItem:
			var ci := child as CanvasItem
			if i >= 12:
				ci.modulate.a = 1.0
				i += 1
				continue
			ci.modulate.a = 0.0
			var delay := minf(float(i) * 0.025, 0.22)
			var tw := ci.create_tween()
			tw.tween_property(ci, "modulate:a", 1.0, 0.26).set_delay(delay).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			i += 1


func _update_grid_columns() -> void:
	var w := size.x
	if _view_mode == "shop" or _view_mode == "daily" or _view_mode == "create":
		_cards_grid.columns = 1
		return
	if _view_mode == "worlds":
		if _world_books_empty:
			_cards_grid.columns = 1
			return
		if _home_browse_mode == "packages" and not _showing_framed_only:
			_cards_grid.columns = 2 if w >= 720.0 or _packs_two_up else 1
			return
		if w < 720.0:
			_cards_grid.columns = 2
		elif w < 1040.0:
			_cards_grid.columns = 3
		else:
			_cards_grid.columns = 4
		return
	if _view_mode == "my_art" and _my_art_empty:
		_cards_grid.columns = 1
		return
	if _view_mode == "gallery" and (_active_pack_id == "hero_studio" or not GameState.get_store_pack_meta(_active_pack_id).is_empty()):
		if w < 720.0:
			_cards_grid.columns = 2
		elif w < 1040.0:
			_cards_grid.columns = 3
		else:
			_cards_grid.columns = 4
		return
	if w < 720.0:
		_cards_grid.columns = 1
	elif w < 1080.0:
		_cards_grid.columns = 2
	else:
		_cards_grid.columns = 3


func _on_viewport_resized() -> void:
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var bottom_bar_visible := _nav_pill.visible or (_studio_tab_bar != null and _studio_tab_bar.visible)
	var bottom_margin := (78 if is_phone else 80) if bottom_bar_visible else 24
	if is_phone:
		UITheme.apply_safe_margin(_margin, insets, 14, 6, 14, bottom_margin)
	else:
		UITheme.apply_safe_margin(_margin, insets, 36, 16, 36, bottom_margin)
	var vbox := $Margin/VBox as VBoxContainer
	if vbox != null:
		vbox.add_theme_constant_override("separation", 8 if is_phone else 12)
	var header := $Margin/VBox/Header as HBoxContainer
	if header != null:
		header.add_theme_constant_override("separation", 8 if is_phone else 10)
	var cards_margin := $Margin/VBox/CardsScroll/CardsMargin as MarginContainer
	if cards_margin != null:
		if is_phone:
			cards_margin.add_theme_constant_override("margin_left", 2)
			cards_margin.add_theme_constant_override("margin_right", 2)
			cards_margin.add_theme_constant_override("margin_top", 4)
			cards_margin.add_theme_constant_override("margin_bottom", 12)
		else:
			# Same 2 pt as phones: cards line up with the title and filter row
			# (the 8 pt card shadow fades out within that edge).
			cards_margin.add_theme_constant_override("margin_left", 2)
			cards_margin.add_theme_constant_override("margin_right", 2)
			cards_margin.add_theme_constant_override("margin_top", 12)
			cards_margin.add_theme_constant_override("margin_bottom", 18)
	if _cards_grid != null:
		_cards_grid.add_theme_constant_override("h_separation", 12 if is_phone else 18)
		_cards_grid.add_theme_constant_override("v_separation", 12 if is_phone else 18)
	var bottom_pad := float(insets.get("bottom", 0.0))
	_nav_pill.offset_top = -72.0 - bottom_pad
	_nav_pill.offset_bottom = -18.0 - bottom_pad
	_sync_category_bar_layout()
	_update_header_for_view()
	_update_studio_tab_bar_theme()
	_center_studio_tab_bar()
	_update_my_studio_bar_theme()
	_sync_profile_drawer()
	if _coin_pill != null:
		_coin_pill.custom_minimum_size = Vector2(72, 44) if is_phone else Vector2(96, 44)
	if _settings_btn != null:
		var tokens := GameState.get_tokens()
		_settings_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(118, 44)
		UITheme.set_button_icon(_settings_btn, "profile", tokens, false, is_phone)
		_settings_btn.text = "" if is_phone else "Settings"
	if _back_to_books_btn != null:
		var tokens := GameState.get_tokens()
		_back_to_books_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(0, 44)
		UITheme.set_button_icon(_back_to_books_btn, "back", tokens, false, is_phone)
		_back_to_books_btn.text = "" if is_phone else "Library"
	if _dust_motes != null:
		_dust_motes.position = Vector2(size.x * 0.28, size.y * 0.24)
		_dust_motes.emission_rect_extents = Vector2(maxf(180.0, size.x * 0.28), maxf(140.0, size.y * 0.24))
	_update_grid_columns()
	_update_hide_completed_btn_text()
	if is_instance_valid(_pack_preview_modal_layer) and not _pack_preview_pack.is_empty():
		_show_store_pack_preview(_pack_preview_pack, false)


func _invalidate_tex_cache_path(path: String) -> void:
	if path.is_empty():
		return
	if _tex_cache.has(path):
		_tex_cache.erase(path)
		_tex_cache_order.erase(path)


func _invalidate_tex_cache_for_canvas(canvas_id: String) -> void:
	if canvas_id.is_empty():
		return
	_invalidate_tex_cache_path("user://thumbs/%s.png" % canvas_id)
	var custom_marker := "custom_canvases/%s/" % canvas_id
	var keys_to_drop: Array[String] = []
	for key in _tex_cache.keys():
		var k := str(key)
		if k.contains(custom_marker):
			keys_to_drop.append(k)
	for k in keys_to_drop:
		_invalidate_tex_cache_path(k)


func _cache_texture_put(res_path: String, tex: Texture2D) -> void:
	if res_path.is_empty() or tex == null:
		return
	if _tex_cache.has(res_path):
		_tex_cache_order.erase(res_path)
	elif _tex_cache.size() >= TEX_CACHE_MAX and not _tex_cache_order.is_empty():
		var oldest: String = str(_tex_cache_order.pop_front())
		_tex_cache.erase(oldest)
	_tex_cache[res_path] = tex
	_tex_cache_order.append(res_path)


func _load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		var cached: Texture2D = _tex_cache[res_path] as Texture2D
		if cached != null:
			_tex_cache_order.erase(res_path)
			_tex_cache_order.append(res_path)
			return cached
		_invalidate_tex_cache_path(res_path)
	if res_path.begins_with("res://") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			var loaded_tex := res as Texture2D
			_cache_texture_put(res_path, loaded_tex)
			return loaded_tex
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var lower_path := res_path.to_lower()
	var err := OK
	if lower_path.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	elif lower_path.ends_with(".jpg") or lower_path.ends_with(".jpeg"):
		err = img.load_jpg_from_buffer(bytes)
	else:
		err = img.load_png_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache_texture_put(res_path, tex)
	return tex


var _odr_download_in_flight: bool = false
var _odr_pending_pack_id: String = ""
var _odr_pending_canvas_id: String = ""


func _open_canvas(canvas_dir: String) -> void:
	var meta_path := canvas_dir + "/meta.json"
	if not FileAccess.file_exists(meta_path) and canvas_dir.begins_with(AssetCache.RES_PACKS_DIR):
		var rel := canvas_dir.substr(AssetCache.RES_PACKS_DIR.length())
		var parts := rel.split("/", false)
		if parts.size() >= 3 and parts[1] == "canvases":
			var pack_id := parts[0]
			var canvas_id := parts[2]
			if pack_id != "hero_studio":
				_download_and_open_odr_pack(pack_id, canvas_id)
				return
	GameState.active_daily_mode = false
	if _view_mode != "daily":
		GameState.active_daily_calendar_date = ""
	GameState.selected_canvas_dir = canvas_dir
	var title := ""
	if FileAccess.file_exists(meta_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			title = str(parsed.get("title", ""))
	GameState.set_last_canvas(canvas_dir, title)
	_capture_home_return_state()
	TransitionManager.transition_to_scene("res://scenes/canvas/canvas_view.tscn", title)


## Remembers where Home was (session only) so Back from the painting returns there.
func _capture_home_return_state() -> void:
	GameState.home_return_state = {
		"view_mode": _view_mode,
		"pack_id": _active_pack_id,
		"browse_mode": _home_browse_mode,
		"category": _active_category,
		"framed_only": _showing_framed_only,
		"my_studio_filter": _my_studio_filter,
		"scroll": _cards_scroll.scroll_vertical if _cards_scroll != null else 0,
		"pack_return": _pack_return,
	}


## Applies and clears the state saved by _capture_home_return_state.
## Returns the scroll offset to restore, or -1 when there was nothing to apply.
func _apply_home_return_state() -> int:
	var st: Dictionary = GameState.home_return_state
	if st.is_empty():
		return -1
	GameState.home_return_state = {}
	var mode := str(st.get("view_mode", "worlds"))
	var pack_id := str(st.get("pack_id", "hero_studio"))
	if mode == "gallery":
		if pack_id == "hero_studio" or not GameState.get_store_pack_meta(pack_id).is_empty():
			_active_pack_id = pack_id
		else:
			mode = "worlds"
	elif mode == "daily" and not GameState.daily_studio_enabled:
		mode = "worlds"
	elif not mode in ["worlds", "daily", "create", "shop", "my_art"]:
		mode = "worlds"
	_view_mode = mode
	_pack_return = st.get("pack_return", {}) if mode == "gallery" else {}
	GameState.last_home_pack_id = _active_pack_id if mode == "gallery" else ""
	var browse := str(st.get("browse_mode", "packages"))
	_home_browse_mode = browse if browse in ["packages", "all"] else "packages"
	_active_category = str(st.get("category", "All"))
	_showing_framed_only = bool(st.get("framed_only", false))
	_my_studio_filter = str(st.get("my_studio_filter", ""))
	return maxi(0, int(st.get("scroll", 0)))


## The grid gets its final height over a few frames (cards resize deferred).
func _restore_home_scroll(target: int) -> void:
	for i in range(8):
		await get_tree().process_frame
		if not is_inside_tree() or _cards_scroll == null:
			return
		_cards_scroll.scroll_vertical = target
		if i >= 2 and _cards_scroll.scroll_vertical == target:
			return


func _resolve_pack_display_title(pack_id: String) -> String:
	for p in GameState.get_store_painting_packs():
		if str(p.get("id", "")) == pack_id:
			var t := str(p.get("title", "")).strip_edges()
			if not t.is_empty():
				return t
	return "Painting Pack"


func _download_and_open_odr_pack(pack_id: String, canvas_id: String) -> void:
	if _odr_download_in_flight:
		return
	_odr_download_in_flight = true
	_odr_pending_pack_id = pack_id
	_odr_pending_canvas_id = canvas_id
	IOSBridge.trigger_haptic("selection")
	var pack_title := _resolve_pack_display_title(pack_id)
	TransitionManager.show_download_overlay(pack_title, "Preparing download...", "DOWNLOADING RESOURCES", IOSBridge.cancel_odr)
	if not IOSBridge.odr_pack_progress.is_connected(_on_odr_pack_progress):
		IOSBridge.odr_pack_progress.connect(_on_odr_pack_progress)
	if not IOSBridge.odr_pack_ready.is_connected(_on_odr_pack_ready):
		IOSBridge.odr_pack_ready.connect(_on_odr_pack_ready)
	IOSBridge.request_odr_pack(pack_id)


func _on_odr_pack_progress(prog_pack_id: String, fraction: float) -> void:
	if prog_pack_id != _odr_pending_pack_id:
		return
	var pct := clampi(int(round(fraction * 100.0)), 6, 99)
	var msg := "Extracting paintings..." if fraction >= 0.90 else ("Downloading... %d%%" % pct)
	TransitionManager.set_download_progress(maxf(0.06, fraction), msg)


func _on_odr_pack_ready(ready_pack_id: String, status: String, err: String) -> void:
	if ready_pack_id != _odr_pending_pack_id:
		return
	if IOSBridge.odr_pack_progress.is_connected(_on_odr_pack_progress):
		IOSBridge.odr_pack_progress.disconnect(_on_odr_pack_progress)
	if IOSBridge.odr_pack_ready.is_connected(_on_odr_pack_ready):
		IOSBridge.odr_pack_ready.disconnect(_on_odr_pack_ready)
	var pack_id := _odr_pending_pack_id
	var canvas_id := _odr_pending_canvas_id
	_odr_download_in_flight = false
	_odr_pending_pack_id = ""
	_odr_pending_canvas_id = ""
	if status == "ok":
		AssetCache.invalidate_pack_cache(pack_id)
		var resolved_dir := AssetCache.get_canvas_dir(pack_id, canvas_id)
		TransitionManager.set_download_progress(1.0, "Opening painting...")
		await TransitionManager.hide_download_overlay()
		if FileAccess.file_exists(resolved_dir + "/meta.json"):
			_open_canvas(resolved_dir)
	elif err == "cancelled":
		await TransitionManager.hide_download_overlay()
	else:
		TransitionManager.set_download_progress(0.0, "Download failed: %s" % (err if not err.is_empty() else "Check connection and try again."))
		await get_tree().create_timer(1.6).timeout
		if not is_inside_tree():
			return
		await TransitionManager.hide_download_overlay()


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
	title.text = "Book Ready" if is_owned else "Book Locked"
	UITheme.apply_serif_title(title, 22)
	title.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", tokens["text_muted"])
	if is_owned:
		body.text = "New pictures arriving soon."
		vbox.add_child(body)
	else:
		body.text = "Unlock this book to paint its pictures."
		vbox.add_child(body)

	return card


func _on_atlas_pressed() -> void:
	_set_profile_drawer_open(false)
	_status_chip.text = ""


func _on_daily_pressed() -> void:
	_set_profile_drawer_open(false)
	GameState.active_daily_mode = false
	TransitionManager.transition_to_scene("res://scenes/daily_battle/daily_battle.tscn", "Daily Battle")


func _on_party_pressed() -> void:
	_set_profile_drawer_open(false)
	TransitionManager.transition_to_scene("res://scenes/party/party_view.tscn", "Studio Party")


func _on_packs_pressed() -> void:
	_on_shop_pressed()


func _on_profile_pressed() -> void:
	_set_profile_drawer_open(not _profile_drawer.visible)


var _drawer_tween: Tween = null


func _set_profile_drawer_open(open: bool) -> void:
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	if not open:
		_profile_drawer.visible = false
		_drawer_scrim.visible = false
		return
	_profile_drawer.visible = true
	_drawer_scrim.visible = true
	_sync_profile_drawer()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_profile_drawer.modulate.a = 1.0
		_profile_drawer.scale = Vector2.ONE
		return
	_profile_drawer.pivot_offset = _profile_drawer.size * 0.5
	_profile_drawer.modulate.a = 0.0
	_profile_drawer.scale = Vector2(0.96, 0.96)
	_drawer_tween = create_tween()
	_drawer_tween.set_parallel(true)
	_drawer_tween.tween_property(_profile_drawer, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(_profile_drawer, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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


func _on_magnifying_glass_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.magnifying_loupe_enabled = pressed


## Two-tap confirm: first tap arms for 4s, second tap erases everything and restarts fresh.
func _on_reset_progress_pressed() -> void:
	AudioManager.play_button_tap()
	if not _reset_armed:
		_reset_armed = true
		_reset_progress_btn.text = "Tap again to erase everything"
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(_reset_progress_btn) and _reset_armed:
				_reset_armed = false
				_reset_progress_btn.text = "Reset All Progress"
		)
		return
	_reset_armed = false
	GameState.reset_all_progress()
	get_tree().call_deferred("reload_current_scene")


func _on_handedness_pressed() -> void:
	GameState.palette_on_right = not GameState.palette_on_right
	_sync_profile_drawer()


func _on_unlock_early_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.unlock_early = pressed


func _ensure_hide_completed_check() -> void:
	if _hide_completed_check != null and is_instance_valid(_hide_completed_check):
		return
	var drawer_vbox := _profile_drawer.get_node_or_null("DrawerMargin/DrawerVBox")
	if drawer_vbox == null:
		return
	_hide_completed_check = CheckButton.new()
	_hide_completed_check.name = "HideCompletedCheck"
	_hide_completed_check.text = "Hide Completed Paintings"
	_hide_completed_check.custom_minimum_size = Vector2(0, 44)
	_hide_completed_check.focus_mode = Control.FOCUS_NONE
	drawer_vbox.add_child(_hide_completed_check)
	if _magnifying_glass_check != null and _magnifying_glass_check.get_parent() == drawer_vbox:
		drawer_vbox.move_child(_hide_completed_check, _magnifying_glass_check.get_index() + 1)
	_hide_completed_check.toggled.connect(_on_hide_completed_check_toggled)


func _on_hide_completed_check_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.hide_completed_canvases = pressed


func _on_ambient_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.ambient_enabled = pressed


func _on_haptics_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.haptics_enabled = pressed


func _on_card_unlock_early() -> void:
	GameState.unlock_early = true


## Night Mode always emits settings_changed right after this, and that handler
## rebuilds the view and the pack preview; doing it here too built Home twice.
func _on_theme_changed(_is_night: bool) -> void:
	_apply_theme()


## The first Keychain/iCloud read can finish without changing anything; the
## shop still needs a rebuild to show or hide the welcome gift card.
func _on_grants_changed(ownership_changed: bool) -> void:
	if not ownership_changed and _view_mode == "shop":
		_build_current_view()


func _on_settings_changed() -> void:
	_sync_profile_drawer()
	# An in-place rebuild (a setting, coins, progress) must not replay the card fade-in.
	var was_suppressed := _suppress_card_stagger
	_suppress_card_stagger = true
	_build_current_view()
	_suppress_card_stagger = was_suppressed
	_apply_atmosphere_uniforms()
	_update_coin_pill()
	if is_instance_valid(_pack_preview_modal_layer) and not _pack_preview_pack.is_empty():
		_show_store_pack_preview(_pack_preview_pack, false)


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
	var show_social := GameState.packs_store_enabled or GameState.daily_enabled or GameState.party_enabled
	_display_name_row.visible = show_social
	# Hide developer/obsolete rows cleanly in the gallery modal sheet
	_stamps_label.visible = false
	_apple_signin_btn.visible = false
	_unlock_early_check.visible = false
	_handedness_btn.visible = false

	_drawer_title.text = "Settings"
	_display_name_edit.text = GameState.display_name
	_stamps_label.text = "Stamps: %d" % GameState.palette_stamps
	_apple_signin_btn.disabled = not GameState.apple_signin_enabled
	_apple_signin_btn.text = "Sign in with Apple"
	_night_check.button_pressed = GameState.night_mode
	_reduced_motion_check.button_pressed = GameState.reduced_motion
	_colorblind_check.button_pressed = GameState.colorblind_symbols
	_magnifying_glass_check.button_pressed = GameState.magnifying_loupe_enabled
	if _hide_completed_check != null:
		_hide_completed_check.button_pressed = GameState.hide_completed_canvases
	_handedness_btn.text = "Palette Side: Right" if GameState.palette_on_right else "Palette Side: Left"
	_unlock_early_check.button_pressed = GameState.unlock_early
	_ambient_check.button_pressed = GameState.ambient_enabled
	_haptics_check.button_pressed = GameState.haptics_enabled
	_syncing_drawer = false

	# Keep Settings modal sheet centered and clamped to viewport safe area
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var top_inset := float(insets.get("top", 0.0))
	var bottom_inset := float(insets.get("bottom", 0.0))
	var vp_size := size if size.x > 0.0 else get_viewport_rect().size
	var sheet_w := minf(vp_size.x - 28.0, 440.0) if is_phone else 440.0
	var drawer_margin := _profile_drawer.get_node_or_null("DrawerMargin") as MarginContainer
	if drawer_margin != null:
		var dm_pad := 18 if is_phone else 28
		drawer_margin.add_theme_constant_override("margin_left", dm_pad)
		drawer_margin.add_theme_constant_override("margin_right", dm_pad)
		drawer_margin.add_theme_constant_override("margin_top", dm_pad)
		drawer_margin.add_theme_constant_override("margin_bottom", dm_pad)
		var existing_scroll := drawer_margin.find_child("DrawerScroll", true, false) as ScrollContainer
		var raw_vbox := drawer_margin.get_node_or_null("DrawerVBox") as VBoxContainer
		if existing_scroll == null and raw_vbox != null:
			# Title and close button stay fixed above the scrolling rows, so the
			# sheet can always be closed after scrolling down to About & Help.
			var column := VBoxContainer.new()
			column.name = "DrawerColumn"
			column.add_theme_constant_override("separation", raw_vbox.get_theme_constant("separation"))
			var sc := ScrollContainer.new()
			sc.name = "DrawerScroll"
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			drawer_margin.remove_child(raw_vbox)
			raw_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			drawer_margin.add_child(column)
			for fixed_name in ["DrawerHeader", "HeaderSep"]:
				var fixed := raw_vbox.get_node_or_null(fixed_name)
				if fixed != null:
					raw_vbox.remove_child(fixed)
					column.add_child(fixed)
			column.add_child(sc)
			SmoothScroll.attach(sc)
			sc.add_child(raw_vbox)
	if _close_drawer_btn != null:
		_close_drawer_btn.custom_minimum_size = Vector2(44, 44)

	_ensure_profile_sfx_toggle()
	_ensure_profile_about_section()

	_profile_drawer.reset_size()
	var max_h := maxf(240.0, vp_size.y - top_inset - bottom_inset - (32.0 if is_phone else 48.0))
	var content_vbox := _profile_drawer.find_child("DrawerVBox", true, false) as Control
	var desired_h := (content_vbox.get_combined_minimum_size().y + (36.0 if is_phone else 56.0)) if content_vbox != null else _profile_drawer.get_combined_minimum_size().y
	var drawer_column := _profile_drawer.find_child("DrawerColumn", true, false) as VBoxContainer
	if drawer_column != null and content_vbox != null:
		var column_sep := float(drawer_column.get_theme_constant("separation"))
		for fixed_child in drawer_column.get_children():
			if fixed_child is Control and fixed_child.name != "DrawerScroll" and (fixed_child as Control).visible:
				desired_h += (fixed_child as Control).get_combined_minimum_size().y + column_sep
	var min_h := minf(desired_h, max_h)
	var safe_center_y := top_inset + (vp_size.y - top_inset - bottom_inset) * 0.5
	var offset_y := safe_center_y - vp_size.y * 0.5
	if min_h > 0.0:
		_profile_drawer.offset_left = -sheet_w * 0.5
		_profile_drawer.offset_right = sheet_w * 0.5
		_profile_drawer.offset_top = offset_y - min_h * 0.5
		_profile_drawer.offset_bottom = offset_y + min_h * 0.5


func _ensure_profile_sfx_toggle() -> void:
	var content_vbox := _profile_drawer.find_child("DrawerVBox", true, false) as VBoxContainer
	if content_vbox == null:
		return
	var tokens := GameState.get_tokens()
	var sfx_chk := content_vbox.get_node_or_null("SfxCheck") as CheckButton
	if sfx_chk == null:
		sfx_chk = CheckButton.new()
		sfx_chk.name = "SfxCheck"
		sfx_chk.text = "Sound"
		sfx_chk.custom_minimum_size = Vector2(0, 44)
		sfx_chk.toggled.connect(func(pressed: bool) -> void:
			if not _syncing_drawer:
				GameState.muted = not pressed
		)
		content_vbox.add_child(sfx_chk)
		var amb_idx := _ambient_check.get_index() if _ambient_check != null and _ambient_check.get_parent() == content_vbox else -1
		if amb_idx >= 0:
			content_vbox.move_child(sfx_chk, amb_idx)
	_syncing_drawer = true
	sfx_chk.button_pressed = not GameState.muted
	_syncing_drawer = false
	sfx_chk.add_theme_color_override("font_color", tokens["text"])
	sfx_chk.add_theme_color_override("font_hover_color", tokens["text"])
	sfx_chk.add_theme_color_override("font_pressed_color", tokens["text"])


func _ensure_profile_about_section() -> void:
	var content_vbox := _profile_drawer.find_child("DrawerVBox", true, false) as VBoxContainer
	if content_vbox == null:
		return
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	var existing := content_vbox.get_node_or_null("AboutSep")
	if existing == null:
		var sep := HSeparator.new()
		sep.name = "AboutSep"
		content_vbox.add_child(sep)

		var sec_lbl := Label.new()
		sec_lbl.name = "AboutSectionLabel"
		sec_lbl.text = "ABOUT & HELP"
		sec_lbl.add_theme_font_size_override("font_size", 11)
		content_vbox.add_child(sec_lbl)

		var grid := GridContainer.new()
		grid.name = "AboutButtonsGrid"
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		content_vbox.add_child(grid)

		var btn_defs := [
			["AboutHowToPlayBtn", "How to Play", _on_about_how_to_play_pressed],
			["AboutCreditsBtn", "Credits", _on_about_credits_pressed],
			["AboutPrivacyBtn", "Privacy Policy", _on_about_privacy_pressed],
			["AboutSupportBtn", "Support", _on_about_support_pressed],
			["AboutRateBtn", "Rate Chalkin", _on_about_rate_pressed],
		]
		for bd in btn_defs:
			var b := Button.new()
			b.name = bd[0]
			b.text = bd[1]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, UITheme.MIN_TAP)
			b.pressed.connect(bd[2])
			grid.add_child(b)

		var ver_lbl := Label.new()
		ver_lbl.name = "AboutVersionLabel"
		ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ver_lbl.add_theme_font_size_override("font_size", 12)
		var app_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
		ver_lbl.text = "Chalkin v%s" % app_ver
		content_vbox.add_child(ver_lbl)

	# Keep theme & touch sizes fresh on every sync / theme switch
	var sec := content_vbox.get_node_or_null("AboutSectionLabel") as Label
	if sec != null:
		sec.add_theme_color_override("font_color", tokens["text_muted"])
	var ver := content_vbox.get_node_or_null("AboutVersionLabel") as Label
	if ver != null:
		ver.add_theme_color_override("font_color", tokens["text_muted"])
	var grid_node := content_vbox.get_node_or_null("AboutButtonsGrid") as GridContainer
	if grid_node != null:
		for child in grid_node.get_children():
			var b := child as Button
			if b != null:
				b.custom_minimum_size = Vector2(0, UITheme.MIN_TAP)
				UITheme.apply_pill_button(b, tokens, false, 14)
	# The destructive Reset row lives at the very bottom, under About & Help,
	# just above the version line.
	var reset_sep := content_vbox.get_node_or_null("ResetSep")
	var ver_node := content_vbox.get_node_or_null("AboutVersionLabel")
	if reset_sep != null and _reset_progress_btn != null and ver_node != null:
		content_vbox.move_child(reset_sep, -1)
		content_vbox.move_child(_reset_progress_btn, -1)
		content_vbox.move_child(ver_node, -1)


func _on_about_how_to_play_pressed() -> void:
	var body := (
		"1. Pick a color from the palette rail and tap matching numbered areas to paint with watercolor washes.\n\n"
		+ "2. Pinch to zoom and drag with one finger (or two) to reach small details. Turn on Magnifying Glass in Settings for precision taps.\n\n"
		+ "3. Stuck on a tiny spot? Tap the Hint button to glide straight to the next unpainted region of your selected color.\n\n"
		+ "4. Turn your own photos into private, paintable pages in Create Studio — processed 100% on your device.\n\n"
		+ "5. Use Night Mode for cozy late-night painting and Reduced Motion for gentler transitions."
	)
	_show_info_modal("How to Play", body)


func _on_about_credits_pressed() -> void:
	var app_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var body := (
		"Chalkin v%s\n" % app_ver
		+ "Created by Omer Gruia\n\n"
		+ "Audio & Accessibility\n"
		+ "Procedural ambient soundscapes, CoreHaptics-ready feedback, Colorblind Symbols, and Night Mode.\n\n"
		+ "Open-Source Licenses\n"
		+ "Built with Godot Engine (MIT License).\n"
		+ "Copyright (c) 2014-present Godot Engine contributors.\n"
		+ "Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\n"
		+ "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies.\n\n"
		+ "Typography (SIL Open Font License 1.1)\n"
		+ "Lora — Copyright (c) The Lora Project Authors.\n"
		+ "Plus Jakarta Sans — Copyright (c) The Plus Jakarta Sans Project Authors.\n\n"
		+ "Thank you for painting with Chalkin."
	)
	_show_info_modal("Credits & Licenses", body)


func _on_about_privacy_pressed() -> void:
	var body := (
		"Chalkin is designed to be calm, private, and 100% ad-free.\n\n"
		+ "• No Ads & No Tracking: We do not include ad networks, cross-app trackers, or third-party analytics.\n\n"
		+ "• On-Device Photos: Create from Photo runs entirely on your iPhone or iPad. Your photos are never uploaded to any server.\n\n"
		+ "• Local Storage: Painting progress, coins, hints, and preferences are stored locally on your device.\n\n"
		+ "• Free Gift Packs: A small record of which free pack you chose, and when, is kept on your device and in the iOS Keychain. If iCloud is on, it is also kept in your private iCloud storage. It holds no personal information and is never sent to us.\n\n"
		+ "• In-App Purchases: Optional packs and the Lifetime Studio Pass are processed securely by Apple.\n\n"
		+ "Questions? Contact theinformationaction@gmail.com"
	)
	_show_info_modal("Privacy Policy", body)


func _on_about_support_pressed() -> void:
	var app_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var mail_url := "mailto:theinformationaction@gmail.com?subject=Chalkin%%20Support%%20(v%s)" % app_ver.uri_encode()
	var body := (
		"Need help, found a bug, or have a painting idea?\n\n"
		+ "Email: theinformationaction@gmail.com\n\n"
		+ "Please include your device model and Chalkin version (v%s) so we can help quickly." % app_ver
	)
	_show_info_modal("Support", body, "Email Support", func() -> void:
		OS.shell_open(mail_url)
	)


func _on_about_rate_pressed() -> void:
	IOSBridge.request_review()
	_show_shop_toast("Thanks for supporting Chalkin!")
	if _shop_toast != null and is_instance_valid(_shop_toast):
		_shop_toast.move_to_front()


func _show_info_modal(title_text: String, body_text: String, action_label: String = "", action_cb: Callable = Callable()) -> void:
	var existing := get_node_or_null("SettingsInfoModal")
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var vp_size := size if size.x > 0.0 else get_viewport_rect().size
	var modal_w := minf(vp_size.x - 32.0, 460.0)
	var max_h := maxf(260.0, vp_size.y - float(insets.get("top", 0.0)) - float(insets.get("bottom", 0.0)) - 48.0)

	var overlay := ColorRect.new()
	overlay.name = "SettingsInfoModal"
	overlay.color = Color(0.08, 0.07, 0.06, 0.56)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			overlay.queue_free()
	)
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(modal_w, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = tokens.get("surface", Color("#FBF8F1"))
	sb.border_color = tokens.get("border", Color("#D8CFC0"))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(20)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var margin := MarginContainer.new()
	var pad := 20 if is_phone else 26
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", pad)
	margin.add_theme_constant_override("margin_bottom", pad)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = title_text
	UITheme.apply_serif_title(title_lbl, 22 if is_phone else 24)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.custom_minimum_size = Vector2(0, minf(320.0, max_h - 140.0))
	SmoothScroll.attach(sc)
	vbox.add_child(sc)

	var body_lbl := Label.new()
	body_lbl.text = body_text
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_lbl.add_theme_font_size_override("font_size", 14)
	body_lbl.add_theme_color_override("font_color", tokens["text"])
	sc.add_child(body_lbl)
	# As tall as the text, up to the screen; only longer text scrolls.
	var body_max := maxf(120.0, max_h - 170.0)
	body_lbl.resized.connect(func() -> void:
		sc.custom_minimum_size.y = minf(body_lbl.get_combined_minimum_size().y, body_max)
	)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	if not action_label.is_empty() and action_cb.is_valid():
		var act_btn := Button.new()
		act_btn.text = action_label
		act_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_btn.custom_minimum_size = Vector2(0, UITheme.MIN_TAP)
		UITheme.apply_pill_button(act_btn, tokens, false, 15)
		act_btn.pressed.connect(action_cb)
		btn_row.add_child(act_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, UITheme.MIN_TAP)
	UITheme.apply_pill_button(close_btn, tokens, true, 16)
	close_btn.pressed.connect(func() -> void:
		overlay.queue_free()
	)
	btn_row.add_child(close_btn)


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
	if _botanical_overlay != null:
		_botanical_overlay.is_night = GameState.night_mode
		_botanical_overlay.reduced_motion = GameState.reduced_motion
		_botanical_overlay.queue_redraw()


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	if _scroll_handle != null:
		_scroll_handle.refresh_theme()
	_bg_rect.color = tokens["bg"]
	_apply_atmosphere_uniforms()

	_update_header_for_view()
	_update_category_bar_theme()
	_update_my_studio_bar_theme()
	_update_studio_tab_bar_theme()
	call_deferred("_center_studio_tab_bar")
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_subtitle_label.add_theme_color_override("font_color", tokens["text_muted"])
	_status_chip.add_theme_color_override("font_color", tokens["accent"])
	UITheme.apply_serif_title(_drawer_title, 26)
	_drawer_title.add_theme_color_override("font_color", tokens["text"])
	_stamps_label.add_theme_color_override("font_color", tokens["accent"])

	_nav_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	var drawer_style := UITheme.make_paper_card(tokens, 20)
	drawer_style.shadow_size = 18
	drawer_style.shadow_color = Color(0.0, 0.0, 0.0, 0.16)
	drawer_style.shadow_offset = Vector2(0, 8)
	_profile_drawer.add_theme_stylebox_override("panel", drawer_style)
	var border_col: Color = tokens.get("border", Color(0.5, 0.45, 0.4))
	var sep_style := StyleBoxLine.new()
	sep_style.color = Color(border_col.r, border_col.g, border_col.b, 0.12)
	sep_style.thickness = 1
	var drawer_vbox := _profile_drawer.find_child("DrawerVBox", true, false)
	if drawer_vbox != null:
		for child in drawer_vbox.get_children():
			if child is HSeparator:
				(child as HSeparator).add_theme_stylebox_override("separator", sep_style)
			elif child is Label and child.name.ends_with("SectionLabel"):
				(child as Label).add_theme_color_override("font_color", tokens["text_muted"])
	var header_sep := _profile_drawer.find_child("HeaderSep", true, false) as HSeparator
	if header_sep != null:
		header_sep.add_theme_stylebox_override("separator", sep_style)

	var is_phone := UITheme.is_phone_portrait(self)
	UITheme.apply_pill_button(_back_to_books_btn, tokens, false, 22)
	UITheme.set_button_icon(_back_to_books_btn, "back", tokens, false, is_phone)
	_back_to_books_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(0, 44)
	_back_to_books_btn.text = "" if is_phone else "Library"
	if _create_photo_header_btn != null:
		_create_photo_header_btn.visible = false
	_coin_pill.custom_minimum_size = Vector2(72, 44) if is_phone else Vector2(96, 44)
	_coin_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pill_button(_coin_pill, tokens, false, 21)
	_coin_pill.add_theme_color_override("icon_normal_color", Color.WHITE)
	_coin_pill.add_theme_color_override("icon_hover_color", Color.WHITE)
	_coin_pill.add_theme_color_override("icon_pressed_color", Color.WHITE)
	_update_coin_pill()
	_shop_btn.visible = false
	_my_art_btn.visible = false
	_settings_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(118, 44)
	_settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pill_button(_settings_btn, tokens, false, 21)
	UITheme.set_button_icon(_settings_btn, "profile", tokens, false, is_phone)
	_settings_btn.text = "" if is_phone else "Settings"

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

	UITheme.apply_pill_button(_close_drawer_btn, tokens, false, 20)
	UITheme.set_button_icon(_close_drawer_btn, "close", tokens, false, true)
	UITheme.apply_pill_button(_handedness_btn, tokens, false, 16)
	UITheme.apply_pill_button(_apple_signin_btn, tokens, false, 16)
	UITheme.apply_danger_button(_reset_progress_btn, tokens, 16, "clear")

	var theme_checks: Array = [_night_check, _reduced_motion_check, _colorblind_check, _magnifying_glass_check, _unlock_early_check, _ambient_check, _haptics_check]
	if _hide_completed_check != null:
		theme_checks.append(_hide_completed_check)
	for chk in theme_checks:
		chk.add_theme_color_override("font_color", tokens["text"])
		chk.add_theme_color_override("font_hover_color", tokens["text"])
		chk.add_theme_color_override("font_pressed_color", tokens["text"])
	_ensure_profile_sfx_toggle()
	_ensure_profile_about_section()


func _ensure_create_photo_header_btn() -> void:
	if _create_photo_header_btn != null and is_instance_valid(_create_photo_header_btn):
		return
	var header := $Margin/VBox/Header as HBoxContainer
	if header == null:
		return
	var tokens := GameState.get_tokens()
	_create_photo_header_btn = Button.new()
	_create_photo_header_btn.name = "CreatePhotoHeaderButton"
	_create_photo_header_btn.text = "+ Photo"
	_create_photo_header_btn.custom_minimum_size = Vector2(96, 44)
	_create_photo_header_btn.focus_mode = Control.FOCUS_NONE
	_create_photo_header_btn.visible = (_view_mode == "worlds")
	UITheme.apply_pill_button(_create_photo_header_btn, tokens, false, 18)
	UITheme.attach_button_feedback(_create_photo_header_btn)
	_create_photo_header_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_open_create_photo_flow()
	)
	header.add_child(_create_photo_header_btn)
	if _coin_pill != null and _coin_pill.get_parent() == header:
		header.move_child(_create_photo_header_btn, _coin_pill.get_index())


## One short line in every state, so the card never grows wider than the page.
func _photo_badge_text() -> String:
	if GameState.has_studio_pass():
		return "Unlimited"
	if GameState.is_next_custom_photo_free():
		return "First photo free"
	return "Studio Pass · %s" % GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)


func _ensure_create_photo_studio_card(tokens: Dictionary) -> void:
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	if _create_photo_studio_card != null and is_instance_valid(_create_photo_studio_card):
		var badge_lbl := _create_photo_studio_card.find_child("CreatePhotoBadgeLabel", true, false) as Label
		if badge_lbl != null:
			badge_lbl.text = _photo_badge_text()
		return

	_create_photo_studio_card = PanelContainer.new()
	_create_photo_studio_card.name = "CreatePhotoStudioCard"
	_create_photo_studio_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_photo_studio_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_create_photo_studio_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var card_sb := UITheme.make_paper_card(tokens, 16)
	card_sb.bg_color = Color(0.976, 0.945, 0.894) if not GameState.night_mode else Color(0.22, 0.19, 0.16)
	card_sb.border_color = Color(0.81, 0.67, 0.48, 0.55)
	card_sb.set_border_width_all(1)
	_create_photo_studio_card.add_theme_stylebox_override("panel", card_sb)

	var is_phone := UITheme.is_phone_portrait(self)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm_pad := 14 if is_phone else 18
	m.add_theme_constant_override("margin_left", cm_pad)
	m.add_theme_constant_override("margin_right", cm_pad)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	_create_photo_studio_card.add_child(m)

	if is_phone:
		var outer_vb := VBoxContainer.new()
		outer_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer_vb.add_theme_constant_override("separation", 10)
		m.add_child(outer_vb)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_theme_constant_override("separation", 8)
		outer_vb.add_child(top_row)

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.text = "+ Create from Photo"
		# A long price must shorten the title, never widen the page.
		title_lbl.clip_text = true
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UITheme.apply_serif_title(title_lbl, 19)
		title_lbl.add_theme_color_override("font_color", tokens["text"])
		top_row.add_child(title_lbl)

		var badge_pill := PanelContainer.new()
		badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bp_sb := StyleBoxFlat.new()
		bp_sb.bg_color = Color(0.84, 0.72, 0.50, 0.22)
		bp_sb.set_corner_radius_all(10)
		bp_sb.set_content_margin_all(5)
		badge_pill.add_theme_stylebox_override("panel", bp_sb)
		top_row.add_child(badge_pill)

		var badge_lbl := Label.new()
		badge_lbl.name = "CreatePhotoBadgeLabel"
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.text = _photo_badge_text()
		badge_lbl.add_theme_font_size_override("font_size", 11)
		badge_lbl.add_theme_color_override("font_color", tokens["accent"])
		badge_pill.add_child(badge_lbl)

		var sub_lbl := Label.new()
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = "Turn any photo into a Chalkin painting"
		sub_lbl.add_theme_font_size_override("font_size", 13)
		sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		outer_vb.add_child(sub_lbl)

		var go_btn := Button.new()
		go_btn.text = "Create"
		go_btn.custom_minimum_size = Vector2(0, 44)
		go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go_btn.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(go_btn, tokens, true, 18)
		UITheme.attach_button_feedback(go_btn, false, true)
		go_btn.pressed.connect(func() -> void:
			_on_studio_tab_pressed("create")
		)
		outer_vb.add_child(go_btn)
	else:
		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 14)
		m.add_child(hbox)

		var text_vb := VBoxContainer.new()
		text_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.add_theme_constant_override("separation", 4)
		hbox.add_child(text_vb)

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.text = "+ Create from Photo"
		UITheme.apply_serif_title(title_lbl, 22)
		title_lbl.add_theme_color_override("font_color", tokens["text"])
		text_vb.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = "Turn any photo into a Chalkin painting"
		sub_lbl.add_theme_font_size_override("font_size", 14)
		sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		text_vb.add_child(sub_lbl)

		var right_vb := VBoxContainer.new()
		right_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		right_vb.add_theme_constant_override("separation", 6)
		hbox.add_child(right_vb)

		var badge_pill := PanelContainer.new()
		badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bp_sb := StyleBoxFlat.new()
		bp_sb.bg_color = Color(0.84, 0.72, 0.50, 0.22)
		bp_sb.set_corner_radius_all(10)
		bp_sb.set_content_margin_all(6)
		badge_pill.add_theme_stylebox_override("panel", bp_sb)
		right_vb.add_child(badge_pill)

		var badge_lbl := Label.new()
		badge_lbl.name = "CreatePhotoBadgeLabel"
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.text = _photo_badge_text()
		badge_lbl.add_theme_font_size_override("font_size", 12)
		badge_lbl.add_theme_color_override("font_color", tokens["accent"])
		badge_pill.add_child(badge_lbl)

		var go_btn := Button.new()
		go_btn.text = "Create"
		go_btn.custom_minimum_size = Vector2(110, 44)
		go_btn.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(go_btn, tokens, true, 18)
		UITheme.attach_button_feedback(go_btn, false, true)
		go_btn.pressed.connect(func() -> void:
			_on_studio_tab_pressed("create")
		)
		right_vb.add_child(go_btn)

	# On release, and only for a real tap: a scroll that starts on the card must not open it.
	_create_photo_studio_card.gui_input.connect(func(ev: InputEvent) -> void:
		var released := false
		if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
			released = (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (ev as InputEventMouseButton).pressed
		elif ev is InputEventScreenTouch:
			released = not (ev as InputEventScreenTouch).pressed
		if released and TapGuard.is_tap():
			_on_studio_tab_pressed("create")
	)

	vbox.add_child(_create_photo_studio_card)
	if _my_studio_bar != null and _my_studio_bar.get_parent() == vbox:
		vbox.move_child(_create_photo_studio_card, _my_studio_bar.get_index())


func _close_photo_modal() -> void:
	if _photo_modal_layer != null and is_instance_valid(_photo_modal_layer):
		_photo_modal_layer.queue_free()
	_photo_modal_layer = null
	_photo_prep_build_btn = null
	_photo_prep_status_lbl = null
	_photo_prep_controls.clear()


func _open_create_photo_flow() -> void:
	_close_photo_modal()
	var tokens := GameState.get_tokens()
	_photo_modal_layer = CanvasLayer.new()
	_photo_modal_layer.name = "PhotoSourceModalLayer"
	_photo_modal_layer.layer = 30
	add_child(_photo_modal_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.05, 0.04, 0.55)
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_close_photo_modal()
	)
	_photo_modal_layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_modal_layer.add_child(center)

	var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(vp_w - 32.0, 420.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m.add_child(vb)

	var title := Label.new()
	title.text = "Create from Photo"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title, 26)
	title.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Processed 100% privately on your device."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", tokens["text_muted"])
	vb.add_child(sub)

	var lib_btn := Button.new()
	lib_btn.text = "Choose from Photos"
	lib_btn.custom_minimum_size = Vector2(0, 50)
	lib_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(lib_btn, tokens, true, 20)
	UITheme.attach_button_feedback(lib_btn)
	lib_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
		IOSBridge.request_photo_pick("library")
	)
	vb.add_child(lib_btn)

	var cam_btn := Button.new()
	cam_btn.text = "Take a Photo"
	cam_btn.custom_minimum_size = Vector2(0, 50)
	cam_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(cam_btn, tokens, false, 20)
	UITheme.attach_button_feedback(cam_btn)
	cam_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
		IOSBridge.request_photo_pick("camera")
	)
	vb.add_child(cam_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(0, 44)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
	)
	vb.add_child(cancel_btn)


func _on_ios_photo_picked(status: String, path_or_error: String) -> void:
	if status == "ok":
		_show_photo_prep_modal(path_or_error)
	elif status == "error":
		_show_shop_toast(path_or_error if not path_or_error.is_empty() else "Could not load photo.")


func _analyze_photo_complexity(img: Image) -> int:
	if img == null or img.is_empty():
		return 1
	var sample := img.duplicate() as Image
	if sample.is_compressed():
		sample.decompress()
	sample.resize(96, 128, Image.INTERPOLATE_BILINEAR)
	var w := sample.get_width()
	var h := sample.get_height()
	if w < 4 or h < 4:
		return 1

	var lumas := PackedFloat32Array()
	lumas.resize(w * h)
	var bins := PackedInt32Array()
	bins.resize(64)
	for y in range(h):
		for x in range(w):
			var c := sample.get_pixel(x, y)
			lumas[y * w + x] = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			var bi := clampi(int(c.r * 3.99), 0, 3) * 16 + clampi(int(c.g * 3.99), 0, 3) * 4 + clampi(int(c.b * 3.99), 0, 3)
			bins[bi] += 1

	var edge_px := 0
	var total_inner := (w - 1) * (h - 1)
	for y in range(h - 1):
		for x in range(w - 1):
			var l := lumas[y * w + x]
			var grad := absf(lumas[y * w + (x + 1)] - l) + absf(lumas[(y + 1) * w + x] - l)
			if grad > 0.14:
				edge_px += 1

	var edge_ratio := float(edge_px) / maxf(1.0, float(total_inner))
	var min_bin_px := int(float(w * h) * 0.006)
	var rich_bins := 0
	for b in bins:
		if b >= min_bin_px:
			rich_bins += 1

	var score := edge_ratio * 2.2 + (float(rich_bins) / 30.0) * 0.45
	if score < 0.42:
		return 0 # Breeze
	if score >= 0.72:
		return 2 # Masterpiece
	return 1 # Relaxing


func _show_photo_prep_modal(preview_path: String) -> void:
	_close_photo_modal()
	# Native writes every picked photo to the same path; a cached texture would be the previous photo.
	_invalidate_tex_cache_path(preview_path)
	var tex := _load_texture(preview_path)
	if tex == null:
		_show_shop_toast("Could not load photo preview.")
		return

	var tokens := GameState.get_tokens()
	_photo_modal_layer = CanvasLayer.new()
	_photo_modal_layer.name = "PhotoPrepModalLayer"
	_photo_modal_layer.layer = 30
	add_child(_photo_modal_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.05, 0.04, 0.58)
	_photo_modal_layer.add_child(scrim)

	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var vp := size if size.x > 0.0 else get_viewport_rect().size
	var m_left := int(float(insets.get("left", 0.0))) + (14 if is_phone else 24)
	var m_right := int(float(insets.get("right", 0.0))) + (14 if is_phone else 24)
	var m_top := int(float(insets.get("top", 0.0))) + (14 if is_phone else 24)
	var m_bottom := int(float(insets.get("bottom", 0.0))) + (14 if is_phone else 24)
	var avail_w := maxf(260.0, vp.x - float(m_left + m_right))
	var avail_h := maxf(360.0, vp.y - float(m_top + m_bottom))

	var safe_wrap := MarginContainer.new()
	safe_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_wrap.add_theme_constant_override("margin_left", m_left)
	safe_wrap.add_theme_constant_override("margin_right", m_right)
	safe_wrap.add_theme_constant_override("margin_top", m_top)
	safe_wrap.add_theme_constant_override("margin_bottom", m_bottom)
	_photo_modal_layer.add_child(safe_wrap)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_wrap.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(avail_w, 480.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_global_theme(card, tokens)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var m := MarginContainer.new()
	var pp_pad_h := 16 if is_phone else 24
	var pp_pad_v := 16 if is_phone else 22
	m.add_theme_constant_override("margin_left", pp_pad_h)
	m.add_theme_constant_override("margin_right", pp_pad_h)
	m.add_theme_constant_override("margin_top", pp_pad_v)
	m.add_theme_constant_override("margin_bottom", pp_pad_v)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10 if is_phone else 12)
	m.add_child(vb)

	var title_lbl := Label.new()
	title_lbl.text = "Frame Your Painting"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title_lbl, 22 if is_phone else 24)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(title_lbl)

	var title_edit := LineEdit.new()
	title_edit.placeholder_text = "Name your painting..."
	title_edit.text = "My Photo"
	title_edit.custom_minimum_size = Vector2(0, 42)
	vb.add_child(title_edit)

	var frame_h := clampf(avail_h * 0.42, 180.0, 300.0) if is_phone else 360.0
	var frame_w := (frame_h * 0.75) if is_phone else 270.0
	var crop_frame := Panel.new()
	crop_frame.custom_minimum_size = Vector2(frame_w, frame_h)
	crop_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crop_frame.clip_contents = true
	crop_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
	frame_sb.border_color = tokens.get("border", Color("#D9CEBE"))
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(10)
	crop_frame.add_theme_stylebox_override("panel", frame_sb)
	vb.add_child(crop_frame)

	var preview_rect := TextureRect.new()
	preview_rect.texture = tex
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_SCALE
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crop_frame.add_child(preview_rect)

	var img_w := maxf(1.0, float(tex.get_width()))
	var img_h := maxf(1.0, float(tex.get_height()))
	var base_scale := maxf(frame_w / img_w, frame_h / img_h)
	var crop_state := {
		"zoom": 1.0,
		"pan": Vector2.ZERO,
		"dragging": false,
		"crop_x": 0.0,
		"crop_y": 0.0,
		"crop_w": 1.0,
		"crop_h": 1.0,
	}

	var update_crop := func() -> void:
		var z := float(crop_state["zoom"])
		var disp_w := img_w * base_scale * z
		var disp_h := img_h * base_scale * z
		var max_pan_x := maxf(0.0, (disp_w - frame_w) * 0.5)
		var max_pan_y := maxf(0.0, (disp_h - frame_h) * 0.5)
		var pan: Vector2 = crop_state["pan"]
		pan.x = clampf(pan.x, -max_pan_x, max_pan_x)
		pan.y = clampf(pan.y, -max_pan_y, max_pan_y)
		crop_state["pan"] = pan
		var img_pos := Vector2((frame_w - disp_w) * 0.5, (frame_h - disp_h) * 0.5) + pan
		preview_rect.position = img_pos
		preview_rect.size = Vector2(disp_w, disp_h)
		var cx := clampf(-img_pos.x / disp_w, 0.0, 1.0)
		var cy := clampf(-img_pos.y / disp_h, 0.0, 1.0)
		crop_state["crop_x"] = cx
		crop_state["crop_y"] = cy
		crop_state["crop_w"] = clampf(frame_w / disp_w, 0.0, 1.0 - cx)
		crop_state["crop_h"] = clampf(frame_h / disp_h, 0.0, 1.0 - cy)
	update_crop.call()

	crop_frame.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).device != InputEvent.DEVICE_ID_EMULATION:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				crop_state["dragging"] = mb.pressed
		elif ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			crop_state["dragging"] = st.pressed and not st.canceled
		elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and bool(crop_state["dragging"]):
			crop_state["pan"] = (crop_state["pan"] as Vector2) + (ev as InputEventMouseMotion).relative
			update_crop.call()
		elif ev is InputEventScreenDrag and bool(crop_state["dragging"]):
			crop_state["pan"] = (crop_state["pan"] as Vector2) + (ev as InputEventScreenDrag).relative
			update_crop.call()
	)
	crop_frame.mouse_exited.connect(func() -> void:
		crop_state["dragging"] = false
	)

	var zoom_row := HBoxContainer.new()
	zoom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	zoom_row.add_theme_constant_override("separation", 10)
	vb.add_child(zoom_row)

	var zoom_out_btn := Button.new()
	zoom_out_btn.text = "−"
	zoom_out_btn.custom_minimum_size = Vector2(44, 44)
	zoom_out_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(zoom_out_btn, tokens, false, 16)
	zoom_out_btn.pressed.connect(func() -> void:
		crop_state["zoom"] = maxf(1.0, float(crop_state["zoom"]) - 0.25)
		update_crop.call()
	)
	zoom_row.add_child(zoom_out_btn)

	var zoom_reset_btn := Button.new()
	zoom_reset_btn.text = "Reset"
	zoom_reset_btn.custom_minimum_size = Vector2(76, 44)
	zoom_reset_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(zoom_reset_btn, tokens, false, 16)
	zoom_reset_btn.pressed.connect(func() -> void:
		crop_state["zoom"] = 1.0
		crop_state["pan"] = Vector2.ZERO
		update_crop.call()
	)
	zoom_row.add_child(zoom_reset_btn)

	var zoom_in_btn := Button.new()
	zoom_in_btn.text = "+"
	zoom_in_btn.custom_minimum_size = Vector2(44, 44)
	zoom_in_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(zoom_in_btn, tokens, false, 16)
	zoom_in_btn.pressed.connect(func() -> void:
		crop_state["zoom"] = minf(3.0, float(crop_state["zoom"]) + 0.25)
		update_crop.call()
	)
	zoom_row.add_child(zoom_in_btn)

	var presets := [
		{"name": "Breeze", "colors": 12, "regions": 95},
		{"name": "Relaxing", "colors": 16, "regions": 185},
		{"name": "Masterpiece", "colors": 22, "regions": 270},
	]
	var recommended_idx := _analyze_photo_complexity(tex.get_image())
	var selected_preset := {"idx": recommended_idx}
	var preset_buttons: Array[Button] = []
	var preset_row := HBoxContainer.new()
	preset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preset_row.add_theme_constant_override("separation", 8)
	vb.add_child(preset_row)

	var refresh_presets := func() -> void:
		for i in range(preset_buttons.size()):
			UITheme.apply_pill_button(preset_buttons[i], tokens, i == int(selected_preset["idx"]), 16)

	for i in range(presets.size()):
		var p: Dictionary = presets[i]
		var pbtn := Button.new()
		pbtn.text = str(p["name"])
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0, 42 if is_phone else 40)
		pbtn.focus_mode = Control.FOCUS_NONE
		if is_phone:
			pbtn.add_theme_font_size_override("font_size", 13)
		var idx := i
		pbtn.pressed.connect(func() -> void:
			AudioManager.play_button_tap()
			selected_preset["idx"] = idx
			refresh_presets.call()
		)
		preset_row.add_child(pbtn)
		preset_buttons.append(pbtn)
	refresh_presets.call()

	_photo_prep_status_lbl = Label.new()
	_photo_prep_status_lbl.text = ""
	_photo_prep_status_lbl.visible = false
	_photo_prep_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_prep_status_lbl.add_theme_font_size_override("font_size", 14)
	_photo_prep_status_lbl.add_theme_color_override("font_color", tokens["accent"])
	vb.add_child(_photo_prep_status_lbl)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vb.add_child(action_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(92, 46) if is_phone else Vector2(110, 48)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
	)
	action_row.add_child(cancel_btn)

	_photo_prep_build_btn = Button.new()
	_photo_prep_build_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_prep_build_btn.custom_minimum_size = Vector2(0, 46 if is_phone else 48)
	_photo_prep_build_btn.focus_mode = Control.FOCUS_NONE
	if GameState.has_studio_pass():
		_photo_prep_build_btn.text = "Create Painting"
	elif GameState.is_next_custom_photo_free():
		_photo_prep_build_btn.text = "Create Painting · Free"
	else:
		_photo_prep_build_btn.text = "Unlock Unlimited · %s" % GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)
	UITheme.apply_pill_button(_photo_prep_build_btn, tokens, true, 20)
	UITheme.attach_button_feedback(_photo_prep_build_btn)
	action_row.add_child(_photo_prep_build_btn)

	_photo_prep_controls = [zoom_out_btn, zoom_reset_btn, zoom_in_btn, title_edit, cancel_btn, _photo_prep_build_btn]
	for pb in preset_buttons:
		_photo_prep_controls.append(pb)

	_photo_prep_build_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		var p_info: Dictionary = presets[int(selected_preset["idx"])]
		var painting_title := title_edit.text.strip_edges()
		if painting_title.is_empty():
			painting_title = "My Photo"
		var start_fn := func() -> void:
			_start_custom_photo_build(
				preview_path,
				painting_title,
				str(p_info["name"]),
				float(crop_state["crop_x"]),
				float(crop_state["crop_y"]),
				float(crop_state["crop_w"]),
				float(crop_state["crop_h"]),
				int(p_info["colors"]),
				int(p_info["regions"])
			)
		if GameState.has_studio_pass() or GameState.is_next_custom_photo_free():
			start_fn.call()
		else:
			_show_studio_pass_confirm(start_fn)
	)


func _start_custom_photo_build(
	src_path: String,
	painting_title: String,
	difficulty: String,
	crop_x: float,
	crop_y: float,
	crop_w: float,
	crop_h: float,
	target_colors: int,
	max_regions: int
) -> void:
	for ctrl in _photo_prep_controls:
		if is_instance_valid(ctrl):
			if ctrl is Button:
				(ctrl as Button).disabled = true
			elif ctrl is LineEdit:
				(ctrl as LineEdit).editable = false
	if _photo_prep_status_lbl != null and is_instance_valid(_photo_prep_status_lbl):
		_photo_prep_status_lbl.text = "Preparing watercolor paper..."
		_photo_prep_status_lbl.visible = true

	var ts := int(Time.get_unix_time_from_system())
	var canvas_id := "custom_%d" % ts
	var out_user_dir := AssetCache.CUSTOM_CANVASES_DIR + canvas_id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_user_dir))

	_pending_custom_photo_meta = {
		"id": canvas_id,
		"dir": out_user_dir,
		"title": painting_title,
		"difficulty": difficulty,
		"region_count": max_regions,
	}

	var params := {
		"src_path": ProjectSettings.globalize_path(src_path),
		"out_dir": ProjectSettings.globalize_path(out_user_dir),
		"canvas_id": canvas_id,
		"title": painting_title,
		"difficulty": difficulty,
		"crop_x": crop_x,
		"crop_y": crop_y,
		"crop_w": crop_w,
		"crop_h": crop_h,
		"target_colors": target_colors,
		"max_regions": max_regions,
	}
	TransitionManager.show_busy_overlay(painting_title if not painting_title.is_empty() else "Preparing your photo...")
	if not IOSBridge.request_photo_build(params):
		TransitionManager.hide_busy_overlay()
		_pending_custom_photo_meta.clear()
		for ctrl in _photo_prep_controls:
			if is_instance_valid(ctrl):
				if ctrl is Button:
					(ctrl as Button).disabled = false
				elif ctrl is LineEdit:
					(ctrl as LineEdit).editable = true
		if _photo_prep_status_lbl != null and is_instance_valid(_photo_prep_status_lbl):
			_photo_prep_status_lbl.text = "Could not start photo processing. Please try again."
			_photo_prep_status_lbl.visible = true
		_show_shop_toast("Could not start photo processing.")


func _on_ios_photo_built(status: String, out_dir_or_error: String) -> void:
	if status == "ok":
		var entry := _pending_custom_photo_meta.duplicate()
		var open_dir := str(entry.get("dir", out_dir_or_error))
		if str(entry.get("id", "")).is_empty():
			entry["id"] = open_dir.get_file()
			entry["dir"] = open_dir
		var meta_path := open_dir + "/meta.json"
		if FileAccess.file_exists(meta_path):
			var meta_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
			if typeof(meta_parsed) == TYPE_DICTIONARY:
				var actual_rc := int((meta_parsed as Dictionary).get("region_count", 0))
				if actual_rc > 0:
					entry["region_count"] = actual_rc
		var cid := str(entry.get("id", ""))
		_invalidate_tex_cache_for_canvas(cid)
		AssetCache.register_custom_canvas(entry)
		GameState.record_custom_photo_created()
		_pending_custom_photo_meta.clear()
		_close_photo_modal()
		_open_canvas(open_dir)
	else:
		TransitionManager.hide_busy_overlay()
		_pending_custom_photo_meta.clear()
		for ctrl in _photo_prep_controls:
			if is_instance_valid(ctrl):
				if ctrl is Button:
					(ctrl as Button).disabled = false
				elif ctrl is LineEdit:
					(ctrl as LineEdit).editable = true
		if _photo_prep_status_lbl != null and is_instance_valid(_photo_prep_status_lbl):
			_photo_prep_status_lbl.text = out_dir_or_error if not out_dir_or_error.is_empty() else "Could not create painting."
			_photo_prep_status_lbl.visible = true
		_show_shop_toast(out_dir_or_error if not out_dir_or_error.is_empty() else "Could not create painting.")


func _confirm_delete_custom_photo(canvas_id: String, title: String) -> void:
	_close_photo_modal()
	var tokens := GameState.get_tokens()
	_photo_modal_layer = CanvasLayer.new()
	_photo_modal_layer.name = "DeletePhotoConfirmLayer"
	_photo_modal_layer.layer = 30
	add_child(_photo_modal_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.05, 0.04, 0.55)
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_close_photo_modal()
	)
	_photo_modal_layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_modal_layer.add_child(center)

	var del_vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(del_vp_w - 32.0, 400.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m.add_child(vb)

	var h := Label.new()
	h.text = "Delete \"%s\"?" % title
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(h, 24)
	h.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(h)

	var b := Label.new()
	b.text = "This removes the custom painting and its saved progress from your studio."
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", tokens["text_muted"])
	vb.add_child(b)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
	)
	row.add_child(cancel_btn)

	var del_btn := Button.new()
	del_btn.text = "Delete"
	del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.apply_pill_button(del_btn, tokens, true, 18)
	del_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_invalidate_tex_cache_for_canvas(canvas_id)
		AssetCache.delete_custom_canvas(canvas_id)
		_close_photo_modal()
		_build_current_view()
	)
	row.add_child(del_btn)
