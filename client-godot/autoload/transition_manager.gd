extends Node

## The curtain (or the splash) starts to open: the new screen is about to be seen.
signal uncovering

const MIN_DISPLAY_SEC := 1.05
const MIN_SCENE_DISPLAY_SEC := 0.65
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
var _startup_meta_visible: bool = false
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
	_startup_logo.texture = load("res://assets/splash/launch_splash.png")
	_startup_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_startup_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_startup_logo.custom_minimum_size = Vector2(256, 256)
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
	sub_lbl.add_theme_font_size_override("font_size", 11)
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
	var logo_sz := minf(172.0, vp_size.y * 0.24) if is_phone else minf(220.0, vp_size.y * 0.28)
	var logo_top := (vp_size.y * 0.39 - logo_sz * 0.5) if is_phone else (vp_size.y * 0.37 - logo_sz * 0.5)
	if _startup_logo != null:
		_startup_logo.custom_minimum_size = Vector2(logo_sz, logo_sz)
		_startup_logo.size = Vector2(logo_sz, logo_sz)
		_startup_logo.position = Vector2((vp_size.x - logo_sz) * 0.5, logo_top)
	if _startup_title_lbl != null:
		UITheme.apply_serif_title(_startup_title_lbl, 24 if is_phone else 32)
	if _startup_status_lbl != null:
		_startup_status_lbl.add_theme_font_size_override("font_size", 13 if is_phone else 14)
	if _startup_meta_vbox != null:
		var meta_w := minf(310.0, maxf(220.0, vp_size.x - 56.0)) if is_phone else minf(400.0, maxf(300.0, vp_size.x * 0.42))
		var meta_y := (logo_top + logo_sz + 8.0) if is_phone else (logo_top + logo_sz + 14.0)
		for lbl_node in [_startup_title_lbl, _startup_sub_lbl, _startup_status_lbl]:
			if lbl_node != null:
				lbl_node.custom_minimum_size = Vector2(meta_w, 0.0)
		_startup_meta_vbox.custom_minimum_size = Vector2(meta_w, 0.0)
		_startup_meta_vbox.position = Vector2((vp_size.x - meta_w) * 0.5, meta_y)
		_startup_meta_vbox.size = Vector2(meta_w, 0.0)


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
	_startup_meta_visible = false
	var vp_size := get_viewport().get_visible_rect().size
	_layout_startup_content(vp_size)
	_startup_bg.color = Color(0.960784, 0.941176, 0.901961, 1.0)
	_startup_meta_vbox.modulate.a = 0.0
	_startup_group.self_modulate.a = 1.0
	_startup_overlay.modulate.a = 1.0
	_startup_overlay.visible = true

	if not _startup_meta_visible:
		_startup_meta_visible = true
		var tw_meta := create_tween()
		tw_meta.tween_property(_startup_meta_vbox, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var start_ms := Time.get_ticks_msec()
	await get_tree().process_frame
	await get_tree().process_frame
	while true:
		var elapsed := float(Time.get_ticks_msec() - start_ms) / 1000.0
		if (elapsed >= duration_sec and _startup_target_progress >= 0.999) or elapsed >= 2.5:
			break
		await get_tree().process_frame

	if not _scene_after_splash.is_empty():
		var next_scene := _scene_after_splash
		_scene_after_splash = ""
		var err := get_tree().change_scene_to_file(next_scene)
		if err != OK:
			push_error("TransitionManager failed to load scene '%s' (err=%d)" % [next_scene, err])
		for i in range(3):
			await get_tree().process_frame

	uncovering.emit()
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_startup_group, "self_modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if GameState.night_mode:
		var night_bg: Color = GameState.get_tokens().get("bg", Color("#1E1B18"))
		tw_out.tween_property(_startup_bg, "color", night_bg, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_out.tween_property(_startup_logo, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished

	_startup_overlay.visible = false
	_startup_active = false
	_is_transitioning = false


func show_download_overlay(title: String = "Painting Pack", status_text: String = "Preparing pack...", subtitle: String = "DOWNLOADING RESOURCES", on_cancel: Callable = Callable()) -> void:
	if _startup_overlay == null:
		return
	_download_overlay_gen += 1
	if _startup_bar_tween != null and _startup_bar_tween.is_valid():
		_startup_bar_tween.kill()
	if _download_fade_tween != null and _download_fade_tween.is_valid():
		_download_fade_tween.kill()
	var tokens := GameState.get_tokens()
	var vp_size := get_viewport().get_visible_rect().size
	if _startup_title_lbl != null:
		_startup_title_lbl.text = title
		_startup_title_lbl.add_theme_color_override("font_color", tokens.get("text", Color("#2B241E")))
	if _startup_sub_lbl != null:
		_startup_sub_lbl.text = subtitle
		_startup_sub_lbl.visible = not subtitle.is_empty()
		_startup_sub_lbl.add_theme_color_override("font_color", tokens.get("text_muted", Color("#6B5F53")))
	if _startup_status_lbl != null:
		_startup_status_lbl.text = status_text
		_startup_status_lbl.add_theme_color_override("font_color", tokens.get("text_muted", Color("#6B5F53")))
	_download_cancel_cb = on_cancel
	_download_cancel_btn.visible = on_cancel.is_valid()
	UITheme.apply_pill_button(_download_cancel_btn, tokens, false, 22)
	_layout_startup_content(vp_size)
	_startup_bg.color = tokens.get("bg", Color(0.960784, 0.941176, 0.901961, 1.0))
	if _startup_logo != null:
		_startup_logo.modulate.a = 1.0
	if _startup_progress_bar != null:
		_startup_progress_bar.value = 6.0
	_startup_target_progress = 0.06
	_startup_meta_vbox.modulate.a = 1.0
	_startup_group.self_modulate.a = 1.0
	_startup_overlay.modulate.a = 1.0
	_startup_overlay.visible = true
	_startup_active = true


func set_download_progress(fraction: float, status_text: String = "") -> void:
	set_launch_progress(fraction, status_text)


func _reset_startup_overlay_defaults() -> void:
	_download_cancel_btn.visible = false
	_download_cancel_cb = Callable()
	_startup_overlay.visible = false
	_startup_active = false
	if _startup_title_lbl != null:
		_startup_title_lbl.text = "Chalkin"
		_startup_title_lbl.add_theme_color_override("font_color", Color("#2B241E"))
	if _startup_sub_lbl != null:
		_startup_sub_lbl.text = "WATERCOLOR STUDIO"
		_startup_sub_lbl.visible = true
		_startup_sub_lbl.add_theme_color_override("font_color", Color("#7D7266"))
	if _startup_status_lbl != null:
		_startup_status_lbl.add_theme_color_override("font_color", Color("#7D7266"))


func hide_download_overlay() -> void:
	if _startup_overlay == null or not _startup_overlay.visible:
		_startup_active = false
		return
	var gen := _download_overlay_gen
	if DisplayServer.get_name() == "headless" or GameState.reduced_motion:
		_reset_startup_overlay_defaults()
		return
	if _download_fade_tween != null and _download_fade_tween.is_valid():
		_download_fade_tween.kill()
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
	_configure_overlay(title)
	_set_progress(0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true
	_loading_overlay.modulate.a = 0.0
	_loading_overlay.visible = true

	_busy_tween = create_tween()
	_busy_tween.set_parallel(true)
	_busy_tween.tween_method(_set_progress, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_busy_tween.tween_property(_loading_overlay, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func hide_busy_overlay() -> void:
	if not _busy_active:
		return
	_busy_active = false
	if _is_transitioning:
		return
	if _busy_tween != null and _busy_tween.is_valid():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.set_parallel(true)
	_busy_tween.tween_method(_set_progress, 1.0, 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_busy_tween.tween_property(_loading_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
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
	var seamless_from_busy := _busy_active
	_busy_active = false

	_configure_overlay(loading_title)
	var req_err := ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	var min_sec := MIN_DISPLAY_SEC if not loading_title.is_empty() else MIN_SCENE_DISPLAY_SEC

	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true
	_loading_overlay.visible = true
	if seamless_from_busy:
		_set_progress(1.0)
		_loading_overlay.modulate.a = 1.0
	else:
		_set_progress(0.0)
		_loading_overlay.modulate.a = 0.0
		var tw_in := create_tween()
		tw_in.set_parallel(true)
		tw_in.tween_method(_set_progress, 0.0, 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw_in.tween_property(_loading_overlay, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_in.finished

	var start_ms := Time.get_ticks_msec()
	var changed_ok := false
	if req_err == OK:
		var status := ResourceLoader.load_threaded_get_status(scene_path)
		while not (
			(status == ResourceLoader.THREAD_LOAD_LOADED and float(Time.get_ticks_msec() - start_ms) / 1000.0 >= min_sec)
			or status == ResourceLoader.THREAD_LOAD_FAILED
			or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		):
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
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_method(_set_progress, 1.0, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_out.tween_property(_loading_overlay, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_out.finished

	if _loading_anim != null:
		_loading_anim.stop()
	_loading_overlay.visible = false
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


func _set_progress(val: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", val)
