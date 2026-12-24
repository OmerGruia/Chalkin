class_name RoundedArt extends TextureRect
## A picture that fills its box and has rounded corners. Uses a shader instead of
## clip_children, so a screen full of cards still draws in one pass.

const SHADER := preload("res://shaders/rounded_art.gdshader")

## Corner radii in points: top left, top right, bottom right, bottom left.
var radii := Vector4.ZERO:
	set(v):
		radii = v
		(material as ShaderMaterial).set_shader_parameter("radii", v)


func _init(corner_radii: Vector4 = Vector4.ZERO, crop: float = 0.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("crop", crop)
	material = mat
	radii = corner_radii
	resized.connect(func() -> void: mat.set_shader_parameter("rect_size", size))
	# A size given before the picture joins the page sends no `resized`.
	ready.connect(func() -> void: mat.set_shader_parameter("rect_size", size))


static func all(radius: float) -> Vector4:
	return Vector4(radius, radius, radius, radius)


## Corners of picture `i` in a row of `n` that together form one rounded banner.
static func in_row(i: int, n: int, radius: float) -> Vector4:
	var left := radius if i == 0 else 0.0
	var right := radius if i == n - 1 else 0.0
	return Vector4(left, right, right, left)
