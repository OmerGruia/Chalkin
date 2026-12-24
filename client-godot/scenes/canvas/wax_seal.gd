extends Sprite2D
## The big wax seal on a finished picture. It sits in the canvas world, so it moves with
## the picture; saved pictures and videos render from their own copies and never show it.

const SHADER := preload("res://shaders/wax_seal.gdshader")
const TILT_DEG := 8.0
const QUAD := 1.30 # keep in step with the shader
const DROP_SEC := 0.16
const SETTLE_SEC := 0.18

var _tween: Tween = null
var _rest := 1.0


func _init() -> void:
	name = "WaxSeal"
	var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	rotation_degrees = TILT_DEG
	visible = false
	z_index = 5


## Lower right corner of the picture, `pt` points wide at the fitted zoom.
func place(canvas_size: Vector2, home_zoom: float, pt: float) -> void:
	var d := minf(pt / maxf(home_zoom, 0.05), minf(canvas_size.x, canvas_size.y) * 0.30)
	_rest = d * QUAD / 4.0
	position = canvas_size - Vector2.ONE * d * 0.70
	scale = Vector2.ONE * _rest


## Falls onto the picture and calls `on_contact` the moment it touches.
func press(on_contact: Callable) -> void:
	_stop()
	visible = true
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		show_still()
		on_contact.call()
		return
	modulate.a = 0.0
	scale = Vector2.ONE * _rest * 1.8
	_set_lift(1.0)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, DROP_SEC * 0.6)
	_tween.tween_property(self, "scale", Vector2.ONE * _rest * 0.94, DROP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(_set_lift, 1.0, 0.0, DROP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(on_contact)
	_tween.chain().tween_property(self, "scale", Vector2.ONE * _rest, SETTLE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func show_still() -> void:
	_stop()
	scale = Vector2.ONE * _rest
	_set_lift(0.0)
	modulate.a = 1.0
	visible = true


func fade_to(alpha: float) -> void:
	_stop()
	if GameState.reduced_motion or DisplayServer.get_name() == "headless":
		modulate.a = alpha
		visible = alpha > 0.0
		return
	if alpha > 0.0:
		if not visible:
			modulate.a = 0.0
		visible = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, 0.22)
	if alpha <= 0.0:
		_tween.tween_callback(func() -> void: visible = false)


func remove() -> void:
	_stop()
	visible = false


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _set_lift(v: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("lift", v)
