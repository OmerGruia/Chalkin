extends PanelContainer
class_name MixingDish

signal mix_unlocked(palette_idx: int)

var _palette: Array[Dictionary] = []
var _unlocked_set: Dictionary = {}

var _well_a_idx: int = 0
var _well_a_hex: String = ""
var _well_b_idx: int = 0
var _well_b_hex: String = ""
var _is_swirling: bool = false
var _swirl_tween: Tween = null

var _title_label: Label
var _wells_box: HBoxContainer
var _well_a_btn: Button
var _well_b_btn: Button
var _swirl_panel: PanelContainer
var _swirl_label: Label
var _clear_btn: Button
var _base_style: StyleBoxFlat


func _ready() -> void:
	custom_minimum_size = Vector2(132, 0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "Mixing Dish"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_title_label)

	_wells_box = HBoxContainer.new()
	_wells_box.add_theme_constant_override("separation", 8)
	_wells_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(_wells_box)

	_well_a_btn = Button.new()
	_well_a_btn.custom_minimum_size = Vector2(46, 46)
	_well_a_btn.text = "+"
	_well_a_btn.pressed.connect(_on_well_a_pressed)
	_wells_box.add_child(_well_a_btn)

	_well_b_btn = Button.new()
	_well_b_btn.custom_minimum_size = Vector2(46, 46)
	_well_b_btn.text = "+"
	_well_b_btn.pressed.connect(_on_well_b_pressed)
	_wells_box.add_child(_well_b_btn)

	_swirl_panel = PanelContainer.new()
	_swirl_panel.custom_minimum_size = Vector2(108, 34)
	vbox.add_child(_swirl_panel)

	_swirl_label = Label.new()
	_swirl_label.text = "Tap 2 colors"
	_swirl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_swirl_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_swirl_label.add_theme_font_size_override("font_size", 12)
	_swirl_panel.add_child(_swirl_label)

	_clear_btn = Button.new()
	_clear_btn.text = "Clear"
	_clear_btn.custom_minimum_size = Vector2(0, 30)
	_clear_btn.pressed.connect(clear_wells)
	vbox.add_child(_clear_btn)

	_refresh_wells()


func configure(palette: Array[Dictionary], unlocked_indices: Array) -> void:
	_palette = palette
	_unlocked_set.clear()
	for idx in unlocked_indices:
		_unlocked_set[int(idx)] = true
	clear_wells()


func set_unlocked_indices(unlocked_indices: Array) -> void:
	_unlocked_set.clear()
	for idx in unlocked_indices:
		_unlocked_set[int(idx)] = true


func add_ingredient(palette_idx: int, hex: String) -> void:
	if _is_swirling:
		return
	if _well_a_idx == 0:
		_well_a_idx = palette_idx
		_well_a_hex = hex
	elif _well_b_idx == 0:
		_well_b_idx = palette_idx
		_well_b_hex = hex
	else:
		_well_a_idx = _well_b_idx
		_well_a_hex = _well_b_hex
		_well_b_idx = palette_idx
		_well_b_hex = hex

	_refresh_wells()
	if _well_a_idx > 0 and _well_b_idx > 0:
		_try_mix()


func clear_wells() -> void:
	if _swirl_tween != null and _swirl_tween.is_valid():
		_swirl_tween.kill()
		_swirl_tween = null
	_is_swirling = false
	if _swirl_panel != null:
		_swirl_panel.scale = Vector2.ONE
	_well_a_idx = 0
	_well_a_hex = ""
	_well_b_idx = 0
	_well_b_hex = ""
	if _swirl_label != null:
		_swirl_label.text = "Tap 2 colors"
	_refresh_wells()


func show_recipe_hint(recipe: Array) -> void:
	if recipe.size() >= 2 and _swirl_label != null:
		_swirl_label.text = "Mix %d + %d" % [int(recipe[0]), int(recipe[1])]
	if not GameState.reduced_motion:
		var tween := create_tween()
		scale = Vector2(1.0, 1.0)
		pivot_offset = size * 0.5
		tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.13)
		tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.13)


func apply_theme(tokens: Dictionary) -> void:
	_base_style = StyleBoxFlat.new()
	_base_style.bg_color = tokens["surface"]
	_base_style.border_color = tokens["border"]
	_base_style.border_width_left = 1
	_base_style.border_width_right = 1
	_base_style.border_width_top = 1
	_base_style.border_width_bottom = 1
	_base_style.corner_radius_top_left = 12
	_base_style.corner_radius_top_right = 12
	_base_style.corner_radius_bottom_left = 12
	_base_style.corner_radius_bottom_right = 12
	add_theme_stylebox_override("panel", _base_style)

	if _title_label != null:
		_title_label.add_theme_color_override("font_color", tokens["text"])
	if _swirl_label != null:
		_swirl_label.add_theme_color_override("font_color", tokens["text_muted"])


func _try_mix() -> void:
	var matched_idx := 0
	for p in _palette:
		if not bool(p.get("is_mix", false)):
			continue
		var idx := int(p.get("idx", 0))
		if _unlocked_set.has(idx):
			continue
		var recipe: Variant = p.get("recipe", null)
		if typeof(recipe) != TYPE_ARRAY or recipe.size() < 2:
			continue
		var r0 := int(recipe[0])
		var r1 := int(recipe[1])
		if (_well_a_idx == r0 and _well_b_idx == r1) or (_well_a_idx == r1 and _well_b_idx == r0):
			matched_idx = idx
			break

	if matched_idx <= 0:
		_swirl_label.text = "No new mix"
		return

	_unlocked_set[matched_idx] = true
	_swirl_label.text = "Swirling..."

	if GameState.reduced_motion:
		_finish_mix(matched_idx)
	else:
		_is_swirling = true
		if _swirl_tween != null and _swirl_tween.is_valid():
			_swirl_tween.kill()
		_swirl_panel.pivot_offset = _swirl_panel.size * 0.5
		_swirl_tween = create_tween()
		_swirl_tween.tween_property(_swirl_panel, "scale", Vector2(1.08, 1.08), 0.13).set_trans(Tween.TRANS_SINE)
		_swirl_tween.tween_property(_swirl_panel, "scale", Vector2(1.0, 1.0), 0.13).set_trans(Tween.TRANS_SINE)
		_swirl_tween.tween_callback(_finish_mix.bind(matched_idx))


func _finish_mix(matched_idx: int) -> void:
	_is_swirling = false
	_swirl_tween = null
	_swirl_label.text = "Mixed #%d!" % matched_idx
	_well_a_idx = 0
	_well_a_hex = ""
	_well_b_idx = 0
	_well_b_hex = ""
	_refresh_wells()
	mix_unlocked.emit(matched_idx)


func _on_well_a_pressed() -> void:
	_well_a_idx = 0
	_well_a_hex = ""
	_refresh_wells()


func _on_well_b_pressed() -> void:
	_well_b_idx = 0
	_well_b_hex = ""
	_refresh_wells()


func _refresh_wells() -> void:
	if _well_a_btn == null or _well_b_btn == null:
		return
	_style_well_button(_well_a_btn, _well_a_idx, _well_a_hex)
	_style_well_button(_well_b_btn, _well_b_idx, _well_b_hex)


func _style_well_button(btn: Button, idx: int, hex: String) -> void:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 23
	style.corner_radius_top_right = 23
	style.corner_radius_bottom_left = 23
	style.corner_radius_bottom_right = 23
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2

	if idx > 0 and not hex.is_empty():
		var col := Color(hex)
		style.bg_color = col
		style.border_color = Color.WHITE
		btn.text = str(idx)
		var text_col := Color("#241F1A") if col.get_luminance() > 0.45 else Color("#FAF7F2")
		btn.add_theme_color_override("font_color", text_col)
		btn.add_theme_color_override("font_hover_color", text_col)
		btn.add_theme_color_override("font_pressed_color", text_col)
	else:
		style.bg_color = Color(0.5, 0.5, 0.5, 0.15)
		style.border_color = Color(0.5, 0.5, 0.5, 0.4)
		btn.text = "+"
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")
		btn.remove_theme_color_override("font_pressed_color")

	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
