extends PanelContainer
## "+40" with a coin. Pops in and counts up when the finish card arrives.

const COUNT_SEC := 0.6

signal ticked(step: int)

var _label: Label
var _amount := 0
var _tween: Tween = null


func _init() -> void:
	name = "CoinChip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var coin := TextureRect.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = UITheme.coin_texture()
	coin.custom_minimum_size = Vector2(18, 18)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(coin)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", UITheme.get_sans_semibold_font())
	_label.add_theme_font_size_override("font_size", 15)
	row.add_child(_label)


func setup(amount: int, tokens: Dictionary) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_amount = amount
	visible = amount > 0
	var night := UITheme.is_night_tokens(tokens)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#E5B54F", 0.20 if night else 0.24)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	add_theme_stylebox_override("panel", sb)
	_label.add_theme_color_override("font_color", tokens.get("text", Color("#241F1A")))
	# Reserve the final width so the chip does not grow while counting.
	_label.text = "+%d" % amount
	_label.custom_minimum_size.x = _label.get_minimum_size().x
	scale = Vector2.ONE
	modulate.a = 1.0


func play(delay: float = 0.0) -> void:
	if not visible or GameState.reduced_motion or DisplayServer.get_name() == "headless":
		return
	_label.text = "+0"
	modulate.a = 0.0
	pivot_offset = size * 0.5
	scale = Vector2(0.8, 0.8)
	var last := [0]
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "modulate:a", 1.0, 0.10)
	_tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(func(v: float) -> void:
		var n := int(round(v))
		_label.text = "+%d" % n
		var step := int(v / maxf(1.0, float(_amount)) * 8.0)
		if step != last[0]:
			last[0] = step
			ticked.emit(step)
	, 0.0, float(_amount), COUNT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func get_text() -> String:
	return _label.text
