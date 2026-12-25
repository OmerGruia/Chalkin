class_name PackFrame extends Control
## The gold frame of a pack whose paintings are all finished: a gold edge on the card, a
## fine line inside it, corner ornaments and a small wax seal. Lies over the whole card.

const DifficultyTier := preload("res://scenes/atlas/difficulty_tier.gd")
const SEAL_SHADER := preload("res://shaders/wax_seal.gdshader")
const RADIUS := 16
const SEAL_PT := 40.0
const GLINT := "shader_type canvas_item;
uniform float at = -0.4;
void fragment() {
	float d = UV.x * 0.8 + UV.y * 0.45 - at;
	COLOR = vec4(1.0, 0.95, 0.78, smoothstep(0.16, 0.0, abs(d)) * 0.55);
}"

var _seal: ColorRect


static func is_finished(canvases: Array) -> bool:
	for c in canvases:
		if GameState.get_canvas_completion(str((c as Dictionary).get("id", ""))) < 0.999:
			return false
	return not canvases.is_empty()


## Frames `card`, a PanelContainer in the paper card style.
static func attach(card: PanelContainer) -> PackFrame:
	var gold: Dictionary = DifficultyTier.FRAMES[2]
	var sb := (card.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.border_color = gold["border"]
	sb.set_border_width_all(4)
	# The thicker edge must not push the content in: finished cards line up with the rest.
	sb.set_content_margin_all(1)
	sb.shadow_color = gold["glow"]
	sb.shadow_size = 14
	card.add_theme_stylebox_override("panel", sb)
	var frame := PackFrame.new()
	card.add_child(frame)
	return frame


func _init() -> void:
	name = "PackFrame"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal = ColorRect.new()
	_seal.name = "PackSeal"
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SEAL_SHADER
	_seal.material = mat
	_seal.size = Vector2(SEAL_PT, SEAL_PT)
	_seal.pivot_offset = _seal.size * 0.5
	_seal.rotation_degrees = 8.0
	add_child(_seal)
	resized.connect(_place_seal)


func _place_seal() -> void:
	_seal.position = Vector2(size.x - SEAL_PT - 9.0, 9.0)
	queue_redraw()


func _diamond(c: Vector2, d: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -d), c + Vector2(d, 0.0), c + Vector2(0.0, d), c + Vector2(-d, 0.0),
	]), col)


func _draw() -> void:
	if size.x < 60.0 or size.y < 60.0:
		return
	var look: Dictionary = DifficultyTier.FRAMES[2]
	var light: Color = look["light"]
	var rich: Color = look["rich"]
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = rich
	line.set_border_width_all(1)
	line.set_corner_radius_all(RADIUS - 6)
	var r := Rect2(Vector2.ZERO, size).grow(-5.5)
	draw_style_box(line, r)
	for c in [
		[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)],
		[Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)],
	]:
		var dir: Vector2 = c[1]
		var p: Vector2 = (c[0] as Vector2) + dir * 3.0
		_diamond(p, 5.0, rich)
		_diamond(p, 2.6, light)
		for along: Vector2 in [Vector2(dir.x, 0), Vector2(0, dir.y)]:
			var from := p + along * 9.0 - dir * (Vector2.ONE - along.abs()) * 3.0
			draw_line(from, from + along * 16.0, rich, 2.6, true)
			_diamond(from + along * 20.0, 2.4, rich)


func hide_for_moment() -> void:
	modulate.a = 0.0


## Shown for the first time: the frame fades in, the seal lands, one glint crosses the card.
func play_moment() -> void:
	var glint := ColorRect.new()
	glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GLINT
	glint.material = mat
	glint.position = Vector2(4, 4)
	glint.size = size - Vector2(8, 8)
	add_child(glint)
	move_child(glint, 0)
	_seal.modulate.a = 0.0
	_seal.scale = Vector2.ONE * 1.8
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_seal, "modulate:a", 1.0, 0.1).set_delay(0.45)
	tw.tween_property(_seal, "scale", Vector2.ONE, 0.18).set_delay(0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		AudioManager.play_wax_seal()
		IOSBridge.trigger_haptic("wax_seal")
	).set_delay(0.62)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("at", v), -0.2, 1.45, 0.85).set_delay(0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(glint.queue_free)
