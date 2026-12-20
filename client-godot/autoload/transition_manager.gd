extends Node

const MIN_DISPLAY_SEC := 1.05
const MIN_SCENE_DISPLAY_SEC := 0.65
const LAUNCH_SPLASH_SEC := 1.35

var _layer: CanvasLayer
var _curtain: ColorRect
var _mat: ShaderMaterial
var _loading_overlay: MarginContainer
var _loading_title_lbl: Label
var _loading_anim: LoadingCanvasAnim = null
var _is_transitioning: bool = false
var _busy_active: bool = false
var _launch_splash_shown: bool = false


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


func _configure_overlay(title: String) -> Dictionary:
	var tokens := GameState.get_tokens()
	var bg: Color = tokens.get("bg", Color("#F5F0E6"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	_mat.set_shader_parameter("wash_rgb", Vector3(bg.r, bg.g, bg.b))
	_mat.set_shader_parameter("rim_rgb", Vector3(border.r * 0.72, border.g * 0.68, border.b * 0.62))

	var vp_size := get_viewport().get_visible_rect().size
	var pad_x := int(clampf(vp_size.x * 0.08, 28.0, 72.0))
	var pad_y := int(clampf(vp_size.y * 0.12, 40.0, 96.0))
	_loading_overlay.add_theme_constant_override("margin_left", pad_x)
	_loading_overlay.add_theme_constant_override("margin_right", pad_x)
	_loading_overlay.add_theme_constant_override("margin_top", pad_y)
	_loading_overlay.add_theme_constant_override("margin_bottom", pad_y)

	_loading_title_lbl.visible = not title.is_empty()
	if not title.is_empty():
		UITheme.apply_serif_title(_loading_title_lbl, 38 if vp_size.x >= 600.0 else 30)
		_loading_title_lbl.text = title
		_loading_title_lbl.add_theme_color_override("font_color", text_col)

	_loading_anim.configure(tokens, GameState.reduced_motion, GameState.night_mode)
	_loading_anim.start()
	return tokens


func show_launch_splash(title: String = "Chalkin", duration_sec: float = LAUNCH_SPLASH_SEC) -> void:
	if _launch_splash_shown or _is_transitioning:
		return
	_launch_splash_shown = true
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _mat == null:
		return
	_is_transitioning = true
	_configure_overlay(title)
	_set_progress(1.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true
	_loading_overlay.modulate.a = 1.0
	_loading_overlay.visible = true

	var start_ms := Time.get_ticks_msec()
	# Let the initial scene finish populating behind the opaque paper wash
	await get_tree().process_frame
	await get_tree().process_frame
	while float(Time.get_ticks_msec() - start_ms) / 1000.0 < duration_sec:
		await get_tree().process_frame

	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_method(_set_progress, 1.0, 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_out.tween_property(_loading_overlay, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_out.finished

	if _loading_anim != null:
		_loading_anim.stop()
	_loading_overlay.visible = false
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


func show_busy_overlay(title: String = "") -> void:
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

	var tw_in := create_tween()
	tw_in.set_parallel(true)
	tw_in.tween_method(_set_progress, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_in.tween_property(_loading_overlay, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func hide_busy_overlay() -> void:
	if not _busy_active:
		return
	_busy_active = false
	if _is_transitioning:
		return
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_method(_set_progress, 1.0, 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_out.tween_property(_loading_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_out.finished
	if not _busy_active and not _is_transitioning:
		if _loading_anim != null:
			_loading_anim.stop()
		_loading_overlay.visible = false
		_curtain.visible = false
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE


func transition_to_scene(scene_path: String, loading_title: String = "") -> void:
	if scene_path.is_empty() or _is_transitioning:
		return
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
