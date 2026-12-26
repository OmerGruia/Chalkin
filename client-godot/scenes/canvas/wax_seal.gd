extends Sprite2D
## The big wax seal on a finished picture. It sits in the canvas world, so it moves with
## the picture; saved pictures and videos render from their own copies and never show it.
##
## Stamping: wax pours into a pool, a brass stamp comes down, holds, and lifts off the
## camellia while a gold ring and dust spread. The whole sequence is one function of time
## (`_show_at`), so it can stop, skip or be looked at frame by frame.

## "pour", "drip", "contact" and "release", for sound, haptics and the finish card.
signal cue(what: String)

const SHADER := preload("res://shaders/wax_seal.gdshader")
const TILT_DEG := 8.0
const QUAD := 1.30 # keep in step with the shader

const POUR_END := 0.75
const STAMP_IN := 0.62
const FALL := 0.98
const CONTACT := 1.12
const LIFT := 1.45
const RELEASE := 1.62
const TOTAL_SEC := 2.45
const CUES := [[0.0, "pour"], [0.24, "drip"], [0.48, "drip"], [CONTACT, "contact"], [RELEASE, "release"]]

var _tween: Tween = null
var _rest := 1.0
var _next_cue := CUES.size()
var _stage: _Stage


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
	_stage = _Stage.new()
	# 100 units of the stage are one radius of the seal.
	_stage.scale = Vector2.ONE * (2.0 / QUAD / 100.0)
	_stage.rotation_degrees = -TILT_DEG
	add_child(_stage)


## Another color of wax, for the pool and the stream that pours it.
func set_wax(color: Vector3) -> void:
	(material as ShaderMaterial).set_shader_parameter("wax", color)
	_stage.wax = Color(color.x, color.y, color.z)
	_stage.wax_shine = Color(_stage.wax.lerp(Color(1.0, 0.95, 0.85), 0.65), 0.55)


## Lower right corner of the picture, `pt` points wide at the fitted zoom.
func place(canvas_size: Vector2, home_zoom: float, pt: float) -> void:
	var d := minf(pt / maxf(home_zoom, 0.05), minf(canvas_size.x, canvas_size.y) * 0.30)
	_rest = d * QUAD / 4.0
	position = canvas_size - Vector2.ONE * d * 0.70
	scale = Vector2.ONE * _rest


func is_playing() -> bool:
	return _next_cue < CUES.size()


func play() -> void:
	_stop()
	_next_cue = 0
	visible = true
	modulate.a = 1.0
	if DisplayServer.get_name() == "headless":
		skip()
		return
	if GameState.reduced_motion:
		skip()
		modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, 0.12)
		return
	scale = Vector2.ONE * _rest
	_tween = create_tween()
	_tween.tween_method(_advance, 0.0, TOTAL_SEC, TOTAL_SEC)
	_tween.tween_callback(show_still)


## Straight to the finished seal. The stamp and what follows it still count, once each.
func skip() -> void:
	if not is_playing():
		return
	var from := _next_cue
	show_still()
	for i in range(from, CUES.size()):
		if CUES[i][1] in ["contact", "release"]:
			cue.emit(CUES[i][1])


func show_still() -> void:
	_stop()
	scale = Vector2.ONE * _rest
	_show_at(TOTAL_SEC)
	modulate.a = 1.0
	visible = true


func fade_to(alpha: float) -> void:
	_stop()
	_show_at(TOTAL_SEC)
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
	_next_cue = CUES.size()


func _advance(t: float) -> void:
	_show_at(t)
	while _next_cue < CUES.size() and t >= float(CUES[_next_cue][0]):
		_next_cue += 1
		cue.emit(CUES[_next_cue - 1][1])


func _show_at(t: float) -> void:
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("pour", ease(clampf((t - 0.08) / (POUR_END - 0.08), 0.0, 1.0), 0.45))
	mat.set_shader_parameter("press", smoothstep(CONTACT - 0.03, CONTACT + 0.06, t))
	mat.set_shader_parameter("sheen", lerpf(-1.6, 1.8, clampf((t - RELEASE) / 0.55, 0.0, 1.0)))
	_stage.t = t
	_stage.visible = t < TOTAL_SEC
	_stage.queue_redraw()


## Everything that is there only while stamping: the stream of wax, the brass stamp, the
## ring and the dust. In hundredths of the seal's radius.
class _Stage extends Node2D:
	const GOLD := Color("#E2B354")
	const GOLD_LIGHT := Color("#FBE7AE")
	const DUST := 26

	var t := 0.0
	var wax := Color(0.66, 0.20, 0.155)
	var wax_shine := Color(1.0, 0.72, 0.62, 0.55)

	func _draw() -> void:
		_draw_stream()
		_draw_burst()
		_draw_stamp()

	func _draw_stream() -> void:
		var top := lerpf(-300.0, 0.0, smoothstep(0.50, 0.68, t))
		var bottom := lerpf(-300.0, 0.0, clampf(t / 0.10, 0.0, 1.0))
		if t >= 0.68 or bottom - top < 1.0:
			return
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in range(13):
			var k := i / 12.0
			var y := lerpf(top, bottom, k)
			var w := 7.0 + 2.2 * sin(y * 0.045 - t * 26.0) + 3.0 * pow(k, 8.0)
			w *= smoothstep(0.0, 0.12, k) if t > 0.5 else 1.0
			left.append(Vector2(-w, y))
			right.append(Vector2(w, y))
		right.reverse()
		left.append_array(right)
		draw_colored_polygon(left, wax)
		draw_polyline(left, wax, 1.8, true)
		draw_line(Vector2(-2.5, lerpf(top, bottom, 0.12)), Vector2(-2.5, lerpf(top, bottom, 0.9)), wax_shine, 2.5, true)

	func _draw_burst() -> void:
		var k := (t - RELEASE) / (TOTAL_SEC - RELEASE)
		if k <= 0.0 or k >= 1.0:
			return
		var out := 1.0 - pow(1.0 - k, 3.0)
		var fade := 1.0 - smoothstep(0.35, 1.0, k)
		draw_arc(Vector2.ZERO, lerpf(88.0, 170.0, out), 0.0, TAU, 72, Color(GOLD, 0.9 * fade), lerpf(11.0, 1.5, out), true)
		draw_arc(Vector2.ZERO, lerpf(84.0, 140.0, out), 0.0, TAU, 72, Color(GOLD_LIGHT, 0.6 * fade), lerpf(5.0, 1.0, out), true)
		for i in range(DUST):
			var a := TAU * (i + 0.5 * sin(i * 7.3)) / DUST
			var reach := 130.0 + 95.0 * absf(sin(i * 3.7 + 1.0))
			var at := Vector2.from_angle(a) * lerpf(80.0, reach, out) + Vector2(0.0, 34.0 * k * k)
			var d := (3.5 + 4.0 * absf(sin(i * 5.1))) * (1.0 - smoothstep(0.45, 1.0, k))
			if d < 0.3:
				continue
			var twinkle := 0.55 + 0.45 * sin(t * 24.0 + i * 2.0)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -d * 1.5), at + Vector2(d * 0.8, 0), at + Vector2(0, d * 1.5), at + Vector2(-d * 0.8, 0)]), GOLD.lerp(GOLD_LIGHT, twinkle))

	## Seen from above and a little from the front, so the handle leans up the picture.
	func _draw_stamp() -> void:
		var a := smoothstep(STAMP_IN, STAMP_IN + 0.10, t) * (1.0 - smoothstep(LIFT + 0.14, LIFT + 0.34, t))
		if a <= 0.0:
			return
		var up := 1.0 # height above the paper
		if t < FALL:
			up = 1.0 + 0.12 * smoothstep(FALL - 0.16, FALL, t) # a breath before it drops
		elif t < CONTACT:
			up = 1.12 * (1.0 - pow((t - FALL) / (CONTACT - FALL), 2.0))
		elif t < LIFT:
			up = 0.0
		else:
			up = 1.25 * pow((t - LIFT) / 0.34, 1.6)
		var grow := 1.0 + 0.34 * up
		var base := Vector2(0.0, -58.0 * up)
		_disc(Vector2(16.0 + 26.0 * up, 24.0 + 52.0 * up), 80.0 * grow, Color(0.10, 0.05, 0.03, (0.34 - 0.16 * minf(up, 1.2)) * a), 12.0 + 26.0 * up)
		# Brass plate, with a dark edge and a turned rim.
		_ball(base + Vector2(0, 5) * grow, 80.0 * grow, Color("#6E4A1C"), Color("#8A6126"), a)
		_ball(base, 79.0 * grow, Color("#A87A32"), Color("#F0CC7C"), a)
		draw_arc(base, 68.0 * grow, 0.0, TAU, 64, Color(Color("#7C5522"), 0.55 * a), 2.6, true)
		draw_arc(base, 65.0 * grow, PI * 0.95, PI * 1.6, 32, Color(Color("#FFF0C4"), 0.75 * a), 2.6, true)
		# Wooden handle: a brass collar, a turned neck lit from the left, then the knob on top.
		var knob := base + Vector2(0.0, -62.0) * grow
		_disc(base + Vector2(9.0, 10.0) * grow, 36.0 * grow, Color(0.22, 0.12, 0.04, 0.45 * a), 14.0)
		_ball(base, 33.0 * grow, Color("#7A5220"), Color("#FBE0A0"), a)
		var sides: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
		for i in range(11):
			var k := i / 10.0
			var w := (lerpf(25.0, 14.0, smoothstep(0.0, 0.5, k)) + 8.0 * smoothstep(0.55, 1.0, k)) * grow
			var at := (base + Vector2(0.0, 10.0 * grow)).lerp(knob, k)
			for j in range(4):
				sides[j].append(at + Vector2([-w, -w * 0.35, w * 0.45, w][j], 0.0))
		for j in range(3):
			var strip := sides[j].duplicate()
			var back := sides[j + 1].duplicate()
			back.reverse()
			strip.append_array(back)
			draw_colored_polygon(strip, Color([Color("#8F5A38"), Color("#7A4829"), Color("#4E2C1A")][j], a))
		draw_set_transform(sides[0][0].lerp(sides[3][0], 0.5), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 25.0 * grow, Color(Color("#6A3E24"), a), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_polyline(sides[0], Color(Color("#8F5A38"), a), 1.6, true)
		draw_polyline(sides[3], Color(Color("#4E2C1A"), a), 1.6, true)
		_ball(knob, 42.0 * grow, Color("#5B3520"), Color("#B97A4C"), a)
		_disc(knob + Vector2(-13.0, -15.0) * grow, 7.0 * grow, Color(1.0, 0.90, 0.76, 0.50 * a), 7.0)

	## A lit round shape: shrinking circles that move towards the light.
	func _ball(c: Vector2, r: float, dark: Color, light: Color, a: float, steps: int = 12) -> void:
		for i in range(steps):
			var k := i / float(steps)
			var col := dark.lerp(light, k)
			# See-through layers would add up, so only the first one fades with the stamp.
			col.a = a if i == 0 else a * a
			draw_circle(c + Vector2(-0.26, -0.30) * r * k, r * (1.0 - 0.86 * k), col, true, -1.0, true)

	func _disc(c: Vector2, r: float, col: Color, soft: float) -> void:
		var n := 7
		var layer := Color(col, col.a / n * 1.5)
		for i in range(n):
			draw_circle(c, r - soft * 0.5 + soft * i / n, layer, true, -1.0, true)
