class_name LoadingCanvasAnim
extends Control

const CYCLE_SEC := 2.4
const STATIC_HERO_T := 0.58

var _tokens: Dictionary = {}
var _is_night: bool = false
var _reduced_motion: bool = false
var _playing: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(220, 128)


func configure(tokens: Dictionary, reduced_motion: bool, is_night: bool = false) -> void:
	_tokens = tokens
	_reduced_motion = reduced_motion
	_is_night = is_night
	if _reduced_motion:
		_elapsed = STATIC_HERO_T * CYCLE_SEC
	queue_redraw()


func start() -> void:
	_playing = true
	_elapsed = (STATIC_HERO_T * CYCLE_SEC) if _reduced_motion else 0.0
	queue_redraw()


func stop() -> void:
	_playing = false


func advance(delta: float) -> void:
	if not _reduced_motion:
		_elapsed += delta
		queue_redraw()


func get_elapsed() -> float:
	return _elapsed


func _process(delta: float) -> void:
	if visible and _playing and not _reduced_motion:
		advance(delta)


func _draw() -> void:
	var center := size * 0.5
	var surface: Color = _tokens.get("surface", Color("#FFFDF8"))
	var surface_alt: Color = _tokens.get("surface_alt", Color("#F3ECE1"))
	var border: Color = _tokens.get("border", Color("#D9CEBE"))
	var accent: Color = _tokens.get("accent", Color("#3D5A80"))

	var t: float = STATIC_HERO_T if _reduced_motion else (fmod(_elapsed, CYCLE_SEC) / CYCLE_SEC)
	var phase := _elapsed * TAU / CYCLE_SEC if not _reduced_motion else STATIC_HERO_T * TAU

	# Outer soft watercolor halo pulsing behind the palette
	var halo_r := 54.0 + sin(phase) * 5.0
	draw_circle(center, halo_r + 10.0, Color(accent.r, accent.g, accent.b, 0.08 if not _is_night else 0.14))
	draw_circle(center, halo_r, Color(accent.r, accent.g, accent.b, 0.13 if not _is_night else 0.20))

	# Drop shadow beneath stylized palette ring
	var palette_r := 49.0
	draw_circle(center + Vector2(0.0, 5.0), palette_r, Color(0.0, 0.0, 0.0, 0.14 if not _is_night else 0.30))

	# Stylized circular artist palette disc
	draw_circle(center, palette_r, surface_alt)
	draw_arc(center, palette_r, 0.0, TAU, 64, border, 2.2, true)
	draw_arc(center, palette_r - 3.0, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.32 if not _is_night else 0.08), 1.4, true)

	# Thumb hole (lower-left corner of palette)
	var hole_pos := center + Vector2(-26.0, 22.0)
	draw_circle(hole_pos, 7.5, surface)
	draw_arc(hole_pos, 7.5, 0.0, TAU, 24, border, 1.5, true)

	# 4 vibrant Chalkin pigment drops blooming & gently orbiting like wet-on-wet watercolor
	var terracotta := Color("#E0896C") if _is_night else Color("#C86245")
	var ochre := Color("#ECC066") if _is_night else Color("#D89F3F")
	var sage := Color("#7FB388") if _is_night else Color("#5E8B67")
	var cobalt := (Color("#6CA0D6") if _is_night else Color("#3D6594")).lerp(accent, 0.35)
	var pigments: Array[Color] = [terracotta, ochre, sage, cobalt]

	var orbit_angle := phase * 0.65
	var orbit_r := 22.5 + sin(phase * 2.0) * 3.5

	# Draw soft overlapping outer watercolor blooms first so pigments visibly blend
	for i in range(pigments.size()):
		var col: Color = pigments[i]
		var a := orbit_angle + float(i) * (TAU * 0.25) - 0.55
		var pos := center + Vector2(cos(a), sin(a)) * orbit_r
		var pulse := 0.85 + 0.35 * sin(phase * 2.0 + float(i) * 1.57)
		var base_r := 13.5 * pulse
		draw_circle(pos, base_r * 1.85, Color(col.r, col.g, col.b, 0.14))
		draw_circle(pos, base_r * 1.38, Color(col.r, col.g, col.b, 0.30))

	# Draw glossy paint wells & specular highlights on top
	for i in range(pigments.size()):
		var col: Color = pigments[i]
		var a := orbit_angle + float(i) * (TAU * 0.25) - 0.55
		var pos := center + Vector2(cos(a), sin(a)) * orbit_r
		var pulse := 0.85 + 0.35 * sin(phase * 2.0 + float(i) * 1.57)
		var base_r := 13.5 * pulse
		draw_circle(pos, base_r, Color(col.r, col.g, col.b, 0.90))
		draw_arc(pos, base_r, 0.0, TAU, 32, Color(col.r, col.g, col.b, 1.0).darkened(0.18), 1.2, true)
		# Crisp wet-paint specular dot
		draw_circle(pos + Vector2(-base_r * 0.32, -base_r * 0.30), maxf(2.2, base_r * 0.22), Color(1.0, 0.99, 0.96, 0.62))

	# Warm golden center glow pulsing gently as blooms merge
	var center_pulse := 0.5 + 0.5 * sin(t * TAU)
	var glow_r := 7.0 + center_pulse * 4.5
	draw_circle(center, glow_r * 1.6, Color(ochre.r, ochre.g, ochre.b, 0.18 + center_pulse * 0.12))
	draw_circle(center, glow_r * 0.72, Color(1.0, 0.97, 0.88, 0.65 + center_pulse * 0.25))
