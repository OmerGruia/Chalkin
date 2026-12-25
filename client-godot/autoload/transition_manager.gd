extends Node

## The curtain (or the splash) starts to open: the new screen is about to be seen.
signal uncovering

const WASH_IN_SEC := 0.30
const WASH_OUT_SEC := 0.36
## How long the paper stays once it covers the page. Going back does not wait at all.
const MIN_DISPLAY_SEC := 0.25
const PLANT_AFTER_MS := 350
## The launch screen shows a 512 px square in the middle; the drawing is this part of it.
const LOGO_CROP := Rect2(166, 144, 184, 184)
const LAUNCH_SQUARE := Vector2(512, 512)
const LAUNCH_PAPER := Color(0.960784, 0.941176, 0.901961, 1.0)
const LAUNCH_SPLASH_SEC := 0.80

var _layer: CanvasLayer
var _curtain: ColorRect
var _mat: ShaderMaterial
var _loading_overlay: MarginContainer
var _loading_title_lbl: Label
var _loading_anim: LoadingCanvasAnim = null
var _startup_overlay: Control = null
var _startup_group: CanvasGroup = null
var _startup_content: Control = null
var _startup_bg: ColorRect = null
var _startup_logo: TextureRect = null
var _startup_meta_vbox: VBoxContainer = null
var _startup_title_lbl: Label = null
var _startup_sub_lbl: Label = null
var _startup_progress_bar: ProgressBar = null
var _startup_status_lbl: Label = null
var _startup_target_progress: float = 0.0
var _startup_bar_tween: Tween = null
var _download_fade_tween: Tween = null
var _busy_tween: Tween = null
var _download_overlay_gen: int = 0
var _download_cancel_btn: Button = null
var _download_cancel_cb: Callable = Callable()
var _logo_glide: float = 1.0
var _download_active: bool = false
var _download_retry_btn: Button = null
var _download_retry_cb: Callable = Callable()
var _startup_active: bool = false
var _is_transitioning: bool = false
var _busy_active: bool = false
var _launch_splash_shown: bool = false
# A scene asked for while the launch splash is up (the first painting of a new player).
var _scene_after_splash: String = ""


## Whether a curtain, the splash or a download covers the screen.
func is_busy() -> bool:
	return _is_transitioning or _startup_active or _busy_active


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)

	_curtain = ColorRect.new()
	_curtain.name = "InkWashCurtain"
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false

	var sh := load("res://shaders/ink_wash_transition.gdshader") as Shader
	if sh != null:
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_mat.set_shader_parameter("paper_grain_tex", GameState.get_paper_grain_texture())
		_mat.set_shader_parameter("progress", 0.0)
		_curtain.material = _mat

	_layer.add_child(_curtain)
	_build_loading_overlay()
	_build_startup_overlay()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)


func _on_viewport_size_changed() -> void:
	if _startup_active and get_viewport() != null:
		_layout_startup_content(get_viewport().get_visible_rect().size)


func _build_loading_overlay() -> void:
	_loading_overlay = MarginContainer.new()
	_loading_overlay.name = "CeremonialLoadingOverlay"
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.visible = false
	_loading_overlay.modulate.a = 0.0
	_loading_overlay.add_theme_constant_override("margin_left", 40)
	_loading_overlay.add_theme_constant_override("margin_right", 40)
	_loading_overlay.add_theme_constant_override("margin_top", 48)
	_loading_overlay.add_theme_constant_override("margin_bottom", 48)
	_layer.add_child(_loading_overlay)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 24)
	_loading_overlay.add_child(vbox)

	_loading_title_lbl = Label.new()
	_loading_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(_loading_title_lbl, 38)
	vbox.add_child(_loading_title_lbl)

	_loading_anim = LoadingCanvasAnim.new()
	_loading_anim.custom_minimum_size = Vector2(260, 152)
	_loading_anim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loading_anim.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_loading_anim)


func _build_startup_overlay() -> void:
	_startup_overlay = Control.new()
	_startup_overlay.name = "StartupLoadingOverlay"
	_startup_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_startup_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_startup_overlay.visible = false
	_layer.add_child(_startup_overlay)

	_startup_group = CanvasGroup.new()
	_startup_group.name = "StartupCanvasGroup"
	_startup_overlay.add_child(_startup_group)

	_startup_content = Control.new()
	_startup_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_group.add_child(_startup_content)

	_startup_bg = ColorRect.new()
	_startup_bg.color = Color(0.960784, 0.941176, 0.901961, 1.0)
	_startup_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_content.add_child(_startup_bg)

	_startup_logo = TextureRect.new()
	_startup_logo.texture = load("res://assets/splash/launch_logo.png")
	_startup_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_startup_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_startup_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_content.add_child(_startup_logo)

	_startup_meta_vbox = VBoxContainer.new()
	_startup_meta_vbox.name = "StartupProgressStack"
	_startup_meta_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_meta_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_startup_meta_vbox.add_theme_constant_override("separation", 10)
	_startup_meta_vbox.modulate.a = 0.0
	_startup_content.add_child(_startup_meta_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "Chalkin"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_serif_title(title_lbl, 34)
	title_lbl.add_theme_color_override("font_color", Color("#2B241E"))
	_startup_meta_vbox.add_child(title_lbl)
	_startup_title_lbl = title_lbl

	var sub_lbl := Label.new()
	sub_lbl.text = "WATERCOLOR STUDIO"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color("#7D7266"))
	_startup_meta_vbox.add_child(sub_lbl)
	_startup_sub_lbl = sub_lbl

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_meta_vbox.add_child(spacer)

	_startup_progress_bar = ProgressBar.new()
	_startup_progress_bar.name = "StartupProgressBar"
	_startup_progress_bar.min_value = 0.0
	_startup_progress_bar.max_value = 100.0
	_startup_progress_bar.value = 0.0
	_startup_progress_bar.show_percentage = false
	_startup_progress_bar.custom_minimum_size = Vector2(0, 8)
	_startup_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_startup_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color("#E5DDD0")
	bg_sb.set_corner_radius_all(4)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#5B8A78")
	fill_sb.set_corner_radius_all(4)
	_startup_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_startup_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	_startup_meta_vbox.add_child(_startup_progress_bar)

	_startup_status_lbl = Label.new()
	_startup_status_lbl.name = "StartupStatusLabel"
	_startup_status_lbl.text = "Opening studio..."
	_startup_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_startup_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_startup_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_startup_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_startup_status_lbl.add_theme_font_size_override("font_size", 13)
	_startup_status_lbl.add_theme_color_override("font_color", Color("#7D7266"))
	_startup_meta_vbox.add_child(_startup_status_lbl)

	_download_retry_btn = Button.new()
	_download_retry_btn.name = "DownloadRetryButton"
	_download_retry_btn.text = "Try Again"
	_download_retry_btn.custom_minimum_size = Vector2(180, 48)
	_download_retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_download_retry_btn.focus_mode = Control.FOCUS_NONE
	_download_retry_btn.visible = false
	_download_retry_btn.pressed.connect(func() -> void:
		if _download_retry_cb.is_valid():
			_download_retry_cb.call()
	)
	_startup_meta_vbox.add_child(_download_retry_btn)

	_download_cancel_btn = Button.new()
	_download_cancel_btn.name = "DownloadCancelButton"
	_download_cancel_btn.text = "Cancel"
	_download_cancel_btn.custom_minimum_size = Vector2(140, 44)
	_download_cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_download_cancel_btn.focus_mode = Control.FOCUS_NONE
	_download_cancel_btn.visible = false
	_download_cancel_btn.pressed.connect(func() -> void:
		_download_cancel_btn.visible = false
		if _download_cancel_cb.is_valid():
			_download_cancel_cb.call()
	)
	_startup_meta_vbox.add_child(_download_cancel_btn)

	if get_viewport() != null:
		_layout_startup_content(get_viewport().get_visible_rect().size)


func _layout_startup_content(vp_size: Vector2) -> void:
	if _startup_content == null:
		return
	var is_phone := vp_size.x > 0.0 and vp_size.y > vp_size.x and vp_size.x < 600.0
	_startup_content.position = Vector2.ZERO
	_startup_content.size = vp_size
	if _startup_bg != null:
		_startup_bg.position = Vector2.ZERO
		_startup_bg.size = vp_size
	if _startup_logo != null:
		_place_logo(_logo_glide)
	if _startup_title_lbl != null:
		UITheme.apply_serif_title(_startup_title_lbl, 28 if is_phone else 34)
	if _startup_status_lbl != null:
		_startup_status_lbl.add_theme_font_size_override("font_size", 14 if is_phone else 15)
	if _startup_meta_vbox != null:
		var goal := _logo_goal(vp_size)
		var meta_w := minf(310.0, maxf(220.0, vp_size.x - 56.0)) if is_phone else minf(400.0, maxf(300.0, vp_size.x * 0.42))
		for lbl_node in [_startup_title_lbl, _startup_sub_lbl, _startup_status_lbl]:
			if lbl_node != null:
				lbl_node.custom_minimum_size = Vector2(meta_w, 0.0)
		_startup_meta_vbox.custom_minimum_size = Vector2(meta_w, 0.0)
		_startup_meta_vbox.position = Vector2((vp_size.x - meta_w) * 0.5, goal.end.y + 18.0)
		_startup_meta_vbox.size = Vector2(meta_w, 0.0)


## The first frame looks exactly like the launch screen iOS and Godot already show: the
## picture in the middle at its own size. From there it glides up and grows a little.
## glide 0: launch screen. 1: in place above the text.
func _place_logo(glide: float) -> void:
	_logo_glide = glide
	var vp_size := _startup_content.size
	var win := Vector2(get_window().size)
	var pt := vp_size.x / maxf(1.0, win.x)
	var goal := _logo_goal(vp_size)
	var sz := lerpf(LOGO_CROP.size.x * pt, goal.size.x, glide)
	var from := vp_size * 0.5 + (LOGO_CROP.get_center() - LAUNCH_SQUARE * 0.5) * pt
	var mid := from.lerp(goal.get_center(), glide)
	_startup_logo.size = Vector2(sz, sz)
	_startup_logo.position = mid - Vector2(sz, sz) * 0.5


func _logo_goal(vp_size: Vector2) -> Rect2:
	var is_phone := vp_size.x > 0.0 and vp_size.y > vp_size.x and vp_size.x < 600.0
	var sz := minf(112.0, vp_size.y * 0.16) if is_phone else minf(150.0, vp_size.y * 0.18)
	var art_mid := vp_size.y * (0.36 if is_phone else 0.35)
	return Rect2(Vector2((vp_size.x - sz) * 0.5, art_mid - sz * 0.5), Vector2(sz, sz))


func _color_startup(tokens: Dictionary) -> void:
	_startup_title_lbl.add_theme_color_override("font_color", tokens["text"])
	for l: Label in [_startup_sub_lbl, _startup_status_lbl]:
		l.add_theme_color_override("font_color", (tokens["text_muted"] as Color).lerp(tokens["text"], 0.35))
	var bar_bg := _startup_progress_bar.get_theme_stylebox("background").duplicate() as StyleBoxFlat
	bar_bg.bg_color = tokens["border"]
	_startup_progress_bar.add_theme_stylebox_override("background", bar_bg)


## The bar and its line take no room until something really takes long.
func _show_startup_progress(on: bool) -> void:
	_startup_progress_bar.modulate.a = 1.0 if on else 0.0
	_startup_status_lbl.modulate.a = 1.0 if on else 0.0


func set_launch_progress(fraction: float, status_text: String = "") -> void:
	_startup_target_progress = clampf(fraction, 0.0, 1.0)
	if _startup_status_lbl != null and not status_text.is_empty():
		_startup_status_lbl.text = status_text
	if _startup_progress_bar == null:
		return
	if _startup_bar_tween != null and _startup_bar_tween.is_valid():
		_startup_bar_tween.kill()
	var target_val := _startup_target_progress * 100.0
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		_startup_progress_bar.value = target_val
	else:
		_startup_bar_tween = create_tween()
		_startup_bar_tween.tween_property(_startup_progress_bar, "value", target_val, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _configure_overlay(title: String) -> Dictionary:
	var tokens := GameState.get_tokens()
	var bg: Color = tokens.get("bg", Color("#F5F0E6"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	_mat.set_shader_parameter("wash_rgb", Vector3(bg.r, bg.g, bg.b))
	_mat.set_shader_parameter("rim_rgb", Vector3(border.r * 0.72, border.g * 0.68, border.b * 0.62))

	var vp_size := get_viewport().get_visible_rect().size
	var is_phone := vp_size.x > 0.0 and vp_size.y > vp_size.x and vp_size.x < 600.0
	if is_phone:
		var insets := UITheme.get_safe_insets(_loading_overlay)
		_loading_overlay.add_theme_constant_override("margin_left", 24 + int(round(float(insets.get("left", 0.0)))))
		_loading_overlay.add_theme_constant_override("margin_right", 24 + int(round(float(insets.get("right", 0.0)))))
		_loading_overlay.add_theme_constant_override("margin_top", 32 + int(round(float(insets.get("top", 0.0)))))
		_loading_overlay.add_theme_constant_override("margin_bottom", 32 + int(round(float(insets.get("bottom", 0.0)))))
		if _loading_anim != null:
			_loading_anim.custom_minimum_size = Vector2(220, 128)
			_loading_anim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		var pad_x := int(clampf(vp_size.x * 0.08, 28.0, 72.0))
		var pad_y := int(clampf(vp_size.y * 0.12, 40.0, 96.0))
		_loading_overlay.add_theme_constant_override("margin_left", pad_x)
		_loading_overlay.add_theme_constant_override("margin_right", pad_x)
		_loading_overlay.add_theme_constant_override("margin_top", pad_y)
		_loading_overlay.add_theme_constant_override("margin_bottom", pad_y)
		if _loading_anim != null:
			_loading_anim.custom_minimum_size = Vector2(260, 152)
			_loading_anim.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_loading_title_lbl.visible = not title.is_empty()
	if not title.is_empty():
		UITheme.apply_serif_title(_loading_title_lbl, 38 if vp_size.x >= 600.0 else 30)
		_loading_title_lbl.text = title
		_loading_title_lbl.add_theme_color_override("font_color", text_col)

	_loading_anim.configure(tokens, GameState.reduced_motion, GameState.night_mode)
	_loading_anim.modulate.a = 1.0
	_loading_anim.start()
	return tokens


func show_launch_splash(_title: String = "Chalkin", duration_sec: float = LAUNCH_SPLASH_SEC) -> void:
	if _launch_splash_shown or _is_transitioning:
		return
	_launch_splash_shown = true
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _startup_overlay == null:
		return
	_is_transitioning = true
	_startup_active = true
	FramePacer.hold(duration_sec + 1.0)
	var tokens := GameState.get_tokens()
	_color_startup(tokens)
	_show_startup_progress(false)
	_logo_glide = 0.0
	_layout_startup_content(get_viewport().get_visible_rect().size)
	_startup_bg.color = LAUNCH_PAPER
	_startup_logo.modulate.a = 1.0
	_startup_meta_vbox.modulate.a = 0.0
	_startup_group.self_modulate.a = 1.0
	_startup_overlay.modulate.a = 1.0
	_startup_overlay.visible = true

	# Building Home blocks the first frames: start moving only once they are over.
	await get_tree().process_frame
	await get_tree().process_frame
	var start_ms := Time.get_ticks_msec()
	var tw_glide := create_tween().set_parallel(true)
	tw_glide.tween_method(_place_logo, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_glide.tween_property(_startup_meta_vbox, "modulate:a", 1.0, 0.22).set_delay(0.22)
	if GameState.night_mode:
		tw_glide.tween_property(_startup_bg, "color", tokens["bg"], 0.25)
	var bar_shown := false
	while true:
		var elapsed := float(Time.get_ticks_msec() - start_ms) / 1000.0
		if (elapsed >= duration_sec and _startup_target_progress >= 0.999) or elapsed >= 2.5:
			break
		if elapsed >= 1.0 and not bar_shown and _startup_target_progress < 0.9:
			bar_shown = true
			var tw_bar := create_tween().set_parallel(true)
			tw_bar.tween_property(_startup_progress_bar, "modulate:a", 1.0, 0.2)
			tw_bar.tween_property(_startup_status_lbl, "modulate:a", 1.0, 0.2)
		await get_tree().process_frame

	if not _scene_after_splash.is_empty():
		var next_scene := _scene_after_splash
		_scene_after_splash = ""
		await _swap_scene(next_scene)
	await _uncover_startup()
	_reset_startup_overlay_defaults()
	_is_transitioning = false


## Changes the scene behind whatever covers the screen and lets it settle.
func _swap_scene(path: String) -> void:
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("TransitionManager failed to load scene '%s' (err=%d)" % [path, err])
	for i in range(3):
		await get_tree().process_frame


func _uncover_startup() -> void:
	uncovering.emit()
	var tw := create_tween()
	tw.tween_property(_startup_group, "self_modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func show_download_overlay(title: String = "Painting Pack", status_text: String = "", subtitle: String = "Getting your paintings", on_cancel: Callable = Callable()) -> void:
	if _startup_overlay == null:
		return
	_download_overlay_gen += 1
	if _startup_bar_tween != null and _startup_bar_tween.is_valid():
		_startup_bar_tween.kill()
	if _download_fade_tween != null and _download_fade_tween.is_valid():
		_download_fade_tween.kill()
	var tokens := GameState.get_tokens()
	_startup_title_lbl.text = title
	_startup_sub_lbl.text = subtitle
	_startup_sub_lbl.visible = not subtitle.is_empty()
	_startup_status_lbl.text = status_text
	_color_startup(tokens)
	_show_startup_progress(true)
	_download_cancel_cb = on_cancel
	_download_cancel_btn.text = "Cancel"
	_download_cancel_btn.visible = on_cancel.is_valid()
	_download_retry_btn.visible = false
	UITheme.apply_pill_button(_download_cancel_btn, tokens, false, 22)
	UITheme.apply_pill_button(_download_retry_btn, tokens, true, 22)
	_logo_glide = 1.0
	_layout_startup_content(get_viewport().get_visible_rect().size)
	_startup_bg.color = tokens["bg"]
	_startup_logo.modulate.a = 1.0
	_startup_progress_bar.value = 6.0
	_startup_target_progress = 0.06
	_startup_meta_vbox.modulate.a = 1.0
	_startup_overlay.modulate.a = 1.0
	var fresh := not _startup_overlay.visible
	_startup_overlay.visible = true
	_startup_active = true
	_download_active = true
	if fresh and DisplayServer.get_name() != "headless":
		FramePacer.hold(0.4)
		_startup_group.self_modulate.a = 0.0
		_download_fade_tween = create_tween()
		_download_fade_tween.tween_property(_startup_group, "self_modulate:a", 1.0, 0.12 if GameState.reduced_motion else 0.22)
	else:
		_startup_group.self_modulate.a = 1.0


## The download stopped: says why in plain words and offers another try.
func show_download_error(message: String, on_retry: Callable, on_close: Callable) -> void:
	_startup_sub_lbl.visible = false
	_startup_progress_bar.modulate.a = 0.0
	_startup_status_lbl.modulate.a = 1.0
	_startup_status_lbl.text = message
	_download_retry_cb = on_retry
	_download_retry_btn.visible = on_retry.is_valid()
	_download_cancel_cb = on_close
	_download_cancel_btn.text = "Close"
	_download_cancel_btn.visible = true


func set_download_progress(fraction: float, status_text: String = "") -> void:
	set_launch_progress(fraction, status_text)


func _reset_startup_overlay_defaults() -> void:
	_download_active = false
	_download_cancel_btn.visible = false
	_download_retry_btn.visible = false
	_download_cancel_cb = Callable()
	_download_retry_cb = Callable()
	_startup_overlay.visible = false
	_startup_active = false
	_startup_title_lbl.text = "Chalkin"
	_startup_sub_lbl.text = "WATERCOLOR STUDIO"
	_startup_sub_lbl.visible = true


func hide_download_overlay() -> void:
	if _startup_overlay == null or not _startup_overlay.visible:
		_startup_active = false
		return
	var gen := _download_overlay_gen
	if DisplayServer.get_name() == "headless":
		_reset_startup_overlay_defaults()
		return
	if _download_fade_tween != null and _download_fade_tween.is_valid():
		_download_fade_tween.kill()
	FramePacer.hold(0.4)
	_download_fade_tween = create_tween()
	_download_fade_tween.tween_property(_startup_group, "self_modulate:a", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _download_fade_tween.finished
	if _download_overlay_gen != gen:
		return
	_reset_startup_overlay_defaults()


func show_busy_overlay(title: String = "") -> void:
	if _busy_tween != null and _busy_tween.is_valid():
		_busy_tween.kill()
		_busy_tween = null
	if _busy_active:
		if not title.is_empty():
			_loading_title_lbl.visible = true
			_loading_title_lbl.text = title
		return
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _mat == null:
		return
	_busy_active = true
	FramePacer.hold(WASH_IN_SEC + 0.35)
	_configure_overlay(title)
	_set_progress(0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true
	_loading_overlay.modulate.a = 0.0
	_loading_overlay.visible = true

	_busy_tween = create_tween()
	_busy_tween.set_parallel(true)
	_busy_tween.tween_method(_set_progress, 0.0, 1.0, WASH_IN_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_busy_tween.tween_property(_loading_overlay, "modulate:a", 1.0, 0.2).set_delay(WASH_IN_SEC * 0.9)


func hide_busy_overlay() -> void:
	if not _busy_active:
		return
	_busy_active = false
	if _is_transitioning:
		return
	FramePacer.hold(WASH_OUT_SEC + 0.2)
	if _busy_tween != null and _busy_tween.is_valid():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.set_parallel(true)
	_busy_tween.tween_property(_loading_overlay, "modulate:a", 0.0, 0.12)
	_busy_tween.tween_method(_set_progress, 1.0, 0.0, WASH_OUT_SEC).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _busy_tween.finished
	if not _busy_active and not _is_transitioning:
		if _loading_anim != null:
			_loading_anim.stop()
		_loading_overlay.visible = false
		_curtain.visible = false
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE


func transition_to_scene(scene_path: String, loading_title: String = "") -> void:
	if scene_path.is_empty():
		return
	if _is_transitioning:
		if _startup_active:
			_scene_after_splash = scene_path
		return
	if _download_active and _startup_overlay.visible:
		# From a finished download straight into the painting, under the same page.
		_is_transitioning = true
		_startup_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		_download_cancel_btn.visible = false
		await _swap_scene(scene_path)
		if DisplayServer.get_name() != "headless":
			await _uncover_startup()
		_reset_startup_overlay_defaults()
		_is_transitioning = false
		return
	if _busy_tween != null and _busy_tween.is_valid():
		_busy_tween.kill()
		_busy_tween = null
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _mat == null:
		_busy_active = false
		var err_fast := get_tree().change_scene_to_file(scene_path)
		if err_fast != OK:
			push_error("TransitionManager failed to load scene '%s' (err=%d)" % [scene_path, err_fast])
		return
	_is_transitioning = true
	FramePacer.hold(WASH_IN_SEC + WASH_OUT_SEC + MIN_DISPLAY_SEC + 0.5)
	var seamless_from_busy := _busy_active
	_busy_active = false

	_configure_overlay(loading_title)
	var req_err := ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	var going_back := loading_title.is_empty()

	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true
	if seamless_from_busy:
		_set_progress(1.0)
		_loading_overlay.modulate.a = 1.0
		_loading_overlay.visible = true
	else:
		_set_progress(0.0)
		_loading_overlay.modulate.a = 0.0
		_loading_overlay.visible = not going_back
		_loading_anim.modulate.a = 0.0
		var tw_in := create_tween().set_parallel(true)
		tw_in.tween_method(_set_progress, 0.0, 1.0, WASH_IN_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if not going_back:
			# No words before the paper covers the page behind them.
			tw_in.tween_property(_loading_overlay, "modulate:a", 1.0, 0.12).set_delay(WASH_IN_SEC * 0.9)
		await tw_in.finished

	var start_ms := Time.get_ticks_msec()
	var min_sec := 0.0 if going_back else MIN_DISPLAY_SEC
	var plant_shown := seamless_from_busy or going_back
	var changed_ok := false
	if req_err == OK:
		var status := ResourceLoader.load_threaded_get_status(scene_path)
		while not (
			(status == ResourceLoader.THREAD_LOAD_LOADED and float(Time.get_ticks_msec() - start_ms) / 1000.0 >= min_sec)
			or status == ResourceLoader.THREAD_LOAD_FAILED
			or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		):
			if not plant_shown and Time.get_ticks_msec() - start_ms > PLANT_AFTER_MS:
				plant_shown = true
				_loading_anim.start()
				create_tween().tween_property(_loading_anim, "modulate:a", 1.0, 0.2)
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(scene_path)

		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
			if packed != null:
				var err_p := get_tree().change_scene_to_packed(packed)
				changed_ok = (err_p == OK)
				if err_p != OK:
					push_error("TransitionManager failed to switch to packed scene '%s' (err=%d)" % [scene_path, err_p])

	if not changed_ok:
		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_error("TransitionManager failed to load scene '%s' (err=%d)" % [scene_path, err])

	await get_tree().process_frame
	await get_tree().process_frame

	uncovering.emit()
	FramePacer.hold(WASH_OUT_SEC + 0.2)
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_loading_overlay, "modulate:a", 0.0, 0.10)
	tw_out.tween_method(_set_progress, 1.0, 0.0, WASH_OUT_SEC).set_delay(0.0 if going_back else 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished

	_loading_anim.stop()
	_loading_anim.modulate.a = 1.0
	_loading_overlay.visible = false
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


func _set_progress(val: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", val)
