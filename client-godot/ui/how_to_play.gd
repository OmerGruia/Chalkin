class_name HowToPlay extends VBoxContainer
## How to play in four steps, each with a small picture.

const STEPS := [
	["Pick a color", "Each color in the tray has a number."],
	["Tap its numbers", "Shapes in that color are marked. One tap paints a shape."],
	["Look closer", "Pinch to zoom in on small shapes. Stuck? Tap the bulb and it shows you one."],
	["Hang it up", "Finish every color and your painting gets its frame in My Studio."],
]
const PIC := 76.0


func _init(tokens: Dictionary) -> void:
	name = "HowToPlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	for i in range(STEPS.size()):
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 14)
		add_child(row)
		var pic := _Pic.new(i)
		pic.custom_minimum_size = Vector2(PIC, PIC)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pic)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		var head := Label.new()
		head.text = "%d. %s" % [i + 1, STEPS[i][0]]
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_serif_title(head, 17)
		head.add_theme_color_override("font_color", tokens["text"])
		col.add_child(head)
		var line := Label.new()
		line.text = STEPS[i][1]
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", tokens["text_muted"])
		col.add_child(line)


class _Pic extends Control:
	var step := 0
	var _numbers: Texture2D = load("res://assets/create_demo/numbers.webp")
	var _painted: Texture2D = load("res://assets/create_demo/painted.webp")

	func _init(p_step: int) -> void:
		step = p_step
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		if step == 3:
			var f := FramedArt.new(2)
			f.set_art(_painted)
			f.size = Vector2(56.0, FramedArt.height_for(56.0, 0.75))
			f.position = Vector2(10.0, 1.0)
			add_child(f)

	func _draw() -> void:
		var font := UITheme.get_sans_semibold_font()
		var ink := Color("#3A2E24")
		if step == 3:
			return
		var card := StyleBoxFlat.new()
		card.bg_color = Color("#FBF7EE")
		card.border_color = Color("#D9CEBE")
		card.set_border_width_all(1)
		card.set_corner_radius_all(14)
		draw_style_box(card, Rect2(Vector2.ZERO, size))
		if step == 0:
			var cols := [Color("#E8A0A8"), Color("#4F86C0"), Color("#E9B65C"), Color("#6F9A62")]
			for i in range(4):
				var c := Vector2(23.0 + 30.0 * (i % 2), 23.0 + 30.0 * (i / 2))
				if i == 1:
					draw_circle(c, 15.5, Color("#3D5C84"), false, 2.0, true)
				draw_circle(c, 12.0, cols[i], true, -1.0, true)
				draw_string(font, c + Vector2(-12, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color.WHITE if i == 1 else ink)
			return
		# Two details of the same picture: half painted, then closer with a ring.
		var src := Rect2(150, 210, 250, 250) if step == 1 else Rect2(195, 225, 125, 125)
		var box := Rect2(Vector2(5, 5), size - Vector2(10, 10))
		draw_texture_rect_region(_numbers, box, src)
		if step == 1:
			var half := Rect2(box.position, Vector2(box.size.x * 0.52, box.size.y))
			draw_texture_rect_region(_painted, half, Rect2(src.position, Vector2(src.size.x * 0.52, src.size.y)))
		else:
			draw_circle(size * Vector2(0.45, 0.5), 17.0, Color("#D8902F"), false, 2.5, true)
			draw_circle(size - Vector2(17, 17), 12.0, Color("#3D5C84"), true, -1.0, true)
			var bulb := UITheme.load_icon("hint")
			if bulb != null:
				draw_texture_rect(bulb, Rect2(size - Vector2(25, 25), Vector2(16, 16)), false, Color.WHITE)
