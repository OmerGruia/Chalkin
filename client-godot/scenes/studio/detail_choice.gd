class_name DetailChoice extends VBoxContainer
## How detailed a photo painting will be: three rows, each with one line that says what to
## expect. The one that suits the photo is tagged.

const PRESETS: Array[Dictionary] = [
	{"name": "Breeze", "colors": 12, "regions": 95, "line": "Big shapes, 12 colors. Quick and easy."},
	{"name": "Relaxing", "colors": 16, "regions": 185, "line": "Medium shapes, 16 colors."},
	{"name": "Masterpiece", "colors": 22, "regions": 270, "line": "Fine details, 22 colors."},
]

var chosen := 1
var rows: Array[Button] = []
var _tokens: Dictionary


func _init(tokens: Dictionary, recommended: int) -> void:
	name = "DetailChoice"
	_tokens = tokens
	chosen = clampi(recommended, 0, PRESETS.size() - 1)
	add_theme_constant_override("separation", 6)
	for i in range(PRESETS.size()):
		var b := Button.new()
		b.name = "Detail%s" % PRESETS[i]["name"]
		b.custom_minimum_size = Vector2(0, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "%s. %s" % [PRESETS[i]["name"], PRESETS[i]["line"]]
		add_child(b)
		rows.append(b)
		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 14)
		pad.add_theme_constant_override("margin_right", 12)
		b.add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(line)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		line.add_child(col)
		for part: Array in [["name", 15, "text"], ["line", 12, "text_muted"]]:
			var l := Label.new()
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.text = str(PRESETS[i][part[0]])
			l.clip_text = true
			l.add_theme_font_size_override("font_size", part[1])
			l.add_theme_color_override("font_color", tokens[part[2]])
			col.add_child(l)
		if i == chosen:
			line.add_child(CreateView.badge_pill("Recommended", tokens))
		b.pressed.connect(func() -> void:
			if chosen == i:
				return
			chosen = i
			AudioManager.play_button_tap()
			IOSBridge.trigger_haptic("selection")
			_restyle()
		)
	_restyle()


func info() -> Dictionary:
	return PRESETS[chosen]


func _restyle() -> void:
	for i in range(rows.size()):
		var on := i == chosen
		var sb := StyleBoxFlat.new()
		sb.bg_color = (_tokens["accent"] as Color) * Color(1, 1, 1, 0.12) if on else Color(_tokens["text"], 0.03)
		sb.border_color = _tokens["accent"] if on else _tokens["border"]
		sb.set_border_width_all(2 if on else 1)
		sb.set_corner_radius_all(13)
		for s in ["normal", "hover", "pressed", "disabled"]:
			rows[i].add_theme_stylebox_override(s, sb)
