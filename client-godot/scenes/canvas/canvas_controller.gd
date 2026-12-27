extends Control

signal party_back_requested
signal party_submit_requested(payload: Dictionary)

const DifficultyTier := preload("res://scenes/atlas/difficulty_tier.gd")
const PaintParticles := preload("res://scenes/canvas/paint_particles.gd")

const WaxSeal := preload("res://scenes/canvas/wax_seal.gd")
const TestFill := preload("res://scenes/canvas/test_fill.gd")
const CoinChip := preload("res://scenes/canvas/coin_chip.gd")
const SwatchButton := preload("res://scenes/canvas/swatch_button.gd")
const EdgeCue := preload("res://scenes/canvas/edge_cue.gd")
const ShapeRings := preload("res://scenes/canvas/shape_rings.gd")
const BossMinimap := preload("res://scenes/canvas/boss_minimap.gd")
const HudFade := preload("res://scenes/canvas/hud_fade.gd")
const SidePalette := preload("res://scenes/canvas/side_palette.gd")
const HeartBtn := preload("res://ui/heart_button.gd")

const BLOOM_SLOTS := 32
const BLOOM_DURATION_DEFAULT := 0.34
const BLOOM_DURATION_TIMELAPSE := 0.14
## With this few shapes left the cue that finds them is free, and their numbers pulse.
const LAST_SHAPES := 5
const LAST_SHAPES_PULSE_SEC := 4.0
const STREAK_GAP_SEC := 1.2
const UNDO_FADE_SEC := 0.2
const CLEAR_WASH_SEC := 0.45
const MAX_UNDO_ACTIONS := 100
const MAX_HISTORY_ENTRIES := 2500
const SAVE_DEBOUNCE_SEC := 0.6
const MAX_SAVE_BYTES := 64000
# A Grand Canvas has up to 1,000 shapes: about 110 KB with every stroke of its replay.
const MAX_BOSS_SAVE_BYTES := 200000
const BOSS_WAX := Vector3(0.74, 0.53, 0.19)
const SYMBOL_GLYPHS := ["●", "○", "▲", "□", "◆", "+", "×", "—"]

const TOUCH_GRACE_SEC := 0.055
const TOUCH_DRAG_COMMIT_PX := 6.0
const PAINT_REACH_PX := 14.0

@onready var _bg_rect: ColorRect = $BackgroundLayer/Background
@onready var _camera: Camera2D = $WorldViewport/CanvasCamera
@onready var _canvas_sprite: Sprite2D = $WorldViewport/CanvasSprite
@onready var _label_overlay: Node2D = $WorldViewport/LabelOverlay
@onready var _hud_layer: CanvasLayer = $HUDLayer
@onready var _hud_margin: MarginContainer = $HUDLayer/HUDMargin
@onready var _hud_vbox: VBoxContainer = $HUDLayer/HUDMargin/HUD
@onready var _left_pill: PanelContainer = $HUDLayer/HUDMargin/HUD/TopRow/LeftPill
@onready var _center_pill: PanelContainer = $HUDLayer/HUDMargin/HUD/TopRow/CenterPill
@onready var _center_hbox: HBoxContainer = $HUDLayer/HUDMargin/HUD/TopRow/CenterPill/CenterMargin/CenterHBox
@onready var _right_pill: PanelContainer = $HUDLayer/HUDMargin/HUD/TopRow/RightPill
@onready var _main_hbox: HBoxContainer = $HUDLayer/HUDMargin/HUD/MainHBox
@onready var _canvas_area_spacer: Control = $HUDLayer/HUDMargin/HUD/MainHBox/CanvasAreaSpacer
@onready var _palette_rail: PanelContainer = $HUDLayer/HUDMargin/HUD/PaletteRail
@onready var _aux_box: BoxContainer = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/AuxBox
@onready var _palette_scroll: ScrollContainer = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/PaletteScroll
@onready var _palette_list: GridContainer = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/PaletteScroll/PaletteList
@onready var _swap_rail_btn: Button = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/SwapRailButton
@onready var _mix_btn: Button = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/MixButton
@onready var _rail_vbox: BoxContainer = $HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox
@onready var _status_label: Label = $HUDLayer/HUDMargin/HUD/TopRow/LeftPill/LeftMargin/LeftHBox/StatusLabel
@onready var _ftue_sweep_chip: PanelContainer = $HUDLayer/FTUESweepChip
@onready var _ftue_chip_label: Label = $HUDLayer/FTUESweepChip/ChipMargin/ChipRow/ChipLabel
@onready var _tip_chip_row: BoxContainer = $HUDLayer/FTUESweepChip/ChipMargin/ChipRow
@onready var _tip_dismiss_btn: Button = $HUDLayer/FTUESweepChip/ChipMargin/ChipRow/ChipDismissBtn
@onready var _celebration_banner: PanelContainer = $HUDLayer/CelebrationBanner
@onready var _completion_title_label: Label = $HUDLayer/CelebrationBanner/BannerMargin/BannerVBox/CompletionTitleLabel
@onready var _completion_subtitle_label: Label = $HUDLayer/CelebrationBanner/BannerMargin/BannerVBox/CompletionSubtitleLabel
@onready var _replay_timelapse_btn: Button = $HUDLayer/CelebrationBanner/BannerMargin/BannerVBox/ButtonsRow/ReplayTimelapseButton
@onready var _next_canvas_btn: Button = $HUDLayer/CelebrationBanner/BannerMargin/BannerVBox/ButtonsRow/NextCanvasButton
@onready var _return_atlas_btn: Button = $HUDLayer/CelebrationBanner/BannerMargin/BannerVBox/ButtonsRow/ReturnAtlasButton

@onready var _back_btn: Button = $HUDLayer/HUDMargin/HUD/TopRow/LeftPill/LeftMargin/LeftHBox/BackButton
@onready var _undo_btn: Button = $HUDLayer/HUDMargin/HUD/TopRow/RightPill/RightMargin/RightHBox/UndoButton
@onready var _redo_btn: Button = $HUDLayer/HUDMargin/HUD/TopRow/RightPill/RightMargin/RightHBox/RedoButton
@onready var _hint_btn: Button = $HUDLayer/HUDMargin/HUD/TopRow/RightPill/RightMargin/RightHBox/HintButton
@onready var _menu_btn: Button = $HUDLayer/HUDMargin/HUD/TopRow/RightPill/RightMargin/RightHBox/MenuButton

@onready var _studio_menu: PanelContainer = $HUDLayer/StudioMenu
@onready var _mode_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/ModeButton
@onready var _timelapse_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/TimelapseButton
@onready var _zoom_reset_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/ZoomResetButton
@onready var _night_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/NightButton
@onready var _symbols_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/SymbolsButton
@onready var _mute_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/MuteButton
@onready var _clear_btn: Button = $HUDLayer/StudioMenu/MenuMargin/MenuVBox/ClearButton

@onready var _clear_confirm: PanelContainer = $HUDLayer/ClearConfirm
@onready var _confirm_title: Label = $HUDLayer/ClearConfirm/ConfirmMargin/ConfirmVBox/ConfirmTitle
@onready var _confirm_body: Label = $HUDLayer/ClearConfirm/ConfirmMargin/ConfirmVBox/ConfirmBody
@onready var _cancel_clear_btn: Button = $HUDLayer/ClearConfirm/ConfirmMargin/ConfirmVBox/ConfirmButtons/CancelClearButton
@onready var _confirm_clear_btn: Button = $HUDLayer/ClearConfirm/ConfirmMargin/ConfirmVBox/ConfirmButtons/ConfirmClearButton

var _submit_daily_btn: Button
var _clear_scrim: ColorRect
var _daily_theme_label: Label
var _submit_party_btn: Button = null
var _party_banner_label: Label = null
var party_mode: bool = false
var party_modifiers: Array[String] = []
var party_modifier_state: Dictionary = {}

var _canvas_id: String = ""
var _canvas_size: Vector2 = Vector2(512, 512)
var _meta: Dictionary = {}
var _meta_sig: String = ""
var _palette: Array[Dictionary] = []
var _regions_by_id: Dictionary = {}
var _regions_list: Array[Dictionary] = []

var _id_map_img: Image
var _lineart_img: Image
var _lineart_tex: Texture2D = null
var _lut_color_img: Image
var _lut_color_tex: ImageTexture
var _lut_meta_img: Image
var _lut_meta_tex: ImageTexture
var _paper_grain_tex: Texture2D
var _has_art_color: bool = false
var _art_color_img: Image = null
var _art_color_tex: Texture2D = null
var _shader_mat: ShaderMaterial

var _bloom_origins: Array[Vector3] = []
var _bloom_region_ids: Array[int] = []
var _bloom_colors: Array[Color] = []
var _bloom_reach: Array[float] = []
var _streak: int = 0
var _last_fill_time: float = -10.0
var _idle_time: float = 0.0
var _undo_fade_tween: Tween = null
var _outlined_rid: int = 0
var _clear_wash_tween: Tween = null
var _milestone_tween: Tween = null
var _current_time: float = 0.0

var _mode: String = "paint_by_number" # or "free_expression"
var _active_palette_idx: int = 1
var _erase_tool: bool = false

var _region_state: Dictionary = {} # int(id) -> { "hex": String|null, "tex": int, "ts": int }
var _minimap: BossMinimap = null
var _history: Array[Dictionary] = [] # { "r": int, "hex": String|null, "tex": int, "t": int }
var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []

var _is_painting: bool = false
var _pending_touch_id: int = -1
var _pending_touch_pos: Vector2 = Vector2.ZERO
var _pending_touch_time: float = 0.0
var _last_swept_region_id: int = 0
var _hovered_region_id: int = 0
var _highlighted_palette_idx: int = -1
var _hint_timer: float = 0.0

var _timelapse_active: bool = false
var _timelapse_events: Array[Dictionary] = []
var _timelapse_idx: int = 0
var _timelapse_elapsed: float = 0.0
var _timelapse_step_sec: float = 0.08
# The replay starts with a lead: hold on the full picture, then the colours fade softly
# back to line art. _timelapse_active is already true, so input stays blocked.
const FINISH_HOLD_SEC := 0.6
const FILL_FADE_SEC := 0.35
const FINISH_SKIP_GUARD_SEC := 0.4
var _replay_lead_active: bool = false
var _replay_lead_tween: Tween = null
var _finish_anim_elapsed: float = 0.0
# A finished painting that was reopened: artwork and finish card, no palette.
var _finished_view: bool = false

var _mixing_dish: MixingDish
var _has_mix_swatches: bool = false
var _is_compact_layout: bool = false
var _side_palette_active: bool = false
var _side_rail_spacer: Control = null
var _palette_smooth_scroll: SmoothScroll = null
var _last_palette_on_right: bool = true
var _last_synced_rail_rect: Rect2 = Rect2()
var _entrance_tween: Tween = null
var _palette_buttons: Array[Dictionary] = []

var _ftue_active: bool = false
var _ftue_taps: int = 0
var _ftue_drag_swept_count: int = 0
var _ftue_sweep_dismissed: bool = false
# Last first-session tip: most shapes are under 22 pt at the phone fit, so teach zoom.
var _ftue_zoom_tip_active: bool = false
const FTUE_ZOOM_TIP_SEC := 5.0
## Nothing painted for this long: point at the bulb, once.
const BULB_TIP_AFTER_SEC := 20.0
const BULB_TIP_SEC := 6.0
var _unpainted_sec: float = 0.0
const REMINDER_PICTURE_SEC := 3.0
var _reminder_picture_in: float = 0.0
var _bulb_tip_active: bool = false
## Apple Pencil tip: on an iPad, a moment after a painting opens, in three paintings. Not in
## the first painting, which has its own tips.
const PENCIL_TIP_AFTER_SEC := 1.5
const PENCIL_TIP_SEC := 10.0
var _pencil_tip_wanted: bool = false
var _pencil_tip_wait: float = 0.0
var _pencil_tip_active: bool = false
var _pencil_tip_shown_here: bool = false
var _completed_this_session: bool = false
var _wax_seal: WaxSeal = null
var _stamp_frame := -1
var _test_fill_btn: Button = null
var _coin_chip: CoinChip = null
var _pack_progress_label: Label = null
var _finish_icons_row: HBoxContainer = null
var _finish_heart_btn: Button = null
var _finish_heart_spacer: Control = null
var _favorite_btn: Button = null
var _favorite_glyph: Control = null
var _pending_finish_music: bool = false
var _pending_confetti: bool = false
var _seal_dip_tween: Tween = null
var _saved_reset_tween: Tween = null
var _stamp_seal_btn: Button
var _save_picture_btn: Button
var _share_video_btn: Button
var _soften_lines_btn: Button = null
var _soften_lines: bool = false
var _soften_lines_tween: Tween = null
var _reveal_tween: Tween = null
var _art_reveal_progress: float = 0.0
var _swatch_scroll_tween: Tween = null
var _swatch_peek_home: int = -1
var _banner_bottom_off: float = 0.0
var _banner_fit_serial: int = 0
var _banner_grow_from_top: float = NAN
var _banner_rise_tween: Tween = null
var _wax_seal_stamped: bool = false

var _living_breath_tween: Tween = null
var _living_motes: CPUParticles2D = null
var _zoom_pill: PanelContainer = null
var _zoom_out_btn: Button = null
var _zoom_fit_btn: Button = null
var _zoom_in_btn: Button = null
var _calm_toast: Toast = null
var _hud_fade: RefCounted = null
var _pending_celebration_reveal: bool = false
# The library thumbnail render (about 60 ms) waits until the reveal is over, so it
# does not stall the finishing tap. Back and Next also save it.
var _pending_completion_thumbnail: bool = false
var _thumb_state_hash: int = 0
var _widget_state_hash: int = 0
var _widget_image_canvas_id: String = ""
var _test_thumb_capture: Callable = Callable()
var _leaving: bool = false
var _swatch_flash_tween: Tween = null
var _loupe_ctrl: ColorRect = null
var _loupe_mat: ShaderMaterial = null
var _edge_cue_btn: EdgeCue = null
var _edge_cue_target_wp: Vector2 = Vector2.ZERO
var _edge_cue_breath_tween: Tween = null
var _out_of_hints_modal_layer: CanvasLayer = null

const RESUME_PAUSE_SEC := 0.5
const RESUME_GLIDE_SEC := 0.6
enum _ResumePhase { NONE, WAIT_LAYOUT, WAIT_UNCOVER, WAIT_PAUSE, GLIDING }
var _resume_phase: int = _ResumePhase.NONE
var _resume_view: Dictionary = {}
var _resume_loaded_view: Dictionary = {}
var _kept_view: Dictionary = {}
var _kept_at: Dictionary = {}
var _resume_serial: int = 0
var _resume_pause_timer: float = 0.0
var _loaded_has_save: bool = false
var _loaded_updated_at_ms: int = 0
var _loaded_last_color: int = -1
var _paint_dirty_since_load: bool = false
var _baseline_view: Dictionary = {}
var _baseline_view_ready: bool = false
var _baseline_color: int = -1
var _swallow_resume_touch_ids: Dictionary = {}
var _swallow_resume_mouse: bool = false


class _ChalkRingControl extends Control:
	var ring_color: Color = Color("#C46B50")
	var progress: float = 0.0

	func _draw() -> void:
		var radius := lerpf(6.0, 24.0, progress)
		var alpha := lerpf(0.48, 0.0, progress)
		var col := Color(ring_color.r, ring_color.g, ring_color.b, alpha)
		draw_arc(size * 0.5, radius, 0.0, TAU, 28, col, 2.2, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_forget_swallowed_touches() # the release may never arrive
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _canvas_id.is_empty() and not party_mode:
			_save_state_on_leave()
			Reminders.plan()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			_update_home_widget_on_pause()
	elif what == NOTIFICATION_OS_MEMORY_WARNING:
		# Drop optional CPU copies; GPU textures remain valid and re-decompress lazily if exporting
		_lineart_img = null
		_art_color_img = null


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	if GameState.active_daily_mode or party_mode:
		_mode = "free_expression"
	_init_bloom_arrays()
	_setup_mixing_dish()
	_setup_wax_seal_ritual()
	_setup_favorite_menu_row()
	_setup_zoom_pill()
	_setup_edge_cue()
	_setup_calm_toast()
	_setup_hud_fade()
	_setup_loupe()
	_setup_daily_mode_ui()
	_setup_party_mode_ui()
	_connect_ui()
	_load_canvas_bundle(GameState.selected_canvas_dir)
	_last_palette_on_right = GameState.palette_on_right
	_apply_theme()
	_apply_safe_area_insets()
	_update_responsive_layout()
	_update_palette_rail_side()
	_refresh_hud_labels()
	_update_hint_button_badge()
	call_deferred("_position_zoom_pill")
	call_deferred("_sync_camera_bounds", true)
	IOSBridge.set_edge_defer(true)
	EdgeSwipeBack.attach(
		self,
		_on_back_pressed,
		func() -> bool:
			return not _leaving and not _is_finish_animating() and not _clear_confirm.visible and not _studio_menu.visible and not Modal.any_open(self) and (_mixing_dish == null or not _mixing_dish.visible) and not _camera.is_multi_touch_active(),
		func() -> void:
			_palette_smooth_scroll.let_go()
			# Drops the press of any palette button, as a scroll does, so letting go picks nothing.
			_palette_rail.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
			_cancel_pending_touch()
			_is_painting = false
			_last_swept_region_id = 0
			_update_loupe(Vector2.ZERO, false)
			_forget_swallowed_touches()
			_camera.reset_touches()
	)
	_play_entrance()


## The palette rises (or slides in from the side) and the buttons drop in as the curtain opens, swatches one by one.
func _play_entrance() -> void:
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or not TransitionManager.is_busy():
		return
	var tops: Array[Control] = [_left_pill, _center_pill, _right_pill]
	var swatches: Array[Control] = []
	for entry in _palette_buttons:
		swatches.append(entry["btn"] as Control)
	var is_side := _side_palette_active
	var side_sign := 1.0 if GameState.palette_on_right else -1.0
	for c: Control in tops + [_palette_rail]:
		c.offset_transform_enabled = true
		if c == _palette_rail and is_side:
			c.offset_transform_position.x = 24.0 * side_sign
			c.offset_transform_position.y = 0.0
		else:
			c.offset_transform_position.y = 24.0 if c == _palette_rail else -12.0
		c.modulate.a = 0.0
	for c in swatches:
		if is_side:
			c.offset_transform_position.x = 14.0 * side_sign
		else:
			c.offset_transform_position.y = 14.0
	await TransitionManager.uncovering
	if not is_inside_tree():
		return
	FramePacer.wake()
	var tw := create_tween().set_parallel(true)
	_entrance_tween = tw
	for c: Control in tops + [_palette_rail]:
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(0.08)
		var prop := "offset_transform_position:x" if (c == _palette_rail and is_side) else "offset_transform_position:y"
		tw.tween_property(c, prop, 0.0, 0.34).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# The wave runs over the swatches on screen: about 6 on a phone, 16 or more on an iPad.
	var vert := _palette_is_vertical()
	var scroll_pos := float(_get_palette_scroll_value())
	var vis_len := _palette_scroll.size.y if vert else _palette_scroll.size.x
	var order := {}
	for c in swatches:
		if not is_instance_valid(c):
			continue
		var c_start := c.position.y if vert else c.position.x
		var c_end := c_start + (c.size.y if vert else c.size.x)
		if c_end > scroll_pos and c_start < scroll_pos + vis_len:
			order[c] = order.size()
	var step := minf(0.025, 0.3 / maxf(1.0, float(order.size())))
	var sw_prop := "offset_transform_position:x" if is_side else "offset_transform_position:y"
	for c in swatches:
		if is_instance_valid(c):
			tw.tween_property(c, sw_prop, 0.0, 0.32).set_delay(0.12 + step * float(order.get(c, 0))).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The finish card: name, coins, the stamp button; once stamped, a big Next and four
## captioned tools. The back arrow leads to the Library, so it needs no button here.
func _setup_wax_seal_ritual() -> void:
	var vbox := _celebration_banner.get_node_or_null("BannerMargin/BannerVBox") as VBoxContainer
	var old_row := _celebration_banner.get_node_or_null("BannerMargin/BannerVBox/ButtonsRow") as Container
	if vbox == null or old_row == null:
		return
	_wax_seal = WaxSeal.new()
	_wax_seal.cue.connect(_on_wax_seal_cue)
	_canvas_sprite.get_parent().add_child(_wax_seal)

	var title_idx := _completion_subtitle_label.get_index()
	var title_row := HBoxContainer.new()
	title_row.name = "FinishTitleRow"
	title_row.add_theme_constant_override("separation", 4)
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(title_row)
	vbox.move_child(title_row, title_idx)
	_finish_heart_spacer = Control.new()
	_finish_heart_spacer.name = "FinishTitleSpacer"
	_finish_heart_spacer.custom_minimum_size = Vector2(44, 0)
	_finish_heart_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(_finish_heart_spacer)
	vbox.remove_child(_completion_subtitle_label)
	_completion_subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_completion_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_row.add_child(_completion_subtitle_label)
	_finish_heart_btn = HeartBtn.new("", false)
	_finish_heart_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_finish_heart_btn)

	_pack_progress_label = Label.new()
	_pack_progress_label.name = "PackProgressLabel"
	_pack_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pack_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pack_progress_label.visible = false
	vbox.add_child(_pack_progress_label)
	vbox.move_child(_pack_progress_label, title_row.get_index() + 1)

	_coin_chip = CoinChip.new()
	_coin_chip.visible = false
	_coin_chip.ticked.connect(func(_step: int) -> void: AudioManager.play_coin_tick(_step))
	vbox.add_child(_coin_chip)

	_stamp_seal_btn = Button.new()
	_stamp_seal_btn.name = "StampWaxSealButton"
	_stamp_seal_btn.text = "Stamp Wax Seal"
	_stamp_seal_btn.pressed.connect(_on_stamp_wax_seal_pressed)
	vbox.add_child(_stamp_seal_btn)

	for b: Button in [_next_canvas_btn, _return_atlas_btn, _replay_timelapse_btn]:
		old_row.remove_child(b)
	_next_canvas_btn.text = "Next Painting"
	_return_atlas_btn.text = "Back to Library"
	for b: Button in [_stamp_seal_btn, _next_canvas_btn, _return_atlas_btn]:
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if b.get_parent() == null:
			vbox.add_child(b)
	vbox.remove_child(old_row)
	old_row.queue_free()

	_finish_icons_row = HBoxContainer.new()
	_finish_icons_row.name = "FinishIconsRow"
	_finish_icons_row.add_theme_constant_override("separation", 6)
	vbox.add_child(_finish_icons_row)
	_save_picture_btn = _add_finish_tool("SavePictureButton", "Save", "save")
	_save_picture_btn.tooltip_text = "Save Picture"
	_save_picture_btn.pressed.connect(_on_save_picture_pressed)
	_share_video_btn = _add_finish_tool("ShareVideoButton", "Video", "video")
	_share_video_btn.tooltip_text = "Share Video"
	_share_video_btn.pressed.connect(_on_share_video_pressed)
	_soften_lines_btn = _add_finish_tool("SoftenLinesButton", "Compare", "compare")
	_soften_lines_btn.tooltip_text = "Hold to see your colors"
	_soften_lines_btn.button_down.connect(_on_compare_held.bind(true))
	_soften_lines_btn.button_up.connect(_on_compare_held.bind(false))
	_replay_timelapse_btn.text = "Replay"
	_replay_timelapse_btn.set_meta("tool_icon", "replay")
	_style_finish_tool(_replay_timelapse_btn)
	_finish_icons_row.add_child(_replay_timelapse_btn)
	_video_ring = _VideoRing.new()
	_share_video_btn.add_child(_video_ring)


func _add_finish_tool(node_name: String, caption: String, icon_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = caption
	b.set_meta("tool_icon", icon_name)
	_style_finish_tool(b)
	_finish_icons_row.add_child(b)
	return b


## Icon above a small caption, at least 44 pt each way, no pill.
func _style_finish_tool(b: Button, active: bool = false) -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_pill_button(b, tokens, false, 14)
	b.custom_minimum_size = Vector2(64, 56)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.icon = UITheme.load_icon(str(b.get_meta("tool_icon", "check")))
	b.expand_icon = false
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_constant_override("h_separation", 2)
	b.add_theme_font_size_override("font_size", 12)
	var fg: Color = tokens["accent"] if active else tokens["text"]
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("icon_disabled_color", tokens["text_muted"])
	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(4)
	var held := UITheme.make_button_style(tokens, "normal", false, 14)
	held.shadow_size = 0
	held.border_color.a = 0.0
	held.set_content_margin_all(4)
	b.add_theme_stylebox_override("normal", held if active else clear)
	for st in ["hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, clear)
	b.add_theme_stylebox_override("pressed", held)


## Progress around the Video icon while the film is made.
class _VideoRing extends Control:
	var progress := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false

	func set_progress(v: float) -> void:
		progress = clampf(v, 0.0, 1.0)
		visible = true
		queue_redraw()

	func _draw() -> void:
		var tokens := GameState.get_tokens()
		var c := Vector2(size.x * 0.5, 15.0)
		draw_arc(c, 17.0, 0.0, TAU, 40, Color(tokens["border"], 0.7), 2.5, true)
		draw_arc(c, 17.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 40, tokens["accent"], 2.5, true)


var _video_ring: _VideoRing = null
var _video_wait_tween: Tween = null
var _hud_dim_tween: Tween = null
var _saving_picture: bool = false
var _sharing_video: bool = false


func _set_celebration_hud_dimmed(dimmed: bool) -> void:
	if _hud_dim_tween != null and _hud_dim_tween.is_valid():
		_hud_dim_tween.kill()
	var target_alpha := 0.0 if dimmed else 1.0
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		for ctrl in [_palette_rail, _right_pill]:
			if ctrl != null:
				ctrl.modulate.a = target_alpha
				ctrl.visible = not dimmed
		_sync_side_rail_spacer_visibility()
		return
	_hud_dim_tween = create_tween()
	_hud_dim_tween.set_parallel(true)
	for ctrl in [_palette_rail, _right_pill]:
		if ctrl == null:
			continue
		if not dimmed:
			ctrl.visible = true
		_hud_dim_tween.tween_property(ctrl, "modulate:a", target_alpha, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not dimmed:
		_sync_side_rail_spacer_visibility()
	if dimmed:
		_hud_dim_tween.chain().tween_callback(func() -> void:
			for ctrl in [_palette_rail, _right_pill]:
				if is_instance_valid(ctrl):
					ctrl.visible = false
			_sync_side_rail_spacer_visibility()
		)


## One tap pours and stamps the seal; another one, here or on the picture, skips to the end.
func _on_stamp_wax_seal_pressed() -> void:
	if _wax_seal.is_playing():
		_wax_seal.skip()
		return
	if _wax_seal_stamped:
		return
	_wax_seal_stamped = true
	_place_wax_seal()
	FramePacer.hold(WaxSeal.TOTAL_SEC + 0.3)
	_stamp_seal_btn.modulate.a = 0.45
	_wax_seal.play()


func _on_wax_seal_cue(cue: String) -> void:
	match cue:
		"pour":
			AudioManager.play_wax_pour()
			IOSBridge.trigger_haptic("light")
		"drip":
			IOSBridge.trigger_haptic("light")
		"contact":
			_stamp_frame = Engine.get_process_frames()
			AudioManager.play_wax_stamp()
			IOSBridge.trigger_haptic("wax_seal")
			UITheme.trigger_haptic(22, 0.65)
			_dip_picture()
		"release":
			# Skipping gives both cues at once; the stamp is then the only sound.
			if _stamp_frame != Engine.get_process_frames():
				AudioManager.play_wax_reveal()
				IOSBridge.trigger_haptic("success")
			_show_stamped_controls()
			_fit_celebration_banner_size()


func _place_wax_seal() -> void:
	if _wax_seal == null or _camera == null:
		return
	_wax_seal.place(_canvas_size, float(_camera.get("_home_zoom")), 104.0 if UITheme.is_phone_portrait(self) else 140.0)


func _dip_picture() -> void:
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	if _seal_dip_tween != null and _seal_dip_tween.is_valid():
		_seal_dip_tween.kill()
	var dip := -7.0 / maxf(_camera.zoom.y, 0.05)
	_seal_dip_tween = create_tween()
	_seal_dip_tween.tween_property(_camera, "offset:y", dip, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_seal_dip_tween.tween_property(_camera, "offset:y", 0.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The card after stamping: Next and the four tools.
func _show_stamped_controls() -> void:
	_stamp_seal_btn.visible = false
	_stamp_seal_btn.modulate.a = 1.0
	_finish_icons_row.visible = true
	for b: Button in [_save_picture_btn, _share_video_btn, _soften_lines_btn, _replay_timelapse_btn]:
		b.visible = true
	var has_next := not _find_next_canvas_entry().is_empty()
	_refresh_pack_progress_label()
	_next_canvas_btn.visible = has_next
	_return_atlas_btn.text = "Back" if str(_meta.get("pack_id", "")) == "custom_photos" else "Back to Library"
	_return_atlas_btn.visible = not has_next


func _fit_celebration_banner_size() -> void:
	if _celebration_banner == null or not is_instance_valid(_celebration_banner):
		return
	# A card already on screen that needs more room rises to it; its top edge never jumps.
	var old_top := NAN
	if _celebration_banner.visible and _celebration_banner.modulate.a > 0.9 and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		old_top = _celebration_banner.offset_top
	if _banner_rise_tween != null and _banner_rise_tween.is_valid():
		_banner_rise_tween.kill()
	var is_phone := UITheme.is_phone_portrait(self)
	var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
	var w := minf(vp_w - 20.0, 400.0)
	_celebration_banner.custom_minimum_size = Vector2.ZERO
	var h := _celebration_banner.get_combined_minimum_size().y
	var bottom_pad := float(UITheme.get_safe_insets(self).get("bottom", 0.0))
	_banner_bottom_off = (-8.0 - bottom_pad) if is_phone else (-10.0 - bottom_pad)
	_celebration_banner.offset_left = -w * 0.5
	_celebration_banner.offset_right = w * 0.5
	_banner_grow_from_top = old_top
	_place_banner(h, maxf(0.0, old_top - (_banner_bottom_off - h)) if is_finite(old_top) else 0.0)
	_settle_banner_height.call_deferred()


## Puts the card at its resting place, `lowered` points further down (it rises from there).
func _place_banner(h: float, lowered: float) -> void:
	_celebration_banner.offset_bottom = _banner_bottom_off + lowered
	_celebration_banner.offset_top = _banner_bottom_off + lowered - h


# Containers report their final height a frame later. The picture is refitted once,
# to that height.
func _settle_banner_height() -> void:
	if _celebration_banner == null or not is_instance_valid(_celebration_banner) or not is_inside_tree():
		return
	_banner_fit_serial += 1
	var serial := _banner_fit_serial
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(_celebration_banner) or serial != _banner_fit_serial:
		return
	var h := _celebration_banner.get_combined_minimum_size().y
	if h <= 0.0:
		h = _celebration_banner.size.y
	_place_banner(h, 0.0)
	_refit_glide()
	if is_nan(_banner_grow_from_top):
		return
	var lowered := 28.0 if is_inf(_banner_grow_from_top) else _banner_grow_from_top - (_banner_bottom_off - h)
	_banner_grow_from_top = NAN
	if lowered <= 1.0:
		return
	_place_banner(h, lowered)
	_banner_rise_tween = create_tween()
	_banner_rise_tween.tween_method(func(v: float) -> void: _place_banner(h, v), lowered, 0.0, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# Refit around the banner and glide home. configure_bounds(reset_view=true) would kill
# the completion reset_zoom() glide and teleport the camera on the finishing tap.
func _refit_glide() -> void:
	if not is_inside_tree() or _camera == null:
		return
	_sync_camera_bounds(false)
	_camera.reset_zoom()


func _capture_gpu_canvas_image(out_w: int) -> Image:
	if _test_thumb_capture.is_valid():
		return await _test_thumb_capture.call(out_w)
	if DisplayServer.get_name() == "headless":
		return null
	if _canvas_sprite == null or _canvas_sprite.texture == null or _shader_mat == null:
		return null
	# Duplicate the shader material so live canvas uniforms never flash on screen.
	var capture_mat := _shader_mat.duplicate() as ShaderMaterial
	if capture_mat == null:
		return null
	capture_mat.set_shader_parameter("selected_palette_idx", -1)
	capture_mat.set_shader_parameter("hovered_region_id", 0)
	capture_mat.set_shader_parameter("hint_region_id", 0)
	capture_mat.set_shader_parameter("outline_region_id", 0)
	capture_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
	capture_mat.set_shader_parameter("living_breath", 0.0)
	capture_mat.set_shader_parameter("fill_fade", 0.0)
	if _completed_this_session or _finished_view:
		capture_mat.set_shader_parameter("reveal_progress", 1.0)

	var aspect := _canvas_size.y / maxf(_canvas_size.x, 1.0)
	var out_h := maxi(1, int(round(float(out_w) * aspect)))
	var vp := SubViewport.new()
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.size = Vector2i(out_w, out_h)
	var spr := Sprite2D.new()
	spr.texture = _canvas_sprite.texture
	spr.centered = false
	spr.position = Vector2.ZERO
	spr.material = capture_mat
	spr.scale = Vector2(float(out_w) / maxf(_canvas_size.x, 1.0), float(out_h) / maxf(_canvas_size.y, 1.0))
	vp.add_child(spr)
	add_child(vp)
	await get_tree().process_frame
	if is_inside_tree():
		await RenderingServer.frame_post_draw
	if not is_inside_tree():
		if is_instance_valid(vp):
			vp.queue_free()
		return null
	var tex := vp.get_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGB8:
			img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img


func _extract_art_color_image() -> Image:
	if not _has_art_color or _art_color_tex == null:
		return null
	var img := _art_color_tex.get_image()
	if img == null or img.is_empty():
		return null
	var copy_img := img.duplicate() as Image
	if copy_img == null or copy_img.is_empty():
		return null
	if copy_img.is_compressed():
		if copy_img.decompress() != OK:
			return null
	if copy_img.has_mipmaps():
		copy_img.clear_mipmaps()
	if copy_img.get_format() != Image.FORMAT_RGB8:
		copy_img.convert(Image.FORMAT_RGB8)
	return copy_img


func _on_save_picture_pressed() -> void:
	if _canvas_id.is_empty() or _saving_picture:
		return
	_saving_picture = true
	if _save_picture_btn != null:
		_save_picture_btn.disabled = true
	var art_img: Image = null
	# When viewing the finished watercolor reveal, export the crisp full-resolution artwork
	# directly instead of risking a flat SubViewport/CPU fallback on iOS Metal.
	if _has_art_color and _art_reveal_progress >= 0.5:
		art_img = _extract_art_color_image()
	if art_img == null and DisplayServer.get_name() != "headless":
		art_img = await _capture_gpu_canvas_image(_picture_width(1200))
	if art_img == null and _has_art_color:
		art_img = _extract_art_color_image()
	if art_img == null:
		art_img = _render_colored_image(_picture_width(768))
	if art_img == null:
		_saving_picture = false
		if _save_picture_btn != null:
			_save_picture_btn.disabled = false
		return
	var out_path := await FramedExport.save(self, _canvas_id, str(_meta.get("title", "")), DifficultyTier.tier_of(_meta), art_img)
	if not out_path.is_empty():
		if not IOSBridge.image_share_result.is_connected(_on_image_share_result):
			IOSBridge.image_share_result.connect(_on_image_share_result, CONNECT_ONE_SHOT)
		if not IOSBridge.share_image(out_path):
			_on_image_share_result("error")
	else:
		_on_image_share_result("error")
	if _save_picture_btn != null:
		_save_picture_btn.disabled = false
	_saving_picture = false


## "Saved" shows only once the share sheet really did something with the picture.
func _on_image_share_result(status: String) -> void:
	if status == "error":
		_show_calm_toast("Couldn't save the picture. Please try again.")
	if status != "ok" or _save_picture_btn == null:
		return
	AudioManager.play_ready_chime()
	IOSBridge.trigger_haptic("success")
	_save_picture_btn.text = "Saved"
	_save_picture_btn.icon = UITheme.load_icon("check")
	if _saved_reset_tween != null and _saved_reset_tween.is_valid():
		_saved_reset_tween.kill()
	_saved_reset_tween = create_tween()
	_saved_reset_tween.tween_interval(1.8)
	_saved_reset_tween.tween_callback(_reset_save_button)


func _reset_save_button() -> void:
	_save_picture_btn.text = "Save"
	_save_picture_btn.icon = UITheme.load_icon("save")


## The pictures of the film, on the GPU (see VideoFilm). False: use the simple way below.
func _write_video_frames_gpu(dir: String) -> bool:
	if _canvas_sprite == null or _shader_mat == null:
		return false
	# Old strokes are dropped from long histories; start with any region they covered.
	var in_history := {}
	for h in _history:
		in_history[int(h.get("r", 0))] = true
	var fills: Array[Dictionary] = []
	for rid in _region_state.keys():
		if not in_history.has(int(rid)):
			fills.append({"r": int(rid), "hex": (_region_state[rid] as Dictionary).get("hex", null)})
	for h in _history:
		fills.append({"r": int(h.get("r", 0)), "hex": h.get("hex", null)})
	var complete := _regions_list.size() > 0 and _count_filled_regions() >= _regions_list.size()
	FramePacer.hold(12.0)
	return await VideoFilm.new().write_gpu(self, dir, _canvas_sprite.texture, _shader_mat, _lut_color_img, fills,
		complete and _has_art_color, func(v: float) -> void: _video_ring.set_progress(0.7 * v))


## Fallback when the GPU path is unavailable.
func _write_video_frames_cpu(frames_user_dir: String) -> void:
	var frame_idx := 0
	var sample_steps := 16
	var list := ""
	if _history.is_empty():
		var final_img := _render_colored_image(600)
		if final_img != null:
			for _i in range(sample_steps):
				final_img.save_png("%s/frame_%03d.png" % [frames_user_dir, frame_idx])
				frame_idx += 1
	else:
		var fills: Dictionary = {}
		var applied := 0
		for s in range(sample_steps):
			var target_count := int(round(float(s) / float(sample_steps - 1) * float(_history.size())))
			while applied < target_count and applied < _history.size():
				var h := _history[applied]
				var rid := int(h.get("r", 0))
				var hex_val: Variant = h.get("hex", null)
				if hex_val == null:
					fills.erase(rid)
				else:
					fills[rid] = Color(str(hex_val))
				applied += 1
			var step_img := _render_colored_image_from_fills(600, fills)
			if step_img != null:
				step_img.save_png("%s/frame_%03d.png" % [frames_user_dir, frame_idx])
				frame_idx += 1
			if DisplayServer.get_name() != "headless" and (s % 4 == 3):
				await get_tree().process_frame
				if not is_inside_tree():
					return

	for i in range(frame_idx):
		list += "frame_%03d.png %d\n" % [i, 75 if i == frame_idx - 1 else 8]
	var list_file := FileAccess.open("%s/frames.txt" % frames_user_dir, FileAccess.WRITE)
	if list_file != null:
		list_file.store_string(list)


func _on_share_video_pressed() -> void:
	if _canvas_id.is_empty() or _sharing_video:
		return
	_sharing_video = true
	if _share_video_btn != null:
		_share_video_btn.disabled = true
		_share_video_btn.text = "Making…"
		_video_ring.set_progress(0.02)
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame

	var frames_user_dir := "user://exports/timelapse_frames"
	var frames_abs_dir := ProjectSettings.globalize_path(frames_user_dir)
	DirAccess.make_dir_recursive_absolute(frames_abs_dir)
	var da := DirAccess.open(frames_user_dir)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if not da.current_is_dir() and (fname.ends_with(".png") or fname.ends_with(".jpg") or fname == "frames.txt"):
				da.remove(fname)
			fname = da.get_next()
		da.list_dir_end()

	var wrote := await _write_video_frames_gpu(frames_user_dir)
	if not is_inside_tree():
		_sharing_video = false
		return
	if not wrote:
		await _write_video_frames_cpu(frames_user_dir)
		if not is_inside_tree():
			_sharing_video = false
			return

	var out_mp4 := "user://exports/%s_timelapse.mp4" % _canvas_id.validate_filename()
	AudioManager.play_button_tap()
	# The button stays busy until native has encoded the file and opened the share sheet.
	if IOSBridge.share_timelapse_video(frames_user_dir, out_mp4, VideoFilm.FPS, VideoFilm.music_file()):
		if not IOSBridge.video_share_result.is_connected(_on_video_share_result):
			IOSBridge.video_share_result.connect(_on_video_share_result, CONNECT_ONE_SHOT)
		_video_wait_tween = create_tween()
		_video_wait_tween.tween_method(_video_ring.set_progress, 0.7, 0.96, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_on_video_share_result("error")


func _on_video_share_result(status: String) -> void:
	_sharing_video = false
	if _video_wait_tween != null and _video_wait_tween.is_valid():
		_video_wait_tween.kill()
	_video_ring.visible = false
	if _share_video_btn != null:
		_share_video_btn.text = "Video"
		_share_video_btn.disabled = false
	if status != "ok":
		_show_calm_toast("Couldn't make the video. Please try again.")


func _reset_soften_lines() -> void:
	_soften_lines = false
	if _soften_lines_tween != null and _soften_lines_tween.is_valid():
		_soften_lines_tween.kill()
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("lineart_opacity", 1.0)
	if _soften_lines_btn != null:
		_soften_lines_btn.text = "Compare" if _has_art_color else "Lines"
		_soften_lines_btn.tooltip_text = "Hold to see your colors" if _has_art_color else "Soften Lines"
		_style_finish_tool(_soften_lines_btn)


## Compare is press and hold; paintings without final art toggle their lines instead.
func _on_compare_held(down: bool) -> void:
	if _has_art_color:
		if down != _soften_lines:
			_on_soften_lines_pressed()
	elif down:
		_on_soften_lines_pressed()


func _on_soften_lines_pressed() -> void:
	_soften_lines = not _soften_lines
	if _soften_lines_tween != null and _soften_lines_tween.is_valid():
		_soften_lines_tween.kill()
	if _has_art_color:
		var target_reveal := 0.0 if _soften_lines else 1.0
		if _soften_lines_btn != null:
			_soften_lines_btn.text = "Compare"
			_style_finish_tool(_soften_lines_btn, _soften_lines)
		if _shader_mat == null:
			return
		_shader_mat.set_shader_parameter("lineart_opacity", 1.0)
		if _reveal_tween != null and _reveal_tween.is_valid():
			_reveal_tween.kill()
			_reveal_tween = null
		if GameState.reduced_motion or DisplayServer.get_name() == "headless":
			_set_art_reveal(target_reveal)
		else:
			var start_reveal := _art_reveal_progress
			_soften_lines_tween = create_tween()
			_soften_lines_tween.tween_method(func(val: float) -> void:
				_art_reveal_progress = val
				if _shader_mat != null:
					_shader_mat.set_shader_parameter("reveal_progress", val)
			, start_reveal, target_reveal, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	var target_alpha := 0.14 if _soften_lines else 1.0
	if _soften_lines_btn != null:
		_soften_lines_btn.text = "Soft" if _soften_lines else "Lines"
		_style_finish_tool(_soften_lines_btn, _soften_lines)
	if _shader_mat == null:
		return
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_shader_mat.set_shader_parameter("lineart_opacity", target_alpha)
	else:
		var start_alpha := float(_shader_mat.get_shader_parameter("lineart_opacity"))
		_soften_lines_tween = create_tween()
		_soften_lines_tween.tween_method(func(val: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("lineart_opacity", val)
		, start_alpha, target_alpha, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _setup_party_mode_ui() -> void:
	if not party_mode:
		return
	_mode_btn.disabled = true
	if party_modifiers.has("no_undo"):
		_undo_btn.disabled = true
		_redo_btn.disabled = true
	_party_banner_label = Label.new()
	_party_banner_label.add_theme_font_size_override("font_size", 14)
	_party_banner_label.visible = false
	_center_hbox.add_child(_party_banner_label)
	_submit_party_btn = Button.new()
	_submit_party_btn.text = "Submit Entry"
	_submit_party_btn.custom_minimum_size = Vector2(0, 36)
	_submit_party_btn.pressed.connect(func():
		party_submit_requested.emit(get_party_submission_payload())
	)
	_center_hbox.add_child(_submit_party_btn)
	_center_pill.visible = true


func set_party_banner(theme_text: String, timer_text: String) -> void:
	if _party_banner_label == null:
		return
	var parts: Array[String] = []
	if not theme_text.strip_edges().is_empty():
		parts.append(theme_text.strip_edges())
	if not timer_text.strip_edges().is_empty():
		parts.append(timer_text.strip_edges())
	_party_banner_label.text = " · ".join(parts)
	_party_banner_label.visible = not _party_banner_label.text.is_empty()


func get_party_submission_payload() -> Dictionary:
	return _build_state_payload()


func _setup_daily_mode_ui() -> void:
	if not GameState.active_daily_mode:
		return
	_mode_btn.disabled = true
	if not GameState.active_daily_theme.strip_edges().is_empty():
		_daily_theme_label = Label.new()
		_daily_theme_label.text = "Theme: %s" % GameState.active_daily_theme
		_daily_theme_label.add_theme_font_size_override("font_size", 14)
		_center_hbox.add_child(_daily_theme_label)
	_submit_daily_btn = Button.new()
	_submit_daily_btn.text = "Submit to Daily Battle"
	_submit_daily_btn.custom_minimum_size = Vector2(0, 36)
	_submit_daily_btn.disabled = true
	_submit_daily_btn.pressed.connect(_on_submit_daily_pressed)
	_center_hbox.add_child(_submit_daily_btn)
	_center_pill.visible = true


func _init_bloom_arrays() -> void:
	_bloom_origins.resize(BLOOM_SLOTS)
	_bloom_region_ids.resize(BLOOM_SLOTS)
	_bloom_colors.resize(BLOOM_SLOTS)
	_bloom_reach.resize(BLOOM_SLOTS)
	for i in range(BLOOM_SLOTS):
		_bloom_origins[i] = Vector3.ZERO
		_bloom_region_ids[i] = 0
		_bloom_colors[i] = Color(0, 0, 0, 0)
		_bloom_reach[i] = 0.25


func _setup_mixing_dish() -> void:
	_mixing_dish = MixingDish.new()
	_mixing_dish.visible = false
	_hud_layer.add_child(_mixing_dish)
	_mixing_dish.mix_unlocked.connect(_on_mix_unlocked)
	_mixing_dish.close_requested.connect(func(): _mixing_dish.visible = false)


func _connect_ui() -> void:
	UITheme.mark_nav_silent(_back_btn)
	UITheme.mark_nav_silent(_return_atlas_btn)
	# These answer with their own sound.
	for own: Button in [_undo_btn, _redo_btn, _hint_btn, _confirm_clear_btn, _night_btn, _symbols_btn, _mute_btn]:
		UITheme.mark_nav_silent(own)
	_back_btn.pressed.connect(_on_back_pressed)
	_return_atlas_btn.pressed.connect(_on_return_atlas_pressed)
	_replay_timelapse_btn.pressed.connect(_on_timelapse_pressed)
	_next_canvas_btn.pressed.connect(_on_next_canvas_pressed)
	_tip_dismiss_btn.pressed.connect(_dismiss_pencil_tip)
	_undo_btn.pressed.connect(_on_undo_pressed)
	_redo_btn.pressed.connect(_on_redo_pressed)
	_hint_btn.pressed.connect(_on_hint_pressed)
	_menu_btn.pressed.connect(_on_menu_pressed)
	_palette_scroll.scroll_started.connect(_cancel_swatch_peek)
	SideFade.attach(_palette_scroll)
	_palette_smooth_scroll = SmoothScroll.attach(_palette_scroll)
	_palette_smooth_scroll.enabled = false
	if _main_hbox != null:
		_main_hbox.sort_children.connect(_sync_palette_rail_rect)
	_palette_scroll.resized.connect(_fit_side_rows)
	_mix_btn.pressed.connect(_on_mix_btn_pressed)

	_mode_btn.pressed.connect(func():
		_set_studio_menu_open(false)
		_on_mode_pressed()
	)
	_timelapse_btn.pressed.connect(func():
		_set_studio_menu_open(false)
		_on_timelapse_pressed()
	)
	_zoom_reset_btn.pressed.connect(func():
		_set_studio_menu_open(false)
		_on_zoom_reset_pressed()
	)
	_night_btn.pressed.connect(func():
		LookFade.cover(self)
		GameState.choose_night_mode(not GameState.night_mode)
		AudioManager.play_switch(GameState.night_mode)
		_refresh_hud_labels()
	)
	_symbols_btn.pressed.connect(func():
		GameState.colorblind_symbols = not GameState.colorblind_symbols
		AudioManager.play_switch(GameState.colorblind_symbols)
		_label_overlay.set_display_flags(_mode == "paint_by_number", GameState.colorblind_symbols)
		_rebuild_palette_buttons()
		_refresh_hud_labels()
	)
	_mute_btn.pressed.connect(func():
		var sound_on := not GameState.muted and GameState.sound_volume > 0
		if sound_on:
			GameState.muted = true
		elif GameState.sound_volume <= 0:
			GameState.set_sound_volume(GameState.UNMUTE_FALLBACK_VOLUME, true)
		else:
			GameState.muted = false
		AudioManager.play_switch(not GameState.muted and GameState.sound_volume > 0)
		_refresh_hud_labels()
	)
	_test_fill_btn = TestFill.add_button(_clear_btn, _on_test_fill_pressed)
	_clear_btn.pressed.connect(_on_clear_requested)
	_cancel_clear_btn.pressed.connect(_close_clear_confirm)
	_confirm_clear_btn.pressed.connect(func():
		_close_clear_confirm()
		_on_clear_pressed()
	)
	_swap_rail_btn.pressed.connect(func():
		GameState.palette_on_right = not GameState.palette_on_right
		_update_palette_rail_side()
		call_deferred("_sync_camera_bounds", false)
	)
	_camera.zoom_changed.connect(_on_camera_zoom_changed)
	_camera.camera_moved.connect(_update_edge_cue)
	_camera.camera_moved.connect(_label_overlay.queue_redraw)
	resized.connect(_on_viewport_resized)
	GameState.theme_changed.connect(_on_theme_changed)
	GameState.settings_changed.connect(_on_game_state_settings_changed)


func _exit_tree() -> void:
	if _hud_fade != null:
		_hud_fade.cleanup()
	_flush_pending_save()
	IOSBridge.set_edge_defer(false)
	_close_out_of_hints_modal()
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_game_state_settings_changed):
		GameState.settings_changed.disconnect(_on_game_state_settings_changed)


func _on_game_state_settings_changed() -> void:
	if not GameState.fade_buttons_enabled:
		_reset_hud_fade()
	if GameState.palette_on_right != _last_palette_on_right:
		_last_palette_on_right = GameState.palette_on_right
		_update_palette_rail_side()
		_refit_after_resize()
		_show_active_swatch_after_layout()
	_update_hint_button_badge()
	_update_edge_cue()
	_refresh_favorite_controls()


func _is_favorite_allowed() -> bool:
	if _canvas_id.is_empty() or _canvas_id == "unknown":
		return false
	if bool(_meta.get("is_custom_photo", false)) or str(_meta.get("pack_id", "")) == "custom_photos":
		return false
	if GameState.selected_canvas_dir.begins_with(AssetCache.CUSTOM_CANVASES_DIR):
		return false
	return true


func _setup_favorite_menu_row() -> void:
	var menu_vbox := _studio_menu.get_node_or_null("MenuMargin/MenuVBox")
	if menu_vbox == null:
		return
	_favorite_btn = Button.new()
	_favorite_btn.name = "FavoriteButton"
	_favorite_btn.custom_minimum_size = Vector2(236, 44)
	_favorite_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_favorite_btn.focus_mode = Control.FOCUS_NONE
	_favorite_btn.text = "Favorite"
	var blank_img := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
	blank_img.fill(Color(0, 0, 0, 0))
	_favorite_btn.icon = ImageTexture.create_from_image(blank_img)
	_favorite_btn.expand_icon = false
	_favorite_btn.add_theme_constant_override("icon_max_width", 18)
	_favorite_btn.add_theme_constant_override("h_separation", 10)
	menu_vbox.add_child(_favorite_btn)
	menu_vbox.move_child(_favorite_btn, _mute_btn.get_index() + 1)
	_favorite_glyph = HeartBtn.make_glyph(18.0)
	_favorite_btn.add_child(_favorite_glyph)
	var place_glyph := func() -> void:
		if not is_instance_valid(_favorite_btn) or not is_instance_valid(_favorite_glyph):
			return
		var sb := _favorite_btn.get_theme_stylebox("normal")
		var left := sb.get_margin(SIDE_LEFT) if sb != null else 12.0
		_favorite_glyph.position = Vector2(left, (_favorite_btn.size.y - _favorite_glyph.size.y) * 0.5).round()
	_favorite_btn.resized.connect(place_glyph)
	place_glyph.call_deferred()
	_favorite_btn.pressed.connect(func() -> void:
		if not _is_favorite_allowed():
			return
		GameState.toggle_favorite(_canvas_id)
		IOSBridge.trigger_haptic("selection")
		HeartBtn.pop_glyph(_favorite_glyph)
		_refresh_favorite_controls()
	)


func _refresh_favorite_controls() -> void:
	var allowed := _is_favorite_allowed()
	var is_fav := allowed and GameState.is_favorite(_canvas_id)
	var tokens := GameState.get_tokens()
	if _favorite_btn != null:
		_favorite_btn.visible = allowed
		_favorite_btn.text = "Favorited" if is_fav else "Favorite"
		if _favorite_glyph != null:
			HeartBtn.update_glyph(_favorite_glyph, is_fav, tokens)
	if _finish_heart_btn != null:
		_finish_heart_btn.visible = allowed
		_finish_heart_btn.set_canvas_id(_canvas_id if allowed else "")
		_finish_heart_btn.restyle(tokens, false)
	if _finish_heart_spacer != null:
		_finish_heart_spacer.visible = allowed


func _is_free_ftue_hints() -> bool:
	return not GameState.ftue_completed and _canvas_id == "ftue_sunlit_fern"


func _update_hint_button_badge() -> void:
	if _hint_btn == null:
		return
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(self)
	if _is_free_ftue_hints():
		_hint_btn.text = "" if is_phone else "Hint"
		_hint_btn.custom_minimum_size = Vector2(44, 44) if is_phone else Vector2(0, 44)
		_hint_btn.add_theme_color_override("font_color", tokens["text"])
		_hint_btn.tooltip_text = "Hint"
		return
	var rem := GameState.get_total_hints_remaining()
	_hint_btn.text = ("%d" % rem) if is_phone else ("Hint %d" % rem)
	_hint_btn.custom_minimum_size = Vector2(64, 44) if is_phone else Vector2(0, 44)
	if rem > 0:
		_hint_btn.add_theme_color_override("font_color", tokens["text"])
	else:
		_hint_btn.add_theme_color_override("font_color", tokens["text_muted"])
	_hint_btn.tooltip_text = "Hints (%d left · %d free today)" % [rem, GameState.get_free_hints_remaining()]


func _show_ftue_zoom_tip() -> void:
	_ftue_zoom_tip_active = true
	_show_tip_chip("Pinch to zoom in on small shapes")
	get_tree().create_timer(FTUE_ZOOM_TIP_SEC).timeout.connect(_hide_ftue_zoom_tip)


func _hide_ftue_zoom_tip() -> void:
	if not _ftue_zoom_tip_active or not is_inside_tree():
		return
	_ftue_zoom_tip_active = false
	_ftue_sweep_chip.visible = false


func _show_tip_chip(text: String, can_dismiss: bool = false) -> void:
	_reset_hud_fade()
	_ftue_chip_label.text = text
	_tip_dismiss_btn.visible = can_dismiss
	_ftue_sweep_chip.visible = true
	_place_tip_chip()


## Under the top row on a phone. An iPad with the bottom rail sits above the paints;
## with the side palette it sits at bottom-center of the free canvas area.
func _place_tip_chip() -> void:
	if not is_inside_tree():
		return
	var is_phone := UITheme.is_phone_portrait(self)
	_tip_chip_row.vertical = is_phone
	var min_sz := _ftue_sweep_chip.get_combined_minimum_size()
	var height := maxf(40.0, min_sz.y)
	if _side_palette_active:
		var free_rect := _get_canvas_visible_rect()
		var r := SidePalette.tip_chip_rect(maxf(240.0, min_sz.x), height, free_rect)
		_ftue_sweep_chip.anchor_left = 0.0
		_ftue_sweep_chip.anchor_right = 0.0
		_ftue_sweep_chip.offset_left = r.position.x
		_ftue_sweep_chip.offset_right = r.end.x
		_ftue_sweep_chip.offset_top = r.position.y
		_ftue_sweep_chip.offset_bottom = r.end.y
		return
	var top := 64.0 + float(UITheme.get_safe_insets(self).get("top", 0.0))
	if not is_phone:
		var rail := _palette_rail.get_global_rect()
		if rail.position.y > 200.0:
			top = rail.position.y - 12.0 - height
	_ftue_sweep_chip.anchor_left = 0.5
	_ftue_sweep_chip.anchor_right = 0.5
	var w := maxf(240.0, min_sz.x)
	_ftue_sweep_chip.offset_left = -w * 0.5
	_ftue_sweep_chip.offset_right = w * 0.5
	_ftue_sweep_chip.offset_top = top
	_ftue_sweep_chip.offset_bottom = top + height


## A reminder shows the painting as it was left, also when the app is closed from here:
## the picture is saved in a quiet moment, never while painting.
func _tick_reminder_picture(delta: float) -> void:
	if not GameState.reminders_enabled or _reminder_picture_in <= 0.0:
		return
	_reminder_picture_in -= delta
	if _reminder_picture_in <= 0.0 and not _leaving and not _finished_view and not _completed_this_session and not _timelapse_active and not party_mode and _mode == "paint_by_number":
		_save_colored_thumbnail()


func _tick_bulb_tip(delta: float) -> void:
	if GameState.bulb_tip_done or _bulb_tip_active:
		return
	_unpainted_sec += delta
	if _unpainted_sec < BULB_TIP_AFTER_SEC or _ftue_sweep_chip.visible or _camera.is_gliding():
		return
	if _timelapse_active or _completed_this_session or _finished_view or _mode != "paint_by_number" or party_mode:
		return
	if not _hint_btn.is_visible_in_tree() or GameState.get_total_hints_remaining() <= 0:
		return
	_bulb_tip_active = true
	_reset_hud_fade()
	GameState.bulb_tip_done = true
	_show_tip_chip("Stuck? Tap the bulb for a hint")
	if not GameState.reduced_motion:
		UITheme.pulse_scale(_hint_btn, 1.16, 0.5)
	get_tree().create_timer(BULB_TIP_SEC).timeout.connect(_hide_bulb_tip)


func _hide_bulb_tip() -> void:
	if _bulb_tip_active and is_inside_tree():
		_bulb_tip_active = false
		_ftue_sweep_chip.visible = false


## Keeps watching for a Pencil after the tip is gone, so its owner does not get it again.
func _tick_pencil_tip(delta: float) -> void:
	if not _pencil_tip_wanted:
		return
	if _camera.is_stylus_active() or IOSBridge.is_pencil_active():
		_pencil_tip_wanted = false
		GameState.pencil_tips_shown = GameState.PENCIL_TIP_TIMES
		_hide_pencil_tip()
		return
	if _pencil_tip_shown_here or TransitionManager.is_busy() or _ftue_sweep_chip.visible:
		return
	if _timelapse_active or _completed_this_session or _finished_view or party_mode or GameState.active_daily_mode:
		return
	_pencil_tip_wait += delta
	if _pencil_tip_wait < PENCIL_TIP_AFTER_SEC:
		return
	_pencil_tip_active = true
	_pencil_tip_shown_here = true
	GameState.pencil_tips_shown += 1
	# The last time there is nothing left to stop.
	_show_tip_chip("Tip: Painting feels best with Apple Pencil", GameState.pencil_tips_shown < GameState.PENCIL_TIP_TIMES)
	get_tree().create_timer(PENCIL_TIP_SEC).timeout.connect(_hide_pencil_tip)


func _dismiss_pencil_tip() -> void:
	GameState.pencil_tips_shown = GameState.PENCIL_TIP_TIMES
	_pencil_tip_wanted = false
	_hide_pencil_tip()


func _hide_pencil_tip() -> void:
	if _pencil_tip_active and is_inside_tree():
		_pencil_tip_active = false
		_ftue_sweep_chip.visible = false


func _on_camera_zoom_changed(z: float) -> void:
	if _ftue_zoom_tip_active and _camera.is_zoomed_in():
		_hide_ftue_zoom_tip()
	_label_overlay.set_zoom(z)
	_update_zoom_pill_state()
	call_deferred("_position_zoom_pill")
	_update_edge_cue()


func _on_theme_changed(_is_night: bool) -> void:
	_reset_hud_fade()
	_apply_theme()


func _load_image_any(res_or_user_path: String) -> Image:
	var img := AssetCache.load_rgba(res_or_user_path)
	if img == null:
		push_error("Failed to load image: " + res_or_user_path)
	return img


func _get_cpu_image_from_tex(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		if img.decompress() != OK:
			return null
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _load_texture_direct(res_or_user_path: String) -> Texture2D:
	if AssetCache.is_imported(res_or_user_path):
		var res := ResourceLoader.load(res_or_user_path)
		if res is Texture2D:
			return res as Texture2D
	return null


func _load_canvas_bundle(canvas_dir: String) -> void:
	var meta_path := canvas_dir + "/meta.json"
	var meta_file := FileAccess.open(meta_path, FileAccess.READ)
	if meta_file == null:
		push_error("Failed to open meta.json at: " + meta_path)
		return
	var parsed: Variant = JSON.parse_string(meta_file.get_as_text())
	meta_file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid meta.json format")
		return

	_meta = parsed
	_canvas_id = str(_meta.get("canvas_id", "unknown"))
	_canvas_size = Vector2(float(_meta.get("width", 512)), float(_meta.get("height", 512)))
	if not party_mode and not GameState.active_daily_mode:
		GameState.set_last_canvas(canvas_dir, str(_meta.get("title", "")))

	_palette.clear()
	_has_mix_swatches = false
	if party_mode and party_modifiers.has("limited_4_palette"):
		var allowed: Array = party_modifier_state.get("allowed_palette", [])
		for i in range(allowed.size()):
			_palette.append({"idx": i + 1, "hex": str(allowed[i]), "is_mix": false})
	else:
		for p in _meta.get("palette", []):
			_palette.append(p)
			if bool(p.get("is_mix", false)):
				_has_mix_swatches = true
	if not _palette.is_empty():
		_active_palette_idx = int(_palette[0].get("idx", 1))

	_regions_by_id.clear()
	_regions_list.clear()
	for r in _meta.get("regions", []):
		var rid := int(r.get("id", 0))
		_regions_by_id[rid] = r
		_regions_list.append(r)
	_meta_sig = SaveSync.compute_meta_sig(_meta)

	# Load the line art directly as imported Texture2D when bundled (avoids CPU RGBA8 duplicate);
	# fall back to raw buffer + mipmaps for custom user photos.
	_lineart_img = null
	_lineart_tex = _load_texture_direct(canvas_dir + "/lineart.png")
	var lineart_tex: Texture2D = _lineart_tex
	if lineart_tex == null:
		_lineart_img = _load_image_any(AssetCache.art_file(canvas_dir, "lineart"))
		if _lineart_img == null:
			_canvas_id = ""
			_meta_sig = ""
			_regions_by_id.clear()
			_regions_list.clear()
			_palette.clear()
			return
		var lineart_mip := _lineart_img.duplicate() as Image
		lineart_mip.generate_mipmaps()
		lineart_tex = ImageTexture.create_from_image(lineart_mip)
		_lineart_tex = lineart_tex

	# Load the id map (no mipmaps, kept in RAM for O(1) hit-testing)
	_id_map_img = _load_image_any(AssetCache.art_file(canvas_dir, "id_map"))
	if _id_map_img == null:
		_canvas_id = ""
		_meta_sig = ""
		_regions_by_id.clear()
		_regions_list.clear()
		_palette.clear()
		_lineart_img = null
		_lineart_tex = null
		return
	var id_map_tex := ImageTexture.create_from_image(_id_map_img)

	# Create 256x256 LUT images & textures
	_lut_color_img = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	_lut_color_img.fill(Color(0, 0, 0, 0))
	_lut_color_tex = ImageTexture.create_from_image(_lut_color_img)

	_lut_meta_img = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	_lut_meta_img.fill(Color(0, 0, 0, 1))
	for rid in _regions_by_id.keys():
		if rid < 0 or rid >= 65536:
			continue
		var r: Dictionary = _regions_by_id[rid]
		var target_idx := int(r.get("target_palette_idx", 1))
		var luma_byte := int(round(clampf(float(r.get("canonical_luma", 0.5)), 0.0, 1.0) * 255.0))
		_lut_meta_img.set_pixel(rid & 0xFF, rid >> 8, Color.from_rgba8(target_idx, luma_byte, 0, 255))
	_lut_meta_tex = ImageTexture.create_from_image(_lut_meta_img)

	_paper_grain_tex = GameState.get_paper_grain_texture()

	# Configure Canvas Sprite & ShaderMaterial
	var shader := load("res://shaders/canvas_fill.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
	_shader_mat.set_shader_parameter("id_map_tex", id_map_tex)
	_shader_mat.set_shader_parameter("lineart_tex", lineart_tex)
	_shader_mat.set_shader_parameter("lut_color_tex", _lut_color_tex)
	_shader_mat.set_shader_parameter("lut_meta_tex", _lut_meta_tex)
	_shader_mat.set_shader_parameter("paper_grain_tex", _paper_grain_tex)
	_shader_mat.set_shader_parameter("is_base_layer", true)
	_shader_mat.set_shader_parameter("soft_lineart", int(_meta.get("pipeline_version", 1)) >= 2)
	_shader_mat.set_shader_parameter("paper_base_rgb", GameState.get_paper_base_rgb())
	_shader_mat.set_shader_parameter("living_breath", 0.0)
	_shader_mat.set_shader_parameter("fill_fade", 0.0)
	_reset_soften_lines()
	_shader_mat.set_shader_parameter("bloom_duration", BLOOM_DURATION_DEFAULT)
	_shader_mat.set_shader_parameter("wet_edge", 1.0)
	_shader_mat.set_shader_parameter("reduced_motion", GameState.reduced_motion)
	_shader_mat.set_shader_parameter("hint_region_id", 0)
	_shader_mat.set_shader_parameter("hatch_glow", 0.0)
	_shader_mat.set_shader_parameter("hovered_region_id", 0)

	_has_art_color = false
	_art_color_img = null
	_art_color_tex = null
	var art_path := ""
	for candidate in [canvas_dir + "/art_color.webp", canvas_dir + "/art_color.jpg", canvas_dir + "/art_color.png"]:
		if (candidate.begins_with("res://") and ResourceLoader.exists(candidate)) or FileAccess.file_exists(candidate):
			art_path = candidate
			break
	if not art_path.is_empty():
		var direct_art_tex := _load_texture_direct(art_path)
		if direct_art_tex != null:
			_art_color_tex = direct_art_tex
			_shader_mat.set_shader_parameter("art_color_tex", direct_art_tex)
			_has_art_color = true
		else:
			var art_img := _load_image_any(art_path)
			if art_img != null and not art_img.is_empty():
				_art_color_img = art_img
				var art_mip := art_img.duplicate() as Image
				art_mip.generate_mipmaps()
				var art_tex := ImageTexture.create_from_image(art_mip)
				_art_color_tex = art_tex
				_shader_mat.set_shader_parameter("art_color_tex", art_tex)
				_has_art_color = true
	_shader_mat.set_shader_parameter("has_art_color", _has_art_color)
	_set_art_reveal(0.0)
	_sync_art_color_direct_shader()
	if _zoom_pill != null:
		_zoom_pill.visible = false
	_push_bloom_uniforms()

	# Use opaque id_map_tex as Sprite2D base texture so world dimensions match and alpha stays 1.0
	_canvas_sprite.texture = id_map_tex
	_canvas_sprite.centered = false
	_canvas_sprite.position = Vector2.ZERO
	_canvas_sprite.material = _shader_mat

	_label_overlay.setup(_regions_list, _canvas_size)
	_setup_boss(id_map_tex)
	_sync_camera_bounds(true)
	_label_overlay.set_zoom(_camera.zoom.x)

	_load_saved_state()
	_pick_open_color()
	_mixing_dish.configure(_palette, GameState.unlocked_mixes_by_canvas.get(_canvas_id, []))
	_mixing_dish.visible = false
	_mix_btn.visible = GameState.mixing_enabled and _has_mix_swatches and _mode == "paint_by_number"
	_label_overlay.set_display_flags(_mode == "paint_by_number", GameState.colorblind_symbols)
	_rebuild_palette_buttons()
	_sync_selected_palette_shader()
	_sync_label_overlay()
	# A finished painting opens on the sectioned colours, then _enter_finished_view
	# (below) reveals the artwork.
	_set_art_reveal(0.0)

	_ftue_active = (bool(_meta.get("is_ftue", false)) or _canvas_id == "hero_camellia_teacup") and not GameState.ftue_completed
	_completed_this_session = false
	_ftue_taps = 0
	_ftue_drag_swept_count = 0
	_ftue_sweep_dismissed = false
	_ftue_sweep_chip.visible = false
	_pencil_tip_active = false
	_pencil_tip_shown_here = false
	_pencil_tip_wait = 0.0
	_pencil_tip_wanted = IOSBridge.is_ipad() and not _ftue_active and GameState.pencil_tips_shown < GameState.PENCIL_TIP_TIMES
	_celebration_banner.visible = false
	_finished_view = false
	_reset_hud_fade()
	if _mode == "paint_by_number" and not _regions_list.is_empty() and _count_filled_regions() >= _regions_list.size():
		_start_living_breath()
		_enter_finished_view()
	else:
		_stop_living_breath()
	if _ftue_active and not _finished_view:
		GameState.ftue_seen = true
		_highlighted_palette_idx = _active_palette_idx
		_hint_timer = 9999.0
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("hatch_glow", 1.0)
		_show_tip_chip("Tap any shaded shape to paint")
		_rebuild_palette_buttons()
	_show_active_swatch.call_deferred()
	_baseline_color = _active_palette_idx
	_baseline_view = {}
	_baseline_view_ready = false
	_resume_view = {}
	_resume_serial += 1
	_resume_pause_timer = 0.0
	_resume_phase = _ResumePhase.NONE
	_refresh_favorite_controls()
	if _is_resume_eligible():
		_resume_view = _resume_loaded_view.duplicate()
		_resume_phase = _ResumePhase.WAIT_LAYOUT
	_resume_loaded_view = {}
	_kept_view = {}



func _process(delta: float) -> void:
	_current_time += delta
	var has_active_blooms := _has_active_blooms()
	if _shader_mat != null and (has_active_blooms or _living_motes != null or _highlighted_palette_idx >= 1 or _active_palette_idx >= 1):
		_shader_mat.set_shader_parameter("current_time", _current_time)

	if _save_dirty:
		_save_debounce_timer -= delta
		if _save_debounce_timer <= 0.0:
			_flush_pending_save()

	# Commit single-finger touch after 0.055s grace window in Free Expression mode only
	# (In Paint-by-Number mode, regions only fill on deliberate tap release so swiping never cheats)
	# Not while zoomed in: there a one-finger drag pans, so only a tap (on release) paints.
	if _mode != "paint_by_number" and _pending_touch_id >= 0 and not _camera.is_multi_touch_active() and not _camera.can_pan() and (_current_time - _pending_touch_time) >= TOUCH_GRACE_SEC:
		_commit_pending_touch()

	# Hint highlight timeout
	if _highlighted_palette_idx >= 1:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_highlighted_palette_idx = -1
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("hint_region_id", 0)
				_shader_mat.set_shader_parameter("hatch_glow", 0.0)

	# Commit completed blooms to lut_color_tex
	var bloom_dur := BLOOM_DURATION_TIMELAPSE if _timelapse_active and not _replay_lead_active else BLOOM_DURATION_DEFAULT
	var lut_dirty := false
	var uniform_dirty := false
	for i in range(BLOOM_SLOTS):
		var rid := _bloom_region_ids[i]
		if rid > 0 and (_current_time - _bloom_origins[i].z) >= bloom_dur:
			var col := _bloom_colors[i]
			_lut_color_img.set_pixel(rid & 0xFF, rid >> 8, col)
			_bloom_region_ids[i] = 0
			lut_dirty = true
			uniform_dirty = true

	if lut_dirty:
		_lut_color_tex.update(_lut_color_img)
	if uniform_dirty:
		_push_bloom_uniforms()

	_tick_bulb_tip(delta)
	_tick_pencil_tip(delta)
	_tick_reminder_picture(delta)
	_tick_resume_view(delta)
	if _hud_fade != null:
		_hud_fade.tick(delta, _hud_fade_allowed(), GameState.reduced_motion)
	_idle_time += delta
	if _idle_time >= LAST_SHAPES_PULSE_SEC and not _timelapse_active and not _completed_this_session and _mode == "paint_by_number":
		_idle_time = 0.0
		var last := _last_shapes()
		if not last.is_empty() and not _camera.is_gliding():
			_label_overlay.pulse_group(last)

	# Timelapse replay step
	if _timelapse_active:
		_finish_anim_elapsed += delta
	if _timelapse_active and not _replay_lead_active:
		_timelapse_elapsed += delta
		while _timelapse_idx < _timelapse_events.size() and _timelapse_elapsed >= float(_timelapse_idx) * _timelapse_step_sec:
			var ev := _timelapse_events[_timelapse_idx]
			_timelapse_idx += 1
			var rid := int(ev.get("r", 0))
			var hex: Variant = ev.get("hex", null)
			var tex_id := int(ev.get("tex", 0))
			if hex == null:
				_cancel_bloom_for_region(rid)
				_write_lut_color(rid, null, 0)
			else:
				var uv := _get_region_centroid_uv(rid)
				_start_bloom(rid, uv, Color(str(hex)), tex_id)

		if _timelapse_idx >= _timelapse_events.size() and not _has_active_blooms():
			_finish_timelapse()


var _swallow_press_until_release: bool = false


## Tap during the finishing replay or art reveal: jump to the finished picture.
func _skip_finish_animation() -> void:
	if _timelapse_active:
		_end_replay_lead()
		_timelapse_idx = _timelapse_events.size()
		for i in range(BLOOM_SLOTS):
			_bloom_region_ids[i] = 0
		_push_bloom_uniforms()
		_finish_timelapse()
	if _reveal_tween != null and _reveal_tween.is_valid():
		_set_art_reveal(1.0)
		_play_finish_music()
		_reveal_celebration_banner()


func _is_finish_animating() -> bool:
	return _timelapse_active or (_reveal_tween != null and _reveal_tween.is_valid())


func _input(event: InputEvent) -> void:
	if _hud_fade != null and _hud_fade.is_dimmed_or_fading():
		var is_press := (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed)
		if is_press and _hud_fade.has_point(_get_event_pos(event)):
			_wake_hud_fade()
	# Always clear released/canceled swallow state even if the finger lifted over a HUD
	# control that consumed the event before _unhandled_input().
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if not te.pressed or te.canceled:
			_swallow_resume_touch_ids.erase(te.index)
			if _swallow_press_until_release:
				_swallow_press_until_release = false
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device != InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_swallow_resume_mouse = false
			if _swallow_press_until_release:
				_swallow_press_until_release = false


func _unhandled_input(event: InputEvent) -> void:
	_idle_time = 0.0
	if _wax_seal != null and _wax_seal.is_playing() and _is_primary_press(event):
		_swallow_press_until_release = true
		get_viewport().set_input_as_handled()
		# Deferred: a touch also arrives as a mouse press, which must not hit the new card.
		_wax_seal.skip.call_deferred()
		return
	# The short wait keeps a quick extra paint tap from skipping by accident.
	if _is_finish_animating() and _is_primary_press(event) and not _clear_confirm.visible \
			and not (_timelapse_active and _finish_anim_elapsed < FINISH_SKIP_GUARD_SEC):
		_swallow_press_until_release = true
		get_viewport().set_input_as_handled()
		# Deferred: a touch also arrives as a mouse press, which must not hit the banner.
		_skip_finish_animation.call_deferred()
		return
	if _timelapse_active or _clear_confirm.visible:
		return

	if _is_primary_press(event):
		var press_pos := _get_event_pos(event)
		var closed_popup := false
		if _studio_menu.visible and not _studio_menu.get_global_rect().has_point(press_pos):
			_set_studio_menu_open(false)
			closed_popup = true
		if _mixing_dish != null and _mixing_dish.visible and not _mixing_dish.get_global_rect().has_point(press_pos):
			_mixing_dish.visible = false
			closed_popup = true
		if closed_popup:
			# The tap that closes a popup must not also paint. A touch arrives twice
			# (touch + emulated mouse), so swallow this whole gesture.
			_swallow_press_until_release = true
			if _is_resume_active():
				_stop_resume()
	if _swallow_press_until_release:
		var released := (event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton and not (event as InputEventMouseButton).pressed)
		if released:
			_swallow_press_until_release = false
		return

	# A touch/click during the resume pause or glide stops it for good without painting.
	# Forward touches to the camera so a two-finger pinch started during the pause/glide works.
	if _is_resume_active():
		if event is InputEventScreenTouch:
			var rte := event as InputEventScreenTouch
			if rte.pressed and not rte.canceled:
				_stop_resume()
				_swallow_resume_touch_ids[rte.index] = true
				_camera.handle_input_event(event)
				_camera.cancel_double_tap()
				return
		elif event is InputEventMouseButton:
			var rmb := event as InputEventMouseButton
			if rmb.device != InputEvent.DEVICE_ID_EMULATION and rmb.button_index == MOUSE_BUTTON_LEFT and rmb.pressed:
				_stop_resume()
				_swallow_resume_mouse = true
				_camera.cancel_double_tap()
				return
			elif rmb.pressed and (rmb.button_index == MOUSE_BUTTON_WHEEL_UP or rmb.button_index == MOUSE_BUTTON_WHEEL_DOWN or rmb.button_index == MOUSE_BUTTON_RIGHT or rmb.button_index == MOUSE_BUTTON_MIDDLE):
				_cancel_resume(true)

	if not _swallow_resume_touch_ids.is_empty():
		if event is InputEventScreenTouch:
			var ste := event as InputEventScreenTouch
			if ste.pressed and not ste.canceled:
				_swallow_resume_touch_ids[ste.index] = true
			else:
				_swallow_resume_touch_ids.erase(ste.index)
			_camera.handle_input_event(event)
			return
		elif event is InputEventScreenDrag:
			_camera.handle_input_event(event)
			return
		elif event is InputEventMouseButton or event is InputEventMouseMotion:
			return

	if _swallow_resume_mouse:
		if event is InputEventMouseButton:
			var smb := event as InputEventMouseButton
			if smb.device != InputEvent.DEVICE_ID_EMULATION and smb.button_index == MOUSE_BUTTON_LEFT and not smb.pressed:
				_swallow_resume_mouse = false
				return
			if smb.button_index == MOUSE_BUTTON_LEFT:
				return
		elif event is InputEventMouseMotion:
			var smm := event as InputEventMouseMotion
			if smm.device == InputEvent.DEVICE_ID_EMULATION or (smm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				return

	if _camera.handle_input_event(event):
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			_cancel_pending_touch()
			_is_painting = false
			_last_swept_region_id = 0
			_update_loupe(Vector2.ZERO, false)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_painting = (_mode != "paint_by_number") or (not _camera.can_pan())
				_last_swept_region_id = 0
				_ftue_drag_swept_count = 0
				_try_paint_at_screen_pos(mb.position, false)
			else:
				_is_painting = false
				_last_swept_region_id = 0
				_ftue_drag_swept_count = 0
				_update_loupe(Vector2.ZERO, false)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _is_painting and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_try_paint_at_screen_pos(mm.position, _mode == "paint_by_number")
			_update_loupe(mm.position, _mode == "paint_by_number")
		else:
			_update_hover_at_screen_pos(mm.position)

	elif event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if _camera.is_multi_touch_active():
			_cancel_pending_touch()
			_is_painting = false
			_last_swept_region_id = 0
			_update_loupe(Vector2.ZERO, false)
			return
		if te.pressed and not te.canceled:
			_pending_touch_id = te.index
			_pending_touch_pos = te.position
			_pending_touch_time = _current_time
			_camera.finger_paints = _drag_paints_from(te.position)
		else:
			if te.index == _pending_touch_id:
				if not te.canceled and te.position.distance_to(_pending_touch_pos) <= TOUCH_DRAG_COMMIT_PX:
					_commit_pending_touch()
				else:
					_cancel_pending_touch()
			_is_painting = false
			_last_swept_region_id = 0
			_ftue_drag_swept_count = 0
			_update_loupe(Vector2.ZERO, false)

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if _camera.is_multi_touch_active():
			_cancel_pending_touch()
			_is_painting = false
			_last_swept_region_id = 0
			_update_loupe(Vector2.ZERO, false)
			return
		# Zoomed in (both modes): a finger drag is a pan, never paint. Stylus still paints.
		# A Grand Canvas at the fitted zoom does both; see _drag_paints_from.
		if _camera.can_pan() and not _camera.finger_paints and not _camera.is_stylus_event_index(de.index):
			if de.index == _pending_touch_id and de.position.distance_to(_pending_touch_pos) > TOUCH_DRAG_COMMIT_PX:
				_cancel_pending_touch()
			_update_loupe(Vector2.ZERO, false)
			return
		if _mode == "paint_by_number":
			if de.index == _pending_touch_id and de.position.distance_to(_pending_touch_pos) > TOUCH_DRAG_COMMIT_PX:
				_commit_pending_touch(true)
				_try_paint_at_screen_pos(de.position, true)
				_update_loupe(de.position, true)
			elif _is_painting:
				_try_paint_at_screen_pos(de.position, true)
				_update_loupe(de.position, true)
			return
		if de.index == _pending_touch_id and de.position.distance_to(_pending_touch_pos) > TOUCH_DRAG_COMMIT_PX:
			_commit_pending_touch()
			_try_paint_at_screen_pos(de.position, false)
		elif _is_painting:
			_try_paint_at_screen_pos(de.position, false)


## A Grand Canvas on an iPhone runs off the screen even at the fitted zoom. There a drag
## that starts on (or right beside) an open shape of the chosen color paints, like in any
## other painting, and a drag from anywhere else moves the picture.
func _drag_paints_from(screen_pos: Vector2) -> bool:
	if _mode != "paint_by_number" or not _camera.fills_height() or _camera.is_zoomed_in() or _is_palette_locked(_active_palette_idx):
		return false
	return int(_find_nearest_matching_region(screen_pos).get("rid", 0)) > 0


func _commit_pending_touch(is_drag_sweep: bool = false) -> void:
	if _pending_touch_id < 0:
		return
	var pos := _pending_touch_pos
	_pending_touch_id = -1
	_is_painting = true
	_last_swept_region_id = 0
	_ftue_drag_swept_count = 0
	_try_paint_at_screen_pos(pos, is_drag_sweep)


func _cancel_pending_touch() -> void:
	_pending_touch_id = -1


# Ends any in-flight stroke. Used when a reveal/timelapse starts mid-drag, because
# _unhandled_input ignores the release while _timelapse_active (left the loupe frozen on screen).
func _end_stroke() -> void:
	_cancel_pending_touch()
	_is_painting = false
	_last_swept_region_id = 0
	_ftue_drag_swept_count = 0
	_update_loupe(Vector2.ZERO, false)


func _is_primary_press(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.device != InputEvent.DEVICE_ID_EMULATION and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	return false


func _get_event_pos(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).position
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).position
	return Vector2.ZERO


func _screen_to_canvas_uv(screen_pos: Vector2) -> Vector2:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var world_pos := inv * screen_pos
	return Vector2(world_pos.x / _canvas_size.x, world_pos.y / _canvas_size.y)


func _hit_test_region_id(uv: Vector2) -> int:
	if _id_map_img == null:
		return 0
	if uv.x < 0.0 or uv.x >= 1.0 or uv.y < 0.0 or uv.y >= 1.0:
		return 0
	var img_w := _id_map_img.get_width()
	var img_h := _id_map_img.get_height()
	if img_w <= 0 or img_h <= 0:
		return 0
	var px := clampi(int(uv.x * float(img_w)), 0, img_w - 1)
	var py := clampi(int(uv.y * float(img_h)), 0, img_h - 1)
	var c := _id_map_img.get_pixel(px, py)
	return int(round(c.r * 255.0)) + (int(round(c.g * 255.0)) << 8)


func _update_hover_at_screen_pos(screen_pos: Vector2) -> void:
	var uv := _screen_to_canvas_uv(screen_pos)
	var rid := _hit_test_region_id(uv)
	if rid != _hovered_region_id:
		_hovered_region_id = rid
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("hovered_region_id", _hovered_region_id)


func _find_nearest_matching_region(screen_pos: Vector2, radius_px: float = PAINT_REACH_PX) -> Dictionary:
	var inv_xform := get_viewport().get_canvas_transform().affine_inverse()
	var inv_canvas_w := 1.0 / maxf(_canvas_size.x, 1.0)
	var inv_canvas_h := 1.0 / maxf(_canvas_size.y, 1.0)
	var world_pos := inv_xform * screen_pos
	var uv := Vector2(world_pos.x * inv_canvas_w, world_pos.y * inv_canvas_h)
	var rid := _hit_test_region_id(uv)
	if rid > 0 and _regions_by_id.has(rid):
		var reg: Dictionary = _regions_by_id[rid]
		if int(reg.get("target_palette_idx", -1)) == _active_palette_idx and not _is_region_filled(rid):
			return {"rid": rid, "uv": uv}
	for r_step: float in [radius_px * 0.5, radius_px]:
		for k in range(8):
			var ang := float(k) * (TAU / 8.0)
			var sample_pos: Vector2 = screen_pos + Vector2(cos(ang), sin(ang)) * r_step
			var s_wp := inv_xform * sample_pos
			var s_uv := Vector2(s_wp.x * inv_canvas_w, s_wp.y * inv_canvas_h)
			var s_rid := _hit_test_region_id(s_uv)
			if s_rid <= 0:
				continue
			var s_reg: Dictionary = _regions_by_id.get(s_rid, {})
			if s_reg.is_empty():
				continue
			if int(s_reg.get("target_palette_idx", -1)) == _active_palette_idx and not _is_region_filled(s_rid):
				return {"rid": s_rid, "uv": s_uv}
	return {"rid": 0, "uv": uv}


func _try_paint_at_screen_pos(screen_pos: Vector2, is_drag_sweep: bool = false) -> void:
	if _mode == "paint_by_number":
		if _is_palette_locked(_active_palette_idx):
			if not is_drag_sweep:
				AudioManager.play_error_tap()
				IOSBridge.trigger_haptic("selection")
			return
		var match_hit := _find_nearest_matching_region(screen_pos)
		var match_rid := int(match_hit.get("rid", 0))
		if match_rid > 0:
			if match_rid == _last_swept_region_id:
				return
			_last_swept_region_id = match_rid
			var match_uv: Vector2 = match_hit.get("uv", _screen_to_canvas_uv(screen_pos))
			var hex := _get_palette_hex(_active_palette_idx)
			_apply_paint_action(match_rid, match_uv, hex, 0)
			_check_swatch_completion(_active_palette_idx)
			return
		if is_drag_sweep:
			return
		var direct_uv := _screen_to_canvas_uv(screen_pos)
		var direct_rid := _hit_test_region_id(direct_uv)
		if direct_rid <= 0 or direct_rid == _last_swept_region_id:
			return
		_last_swept_region_id = direct_rid
		var direct_reg: Dictionary = _regions_by_id.get(direct_rid, {})
		if direct_reg.is_empty():
			return
		var target_idx := int(direct_reg.get("target_palette_idx", 1))
		if target_idx != _active_palette_idx and not _is_region_filled(direct_rid):
			_queue_wrong_tap_feedback(screen_pos, direct_rid, target_idx)
		return

	var uv := _screen_to_canvas_uv(screen_pos)
	var rid := _hit_test_region_id(uv)
	if rid <= 0 or rid == _last_swept_region_id:
		return
	_last_swept_region_id = rid

	var region: Dictionary = _regions_by_id.get(rid, {})
	if region.is_empty():
		return

	if _erase_tool:
		var existing: Dictionary = _region_state.get(rid, {})
		if existing.get("hex", null) == null:
			return
		_apply_paint_action(rid, uv, null, 0)
	else:
		var hex := _get_palette_hex(_active_palette_idx)
		var existing: Dictionary = _region_state.get(rid, {})
		if existing.get("hex", null) == hex:
			return
		_apply_paint_action(rid, uv, hex, 0)


# A wrong-colour touch may be the first half of a double tap (zoom). Hold the error
# feedback until the double-tap window closes and drop it if the zoom happened.
var _wrong_tap_serial: int = 0


func _queue_wrong_tap_feedback(screen_pos: Vector2, rid: int, target_idx: int) -> void:
	_wrong_tap_serial += 1
	var serial := _wrong_tap_serial
	var wait_ms: int = _camera.double_tap_window_left_ms() if _camera != null and _camera.has_method("double_tap_window_left_ms") else 0
	if wait_ms > 0:
		var taps_before: int = int(_camera.get("double_tap_count"))
		await get_tree().create_timer(float(wait_ms) / 1000.0).timeout
		if not is_inside_tree() or serial != _wrong_tap_serial or int(_camera.get("double_tap_count")) != taps_before:
			return
		if _timelapse_active or _completed_this_session:
			return
	_play_wrong_tap_feedback(screen_pos, rid, target_idx)


func _play_wrong_tap_feedback(screen_pos: Vector2, rid: int, target_idx: int) -> void:
	AudioManager.play_error_tap()
	IOSBridge.trigger_haptic("selection")
	_spawn_chalk_ring(screen_pos, Color("#C46B50"))
	_label_overlay.pulse_region(rid)
	_nudge_palette_swatch(target_idx)


func _apply_paint_action(rid: int, tap_uv: Vector2, new_hex: Variant, new_tex: int) -> void:
	if _clear_wash_tween != null and _clear_wash_tween.is_valid():
		return
	# Painting again after a clear: that Undo would throw the new fills away.
	_calm_toast.dismiss_action()
	if _camera != null and _camera.has_method("cancel_double_tap"):
		_camera.cancel_double_tap()
	var prev: Dictionary = _region_state.get(rid, {"hex": null, "tex": 0})
	var prev_hex: Variant = prev.get("hex", null)
	var prev_tex: int = int(prev.get("tex", 0))

	_undo_stack.append({
		"region_id": rid,
		"prev_hex": prev_hex,
		"prev_tex": prev_tex,
		"new_hex": new_hex,
		"new_tex": new_tex,
	})
	if _undo_stack.size() > MAX_UNDO_ACTIONS:
		_undo_stack.pop_front()
	_redo_stack.clear()

	var ts := _now_utc_ms()
	if new_hex == null:
		_cancel_bloom_for_region(rid)
		_region_state[rid] = {"hex": null, "tex": 0, "ts": ts}
		_write_lut_color(rid, null, 0)
		AudioManager.play_fill_note()
	else:
		var fill_col := Color(str(new_hex))
		_region_state[rid] = {"hex": str(new_hex), "tex": new_tex, "ts": ts}
		_start_bloom(rid, tap_uv, fill_col, new_tex)
		var world_pos := Vector2(tap_uv.x * _canvas_size.x, tap_uv.y * _canvas_size.y)
		_streak = _streak + 1 if _current_time - _last_fill_time <= STREAK_GAP_SEC else 1
		_last_fill_time = _current_time
		_spawn_pigment_sparkles(world_pos, fill_col, _streak >= 4)
		if rid == _outlined_rid:
			_set_outlined_shape(0)
		AudioManager.play_fill_note()
		# The finishing fill of a colour (or the picture) gets the "success" haptic instead.
		# Both go out in the same frame and the native 40 ms throttle would drop the second.
		if not _fill_finishes_swatch(rid):
			IOSBridge.trigger_haptic("light")

	_history.append({
		"r": rid,
		"hex": new_hex,
		"tex": new_tex,
		"t": ts,
	})
	if _history.size() > MAX_HISTORY_ENTRIES:
		_history = _history.slice(_history.size() - MAX_HISTORY_ENTRIES)

	_sync_label_overlay()
	_update_palette_buttons_in_place()
	_refresh_hud_labels()
	_update_edge_cue()
	# The completion % rides along with the debounced canvas save: set_canvas_completion
	# writes the whole settings file, which ran several times per sweep.
	_kept_view = {}
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_completion_dirty = true
	_save_state()

	_unpainted_sec = 0.0
	_reminder_picture_in = REMINDER_PICTURE_SEC
	_hide_bulb_tip()
	var filled_count := _count_filled_regions()
	if prev_hex == null and new_hex != null:
		_check_milestone(filled_count)
	if new_hex != null and _hud_fade != null:
		_hud_fade.record_fill(_hud_fade_allowed(), GameState.reduced_motion)

	if _ftue_active and new_hex != null:
		_ftue_taps += 1
		_ftue_drag_swept_count += 1
		if _ftue_taps == 1:
			_highlighted_palette_idx = -1
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("hatch_glow", 0.0)
			if not _ftue_sweep_dismissed:
				_show_tip_chip("Tip: Drag across matching shapes to sweep")
		if _ftue_taps >= 3:
			_ftue_sweep_dismissed = true
			_ftue_sweep_chip.visible = false
			_ftue_active = false
			GameState.ftue_completed = true
			if _camera != null and not _camera.is_zoomed_in():
				_show_ftue_zoom_tip()

	if _mode == "paint_by_number" and not _regions_list.is_empty() and filled_count >= _regions_list.size() and not _completed_this_session and not party_mode and not GameState.active_daily_mode:
		_handle_canvas_completed()


## A quarter, half and three quarters done: the painted shapes warm up for a moment, the
## counter gives a little, and one soft chord sounds.
func _check_milestone(filled: int) -> void:
	var total := _regions_list.size()
	if _mode != "paint_by_number" or party_mode or total < 12 or filled >= total:
		return
	var quarter := int(floor(4.0 * float(filled) / float(total)))
	if quarter < 1 or quarter == int(floor(4.0 * float(filled - 1) / float(total))):
		return
	if not _is_swatch_complete(_active_palette_idx):
		AudioManager.play_milestone(quarter)
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	UITheme.pulse_scale(_status_label, 1.16, 0.34)
	if _swatch_flash_tween != null and _swatch_flash_tween.is_valid():
		_swatch_flash_tween.kill()
	_shader_mat.set_shader_parameter("swatch_flash_palette_idx", 9999)
	_swatch_flash_tween = create_tween()
	_swatch_flash_tween.tween_method(func(v: float) -> void:
		_shader_mat.set_shader_parameter("swatch_flash_intensity", sin(v * PI))
	, 0.0, 1.0, 0.6)
	_swatch_flash_tween.tween_callback(func() -> void:
		_shader_mat.set_shader_parameter("swatch_flash_palette_idx", -1)
		_shader_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
	)


func _now_utc_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func _is_region_filled(rid: int) -> bool:
	if not _region_state.has(rid):
		return false
	var st: Variant = _region_state[rid]
	return typeof(st) == TYPE_DICTIONARY and st.get("hex", null) != null


## The shapes left to paint, once only a few are.
func _last_shapes() -> Array[int]:
	var out: Array[int] = []
	if _mode != "paint_by_number":
		return out
	for r in _regions_list:
		if not _is_region_filled(int(r["id"])):
			out.append(int(r["id"]))
			if out.size() > LAST_SHAPES:
				out.clear()
				break
	return out


func _count_filled_regions() -> int:
	var count := 0
	for rid in _region_state.keys():
		if _is_region_filled(int(rid)):
			count += 1
	return count


func _handle_canvas_completed() -> void:
	if _completed_this_session:
		return
	_completed_this_session = true
	_reset_hud_fade()
	_end_stroke()
	_update_zoom_pill_state()
	GameState.set_canvas_completion(_canvas_id, 1.0)
	GameState.newly_completed_canvas_id = _canvas_id
	if not GameState.active_daily_calendar_date.is_empty():
		GameState.mark_daily_date_completed(GameState.active_daily_calendar_date, _canvas_id)
		GameState.active_daily_calendar_date = ""
	if _ftue_active:
		_ftue_active = false
		_ftue_sweep_chip.visible = false
		GameState.ftue_completed = true
	_hide_ftue_zoom_tip()
	_hide_pencil_tip()

	if not bool(GameState.completed_reward_claimed.get(_canvas_id, false)):
		GameState.completed_reward_claimed[_canvas_id] = true
		GameState.palette_stamps += 1
		GameState.save_settings()

	var earned_coins := GameState.award_completion_coins(_canvas_id, _regions_list.size(), _is_boss())

	_flush_pending_save()
	# Music starts with the artwork and petals fly as it completes, not over line art.
	_pending_finish_music = true
	_pending_confetti = true
	AudioManager.hold_music(14.0)
	IOSBridge.trigger_haptic("canvas_complete")
	_start_living_breath()
	_hide_edge_cue()
	if _side_palette_active:
		_sync_side_rail_spacer_visibility() # the picture gets the palette's room at once
		_refit_next_frame()
	else:
		_refit_glide()
	var defer_banner := (not _region_state.is_empty()) and DisplayServer.get_name() != "headless" and not GameState.reduced_motion
	_pending_celebration_reveal = defer_banner
	_pending_completion_thumbnail = defer_banner
	if defer_banner:
		_play_bottom_up_reveal(FINISH_HOLD_SEC)
	else:
		# Land the last fill now: the artwork only shows on committed regions, and the
		# selected colour must not hatch over the finished picture.
		_commit_all_fills()
		_sync_selected_palette_shader()
		_set_art_reveal(1.0)
		_save_finished_thumbnail_and_update_widget()
		_play_finish_music()
	_set_celebration_hud_dimmed(true)

	var canvas_title := str(_meta.get("title", _canvas_id))
	_completion_title_label.visible = true
	_completion_subtitle_label.visible = true
	_completion_title_label.text = "Beautifully Finished!"
	_completion_subtitle_label.text = canvas_title
	_refresh_pack_progress_label()
	_coin_chip.setup(earned_coins, GameState.get_tokens())
	_wax_seal_stamped = false
	_wax_seal.remove()
	_stamp_seal_btn.visible = true
	_stamp_seal_btn.modulate.a = 1.0
	_reset_save_button()
	_share_video_btn.text = "Video"
	_share_video_btn.disabled = false
	_reset_soften_lines()
	_next_canvas_btn.visible = false
	_return_atlas_btn.visible = false
	_finish_icons_row.visible = false
	if defer_banner:
		_celebration_banner.visible = false
		_celebration_banner.modulate.a = 0.0
	else:
		_celebration_banner.modulate.a = 1.0
		_celebration_banner.visible = true
	call_deferred("_fit_celebration_banner_size")


func _get_pack_progress() -> Vector2i:
	var pack_id := str(_meta.get("pack_id", "starter_conservatory"))
	if pack_id.is_empty() or pack_id == "custom_photos" or party_mode or GameState.active_daily_mode:
		return Vector2i.ZERO
	var canvases: Array[Dictionary] = AssetCache.list_atlas_canvases(pack_id)
	if canvases.is_empty():
		return Vector2i.ZERO
	var done := 0
	for item in canvases:
		if GameState.get_canvas_completion(str(item.get("id", ""))) >= 0.999:
			done += 1
	return Vector2i(done, canvases.size())


func _refresh_pack_progress_label() -> void:
	if _pack_progress_label == null:
		return
	var progress := _get_pack_progress()
	if progress.y <= 0:
		_pack_progress_label.text = ""
		_pack_progress_label.visible = false
		return
	_pack_progress_label.text = "%d of %d in this pack" % [progress.x, progress.y]
	_pack_progress_label.visible = true


func _is_current_pack_finished() -> bool:
	var progress := _get_pack_progress()
	return progress.y > 0 and progress.x >= progress.y


func _set_packs_return_state() -> void:
	var pack_id := str(_meta.get("pack_id", ""))
	if pack_id.is_empty() or pack_id == "custom_photos":
		return
	GameState.home_return_state = {
		"view_mode": "worlds",
		"pack_id": pack_id,
		"browse_mode": "packages",
		"category": "All",
		"framed_only": false,
		"favorites_only": false,
		"my_studio_filter": "",
		"scroll": 0,
		"scroll_pack_id": pack_id,
		"pack_return": {},
	}


func _on_return_atlas_pressed() -> void:
	if _leaving:
		return
	if _is_current_pack_finished():
		_set_packs_return_state()
	await _on_back_pressed()


func _find_next_canvas_entry() -> Dictionary:
	var pack_id := str(_meta.get("pack_id", "starter_conservatory"))
	var canvases: Array[Dictionary] = []
	if pack_id == "custom_photos":
		canvases = AssetCache.list_custom_canvases()
	else:
		canvases = AssetCache.list_atlas_canvases(pack_id)
	if canvases.size() <= 1:
		return {}
	var pack_always_unlocked := (pack_id == "hero_studio") or (pack_id == "custom_photos") or GameState.has_store_pack(pack_id)
	for i in range(canvases.size()):
		if str(canvases[i].get("id", "")) == _canvas_id:
			for step in range(1, canvases.size()):
				var cand_idx := (i + step) % canvases.size()
				var next_item: Dictionary = canvases[cand_idx]
				var next_id := str(next_item.get("id", ""))
				if next_id != _canvas_id and GameState.get_canvas_completion(next_id) < 0.999 and (pack_always_unlocked or not GameState.is_canvas_locked(next_id, cand_idx)):
					return next_item
			return {}
	return {}


func _on_next_canvas_pressed() -> void:
	var next_entry := _find_next_canvas_entry()
	var next_dir := str(next_entry.get("dir", ""))
	if next_dir.is_empty():
		_on_return_atlas_pressed()
		return
	if _leaving:
		return
	_leaving = true
	_reset_hud_fade()
	_save_state_on_leave()
	var had_pending_thumb := _pending_completion_thumbnail
	_pending_completion_thumbnail = false
	if _mode == "paint_by_number":
		if had_pending_thumb or _completed_this_session or _finished_view:
			_commit_all_fills()
		await _save_colored_thumbnail()
		if had_pending_thumb:
			HomeWidget.queue_update()
	if not is_inside_tree():
		return
	GameState.active_daily_mode = false
	var next_pack_id := str(next_entry.get("pack_id", _meta.get("pack_id", "")))
	var next_canvas_id := str(next_entry.get("id", ""))
	if next_pack_id != "custom_photos" and not FileAccess.file_exists(next_dir + "/meta.json"):
		GameState.pending_open_canvas = {
			"pack_id": next_pack_id,
			"canvas_id": next_canvas_id,
		}
		TransitionManager.transition_to_scene("res://scenes/main.tscn")
		_leaving = false
		return
	GameState.selected_canvas_dir = next_dir
	TransitionManager.transition_to_scene("res://scenes/canvas/canvas_view.tscn", str(next_entry.get("title", "")))
	_leaving = false


func _start_bloom(rid: int, tap_uv: Vector2, col: Color, tex_id: int) -> void:
	_cancel_bloom_for_region(rid)
	var slot := -1
	var oldest_slot := 0
	var oldest_time := INF

	for i in range(BLOOM_SLOTS):
		if _bloom_region_ids[i] == 0:
			slot = i
			break
		if _bloom_origins[i].z < oldest_time:
			oldest_time = _bloom_origins[i].z
			oldest_slot = i

	if slot == -1:
		# Evict oldest slot and commit it to LUT first
		var evict_rid := _bloom_region_ids[oldest_slot]
		if evict_rid > 0:
			_lut_color_img.set_pixel(evict_rid & 0xFF, evict_rid >> 8, _bloom_colors[oldest_slot])
			_lut_color_tex.update(_lut_color_img)
		slot = oldest_slot

	_bloom_region_ids[slot] = rid
	_bloom_origins[slot] = Vector3(tap_uv.x, tap_uv.y, _current_time)
	_bloom_reach[slot] = _bloom_travel(rid, tap_uv)
	_bloom_colors[slot] = Color(col.r, col.g, col.b, float(clampi(tex_id, 0, 3) + 1) / 255.0)
	_push_bloom_uniforms()


## How far the colour spreads from the tap to the farthest corner of the shape's box.
func _bloom_travel(rid: int, tap_uv: Vector2) -> float:
	var bb: Variant = (_regions_by_id.get(rid, {}) as Dictionary).get("bbox_uv", null)
	if typeof(bb) != TYPE_ARRAY or (bb as Array).size() < 4:
		return 0.25
	var dx := maxf(absf(float(bb[0]) - tap_uv.x), absf(float(bb[2]) - tap_uv.x))
	var dy := maxf(absf(float(bb[1]) - tap_uv.y), absf(float(bb[3]) - tap_uv.y))
	return Vector2(dx * _canvas_size.x / maxf(1.0, _canvas_size.y), dy).length()


func _cancel_bloom_for_region(rid: int) -> void:
	var changed := false
	for i in range(BLOOM_SLOTS):
		if _bloom_region_ids[i] == rid:
			_bloom_region_ids[i] = 0
			changed = true
	if changed:
		_push_bloom_uniforms()


func _has_active_blooms() -> bool:
	for rid in _bloom_region_ids:
		if rid > 0:
			return true
	return false


func _push_bloom_uniforms() -> void:
	if _shader_mat == null:
		return
	# Compact active bloom slots into [0, active_count) so shader loop breaks early.
	var write_i := 0
	for i in range(BLOOM_SLOTS):
		var rid := _bloom_region_ids[i]
		if rid > 0:
			if i != write_i:
				_bloom_region_ids[write_i] = rid
				_bloom_origins[write_i] = _bloom_origins[i]
				_bloom_colors[write_i] = _bloom_colors[i]
				_bloom_reach[write_i] = _bloom_reach[i]
				_bloom_region_ids[i] = 0
			write_i += 1
	_shader_mat.set_shader_parameter("active_bloom_count", write_i)
	_shader_mat.set_shader_parameter("bloom_origins", _bloom_origins)
	_shader_mat.set_shader_parameter("bloom_region_ids", _bloom_region_ids)
	_shader_mat.set_shader_parameter("bloom_colors", _bloom_colors)
	_shader_mat.set_shader_parameter("bloom_reach", _bloom_reach)


func _write_lut_color(rid: int, hex: Variant, tex_id: int) -> void:
	if rid < 0 or rid >= 65536 or _lut_color_img == null or _lut_color_tex == null:
		return
	if hex == null:
		_lut_color_img.set_pixel(rid & 0xFF, rid >> 8, Color(0, 0, 0, 0))
	else:
		var c := Color(str(hex))
		_lut_color_img.set_pixel(rid & 0xFF, rid >> 8, Color(c.r, c.g, c.b, float(clampi(tex_id, 0, 3) + 1) / 255.0))
	_lut_color_tex.update(_lut_color_img)


func _on_undo_pressed() -> void:
	_wake_hud_fade()
	if _clear_wash_tween != null and _clear_wash_tween.is_valid():
		return
	if party_mode and party_modifiers.has("no_undo"):
		return
	if _undo_stack.is_empty() or _timelapse_active:
		return
	AudioManager.play_undo()
	var act: Dictionary = _undo_stack.pop_back()
	_redo_stack.append(act)
	var rid := int(act["region_id"])
	var prev_hex: Variant = act["prev_hex"]
	var prev_tex := int(act["prev_tex"])
	var ts := _now_utc_ms()

	_cancel_bloom_for_region(rid)
	if prev_hex == null:
		_region_state[rid] = {"hex": null, "tex": 0, "ts": ts}
		_write_lut_color(rid, null, 0)
		_fade_out_shape(rid, act.get("new_hex", null))
		_show_undone_shape(rid)
	else:
		_region_state[rid] = {"hex": str(prev_hex), "tex": prev_tex, "ts": ts}
		_write_lut_color(rid, prev_hex, prev_tex)

	_history.append({
		"r": rid,
		"hex": prev_hex,
		"tex": prev_tex,
		"t": ts,
	})
	if _history.size() > MAX_HISTORY_ENTRIES:
		_history = _history.slice(_history.size() - MAX_HISTORY_ENTRIES)

	_sync_label_overlay()
	_update_palette_buttons_in_place()
	_refresh_hud_labels()
	_update_edge_cue()
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_save_state()

	if _mode == "paint_by_number" and not _regions_list.is_empty():
		var filled_count := _count_filled_regions()
		if not party_mode and not GameState.active_daily_mode:
			var pct := float(filled_count) / float(_regions_list.size())
			GameState.set_canvas_completion(_canvas_id, pct)
		if filled_count < _regions_list.size():
			_stop_living_breath()
			_reset_soften_lines()
			_set_art_reveal(0.0)
			if _completed_this_session or _celebration_banner.visible:
				_completed_this_session = false
				_wax_seal_stamped = false
				_wax_seal.remove()
				_celebration_banner.visible = false
				_leave_finished_view()
				_set_celebration_hud_dimmed(false)
				_sync_selected_palette_shader()
				_refit_next_frame()


## The undone colour lifts off instead of vanishing in one frame.
func _fade_out_shape(rid: int, hex: Variant) -> void:
	if _undo_fade_tween != null and _undo_fade_tween.is_valid():
		_undo_fade_tween.kill()
	_shader_mat.set_shader_parameter("fading_region_id", 0)
	if hex == null or DisplayServer.get_name() == "headless":
		return
	var c := Color(str(hex))
	_shader_mat.set_shader_parameter("fading_rgb", Vector3(c.r, c.g, c.b))
	_shader_mat.set_shader_parameter("fading_amount", 1.0)
	_shader_mat.set_shader_parameter("fading_region_id", rid)
	_undo_fade_tween = create_tween()
	_undo_fade_tween.tween_method(func(v: float) -> void:
		_shader_mat.set_shader_parameter("fading_amount", v)
	, 1.0, 0.0, 0.12 if GameState.reduced_motion else UNDO_FADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_undo_fade_tween.tween_callback(func() -> void: _shader_mat.set_shader_parameter("fading_region_id", 0))


## Picks the undone colour again, and goes to the shape when it is off screen.
func _show_undone_shape(rid: int) -> void:
	var reg: Dictionary = _regions_by_id.get(rid, {})
	if reg.is_empty() or _mode != "paint_by_number":
		return
	var idx := int(reg.get("target_palette_idx", _active_palette_idx))
	if idx != _active_palette_idx and not _is_palette_locked(idx):
		_active_palette_idx = idx
		_sync_selected_palette_shader()
		_scroll_swatch_idx_into_view(idx)
	var wp := _get_region_centroid_uv(rid) * _canvas_size
	if not _get_canvas_visible_rect().has_point(get_viewport().get_canvas_transform() * wp):
		_camera.focus_on_world_point(wp, _camera.zoom.x)


func _on_redo_pressed() -> void:
	_wake_hud_fade()
	if party_mode and party_modifiers.has("no_undo"):
		return
	if _redo_stack.is_empty() or _timelapse_active:
		return
	AudioManager.play_redo()
	var act: Dictionary = _redo_stack.pop_back()
	_undo_stack.append(act)
	var rid := int(act["region_id"])
	var new_hex: Variant = act["new_hex"]
	var new_tex := int(act["new_tex"])
	var ts := _now_utc_ms()

	_cancel_bloom_for_region(rid)
	if new_hex == null:
		_region_state[rid] = {"hex": null, "tex": 0, "ts": ts}
		_write_lut_color(rid, null, 0)
	else:
		_region_state[rid] = {"hex": str(new_hex), "tex": new_tex, "ts": ts}
		_start_bloom(rid, _get_region_centroid_uv(rid), Color(str(new_hex)), new_tex)

	_history.append({
		"r": rid,
		"hex": new_hex,
		"tex": new_tex,
		"t": ts,
	})
	if _history.size() > MAX_HISTORY_ENTRIES:
		_history = _history.slice(_history.size() - MAX_HISTORY_ENTRIES)

	_sync_label_overlay()
	_update_palette_buttons_in_place()
	_refresh_hud_labels()
	_update_edge_cue()
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_save_state()

	var filled_count := _count_filled_regions()
	if _mode == "paint_by_number" and not _regions_list.is_empty() and not party_mode and not GameState.active_daily_mode:
		var pct := float(filled_count) / float(_regions_list.size())
		GameState.set_canvas_completion(_canvas_id, pct)
		if filled_count >= _regions_list.size() and not _completed_this_session:
			_handle_canvas_completed()


func _on_clear_pressed() -> void:
	if _timelapse_active or (party_mode and party_modifiers.has("no_undo")) or (_clear_wash_tween != null and _clear_wash_tween.is_valid()):
		return
	if DisplayServer.get_name() == "headless":
		_clear_now()
		return
	var before := {
		"mode": _mode,
		"state": _region_state.duplicate(true),
		"history": _history.duplicate(true),
		"undo": _undo_stack.duplicate(true),
		"redo": _redo_stack.duplicate(true),
	}
	AudioManager.play_clear()
	_commit_all_fills()
	_clear_wash_tween = create_tween()
	_clear_wash_tween.tween_method(func(v: float) -> void:
		_shader_mat.set_shader_parameter("fill_fade", v)
	, 0.0, 1.0, 0.12 if GameState.reduced_motion else CLEAR_WASH_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_clear_wash_tween.tween_callback(func() -> void:
		_clear_now()
		_shader_mat.set_shader_parameter("fill_fade", 0.0)
		_show_calm_toast("Canvas cleared", "Undo", _restore_cleared.bind(before))
	)


## "Undo" on the toast after clearing.
func _restore_cleared(before: Dictionary) -> void:
	if str(before["mode"]) != _mode or _timelapse_active:
		return
	_reset_hud_fade()
	_region_state.assign(before["state"])
	_history.assign(before["history"])
	_undo_stack.assign(before["undo"])
	_redo_stack.assign(before["redo"])
	_restore_lut_from_region_state()
	_sync_label_overlay()
	_update_palette_buttons_in_place()
	_refresh_hud_labels()
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_completion_dirty = true
	_save_state(true)
	if _mode == "paint_by_number":
		_thumb_state_hash = 0
		_widget_state_hash = 0
		_widget_image_canvas_id = ""
		_save_restored_thumbnail_and_update_widget()
	if not GameState.reduced_motion:
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: _shader_mat.set_shader_parameter("fill_fade", v), 1.0, 0.0, 0.3)
	if _mode == "paint_by_number" and _count_filled_regions() >= _regions_list.size():
		_start_living_breath()
		_enter_finished_view()
	else:
		_update_edge_cue()


func _clear_now() -> void:
	var ts := _now_utc_ms()
	for i in range(BLOOM_SLOTS):
		_bloom_region_ids[i] = 0
	_push_bloom_uniforms()

	for rid in _region_state.keys():
		if _is_region_filled(int(rid)):
			_region_state[int(rid)] = {"hex": null, "tex": 0, "ts": ts}
	_undo_stack.clear()
	_redo_stack.clear()
	_history.clear()
	_lut_color_img.fill(Color(0, 0, 0, 0))
	_lut_color_tex.update(_lut_color_img)

	if _mode == "paint_by_number" and not party_mode and not GameState.active_daily_mode:
		GameState.set_canvas_completion(_canvas_id, 0.0)
	_completed_this_session = false
	_reset_hud_fade()
	_wax_seal_stamped = false
	_wax_seal.remove()
	_stop_living_breath()
	_reset_soften_lines()
	_set_art_reveal(0.0)
	_celebration_banner.visible = false
	_leave_finished_view()
	_set_celebration_hud_dimmed(false)
	_refit_next_frame()
	_sync_selected_palette_shader()
	if _mode == "paint_by_number":
		var thumb_path := "user://thumbs/%s.png" % _canvas_id.validate_filename()
		if FileAccess.file_exists(thumb_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(thumb_path))
	_sync_label_overlay()
	_update_palette_buttons_in_place()
	_refresh_hud_labels()
	_update_edge_cue()
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_save_state()
	if _mode == "paint_by_number":
		_thumb_state_hash = 0
		_widget_state_hash = 0
		_widget_image_canvas_id = ""
		HomeWidget.update()


func _on_test_fill_pressed() -> void:
	_set_studio_menu_open(false)
	if _mode != "paint_by_number" or party_mode or _timelapse_active or _completed_this_session or _finished_view:
		return
	var todo := TestFill.plan(_regions_list, _is_region_filled, _is_palette_locked)
	var ts := _now_utc_ms()
	for r: Dictionary in todo["fill"]:
		var rid := int(r["id"])
		var hex := _get_palette_hex(int(r["target_palette_idx"]))
		_region_state[rid] = {"hex": hex, "tex": 0, "ts": ts}
		_history.append({"r": rid, "hex": hex, "tex": 0, "t": ts})
	_undo_stack.clear()
	_redo_stack.clear()
	if int(todo["color"]) > 0:
		_active_palette_idx = int(todo["color"])
	_restore_lut_from_region_state()
	if not GameState.active_daily_mode:
		GameState.set_canvas_completion(_canvas_id, float(_count_filled_regions()) / maxf(1.0, _regions_list.size()))
	_sync_selected_palette_shader()
	_sync_label_overlay()
	_rebuild_palette_buttons()
	_refresh_hud_labels()
	_update_edge_cue()
	_paint_dirty_since_load = true
	_loaded_has_save = true
	_save_state(true)


func _on_mode_pressed() -> void:
	if _timelapse_active:
		return
	_reset_hud_fade()
	_update_loupe(Vector2.ZERO, false)
	for i in range(BLOOM_SLOTS):
		_bloom_region_ids[i] = 0
	_push_bloom_uniforms()
	_save_state_on_leave()
	_cancel_resume(true)
	_mode = "free_expression" if _mode == "paint_by_number" else "paint_by_number"
	if _mode == "paint_by_number":
		_erase_tool = false
	var eff_palette := _get_effective_palette()
	if not eff_palette.is_empty():
		var valid_idx := false
		for p in eff_palette:
			if int(p.get("idx", 0)) == _active_palette_idx:
				valid_idx = true
				break
		if not valid_idx:
			_active_palette_idx = int(eff_palette[0].get("idx", 1))
	_undo_stack.clear()
	_redo_stack.clear()
	if _finished_view:
		_leave_finished_view()
		_completed_this_session = false
		_celebration_banner.visible = false
		_set_art_reveal(0.0)
		_set_celebration_hud_dimmed(false)
		_refit_next_frame()
	_load_saved_state_for_mode(_mode)
	if _mode == "paint_by_number" and not _regions_list.is_empty() and _count_filled_regions() >= _regions_list.size():
		_start_living_breath()
		_enter_finished_view()
	else:
		_stop_living_breath()
	_pick_open_color()
	_show_active_swatch.call_deferred()
	_baseline_color = _active_palette_idx
	_baseline_view = _camera.get_view_state() if _camera != null else {}
	_baseline_view_ready = _camera != null
	_resume_view = {}
	_resume_loaded_view = {}
	_resume_serial += 1
	_resume_pause_timer = 0.0
	_resume_phase = _ResumePhase.NONE
	_refresh_favorite_controls()
	_mix_btn.visible = GameState.mixing_enabled and _has_mix_swatches and _mode == "paint_by_number"
	if _mixing_dish != null and not _mix_btn.visible:
		_mixing_dish.visible = false
	_label_overlay.set_display_flags(_mode == "paint_by_number", GameState.colorblind_symbols)
	_sync_label_overlay()
	_rebuild_palette_buttons()
	_sync_selected_palette_shader()
	_sync_art_color_direct_shader()
	_refresh_hud_labels()
	_update_edge_cue()


func _sync_art_color_direct_shader() -> void:
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("use_art_color_direct", _has_art_color and _mode == "paint_by_number")


func _setup_zoom_pill() -> void:
	if _hud_layer == null:
		return
	_zoom_pill = PanelContainer.new()
	_zoom_pill.name = "ZoomPill"
	_zoom_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_layer.add_child(_zoom_pill)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	_zoom_pill.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	margin.add_child(hbox)

	_zoom_out_btn = Button.new()
	_zoom_out_btn.name = "ZoomOutButton"
	_zoom_out_btn.text = "−"
	_zoom_out_btn.custom_minimum_size = Vector2(44, 44)
	_zoom_out_btn.focus_mode = Control.FOCUS_NONE
	_zoom_out_btn.tooltip_text = "Zoom Out"
	UITheme.attach_button_feedback(_zoom_out_btn)
	_zoom_out_btn.pressed.connect(func() -> void:
		if _camera != null:
			_cancel_resume(true)
			_camera.zoom_by_factor(1.0 / 1.35)
	)
	_zoom_out_btn.visible = false
	hbox.add_child(_zoom_out_btn)

	_zoom_fit_btn = Button.new()
	_zoom_fit_btn.name = "ZoomFitButton"
	_zoom_fit_btn.text = "1×"
	_zoom_fit_btn.custom_minimum_size = Vector2(52, 44)
	_zoom_fit_btn.focus_mode = Control.FOCUS_NONE
	_zoom_fit_btn.visible = true
	_zoom_fit_btn.tooltip_text = "Reset Zoom (1×)"
	UITheme.attach_button_feedback(_zoom_fit_btn)
	_zoom_fit_btn.pressed.connect(func() -> void:
		if _camera != null:
			_cancel_resume(true)
			_camera.reset_zoom()
	)
	hbox.add_child(_zoom_fit_btn)

	_zoom_in_btn = Button.new()
	_zoom_in_btn.name = "ZoomInButton"
	_zoom_in_btn.text = "+"
	_zoom_in_btn.custom_minimum_size = Vector2(44, 44)
	_zoom_in_btn.focus_mode = Control.FOCUS_NONE
	_zoom_in_btn.visible = false
	_zoom_in_btn.tooltip_text = "Zoom In"
	UITheme.attach_button_feedback(_zoom_in_btn)
	_zoom_in_btn.pressed.connect(func() -> void:
		if _camera != null:
			_cancel_resume(true)
			_camera.zoom_by_factor(1.35)
	)
	hbox.add_child(_zoom_in_btn)
	call_deferred("_position_zoom_pill")
	call_deferred("_update_zoom_pill_state")


func _setup_calm_toast() -> void:
	if _hud_layer == null:
		return
	_calm_toast = Toast.new("CalmToast")
	_hud_layer.add_child(_calm_toast)


func _setup_hud_fade() -> void:
	_hud_fade = HudFade.new()
	var pills: Array[Control] = []
	for p in [_left_pill, _center_pill, _right_pill]:
		if p != null:
			pills.append(p)
	var contents: Array[Control] = []
	var left_hbox := _left_pill.get_node_or_null("LeftMargin/LeftHBox") as Control if _left_pill != null else null
	var right_hbox := _right_pill.get_node_or_null("RightMargin/RightHBox") as Control if _right_pill != null else null
	for c in [left_hbox, _center_hbox, right_hbox]:
		if c != null:
			contents.append(c)
	_hud_fade.setup(self, pills, contents)


func _hud_fade_allowed() -> bool:
	if not GameState.fade_buttons_enabled:
		return false
	if _ftue_active or _timelapse_active or party_mode or GameState.active_daily_mode:
		return false
	if _completed_this_session or _finished_view or _pending_celebration_reveal or _leaving:
		return false
	if _bulb_tip_active:
		return false
	if _clear_wash_tween != null and _clear_wash_tween.is_valid():
		return false
	if _studio_menu != null and _studio_menu.visible:
		return false
	if _clear_confirm != null and _clear_confirm.visible:
		return false
	if _celebration_banner != null and _celebration_banner.visible:
		return false
	if _mixing_dish != null and _mixing_dish.visible:
		return false
	if _ftue_sweep_chip != null and _ftue_sweep_chip.visible:
		return false
	if _calm_toast != null and _calm_toast.visible:
		return false
	if _out_of_hints_modal_layer != null and is_instance_valid(_out_of_hints_modal_layer) and not _out_of_hints_modal_layer.is_queued_for_deletion():
		return false
	return true


func _reset_hud_fade() -> void:
	if _hud_fade != null:
		_hud_fade.reset()


func _wake_hud_fade() -> void:
	if _hud_fade != null:
		_hud_fade.wake(GameState.reduced_motion)


func _show_calm_toast(msg: String, action_text: String = "", action: Callable = Callable()) -> void:
	if _calm_toast == null:
		return
	_reset_hud_fade()
	var insets := UITheme.get_safe_insets(self)
	var vp := size if size.x > 0.0 else get_viewport_rect().size
	var area := _get_canvas_visible_rect() if _side_palette_active else Rect2()
	_calm_toast.say(msg, GameState.get_tokens(), vp, 72.0 + float(insets.get("top", 0.0)), 110.0 + float(insets.get("bottom", 0.0)), true, action_text, action, area)


func _update_zoom_pill_state() -> void:
	if _camera == null or _zoom_pill == null or _zoom_out_btn == null or _zoom_fit_btn == null or _zoom_in_btn == null:
		return
	var zoomed: bool = _camera.is_zoomed_in()
	_zoom_out_btn.disabled = _camera.zoom.x <= _camera._min_zoom + 0.01
	_zoom_fit_btn.visible = true
	_zoom_in_btn.disabled = _camera.zoom.x >= _camera.get_max_zoom() - 0.01
	_zoom_pill.visible = zoomed and not _timelapse_active and not _completed_this_session
	if _zoom_pill.visible:
		_position_zoom_pill()


func _position_zoom_pill() -> void:
	if _zoom_pill == null:
		return
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var right_pad := float(insets.get("right", 0.0)) + (10.0 if is_phone else 18.0)
	_zoom_pill.reset_size()
	var pill_size := _zoom_pill.get_combined_minimum_size()
	if _side_palette_active:
		var free_rect := _get_canvas_visible_rect()
		var off := SidePalette.zoom_pill_offsets(pill_size, free_rect, GameState.palette_on_right)
		_zoom_pill.anchor_left = 0.0
		_zoom_pill.anchor_right = 0.0
		_zoom_pill.anchor_top = 0.0
		_zoom_pill.anchor_bottom = 0.0
		_zoom_pill.offset_left = float(off["left"])
		_zoom_pill.offset_right = float(off["right"])
		_zoom_pill.offset_top = float(off["top"])
		_zoom_pill.offset_bottom = float(off["bottom"])
	elif is_phone:
		var vp_h := size.y if size.y > 0.0 else get_viewport_rect().size.y
		var rail_top := _palette_rail.get_global_rect().position.y if (_palette_rail != null and _palette_rail.visible and _palette_rail.get_global_rect().position.y > 0.0) else (vp_h - float(insets.get("bottom", 0.0)) - 80.0)
		var bottom_y := rail_top - 10.0
		_zoom_pill.anchor_left = 1.0
		_zoom_pill.anchor_right = 1.0
		_zoom_pill.anchor_top = 0.0
		_zoom_pill.anchor_bottom = 0.0
		_zoom_pill.offset_right = -right_pad
		_zoom_pill.offset_left = -right_pad - pill_size.x
		_zoom_pill.offset_bottom = bottom_y
		_zoom_pill.offset_top = bottom_y - pill_size.y
	else:
		_zoom_pill.anchor_left = 1.0
		_zoom_pill.anchor_right = 1.0
		_zoom_pill.anchor_top = 0.5
		_zoom_pill.anchor_bottom = 0.5
		_zoom_pill.offset_right = -right_pad
		_zoom_pill.offset_left = -right_pad - pill_size.x
		_zoom_pill.offset_top = -pill_size.y * 0.5
		_zoom_pill.offset_bottom = pill_size.y * 0.5


func _start_living_breath() -> void:
	if _shader_mat != null:
		if _living_breath_tween != null and _living_breath_tween.is_valid():
			_living_breath_tween.kill()
		if GameState.reduced_motion or DisplayServer.get_name() == "headless":
			_shader_mat.set_shader_parameter("living_breath", 1.0)
		else:
			_living_breath_tween = create_tween()
			_living_breath_tween.tween_method(
				func(v: float) -> void:
					if _shader_mat != null:
						_shader_mat.set_shader_parameter("living_breath", v),
				0.0, 1.0, 1.2
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if not GameState.reduced_motion and DisplayServer.get_name() != "headless" and _living_motes == null and _canvas_sprite != null and _canvas_sprite.get_parent() != null:
		var motes := CPUParticles2D.new()
		motes.name = "LivingBreathMotes"
		motes.position = _canvas_size * 0.5
		motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		motes.emission_rect_extents = _canvas_size * 0.45
		motes.amount = 12
		motes.lifetime = 5.5
		motes.preprocess = 1.5
		motes.one_shot = false
		motes.emitting = true
		motes.gravity = Vector2(0.0, -6.0)
		motes.initial_velocity_min = 4.0
		motes.initial_velocity_max = 12.0
		motes.spread = 180.0
		PaintParticles.style(motes, PaintParticles.drop_texture(), 2.5, 4.5, 1.0 / maxf(_camera.zoom.x if _camera != null else 1.0, 0.2))
		motes.color = Color(0.95, 0.85, 0.55, 0.45)
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
		ramp.add_point(0.35, Color(1.0, 1.0, 1.0, 0.85))
		ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
		motes.color_ramp = ramp
		_canvas_sprite.get_parent().add_child(motes)
		_living_motes = motes


func _stop_living_breath() -> void:
	if _living_breath_tween != null and _living_breath_tween.is_valid():
		_living_breath_tween.kill()
		_living_breath_tween = null
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("living_breath", 0.0)
	if _living_motes != null and is_instance_valid(_living_motes):
		_living_motes.queue_free()
		_living_motes = null


func _on_hint_pressed() -> void:
	_reset_hud_fade()
	_hide_bulb_tip()
	GameState.bulb_tip_done = true
	var best_region: Dictionary = {}
	var best_dist := INF
	var cam_pos := _camera.position
	var switch_to_idx := -1
	var mix_recipe: Array = []

	# Case A: nearest unfilled region matching active unlocked swatch
	if not _is_palette_locked(_active_palette_idx):
		for r in _regions_list:
			var rid := int(r["id"])
			if _is_region_filled(rid):
				continue
			if int(r["target_palette_idx"]) == _active_palette_idx:
				var uv: Array = r["centroid_uv"]
				var wp := Vector2(float(uv[0]) * _canvas_size.x, float(uv[1]) * _canvas_size.y)
				var d := cam_pos.distance_to(wp)
				if d < best_dist:
					best_dist = d
					best_region = r

	# Case B: first unfilled region of any unlocked swatch (do not mutate _active_palette_idx yet)
	if best_region.is_empty():
		for r in _regions_list:
			var rid := int(r["id"])
			var tidx := int(r["target_palette_idx"])
			if not _is_region_filled(rid) and not _is_palette_locked(tidx):
				best_region = r
				switch_to_idx = tidx
				break

	# Case C: first locked Tier 2 mix recipe
	if best_region.is_empty():
		if GameState.mixing_enabled and _mixing_dish != null and _has_mix_swatches:
			for p in _palette:
				var idx := int(p["idx"])
				if _is_palette_locked(idx):
					var recipe: Variant = p.get("recipe", null)
					if typeof(recipe) == TYPE_ARRAY and recipe.size() >= 2:
						mix_recipe = recipe
						break

	if best_region.is_empty() and mix_recipe.is_empty():
		return

	if not _is_free_ftue_hints():
		if GameState.get_total_hints_remaining() <= 0:
			AudioManager.play_out_of_hints()
			_show_out_of_hints_modal()
			return
		if not GameState.consume_hint():
			return
	AudioManager.play_hint()

	if not best_region.is_empty():
		if switch_to_idx >= 0:
			_active_palette_idx = switch_to_idx
			_update_palette_buttons_in_place()
			_sync_selected_palette_shader()
			_scroll_swatch_idx_into_view(switch_to_idx)
		_highlighted_palette_idx = int(best_region["target_palette_idx"])
		_hint_timer = 2.4
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("hint_region_id", int(best_region["id"]))
		_scroll_swatch_idx_into_view(_highlighted_palette_idx)
		var hint_uv: Array = best_region.get("centroid_uv", [0.5, 0.5])
		var hint_wp := Vector2(float(hint_uv[0]) * _canvas_size.x, float(hint_uv[1]) * _canvas_size.y)
		if _camera != null:
			_cancel_resume(true)
			_camera.focus_on_world_point(hint_wp, maxf(_camera.zoom.x, _camera.get_focus_zoom()))
		_mark_hinted_shape(int(best_region["id"]))
	elif not mix_recipe.is_empty():
		_mixing_dish.visible = true
		_position_mixing_dish()
		_mixing_dish.show_recipe_hint(mix_recipe)

	_update_hint_button_badge()
	UITheme.pulse_scale(_hint_btn, 0.86, 0.26)
	_update_edge_cue()


## Once the camera arrives: two rings open around the shape, and a soft outline stays on
## it until it is painted.
func _mark_hinted_shape(rid: int) -> void:
	_set_outlined_shape(rid)
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	while is_inside_tree() and _camera.is_gliding():
		await get_tree().process_frame
	if not is_inside_tree() or _is_region_filled(rid) or _timelapse_active:
		return
	var px := 1.0 / maxf(_camera.zoom.x, 0.01)
	var reg: Dictionary = _regions_by_id.get(rid, {})
	var uv := _get_region_centroid_uv(rid)
	var r := clampf(float(reg.get("inscribed_radius_px", 20.0)) * 1.25, 20.0 * px, 90.0 * px)
	ShapeRings.show_at(_canvas_sprite.get_parent(), uv * _canvas_size, r, px, _readable_ink(Color(_get_palette_hex(int(reg.get("target_palette_idx", 1))))))


func _set_outlined_shape(rid: int) -> void:
	_outlined_rid = rid
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("outline_region_id", rid)
		_shader_mat.set_shader_parameter("outline_px", clampf(3.2 / maxf(_camera.zoom.x, 0.05), 2.0, 14.0))


## The colour itself, darkened just enough to be seen on paper.
static func _readable_ink(c: Color) -> Color:
	var lum := c.get_luminance()
	if lum <= 0.62:
		return c
	var out := Color.from_hsv(c.h, minf(1.0, c.s * 1.35 + 0.05), c.v)
	for i in range(12):
		if out.get_luminance() <= 0.62:
			break
		out = out.darkened(0.06)
	return out


func _close_out_of_hints_modal() -> void:
	if _out_of_hints_modal_layer != null and is_instance_valid(_out_of_hints_modal_layer):
		Modal.dismiss(_out_of_hints_modal_layer)
	_out_of_hints_modal_layer = null


func _show_out_of_hints_modal() -> void:
	_reset_hud_fade()
	_stop_resume()
	_close_out_of_hints_modal()
	var tokens := GameState.get_tokens()
	var vp_w := maxf(320.0, size.x)

	var layer := CanvasLayer.new()
	layer.name = "OutOfHintsModalLayer"
	layer.layer = 60
	add_child(layer)
	_out_of_hints_modal_layer = layer

	var scrim := ColorRect.new()
	scrim.name = "OutOfHintsScrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Modal.SCRIM_COLOR
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var card := PanelContainer.new()
	card.name = "OutOfHintsCard"
	card.custom_minimum_size = Vector2(minf(340.0, vp_w - 32.0), 0)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "Out of Hints"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_serif_title(title_lbl, 22)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "%d free hints refresh tomorrow · %d coins" % [GameState.get_daily_free_hints_limit(), GameState.coins]
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(sub_lbl)

	var buy1_btn := Button.new()
	buy1_btn.name = "QuickBuyHint1Btn"
	var price1 := int(GameState.get_hint_bundle("hint_1").get("price", 5))
	var price5 := int(GameState.get_hint_bundle("hint_5").get("price", 20))
	buy1_btn.text = "1 Hint · %d Coins" % price1
	buy1_btn.custom_minimum_size = Vector2(0, 44)
	buy1_btn.disabled = GameState.coins < price1
	UITheme.apply_pill_button(buy1_btn, tokens, true, 18)
	UITheme.attach_button_feedback(buy1_btn)
	buy1_btn.pressed.connect(func() -> void:
		if GameState.buy_hint_bundle("hint_1"):
			AudioManager.play_coin_spend()
			_close_out_of_hints_modal()
			_update_hint_button_badge()
			_update_edge_cue()
			_show_calm_toast("+1 Hint")
			_on_hint_pressed()
	)
	vbox.add_child(buy1_btn)

	var buy5_btn := Button.new()
	buy5_btn.name = "QuickBuyHint5Btn"
	buy5_btn.text = "5 Hints · %d Coins" % price5
	buy5_btn.custom_minimum_size = Vector2(0, 44)
	buy5_btn.disabled = GameState.coins < price5
	UITheme.apply_pill_button(buy5_btn, tokens, false, 18)
	UITheme.attach_button_feedback(buy5_btn)
	buy5_btn.pressed.connect(func() -> void:
		if GameState.buy_hint_bundle("hint_5"):
			AudioManager.play_coin_spend()
			_close_out_of_hints_modal()
			_update_hint_button_badge()
			_update_edge_cue()
			_show_calm_toast("+5 Hints")
			_on_hint_pressed()
	)
	vbox.add_child(buy5_btn)

	if GameState.coins < price1:
		var earn_lbl := Label.new()
		earn_lbl.text = "Complete a painting to earn 15–40 coins."
		earn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		earn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		earn_lbl.add_theme_font_size_override("font_size", 12)
		earn_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		vbox.add_child(earn_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	if not party_mode:
		var shop_btn := Button.new()
		shop_btn.name = "VisitShopBtn"
		shop_btn.text = "Visit Shop"
		shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shop_btn.custom_minimum_size = Vector2(0, 44)
		UITheme.apply_pill_button(shop_btn, tokens, false, 18)
		UITheme.attach_button_feedback(shop_btn)
		shop_btn.pressed.connect(func() -> void:
			GameState.pending_open_shop = true
			_close_out_of_hints_modal()
			_on_back_pressed()
		)
		footer.add_child(shop_btn)

	var dismiss_btn := Button.new()
	dismiss_btn.name = "DismissHintsModalBtn"
	dismiss_btn.text = "Not Now"
	dismiss_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dismiss_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.apply_pill_button(dismiss_btn, tokens, false, 18)
	UITheme.attach_button_feedback(dismiss_btn)
	dismiss_btn.pressed.connect(_close_out_of_hints_modal)
	footer.add_child(dismiss_btn)
	Modal.on_tap_outside(scrim, card, _close_out_of_hints_modal)
	Modal.present(layer, scrim, card)


func _build_bottom_up_events() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for rid_var in _region_state.keys():
		var rid := int(rid_var)
		var st: Variant = _region_state[rid_var]
		if typeof(st) != TYPE_DICTIONARY or st.get("hex", null) == null:
			continue
		var uv := _get_region_centroid_uv(rid)
		entries.append({
			"r": rid,
			"hex": str(st["hex"]),
			"tex": int(st.get("tex", 0)),
			"sort_y": uv.y,
			"sort_x": uv.x,
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ay := float(a["sort_y"])
		var by := float(b["sort_y"])
		if absf(ay - by) > 0.015:
			return ay > by
		return float(a["sort_x"]) < float(b["sort_x"])
	)
	return entries


func _set_art_reveal(val: float) -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
		_reveal_tween = null
	_art_reveal_progress = clampf(val, 0.0, 1.0)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("reveal_progress", _art_reveal_progress)


func _reveal_celebration_banner() -> void:
	if not _pending_celebration_reveal:
		return
	_pending_celebration_reveal = false
	if _wax_seal_stamped:
		_place_wax_seal()
		if _finished_view or _wax_seal.visible:
			_wax_seal.fade_to(1.0)
		else:
			_wax_seal.show_still()
	_fire_pending_confetti()
	_celebration_banner.modulate.a = 0.0
	_celebration_banner.visible = true
	_fit_celebration_banner_size()
	# Slides up while it fades in; the settle step above runs first, then this one lifts it.
	_banner_grow_from_top = NAN if GameState.reduced_motion or DisplayServer.get_name() == "headless" else INF
	_coin_chip.play(0.25)
	var tw := _celebration_banner.create_tween()
	tw.tween_property(_celebration_banner, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_save_pending_completion_thumbnail)


func _play_finish_music() -> void:
	if _pending_finish_music:
		_pending_finish_music = false
		AudioManager.play_canvas_complete()


func _fire_pending_confetti() -> void:
	if _pending_confetti:
		_pending_confetti = false
		_spawn_completion_confetti()


func _save_finished_thumbnail_and_update_widget() -> void:
	if _mode == "paint_by_number":
		_commit_all_fills()
		await _save_colored_thumbnail()
	HomeWidget.update()


func _save_restored_thumbnail_and_update_widget() -> void:
	if _mode == "paint_by_number":
		await _save_colored_thumbnail()
	HomeWidget.update()


func _save_pending_completion_thumbnail() -> void:
	if not _pending_completion_thumbnail or not is_inside_tree():
		return
	_pending_completion_thumbnail = false
	await _save_finished_thumbnail_and_update_widget()


## Fades the colours out softly (after `hold_sec` on the full picture), paints them back
## from the bottom up, then reveals the artwork and the finish card.
func _play_bottom_up_reveal(hold_sec: float = 0.0) -> void:
	if _timelapse_active:
		return
	_reset_hud_fade()
	var ordered := _build_bottom_up_events()
	if ordered.is_empty():
		return
	if _celebration_banner != null and _celebration_banner.visible:
		_pending_celebration_reveal = true
		_celebration_banner.visible = false
	if _wax_seal.visible:
		_wax_seal.fade_to(0.0)
	_timelapse_active = true
	_update_minimap()
	FramePacer.hold(9.0)
	_finish_anim_elapsed = 0.0
	_update_zoom_pill_state()
	_timelapse_events = ordered
	_timelapse_idx = 0
	_timelapse_elapsed = 0.0
	var total_dur := 1.5
	_timelapse_step_sec = total_dur / maxf(1.0, float(_timelapse_events.size()))
	if _soften_lines_tween != null and _soften_lines_tween.is_valid():
		_soften_lines_tween.kill()
	_shader_mat.set_shader_parameter("lineart_opacity", 1.0)
	_label_overlay.visible = false
	_hide_edge_cue()
	_sync_selected_palette_shader()
	_refresh_hud_labels()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_start_replay_fills()
		return
	_replay_lead_active = true
	_replay_lead_tween = create_tween()
	if hold_sec > 0.0:
		_replay_lead_tween.tween_interval(hold_sec)
	_replay_lead_tween.tween_method(func(v: float) -> void:
		_shader_mat.set_shader_parameter("fill_fade", v)
	, 0.0, 1.0, FILL_FADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_replay_lead_tween.tween_callback(_start_replay_fills)


func _start_replay_fills() -> void:
	_set_art_reveal(0.0)
	for i in range(BLOOM_SLOTS):
		_bloom_region_ids[i] = 0
	_push_bloom_uniforms()
	_lut_color_img.fill(Color(0, 0, 0, 0))
	_lut_color_tex.update(_lut_color_img)
	_shader_mat.set_shader_parameter("bloom_duration", BLOOM_DURATION_TIMELAPSE)
	_shader_mat.set_shader_parameter("wet_edge", 0.0)
	_end_replay_lead()


func _end_replay_lead() -> void:
	if _replay_lead_tween != null and _replay_lead_tween.is_valid():
		_replay_lead_tween.kill()
	_replay_lead_tween = null
	_replay_lead_active = false
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("fill_fade", 0.0)


## Ends every running bloom and writes the painted colours straight to the canvas.
func _commit_all_fills() -> void:
	for i in range(BLOOM_SLOTS):
		_bloom_region_ids[i] = 0
	_push_bloom_uniforms()
	_restore_lut_from_region_state()


## Reopening a finished painting: a moment on the flat colours, then the artwork and the
## stamped card. No confetti, coins or sound; that was the finish itself.
func _enter_finished_view() -> void:
	if party_mode or GameState.active_daily_mode:
		return
	_finished_view = true
	_completed_this_session = true
	_reset_hud_fade()
	_wax_seal_stamped = true
	_pending_completion_thumbnail = false
	_reset_soften_lines()
	_completion_title_label.visible = false
	_completion_subtitle_label.visible = true
	_completion_subtitle_label.text = str(_meta.get("title", _canvas_id))
	_refresh_pack_progress_label()
	_coin_chip.setup(0, GameState.get_tokens())
	_wax_seal.remove()
	_show_stamped_controls()
	_celebration_banner.visible = false
	_celebration_banner.modulate.a = 0.0
	# The menu stays reachable: Free Expression and Start Fresh live there.
	if _hud_dim_tween != null and _hud_dim_tween.is_valid():
		_hud_dim_tween.kill()
	_palette_rail.visible = false
	_sync_side_rail_spacer_visibility()
	_undo_btn.visible = false
	_refresh_hud_labels()
	_sync_selected_palette_shader()
	_update_zoom_pill_state()
	_hide_edge_cue()
	_refit_next_frame()
	_pending_celebration_reveal = true
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_set_art_reveal(1.0 if _has_art_color else 0.0)
		_reveal_celebration_banner()
		return
	_reveal_tween = create_tween()
	# The scene curtain covers the first 0.36 s.
	_reveal_tween.tween_interval(0.75)
	if _has_art_color:
		_reveal_tween.tween_method(_apply_art_reveal, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reveal_tween.tween_callback(_reveal_celebration_banner)


## Gives the tools back; the caller hides the card and restores the palette.
func _leave_finished_view() -> void:
	if not _finished_view:
		return
	_finished_view = false
	_wax_seal_stamped = false
	_wax_seal.remove()
	_pending_celebration_reveal = false
	_undo_btn.visible = true
	_refresh_hud_labels()


func _apply_art_reveal(v: float) -> void:
	_art_reveal_progress = v
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("reveal_progress", v)


func _on_timelapse_pressed() -> void:
	if _timelapse_active:
		return
	_reset_hud_fade()
	_cancel_resume(true)
	if not _region_state.is_empty():
		_play_bottom_up_reveal()
		return
	if _history.is_empty():
		return
	_timelapse_active = true
	_update_minimap()
	FramePacer.hold(9.0)
	_finish_anim_elapsed = 0.0
	_update_zoom_pill_state()
	_timelapse_events = _history.duplicate(true)
	_timelapse_idx = 0
	_timelapse_elapsed = 0.0
	var total_dur := clampf(float(_timelapse_events.size()) * 0.08, 1.5, 5.0)
	_timelapse_step_sec = total_dur / maxf(1.0, float(_timelapse_events.size()))

	for i in range(BLOOM_SLOTS):
		_bloom_region_ids[i] = 0
	_push_bloom_uniforms()
	_lut_color_img.fill(Color(0, 0, 0, 0))
	_lut_color_tex.update(_lut_color_img)
	_shader_mat.set_shader_parameter("bloom_duration", BLOOM_DURATION_TIMELAPSE)
	_shader_mat.set_shader_parameter("wet_edge", 0.0)
	if _soften_lines_tween != null and _soften_lines_tween.is_valid():
		_soften_lines_tween.kill()
	_shader_mat.set_shader_parameter("lineart_opacity", 1.0)
	_label_overlay.visible = false
	_hide_edge_cue()
	_sync_selected_palette_shader()
	_refresh_hud_labels()


func _finish_timelapse() -> void:
	_timelapse_active = false
	_update_minimap()
	_shader_mat.set_shader_parameter("bloom_duration", BLOOM_DURATION_DEFAULT)
	_shader_mat.set_shader_parameter("wet_edge", 1.0)
	_shader_mat.set_shader_parameter("lineart_opacity", 1.0 if _has_art_color else (0.14 if _soften_lines else 1.0))
	_label_overlay.visible = true
	_restore_lut_from_region_state()
	_sync_selected_palette_shader()
	_refresh_hud_labels()
	var is_complete := _regions_list.size() > 0 and _count_filled_regions() >= _regions_list.size()
	if is_complete and _has_art_color:
		_reset_soften_lines()
		if GameState.reduced_motion or DisplayServer.get_name() == "headless":
			_set_art_reveal(1.0)
			_play_finish_music()
			_reveal_celebration_banner()
		else:
			if _reveal_tween != null and _reveal_tween.is_valid():
				_reveal_tween.kill()
			_apply_art_reveal(0.0)
			AudioManager.play_art_reveal()
			_reveal_tween = create_tween()
			_reveal_tween.tween_method(_apply_art_reveal, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			# The wash rises first; the music opens as the picture appears.
			_reveal_tween.parallel().tween_callback(_play_finish_music).set_delay(0.42)
			_reveal_tween.parallel().tween_callback(_fire_pending_confetti).set_delay(1.0)
			_reveal_tween.tween_callback(_reveal_celebration_banner)
	else:
		_play_finish_music()
		_reveal_celebration_banner()


func _on_zoom_reset_pressed() -> void:
	_cancel_resume(true)
	_camera.reset_zoom()


func _on_back_pressed() -> void:
	if party_mode:
		party_back_requested.emit()
		return
	if _leaving:
		return
	_leaving = true
	_reset_hud_fade()
	_save_state_on_leave()
	var had_pending_thumb := _pending_completion_thumbnail
	_pending_completion_thumbnail = false
	if _mode == "paint_by_number":
		if had_pending_thumb or _completed_this_session or _finished_view:
			_commit_all_fills()
		await _save_colored_thumbnail()
		if had_pending_thumb:
			HomeWidget.queue_update()
	if not is_inside_tree():
		return
	Reminders.just_left = _canvas_id
	GameState.active_daily_calendar_date = ""
	if GameState.active_daily_mode:
		TransitionManager.transition_to_scene("res://scenes/daily_battle/daily_battle.tscn")
	else:
		if _is_current_pack_finished() and not GameState.framed_packs.has(str(_meta.get("pack_id", ""))):
			_set_packs_return_state()
		TransitionManager.transition_to_scene("res://scenes/main.tscn")
	_leaving = false


func _is_custom_photo_canvas() -> bool:
	return bool(_meta.get("is_custom_photo", false)) or str(_meta.get("pack_id", "")) == "custom_photos" or GameState.selected_canvas_dir.begins_with(AssetCache.CUSTOM_CANVASES_DIR)


func _update_home_widget_on_pause() -> void:
	if not HomeWidget.is_available():
		return
	# Inside party_view.tscn, HomeWidget._notification already updates once.
	if party_mode and get_tree().current_scene != self:
		return
	if _canvas_id.is_empty() or party_mode or GameState.active_daily_mode or _is_custom_photo_canvas() or _mode != "paint_by_number" or _count_filled_regions() <= 0:
		HomeWidget.update()
		return
	var choice := HomeWidget.choose_request_item()
	var chosen_item: Dictionary = choice.get("item", {})
	if str(chosen_item.get("id", "")) != _canvas_id:
		HomeWidget.update("", "", choice)
		return
	var state_hash := _region_state.hash()
	var override_img := HomeWidget.get_last_written_image_path()
	if state_hash != _widget_state_hash or _widget_image_canvas_id != _canvas_id or override_img.is_empty():
		var img := _render_colored_image(HomeWidget.IMAGE_WIDTH)
		if img != null and not img.is_empty():
			var saved_path := HomeWidget.write_widget_image(img)
			if not saved_path.is_empty():
				_widget_state_hash = state_hash
				_widget_image_canvas_id = _canvas_id
				override_img = saved_path
	HomeWidget.update(_canvas_id, override_img if _widget_image_canvas_id == _canvas_id else "", choice)


func _close_widget_dismissable_overlays() -> void:
	if _studio_menu != null and _studio_menu.visible:
		_set_studio_menu_open(false)
	if _mixing_dish != null and _mixing_dish.visible:
		_mixing_dish.visible = false
	for child in get_children():
		if child is ArtViewer and is_instance_valid(child):
			(child as ArtViewer).close(false)


## Tells HomeWidget whether a pending tap should WAIT, FORGET, or OPEN right now.
func widget_tap_state(target_id: String = "") -> String:
	if party_mode or GameState.active_daily_mode:
		return "FORGET"
	if Modal.any_open(self) or _clear_confirm.visible or IOSBridge.is_purchase_in_flight() or IOSBridge.is_restore_in_flight():
		return "FORGET"
	# If already leaving or transitioning, WAIT even if the tap matches the outgoing canvas.
	if TransitionManager.is_busy() or _leaving:
		return "WAIT"
	if not target_id.is_empty() and target_id == _canvas_id:
		return "FORGET"
	if _is_finish_animating() or (_clear_wash_tween != null and _clear_wash_tween.is_valid()):
		return "WAIT"
	return "OPEN"


## Leaves the current painting through the normal save-and-exit path and opens
## a painting chosen from the Home Screen widget.
func open_from_widget(target_dir: String, title: String = "", target_id: String = "") -> void:
	if target_dir.is_empty() or _leaving or party_mode or GameState.active_daily_mode:
		return
	if TransitionManager.is_busy() or _is_finish_animating() or (_clear_wash_tween != null and _clear_wash_tween.is_valid()):
		return
	if not target_id.is_empty() and target_id == _canvas_id:
		return
	_close_widget_dismissable_overlays()
	_leaving = true
	_reset_hud_fade()
	_save_state_on_leave()
	var had_pending_thumb := _pending_completion_thumbnail
	_pending_completion_thumbnail = false
	if _mode == "paint_by_number":
		_commit_all_fills()
		await _save_colored_thumbnail()
		if had_pending_thumb:
			HomeWidget.queue_update()
	if not is_inside_tree():
		return
	# Re-check after awaiting thumbnail save: never mutate GameState or get stuck leaving if busy.
	if TransitionManager.is_busy():
		_leaving = false
		return
	Reminders.just_left = ""
	GameState.active_daily_calendar_date = ""
	GameState.active_daily_mode = false
	if not FileAccess.file_exists(target_dir + "/meta.json") and target_dir.begins_with(AssetCache.RES_PACKS_DIR):
		var rel := target_dir.substr(AssetCache.RES_PACKS_DIR.length())
		var parts := rel.split("/", false)
		if parts.size() >= 3 and parts[1] == "canvases":
			var pack_id := parts[0]
			var canvas_id := parts[2]
			var here := AssetCache.get_canvas_dir(pack_id, canvas_id)
			if FileAccess.file_exists(here + "/meta.json"):
				target_dir = here
			else:
				GameState.pending_open_canvas = {"pack_id": pack_id, "canvas_id": canvas_id}
				TransitionManager.transition_to_scene("res://scenes/main.tscn")
				if not bool(TransitionManager.get("_is_transitioning")) and DisplayServer.get_name() != "headless" and not GameState.reduced_motion:
					_leaving = false
				return
	var prev_selected := GameState.selected_canvas_dir
	var prev_last_dir := GameState.last_canvas_dir
	var prev_last_title := GameState.last_canvas_title
	GameState.selected_canvas_dir = target_dir
	GameState.set_last_canvas(target_dir, title)
	TransitionManager.transition_to_scene("res://scenes/canvas/canvas_view.tscn", title)
	if not bool(TransitionManager.get("_is_transitioning")) and DisplayServer.get_name() != "headless" and not GameState.reduced_motion:
		GameState.selected_canvas_dir = prev_selected
		GameState.last_canvas_dir = prev_last_dir
		GameState.last_canvas_title = prev_last_title
		_leaving = false


func _render_colored_image(out_w: int) -> Image:
	var fill_colors := {}
	for rid in _region_state.keys():
		var st: Variant = _region_state[rid]
		if typeof(st) == TYPE_DICTIONARY and st.get("hex", null) != null:
			fill_colors[int(rid)] = Color(str(st["hex"]))
	return _render_colored_image_from_fills(out_w, fill_colors)


func _render_colored_image_from_fills(out_w: int, fill_colors: Dictionary) -> Image:
	if _id_map_img == null or _canvas_id.is_empty():
		return null
	if _lineart_img == null and _lineart_tex != null:
		_lineart_img = _get_cpu_image_from_tex(_lineart_tex)
	if _lineart_img == null:
		return null
	var aspect := _canvas_size.y / maxf(_canvas_size.x, 1.0)
	var out_h := maxi(1, int(round(float(out_w) * aspect)))
	var id_small := _id_map_img.duplicate() as Image
	id_small.resize(out_w, out_h, Image.INTERPOLATE_NEAREST)
	var line_small := _lineart_img.duplicate() as Image
	line_small.resize(out_w, out_h, Image.INTERPOLATE_BILINEAR)
	var art_small: Image = null
	if _has_art_color:
		if _art_color_img == null and _art_color_tex != null:
			_art_color_img = _get_cpu_image_from_tex(_art_color_tex)
		if _art_color_img != null and not _art_color_img.is_empty():
			art_small = _art_color_img.duplicate() as Image
			art_small.resize(out_w, out_h, Image.INTERPOLATE_BILINEAR)

	var is_fully_painted := _regions_list.size() > 0 and fill_colors.size() >= _regions_list.size()
	var show_final_art := not (_has_art_color and _soften_lines)
	var use_direct := show_final_art and is_fully_painted and _has_art_color and _mode == "paint_by_number"
	var use_shaded_art := show_final_art and is_fully_painted and _has_art_color and not use_direct
	var paper_col := Color("#FCFAF7")
	var out_img := Image.create_empty(out_w, out_h, false, Image.FORMAT_RGB8)
	for y in range(out_h):
		for x in range(out_w):
			var id_px := id_small.get_pixel(x, y)
			var rid := int(round(id_px.r * 255.0)) + (int(round(id_px.g * 255.0)) << 8)
			var base_col := paper_col
			if fill_colors.has(rid):
				if use_direct and art_small != null:
					base_col = art_small.get_pixel(x, y)
				elif use_shaded_art and art_small != null:
					var art_px := art_small.get_pixel(x, y)
					var art_luma := 0.299 * art_px.r + 0.587 * art_px.g + 0.114 * art_px.b
					var r_info: Dictionary = _regions_by_id.get(rid, {})
					var can_luma := maxf(float(r_info.get("canonical_luma", 0.5)), 0.08)
					var shade := clampf(art_luma / can_luma, 0.52, 1.48)
					var fc: Color = fill_colors[rid]
					base_col = Color(clampf(fc.r * shade, 0.0, 1.0), clampf(fc.g * shade, 0.0, 1.0), clampf(fc.b * shade, 0.0, 1.0))
				else:
					base_col = fill_colors[rid]
			var ink_px := line_small.get_pixel(x, y)
			var line_alpha := (0.0 if (use_direct and art_small != null and fill_colors.has(rid)) else (1.0 if (_has_art_color or not _soften_lines) else 0.14))
			var final_col := base_col.lerp(Color(ink_px.r, ink_px.g, ink_px.b, 1.0), ink_px.a * line_alpha)
			out_img.set_pixel(x, y, final_col)
	return out_img


## Rendered on the GPU (a few ms); the per-pixel CPU path froze the game for
## 50+ ms and is only the headless fallback. Skipped when nothing changed.
func _save_colored_thumbnail() -> void:
	if _count_filled_regions() <= 0:
		return
	var state_hash := _region_state.hash()
	if state_hash == _thumb_state_hash:
		return
	var out_img: Image = await _capture_gpu_canvas_image(_picture_width(320))
	if out_img == null or out_img.is_empty():
		out_img = _render_colored_image(_picture_width(320))
	if out_img == null:
		return
	var thumbs_dir := ProjectSettings.globalize_path("user://thumbs")
	DirAccess.make_dir_recursive_absolute(thumbs_dir)
	var dst := "user://thumbs/%s.png" % _canvas_id.validate_filename()
	var tmp := dst + ".tmp"
	var bytes := out_img.save_png_to_buffer()
	if bytes.is_empty():
		return
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(bytes)
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(dst)) == OK:
		_thumb_state_hash = state_hash


func _on_submit_daily_pressed() -> void:
	if _submit_daily_btn == null:
		return
	_submit_daily_btn.disabled = true
	_submit_daily_btn.text = "Submitting..."
	_save_state()
	var payload := _build_state_payload()
	var res: Dictionary = await NetworkClient.submit_daily_battle(GameState.active_daily_date, payload)
	if not is_inside_tree():
		return
	if res.get("ok", false):
		TransitionManager.transition_to_scene("res://scenes/daily_battle/daily_battle.tscn")
	else:
		_refresh_hud_labels()
		_status_label.text = str(res.get("error", "Submit failed"))


func _check_swatch_completion(palette_idx: int) -> void:
	if _completed_this_session:
		return
	if not _is_swatch_complete(palette_idx):
		return
	AudioManager.play_swatch_complete()
	IOSBridge.trigger_haptic("success")
	UITheme.trigger_haptic(16, 0.5)
	if _shader_mat != null and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		if _swatch_flash_tween != null and _swatch_flash_tween.is_valid():
			_swatch_flash_tween.kill()
		_shader_mat.set_shader_parameter("swatch_flash_palette_idx", palette_idx)
		_shader_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
		_swatch_flash_tween = create_tween()
		_swatch_flash_tween.tween_method(func(v: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_intensity", v)
		, 0.0, 1.0, 0.16)
		_swatch_flash_tween.tween_method(func(v: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_intensity", v)
		, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_SINE)
		_swatch_flash_tween.tween_callback(func() -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_palette_idx", -1)
				_shader_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
		)
	# Auto-advance to next incomplete unlocked swatch after a brief pause so the checkmark is seen
	var completed_idx := palette_idx
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree() or _mode != "paint_by_number" or _timelapse_active or _completed_this_session:
		return
	if _active_palette_idx != completed_idx or not _is_swatch_complete(completed_idx):
		return
	# Move on to the next colour in rail order (wrapping), not back to the first one.
	var start := 0
	for i in range(_palette.size()):
		if int(_palette[i]["idx"]) == completed_idx:
			start = i + 1
			break
	for k in range(_palette.size()):
		var p: Dictionary = _palette[(start + k) % _palette.size()]
		var idx := int(p["idx"])
		if _is_palette_locked(idx):
			continue
		for r in _regions_list:
			if int(r["target_palette_idx"]) == idx and not _is_region_filled(int(r["id"])):
				_active_palette_idx = idx
				_update_palette_buttons_in_place()
				_sync_selected_palette_shader()
				for entry in _palette_buttons:
					if int(entry["idx"]) == idx:
						var target_btn: Control = entry["btn"] as Control
						_scroll_swatch_into_view(target_btn)
						break
				_update_edge_cue()
				return


func _palette_is_vertical() -> bool:
	return _side_palette_active


func _palette_scroll_prop() -> String:
	return "scroll_vertical" if _palette_is_vertical() else "scroll_horizontal"


func _get_palette_scroll_value() -> int:
	if _palette_scroll == null:
		return 0
	return _palette_scroll.scroll_vertical if _palette_is_vertical() else _palette_scroll.scroll_horizontal


func _set_palette_scroll_value(val: int) -> void:
	if _palette_scroll == null:
		return
	if _palette_is_vertical():
		_palette_scroll.scroll_vertical = val
	else:
		_palette_scroll.scroll_horizontal = val


func _get_swatch_target_scroll(target_btn: Control) -> float:
	if _palette_scroll == null or _palette_list == null or target_btn == null:
		return 0.0
	var vert := _palette_is_vertical()
	var vis := _palette_scroll.size.y if vert else _palette_scroll.size.x
	var list_len := _palette_list.size.y if vert else _palette_list.size.x
	var btn_pos := target_btn.position.y if vert else target_btn.position.x
	var btn_len := target_btn.size.y if vert else target_btn.size.x
	var max_scroll := maxf(0.0, list_len - vis)
	return clampf(btn_pos - (vis - btn_len) * 0.5, 0.0, max_scroll)


func _is_swatch_in_view(btn: Control) -> bool:
	if _palette_scroll == null or btn == null:
		return true
	var vert := _palette_is_vertical()
	var vis := _palette_scroll.size.y if vert else _palette_scroll.size.x
	if vis <= 0.0:
		return true
	var start := (btn.position.y if vert else btn.position.x) - float(_get_palette_scroll_value())
	var btn_len := btn.size.y if vert else btn.size.x
	return start >= -1.0 and start + btn_len <= vis + 1.0


## Shows an off-screen swatch for a moment, then returns to where the player had the rail.
func _peek_swatch(btn: Control) -> void:
	if _palette_scroll == null or btn == null:
		return
	var prop := _palette_scroll_prop()
	if _swatch_peek_home < 0:
		_swatch_peek_home = _get_palette_scroll_value()
	if _swatch_scroll_tween != null and _swatch_scroll_tween.is_valid():
		_swatch_scroll_tween.kill()
	var travel := 0.0 if GameState.reduced_motion else 0.28
	_swatch_scroll_tween = create_tween()
	_swatch_scroll_tween.tween_property(_palette_scroll, prop, int(round(_get_swatch_target_scroll(btn))), travel).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swatch_scroll_tween.tween_interval(0.7)
	_swatch_scroll_tween.tween_property(_palette_scroll, prop, _swatch_peek_home, travel).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_swatch_scroll_tween.tween_callback(func() -> void: _swatch_peek_home = -1)


## The player touched the rail: it stays where they put it.
func _cancel_swatch_peek() -> void:
	if _swatch_peek_home < 0:
		return
	_swatch_peek_home = -1
	if _swatch_scroll_tween != null and _swatch_scroll_tween.is_valid():
		_swatch_scroll_tween.kill()


func _scroll_swatch_idx_into_view(target_idx: int) -> void:
	for entry in _palette_buttons:
		if int(entry["idx"]) == target_idx:
			_scroll_swatch_into_view(entry["btn"] as Control)
			return


func _scroll_swatch_into_view(target_btn: Control) -> void:
	if _palette_scroll == null or target_btn == null or not is_instance_valid(target_btn):
		return
	var vert := _palette_is_vertical()
	var vis := _palette_scroll.size.y if vert else _palette_scroll.size.x
	if vis <= 0.0:
		return
	_swatch_peek_home = -1
	var target_scroll := int(round(_get_swatch_target_scroll(target_btn)))
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		_set_palette_scroll_value(target_scroll)
	else:
		if _swatch_scroll_tween != null and _swatch_scroll_tween.is_valid():
			_swatch_scroll_tween.kill()
		_swatch_scroll_tween = create_tween()
		_swatch_scroll_tween.tween_property(_palette_scroll, _palette_scroll_prop(), target_scroll, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _is_free_tray_mode() -> bool:
	return _mode == "free_expression" and not (party_mode and party_modifiers.has("limited_4_palette"))


func _get_active_tray_info() -> Dictionary:
	var trays := GameState.get_available_swatch_trays()
	var first_unlocked: Dictionary = {}
	for t in trays:
		if bool(t.get("unlocked", false)):
			if first_unlocked.is_empty():
				first_unlocked = t
			if str(t.get("id", "")) == GameState.active_swatch_tray:
				return t
	return first_unlocked


func _cycle_swatch_tray() -> void:
	var unlocked_trays: Array[Dictionary] = []
	for t in GameState.get_available_swatch_trays():
		if bool(t.get("unlocked", false)):
			unlocked_trays.append(t)
	if unlocked_trays.size() <= 1:
		return
	var cur_idx := 0
	for i in range(unlocked_trays.size()):
		if str(unlocked_trays[i].get("id", "")) == GameState.active_swatch_tray:
			cur_idx = i
			break
	var next_tray := unlocked_trays[(cur_idx + 1) % unlocked_trays.size()]
	GameState.set_active_swatch_tray(str(next_tray.get("id", "conservatory")))
	_active_palette_idx = 1
	_erase_tool = false
	_rebuild_palette_buttons()


func _get_effective_palette() -> Array[Dictionary]:
	var base_palette: Array[Dictionary] = []
	if not _is_free_tray_mode():
		base_palette = _palette
	else:
		var tray := _get_active_tray_info()
		var swatches: Variant = tray.get("swatches", [])
		if typeof(swatches) != TYPE_ARRAY or swatches.is_empty():
			base_palette = _palette
		else:
			for i in range(swatches.size()):
				base_palette.append({
					"idx": i + 1,
					"hex": str(swatches[i]),
					"is_mix": false,
				})

	return base_palette


func _get_palette_entry(palette_idx: int) -> Dictionary:
	for p in _get_effective_palette():
		if int(p["idx"]) == palette_idx:
			return p
	return {}


func _is_palette_locked(palette_idx: int) -> bool:
	if _mode == "free_expression" or not GameState.mixing_enabled:
		return false
	var p := _get_palette_entry(palette_idx)
	if p.is_empty():
		return false
	if not bool(p.get("is_mix", false)):
		return false
	return not GameState.is_canvas_mix_unlocked(_canvas_id, palette_idx)


func _on_mix_unlocked(palette_idx: int) -> void:
	GameState.unlock_canvas_mix(_canvas_id, palette_idx)
	AudioManager.play_swatch_complete()
	IOSBridge.trigger_haptic("success")
	UITheme.trigger_haptic(16, 0.5)
	if _shader_mat != null and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		if _swatch_flash_tween != null and _swatch_flash_tween.is_valid():
			_swatch_flash_tween.kill()
		_shader_mat.set_shader_parameter("swatch_flash_palette_idx", palette_idx)
		_shader_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
		_swatch_flash_tween = create_tween()
		_swatch_flash_tween.tween_method(func(v: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_intensity", v)
		, 0.0, 1.0, 0.16)
		_swatch_flash_tween.tween_method(func(v: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_intensity", v)
		, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_SINE)
		_swatch_flash_tween.tween_callback(func() -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("swatch_flash_palette_idx", -1)
				_shader_mat.set_shader_parameter("swatch_flash_intensity", 0.0)
		)
	for entry in _palette_buttons:
		if int(entry["idx"]) == palette_idx:
			var c_btn: Control = entry["btn"] as Control
			if c_btn != null and is_instance_valid(c_btn) and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
				c_btn.pivot_offset = c_btn.size * 0.5
				c_btn.scale = Vector2(0.94, 0.94)
				var c_tw := c_btn.create_tween()
				c_tw.tween_property(c_btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			break
	_active_palette_idx = palette_idx
	_erase_tool = false
	if _mixing_dish != null:
		_mixing_dish.visible = false
	_update_palette_buttons_in_place()
	_sync_selected_palette_shader()
	_update_edge_cue()


func _get_palette_hex(palette_idx: int) -> String:
	for p in _get_effective_palette():
		if int(p["idx"]) == palette_idx:
			return str(p["hex"])
	return "#E07A5F"


func _get_region_centroid_uv(rid: int) -> Vector2:
	var r: Dictionary = _regions_by_id.get(rid, {})
	if r.is_empty():
		return Vector2(0.5, 0.5)
	var uv: Array = r.get("centroid_uv", [0.5, 0.5])
	return Vector2(float(uv[0]), float(uv[1]))


func _is_swatch_complete(palette_idx: int) -> bool:
	var total := 0
	for r in _regions_list:
		if int(r["target_palette_idx"]) == palette_idx:
			total += 1
			if not _is_region_filled(int(r["id"])):
				return false
	return total > 0


## A finished colour has nothing left to shade, so the picture would look as if no colour
## were chosen: take the first one in the rail that still has shapes.
func _pick_open_color() -> void:
	if _mode != "paint_by_number" or (not _is_palette_locked(_active_palette_idx) and _count_remaining_for_swatch(_active_palette_idx) > 0):
		return
	for p in _palette:
		var idx := int(p["idx"])
		if not _is_palette_locked(idx) and _count_remaining_for_swatch(idx) > 0:
			_active_palette_idx = idx
			return


## The palette changed shape: its size and row spacing settle over the next two frames.
func _show_active_swatch_after_layout() -> void:
	for _i in range(2):
		if not is_inside_tree():
			return
		await get_tree().process_frame
	_show_active_swatch()


## Puts the chosen colour in view at once, after the rail has its size.
func _show_active_swatch() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or _palette_scroll == null or _swatch_peek_home >= 0:
		return
	for entry in _palette_buttons:
		var btn := entry["btn"] as Control
		if int(entry["idx"]) == _active_palette_idx and is_instance_valid(btn) and not _is_swatch_in_view(btn):
			_set_palette_scroll_value(int(round(_get_swatch_target_scroll(btn))))


func _fill_finishes_swatch(rid: int) -> bool:
	if _mode != "paint_by_number":
		return false
	var reg: Dictionary = _regions_by_id.get(rid, {})
	if reg.is_empty():
		return false
	return _is_swatch_complete(int(reg.get("target_palette_idx", -1)))


func _count_remaining_for_swatch(palette_idx: int) -> int:
	var rem := 0
	for r in _regions_list:
		if int(r["target_palette_idx"]) == palette_idx and not _is_region_filled(int(r["id"])):
			rem += 1
	return rem


func _sync_selected_palette_shader() -> void:
	var sel := -1
	if _mode == "paint_by_number" and not _timelapse_active and not _completed_this_session and not _erase_tool and not _is_palette_locked(_active_palette_idx):
		sel = _active_palette_idx
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("selected_palette_idx", sel)
		if sel >= 1:
			var ink := _readable_ink(Color(_get_palette_hex(sel)))
			_shader_mat.set_shader_parameter("hatch_rgb", Vector3(ink.r, ink.g, ink.b))
	if _outlined_rid > 0 and int((_regions_by_id.get(_outlined_rid, {}) as Dictionary).get("target_palette_idx", -1)) != sel:
		_set_outlined_shape(0)
	if _label_overlay != null:
		_label_overlay.set_selected_palette(sel)
	_update_minimap_dots()


func _rebuild_palette_buttons() -> void:
	_palette_buttons.clear()
	for child in _aux_box.get_children():
		_aux_box.remove_child(child)
		child.queue_free()
	for child in _palette_list.get_children():
		_palette_list.remove_child(child)
		child.queue_free()

	var is_phone := UITheme.is_phone_portrait(self)
	var is_side := _side_palette_active
	var tokens := GameState.get_tokens()
	var aux_size := Vector2(0, 44) if is_side else (Vector2(44, 44) if is_phone else (Vector2(72, 34) if _is_compact_layout else Vector2(106, 34)))

	if _is_free_tray_mode():
		var tray_info := _get_active_tray_info()
		var tray_btn := Button.new()
		tray_btn.name = "TrayButton"
		tray_btn.text = "Tray: " + str(tray_info.get("name", "Conservatory")).split(" ")[0]
		tray_btn.tooltip_text = "Cycle unlocked swatch tray (%s)" % str(tray_info.get("name", ""))
		tray_btn.custom_minimum_size = aux_size
		tray_btn.size_flags_horizontal = Control.SIZE_FILL if is_side else Control.SIZE_SHRINK_CENTER
		tray_btn.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(tray_btn, tokens, false, 14)
		if is_phone:
			UITheme.set_button_icon(tray_btn, "mix", tokens, false, true)
		tray_btn.pressed.connect(_cycle_swatch_tray)
		_aux_box.add_child(tray_btn)

	if _mode == "free_expression" and not (party_mode and party_modifiers.has("no_undo")):
		var erase_btn := Button.new()
		erase_btn.name = "EraserButton"
		erase_btn.text = "Eraser"
		erase_btn.tooltip_text = "Eraser"
		erase_btn.custom_minimum_size = aux_size
		erase_btn.size_flags_horizontal = Control.SIZE_FILL if is_side else Control.SIZE_SHRINK_CENTER
		erase_btn.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(erase_btn, tokens, _erase_tool, 14)
		UITheme.set_button_icon(erase_btn, "eraser", tokens, _erase_tool, is_phone)
		erase_btn.pressed.connect(func():
			_erase_tool = not _erase_tool
			_rebuild_palette_buttons()
		)
		_aux_box.add_child(erase_btn)

	_aux_box.visible = _aux_box.get_child_count() > 0
	for ab in _aux_box.get_children():
		_fit_aux_button(ab as Button)

	var effective_pal := _get_effective_palette()
	_palette_list.columns = SidePalette.COLUMNS if is_side else maxi(1, effective_pal.size())
	for p in effective_pal:
		var idx := int(p["idx"])
		var hex := str(p["hex"])
		var is_mix := bool(p.get("is_mix", false))
		var recipe: Variant = p.get("recipe", [1, 2])

		var btn := SwatchButton.new()
		btn.custom_minimum_size = Vector2(54, 54) if is_phone else Vector2(62, 62)
		btn.swatch_idx = idx
		btn.swatch_color = Color(hex)
		btn.symbol_glyph = SYMBOL_GLYPHS[(idx - 1) % 8]
		_palette_list.add_child(btn)

		_palette_buttons.append({
			"slot": btn,
			"btn": btn,
			"idx": idx,
			"hex": hex,
			"is_mix": is_mix,
			"recipe": recipe,
		})

		btn.button_down.connect(_cancel_swatch_peek)
		btn.pressed.connect(func():
			if _is_palette_locked(idx):
				if typeof(recipe) == TYPE_ARRAY and _mixing_dish != null:
					_reset_hud_fade()
					_mixing_dish.visible = true
					_position_mixing_dish()
					_mixing_dish.show_recipe_hint(recipe)
				return
			_active_palette_idx = idx
			_erase_tool = false
			_update_palette_buttons_in_place()
			_sync_selected_palette_shader()
			_update_edge_cue()
			AudioManager.play_swatch_pick()
			IOSBridge.trigger_haptic("selection")
			UITheme.trigger_haptic(8, 0.2)
		)

	_update_palette_buttons_in_place()
	_fit_side_rows()


func _count_total_for_swatch(palette_idx: int) -> int:
	var total := 0
	for r in _regions_list:
		if int(r["target_palette_idx"]) == palette_idx:
			total += 1
	return total


func _update_palette_buttons_in_place() -> void:
	var tokens := GameState.get_tokens()
	var accent_col: Color = tokens.get("accent", Color("#3D5A80"))
	var track_col: Color = Color(0.95, 0.92, 0.88, 0.22) if GameState.night_mode else Color(0.15, 0.13, 0.11, 0.14)
	var badge_bg: Color = tokens.get("text", Color("#241F1A"))
	var badge_fg: Color = tokens.get("surface", Color("#FAF7F2"))

	var totals := {}
	var remains := {}
	if _mode == "paint_by_number":
		for r in _regions_list:
			var tidx := int(r["target_palette_idx"])
			totals[tidx] = int(totals.get(tidx, 0)) + 1
			if not _is_region_filled(int(r["id"])):
				remains[tidx] = int(remains.get(tidx, 0)) + 1

	for entry in _palette_buttons:
		var btn: SwatchButton = entry["btn"] as SwatchButton
		if btn == null:
			continue
		var idx: int = int(entry["idx"])
		var hex: String = str(entry["hex"])
		var locked := _is_palette_locked(idx)
		var total_cnt := int(totals.get(idx, 0))
		var rem_cnt := int(remains.get(idx, 0))
		var complete := (_mode == "paint_by_number" and total_cnt > 0 and rem_cnt == 0)
		var is_selected := (idx == _active_palette_idx and not _erase_tool and not locked)
		var prog := float(total_cnt - rem_cnt) / float(total_cnt) if (_mode == "paint_by_number" and total_cnt > 0) else 0.0

		btn.swatch_idx = idx
		btn.swatch_color = Color(hex)
		btn.progress = prog
		btn.remaining_count = rem_cnt if (_mode == "paint_by_number" and not locked) else 0
		btn.is_selected = is_selected
		btn.is_complete = complete
		btn.is_locked = locked
		btn.show_symbol = GameState.colorblind_symbols
		btn.symbol_glyph = SYMBOL_GLYPHS[(idx - 1) % 8]
		btn.ring_track_color = track_col
		btn.ring_fill_color = accent_col
		btn.badge_bg_color = badge_bg
		btn.badge_text_color = badge_fg
		btn.badge_border_color = badge_fg
		btn.sync()


func _sync_label_overlay() -> void:
	_label_overlay.set_filled_regions(_region_state)
	_update_minimap_dots()


func _restore_lut_from_region_state() -> void:
	_lut_color_img.fill(Color(0, 0, 0, 0))
	for rid in _region_state.keys():
		var rid_i := int(rid)
		if rid_i < 0 or rid_i >= 65536:
			continue
		var st_v: Variant = _region_state[rid]
		if typeof(st_v) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = st_v
		var hex: Variant = st.get("hex", null)
		var tex_id := int(st.get("tex", 0))
		if hex != null:
			var c := Color.from_string(str(hex), Color(0, 0, 0, 0))
			if c.a > 0.0:
				_lut_color_img.set_pixel(rid_i & 0xFF, rid_i >> 8, Color(c.r, c.g, c.b, float(clampi(tex_id, 0, 3) + 1) / 255.0))
	_lut_color_tex.update(_lut_color_img)


func _is_resume_eligible() -> bool:
	if _mode != "paint_by_number" or party_mode or GameState.active_daily_mode:
		return false
	if _ftue_active or _finished_view or _completed_this_session or _timelapse_active:
		return false
	if _regions_list.is_empty() or _count_filled_regions() <= 0:
		return false
	return true


func _forget_swallowed_touches() -> void:
	_swallow_resume_touch_ids.clear()
	_swallow_resume_mouse = false
	_swallow_press_until_release = false


func _is_resume_active() -> bool:
	if _resume_phase == _ResumePhase.WAIT_UNCOVER or _resume_phase == _ResumePhase.WAIT_PAUSE or _resume_phase == _ResumePhase.GLIDING:
		return true
	return _camera != null and _camera.is_resume_gliding()


func _cancel_resume(stop_camera_glide: bool = true) -> void:
	_resume_serial += 1
	_resume_phase = _ResumePhase.NONE
	_resume_pause_timer = 0.0
	_resume_view = {}
	_kept_view = {}
	if stop_camera_glide and _camera != null and _camera.is_resume_gliding():
		_camera.cancel_glide()


## The player stopped the glide. Until they move the picture or paint, the saved spot stays:
## the same touch may be a swipe back out of the painting.
func _stop_resume() -> void:
	var spot := _resume_view.duplicate()
	_cancel_resume(true)
	if not spot.is_empty() and _camera != null:
		_kept_view = spot
		_kept_at = _camera.get_view_state()


func _begin_resume_after_layout() -> void:
	if _camera == null:
		return
	if not _baseline_view_ready:
		_baseline_view = _resume_view.duplicate() if not _resume_view.is_empty() else _camera.get_view_state()
		_baseline_view_ready = true
	if _resume_phase != _ResumePhase.WAIT_LAYOUT:
		return
	if not _is_resume_eligible() or _resume_view.is_empty():
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}
		return
	if _camera.resolve_view_target(_resume_view).is_empty():
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}
		return
	if GameState.reduced_motion:
		_camera.glide_to_view_state(_resume_view, RESUME_GLIDE_SEC, true)
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}
		_baseline_view = _camera.get_view_state()
		return
	_resume_serial += 1
	var serial := _resume_serial
	if TransitionManager.is_busy():
		_resume_phase = _ResumePhase.WAIT_UNCOVER
		await TransitionManager.uncovering
		if not is_inside_tree() or serial != _resume_serial or _resume_phase != _ResumePhase.WAIT_UNCOVER:
			return
	_resume_phase = _ResumePhase.WAIT_PAUSE
	_resume_pause_timer = RESUME_PAUSE_SEC


func _start_resume_glide() -> void:
	if not _is_resume_eligible() or _resume_view.is_empty() or _camera == null:
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}
		return
	if _camera.glide_to_view_state(_resume_view, RESUME_GLIDE_SEC, GameState.reduced_motion):
		if _camera.is_resume_gliding():
			_resume_phase = _ResumePhase.GLIDING
		else:
			_resume_phase = _ResumePhase.NONE
			_resume_view = {}
			_baseline_view = _camera.get_view_state()
	else:
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}


func _tick_resume_view(delta: float) -> void:
	if _resume_phase == _ResumePhase.WAIT_PAUSE:
		_resume_pause_timer -= delta
		if _resume_pause_timer <= 0.0:
			_start_resume_glide()
	elif _resume_phase == _ResumePhase.GLIDING and (_camera == null or not _camera.is_resume_gliding()):
		_resume_phase = _ResumePhase.NONE
		_resume_view = {}
		if _camera != null:
			_baseline_view = _camera.get_view_state()


func _should_save_resume_fields() -> bool:
	return _is_resume_eligible()


func _current_save_view() -> Dictionary:
	if _resume_phase != _ResumePhase.NONE and not _resume_view.is_empty():
		return _resume_view.duplicate()
	if not _resume_loaded_view.is_empty(): # a repair while loading saves before the first layout
		return _resume_loaded_view.duplicate()
	if _camera == null:
		return {}
	var here: Dictionary = _camera.get_view_state()
	if not _kept_view.is_empty() and _views_equal(here, _kept_at):
		return _kept_view.duplicate()
	return here


func _views_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() and b.is_empty():
		return true
	if a.is_empty() or b.is_empty():
		return false
	return absf(float(a.get("zoom", 1.0)) - float(b.get("zoom", 1.0))) < 0.005 \
		and absf(float(a.get("cx", 0.5)) - float(b.get("cx", 0.5))) < 0.001 \
		and absf(float(a.get("cy", 0.5)) - float(b.get("cy", 0.5))) < 0.001


func _build_state_payload(preserve_updated_at: bool = false) -> Dictionary:
	var serialized_regions := {}
	for rid in _region_state.keys():
		serialized_regions[str(rid)] = _region_state[rid]

	var updated_at := _loaded_updated_at_ms if (preserve_updated_at and _loaded_updated_at_ms > 0) else _now_utc_ms()
	var payload := {
		"canvas_id": _canvas_id,
		"mode": _mode,
		"updated_at_ms": updated_at,
		"pipeline_version": int(_meta.get("pipeline_version", 1)),
		"region_count": _regions_list.size(),
		"meta_sig": _meta_sig,
		"region_state": serialized_regions,
		"history": _history,
	}
	if _should_save_resume_fields():
		var save_view := _current_save_view()
		if not save_view.is_empty():
			payload["view"] = save_view
		if _active_palette_idx >= 1:
			payload["last_color"] = _active_palette_idx
	while JSON.stringify(payload).to_utf8_buffer().size() > (MAX_BOSS_SAVE_BYTES if _is_boss() else MAX_SAVE_BYTES) and not _history.is_empty():
		var drop_count := maxi(1, _history.size() / 4)
		_history = _history.slice(drop_count)
		payload["history"] = _history
	return payload


## What is on disk now: only a different spot or color needs another save.
func _note_saved(payload: Dictionary) -> void:
	_paint_dirty_since_load = false
	_loaded_has_save = true
	_baseline_color = _active_palette_idx
	if payload.has("view"):
		_baseline_view = payload["view"]
		_baseline_view_ready = true


func _save_state_on_leave() -> void:
	if party_mode or _canvas_id.is_empty():
		return
	if _mode != "paint_by_number" or GameState.active_daily_mode:
		_save_state(true)
		return
	if _save_dirty or _paint_dirty_since_load or _completion_dirty:
		_save_state(true)
		return
	if not _loaded_has_save or _count_filled_regions() <= 0:
		return
	if _finished_view or _completed_this_session or _ftue_active:
		return
	var cur_view := _current_save_view()
	var view_changed := _baseline_view_ready and not _views_equal(cur_view, _baseline_view)
	var color_changed := _baseline_color > 0 and _active_palette_idx != _baseline_color
	if not view_changed and not color_changed:
		return
	var payload := _build_state_payload(true)
	GameState.save_submission_state(_canvas_id, payload, _mode)
	_baseline_view = cur_view
	_baseline_color = _active_palette_idx


var _save_dirty: bool = false
var _save_debounce_timer: float = 0.0
var _completion_dirty: bool = false


func _flush_completion() -> void:
	if not _completion_dirty:
		return
	_completion_dirty = false
	if _mode != "paint_by_number" or _regions_list.is_empty() or party_mode or GameState.active_daily_mode or _canvas_id.is_empty():
		return
	GameState.set_canvas_completion(_canvas_id, float(_count_filled_regions()) / float(_regions_list.size()))


func _flush_pending_save() -> void:
	if not _save_dirty:
		return
	_save_dirty = false
	_save_debounce_timer = 0.0
	if party_mode or _canvas_id.is_empty():
		return
	var payload := _build_state_payload()
	_loaded_updated_at_ms = int(payload.get("updated_at_ms", _loaded_updated_at_ms))
	GameState.save_submission_state(_canvas_id, payload, _mode)
	_note_saved(payload)
	_flush_completion()


func _save_state(immediate: bool = false) -> void:
	if party_mode or _canvas_id.is_empty():
		return
	if immediate or DisplayServer.get_name() == "headless":
		_save_dirty = false
		_save_debounce_timer = 0.0
		var payload := _build_state_payload()
		_loaded_updated_at_ms = int(payload.get("updated_at_ms", _loaded_updated_at_ms))
		GameState.save_submission_state(_canvas_id, payload, _mode)
		_note_saved(payload)
		_flush_completion()
	else:
		_save_dirty = true
		_save_debounce_timer = SAVE_DEBOUNCE_SEC


func _load_saved_state() -> void:
	_load_saved_state_for_mode(_mode)


func _remove_stale_thumbnail() -> void:
	var thumb_path := "user://thumbs/%s.png" % _canvas_id.validate_filename()
	if FileAccess.file_exists(thumb_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(thumb_path))


func _reconcile_loaded_state(saved: Dictionary, target_mode: String) -> void:
	var saved_pv := int(saved.get("pipeline_version", 0))
	var saved_rc := int(saved.get("region_count", 0))
	var saved_sig := str(saved.get("meta_sig", ""))
	var expected_pv := int(_meta.get("pipeline_version", 1))
	var expected_rc := _regions_list.size()

	var parsed_rs: Dictionary = {}
	var saved_filled_count := 0
	var rs_v: Variant = saved.get("region_state", {})
	if typeof(rs_v) == TYPE_DICTIONARY:
		var rs := rs_v as Dictionary
		for k in rs.keys():
			var rid_i := int(k)
			if rid_i >= 1 and rid_i <= 65535 and typeof(rs[k]) == TYPE_DICTIONARY:
				var entry := (rs[k] as Dictionary).duplicate(true)
				parsed_rs[rid_i] = entry
				if entry.get("hex", null) != null:
					saved_filled_count += 1

	if saved_filled_count == 0:
		return

	var is_match := (
		not _meta_sig.is_empty()
		and saved_pv == expected_pv
		and saved_rc == expected_rc
		and saved_sig == _meta_sig
	)

	if is_match:
		var needs_save := false
		for rid_i in parsed_rs.keys():
			var st: Dictionary = parsed_rs[rid_i]
			if target_mode == "paint_by_number":
				if not _regions_by_id.has(rid_i):
					needs_save = true
					continue
				if st.get("hex", null) != null:
					var expected_hex := _get_palette_hex(int(_regions_by_id[rid_i].get("target_palette_idx", 1)))
					if str(st["hex"]).to_upper() != expected_hex.to_upper():
						st["hex"] = expected_hex
						needs_save = true
			_region_state[rid_i] = st
		var hist_v: Variant = saved.get("history", [])
		if typeof(hist_v) == TYPE_ARRAY:
			for h in (hist_v as Array):
				if typeof(h) == TYPE_DICTIONARY:
					_history.append(h)
			if _history.size() > MAX_HISTORY_ENTRIES:
				_history = _history.slice(_history.size() - MAX_HISTORY_ENTRIES)
		if target_mode == "paint_by_number" and not party_mode and not GameState.active_daily_mode:
			_loaded_has_save = true
			var u_v: Variant = saved.get("updated_at_ms", 0)
			if (typeof(u_v) == TYPE_INT or typeof(u_v) == TYPE_FLOAT) and is_finite(float(u_v)) and float(u_v) > 0.0:
				_loaded_updated_at_ms = int(u_v)
			if _camera != null:
				_resume_loaded_view = _camera.sanitize_view_state(saved.get("view", null))
			var lc_v: Variant = saved.get("last_color", null)
			if typeof(lc_v) == TYPE_INT or typeof(lc_v) == TYPE_FLOAT:
				var lc_f := float(lc_v)
				if is_finite(lc_f) and lc_f >= 1.0 and lc_f <= 1000.0 and lc_f == float(int(lc_f)):
					var lc_i := int(lc_f)
					for p in _palette:
						if int(p.get("idx", -1)) == lc_i:
							_loaded_last_color = lc_i
							_active_palette_idx = lc_i
							break
		if needs_save and target_mode == _mode:
			_save_state(true)
		return

	if target_mode == "paint_by_number":
		var completion_full := GameState.get_canvas_completion(_canvas_id) >= 0.999
		var saved_full := saved_rc > 0 and saved_filled_count >= saved_rc
		var was_completed := completion_full or saved_full
		_remove_stale_thumbnail()
		if was_completed:
			var ts := _now_utc_ms()
			for r in _regions_list:
				var rid_i := int(r["id"])
				_region_state[rid_i] = {
					"hex": _get_palette_hex(int(r.get("target_palette_idx", 1))),
					"tex": 0,
					"ts": ts,
				}
			if not GameState.active_daily_mode and GameState.get_canvas_completion(_canvas_id) < 0.999:
				GameState.set_canvas_completion(_canvas_id, 1.0)
			if target_mode == _mode:
				_save_state(true)
		elif saved_pv == expected_pv and saved_rc == expected_rc:
			for rid_i in parsed_rs.keys():
				var st: Dictionary = parsed_rs[rid_i]
				if st.get("hex", null) != null and _regions_by_id.has(rid_i):
					st["hex"] = _get_palette_hex(int(_regions_by_id[rid_i].get("target_palette_idx", 1)))
					_region_state[rid_i] = st
			if not GameState.active_daily_mode and expected_rc > 0:
				GameState.set_canvas_completion(_canvas_id, float(_count_filled_regions()) / float(expected_rc))
			if target_mode == _mode:
				_save_state(true)
		else:
			if not GameState.active_daily_mode:
				GameState.set_canvas_completion(_canvas_id, 0.0)
			if target_mode == _mode:
				_save_state(true)
	else:
		_remove_stale_thumbnail()
		if target_mode == _mode:
			_save_state(true)


func _load_saved_state_for_mode(target_mode: String) -> void:
	_region_state.clear()
	_history.clear()
	_undo_stack.clear()
	_redo_stack.clear()
	_loaded_has_save = false
	_loaded_updated_at_ms = 0
	_resume_loaded_view = {}
	_loaded_last_color = -1
	_paint_dirty_since_load = false
	if not party_mode:
		var saved := GameState.load_submission_state(_canvas_id, target_mode)
		if not saved.is_empty():
			_reconcile_loaded_state(saved, target_mode)
	_restore_lut_from_region_state()
	_label_overlay.set_display_flags(_mode == "paint_by_number", GameState.colorblind_symbols)


func _on_viewport_resized() -> void:
	_apply_safe_area_insets()
	_update_responsive_layout()
	call_deferred("_position_zoom_pill")
	_refit_after_resize()
	if _mixing_dish != null and _mixing_dish.visible:
		call_deferred("_position_mixing_dish")


# Rotation/resize: wait one frame so containers have laid out (a deferred call read the
# old CanvasAreaSpacer rect and kept the previous orientation's home zoom). A player who
# was at the fitted view gets the new fit; a zoomed-in player keeps their zoom.
func _refit_after_resize() -> void:
	var was_home: bool = _camera != null and not _camera.is_zoomed_in()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_sync_camera_bounds(was_home and not _timelapse_active)


func _apply_safe_area_insets() -> void:
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	if is_phone:
		UITheme.apply_safe_margin(_hud_margin, insets, 8, 4, 8, 8)
	else:
		UITheme.apply_safe_margin(_hud_margin, insets, 12, 8, 12, 12)
	var top_pad := float(insets.get("top", 0.0))
	var right_pad := float(insets.get("right", 0.0))
	var bottom_pad := float(insets.get("bottom", 0.0))
	_resize_studio_menu()
	_place_tip_chip.call_deferred()
	_celebration_banner.offset_top = -158.0 - bottom_pad
	_celebration_banner.offset_bottom = -10.0 - bottom_pad
	_position_zoom_pill()


func _resize_studio_menu() -> void:
	if _studio_menu == null:
		return
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var top_pad := float(insets.get("top", 0.0))
	var right_pad := float(insets.get("right", 0.0))
	var bottom_pad := float(insets.get("bottom", 0.0))
	var vp := size if size.x > 0.0 else get_viewport_rect().size
	_studio_menu.reset_size()
	var menu_h := maxf(120.0, _studio_menu.get_combined_minimum_size().y)
	if is_phone:
		var top_row_node := _left_pill.get_parent() as Control if _left_pill != null else null
		var top_y := (top_row_node.get_global_rect().end.y + 6.0) if (top_row_node != null and top_row_node.get_global_rect().end.y > 0.0) else (60.0 + top_pad)
		var max_h := maxf(160.0, vp.y - top_y - bottom_pad - 20.0)
		var menu_w := minf(268.0, maxf(200.0, vp.x - 20.0))
		_studio_menu.offset_top = top_y
		_studio_menu.offset_bottom = top_y + minf(menu_h, max_h)
		_studio_menu.offset_right = -10.0 - right_pad
		_studio_menu.offset_left = _studio_menu.offset_right - menu_w
	else:
		_studio_menu.offset_top = 64.0 + top_pad
		_studio_menu.offset_bottom = 64.0 + top_pad + menu_h
		_studio_menu.offset_left = -280.0 - right_pad
		_studio_menu.offset_right = -12.0 - right_pad


const FIT_EDGE_PAD := 8.0
const FIT_TOP_ROW_PAD := 8.0
const FIT_PILL_PAD := 12.0


func _get_canvas_visible_rect() -> Rect2:
	if _canvas_area_spacer != null and _canvas_area_spacer.size.x > 0.0 and _canvas_area_spacer.size.y > 0.0:
		return _canvas_area_spacer.get_global_rect()
	var vp := get_viewport_rect().size
	return Rect2(12.0, 64.0, maxf(100.0, vp.x - 24.0), maxf(100.0, vp.y - 168.0))


func _compute_home_fit_rect(
	canvas_size: Vector2,
	viewport_size: Vector2,
	insets: Dictionary,
	rail_top: float,
	top_row_bottom: float,
	left_pill_rect: Rect2,
	right_pill_rect: Rect2,
	center_pill_visible: bool,
	rail_side_rect: Rect2 = Rect2()
) -> Rect2:
	var edge_pad := 4.0 if viewport_size.x < 600.0 else FIT_EDGE_PAD
	var safe_left := float(insets.get("left", 0.0)) + edge_pad
	var safe_right := viewport_size.x - float(insets.get("right", 0.0)) - edge_pad
	var safe_top := float(insets.get("top", 0.0)) + edge_pad
	var safe_bottom := minf(rail_top - edge_pad, viewport_size.y - float(insets.get("bottom", 0.0)) - edge_pad)
	var has_side_rail := rail_side_rect.has_area()
	if has_side_rail:
		var rail_on_right := rail_side_rect.get_center().x >= viewport_size.x * 0.5
		if rail_on_right:
			safe_right = minf(safe_right, rail_side_rect.position.x - edge_pad)
		else:
			safe_left = maxf(safe_left, rail_side_rect.end.x + edge_pad)

	# Candidate A: below TopRow
	var top_a := maxf(safe_top, top_row_bottom + FIT_TOP_ROW_PAD)
	var rect_a := Rect2(safe_left, top_a, maxf(1.0, safe_right - safe_left), maxf(1.0, safe_bottom - top_a))
	var fit_a := minf(rect_a.size.x / maxf(1.0, canvas_size.x), rect_a.size.y / maxf(1.0, canvas_size.y))

	# Candidate B: full-height between corner pills (centered in free area when side rail active)
	if not center_pill_visible and safe_bottom > safe_top:
		var gap_left := maxf(safe_left, (left_pill_rect.end.x + FIT_PILL_PAD) if left_pill_rect.size.x > 0.0 else safe_left)
		var gap_right := minf(safe_right, (right_pill_rect.position.x - FIT_PILL_PAD) if right_pill_rect.size.x > 0.0 else safe_right)
		var free_cx := (safe_left + safe_right) * 0.5 if has_side_rail else viewport_size.x * 0.5
		var sym_half_w := minf(free_cx - gap_left, gap_right - free_cx)
		var best_rect := rect_a
		var best_fit := fit_a
		if sym_half_w > 0.0:
			var rect_b := Rect2(free_cx - sym_half_w, safe_top, sym_half_w * 2.0, safe_bottom - safe_top)
			var fit_b := minf(rect_b.size.x / maxf(1.0, canvas_size.x), rect_b.size.y / maxf(1.0, canvas_size.y))
			if fit_b > best_fit:
				best_fit = fit_b
				best_rect = rect_b
		# With a side palette on the left, the wider RightPill may limit strict symmetry around
		# free_cx while the full-height picture still fits cleanly between LeftPill and RightPill.
		if has_side_rail and gap_right > gap_left:
			var avail_h := safe_bottom - safe_top
			var need_w := minf(gap_right - gap_left, avail_h * (canvas_size.x / maxf(1.0, canvas_size.y)))
			if need_w > 0.0:
				var bx := clampf(free_cx - need_w * 0.5, gap_left, gap_right - need_w)
				var rect_c := Rect2(bx, safe_top, need_w, avail_h)
				var fit_c := minf(rect_c.size.x / maxf(1.0, canvas_size.x), rect_c.size.y / maxf(1.0, canvas_size.y))
				if fit_c > best_fit:
					best_fit = fit_c
					best_rect = rect_c
		return best_rect

	return rect_a


func _get_canvas_home_fit_rect() -> Rect2:
	var vp := get_viewport_rect().size
	if _canvas_area_spacer == null or vp.x <= 0.0 or vp.y <= 0.0:
		return _get_canvas_visible_rect()
	var insets := UITheme.get_safe_insets(self)
	# On the finish the side palette only fades out; its room is already free.
	var rail_vis := _palette_rail != null and _palette_rail.visible and not (_side_palette_active and _completed_this_session)
	var rail_side_rect := Rect2()
	var rail_top := vp.y
	if _side_palette_active and rail_vis:
		if _side_rail_spacer != null and _side_rail_spacer.visible and _side_rail_spacer.size.x > 0.0:
			rail_side_rect = _side_rail_spacer.get_global_rect()
		elif _palette_rail.size.x > 0.0:
			rail_side_rect = _palette_rail.get_global_rect()
	else:
		var rail_rect := _palette_rail.get_global_rect() if rail_vis else Rect2(0.0, vp.y, vp.x, 0.0)
		if (not rail_vis) and _celebration_banner != null and _celebration_banner.visible:
			var b_rect := _celebration_banner.get_global_rect()
			if b_rect.position.y > 0.0:
				rail_rect = b_rect
		if rail_rect.position.y <= 0.0:
			return _get_canvas_visible_rect()
		rail_top = rail_rect.position.y
		if _shows_minimap():
			rail_top -= BossMinimap.H + 12.0
	var top_row_node := _left_pill.get_parent() as Control if _left_pill != null else null
	var top_row_bottom := top_row_node.get_global_rect().end.y if top_row_node != null and top_row_node.visible else 0.0
	var hud_vbox := _hud_margin.get_node_or_null("HUDVBox") as VBoxContainer if _hud_margin != null else null
	if hud_vbox != null:
		var center_row := hud_vbox.get_node_or_null("CenterBannerRow") as Control
		if center_row != null and center_row.visible:
			top_row_bottom = maxf(top_row_bottom, center_row.get_global_rect().end.y)
	var left_rect := _left_pill.get_global_rect() if _left_pill != null and _left_pill.visible else Rect2()
	var right_rect := _right_pill.get_global_rect() if _right_pill != null and _right_pill.visible else Rect2()
	var center_vis := _center_pill != null and _center_pill.visible
	return _compute_home_fit_rect(_canvas_size, vp, insets, rail_top, top_row_bottom, left_rect, right_rect, center_vis, rail_side_rect)


func _sync_camera_bounds(reset_view: bool) -> void:
	if _camera == null or _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0:
		return
	var is_gliding_resume := _resume_phase == _ResumePhase.GLIDING and not _resume_view.is_empty()
	_camera.configure_bounds(_canvas_size, _get_canvas_home_fit_rect(), false if is_gliding_resume else reset_view, 0.0, _shows_minimap())
	if _resume_phase == _ResumePhase.WAIT_LAYOUT:
		_begin_resume_after_layout()
	elif is_gliding_resume:
		if not _camera.glide_to_view_state(_resume_view, RESUME_GLIDE_SEC, false):
			_cancel_resume(true)
			_camera.reset_zoom()
	_update_minimap()


func _is_boss() -> bool:
	return bool(_meta.get("is_boss", false))


## A Grand Canvas on an iPhone: the picture fills the height while it is being painted.
func _shows_minimap() -> bool:
	return _is_boss() and _minimap != null and UITheme.is_phone_portrait(self) and not _completed_this_session and not _finished_view and not _timelapse_active


func _setup_boss(id_map_tex: Texture2D) -> void:
	if not _is_boss():
		return
	_wax_seal.set_wax(BOSS_WAX)
	if _minimap == null:
		_minimap = BossMinimap.new()
		_hud_layer.add_child(_minimap)
		_hud_layer.move_child(_minimap, 0)
		_minimap.look_requested.connect(_on_minimap_look_requested)
		_camera.camera_moved.connect(_update_minimap_view)
	_minimap.setup(id_map_tex, _lut_color_tex)


func _on_minimap_look_requested(uv: Vector2) -> void:
	_cancel_resume(true)
	if _camera != null:
		_camera.look_at_uv(uv)


## Places the strip above the colors and marks what is left of the chosen one.
func _update_minimap() -> void:
	if _minimap == null:
		return
	_minimap.visible = _shows_minimap()
	if not _minimap.visible:
		return
	var insets := UITheme.get_safe_insets(self)
	_minimap.position = Vector2(float(insets.get("left", 0.0)) + 12.0, _palette_rail.get_global_rect().position.y - BossMinimap.H - 9.0)
	_minimap.queue_redraw()
	_update_minimap_view()
	_update_minimap_dots()


func _update_minimap_view() -> void:
	if _minimap != null and _minimap.visible:
		_minimap.show_view(_camera.view_uv())


func _update_minimap_dots() -> void:
	if _minimap == null or not _minimap.visible:
		return
	var places := PackedVector2Array()
	if _mode == "paint_by_number" and not _is_palette_locked(_active_palette_idx):
		for r in _regions_list:
			if int(r["target_palette_idx"]) == _active_palette_idx and not _is_region_filled(int(r["id"])):
				var uv: Array = r.get("centroid_uv", [0.5, 0.5])
				places.append(Vector2(float(uv[0]), float(uv[1])))
	_minimap.show_missing(places, _readable_ink(Color(_get_palette_hex(_active_palette_idx))))


## Between painting and the finished view an iPhone changes how a Grand Canvas is fitted.
func _refit_next_frame() -> void:
	if not (_is_boss() or _side_palette_active) or not is_inside_tree():
		return
	await get_tree().process_frame
	_refit_glide()


## Pixels across for a picture whose shorter side has `short_side` pixels.
func _picture_width(short_side: int) -> int:
	return int(round(short_side * maxf(1.0, _canvas_size.x / maxf(1.0, _canvas_size.y))))


func _position_mixing_dish() -> void:
	if _mixing_dish == null:
		return
	var dish_size := _mixing_dish.get_combined_minimum_size()
	if _side_palette_active:
		var free_rect := _get_canvas_visible_rect()
		var zp_rect := _zoom_pill.get_global_rect() if (_zoom_pill != null and _zoom_pill.visible) else Rect2()
		_mixing_dish.position = SidePalette.mixing_dish_pos(dish_size, free_rect, GameState.palette_on_right, zp_rect)
		return
	var vp := get_viewport_rect().size
	var rail_rect := _palette_rail.get_global_rect()
	var x := clampf((vp.x - dish_size.x) * 0.5, 12.0, maxf(12.0, vp.x - dish_size.x - 12.0))
	var y := maxf(64.0, rail_rect.position.y - dish_size.y - 10.0)
	_mixing_dish.position = Vector2(x, y)


func _ensure_side_rail_spacer() -> void:
	if _side_rail_spacer != null or _main_hbox == null:
		return
	_side_rail_spacer = Control.new()
	_side_rail_spacer.name = "SideRailSpacer"
	_side_rail_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_rail_spacer.visible = false
	_side_rail_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_rail_spacer.size_flags_horizontal = Control.SIZE_SHRINK_END
	_main_hbox.add_child(_side_rail_spacer)


func _sync_side_rail_spacer_visibility() -> void:
	if _side_rail_spacer == null:
		return
	var show_spacer := _side_palette_active and _palette_rail != null and _palette_rail.visible and not _completed_this_session
	if _side_rail_spacer.visible != show_spacer:
		_side_rail_spacer.visible = show_spacer
		if _main_hbox != null:
			_main_hbox.queue_sort()
	if show_spacer:
		_sync_palette_rail_rect.call_deferred()


func _sync_palette_rail_rect() -> void:
	if not is_inside_tree() or not _side_palette_active or _palette_rail == null or _side_rail_spacer == null or not _side_rail_spacer.visible:
		return
	var r := _side_rail_spacer.get_global_rect()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var changed := not r.is_equal_approx(_last_synced_rail_rect)
	_last_synced_rail_rect = r
	_palette_rail.position = r.position
	_palette_rail.size = r.size
	_fit_side_rows()
	if changed:
		_position_zoom_pill()
		if _mixing_dish != null and _mixing_dish.visible:
			_position_mixing_dish()
		if _ftue_sweep_chip != null and _ftue_sweep_chip.visible:
			_place_tip_chip()
		_update_edge_cue()


## The side palette is narrow: a long tray name is shortened instead of widening it.
func _fit_aux_button(btn: Button) -> void:
	if btn == null:
		return
	btn.clip_text = _side_palette_active
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if _side_palette_active else TextServer.OVERRUN_NO_TRIMMING
	if btn.name == "TrayButton" and not UITheme.is_phone_portrait(self):
		var tray := str(_get_active_tray_info().get("name", "Conservatory")).split(" ")[0]
		btn.text = tray if _side_palette_active else "Tray: " + tray


func _fit_side_rows() -> void:
	if not _side_palette_active or _palette_list == null:
		return
	var gap := roundi(SidePalette.row_gap(_palette_scroll.size.y, _palette_buttons.size()))
	if _palette_list.get_theme_constant("v_separation") != gap:
		_palette_list.add_theme_constant_override("v_separation", gap)


func _update_responsive_layout() -> void:
	var is_phone := UITheme.is_phone_portrait(self)
	var compact := size.x < 720.0
	if compact != _is_compact_layout:
		_is_compact_layout = compact
		_refresh_hud_labels()
	var hud_vbox := _hud_margin.get_node_or_null("HUD") as VBoxContainer if _hud_margin != null else null
	var top_row := hud_vbox.get_node_or_null("TopRow") as HBoxContainer if hud_vbox != null else null
	if top_row != null:
		top_row.add_theme_constant_override("separation", 6 if is_phone else 10)
	if _left_pill != null:
		var lm := _left_pill.get_node_or_null("LeftMargin") as MarginContainer
		if lm != null:
			lm.add_theme_constant_override("margin_left", 6 if is_phone else 10)
			lm.add_theme_constant_override("margin_top", 4 if is_phone else 6)
			lm.add_theme_constant_override("margin_right", 6 if is_phone else 12)
			lm.add_theme_constant_override("margin_bottom", 4 if is_phone else 6)
			var lh := lm.get_node_or_null("LeftHBox") as HBoxContainer
			if lh != null:
				lh.add_theme_constant_override("separation", 6 if is_phone else 10)
	if _right_pill != null:
		var rm := _right_pill.get_node_or_null("RightMargin") as MarginContainer
		if rm != null:
			rm.add_theme_constant_override("margin_left", 6 if is_phone else 10)
			rm.add_theme_constant_override("margin_top", 4 if is_phone else 6)
			rm.add_theme_constant_override("margin_right", 6 if is_phone else 10)
			rm.add_theme_constant_override("margin_bottom", 4 if is_phone else 6)
			var rh := rm.get_node_or_null("RightHBox") as HBoxContainer
			if rh != null:
				rh.add_theme_constant_override("separation", 4 if is_phone else 6)
	if _status_label != null:
		_status_label.add_theme_font_size_override("font_size", 13 if is_phone else 15)
	if _center_pill != null and hud_vbox != null and top_row != null:
		var center_row := hud_vbox.get_node_or_null("CenterBannerRow") as CenterContainer
		if is_phone:
			if center_row == null:
				center_row = CenterContainer.new()
				center_row.name = "CenterBannerRow"
				center_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hud_vbox.add_child(center_row)
				hud_vbox.move_child(center_row, top_row.get_index() + 1)
			if _center_pill.get_parent() != center_row:
				_center_pill.get_parent().remove_child(_center_pill)
				center_row.add_child(_center_pill)
			center_row.visible = _center_pill.visible
		else:
			if _center_pill.get_parent() != top_row:
				_center_pill.get_parent().remove_child(_center_pill)
				top_row.add_child(_center_pill)
				var right_spacer := top_row.get_node_or_null("RightSpacer")
				if right_spacer != null:
					top_row.move_child(_center_pill, right_spacer.get_index())
			if center_row != null:
				center_row.visible = false
	_update_hint_button_badge()
	var use_side := SidePalette.should_use_side(self, _is_boss())
	var axis_changed := use_side != _side_palette_active
	if axis_changed:
		_cancel_swatch_peek()
		if _swatch_scroll_tween != null and _swatch_scroll_tween.is_valid():
			_swatch_scroll_tween.kill()
		_last_synced_rail_rect = Rect2()
		if _entrance_tween != null and _entrance_tween.is_valid():
			_entrance_tween.kill()
			for c: Control in [_left_pill, _center_pill, _right_pill, _palette_rail]:
				c.offset_transform_position = Vector2.ZERO
				c.modulate.a = 1.0
		_palette_rail.offset_transform_position = Vector2.ZERO
		for entry in _palette_buttons:
			var sb_ctrl := entry.get("btn") as Control
			if sb_ctrl != null:
				sb_ctrl.offset_transform_position = Vector2.ZERO
	_side_palette_active = use_side
	_ensure_side_rail_spacer()
	if _side_rail_spacer != null:
		_side_rail_spacer.custom_minimum_size = Vector2(SidePalette.rail_width(), 0.0) if use_side else Vector2.ZERO
		_sync_side_rail_spacer_visibility()
	if _main_hbox != null:
		_main_hbox.add_theme_constant_override("separation", int(SidePalette.RAIL_GAP) if use_side else 0)
	var rail_margin := _palette_rail.get_node_or_null("RailMargin") as MarginContainer
	if use_side:
		_palette_rail.top_level = true
		_palette_rail.custom_minimum_size = Vector2(SidePalette.rail_width(), 0.0)
		_palette_rail.size_flags_horizontal = Control.SIZE_SHRINK_END
		_palette_rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if rail_margin != null:
			rail_margin.add_theme_constant_override("margin_left", int(SidePalette.MARGIN_H))
			rail_margin.add_theme_constant_override("margin_right", int(SidePalette.MARGIN_H))
			rail_margin.add_theme_constant_override("margin_top", int(SidePalette.MARGIN_V))
			rail_margin.add_theme_constant_override("margin_bottom", int(SidePalette.MARGIN_V))
		_palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_palette_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		_palette_scroll.size_flags_horizontal = Control.SIZE_FILL
		_palette_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if _palette_list != null:
			_palette_list.columns = SidePalette.COLUMNS
			_palette_list.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
			_palette_list.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
			_palette_list.add_theme_constant_override("h_separation", int(SidePalette.COL_GAP))
	else:
		_palette_rail.top_level = false
		_palette_rail.custom_minimum_size = Vector2(0, 72 if is_phone else 84)
		_palette_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_palette_rail.size_flags_vertical = Control.SIZE_SHRINK_END
		if rail_margin != null:
			rail_margin.add_theme_constant_override("margin_left", 10 if is_phone else 14)
			rail_margin.add_theme_constant_override("margin_right", 10 if is_phone else 14)
			rail_margin.add_theme_constant_override("margin_top", 6 if is_phone else 8)
			rail_margin.add_theme_constant_override("margin_bottom", 6 if is_phone else 8)
		_palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		_palette_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_palette_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_palette_scroll.size_flags_vertical = Control.SIZE_FILL
		if _palette_list != null:
			_palette_list.columns = maxi(1, _palette_list.get_child_count())
			_palette_list.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
			_palette_list.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
			_palette_list.add_theme_constant_override("h_separation", 8 if is_phone else 10)
			_palette_list.add_theme_constant_override("v_separation", 0)
		if axis_changed:
			_palette_scroll.scroll_vertical = 0
			_palette_rail.reset_size()
			if _hud_vbox != null:
				_hud_vbox.queue_sort()
	if _palette_smooth_scroll != null:
		_palette_smooth_scroll.enabled = use_side
	_mix_btn.custom_minimum_size = Vector2(0, 44) if use_side else Vector2.ZERO
	if _aux_box != null:
		var aux_sz := Vector2(0, 44) if use_side else (Vector2(44, 44) if is_phone else (Vector2(72, 34) if _is_compact_layout else Vector2(106, 34)))
		for ab in _aux_box.get_children():
			var ab_ctrl := ab as Control
			if ab_ctrl != null:
				ab_ctrl.custom_minimum_size = aux_sz
				ab_ctrl.size_flags_horizontal = Control.SIZE_FILL if use_side else Control.SIZE_SHRINK_CENTER
			_fit_aux_button(ab as Button)
	for entry in _palette_buttons:
		var sbtn := entry.get("btn") as Control
		if sbtn != null:
			sbtn.custom_minimum_size = Vector2(54, 54) if is_phone else Vector2(62, 62)
			sbtn.queue_redraw()
	if _clear_confirm != null:
		var vp_w := size.x if size.x > 0.0 else get_viewport_rect().size.x
		var cc_w := minf(360.0, maxf(240.0, vp_w - 32.0)) if is_phone else 380.0
		_clear_confirm.offset_left = -cc_w * 0.5
		_clear_confirm.offset_right = cc_w * 0.5
		var cc_margin := _clear_confirm.get_node_or_null("ConfirmMargin") as MarginContainer
		if cc_margin != null:
			var cc_pad := 20 if is_phone else 28
			cc_margin.add_theme_constant_override("margin_left", cc_pad)
			cc_margin.add_theme_constant_override("margin_right", cc_pad)
			cc_margin.add_theme_constant_override("margin_top", 20 if is_phone else 24)
			cc_margin.add_theme_constant_override("margin_bottom", 20 if is_phone else 24)
		for cb in [_cancel_clear_btn, _confirm_clear_btn]:
			if cb != null:
				cb.custom_minimum_size = Vector2(0, 44) if is_phone else Vector2(130, 44)
				cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_phone else Control.SIZE_SHRINK_CENTER
	if _loupe_ctrl != null:
		var lsz := Vector2(124, 124) if is_phone else Vector2(168, 168)
		_loupe_ctrl.size = lsz
		_loupe_ctrl.custom_minimum_size = lsz
	_rail_vbox.vertical = use_side
	_aux_box.vertical = use_side
	_swap_rail_btn.visible = false
	_update_palette_rail_side()
	if axis_changed:
		_show_active_swatch_after_layout()
	if _celebration_banner != null and _celebration_banner.visible:
		call_deferred("_fit_celebration_banner_size")


func _update_palette_rail_side() -> void:
	if _side_palette_active and _side_rail_spacer != null and _main_hbox != null:
		var want_idx := 1 if GameState.palette_on_right else 0
		if _side_rail_spacer.get_index() != want_idx:
			_main_hbox.move_child(_side_rail_spacer, want_idx)
		_main_hbox.queue_sort()
		_sync_palette_rail_rect.call_deferred()
	if _mixing_dish != null and _mixing_dish.visible:
		_position_mixing_dish()
	_position_zoom_pill()
	if _ftue_sweep_chip != null and _ftue_sweep_chip.visible:
		_place_tip_chip.call_deferred()
	_update_edge_cue()


func _on_menu_pressed() -> void:
	_set_studio_menu_open(not _studio_menu.visible)


## The menu grows out of its button.
func _set_studio_menu_open(open: bool) -> void:
	if open:
		_reset_hud_fade()
		_stop_resume()
		_resize_studio_menu()
		_studio_menu.offset_transform_pivot_ratio = Vector2(0.92, 0.0)
		Modal.show_panel(null, _studio_menu, 0.0, 0.86, 0.16)
		_studio_menu.offset_transform_pivot_ratio = Vector2(0.92, 0.0)
	elif _studio_menu.visible:
		Modal.hide_panel(null, _studio_menu, 0.0, 0.94)
		_studio_menu.offset_transform_pivot_ratio = Vector2(0.92, 0.0)


func _on_mix_btn_pressed() -> void:
	if _mixing_dish == null:
		return
	_mixing_dish.visible = not _mixing_dish.visible
	if _mixing_dish.visible:
		_reset_hud_fade()
		_stop_resume()
		_position_mixing_dish()


func _on_clear_requested() -> void:
	_reset_hud_fade()
	_set_studio_menu_open(false)
	if _timelapse_active or (party_mode and party_modifiers.has("no_undo")):
		return
	_show_clear_scrim()
	Modal.show_panel(_clear_scrim, _clear_confirm)


func _close_clear_confirm() -> void:
	Modal.hide_panel(_clear_scrim, _clear_confirm)


## Dims and blocks the HUD while "Start Fresh?" is open; a tap outside cancels.
func _show_clear_scrim() -> void:
	if _clear_scrim == null:
		_clear_scrim = ColorRect.new()
		_clear_scrim.name = "ClearScrim"
		_clear_scrim.color = Modal.SCRIM_COLOR
		_clear_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		Modal.on_tap_outside(_clear_scrim, _clear_confirm, _close_clear_confirm)
		_clear_confirm.get_parent().add_child(_clear_scrim)
		_clear_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clear_scrim.get_parent().move_child(_clear_scrim, -1)
	_clear_confirm.get_parent().move_child(_clear_confirm, -1)


func _refresh_hud_labels() -> void:
	_mode_btn.text = "Mode: Paint-by-Number" if _mode == "paint_by_number" else "Mode: Free Expression"
	_hint_btn.visible = _mode == "paint_by_number" and not _finished_view
	_mix_btn.visible = GameState.mixing_enabled and _has_mix_swatches and _mode == "paint_by_number"
	_night_btn.text = "Night Mode"
	_symbols_btn.text = "Color Symbols"
	_mute_btn.text = "Painting Sounds"
	for row: Array in [[_night_btn, GameState.night_mode], [_symbols_btn, GameState.colorblind_symbols], [_mute_btn, not GameState.muted and GameState.sound_volume > 0]]:
		var knob := (row[0] as Button).get_node_or_null("Switch") as SwitchKnob
		if knob == null:
			knob = SwitchKnob.on_row(row[0])
			knob.set_on(row[1], false)
		knob.set_tokens(GameState.get_tokens())
		knob.set_on(row[1])
	_undo_btn.disabled = _undo_stack.is_empty() or (party_mode and party_modifiers.has("no_undo"))
	_redo_btn.disabled = _redo_stack.is_empty() or (party_mode and party_modifiers.has("no_undo"))
	_timelapse_btn.disabled = _history.is_empty() or _timelapse_active
	var filled_count := _count_filled_regions()
	_clear_btn.disabled = filled_count == 0 or _timelapse_active or (party_mode and party_modifiers.has("no_undo"))
	var total_count := _regions_list.size()
	_status_label.text = "%d / %d" % [filled_count, total_count]
	if _submit_daily_btn != null:
		var min_req := ceili(float(total_count) * 0.5)
		var can_submit := filled_count >= min_req and total_count > 0
		_submit_daily_btn.disabled = not can_submit
		_submit_daily_btn.text = "Submit to Daily Battle" if can_submit else "Daily: %d/%d (50%%)" % [filled_count, min_req]


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	if _hud_layer != null:
		for child in _hud_layer.get_children():
			if child is Control:
				UITheme.apply_global_theme(child as Control, tokens)
	_bg_rect.color = tokens["bg"]
	if _daily_theme_label != null:
		_daily_theme_label.add_theme_color_override("font_color", tokens["text"])
	if _party_banner_label != null:
		_party_banner_label.add_theme_color_override("font_color", tokens["text"])
	_status_label.add_theme_color_override("font_color", tokens["text"])
	UITheme.apply_serif_title(_confirm_title, 24)
	_confirm_title.add_theme_color_override("font_color", tokens["text"])
	_confirm_body.add_theme_color_override("font_color", tokens["text_muted"])
	UITheme.apply_serif_title(_completion_title_label, 28)
	_completion_title_label.add_theme_color_override("font_color", tokens["text"])
	if _pack_progress_label != null:
		_pack_progress_label.add_theme_color_override("font_color", tokens["text_muted"])
		_pack_progress_label.add_theme_font_size_override("font_size", 12)

	_left_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 24))
	_center_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 24))
	_right_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 24))
	_studio_menu.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 18))
	var confirm_style := UITheme.make_paper_card(tokens, 20)
	confirm_style.shadow_size = 18
	confirm_style.shadow_color = Color(0.0, 0.0, 0.0, 0.16)
	confirm_style.shadow_offset = Vector2(0, 8)
	_clear_confirm.add_theme_stylebox_override("panel", confirm_style)
	_palette_rail.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	_ftue_sweep_chip.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))
	_ftue_chip_label.add_theme_color_override("font_color", tokens["text"])
	UITheme.apply_pill_button(_tip_dismiss_btn, tokens, false, 22)
	_celebration_banner.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 28))

	for btn in [_back_btn, _undo_btn, _redo_btn, _hint_btn, _menu_btn, _swap_rail_btn, _mix_btn, _cancel_clear_btn]:
		UITheme.apply_pill_button(btn, tokens, false, 16)
	var menu_btn_icons := {
		_mode_btn: "swap",
		_zoom_reset_btn: "fit",
		_timelapse_btn: "replay",
		_night_btn: "moon",
		_symbols_btn: "symbols",
		_mute_btn: "speaker",
	}
	for mbtn in menu_btn_icons.keys():
		var b := mbtn as Button
		if b != null:
			UITheme.apply_pill_button(b, tokens, false, 12)
			UITheme.set_button_icon(b, str(menu_btn_icons[mbtn]), tokens, false, false)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("h_separation", 10)
	if _test_fill_btn != null:
		UITheme.apply_pill_button(_test_fill_btn, tokens, false, 12)
		_test_fill_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if _favorite_btn != null:
		UITheme.apply_pill_button(_favorite_btn, tokens, false, 12)
		_favorite_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_favorite_btn.add_theme_constant_override("h_separation", 10)
		var sb := _favorite_btn.get_theme_stylebox("normal")
		if _favorite_glyph != null:
			var left := sb.get_margin(SIDE_LEFT) if sb != null else 12.0
			_favorite_glyph.position = Vector2(left, (_favorite_btn.size.y - _favorite_glyph.size.y) * 0.5).round()
	_refresh_favorite_controls()
	UITheme.apply_danger_button(_clear_btn, tokens, 12, "clear")
	_clear_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_clear_btn.add_theme_constant_override("h_separation", 10)
	var menu_border: Color = tokens.get("border", Color(0.5, 0.45, 0.4))
	var menu_sep_style := StyleBoxLine.new()
	menu_sep_style.color = Color(menu_border.r, menu_border.g, menu_border.b, 0.12)
	menu_sep_style.thickness = 1
	var menu_vbox := _studio_menu.get_node_or_null("MenuMargin/MenuVBox")
	if menu_vbox != null:
		for child in menu_vbox.get_children():
			if child is HSeparator:
				(child as HSeparator).add_theme_stylebox_override("separator", menu_sep_style)
	_resize_studio_menu()
	if _zoom_pill != null:
		_zoom_pill.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 24))
		for zbtn in [_zoom_out_btn, _zoom_fit_btn, _zoom_in_btn]:
			if zbtn != null:
				UITheme.apply_pill_button(zbtn, tokens, false, 18)
	if _edge_cue_btn != null:
		_edge_cue_btn.restyle(tokens)
	UITheme.set_button_icon(_back_btn, "back", tokens, false, true)
	_back_btn.tooltip_text = "Back to Atlas"
	UITheme.set_button_icon(_undo_btn, "undo", tokens, false, true)
	_undo_btn.tooltip_text = "Undo"
	UITheme.set_button_icon(_redo_btn, "redo", tokens, false, true)
	_redo_btn.tooltip_text = "Redo"
	UITheme.set_button_icon(_hint_btn, "hint", tokens, false, false)
	_update_hint_button_badge()
	UITheme.set_button_icon(_menu_btn, "menu", tokens, false, true)
	_menu_btn.tooltip_text = "Studio Menu"
	UITheme.set_button_icon(_swap_rail_btn, "swap", tokens, false, true)
	_swap_rail_btn.tooltip_text = "Swap Palette Side"
	UITheme.set_button_icon(_mix_btn, "mix", tokens, false, false)
	_mix_btn.text = "Mix"
	_clear_btn.text = "Clear Canvas"
	if _aux_box.get_child_count() > 0:
		_rebuild_palette_buttons()
	UITheme.apply_pill_button(_confirm_clear_btn, tokens, true, 18)
	var confirm_clear_bg := StyleBoxFlat.new()
	confirm_clear_bg.bg_color = Color("#C25442")
	confirm_clear_bg.corner_radius_top_left = 18
	confirm_clear_bg.corner_radius_top_right = 18
	confirm_clear_bg.corner_radius_bottom_left = 18
	confirm_clear_bg.corner_radius_bottom_right = 18
	_confirm_clear_btn.add_theme_stylebox_override("normal", confirm_clear_bg)
	var confirm_clear_hover := confirm_clear_bg.duplicate() as StyleBoxFlat
	confirm_clear_hover.bg_color = Color("#AD4635")
	_confirm_clear_btn.add_theme_stylebox_override("hover", confirm_clear_hover)
	_confirm_clear_btn.add_theme_stylebox_override("pressed", confirm_clear_hover)
	UITheme.apply_pill_button(_return_atlas_btn, tokens, true, 24)
	UITheme.apply_pill_button(_next_canvas_btn, tokens, true, 24)
	UITheme.apply_pill_button(_stamp_seal_btn, tokens, true, 24)
	for tool: Button in _finish_icons_row.get_children():
		_style_finish_tool(tool, tool == _soften_lines_btn and _soften_lines and not _has_art_color)
	_coin_chip.setup(_coin_chip._amount, tokens)
	if _submit_daily_btn != null:
		UITheme.apply_pill_button(_submit_daily_btn, tokens, true, 16)
	if _submit_party_btn != null:
		UITheme.apply_pill_button(_submit_party_btn, tokens, true, 16)

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("paper_base_rgb", GameState.get_paper_base_rgb())
	if _minimap != null:
		_minimap.apply_theme()
		_update_minimap()
	if _mixing_dish != null:
		_mixing_dish.apply_theme(tokens)
	_update_palette_buttons_in_place()


func _spawn_pigment_sparkles(world_pos: Vector2, fill_color: Color, rich: bool = false) -> void:
	if GameState.reduced_motion or _timelapse_active:
		return
	if _canvas_sprite == null or _canvas_sprite.get_parent() == null:
		return
	var p := CPUParticles2D.new()
	p.position = world_pos
	p.one_shot = true
	p.emitting = true
	p.amount = 10 if rich else 6
	p.lifetime = 0.50 if rich else 0.42
	p.explosiveness = 0.92
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	# World-space particles: divide by zoom so they stay 3.5-6.5 pt on screen at any zoom.
	var k := 1.0 / maxf(_camera.zoom.x if _camera != null else 1.0, 0.2)
	p.initial_velocity_min = 45.0 * k
	p.initial_velocity_max = (150.0 if rich else 120.0) * k
	if rich:
		_spawn_chalk_ring(get_viewport().get_canvas_transform() * world_pos, Color("#E0A93B").lerp(fill_color, 0.25))
	PaintParticles.style(p, PaintParticles.drop_texture(), 3.5, 6.5, k)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.color = fill_color.lightened(0.2)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = ramp
	_canvas_sprite.get_parent().add_child(p)
	get_tree().create_timer(0.6).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func _spawn_completion_confetti() -> void:
	if GameState.reduced_motion or _hud_layer == null:
		return
	AudioManager.play_confetti()
	var confetti_colors := [
		Color("#E9C46A"),
		Color("#81B29A"),
		Color("#E07A5F"),
		Color("#6B9AC4"),
	]
	# Screen space (HUD layer), thrown inward from both lower corners of the picture area.
	var vis := _get_canvas_visible_rect()
	var reach := clampf(vis.size.y * 1.15, 420.0, 900.0)
	for i in range(8):
		var left := i < 4
		var p := CPUParticles2D.new()
		p.name = "CompletionConfetti"
		p.position = Vector2(vis.position.x if left else vis.end.x, vis.end.y)
		p.direction = Vector2(0.42 if left else -0.42, -1.0).normalized()
		p.spread = 17.0
		p.one_shot = true
		p.emitting = true
		p.amount = 11
		p.lifetime = 2.2
		p.explosiveness = 0.86
		p.gravity = Vector2(0.0, 420.0)
		p.initial_velocity_min = reach * 0.75
		p.initial_velocity_max = reach * 1.30
		p.damping_min = 60.0
		p.damping_max = 190.0
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -180.0
		p.angular_velocity_max = 180.0
		PaintParticles.style(p, PaintParticles.petal_texture(i), 9.0, 16.0)
		p.color = confetti_colors[i % confetti_colors.size()]
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
		ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		ramp.add_point(0.72, Color(1.0, 1.0, 1.0, 0.95))
		p.color_ramp = ramp
		_hud_layer.add_child(p)
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(p):
				p.queue_free()
		)


func _spawn_chalk_ring(screen_pos: Vector2, col: Color) -> void:
	if _hud_layer == null or DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		return
	var ring := _ChalkRingControl.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.ring_color = col
	ring.size = Vector2(64.0, 64.0)
	ring.position = screen_pos - Vector2(32.0, 32.0)
	_hud_layer.add_child(ring)
	var tw := ring.create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_method(func(p: float) -> void:
		if is_instance_valid(ring):
			ring.progress = p
			ring.queue_redraw()
	, 0.0, 1.0, 0.26)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ring):
			ring.queue_free()
	)


func _nudge_palette_swatch(target_idx: int) -> void:
	for entry in _palette_buttons:
		if int(entry["idx"]) == target_idx:
			var btn: Button = entry["btn"]
			if btn == null or not is_instance_valid(btn):
				return
			var peeking := not _is_swatch_in_view(btn)
			if peeking or _swatch_peek_home >= 0:
				_peek_swatch(btn)
			if DisplayServer.get_name() == "headless":
				return
			if btn.has_meta("_nudge_tween"):
				var prev: Variant = btn.get_meta("_nudge_tween")
				if prev is Tween and (prev as Tween).is_valid():
					(prev as Tween).kill()
			btn.scale = Vector2.ONE
			btn.modulate = Color.WHITE
			btn.pivot_offset = btn.size * 0.5
			var tw := btn.create_tween()
			btn.set_meta("_nudge_tween", tw)
			if peeking and not GameState.reduced_motion:
				tw.tween_interval(0.2)
			if GameState.reduced_motion:
				tw.tween_property(btn, "modulate", Color(1.0, 0.88, 0.80, 1.0), 0.11).set_trans(Tween.TRANS_SINE)
				tw.tween_property(btn, "modulate", Color.WHITE, 0.11).set_trans(Tween.TRANS_SINE)
			else:
				tw.tween_property(btn, "scale", Vector2(1.10, 1.10), 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(btn, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			return


func _setup_edge_cue() -> void:
	if _hud_layer == null:
		return
	_edge_cue_btn = EdgeCue.new()
	_edge_cue_btn.visible = false
	_edge_cue_btn.restyle(GameState.get_tokens())
	_edge_cue_btn.pressed.connect(_on_edge_cue_pressed)
	_hud_layer.add_child(_edge_cue_btn)


func _setup_loupe() -> void:
	if _hud_layer == null:
		return
	_loupe_ctrl = ColorRect.new()
	_loupe_ctrl.name = "MagnifyingLoupe"
	_loupe_ctrl.size = Vector2(168, 168)
	_loupe_ctrl.custom_minimum_size = Vector2(168, 168)
	_loupe_ctrl.visible = false
	_loupe_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := load("res://shaders/loupe.gdshader") as Shader
	if shader != null:
		_loupe_mat = ShaderMaterial.new()
		_loupe_mat.shader = shader
		_loupe_ctrl.material = _loupe_mat
	_hud_layer.add_child(_loupe_ctrl)


func _update_loupe(screen_pos: Vector2, active: bool) -> void:
	if _loupe_ctrl == null:
		return
	if not active or _timelapse_active or _completed_this_session or not GameState.magnifying_loupe_enabled or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		_loupe_ctrl.visible = false
		return
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		_loupe_ctrl.visible = false
		return
	var is_phone := UITheme.is_phone_portrait(self)
	var insets := UITheme.get_safe_insets(self)
	var pad_l := 8.0 + float(insets.get("left", 0.0))
	var pad_r := 8.0 + float(insets.get("right", 0.0))
	var pad_t := 8.0 + float(insets.get("top", 0.0))
	var pad_b := 8.0 + float(insets.get("bottom", 0.0))
	var loupe_sz := _loupe_ctrl.size
	var lift := 96.0 if is_phone else 124.0
	var pos_x := clampf(screen_pos.x - loupe_sz.x * 0.5, pad_l, maxf(pad_l, vp_size.x - loupe_sz.x - pad_r))
	var pos_y := clampf(screen_pos.y - lift - loupe_sz.y * 0.5, pad_t, maxf(pad_t, vp_size.y - loupe_sz.y - pad_b))
	_loupe_ctrl.position = Vector2(pos_x, pos_y)
	if _loupe_mat != null:
		_loupe_mat.set_shader_parameter("focus_uv", screen_pos / vp_size)
		_loupe_mat.set_shader_parameter("viewport_size", vp_size)
		_loupe_mat.set_shader_parameter("loupe_diameter", loupe_sz.x)
	_loupe_ctrl.visible = true


func _hide_edge_cue() -> void:
	if _edge_cue_breath_tween != null and _edge_cue_breath_tween.is_valid():
		_edge_cue_breath_tween.kill()
		_edge_cue_breath_tween = null
	if _edge_cue_btn != null:
		_edge_cue_btn.visible = false


func _on_edge_cue_pressed() -> void:
	if _camera == null or _edge_cue_target_wp == Vector2.ZERO:
		_hide_edge_cue()
		return
	if not _is_edge_cue_free() and not GameState.consume_hint():
		_hide_edge_cue()
		return
	_cancel_resume(true)
	_camera.focus_on_world_point(_edge_cue_target_wp, maxf(_camera.zoom.x, _camera.get_focus_zoom()))
	_hide_edge_cue()
	_update_hint_button_badge()


func _is_edge_cue_free() -> bool:
	return _is_free_ftue_hints() or not _last_shapes().is_empty()


func _update_edge_cue() -> void:
	if _edge_cue_btn == null:
		return
	if _mode != "paint_by_number" or _camera == null or _camera.is_gliding() or not _camera.can_pan() or _completed_this_session or _celebration_banner.visible or _timelapse_active or _is_palette_locked(_active_palette_idx) or (GameState.get_total_hints_remaining() <= 0 and not _is_edge_cue_free()):
		_hide_edge_cue()
		return
	var vis_rect := _get_canvas_home_fit_rect() if _camera.fills_height() else _get_canvas_visible_rect()
	var xform := get_viewport().get_canvas_transform()
	var vis_center := vis_rect.get_center()
	var closest_dist := INF
	var closest_wp := Vector2.ZERO
	var closest_screen := Vector2.ZERO
	var has_unfilled := false

	for r in _regions_list:
		var rid := int(r["id"])
		if _is_region_filled(rid):
			continue
		if int(r["target_palette_idx"]) != _active_palette_idx:
			continue
		has_unfilled = true
		var uv: Array = r.get("centroid_uv", [0.5, 0.5])
		var wp := Vector2(float(uv[0]) * _canvas_size.x, float(uv[1]) * _canvas_size.y)
		var sp := xform * wp
		if vis_rect.has_point(sp):
			_hide_edge_cue()
			return
		# A shape whose centroid is off screen can still be partly visible: no cue then.
		var bb: Variant = r.get("bbox_uv", null)
		if typeof(bb) == TYPE_ARRAY and (bb as Array).size() >= 4:
			var b0 := xform * Vector2(float(bb[0]) * _canvas_size.x, float(bb[1]) * _canvas_size.y)
			var b1 := xform * Vector2(float(bb[2]) * _canvas_size.x, float(bb[3]) * _canvas_size.y)
			if Rect2(b0, b1 - b0).abs().intersects(vis_rect):
				_hide_edge_cue()
				return
		var d := sp.distance_to(vis_center)
		if d < closest_dist:
			closest_dist = d
			closest_wp = wp
			closest_screen = sp

	if not has_unfilled:
		_hide_edge_cue()
		return

	_edge_cue_target_wp = closest_wp
	var delta := closest_screen - vis_center
	var nx := absf(delta.x) / maxf(1.0, vis_rect.size.x * 0.5)
	var ny := absf(delta.y) / maxf(1.0, vis_rect.size.y * 0.5)
	var dir := Vector2(signf(delta.x), 0.0) if nx >= ny else Vector2(0.0, signf(delta.y))
	# Jumping there spends a hint, so the pill shows the price (free for the last shapes).
	_edge_cue_btn.point(dir, Color(_get_palette_hex(_active_palette_idx)), _is_edge_cue_free())
	var btn_sz := _edge_cue_btn.get_combined_minimum_size()
	var pad := 10.0 if UITheme.is_phone_portrait(self) else 14.0
	var pos := Vector2.ZERO
	if nx >= ny:
		if delta.x >= 0.0:
			pos.x = vis_rect.end.x - btn_sz.x - pad
		else:
			pos.x = vis_rect.position.x + pad
		pos.y = clampf(closest_screen.y - btn_sz.y * 0.5, vis_rect.position.y + pad, vis_rect.end.y - btn_sz.y - pad)
	else:
		if delta.y >= 0.0:
			pos.y = vis_rect.end.y - btn_sz.y - pad
		else:
			pos.y = vis_rect.position.y + pad
		pos.x = clampf(closest_screen.x - btn_sz.x * 0.5, vis_rect.position.x + pad, vis_rect.end.x - btn_sz.x - pad)

	if _zoom_pill != null and _zoom_pill.visible:
		var zp_rect := _zoom_pill.get_global_rect().grow(8.0)
		if Rect2(pos, btn_sz).intersects(zp_rect):
			pos.y = maxf(vis_rect.position.y + pad, zp_rect.position.y - btn_sz.y - 10.0)

	_edge_cue_btn.position = pos
	if not _edge_cue_btn.visible:
		_edge_cue_btn.visible = true
		_edge_cue_btn.modulate.a = 1.0
		if DisplayServer.get_name() != "headless":
			_edge_cue_btn.modulate.a = 0.0
			_edge_cue_breath_tween = _edge_cue_btn.create_tween()
			_edge_cue_breath_tween.tween_property(_edge_cue_btn, "modulate:a", 1.0, 0.12 if GameState.reduced_motion else 0.2)


func _play_atmospheric_sweep(tint: Color) -> void:
	if _hud_layer == null or DisplayServer.get_name() == "headless":
		return
	var band := ColorRect.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := get_viewport_rect().size
	_hud_layer.add_child(band)
	if GameState.reduced_motion:
		band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		band.color = Color(tint.r, tint.g, tint.b, 0.0)
		var tw := band.create_tween()
		tw.tween_property(band, "color:a", 0.14, 0.09).set_trans(Tween.TRANS_SINE)
		tw.tween_property(band, "color:a", 0.0, 0.09).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_instance_valid(band):
				band.queue_free()
		)
	else:
		var band_w := maxf(180.0, vp.x * 0.35)
		band.size = Vector2(band_w, vp.y)
		band.position = Vector2(-band_w, 0.0)
		band.color = Color(tint.r, tint.g, tint.b, 0.16)
		var tw := band.create_tween()
		tw.set_parallel(true)
		tw.tween_property(band, "position:x", vp.x, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(band, "modulate:a", 0.0, 0.20).set_delay(0.25).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(band):
				band.queue_free()
		)
