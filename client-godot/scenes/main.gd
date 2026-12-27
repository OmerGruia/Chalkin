extends Control

const DifficultyTier := preload("res://scenes/atlas/difficulty_tier.gd")
const SurpriseMe := preload("res://ui/surprise_me.gd")
const VolumeSlider := preload("res://ui/volume_slider.gd")
const HOME_CATEGORIES := ["All", "Botanical", "Portraits", "Cozy Spaces", "Celestial", "Wildlife", "Travel"]
const TAB_ORDER := {"worlds": 0, "daily": 1, "create": 2, "shop": 3, "my_art": 4}
const UnlockCelebration := preload("res://scenes/shop/unlock_celebration.gd")
const STUDIO_PASS_CELEBRATION_KEY := "__studio_pass__"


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
@onready var _night_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/NightCheck
@onready var _reduced_motion_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ReducedMotionCheck
@onready var _colorblind_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/ColorblindCheck
@onready var _magnifying_glass_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/MagnifyingGlassCheck
@onready var _fade_buttons_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/FadeButtonsCheck
@onready var _handedness_btn: Button = $ProfileDrawer/DrawerMargin/DrawerVBox/HandednessButton
@onready var _unlock_early_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/UnlockEarlyCheck
@onready var _haptics_check: CheckButton = $ProfileDrawer/DrawerMargin/DrawerVBox/HapticsCheck
var _sound_slider: VolumeSlider = null
var _music_slider: VolumeSlider = null

var _paper_grain_tex: Texture2D
var _reveal_shader: Shader
var _atmosphere_mat: ShaderMaterial
var _dust_motes: CPUParticles2D
var _syncing_drawer: bool = false
var _active_pack_id: String = "hero_studio"
var _view_mode: String = "worlds"
var _transitioning_view: bool = false
var _switch_gen: int = 0
var _switch_tween: Tween = null
var _suppress_card_stagger: bool = false
var _list_edges: ListEdges = null
var _todays_picture_card: PanelContainer = null
var _displayed_coins: int = -1
var _coin_target_coins: int = -1
var _coin_roll_tween: Tween = null
var _todays_sheen_played: bool = false
var _unlock_in_flight: bool = false
var _active_category: String = "All"
var _home_browse_mode: String = "packages"
var _showing_framed_only: bool = false
var _showing_favorites_only: bool = false
var _newly_framed_pack: PackFrame = null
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
var _filter_btn: LibraryFilter = null
var _surprise := SurpriseMe.new()
var _surprise_current: Dictionary = {}
var _surprise_viewer: ArtViewer = null
var _bar_tween: Tween = null
var _chip_tween: Tween = null
var _shop_toast: Toast = null
# Above every modal and the celebration (104-110).
const TOAST_LAYER := 120
# Where Back leads from an open pack: {"view_mode", "scroll"}.
var _pack_return: Dictionary = {}
var _pending_scroll_pack_id: String = ""
var _shop_toast_label: Label = null
var _iap_modal_layer: CanvasLayer = null
var _pack_preview_modal_layer: CanvasLayer = null
var _pending_iap_callback: Callable = Callable()
var _pending_iap_sku: String = ""
var _celebration_layer: UnlockCelebration = null
var _welcome_gift: WelcomeGift = null
var _launch_offer: LaunchOffer = null
var _celebration_key: String = ""
var _iap_restore_pending: bool = false
var _home_ready: bool = false
var _restore_btn: Button = null
var _pack_preview_pack: Dictionary = {}
var _studio_tab_bar: StudioTabs = null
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

const TEX_CACHE_MAX := 80
const WARMUP_COVERS_MAX := 36
# Pack covers trim the paintings' own white edges.
const COVER_CROP := 0.035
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
	_coin_pill.pressed.connect(_on_coin_pill_pressed)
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
	FramePacer.wake()
	_list_edges = ListEdges.attach(self, _cards_scroll, _atmosphere_mat, _margin)
	($Margin/VBox as VBoxContainer).sort_children.connect(_stretch_list)
	_margin.gui_input.connect(_on_margin_gui_input)
	_packs_btn.pressed.connect(_on_packs_pressed)
	_profile_btn.pressed.connect(_on_profile_pressed)
	_close_drawer_btn.pressed.connect(func(): _set_profile_drawer_open(false))
	_drawer_scrim.gui_input.connect(_on_drawer_scrim_gui_input)

	_night_check.toggled.connect(_on_night_toggled)
	_reduced_motion_check.toggled.connect(_on_reduced_motion_toggled)
	_colorblind_check.toggled.connect(_on_colorblind_toggled)
	_magnifying_glass_check.toggled.connect(_on_magnifying_glass_toggled)
	_fade_buttons_check.toggled.connect(_on_fade_buttons_toggled)
	_handedness_btn.pressed.connect(_on_handedness_pressed)
	_unlock_early_check.toggled.connect(_on_unlock_early_toggled)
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
	EdgeSwipeBack.attach(
		self,
		_on_back_to_books_pressed,
		func() -> bool:
			return _view_mode == "gallery" and not _transitioning_view and not _profile_drawer.visible and not Modal.any_open(self),
		func() -> void:
			SmoothScroll.attach(_cards_scroll).stop()
	)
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
	var pending_open: Dictionary = GameState.pending_open_canvas
	if not pending_open.is_empty():
		GameState.pending_open_canvas = {}
	var open_at_hints := GameState.pending_open_shop and pending_open.is_empty()
	if GameState.pending_open_shop and pending_open.is_empty():
		GameState.pending_open_shop = false
		_view_mode = "shop"
		return_scroll = -1
	var scroll_pack := _pending_scroll_pack_id
	_welcome_gift.passing_through = not pending_open.is_empty()
	TransitionManager.set_launch_progress(0.45, "Loading library...")
	_build_current_view()
	_apply_theme()
	if open_at_hints and _shop_view() != null:
		_shop_view().show_hints(_cards_scroll)
	_show_category_chip(_active_category, false)
	if not scroll_pack.is_empty() and _view_mode == "worlds" and _home_browse_mode == "packages" and not _showing_filter_view() and pending_open.is_empty():
		_scroll_to_pack_card(scroll_pack, _view_build_gen)
	elif return_scroll > 0:
		_restore_home_scroll(return_scroll)
	_pending_scroll_pack_id = ""
	TransitionManager.set_launch_progress(0.70, "Preparing canvases...")

	var first_visit := false
	if pending_open.is_empty() and DisplayServer.get_name() != "headless" and not GameState.ftue_completed and not GameState.ftue_seen and GameState.last_home_pack_id.is_empty():
		var has_hero_progress := false
		for h_item in AssetCache.list_hero_canvases():
			var hid := str((h_item as Dictionary).get("id", ""))
			if not hid.is_empty() and GameState.get_canvas_completion(hid) > 0.0:
				has_hero_progress = true
				break
		if not has_hero_progress:
			first_visit = true
			call_deferred("_launch_first_time_welcome")
	# A first visit goes straight to a painting: warming the Shop would only slow it down.
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion or first_visit or not pending_open.is_empty():
		TransitionManager.set_launch_progress(1.0, "Ready")
	else:
		_run_staged_startup_warmup()
	if not pending_open.is_empty():
		Reminders.just_left = ""
		_open_pending_canvas(pending_open)
	elif GameState.should_prompt_review():
		_ask_for_review_when_settled()
	elif Reminders.should_offer():
		_offer_reminders_when_settled()
	else:
		Reminders.just_left = ""
		_offer_offline_when_settled()
	Reminders.changed.connect(_sync_reminder_switch)
	Reminders.blocked.connect(_on_reminders_blocked)
	Reminders.painting_tapped.connect(_open_reminded_painting)
	var had_pending_open := not pending_open.is_empty()
	var rem_tap := Reminders.pending_tap
	if not had_pending_open and not rem_tap.is_empty():
		HomeWidget.clear_pending_tap()
		_open_reminded_painting(rem_tap)
	elif had_pending_open:
		HomeWidget.clear_pending_tap()
	_home_ready = true
	_update_home_widget_when_ready()


func _on_reminders_blocked() -> void:
	ReminderCard.show_blocked(self)


func _offer_reminders_when_settled() -> void:
	while is_inside_tree() and TransitionManager.is_busy():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().create_timer(REMINDER_SETTLE_SEC).timeout
	if is_inside_tree() and Reminders.should_offer() and not _profile_drawer.visible and not TransitionManager.is_busy() and not Modal.any_open(self):
		ReminderCard.show_on(self)
	Reminders.just_left = ""


## Studio Pass owners are asked once whether to keep every painting on the device.
func _offer_offline_when_settled() -> void:
	while is_inside_tree() and TransitionManager.is_busy():
		await get_tree().process_frame
	if not is_inside_tree() or not PackDownloads.should_offer_all():
		return
	await get_tree().create_timer(REMINDER_SETTLE_SEC).timeout
	if is_inside_tree() and PackDownloads.should_offer_all() and not _profile_drawer.visible and not TransitionManager.is_busy() and not Modal.any_open(self):
		PackStatus.offer_all(self)


## A tapped reminder opens its painting, once the loading screen is out of the way.
func _open_reminded_painting(canvas_dir: String) -> void:
	Reminders.pending_tap = ""
	while is_inside_tree() and TransitionManager.is_busy():
		await get_tree().process_frame
	if not is_inside_tree() or Modal.any_open(self):
		return
	for item in AssetCache.list_all_library_canvases() + AssetCache.list_custom_canvases():
		if str(item.get("dir", "")) == canvas_dir:
			_open_canvas(canvas_dir)
			return


func _close_widget_dismissable_overlays() -> void:
	if _profile_drawer != null and _profile_drawer.visible:
		_set_profile_drawer_open(false)
	for child in get_children():
		if child is ArtViewer and is_instance_valid(child):
			(child as ArtViewer).close(false)


func _update_home_widget_when_ready() -> void:
	HomeWidget.queue_update()


## Tells HomeWidget whether a pending tap should WAIT, FORGET, or OPEN right now.
func widget_tap_state(_target_id: String = "") -> String:
	if Modal.any_open(self) or _iap_restore_pending or IOSBridge.is_purchase_in_flight() or IOSBridge.is_restore_in_flight():
		return "FORGET"
	if not _home_ready or TransitionManager.is_busy():
		return "WAIT"
	return "OPEN"


## Closes dismissable Home overlays and opens a tapped widget painting.
func open_from_widget(canvas_dir: String, _title: String = "", _target_id: String = "") -> void:
	if canvas_dir.is_empty() or TransitionManager.is_busy():
		return
	_close_widget_dismissable_overlays()
	for item in AssetCache.list_all_library_canvases():
		if str(item.get("dir", "")) == canvas_dir and HomeWidget.is_allowed_item(item):
			_open_canvas(canvas_dir)
			return


func _sync_reminder_switch() -> void:
	PackStatus.sync_settings_button(_haptics_check)
	if not Reminders.is_available():
		return
	var was := _syncing_drawer
	_syncing_drawer = true
	ReminderCard.settings_switch(_haptics_check).button_pressed = GameState.reminders_enabled
	_syncing_drawer = was


## The rating window waits until Home has been still for a moment, and never sits on top
## of a gift, the Shop or any other window. No good moment now: ask on a later visit.
const REVIEW_SETTLE_SEC := 1.5
const REMINDER_SETTLE_SEC := 0.7
func _ask_for_review_when_settled() -> void:
	while is_inside_tree() and TransitionManager.is_busy():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().create_timer(REVIEW_SETTLE_SEC).timeout
	if is_inside_tree() and can_ask_for_review():
		GameState.mark_review_prompted()
		IOSBridge.request_review()


func can_ask_for_review() -> bool:
	return GameState.should_prompt_review() and _view_mode != "shop" and not _profile_drawer.visible \
		and not TransitionManager.is_busy() and not Modal.any_open(self)


## Kept until the Shop has been built once: with many packs, Home's own covers push these
## out of the texture cache, and a texture still in use loads again for free.
var _warm_covers: Array[Texture2D] = []


func _run_staged_startup_warmup() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var paths := _warmup_cover_paths()
	var total := paths.size()
	var batch_size := 6
	for i in range(total):
		var tex := _load_texture(paths[i])
		if tex != null:
			_warm_covers.append(tex)
		if (i + 1) % batch_size == 0 or i == total - 1:
			var ratio := float(i + 1) / float(maxi(1, total))
			TransitionManager.set_launch_progress(lerpf(0.70, 0.96, ratio), "Preparing studio...")
			await get_tree().process_frame
			if not is_inside_tree():
				return
	TransitionManager.set_launch_progress(1.0, "Ready")


## The covers the Shop shows first, in its order. Never more than the texture cache can
## hold beside Home's own pictures: past that, the Shop finds none of them still there.
func _warmup_cover_paths() -> Array[String]:
	var paths: Array[String] = []
	var per_pack := ShopView.covers_per_pack(UITheme.is_phone_portrait(self))
	for pack in ShopView.packs_in_shop_order():
		var pack_canvases := AssetCache.list_store_pack_canvases(str(pack.get("id", "")))
		for ci in range(mini(per_pack, pack_canvases.size())):
			if paths.size() >= WARMUP_COVERS_MAX:
				return paths
			var thumb_path := str((pack_canvases[ci] as Dictionary).get("thumb_path", ""))
			if not thumb_path.is_empty():
				paths.append(thumb_path)
	return paths


func _launch_first_time_welcome() -> void:
	if not is_inside_tree():
		return
	# The canvas sets ftue_seen once it is really open. The launch splash is still up:
	# TransitionManager switches to the canvas underneath it, so Home never flashes.
	_open_canvas("res://assets/packs/hero_studio/canvases/hero_first_bloom")


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		_tex_cache.clear()
		_tex_cache_order.clear()
		_warm_covers.clear()


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)
	if IOSBridge.photo_picked.is_connected(_on_ios_photo_picked):
		IOSBridge.photo_picked.disconnect(_on_ios_photo_picked)
	AudioManager.sync_bus_volumes() # a slider may have been held
	if IOSBridge.photo_built.is_connected(_on_ios_photo_built):
		IOSBridge.photo_built.disconnect(_on_ios_photo_built)
	if IOSBridge.iap_purchase_result.is_connected(_on_ios_iap_purchase_result):
		IOSBridge.iap_purchase_result.disconnect(_on_ios_iap_purchase_result)
	if IOSBridge.iap_restore_result.is_connected(_on_ios_iap_restore_result):
		IOSBridge.iap_restore_result.disconnect(_on_ios_iap_restore_result)
	_stop_waiting_for_painting()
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
	_dust_motes.amount = 9
	_dust_motes.lifetime = 14.0
	_dust_motes.preprocess = 14.0
	_dust_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust_motes.emission_rect_extents = Vector2(360, 260)
	_dust_motes.position = Vector2(360, 240)
	_dust_motes.gravity = Vector2(4, -6)
	_dust_motes.direction = Vector2(0.7, 0.4)
	_dust_motes.spread = 45.0
	_dust_motes.initial_velocity_min = 3.0
	_dust_motes.initial_velocity_max = 10.0
	_dust_motes.scale_amount_min = 0.35
	_dust_motes.scale_amount_max = 0.8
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
	(_cards_grid.get_parent() as ListColumn).clear_wide()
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
		_studio_tab_bar.visible = (not _nav_pill.visible) and (_view_mode in ["worlds", "daily", "create", "shop", "my_art", "gallery"])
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
	_home_mode_packages_btn.text = "Packs"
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
	SideFade.attach(_category_bar)

	_category_hbox = HBoxContainer.new()
	_category_hbox.add_theme_constant_override("separation", 6 if is_phone else 8)
	_category_bar.add_child(_category_hbox)

	var utility_cluster := HBoxContainer.new()
	utility_cluster.name = "CategoryUtilityCluster"
	utility_cluster.add_theme_constant_override("separation", 5 if is_phone else 6)
	utility_cluster.size_flags_horizontal = Control.SIZE_SHRINK_END
	utility_cluster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_category_bar_row.add_child(utility_cluster)

	_filter_btn = LibraryFilter.new()
	_filter_btn.chosen.connect(_on_library_filter_chosen)
	utility_cluster.add_child(_filter_btn)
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
		for btn in _category_buttons.values():
			if is_instance_valid(btn):
				(btn as Button).custom_minimum_size = Vector2(0, 44)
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
	_update_category_bar_theme()


func _showing_filter_view() -> bool:
	return _showing_framed_only or _showing_favorites_only


func _library_filter() -> String:
	if _showing_framed_only:
		return "framed"
	if _showing_favorites_only:
		return "favorites"
	return "unfinished" if GameState.hide_completed_canvases else "all"


## Counts what each choice would list in the current category.
func _update_library_filter() -> void:
	if _filter_btn == null:
		return
	var counts := {"all": 0, "unfinished": 0, "framed": 0, "favorites": 0}
	for h in AssetCache.list_all_library_canvases():
		var cid := str(h.get("id", ""))
		var done := GameState.get_canvas_completion(cid) >= 0.999
		if done:
			counts["framed"] += 1
		if GameState.is_favorite(cid):
			counts["favorites"] += 1
		if _active_category == "All" or str(h.get("category", "")) == _active_category:
			counts["all"] += 1
			if not done:
				counts["unfinished"] += 1
	_filter_btn.sync(_library_filter(), counts)
	_filter_btn.restyle(GameState.get_tokens(), 12 if UITheme.is_phone_portrait(self) else 13, UITheme.is_phone_portrait(self))


func _on_library_filter_chosen(mode: String) -> void:
	_showing_framed_only = mode == "framed"
	_showing_favorites_only = mode == "favorites"
	if mode in ["all", "unfinished"] and GameState.hide_completed_canvases != (mode == "unfinished"):
		GameState.hide_completed_canvases = mode == "unfinished" # rebuilds the list
		return
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()
	_cards_scroll.scroll_vertical = 0


func _on_home_browse_mode_selected(mode: String) -> void:
	if _home_browse_mode == mode and not _showing_filter_view():
		return
	var bar_was := _category_bar != null and _category_bar.is_visible_in_tree()
	_home_browse_mode = mode
	_showing_framed_only = false
	_showing_favorites_only = false
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()
	_cards_scroll.scroll_vertical = 0
	_show_category_chip(_active_category, false)
	if _category_bar != null and _category_bar.visible != bar_was and UITheme.is_phone_portrait(self):
		_slide_category_bar(not bar_was)


## The category row opens or closes under the mode buttons: the list slides to its new
## place in 0.2 s instead of jumping a whole row.
func _slide_category_bar(opening: bool) -> void:
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _transitioning_view:
		return
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	var step := _category_bar.custom_minimum_size.y + float(($Margin/VBox as VBoxContainer).get_theme_constant("separation"))
	FramePacer.hold(0.35)
	_cards_scroll.offset_transform_enabled = true
	_cards_scroll.offset_transform_visual_only = true
	_bar_tween = create_tween()
	_bar_tween.tween_method(func(t: float) -> void:
		_cards_scroll.offset_transform_position.y = (-step if opening else step) * (1.0 - t)
		if opening:
			_category_bar.modulate.a = t
	, 0.0, 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tween.tween_callback(func() -> void:
		_cards_scroll.offset_transform_enabled = false
		_cards_scroll.offset_transform_visual_only = false
		_cards_scroll.offset_transform_position = Vector2.ZERO
	)


## Scrolls the category row so this chip sits in the middle.
func _show_category_chip(cat: String, animate: bool = true) -> void:
	if not is_inside_tree() or not _category_buttons.has(cat):
		return
	# The row gets its width a frame after it is shown.
	for i in range(2):
		await get_tree().process_frame
	var chip := _category_buttons.get(cat) as Button
	if not is_inside_tree() or not is_instance_valid(chip) or not _category_bar.is_visible_in_tree():
		return
	var most := maxf(0.0, _category_hbox.size.x - _category_bar.size.x)
	var want := int(clampf(chip.position.x + chip.size.x * 0.5 - _category_bar.size.x * 0.5, 0.0, most))
	if _chip_tween != null and _chip_tween.is_valid():
		_chip_tween.kill()
	if not animate or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_category_bar.scroll_horizontal = want
		return
	_chip_tween = create_tween()
	_chip_tween.tween_property(_category_bar, "scroll_horizontal", want, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_category_selected(cat: String) -> void:
	if _home_browse_mode == "all" and _active_category == cat and not _showing_filter_view():
		return
	_home_browse_mode = "all"
	_showing_framed_only = false
	_showing_favorites_only = false
	_active_category = cat
	_update_category_bar_theme()
	_build_world_books()
	_update_grid_columns()
	_cards_scroll.scroll_vertical = 0
	_show_category_chip(cat)


func _ensure_studio_tab_bar() -> void:
	if _studio_tab_bar != null:
		return
	_studio_tab_bar = StudioTabs.new()
	add_child(_studio_tab_bar)
	if _drawer_scrim != null:
		move_child(_studio_tab_bar, _drawer_scrim.get_index())
	_studio_tab_bar.add_tab("worlds", "Library", "atlas")
	if GameState.daily_studio_enabled:
		_studio_tab_bar.add_tab("daily", "Daily", "daily")
	_studio_tab_bar.add_tab("create", "Create", "mix")
	_studio_tab_bar.add_tab("shop", "Shop", "bag")
	_studio_tab_bar.add_tab("my_art", "My Studio", "frame")
	_studio_tab_buttons = _studio_tab_bar.buttons
	_studio_tab_bar.tab_pressed.connect(_on_studio_tab_pressed)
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
		var bar_h := StudioTabs.PHONE_H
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
		SmoothScroll.attach(_cards_scroll).scroll_to(0.0)
		return
	# The tab of the pack you are in: back to that pack's list.
	if _view_mode == "gallery" and _tab_for_view() == target_mode:
		_on_back_to_books_pressed()
		return
	_go_to_tab(target_mode)


func _go_to_tab(target_mode: String) -> void:
	_welcome_gift.passing_through = false
	_set_profile_drawer_open(false)
	if _shop_toast != null:
		_shop_toast.dismiss()
	var old_idx := int(TAB_ORDER.get(_tab_for_view(), 0))
	var new_idx := int(TAB_ORDER.get(target_mode, 0))
	# Every tab leaves the pack, even when tapped during the pack's fade-out.
	GameState.last_home_pack_id = ""
	_pack_return = {}
	_view_mode = target_mode
	if _studio_tab_bar != null:
		_studio_tab_bar.select(target_mode)
	await _animate_view_switch(-1.0 if new_idx >= old_idx else 1.0)


## The tab that is lit. A pack belongs to the tab it was opened from.
func _tab_for_view() -> String:
	if _view_mode == "gallery":
		return str(_pack_return.get("view_mode", "worlds"))
	return _view_mode


func _update_studio_tab_bar_theme() -> void:
	if _studio_tab_bar != null:
		_studio_tab_bar.set_dot("shop", GameState.can_claim_welcome_gift())
		_studio_tab_bar.restyle(GameState.get_tokens(), _tab_for_view(), UITheme.is_phone_portrait(self))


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
		btn.text = "Finished" if filter_name == "Completed" else filter_name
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
	apply_row_pill.call(_home_mode_packages_btn, is_packages_mode and not _showing_filter_view())
	apply_row_pill.call(_home_mode_all_btn, (not is_packages_mode) and not _showing_filter_view())
	if _category_bar != null:
		_category_bar.visible = (not is_packages_mode) and (_category_bar_row == null or _category_bar_row.visible)
	if _home_mode_spacer != null:
		_home_mode_spacer.visible = true if is_phone else is_packages_mode
	for cat in _category_buttons.keys():
		var btn: Button = _category_buttons[cat] as Button
		if btn != null:
			UITheme.apply_pill_button(btn, tokens, (not _showing_filter_view()) and (cat == _active_category), 22)
	# The Packs list ignores the filter, so it is only offered where it acts.
	if _filter_btn != null:
		_filter_btn.visible = not is_packages_mode or _showing_filter_view()
	_update_library_filter()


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

	if _active_category != "All" or _showing_filter_view():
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
	var thumb_style := StyleBoxFlat.new()
	thumb_style.bg_color = tokens.get("surface_alt", Color("#EFE8DA"))
	thumb_style.set_corner_radius_all(8 if is_phone else 10)
	thumb_clip.add_theme_stylebox_override("panel", thumb_style)
	hbox.add_child(thumb_clip)

	var thumb_rect := RoundedArt.new(RoundedArt.all(8.0 if is_phone else 10.0))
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
		var tick := TextureRect.new()
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.texture = UITheme.load_icon("check")
		tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tick.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tick.custom_minimum_size = Vector2(14, 14)
		tick.modulate = Color("#9E342D")
		status_row.add_child(tick)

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
	_subtitle_label.visible = _view_mode == "worlds"
	_subtitle_label.add_theme_font_size_override("font_size", 12 if is_phone else 14)
	# The title sits level with the pills beside it, with or without the line under it.
	_title_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_vbox.add_theme_constant_override("separation", -5 if is_phone else -4)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	return Reminders.find_unfinished()


func _build_continue_painting_card() -> void:
	var vbox := $Margin/VBox as VBoxContainer
	if vbox == null:
		return
	if _continue_painting_card == null:
		_continue_painting_card = PanelContainer.new()
		_continue_painting_card.name = "ContinuePaintingCard"
		_continue_painting_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := _cards_grid.get_parent() as ListColumn
		column.add_child(_continue_painting_card)
		column.top_card = _continue_painting_card

	for child in _continue_painting_card.get_children():
		_continue_painting_card.remove_child(child)
		child.queue_free()

	if _view_mode != "worlds" or _showing_filter_view():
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
	_continue_painting_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	var dir_copy := cdir
	if not _continue_painting_card.has_meta("wired_click"):
		_continue_painting_card.set_meta("wired_click", true)
		CardPress.attach(_continue_painting_card, func() -> void:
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
	var thumb_rect := RoundedArt.new(RoundedArt.all(10.0))
	thumb_rect.texture = tex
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

	var bar_fill := Panel.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_sb := bg_sb.duplicate() as StyleBoxFlat
	fill_sb.bg_color = tokens.get("accent", Color("#5B8A78"))
	bar_fill.add_theme_stylebox_override("panel", fill_sb)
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
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	CardPress.attach(card, on_tap)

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
	triptych.add_theme_constant_override("separation", 2)
	banner_clip.add_child(triptych)

	if not cover_paths.is_empty():
		var cover_n := mini(max_covers, cover_paths.size())
		for ci in range(cover_n):
			var slot := RoundedArt.new(RoundedArt.in_row(ci, cover_n, 12.0), COVER_CROP)
			slot.texture = _load_texture(cover_paths[ci])
			triptych.add_child(slot)
	elif canvases.size() > 0:
		var cover_n := mini(max_covers, canvases.size())
		for ci in range(cover_n):
			var c_entry: Dictionary = canvases[ci]
			var c_dir := str(c_entry.get("dir", ""))
			var c_thumb := str(c_entry.get("thumb_path", c_dir + "/thumb.webp"))
			var slot := RoundedArt.new(RoundedArt.in_row(ci, cover_n, 12.0), COVER_CROP)
			if deferred_covers != null and not _tex_cache.has(c_thumb):
				deferred_covers.append({"slot": slot, "thumb_path": c_thumb, "dir": c_dir})
			else:
				slot.texture = _load_pack_cover(c_thumb, c_dir)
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
	elif PackFrame.is_finished(canvases):
		count_lbl.text = "All %d painted" % total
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

		var bar_fill := Panel.new()
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill_sb := bg_sb.duplicate() as StyleBoxFlat
		fill_sb.bg_color = accent
		bar_fill.add_theme_stylebox_override("panel", fill_sb)
		bar_fill.anchor_left = 0.0
		bar_fill.anchor_top = 0.0
		bar_fill.anchor_bottom = 1.0
		bar_fill.anchor_right = clampf(float(completed) / float(total), 0.03, 1.0)
		bar_fill.offset_left = 0.0
		bar_fill.offset_top = 0.0
		bar_fill.offset_right = 0.0
		bar_fill.offset_bottom = 0.0
		bar_bg.add_child(bar_fill)

	if PackFrame.is_finished(canvases):
		var frame := PackFrame.attach(card)
		# One at a time: a second new frame is simply there, and plays on the next visit.
		var prefer_this := not _pending_scroll_pack_id.is_empty() and pack_id == _pending_scroll_pack_id
		if not GameState.framed_packs.has(pack_id) and (not is_instance_valid(_newly_framed_pack) or prefer_this):
			if is_instance_valid(_newly_framed_pack):
				_newly_framed_pack.modulate.a = 1.0
			_newly_framed_pack = frame
			if DisplayServer.get_name() != "headless" and not GameState.reduced_motion:
				frame.hide_for_moment()
			frame.set_meta("pack_id", pack_id)

	return card


## The first look at a finished pack: its card comes into view and gets its gold frame.
func _show_newly_framed_pack(build_gen: int) -> void:
	var frame := _newly_framed_pack
	_newly_framed_pack = null
	if frame == null or not is_instance_valid(frame):
		return
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		GameState.mark_pack_framed(str(frame.get_meta("pack_id")))
		return
	for i in range(3):
		await get_tree().process_frame
	while is_inside_tree() and (TransitionManager.is_busy() or _transitioning_view):
		await get_tree().process_frame
	# Rebuilt meanwhile: the new card plays it.
	if not is_inside_tree() or build_gen != _view_build_gen or not is_instance_valid(frame):
		return
	FramePacer.hold(2.5)
	var place := frame.get_parent() as Control
	var view := _cards_scroll.get_global_rect()
	view.size.y -= float(_margin.get_theme_constant("margin_bottom"))
	if place.get_global_rect().position.y < view.position.y or place.get_global_rect().end.y > view.end.y:
		SmoothScroll.attach(_cards_scroll).scroll_to(_cards_scroll.get_v_scroll_bar().value + place.get_global_rect().get_center().y - view.get_center().y)
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree() or build_gen != _view_build_gen or not is_instance_valid(frame):
		return
	GameState.mark_pack_framed(str(frame.get_meta("pack_id")))
	frame.play_moment()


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
	(_cards_grid.get_parent() as ListColumn).clear_wide()
	_view_build_gen += 1
	var build_gen := _view_build_gen
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	_world_books_empty = false
	_build_continue_painting_card()
	if _todays_picture_card != null and is_instance_valid(_todays_picture_card) and (_active_category != "All" or _showing_filter_view() or _home_browse_mode == "packages"):
		_todays_picture_card.visible = false

	var tokens := GameState.get_tokens()
	if _home_browse_mode == "packages" and not _showing_filter_view():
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
		_show_newly_framed_pack(build_gen)
		return

	var newly_id := GameState.newly_completed_canvas_id
	_update_surprise_row(tokens)
	_painting_items.clear()
	_painting_items_built = 0
	_painting_newly_id = newly_id
	for item in AssetCache.list_all_library_canvases():
		var cid := str(item.get("id", ""))
		var is_completed := GameState.get_canvas_completion(cid) >= 0.999
		if _showing_framed_only:
			if not is_completed:
				continue
		elif _showing_favorites_only:
			if not GameState.is_favorite(cid):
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
		for i in range(_painting_items.size()):
			if str(_painting_items[i].get("id", "")) == newly_id:
				_show_newly_framed(i, build_gen)
	if _painting_items.is_empty():
		_world_books_empty = true
		_cards_grid.columns = 1
		if _showing_framed_only:
			_cards_grid.add_child(_make_framed_empty_card(tokens))
		elif _showing_favorites_only:
			_cards_grid.add_child(_make_favorites_empty_card(tokens))
		elif GameState.hide_completed_canvases:
			_cards_grid.add_child(_make_all_completed_empty_card(tokens))
		else:
			_world_books_empty = false
	_animate_cards_stagger()


func _surprise_pool() -> Array[Dictionary]:
	return SurpriseMe.build_pool(AssetCache.list_all_library_canvases())


func _update_surprise_row(tokens: Dictionary) -> void:
	if _home_browse_mode != "all" or _showing_filter_view():
		return
	if _surprise_pool().is_empty():
		return
	var column := _cards_grid.get_parent() as ListColumn
	if column != null:
		column.set_row(SurpriseMe.make_row(tokens, UITheme.is_phone_portrait(self), _on_surprise_me_pressed))


func _load_surprise_texture(item: Dictionary) -> Texture2D:
	var thumb_path := str(item.get("thumb_path", str(item.get("dir", "")) + "/thumb.webp"))
	var tex := _load_texture(thumb_path)
	if tex == null:
		var fallback := SurpriseMe.fallback_thumb_path(item)
		if not fallback.is_empty():
			tex = _load_texture(fallback)
	return tex


func _on_surprise_me_pressed() -> void:
	var pool := _surprise_pool()
	if pool.is_empty():
		return
	var item := _surprise.pick(pool)
	if item.is_empty():
		return
	_surprise_current = item
	if is_instance_valid(_surprise_viewer):
		_surprise_viewer.close(false)
		if _surprise_viewer.get_parent() == self:
			remove_child(_surprise_viewer)
	var cid := str(item.get("id", ""))
	var actions: Array[Dictionary] = [
		{"name": "TryAnotherButton", "text": "Try Another", "icon": "swap", "call": func(_b: Button) -> void: _on_surprise_try_another()},
		{"name": "PaintButton", "text": "Paint", "icon": "brush", "primary": true, "call": func(_b: Button) -> void: _on_surprise_paint()},
	]
	_surprise_viewer = ArtViewer.open(self, "SurpriseViewer", {
		"item": item,
		"title": str(item.get("title", cid)),
		"subtitle": str(item.get("difficulty", item.get("badge", ""))),
		"texture": _load_surprise_texture(item),
		"favorite_id": cid,
		"load_full": false,
		"actions": actions,
	})
	_surprise_viewer.set_action_visible("TryAnotherButton", pool.size() > 1)


func _surprise_is_open() -> bool:
	return is_instance_valid(_surprise_viewer) and not _surprise_viewer.is_closing()


func _on_surprise_try_another() -> void:
	if not _surprise_is_open():
		return
	var pool := _surprise_pool()
	if pool.is_empty():
		_surprise_viewer.close()
		return
	_surprise_viewer.set_action_visible("TryAnotherButton", pool.size() > 1)
	if pool.size() == 1 and _surprise_has_current(pool):
		return
	var item := _surprise.pick(pool)
	_surprise_current = item
	var cid := str(item.get("id", ""))
	_surprise_viewer.swap_item({
		"item": item,
		"title": str(item.get("title", cid)),
		"subtitle": str(item.get("difficulty", item.get("badge", ""))),
		"texture": _load_surprise_texture(item),
		"favorite_id": cid,
		"load_full": false,
	})


func _surprise_has_current(pool: Array[Dictionary]) -> bool:
	var cid := str(_surprise_current.get("id", ""))
	return pool.any(func(it: Dictionary) -> bool: return str(it.get("id", "")) == cid)


## The large view is open while packs or progress change (a refund, iCloud): a painting
## that is no longer on offer makes way for another one.
func _sync_surprise_viewer() -> void:
	if not _surprise_is_open():
		return
	var pool := _surprise_pool()
	if _surprise_has_current(pool):
		_surprise_viewer.set_action_visible("TryAnotherButton", pool.size() > 1)
	else:
		_on_surprise_try_another()


func _on_surprise_paint() -> void:
	if not _surprise_is_open():
		return
	if not _surprise_has_current(_surprise_pool()):
		_sync_surprise_viewer()
		return
	_surprise_viewer.close(false)
	_open_canvas(str(_surprise_current.get("dir", "")))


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
		if bool(item.get("is_boss", false)):
			item = item.duplicate()
			item["in_grid"] = true # one cell like the others here, cut to its middle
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
	if _view_mode != "worlds" or (_home_browse_mode == "packages" and not _showing_filter_view()):
		return missing
	if _painting_items_built >= _painting_items.size() or _cards_grid.get_child_count() == 0:
		return missing
	var bar := _cards_scroll.get_v_scroll_bar()
	var pitch := (_cards_grid.get_child(0) as Control).size.y + float(_cards_grid.get_theme_constant("v_separation"))
	if bar.page <= 0.0 or pitch < 60.0:
		return missing
	var cols := maxi(1, _cards_grid.columns)
	var top_row := int(maxf(0.0, bar.value - (_cards_grid.get_parent() as ListColumn).grid_top()) / pitch)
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
	if _home_browse_mode != "packages" or _showing_filter_view():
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
## Runs after the page column lays itself out: the list grows to the screen edges, so
## nothing is cut off in a straight line beside or below it.
func _stretch_list() -> void:
	var left := float(_margin.get_theme_constant("margin_left"))
	var vbox := $Margin/VBox as VBoxContainer
	var want := Rect2(-left, _cards_scroll.position.y,
		vbox.size.x + left + float(_margin.get_theme_constant("margin_right")),
		vbox.size.y - _cards_scroll.position.y + float(_margin.get_theme_constant("margin_bottom")))
	_cards_scroll.position = want.position
	_cards_scroll.size = want.size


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


## Pictures for cards further down the list, read on another thread.
func _load_world_book_textures_async(build_gen: int, deferred_items: Array[Dictionary]) -> void:
	var waiting: Array[Dictionary] = []
	for entry in deferred_items:
		var path := str(entry.get("thumb_path", ""))
		var own := str(entry.get("user_thumb", ""))
		if bool(entry.get("is_completed", false)) and _use_user_thumb(own, path):
			path = own
		var threaded := path.begins_with("res://") and not _tex_cache.has(path) and ResourceLoader.load_threaded_request(path) == OK
		waiting.append({"card": entry.get("card"), "path": path, "fallback": str(entry.get("thumb_path", "")), "threaded": threaded})
	while not waiting.is_empty():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var given := 0
		for i in range(waiting.size() - 1, -1, -1):
			var w: Dictionary = waiting[i]
			var path: String = w["path"]
			if bool(w["threaded"]):
				var status := ResourceLoader.load_threaded_get_status(path)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					continue
				if status == ResourceLoader.THREAD_LOAD_LOADED:
					var got := ResourceLoader.load_threaded_get(path) as Texture2D
					if got != null:
						_cache_texture_put(path, got)
			waiting.remove_at(i)
			if _view_build_gen == build_gen and is_instance_valid(w["card"]):
				var tex := _load_texture(path)
				if tex == null:
					tex = _load_texture(str(w["fallback"]))
				if tex != null:
					(w["card"] as AtlasCard).set_thumb_texture(tex)
			given += 1
			if given >= 3:
				break


func _make_framed_empty_card(tokens: Dictionary) -> PanelContainer:
	return EmptyNote.make("FramedEmptyState", _empty_picture(0), "Finish a painting and it will hang here, framed.", [
		{"text": "Browse Library", "primary": true, "call": func() -> void:
			AudioManager.play_button_tap()
			_showing_framed_only = false
			_showing_favorites_only = false
			_active_category = "All"
			_update_category_bar_theme()
			_build_world_books()
			_update_grid_columns()},
	], tokens, UITheme.is_phone_portrait(self))


func _make_favorites_empty_card(tokens: Dictionary) -> PanelContainer:
	return EmptyNote.make("FavoritesEmptyState", _empty_picture(0), "Tap the heart on a painting to save it here.", [
		{"text": "Browse Library", "primary": true, "call": func() -> void:
			AudioManager.play_button_tap()
			_showing_framed_only = false
			_showing_favorites_only = false
			_active_category = "All"
			_update_category_bar_theme()
			_build_world_books()
			_update_grid_columns()},
	], tokens, UITheme.is_phone_portrait(self))


func _make_all_completed_empty_card(tokens: Dictionary) -> PanelContainer:
	var line := "You've finished every painting here." if _active_category == "All" else "You've finished every %s painting." % _active_category
	return EmptyNote.make("AllCompletedEmptyState", _empty_picture(1), line, [
		{"text": "Show Finished", "call": func() -> void:
			AudioManager.play_button_tap()
			GameState.hide_completed_canvases = false},
		{"text": "View Framed", "primary": true, "call": func() -> void:
			AudioManager.play_button_tap()
			_showing_framed_only = true
			_showing_favorites_only = false
			_update_category_bar_theme()
			_build_world_books()
			_update_grid_columns()},
	], tokens, UITheme.is_phone_portrait(self))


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
	_welcome_gift.passing_through = false
	if _transitioning_view:
		return
	# Out of a pack, go back to where the player came from (Home, Shop...) at the same spot.
	var from: Dictionary = _pack_return if _view_mode == "gallery" else {}
	_pack_return = {}
	GameState.last_home_pack_id = ""
	_view_mode = str(from.get("view_mode", "worlds"))
	await _animate_view_switch(1.0, int(from.get("scroll", 0)))


func _on_my_art_pressed() -> void:
	if not _transitioning_view and _view_mode != "my_art":
		_go_to_tab("my_art")


func _on_shop_pressed() -> void:
	if not _transitioning_view and _view_mode != "shop":
		await _go_to_tab("shop")


func _update_coin_pill() -> void:
	if _coin_pill == null:
		return
	_coin_pill.icon = UITheme.coin_texture()
	_coin_pill.add_theme_constant_override("icon_max_width", 18)
	_coin_pill.tooltip_text = "Coins buy hints and coloring sounds. Tap to see them."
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


func _shop_view() -> ShopView:
	for child in _cards_grid.get_children():
		if child is ShopView and not child.is_queued_for_deletion():
			return child as ShopView
	return null


func _build_shop() -> void:
	# Coins or hints changed and nothing else: update the page that is already there.
	var had := _shop_view()
	if had != null and str(had.get_meta("signature", "")) == ShopView.signature(self):
		had.refresh_balance()
		return
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()
	var shop := ShopView.new()
	_cards_grid.add_child(shop)
	shop.build(self)
	_warm_covers.clear()
	_animate_cards_stagger()
	if _welcome_gift != null:
		_welcome_gift.on_shop_shown()


func _make_restore_button(tokens: Dictionary, is_phone: bool) -> Button:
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
		GameState.last_restore_changed = false
		_iap_restore_pending = true
		restore_btn.disabled = true
		restore_btn.text = "Restoring..."
		IOSBridge.restore_iap()
	)
	return restore_btn


## The coin pill goes to what coins buy (hints, then sounds), not to the top of the Shop.
func _on_coin_pill_pressed() -> void:
	if _view_mode != "shop":
		await _go_to_tab("shop")
	if is_inside_tree() and _view_mode == "shop" and _shop_view() != null:
		_shop_view().show_hints(_cards_scroll)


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
	_close_store_pack_preview(animate)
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
	scrim.color = Modal.SCRIM_COLOR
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

	Modal.on_tap_outside(scrim, card, func() -> void: _close_store_pack_preview())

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
	close_btn.pressed.connect(func() -> void: _close_store_pack_preview())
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
	TapGuard.watch(scroll)
	UITheme.slim_scrollbar(scroll.get_v_scroll_bar(), tokens)

	var gutter := MarginContainer.new()
	gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 10)
	scroll.add_child(gutter)
	var scroll_content := VBoxContainer.new()
	scroll_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_theme_constant_override("separation", 12)
	gutter.add_child(scroll_content)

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
			tile.mouse_filter = Control.MOUSE_FILTER_PASS
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tile_sb := StyleBoxFlat.new()
			tile_sb.bg_color = tokens["surface"]
			tile_sb.border_color = tokens.get("border", Color("#D9CEBE"))
			tile_sb.set_border_width_all(1)
			tile_sb.set_corner_radius_all(12)
			tile.add_theme_stylebox_override("panel", tile_sb)
			var is_boss := bool(c_entry.get("is_boss", false))
			(scroll_content if is_boss else grid).add_child(tile)

			var tile_v := VBoxContainer.new()
			tile_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile_v.add_theme_constant_override("separation", 0)
			tile.add_child(tile_v)

			var art_clip := PanelContainer.new()
			art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art_clip.custom_minimum_size = Vector2(0, round((modal_w - 2.0 * im_pad - 12.0) * 9.0 / 16.0) if is_boss else tile_img_h)
			art_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var art_sb := StyleBoxFlat.new()
			art_sb.bg_color = p_accent.lerp(tokens["surface"], 0.78)
			art_sb.corner_radius_top_left = 11
			art_sb.corner_radius_top_right = 11
			art_sb.corner_radius_bottom_left = 0
			art_sb.corner_radius_bottom_right = 0
			art_clip.add_theme_stylebox_override("panel", art_sb)
			tile_v.add_child(art_clip)

			var slot := RoundedArt.new(Vector4(11.0, 11.0, 0.0, 0.0), 0.0 if is_boss else COVER_CROP)
			art_clip.add_child(slot)
			CardPress.attach(tile, func() -> void:
				IOSBridge.trigger_haptic("light")
				if get_node_or_null("PreviewViewer") == null:
					ArtViewer.open(self, "PreviewViewer", {"item": c_entry, "title": c_title, "subtitle": c_diff, "texture": slot.texture, "from": slot.get_global_rect()})
			)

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
				cap_diff.text = "Grand Canvas · %d shapes" % int(c_entry.get("region_count", 0)) if is_boss else c_diff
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

	Modal.present(layer, scrim, card, animate)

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


func _close_store_pack_preview(animate: bool = true) -> void:
	var old_layer := _pack_preview_modal_layer
	_pack_preview_modal_layer = null
	_pack_preview_pack = {}
	if is_instance_valid(old_layer):
		Modal.dismiss(old_layer, animate)


func _show_studio_pass_confirm(on_unlocked: Callable = Callable()) -> void:
	_close_iap_modal()
	var painting_total := 0
	for _p in GameState.get_store_painting_packs():
		painting_total += int(_p.get("expected_count", 0))
	var covers: Array[Texture2D] = []
	for pack in GameState.get_store_painting_packs().slice(0, 4):
		var canvases := AssetCache.list_store_pack_canvases(str(pack.get("id", "")))
		if not canvases.is_empty():
			covers.append(_load_texture(str((canvases[0] as Dictionary).get("thumb_path", ""))))
	var dialog := PurchaseDialog.open(self, "StudioPassConfirmModal", {
		"title": "Chalkin Studio Pass",
		"lines": [
			"All %d packs, %d paintings" % [GameState.get_store_painting_packs().size(), painting_total],
			"Unlimited Create from Photo and 6 free hints every day.",
			"Yours forever. One-time purchase.",
		],
		"price": GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD),
		"covers": covers,
	})
	_iap_modal_layer = dialog
	dialog.buy_requested.connect(func() -> void:
		if not _start_iap_purchase(GameState.STUDIO_PASS_SKU, on_unlocked):
			_close_iap_modal()
	)


func _show_iap_pack_confirm(pack: Dictionary) -> void:
	_close_iap_modal()
	var pid := str(pack.get("id", ""))
	var p_sku := str(pack.get("iap_sku", pid))
	var canvases := AssetCache.list_store_pack_canvases(pid)
	var count := canvases.size() if not canvases.is_empty() else int(pack.get("expected_count", 5))
	var covers: Array[Texture2D] = []
	for c in canvases.slice(0, 3):
		covers.append(_load_pack_cover(str((c as Dictionary).get("thumb_path", "")), str((c as Dictionary).get("dir", ""))))
	var dialog := PurchaseDialog.open(self, "IapPackConfirmModal", {
		"title": str(pack.get("title", pid)),
		"lines": ["Unlock %d paintings" % count, "Yours forever. One-time purchase."],
		"note": _launch_offer.confirm_line(p_sku) if _launch_offer != null else "",
		"price": GameState.get_display_price(p_sku, str(pack.get("price_usd", "$0.99"))),
		"covers": covers,
	})
	_iap_modal_layer = dialog
	dialog.buy_requested.connect(func() -> void:
		if not _start_iap_purchase(p_sku):
			_close_iap_modal()
	)


func _close_iap_modal() -> void:
	var layer := _iap_modal_layer
	_iap_modal_layer = null
	if is_instance_valid(layer):
		Modal.dismiss(layer)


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
	_close_iap_modal()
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
					AudioManager.play_unlock()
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
				AudioManager.play_unlock()
				_show_shop_toast("Painting pack unlocked!")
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
			AudioManager.play_unlock()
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
		AudioManager.play_unlock()
		_show_shop_toast("Painting pack unlocked!")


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
		"gift": source == "gift" or source == "bonus",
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
		_offer_offline_when_settled()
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
	_close_iap_modal()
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
	_showing_favorites_only = false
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
			AudioManager.play_unlock()
			_show_shop_toast("Purchases restored!")
		elif owned_skus.is_empty():
			_show_shop_toast("No previous purchases found.")
		else:
			_show_shop_toast("All purchases are up to date")
	else:
		var restored := GameState.restore_store_packs(GameState.ad_unlocked_pack_ids)
		if restored > 0:
			AudioManager.play_unlock()
			_show_shop_toast("Restored %d painting %s" % [restored, "pack" if restored == 1 else "packs"])
		else:
			_show_shop_toast("All purchases are up to date")


func _show_shop_toast(msg: String) -> void:
	if _shop_toast == null or not is_instance_valid(_shop_toast):
		_shop_toast = Toast.new("ShopToast")
		_shop_toast_label = _shop_toast.label
		var toast_layer := CanvasLayer.new()
		toast_layer.name = "ToastLayer"
		toast_layer.layer = TOAST_LAYER
		add_child(toast_layer)
		toast_layer.add_child(_shop_toast)
	var vp_size := size if size.x > 0.0 else get_viewport_rect().size
	var insets := UITheme.get_safe_insets(self)
	var clear_bottom := float(insets.get("bottom", 0.0)) + 24.0
	if _studio_tab_bar != null and is_instance_valid(_studio_tab_bar) and _studio_tab_bar.is_visible_in_tree():
		clear_bottom = maxf(clear_bottom, vp_size.y - _studio_tab_bar.get_global_rect().position.y + 12.0)
	var clear_top := float(insets.get("top", 0.0)) + 62.0
	_shop_toast.say(msg, GameState.get_tokens(), vp_size, clear_top, clear_bottom)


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
	var photos := AssetCache.list_custom_canvases()
	_cards_grid.add_child(CreateView.make(tokens, UITheme.is_phone_portrait(self), _photo_badge_text(), photos.size(), _gallery_columns(),
		func(grid: GridContainer) -> void:
			for item: Dictionary in photos:
				_add_studio_piece(grid, item, "CustomPhotoCard_")
	))
	_animate_cards_stagger()


## Two on a phone, four on an iPad.
func _gallery_columns() -> int:
	return 2 if size.x < 720.0 else (3 if size.x < 1040.0 else 4)


func _studio_progress(item: Dictionary) -> float:
	var cid := str(item.get("id", ""))
	return maxf(GameState.get_canvas_completion(cid), float(GameState.completed_canvases.get(cid, 0.0)))


## Finished: framed on the wall, opens large. Started: the Library's card, opens to paint.
func _add_studio_piece(grid: GridContainer, item: Dictionary, prefix: String) -> void:
	var tokens := GameState.get_tokens()
	var cid := str(item["id"])
	var item_title := str(item.get("title", cid))
	var prog := _studio_progress(item)
	var done := prog >= 0.999
	var shipped := str(item.get("thumb_path", ""))
	if shipped.is_empty() or not (ResourceLoader.exists(shipped) if shipped.begins_with("res://") else FileAccess.file_exists(shipped)):
		shipped = str(item.get("dir", "")) + "/thumb.webp"
	var own := "user://thumbs/%s.png" % cid
	var tex: Texture2D = _load_texture(own) if done and _use_user_thumb(own, shipped) else null
	if tex == null:
		tex = _load_texture(shipped)
	if tex == null:
		tex = _load_texture(FramedExport.full_art_path(item))
	var sep := float(grid.get_theme_constant("h_separation"))
	var room := size.x - float(_margin.get_theme_constant("margin_left") + _margin.get_theme_constant("margin_right"))
	var width := (room - sep * float(_gallery_columns() - 1)) / float(_gallery_columns())
	var column := _cards_grid.get_parent() as ListColumn
	var is_boss := bool(item.get("is_boss", false))
	var boss_cols := 1 if size.x < 720.0 else 2
	if is_boss:
		width = (room - sep * float(boss_cols - 1)) / float(boss_cols)
	if done:
		var piece := WallPiece.new(DifficultyTier.tier_of(item), item_title, tex, tokens, width)
		piece.name = prefix + cid
		if is_boss:
			column.add_wide(piece, boss_cols, true)
		else:
			grid.add_child(piece)
		CardPress.attach(piece, func() -> void:
			IOSBridge.trigger_haptic("light")
			_open_my_art_lightbox(item, tex, piece.frame.get_global_rect())
		)
		return
	var shown := item.duplicate()
	shown["has_art_color"] = true
	var card := AtlasCard.new()
	card.name = prefix + cid
	if is_boss:
		column.add_wide(card, boss_cols, true)
	else:
		grid.add_child(card)
	card.setup(shown, tex, _paper_grain_tex, _reveal_shader, prog, true, false, tokens, GameState.reduced_motion)
	card.custom_minimum_size = AtlasCard.hero_card_size(width, UITheme.is_phone_portrait(self), is_boss)
	card.open_requested.connect(_open_canvas)
	if bool(item.get("is_custom_photo", false)):
		var del := Button.new()
		del.name = "DeleteCustomPhoto_%s" % cid
		del.custom_minimum_size = Vector2(44, 44)
		del.size_flags_horizontal = Control.SIZE_SHRINK_END
		del.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		del.focus_mode = Control.FOCUS_NONE
		del.tooltip_text = "Delete %s" % item_title
		UITheme.apply_danger_button(del, tokens, 22, "close")
		del.text = ""
		del.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.attach_button_feedback(del)
		del.pressed.connect(func() -> void:
			AudioManager.play_button_tap()
			_confirm_delete_custom_photo(cid, item_title)
		)
		card.add_child(del)


func _build_my_art() -> void:
	(_cards_grid.get_parent() as ListColumn).clear_wide()
	for child in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	var tokens := GameState.get_tokens()
	_ensure_create_photo_studio_card(tokens)
	_my_art_empty = false

	var finished: Array[Dictionary] = []
	var started: Array[Dictionary] = []
	var everything: Array[Dictionary] = []
	everything.append_array(AssetCache.list_custom_canvases())
	everything.append_array(AssetCache.list_all_library_canvases())
	for item in everything:
		if str(item.get("id", "")).is_empty():
			continue
		var prog := _studio_progress(item)
		if prog >= 0.999:
			finished.append(item)
		elif prog > 0.001 or bool(item.get("is_custom_photo", false)):
			started.append(item)

	_my_art_has_art = not finished.is_empty() or not started.is_empty()
	if _create_photo_studio_card != null:
		_create_photo_studio_card.visible = (_view_mode == "my_art") and not _my_art_has_art
	if _my_studio_filter.is_empty():
		_my_studio_filter = "Completed" if not finished.is_empty() else "In Progress"
	_update_my_studio_bar_theme()

	var show_started := _my_studio_filter == "In Progress"
	var pieces := started if show_started else finished
	if pieces.is_empty():
		_my_art_empty = true
		_cards_grid.columns = 1
		_cards_grid.add_child(EmptyNote.make(
			"MyStudioInProgressEmpty" if show_started else "MyArtEmptyCard",
			_empty_picture(1 if show_started else 0),
			"Paintings you start will wait for you here." if show_started else "Your finished paintings will hang here.",
			[{"text": "Browse Library", "primary": true, "call": _on_back_to_books_pressed}],
			tokens, UITheme.is_phone_portrait(self)))
		return
	_cards_grid.columns = _gallery_columns()
	for item in pieces:
		_add_studio_piece(_cards_grid, item, "InProgress_" if show_started else "MyArt_")
	_animate_cards_stagger()


## A watercolour from the free paintings, for an empty page.
func _empty_picture(which: int) -> Texture2D:
	var free := AssetCache.list_hero_canvases()
	return _load_texture(str(free[which % free.size()].get("thumb_path", ""))) if not free.is_empty() else null


func _on_save_picture_pressed(item: Dictionary, btn: Button) -> void:
	if btn.disabled:
		return
	btn.disabled = true
	var cid := str(item.get("id", ""))
	var path := await FramedExport.save(self, cid, str(item.get("title", cid)), DifficultyTier.tier_of(item), FramedExport.load_art(item))
	if not is_instance_valid(btn):
		return
	btn.disabled = false
	# The share sheet decides where it goes, and may be cancelled: only then say "Saved".
	var on_result := func(status: String) -> void:
		if not is_instance_valid(btn) or status != "ok":
			return
		AudioManager.play_ready_chime()
		IOSBridge.trigger_haptic("success")
		btn.text = "Saved"
		await get_tree().create_timer(1.8).timeout
		if is_instance_valid(btn):
			btn.text = "Save"
	if path.is_empty() or not IOSBridge.share_image(path):
		btn.text = "Try Again"
		return
	btn.text = "Save"
	IOSBridge.image_share_result.connect(on_result, CONNECT_ONE_SHOT)


func _open_my_art_lightbox(item: Dictionary, tex: Texture2D, from: Rect2 = Rect2()) -> void:
	var existing := get_node_or_null("MyArtLightbox")
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	var cid := str(item.get("id", ""))
	var actions: Array[Dictionary] = [
		{"name": "PaintAgainButton", "text": "Paint Again", "icon": "replay", "call": func(_b: Button) -> void: _confirm_paint_again(item)},
		{"name": "SaveButton", "text": "Save", "icon": "save", "primary": true, "call": func(b: Button) -> void: _on_save_picture_pressed(item, b)},
	]
	if bool(item.get("is_custom_photo", false)):
		actions.push_front({"name": "DeleteButton", "text": "", "icon": "clear", "danger": true, "hint": "Delete", "call": func(_b: Button) -> void:
			_confirm_delete_custom_photo(cid, str(item.get("title", cid)), 110)
		})
	var viewer_cfg := {
		"item": item,
		"title": str(item.get("title", cid)),
		"texture": tex,
		"tier": DifficultyTier.tier_of(item),
		"from": from,
		"actions": actions,
	}
	if not bool(item.get("is_custom_photo", false)) and not cid.is_empty():
		viewer_cfg["favorite_id"] = cid
	ArtViewer.open(self, "MyArtLightbox", viewer_cfg)


func _close_my_art_lightbox() -> void:
	var viewer := get_node_or_null("MyArtLightbox") as ArtViewer
	if viewer != null:
		viewer.close()


func _confirm_paint_again(item: Dictionary) -> void:
	var cid := str(item.get("id", ""))
	Modal.confirm(self, "PaintAgainConfirm", 110, "Start Fresh?",
		"Your finished painting will be cleared so you can paint it again.", "Paint Again",
		func() -> void:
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
			HomeWidget.queue_update()
			_close_my_art_lightbox()
			var target_dir := str(item.get("dir", ""))
			if not target_dir.is_empty():
				_open_canvas(target_dir)
	, true)


## Everything on the page below the header, plus the title: they move as one.
func _page_parts() -> Array[Control]:
	var out: Array[Control] = [_title_vbox]
	for child in $Margin/VBox.get_children():
		if child is Control and child.name != "Header":
			out.append(child as Control)
	return out


func _set_page_shift(alpha: float, x: float, parts: Array[Control] = []) -> void:
	var list := parts if not parts.is_empty() else _page_parts()
	for part in list:
		part.modulate.a = alpha
		part.offset_transform_enabled = x != 0.0
		part.offset_transform_visual_only = x != 0.0
		part.offset_transform_position = Vector2.ZERO if part == _title_vbox else Vector2(x, 0.0)


## slide_dir: -1 goes to something on the right (or deeper), 1 comes back from it.
func _animate_view_switch(slide_dir: float, scroll_to: int = 0) -> void:
	_switch_gen += 1
	var my_gen := _switch_gen
	if _switch_tween != null and _switch_tween.is_valid():
		_switch_tween.kill()
		_switch_tween = null
	var still := DisplayServer.get_name() == "headless"
	var shift := 0.0 if GameState.reduced_motion else 20.0 * slide_dir
	_transitioning_view = not still
	if not still:
		FramePacer.hold(0.6)
		var from_a := _cards_scroll.modulate.a
		var parts_out := _page_parts()
		var tw_out := create_tween()
		_switch_tween = tw_out
		tw_out.tween_method(func(t: float) -> void:
			_set_page_shift(from_a * (1.0 - t), shift * t, parts_out)
		, 0.0, 1.0, 0.05 if GameState.reduced_motion else 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await tw_out.finished
		if not is_inside_tree() or my_gen != _switch_gen:
			return

	_suppress_card_stagger = true
	_build_current_view()
	_suppress_card_stagger = false
	if _studio_tab_bar != null:
		_studio_tab_bar.select(_tab_for_view())
	_cards_scroll.scroll_vertical = 0
	if scroll_to > 0:
		if still:
			_restore_home_scroll(scroll_to)
		else:
			_set_page_shift(0.0, 0.0)
			await _restore_home_scroll(scroll_to)
			if not is_inside_tree() or my_gen != _switch_gen:
				return
	if still:
		return

	# The build took a while: start the way in on a fresh frame, so none of it is skipped.
	var parts_in := _page_parts()
	_set_page_shift(0.0, -shift, parts_in)
	await get_tree().process_frame
	if not is_inside_tree() or my_gen != _switch_gen:
		return
	var tw_in := create_tween()
	_switch_tween = tw_in
	tw_in.tween_method(func(t: float) -> void:
		_set_page_shift(t, -shift * (1.0 - t), parts_in)
	, 0.0, 1.0, 0.07 if GameState.reduced_motion else 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	if not is_inside_tree() or my_gen != _switch_gen:
		return
	_set_page_shift(1.0, 0.0, parts_in)
	_switch_tween = null
	_transitioning_view = false


## A pack with an empty spot in its last row shows its progress there.
func _add_pack_status(canvases: Array, tokens: Dictionary) -> void:
	var column := _cards_grid.get_parent() as ListColumn
	var in_grid := canvases.filter(func(c: Dictionary) -> bool: return not bool(c.get("is_boss", false))).size()
	var has_spot := in_grid % _gallery_columns() != 0
	var done := canvases.filter(func(c: Dictionary) -> bool: return GameState.get_canvas_completion(str(c["id"])) >= 0.999).size()
	column.set_filler(PackStatus.card(_active_pack_id, done, canvases.size(), tokens, UITheme.is_phone_portrait(self)))
	if PackDownloads.is_available() and not (has_spot and PackDownloads.is_ready(_active_pack_id)):
		column.set_row(PackStatus.row(_active_pack_id, tokens))


func _build_cards() -> void:
	(_cards_grid.get_parent() as ListColumn).clear_wide()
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

	if is_store_pack:
		_add_pack_status(canvases, tokens)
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
		if bool(item.get("is_boss", false)):
			(_cards_grid.get_parent() as ListColumn).add_wide(card)
		else:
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
				AudioManager.play_coin_spend()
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
		for i in range(canvases.size()):
			if str(canvases[i].get("id", "")) == newly_id:
				_show_newly_framed(i, _view_build_gen)
	_animate_cards_stagger()


## Back in the list after finishing a painting: its card comes into view, then its frame
## fades in and catches the light once.
func _show_newly_framed(index: int, build_gen: int) -> void:
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		return
	for i in range(3):
		await get_tree().process_frame
	while is_inside_tree() and (TransitionManager.is_busy() or _transitioning_view):
		await get_tree().process_frame
	if not is_inside_tree() or build_gen != _view_build_gen or _painting_place(index) == null:
		return
	FramePacer.hold(2.5)
	var place := _painting_place(index)
	var view := _cards_scroll.get_global_rect()
	view.size.y -= float(_margin.get_theme_constant("margin_bottom"))
	if not view.encloses(place.get_global_rect().grow(-4.0).intersection(Rect2(view.position.x, -1e6, view.size.x, 2e6))):
		SmoothScroll.attach(_cards_scroll).scroll_to(_cards_scroll.get_v_scroll_bar().value + place.get_global_rect().get_center().y - view.get_center().y)
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree() or build_gen != _view_build_gen or _painting_place(index) == null:
		return
	var card := _painting_place(index) as AtlasCard
	if card != null:
		card.play_framed_moment()


## The place of painting `index` in the list; a Grand Canvas comes after the grid.
func _painting_place(index: int) -> Control:
	if index < _cards_grid.get_child_count():
		return _cards_grid.get_child(index) as Control
	var wide := (_cards_grid.get_parent() as ListColumn).wide_cards()
	var i := index - _cards_grid.get_child_count()
	return wide[i] as Control if i < wide.size() else null


func _animate_cards_stagger() -> void:
	if _suppress_card_stagger or _cards_grid == null or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	var i := 0
	for child in _cards_grid.get_children() + (_cards_grid.get_parent() as ListColumn).wide_cards():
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
		if _home_browse_mode == "packages" and not _showing_filter_view():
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
	if _view_mode == "my_art":
		_cards_grid.columns = _gallery_columns()
		return
	if w < 720.0:
		_cards_grid.columns = 1
	elif w < 1080.0:
		_cards_grid.columns = 2
	else:
		_cards_grid.columns = 3


## The width the page on screen was built for. A window that changes width (an iPad turned
## or resized) gets its page built again once it is still.
var _laid_out_width: float = 0.0
var _relayout_pending: bool = false
func _rebuild_after_resize() -> void:
	if _laid_out_width <= 0.0 or absf(_laid_out_width - size.x) < 8.0:
		_laid_out_width = size.x
		return
	if _relayout_pending:
		return
	_relayout_pending = true
	var seen := -1.0
	while is_inside_tree() and not is_equal_approx(seen, size.x):
		seen = size.x
		await get_tree().create_timer(0.12).timeout
	_relayout_pending = false
	if not is_inside_tree() or absf(_laid_out_width - size.x) < 8.0:
		return
	_laid_out_width = size.x
	var was_suppressed := _suppress_card_stagger
	_suppress_card_stagger = true
	_build_current_view()
	_suppress_card_stagger = was_suppressed


func _on_viewport_resized() -> void:
	_rebuild_after_resize()
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var bottom_bar_visible := _nav_pill.visible or (_studio_tab_bar != null and _studio_tab_bar.visible)
	var bottom_margin := (82 if is_phone else 80) if bottom_bar_visible else 24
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
	# The list itself reaches the screen edges (_stretch_list); its padding lines the
	# cards up with the title and leaves room above the tab bar.
	var cards_margin := $Margin/VBox/CardsScroll/CardsMargin as ListColumn
	cards_margin.add_theme_constant_override("margin_left", _margin.get_theme_constant("margin_left"))
	cards_margin.add_theme_constant_override("margin_right", _margin.get_theme_constant("margin_right"))
	cards_margin.add_theme_constant_override("margin_top", 4 if is_phone else 12)
	cards_margin.add_theme_constant_override("margin_bottom", (12 if is_phone else 18) + _margin.get_theme_constant("margin_bottom"))
	if _scroll_handle != null:
		_scroll_handle.bottom_gap = float(_margin.get_theme_constant("margin_bottom"))
	if _list_edges != null:
		_list_edges.bottom_fade = float(_margin.get_theme_constant("margin_bottom")) * 0.8 if bottom_bar_visible else 0.0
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
		UITheme.set_button_icon(_settings_btn, "gear", tokens, false, is_phone)
		_settings_btn.text = "" if is_phone else "Settings"
	if _back_to_books_btn != null:
		var tokens := GameState.get_tokens()
		_back_to_books_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(0, 44)
		UITheme.set_button_icon(_back_to_books_btn, "back", tokens, false, is_phone)
		_back_to_books_btn.text = "" if is_phone else "Library"
	if _dust_motes != null:
		_dust_motes.position = size * 0.5
		_dust_motes.emission_rect_extents = size * 0.5
	_update_grid_columns()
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
	if AssetCache.is_imported(res_path):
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


## The painting that opens as soon as it is on the device, as [pack, painting].
var _awaited_painting: Array[String] = []


func _open_canvas(canvas_dir: String) -> void:
	var meta_path := canvas_dir + "/meta.json"
	if not FileAccess.file_exists(meta_path) and canvas_dir.begins_with(AssetCache.RES_PACKS_DIR):
		var rel := canvas_dir.substr(AssetCache.RES_PACKS_DIR.length())
		var parts := rel.split("/", false)
		if parts.size() >= 3 and parts[1] == "canvases":
			var pack_id := parts[0]
			var canvas_id := parts[2]
			if pack_id != "hero_studio":
				# It may have arrived after this card was made.
				var here := AssetCache.get_canvas_dir(pack_id, canvas_id)
				if FileAccess.file_exists(here + "/meta.json"):
					_open_canvas(here)
					return
				_download_and_open(pack_id, canvas_id)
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
		"favorites_only": _showing_favorites_only,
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
	_showing_favorites_only = bool(st.get("favorites_only", false)) and not _showing_framed_only
	_my_studio_filter = str(st.get("my_studio_filter", ""))
	_pending_scroll_pack_id = str(st.get("scroll_pack_id", ""))
	return maxi(0, int(st.get("scroll", 0)))


func _scroll_to_pack_card(pack_id: String, build_gen: int) -> void:
	if pack_id.is_empty() or _cards_grid == null or _cards_scroll == null:
		return
	var card := _cards_grid.get_node_or_null("LibraryPackCard_" + pack_id) as Control
	if card == null:
		return
	for i in range(4):
		await get_tree().process_frame
		if not is_inside_tree() or build_gen != _view_build_gen or not is_instance_valid(card) or _cards_scroll == null:
			return
	var view := _cards_scroll.get_global_rect()
	view.size.y -= float(_margin.get_theme_constant("margin_bottom"))
	var rect := card.get_global_rect()
	if rect.position.y < view.position.y or rect.end.y > view.end.y:
		var target := maxi(0, roundi(_cards_scroll.get_v_scroll_bar().value + rect.get_center().y - view.get_center().y))
		if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
			_cards_scroll.scroll_vertical = target
		else:
			SmoothScroll.attach(_cards_scroll).scroll_to(target)


func _open_pending_canvas(pending: Dictionary) -> void:
	var pack_id := str(pending.get("pack_id", ""))
	var canvas_id := str(pending.get("canvas_id", ""))
	if pack_id.is_empty() or canvas_id.is_empty():
		return
	var here := AssetCache.get_canvas_dir(pack_id, canvas_id)
	if FileAccess.file_exists(here + "/meta.json"):
		while is_inside_tree() and TransitionManager._is_transitioning:
			await get_tree().process_frame
		if not is_inside_tree():
			return
		_open_canvas(here)
		return
	_download_and_open(pack_id, canvas_id)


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


func _download_and_open(pack_id: String, canvas_id: String) -> void:
	if not _awaited_painting.is_empty():
		return
	_awaited_painting = [pack_id, canvas_id]
	IOSBridge.trigger_haptic("selection")
	FramePacer.hold(1.0)
	TransitionManager.show_download_overlay(_resolve_pack_display_title(pack_id), "Starting...", "Getting your painting",
		_on_painting_finished.bind(pack_id, canvas_id, "cancelled")) # it still arrives, in the background
	PaintingFetch.progress.connect(_on_painting_progress)
	PaintingFetch.finished.connect(_on_painting_finished)
	PackDownloads.open_painting(pack_id, canvas_id)


func _stop_waiting_for_painting() -> void:
	_awaited_painting = []
	if PaintingFetch.progress.is_connected(_on_painting_progress):
		PaintingFetch.progress.disconnect(_on_painting_progress)
	if PaintingFetch.finished.is_connected(_on_painting_finished):
		PaintingFetch.finished.disconnect(_on_painting_finished)


func _on_painting_progress(pack_id: String, canvas_id: String, fraction: float) -> void:
	if _awaited_painting != [pack_id, canvas_id]:
		return
	FramePacer.hold(0.5)
	TransitionManager.set_download_progress(maxf(0.06, fraction), "%d%%" % clampi(roundi(fraction * 100.0), 6, 99))


func _on_painting_finished(pack_id: String, canvas_id: String, err: String) -> void:
	if _awaited_painting != [pack_id, canvas_id]:
		return
	_stop_waiting_for_painting()
	if err.is_empty():
		var resolved_dir := AssetCache.get_canvas_dir(pack_id, canvas_id)
		if FileAccess.file_exists(resolved_dir + "/meta.json"):
			while is_inside_tree() and TransitionManager._is_transitioning:
				await get_tree().process_frame
			if not is_inside_tree():
				return
			TransitionManager.set_download_progress(1.0, "")
			_open_canvas(resolved_dir)
			return
		err = "missing"
	if err == "cancelled":
		TransitionManager.hide_download_overlay()
	else:
		TransitionManager.show_download_error(PackDownloads.friendly_error(err),
			_download_and_open.bind(pack_id, canvas_id),
			func() -> void: TransitionManager.hide_download_overlay())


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


func _set_profile_drawer_open(open: bool) -> void:
	if not open:
		_finish_sound_slider_drags()
		if _profile_drawer.visible:
			Modal.hide_panel(_drawer_scrim, _profile_drawer, 24.0, 1.0)
		return
	(_drawer_scrim as ColorRect).color = Modal.SCRIM_COLOR
	_sync_profile_drawer()
	# From below the screen, solid from the first frame.
	Modal.slide_up_panel(_drawer_scrim, _profile_drawer)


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
		LookFade.cover(self)
		GameState.choose_night_mode(pressed)


func _on_reduced_motion_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.choose_reduced_motion(pressed)


func _on_colorblind_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.colorblind_symbols = pressed


func _on_magnifying_glass_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.magnifying_loupe_enabled = pressed


func _on_fade_buttons_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.fade_buttons_enabled = pressed


func _on_reset_progress_pressed() -> void:
	AudioManager.play_button_tap()
	Modal.confirm(self, "ResetConfirm", 111, "Reset All Progress?",
		"Your painted progress will be erased. Purchases stay yours.", "Erase Progress",
		func() -> void:
			_surprise.clear_history()
			GameState.reset_all_progress()
			HomeWidget.queue_update()
			get_tree().call_deferred("reload_current_scene")
	, true)


func _on_handedness_pressed() -> void:
	GameState.palette_on_right = not GameState.palette_on_right
	_sync_profile_drawer()


func _on_unlock_early_toggled(pressed: bool) -> void:
	if not _syncing_drawer:
		GameState.unlock_early = pressed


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
	_update_studio_tab_bar_theme()
	if not ownership_changed and _view_mode == "shop":
		var shop := _shop_view()
		if shop != null:
			shop.set_meta("signature", "")
		_build_current_view()


func _on_settings_changed() -> void:
	_sync_profile_drawer()
	# An in-place rebuild (a setting, coins, progress) must not replay the card fade-in.
	var was_suppressed := _suppress_card_stagger
	_suppress_card_stagger = true
	_build_current_view()
	_suppress_card_stagger = was_suppressed
	_sync_surprise_viewer()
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
	_handedness_btn.visible = IOSBridge.is_ipad()

	_drawer_title.text = "Settings"
	_display_name_edit.text = GameState.display_name
	_stamps_label.text = "Stamps: %d" % GameState.palette_stamps
	_apple_signin_btn.disabled = not GameState.apple_signin_enabled
	_apple_signin_btn.text = "Sign in with Apple"
	_night_check.button_pressed = GameState.night_mode
	_reduced_motion_check.button_pressed = GameState.reduced_motion
	_larger_text_check().button_pressed = GameState.larger_text
	_colorblind_check.button_pressed = GameState.colorblind_symbols
	_magnifying_glass_check.button_pressed = GameState.magnifying_loupe_enabled
	_fade_buttons_check.button_pressed = GameState.fade_buttons_enabled
	_handedness_btn.text = "Palette Side: Right" if GameState.palette_on_right else "Palette Side: Left"
	_unlock_early_check.button_pressed = GameState.unlock_early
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
			TapGuard.watch(sc)
			SmoothScroll.attach(sc)
			sc.add_child(raw_vbox)
	if _close_drawer_btn != null:
		_close_drawer_btn.custom_minimum_size = Vector2(44, 44)

	_ensure_profile_sound_sliders()
	_sync_reminder_switch()
	_ensure_profile_about_section()
	for check in _profile_drawer.find_children("", "CheckButton", true, false):
		SwitchKnob.on_check(check as CheckButton).set_tokens(GameState.get_tokens())
		_wire_switch_feedback(check as CheckButton)
	_let_drag_through(_profile_drawer.find_child("DrawerScroll", true, false) as ScrollContainer)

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
	# The card's own border; without it the list always had 2 pt left to scroll.
	desired_h += _profile_drawer.get_theme_stylebox("panel").get_minimum_size().y
	var min_h := minf(desired_h, max_h)
	var safe_center_y := top_inset + (vp_size.y - top_inset - bottom_inset) * 0.5
	var offset_y := safe_center_y - vp_size.y * 0.5
	if min_h > 0.0:
		_profile_drawer.offset_left = -sheet_w * 0.5
		_profile_drawer.offset_right = sheet_w * 0.5
		_profile_drawer.offset_top = offset_y - min_h * 0.5
		_profile_drawer.offset_bottom = offset_y + min_h * 0.5


## Switches, buttons and lines keep a touch to themselves by default, so a drag that starts
## on one never reaches the list. They fill nearly all of Settings.
func _let_drag_through(list: ScrollContainer) -> void:
	if list == null:
		return
	for node in list.find_children("*", "Control", true, false):
		var c := node as Control
		if c.mouse_filter == Control.MOUSE_FILTER_STOP and not c is LineEdit:
			c.mouse_filter = Control.MOUSE_FILTER_PASS


## "Larger Text", first in the Comfort group.
func _larger_text_check() -> CheckButton:
	var box := _reduced_motion_check.get_parent()
	var check := box.get_node_or_null("LargerTextCheck") as CheckButton
	if check == null:
		check = CheckButton.new()
		check.name = "LargerTextCheck"
		check.text = "Larger Text"
		check.custom_minimum_size = Vector2(0, 44)
		check.toggled.connect(func(pressed: bool) -> void:
			if not _syncing_drawer:
				GameState.larger_text = pressed
		)
		box.add_child(check)
		box.move_child(check, _reduced_motion_check.get_index())
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		check.add_theme_color_override(c, GameState.get_tokens()["text"])
	return check


func _wire_switch_feedback(check: CheckButton) -> void:
	if check.has_meta("_switch_feedback"):
		return
	check.set_meta("_switch_feedback", true)
	check.toggled.connect(func(on: bool) -> void:
		if _syncing_drawer:
			return
		AudioManager.play_switch(on)
		IOSBridge.trigger_haptic("selection")
		UITheme.trigger_haptic(8, 0.25)
	)


func _finish_sound_slider_drags() -> void:
	if _sound_slider != null and is_instance_valid(_sound_slider):
		_sound_slider.finish_drag(true)
	if _music_slider != null and is_instance_valid(_music_slider):
		_music_slider.finish_drag(true)


func _ensure_profile_sound_sliders() -> void:
	var content_vbox := _profile_drawer.find_child("DrawerVBox", true, false) as VBoxContainer
	if content_vbox == null:
		return
	var tokens := GameState.get_tokens()
	if _sound_slider == null or not is_instance_valid(_sound_slider):
		_sound_slider = content_vbox.get_node_or_null("SoundSlider") as VolumeSlider
		if _sound_slider == null:
			_sound_slider = VolumeSlider.new()
			_sound_slider.name = "SoundSlider"
			_sound_slider.set_label("Painting Sounds")
			_sound_slider.value_previewed.connect(func(val: int) -> void:
				AudioManager.set_sound_bus_volume(val)
			)
			_sound_slider.value_committed.connect(func(val: int, moved_from_muted: bool, user_released: bool) -> void:
				GameState.set_sound_volume(val, moved_from_muted)
				if user_released:
					AudioManager.play_volume_note()
			)
			content_vbox.add_child(_sound_slider)
			var hap_idx := _haptics_check.get_index() if _haptics_check != null and _haptics_check.get_parent() == content_vbox else -1
			if hap_idx >= 0:
				content_vbox.move_child(_sound_slider, hap_idx)
	if _music_slider == null or not is_instance_valid(_music_slider):
		_music_slider = content_vbox.get_node_or_null("MusicSlider") as VolumeSlider
		if _music_slider == null:
			_music_slider = VolumeSlider.new()
			_music_slider.name = "MusicSlider"
			_music_slider.set_label("Music")
			_music_slider.value_previewed.connect(func(val: int) -> void:
				AudioManager.set_music_bus_volume(val)
			)
			_music_slider.value_committed.connect(func(val: int, _moved_from_muted: bool, _user_released: bool) -> void:
				GameState.music_volume = val
			)
			content_vbox.add_child(_music_slider)
			var hap_idx := _haptics_check.get_index() if _haptics_check != null and _haptics_check.get_parent() == content_vbox else -1
			if hap_idx >= 0:
				content_vbox.move_child(_music_slider, hap_idx)
	_sound_slider.set_tokens(tokens)
	_music_slider.set_tokens(tokens)
	if not _sound_slider.is_dragging():
		_sound_slider.set_muted(GameState.muted)
		_sound_slider.set_value(GameState.sound_volume)
	if not _music_slider.is_dragging():
		_music_slider.set_muted(false)
		_music_slider.set_value(0 if not GameState.ambient_enabled else GameState.music_volume)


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
		sec_lbl.add_theme_font_size_override("font_size", 12)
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
		]
		for bd in btn_defs:
			var b := Button.new()
			b.name = bd[0]
			b.text = bd[1]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, UITheme.MIN_TAP)
			b.pressed.connect(bd[2])
			grid.add_child(b)

		# Alone in its row, so as wide as the row.
		var rate := Button.new()
		rate.name = "AboutRateBtn"
		rate.text = "Rate Chalkin"
		rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rate.pressed.connect(_on_about_rate_pressed)
		content_vbox.add_child(rate)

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
		for child in grid_node.get_children() + [content_vbox.get_node_or_null("AboutRateBtn")]:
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
	_show_info_modal("How to Play", "", "", Callable(), HowToPlay.new(GameState.get_tokens()))


func _on_about_credits_pressed() -> void:
	var app_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	_show_info_modal("Credits", "Chalkin v%s\nCreated by Omer Gruia\n\nMade with Godot Engine.\nSet in Lora and Plus Jakarta Sans.\n\nThank you for painting with Chalkin." % app_ver,
		"Licenses", func() -> void: _show_info_modal("Licenses", "", "", Callable(), LicencesPage.new(GameState.get_tokens())))


func _on_about_privacy_pressed() -> void:
	var body := (
		"Chalkin is designed to be calm, private, and 100% ad-free.\n\n"
		+ "• No Ads & No Tracking: We do not include ad networks, cross-app trackers, or third-party analytics.\n\n"
		+ "• On-Device Photos: Create from Photo runs entirely on your iPhone or iPad. Your photos are never uploaded to any server.\n\n"
		+ "• Local Storage: Painting progress, coins, hints, and preferences are stored locally on your device.\n\n"
		+ "• Painting Reminders: Off until you say yes. Your device creates them itself, and nothing is sent anywhere.\n\n"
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
	IOSBridge.open_review_page()


func _show_info_modal(title_text: String, body_text: String, action_label: String = "", action_cb: Callable = Callable(), content: Control = null) -> void:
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

	var overlay := Control.new()
	overlay.name = "SettingsInfoModal"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var scrim := ColorRect.new()
	scrim.color = Modal.SCRIM_COLOR
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(modal_w, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)
	Modal.on_tap_outside(scrim, card, func() -> void: Modal.dismiss(overlay))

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

	UITheme.slim_scrollbar(sc.get_v_scroll_bar(), tokens)
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 8)
	sc.add_child(gutter)
	var body_lbl := content
	if body_lbl == null:
		var text_lbl := Label.new()
		text_lbl.text = body_text
		text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_lbl.add_theme_font_size_override("font_size", 14)
		text_lbl.add_theme_color_override("font_color", tokens["text"])
		body_lbl = text_lbl
	gutter.add_child(body_lbl)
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
	close_btn.pressed.connect(func() -> void: Modal.dismiss(overlay))
	btn_row.add_child(close_btn)
	Modal.present(overlay, scrim, card)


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
		if _list_edges != null:
			_list_edges.sync_look()
	if _category_bar != null:
		SideFade.attach(_category_bar).set_color(bg)
	if _dust_motes != null:
		_dust_motes.emitting = not GameState.reduced_motion
		_dust_motes.color = Color(0.95, 0.78, 0.48, 0.85) if GameState.night_mode else Color(0.78, 0.58, 0.30, 0.8)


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
	sep_style.color = Color(border_col.r, border_col.g, border_col.b, 0.75)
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
	UITheme.set_button_icon(_settings_btn, "gear", tokens, false, is_phone)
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
	UITheme.hug_icon(_reset_progress_btn)

	var theme_checks: Array = [_night_check, _reduced_motion_check, _colorblind_check, _magnifying_glass_check, _fade_buttons_check, _unlock_early_check, _haptics_check]
	for chk in theme_checks:
		chk.add_theme_color_override("font_color", tokens["text"])
		chk.add_theme_color_override("font_hover_color", tokens["text"])
		chk.add_theme_color_override("font_pressed_color", tokens["text"])
	_ensure_profile_sound_sliders()
	_sync_reminder_switch()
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

		top_row.add_child(CreateView.badge_pill(_photo_badge_text(), tokens, "CreatePhotoBadgeLabel"))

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

		right_vb.add_child(CreateView.badge_pill(_photo_badge_text(), tokens, "CreatePhotoBadgeLabel"))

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
		Modal.dismiss(_photo_modal_layer)
	_photo_modal_layer = null
	_photo_prep_build_btn = null
	_photo_prep_status_lbl = null
	_photo_prep_controls.clear()


func _open_create_photo_flow() -> void:
	_close_photo_modal()
	var tokens := GameState.get_tokens()
	var win := Modal.make(self, "PhotoSourceModalLayer", 30, 420.0, tokens, 24)
	_photo_modal_layer = win["layer"]
	Modal.on_tap_outside(win["scrim"], win["card"], _close_photo_modal)
	var vb: VBoxContainer = win["body"]
	Modal.add_title(vb, "Create from Photo", tokens, 26)
	Modal.add_text(vb, "Processed 100% privately on your device.", tokens)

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
	Modal.present(win["layer"], win["scrim"], win["card"])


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
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var win := Modal.make(self, "PhotoPrepModalLayer", 30, 480.0, tokens, 16 if is_phone else 24)
	_photo_modal_layer = win["layer"]
	var vb: VBoxContainer = win["body"]
	UITheme.apply_global_theme(win["card"], tokens)
	(win["card"] as Control).add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	vb.add_theme_constant_override("separation", 10 if is_phone else 12)
	Modal.add_title(vb, "Frame Your Painting", tokens, 22 if is_phone else 24)

	# Whatever the other rows leave free goes to the photo.
	var avail_h := size.y - float(insets.get("top", 0.0)) - float(insets.get("bottom", 0.0)) - 28.0
	var frame_h := clampf(avail_h - 430.0, 170.0, 360.0)
	var crop := PhotoCrop.new(tex, tokens)
	crop.custom_minimum_size = Vector2(frame_h * 0.75, frame_h)
	crop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(crop)
	var hint := Modal.add_text(vb, "Drag to move, pinch to zoom", tokens)
	hint.add_theme_font_size_override("font_size", 13)

	var title_edit := LineEdit.new()
	title_edit.name = "PhotoTitle"
	title_edit.placeholder_text = "My Photo"
	title_edit.max_length = 40
	title_edit.custom_minimum_size = Vector2(0, 44)
	vb.add_child(title_edit)

	var detail := DetailChoice.new(tokens, _analyze_photo_complexity(tex.get_image()))
	vb.add_child(detail)

	_photo_prep_status_lbl = Modal.add_text(vb, "", tokens)
	_photo_prep_status_lbl.visible = false
	_photo_prep_status_lbl.add_theme_font_size_override("font_size", 14)
	_photo_prep_status_lbl.add_theme_color_override("font_color", tokens["accent"])

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vb.add_child(action_row)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(92 if is_phone else 110, 48)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(cancel_btn, tokens, false, 18)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		_close_photo_modal()
	)
	action_row.add_child(cancel_btn)
	_photo_prep_build_btn = Button.new()
	_photo_prep_build_btn.name = "BuildPhotoButton"
	_photo_prep_build_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_prep_build_btn.custom_minimum_size = Vector2(0, 48)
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

	_photo_prep_controls = [title_edit, cancel_btn, _photo_prep_build_btn]
	for row in detail.rows:
		_photo_prep_controls.append(row)

	_photo_prep_build_btn.pressed.connect(func() -> void:
		AudioManager.play_button_tap()
		var p_info := detail.info()
		var painting_title := title_edit.text.strip_edges()
		if painting_title.is_empty():
			painting_title = "My Photo"
		var part := crop.crop()
		var start_fn := func() -> void:
			_start_custom_photo_build(
				preview_path,
				painting_title,
				str(p_info["name"]),
				part.position.x,
				part.position.y,
				part.size.x,
				part.size.y,
				int(p_info["colors"]),
				int(p_info["regions"])
			)
		if GameState.has_studio_pass() or GameState.is_next_custom_photo_free():
			start_fn.call()
		else:
			_show_studio_pass_confirm(start_fn)
	)
	Modal.present(win["layer"], win["scrim"], win["card"])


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


func _confirm_delete_custom_photo(canvas_id: String, title: String, on_layer: int = 30) -> void:
	_close_photo_modal()
	_photo_modal_layer = Modal.confirm(self, "DeletePhotoConfirmLayer", on_layer, "Delete \"%s\"?" % title,
		"This removes the painting and its saved progress from My Studio.", "Delete",
		func() -> void:
			_photo_modal_layer = null
			_close_my_art_lightbox()
			_invalidate_tex_cache_for_canvas(canvas_id)
			AssetCache.delete_custom_canvas(canvas_id)
			_build_current_view()
	, true)
