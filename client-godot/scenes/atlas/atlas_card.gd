extends PanelContainer
class_name AtlasCard

signal open_requested(canvas_dir: String)
signal unlock_early_toggled

var _canvas_dir: String = ""
var _shader_mat: ShaderMaterial
var _title_label: Label
var _badge_label: Label
var _progress_label: Label
var _rec_label: Label
var _unlock_btn: Button
var _open_btn: Button


func setup(
	item: Dictionary,
	tex: ImageTexture,
	paper_grain_tex: ImageTexture,
	reveal_shader: Shader,
	progress: float,
	tier2_unlocked: bool,
	animate_from_zero: bool,
	tokens: Dictionary,
	reduced_motion: bool
) -> void:
	_canvas_dir = str(item.get("dir", ""))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(300, 400)

	var style := StyleBoxFlat.new()
	style.bg_color = tokens["surface"]
	style.border_color = tokens["border"]
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	var tier := int(item.get("tier", 1))
	_badge_label = Label.new()
	_badge_label.text = str(item.get("badge", "Tier %d" % tier))
	_badge_label.add_theme_font_size_override("font_size", 13)
	_badge_label.add_theme_color_override("font_color", tokens["accent"])
	_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_badge_label)

	_progress_label = Label.new()
	var pct := int(round(clampf(progress, 0.0, 1.0) * 100.0))
	_progress_label.text = "100% Restored" if pct >= 100 else ("%d%%" % pct if pct > 0 else "Unpainted")
	_progress_label.add_theme_font_size_override("font_size", 13)
	_progress_label.add_theme_color_override("font_color", tokens["text_muted"])
	top_row.add_child(_progress_label)

	var thumb := TextureRect.new()
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.custom_minimum_size = Vector2(220, 210)
	if tex != null:
		thumb.texture = tex

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = reveal_shader
	_shader_mat.set_shader_parameter("paper_grain_tex", paper_grain_tex)
	_shader_mat.set_shader_parameter("bleached_paper_rgb", tokens["paper_rgb"])
	_shader_mat.set_shader_parameter("reduced_motion", reduced_motion)
	thumb.material = _shader_mat
	vbox.add_child(thumb)

	_title_label = Label.new()
	_title_label.text = str(item.get("title", "Canvas"))
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(_title_label)

	var sub := Label.new()
	sub.text = str(item.get("subtitle", ""))
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(sub)

	if tier >= 2 and not tier2_unlocked:
		var lock_row := HBoxContainer.new()
		lock_row.add_theme_constant_override("separation", 8)
		vbox.add_child(lock_row)

		_rec_label = Label.new()
		_rec_label.text = "Recommended: 2 Tier 1 completions"
		_rec_label.add_theme_font_size_override("font_size", 12)
		_rec_label.add_theme_color_override("font_color", tokens["text_muted"])
		_rec_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock_row.add_child(_rec_label)

		_unlock_btn = Button.new()
		_unlock_btn.text = "Unlock Early"
		_unlock_btn.custom_minimum_size = Vector2(104, 30)
		_unlock_btn.pressed.connect(_on_unlock_early_pressed)
		lock_row.add_child(_unlock_btn)

	_open_btn = Button.new()
	_open_btn.text = "Open Canvas"
	_open_btn.custom_minimum_size = Vector2(0, 44)
	_open_btn.pressed.connect(_on_open_pressed)
	vbox.add_child(_open_btn)

	animate_reveal(progress, animate_from_zero, reduced_motion)


func animate_reveal(target_progress: float, animate_from_zero: bool, reduced_motion: bool) -> void:
	if _shader_mat == null:
		return
	var clamped := clampf(target_progress, 0.0, 1.0)
	if animate_from_zero and not reduced_motion and clamped > 0.0:
		_shader_mat.set_shader_parameter("reveal_progress", 0.0)
		var tween := create_tween()
		tween.tween_method(_set_reveal_progress, 0.0, clamped, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_shader_mat.set_shader_parameter("reveal_progress", clamped)


func _set_reveal_progress(val: float) -> void:
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("reveal_progress", val)


func _on_open_pressed() -> void:
	open_requested.emit(_canvas_dir)


func _on_unlock_early_pressed() -> void:
	unlock_early_toggled.emit()
