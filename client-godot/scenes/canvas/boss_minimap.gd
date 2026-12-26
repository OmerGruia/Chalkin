extends Control
## The whole Grand Canvas in a small strip above the colors, on iPhone only. It shows what is
## painted, where the chosen color is still missing, and a window for the part on screen.
## Touch or drag it to look somewhere else.

signal look_requested(uv: Vector2)

const H := 64.0
const CORNER := 8.0
const SHADER := "shader_type canvas_item;
uniform sampler2D id_map_tex : filter_nearest;
uniform sampler2D lut_color_tex : filter_nearest;
uniform vec3 paper = vec3(0.988, 0.980, 0.969);
uniform vec2 rect_size = vec2(114.0, 64.0);

// Paper is a little darker where a shape ends, so the drawing can be made out.
void fragment() {
	highp ivec2 sz = textureSize(id_map_tex, 0);
	vec2 step_uv = vec2(1.0) / rect_size / 6.0;
	vec3 sum = vec3(0.0);
	int first = -1;
	float edge = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 at = clamp(UV + step_uv * vec2(float(i % 3 - 1), float(i / 3 - 1)), vec2(0.0), vec2(0.9999));
		highp vec4 px = texelFetch(id_map_tex, ivec2(at * vec2(sz)), 0);
		highp int id = int(round(px.r * 255.0)) + (int(round(px.g * 255.0)) << 8);
		if (first < 0) { first = id; }
		if (id != first) { edge = 1.0; }
		vec4 c = texelFetch(lut_color_tex, ivec2(id & 255, id >> 8), 0);
		sum += c.a > 0.0 ? c.rgb : paper;
	}
	COLOR.rgb = sum / 9.0 * (1.0 - edge * 0.13);
	vec2 q = abs((UV - 0.5) * rect_size) - rect_size * 0.5 + 7.0;
	COLOR.a = 1.0 - smoothstep(6.0, 7.0, length(max(q, vec2(0.0))));
}"

var _picture: ColorRect
var _marks: Control
var _view := Rect2(0.0, 0.0, 1.0, 1.0)
var _dots := PackedVector2Array()
var _dot_color := Color.WHITE
var _dragging := false


func _init() -> void:
	name = "BossMinimap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "Drag to look around the picture"
	visible = false


func setup(id_map: Texture2D, lut: Texture2D) -> void:
	size = Vector2(round(H * id_map.get_width() / maxf(1.0, id_map.get_height())), H)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	mat.set_shader_parameter("id_map_tex", id_map)
	mat.set_shader_parameter("lut_color_tex", lut)
	mat.set_shader_parameter("rect_size", size)
	if _picture == null:
		_picture = ColorRect.new()
		_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_picture)
		_marks = Control.new()
		_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marks.draw.connect(_draw_marks)
		add_child(_marks)
	_picture.material = mat
	_picture.size = size
	_marks.size = size
	apply_theme()


## Unpainted paper gets the same Night Mode tint as the painting itself.
func apply_theme() -> void:
	(_picture.material as ShaderMaterial).set_shader_parameter("paper", GameState.get_paper_base_rgb())
	queue_redraw()


func show_view(uv: Rect2) -> void:
	if not uv.is_equal_approx(_view):
		_view = uv
		if _marks != null:
			_marks.queue_redraw()


## Where the chosen color is still missing (0 to 1), and that color.
func show_missing(places: PackedVector2Array, color: Color) -> void:
	_dots = places
	_dot_color = color
	if _marks != null:
		_marks.queue_redraw()


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = GameState.get_tokens()["surface"]
	sb.set_corner_radius_all(int(CORNER) + 3)
	sb.shadow_color = Color(0, 0, 0, 0.16)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	draw_style_box(sb, Rect2(Vector2.ZERO, size).grow(3.0))


func _draw_marks() -> void:
	for uv in _dots:
		var at := uv * size
		_marks.draw_circle(at, 2.6, Color(1, 1, 1, 0.95), true, -1.0, true)
		_marks.draw_circle(at, 1.8, _dot_color, true, -1.0, true)
	var r := Rect2(_view.position * size, _view.size * size)
	# Outside the window is dimmed; the window has a light and a dark line, so it shows on any picture.
	var shade := Color(0.12, 0.09, 0.07, 0.22)
	_marks.draw_rect(Rect2(0.0, 0.0, r.position.x, size.y), shade)
	_marks.draw_rect(Rect2(r.end.x, 0.0, size.x - r.end.x, size.y), shade)
	_marks.draw_rect(Rect2(r.position.x, 0.0, r.size.x, r.position.y), shade)
	_marks.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, size.y - r.end.y), shade)
	_marks.draw_rect(r, Color(0.16, 0.12, 0.09, 0.85), false, 3.6)
	_marks.draw_rect(r, Color.WHITE, false, 1.8)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = (event as InputEventMouseButton).pressed
		if _dragging:
			IOSBridge.trigger_haptic("light")
			look_requested.emit(_uv_at((event as InputEventMouseButton).position))
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		look_requested.emit(_uv_at((event as InputEventMouseMotion).position))
		accept_event()


func _uv_at(pos: Vector2) -> Vector2:
	return (pos / size).clamp(Vector2.ZERO, Vector2.ONE)
