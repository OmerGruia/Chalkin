extends Node

var _layer: CanvasLayer
var _curtain: ColorRect
var _mat: ShaderMaterial
var _loading_overlay: CenterContainer
var _loading_card: PanelContainer
var _loading_title_lbl: Label
var _loading_sub_lbl: Label
var _loading_dots: Array[ColorRect] = []
var _dot_tween: Tween
var _is_transitioning: bool = false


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
	_loading_overlay = CenterContainer.new()
	_loading_overlay.name = "CeremonialLoadingOverlay"
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.visible = false
	_loading_overlay.modulate.a = 0.0
	_layer.add_child(_loading_overlay)

	_loading_card = PanelContainer.new()
	_loading_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_card.custom_minimum_size = Vector2(360, 0)
	_loading_overlay.add_child(_loading_card)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_loading_card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_loading_title_lbl = Label.new()
	_loading_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(_loading_title_lbl, 32)
	vbox.add_child(_loading_title_lbl)

	_loading_sub_lbl = Label.new()
	_loading_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_sub_lbl.text = "Preparing your picture..."
	_loading_sub_lbl.add_theme_font_size_override("font_size", 17)
	vbox.add_child(_loading_sub_lbl)

	var dots_row := HBoxContainer.new()
	dots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 12)
	vbox.add_child(dots_row)

	_loading_dots.clear()
	for i in range(3):
		var dot := ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(10, 10)
		dot.pivot_offset = Vector2(5, 5)
		dots_row.add_child(dot)
		_loading_dots.append(dot)


func _start_dot_pulse(accent: Color) -> void:
	if _dot_tween != null and _dot_tween.is_valid():
		_dot_tween.kill()
	for dot in _loading_dots:
		dot.color = accent
		dot.modulate.a = 0.35
		dot.scale = Vector2.ONE
	if GameState.reduced_motion:
		for dot in _loading_dots:
			dot.modulate.a = 0.85
		return
	_dot_tween = create_tween()
	_dot_tween.set_loops()
	for i in range(_loading_dots.size()):
		var dot := _loading_dots[i]
		var delay := float(i) * 0.14
		_dot_tween.parallel().tween_property(dot, "modulate:a", 1.0, 0.28).set_delay(delay).set_trans(Tween.TRANS_SINE)
		_dot_tween.parallel().tween_property(dot, "scale", Vector2(1.25, 1.25), 0.28).set_delay(delay).set_trans(Tween.TRANS_SINE)
		_dot_tween.parallel().tween_property(dot, "modulate:a", 0.35, 0.32).set_delay(delay + 0.28).set_trans(Tween.TRANS_SINE)
		_dot_tween.parallel().tween_property(dot, "scale", Vector2.ONE, 0.32).set_delay(delay + 0.28).set_trans(Tween.TRANS_SINE)


func _stop_dot_pulse() -> void:
	if _dot_tween != null and _dot_tween.is_valid():
		_dot_tween.kill()
		_dot_tween = null


func transition_to_scene(scene_path: String, loading_title: String = "") -> void:
	if scene_path.is_empty() or _is_transitioning:
		return
	if GameState.reduced_motion or DisplayServer.get_name() == "headless" or _mat == null:
		var err_fast := get_tree().change_scene_to_file(scene_path)
		if err_fast != OK:
			push_error("TransitionManager failed to load scene '%s' (err=%d)" % [scene_path, err_fast])
		return
	_is_transitioning = true

	var tokens := GameState.get_tokens()
	var bg: Color = tokens.get("bg", Color("#F5F0E6"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	var muted_col: Color = tokens.get("text_muted", Color("#6E655B"))
	var accent_col: Color = tokens.get("accent", Color("#3D5A80"))
	_mat.set_shader_parameter("wash_rgb", Vector3(bg.r, bg.g, bg.b))
	_mat.set_shader_parameter("rim_rgb", Vector3(border.r * 0.72, border.g * 0.68, border.b * 0.62))
	_mat.set_shader_parameter("progress", 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.visible = true

	var show_loading := not loading_title.is_empty()
	if show_loading:
		_loading_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
		_loading_title_lbl.text = loading_title
		_loading_title_lbl.add_theme_color_override("font_color", text_col)
		_loading_sub_lbl.add_theme_color_override("font_color", muted_col)
		_loading_overlay.modulate.a = 0.0
		_loading_overlay.visible = true
		_start_dot_pulse(accent_col)

	var tw_in := create_tween()
	tw_in.set_parallel(true)
	tw_in.tween_method(_set_progress, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if show_loading:
		tw_in.tween_property(_loading_overlay, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished

	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("TransitionManager failed to load scene '%s' (err=%d)" % [scene_path, err])
	await get_tree().process_frame

	if show_loading:
		await get_tree().create_timer(0.45).timeout

	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_method(_set_progress, 1.0, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if show_loading:
		tw_out.tween_property(_loading_overlay, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_out.finished

	_stop_dot_pulse()
	_loading_overlay.visible = false
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false


func _set_progress(val: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", val)
