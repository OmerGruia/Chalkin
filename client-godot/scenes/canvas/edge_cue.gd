extends Button
## Points at a shape that is off screen: an arrow, the colour to look for, and the hint it
## costs. The last few shapes are free to find.

const H := 44.0

var _color := Color.WHITE
var _dir := Vector2.RIGHT
var _free := false
var _tokens: Dictionary = {}


func _init() -> void:
	name = "EdgeCueButton"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func restyle(tokens: Dictionary) -> void:
	_tokens = tokens
	UITheme.apply_pill_button(self, tokens, false, 22)
	for st in ["normal", "hover", "pressed"]:
		var sb := get_theme_stylebox(st).duplicate() as StyleBoxFlat
		sb.bg_color = tokens["surface"] if st != "pressed" else tokens["surface_alt"]
		sb.border_color = tokens["border"]
		sb.shadow_size = 8
		sb.shadow_color = Color(0, 0, 0, 0.14)
		sb.shadow_offset = Vector2(0, 3)
		add_theme_stylebox_override(st, sb)
	queue_redraw()


func point(dir: Vector2, color: Color, free: bool) -> void:
	_dir = dir
	_color = color
	_free = free
	custom_minimum_size = Vector2(84.0 if free else 116.0, H)
	tooltip_text = "Show me" if free else "Show me, for 1 hint"
	reset_size()
	queue_redraw()


func _draw() -> void:
	if _tokens.is_empty():
		return
	var ink: Color = _tokens["text"]
	var mid := size.y * 0.5
	# The arrow sits on the side it points to.
	var arrow_right := _dir.x > 0.5
	var arrow_x := size.x - 22.0 if arrow_right else 22.0
	var a := Vector2(arrow_x, mid)
	var d := _dir.normalized()
	var n := Vector2(-d.y, d.x)
	draw_line(a - d * 7.5, a + d * 7.5, ink, 2.4, true)
	draw_polyline(PackedVector2Array([a + d * 1.5 + n * 6.0, a + d * 7.5, a + d * 1.5 - n * 6.0]), ink, 2.4, true)
	var x := 24.0 if arrow_right else 52.0
	var dot := Vector2(x, mid)
	draw_circle(dot, 11.0, _color, true, -1.0, true)
	draw_arc(dot, 11.0, 0, TAU, 32, Color(0, 0, 0, 0.2), 1.0, true)
	if _free:
		return
	var bulb := UITheme.load_icon("hint")
	if bulb != null:
		draw_texture_rect(bulb, Rect2(dot.x + 17.0, mid - 8.5, 17.0, 17.0), false, ink)
	var font := UITheme.get_sans_semibold_font()
	draw_string(font, Vector2(dot.x + 35.0, mid + 5.0), "1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
